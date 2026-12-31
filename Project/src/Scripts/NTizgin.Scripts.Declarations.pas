unit NTizgin.Scripts.Declarations;

interface

uses System.SysUtils;

type
  TVarDeclaration = record
    Name, Kind, Caption, Fallback, Condition: string;
    Choices: TArray<string>;
    Line, Generate: Integer;
    Lower, Upper: Int64;
    Required, IsList, SessionOnly: Boolean;
    function ErrorFor(const Value: string): string;
  end;
  TVarDeclarations = TArray<TVarDeclaration>;

function ReadDeclarations(const Body: string; out Items: TVarDeclarations;
  out Line: Integer; out Error: string): Boolean;
function BoolValue(const Value: string): string;

implementation

uses System.RegularExpressions, System.StrUtils, NTizgin.Tools.ValueTools;

function BoolValue(const Value: string): string;
begin
  if SameText(Value,'true') then Exit('1');
  if SameText(Value,'false') then Exit('0');
  Result := Value;
end;

function TVarDeclaration.ErrorFor(const Value: string): string;
var N: Int64; R: TNetworkRange;
begin
  Result := '';
  if (Kind='') or (Value='') then Exit;
  if Value.Contains('{{var.') then Exit('Вложенный маркер переменной недопустим');
  if Value.Contains(#0) or Value.Contains(#10) or Value.Contains(#13) then
    Exit('Ожидается однострочное значение');
  if (Kind='integer') or (Kind='port') then
  begin
    if not TRegEx.IsMatch(Value,'^-?(0|[1-9][0-9]*)$') or
       not TryStrToInt64(Value,N) then Exit('Нужно целое число');
    if (N<Lower) or (N>Upper) then Exit('Допустимый диапазон '+Lower.ToString+'…'+Upper.ToString);
  end
  else if Kind='bool' then
  begin
    if not MatchStr(BoolValue(Value),['0','1']) then Exit('Ожидается 0, 1, true или false');
  end
  else if Kind='select' then
  begin
    if not MatchStr(Value,Choices) then Exit('Выберите значение из списка');
  end
  else if MatchStr(Kind,['ip','cidr','iprange']) then
  begin
    var S := Value.Trim.Replace('–','-');
    if not CalculateRange(S,R) then Exit('Некорректный IP, сеть или диапазон');
    if (Kind='ip') and (S.Contains('/') or S.Contains('-')) then Exit('Нужен одиночный IP');
    if (Kind='cidr') and not S.Contains('/') then Exit('Нужна сеть CIDR');
    if S.Contains('/') then
    begin
      var Host: TNetworkRange;
      if not CalculateRange(S.Split(['/'])[0],Host) or (Host.First<>R.First) then
        Exit('Укажите адрес сети без битов хоста');
    end;
  end;
end;

function ReadDeclarations(const Body: string; out Items: TVarDeclarations;
  out Line: Integer; out Error: string): Boolean;
var
  D: TVarDeclaration;
  Text, Tail, Key, Val, Seen: string;
  N: Int64;
begin
  Items := nil;
  Line := 0;
  Error := '';
  if not Body.Contains('@var') then Exit(True);
  Result := False;
  for var Raw in Body.Split([#10]) do
  begin
    Inc(Line);
    Text := Raw.Trim;
    if Text='' then Continue;
    if Text.StartsWith('#') then Delete(Text,1,1)
    else if Text.StartsWith('--') then Delete(Text,1,2)
    else Break;
    Text := Text.TrimLeft;
    if not TRegEx.IsMatch(Text,'^@var(\s|$)') then Continue;
    Error := 'Ожидается @var имя тип и параметры';
    var M := TRegEx.Match(Text,'^@var\s+([A-Za-z_][A-Za-z_0-9]*)(\[\])?\s+([a-z]+)(?=\s|$)');
    if not M.Success then Exit;
    D := Default(TVarDeclaration);
    D.Name := M.Groups[1].Value;
    D.IsList := M.Groups[2].Value='[]';
    D.Kind := M.Groups[3].Value;
    D.Line := Line;
    D.Lower := Low(Int64);
    D.Upper := High(Int64);
    Error := 'Неизвестный тип @var';
    if not MatchStr(D.Kind,['string','password','integer','port','bool','select','ip','cidr','iprange']) then Exit;
    if D.Kind='port' then begin D.Lower := 1; D.Upper := 65535; end;
    D.SessionOnly := D.Kind='password';
    if D.SessionOnly then D.Generate := 24;
    Error := 'Повторное объявление '+D.Name;
    for var Prev in Items do if SameText(Prev.Name,D.Name) then Exit;
    Tail := Text.Substring(M.Length).Trim;
    Seen := '|';
    while Tail<>'' do
    begin
      Error := 'Некорректный параметр @var для '+D.Name;
      M := TRegEx.Match(Tail,'^([a-z]+)(?:=("[^"]*"|[^\s"]+))?(?=\s|$)');
      if not M.Success then Exit;
      Key := M.Groups[1].Value;
      if Seen.Contains('|'+Key+'|') then Exit;
      Seen := Seen+Key+'|';
      Val := '';
      if M.Groups.Count>2 then Val := M.Groups[2].Value;
      if Val.StartsWith('"') then Val := Copy(Val,2,Length(Val)-2);
      Tail := Tail.Substring(M.Length).TrimLeft;
      if M.Value='required' then D.Required := True
      else if Val='' then Exit
      else if Key='label' then D.Caption := Val
      else if (Key='default') and not D.IsList and (D.Kind<>'password') then D.Fallback := Val
      else if (Key='options') and (D.Kind='select') then D.Choices := Val.Split([','])
      else if (Key='save') and MatchStr(Val,['true','false']) then D.SessionOnly := Val='false'
      else if (Key='when') and TRegEx.IsMatch(Val,'^[A-Za-z_]\w*:[^:|\s]+(\|[A-Za-z_]\w*:[^:|\s]+)*$') then D.Condition := Val
      else if (Key='generate') and (D.Kind='password') and TryStrToInt64(Val,N) and (N>=12) and (N<=128) then D.Generate := N
      else if MatchStr(Key,['min','max']) and MatchStr(D.Kind,['integer','port']) and TryStrToInt64(Val,N) then
      begin
        if (D.Kind='port') and ((N<1) or (N>65535)) then Exit;
        if Key='min' then D.Lower := N else D.Upper := N;
      end
      else Exit;
    end;
    Error := 'Проверьте ограничения @var для '+D.Name;
    if (D.Lower>D.Upper) or (D.SessionOnly and D.IsList) or ((D.Kind='select') and (Length(D.Choices)=0)) or
       (D.SessionOnly and (D.Fallback<>'')) or ((D.Kind='password') and D.IsList) then Exit;
    for var Choice in D.Choices do if Choice.Trim='' then Exit;
    if D.ErrorFor(D.Fallback)<>'' then Exit;
    Items := Items+[D];
  end;
  for var Item in Items do
    if Item.Condition<>'' then
      for var Clause in Item.Condition.Split(['|']) do
      begin
        var Pair := Clause.Split([':']);
        var Found := False;
        for var Other in Items do
          if SameText(Other.Name,Pair[0]) and not Other.IsList and
             not SameText(Item.Name,Other.Name) and (Other.Condition='') and
             (Other.Kind<>'password') and (Other.ErrorFor(Pair[1])='') then Found := True;
        if not Found then
        begin
          Line := Item.Line;
          Error := 'Проверьте зависимость when для '+Item.Name;
          Exit;
        end;
      end;
  Error := '';
  Result := True;
end;

end.
