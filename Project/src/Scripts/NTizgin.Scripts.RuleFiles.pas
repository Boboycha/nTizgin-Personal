unit NTizgin.Scripts.RuleFiles;

interface

uses System.SysUtils, NTizgin.Scripts.CheckTypes, NTizgin.Scripts.Model;

type
  TScriptRule = record
    Id, Language, Kind, Operand, Description: string;
    Level: TScriptIssueLevel;
  end;

  TScriptRuleFiles = class
  private
    FRules: TArray<TScriptRule>;
  public
    class function Files: TArray<string>; static;
    class function ImportFile(const FileName: string): string; static;
    class procedure Uninstall(const Name: string); static;
    constructor Create;
    procedure CheckText(const Body, Language: string; Issues: TScriptIssues);
    procedure CheckValues(const Body, Language: string;
      const Values: TArray<TNTizginScriptVariableBinding>; Issues: TScriptIssues);
  end;

implementation

uses System.Classes, System.Generics.Collections, System.IOUtils, System.JSON, System.StrUtils, System.RegularExpressions,
  NTizgin.App.Paths;

const
  MaxFiles = 32;
  MaxRules = 64;
  MaxBytes = 65536;

function Folder: string;
begin
  Result := TPath.Combine(NTizginConfigDir, 'script-checks');
end;

procedure Require(OK: Boolean; const Detail: string);
begin
  if not OK then raise Exception.Create('Проверки скриптов. ' + Detail);
end;

function Member(Obj: TJSONObject; const Key: string; Limit: Integer): string;
begin
  var V := Obj.GetValue(Key);
  Require(V is TJSONString, 'Нужно текстовое поле ' + Key);
  Result := V.Value;
  Require((Result.Trim <> '') and (Length(Result) <= Limit) and
    not TRegEx.IsMatch(Result,'[\x00-\x1f]'), 'Недопустимое поле ' + Key);
end;

procedure Fields(Obj: TJSONObject; const Allowed: string);
begin
  for var Pair in Obj do
  begin
    var Name := Pair.JsonString.Value;
    Require((Name <> '') and not Name.Contains('|') and
      ('|' + Allowed + '|').Contains('|' + Name + '|') and
      (Obj.GetValue(Name) = Pair.JsonValue), 'Неизвестное или повторное поле.');
  end;
end;

function ReadPack(const FileName: string; out Id: string; out Text: string): TArray<TScriptRule>;
begin
  var Stream := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
  try
    Require((Stream.Size > 0) and (Stream.Size <= MaxBytes), 'Размер файла от 1 до 65536 байт.');
    var Data: TBytes;
    SetLength(Data, Stream.Size);
    Stream.ReadBuffer(Data[0], Length(Data));
    Text := TEncoding.UTF8.GetString(Data).TrimLeft([#$FEFF]);
  finally
    Stream.Free;
  end;
  // Limit nesting before handing untrusted text to the recursive JSON reader.
  var Depth := 0;
  var Quoted := False;
  var Escape := False;
  for var Ch in Text do
    if Escape then Escape := False
    else if Quoted and (Ch = '\') then Escape := True
    else if Ch = '"' then Quoted := not Quoted
    else if not Quoted then
      case Ch of
        '[','{': begin Inc(Depth); Require(Depth <= 3, 'Лишняя вложенность JSON.'); end;
        ']', '}': Dec(Depth);
      end;
  var Root := TJSONObject.ParseJSONValue(Text);
  try
    Require(Root is TJSONObject, 'Ожидается объект JSON.');
    var Obj := TJSONObject(Root);
    Fields(Obj,'format|id|language|rules');
    Require(Member(Obj,'format',40) = 'ntizgin.checks/1','Неизвестный формат.');
    Id := Member(Obj,'id',48);
    Require(TRegEx.IsMatch(Id,'^[a-z][a-z0-9_-]*$'), 'Неверный идентификатор набора.');
    var Lang := Member(Obj,'language',24);
    Require(MatchStr(Lang,['shell','json','sql','python','*']), 'Неизвестный язык.');
    var List := Obj.GetValue('rules');
    Require((List is TJSONArray) and (TJSONArray(List).Count > 0) and
      (TJSONArray(List).Count <= MaxRules), 'Нужно от 1 до 64 правил.');
    SetLength(Result, TJSONArray(List).Count);
    for var I := 0 to High(Result) do
    begin
      var Entry := TJSONArray(List).Items[I];
      Require(Entry is TJSONObject, 'Ожидается объект правила.');
      var R := TJSONObject(Entry);
      Fields(R,'kind|variable|text|message|level');
      Result[I].Id := Id + '/' + IntToStr(I+1);
      Result[I].Language := Lang;
      Result[I].Description := Member(R,'message',240);
      var Level := IndexStr(Member(R,'level',10), ['error','warning','info']);
      Require(Level >= 0, 'Недопустимый уровень.');
      Result[I].Level := TScriptIssueLevel(Level);
      var Kind := Member(R,'kind',32);
      Result[I].Kind := Kind;
      if MatchStr(Kind,['contains','missing','startsWith']) then
      begin
        Require(R.GetValue('variable') = nil, 'Укажите только text.');
        Result[I].Operand := Member(R,'text',256);
      end
      else
      begin
        Require(MatchStr(Kind,['port','integer','ipv4','ipv4OrCidr','required']),
          'Неизвестная проверка.');
        Result[I].Operand := Member(R,'variable',80);
        Require((R.GetValue('text') = nil) and TRegEx.IsMatch(Result[I].Operand,
          '^[A-Za-z_][A-Za-z_0-9]*$'), 'Проверьте имя переменной.');
      end;
    end;
  finally
    Root.Free;
  end;
end;

class function TScriptRuleFiles.Files: TArray<string>;
begin
  Result := nil;
  if TDirectory.Exists(Folder) then
    Result := TDirectory.GetFiles(Folder, 'rules-*.json');
  TArray.Sort<string>(Result);
end;

class function TScriptRuleFiles.ImportFile(const FileName: string): string;
var Id, Text: string;
begin
  ReadPack(FileName, Id, Text);
  TDirectory.CreateDirectory(Folder);
  var Dest := TPath.Combine(Folder, 'rules-' + Id + '.json');
  Require(not TFile.Exists(Dest), 'Набор уже установлен. Сначала удалите прежнюю версию.');
  Require(Length(Files) < MaxFiles, 'Достигнут предел в 32 набора.');
  var Temp := TPath.Combine(Folder, TGUID.NewGuid.ToString + '.tmp');
  try
    TFile.WriteAllText(Temp, Text, TEncoding.UTF8);
    TFile.Move(Temp, Dest);
  finally
    if TFile.Exists(Temp) then TFile.Delete(Temp);
  end;
  Result := Id;
end;

class procedure TScriptRuleFiles.Uninstall(const Name: string);
begin
  for var FileName in Files do
    if TPath.GetFileName(FileName) = Name then
    begin
      TFile.Delete(FileName);
      Exit;
    end;
end;

constructor TScriptRuleFiles.Create;
var Id, Text: string;
begin
  inherited;
  var Paths := Files;
  Require(Length(Paths) <= MaxFiles,'Слишком много наборов.');
  for var Path in Paths do
  begin
    try
      var Pack := ReadPack(Path,Id,Text);
      Require(TPath.GetFileName(Path) = 'rules-' + Id + '.json','Неверное имя набора.');
      FRules := FRules + Pack;
    except
      on E: Exception do
        raise Exception.Create(TPath.GetFileName(Path) + ' — ' + E.Message);
    end;
  end;
end;

procedure TScriptRuleFiles.CheckText(const Body, Language: string; Issues: TScriptIssues);
begin
  var Lines := Body.Split([#10]);
  for var R in FRules do
    if ((R.Language = '*') or (R.Language = Language)) and
      MatchStr(R.Kind,['contains','missing','startsWith']) then
    begin
      if R.Kind = 'missing' then
      begin
        if not Body.Contains(R.Operand) then
          Issues.Add(TScriptIssue.Create(R.Level,0,0,R.Id,R.Description));
        Continue;
      end;
      for var I := 0 to High(Lines) do
      begin
        var P := Pos(R.Operand, Lines[I]);
        if (P > 0) and ((R.Kind = 'contains') or Lines[I].TrimLeft.StartsWith(R.Operand)) then
        begin
          Issues.Add(TScriptIssue.Create(R.Level,I+1,P,R.Id,R.Description));
          Break;
        end;
      end;
    end;
end;

function Decimal(const S: string; Upper: Integer): Boolean;
var N: Integer;
begin
  if S = '' then Exit(False);
  for var C in S do if not CharInSet(C,['0'..'9']) then Exit(False);
  Result := TryStrToInt(S,N) and (N >= 0) and (N <= Upper);
end;

function Valid(const Kind, Value: string): Boolean;
var N: Int64;
begin
  if Kind = 'port' then Exit(Decimal(Value,65535) and (StrToIntDef(Value,0) > 0));
  if Kind = 'integer' then Exit(TRegEx.IsMatch(Value,'^-?[0-9]+$') and TryStrToInt64(Value,N));
  var Parts := Value.Split(['/']);
  if (Length(Parts) <> 1) and not ((Kind = 'ipv4OrCidr') and
     (Length(Parts) = 2) and Decimal(Parts[1],32)) then Exit(False);
  var Octets := Parts[0].Split(['.']);
  if Length(Octets) <> 4 then Exit(False);
  for var O in Octets do
    if not Decimal(O,255) or ((Length(O)>1) and (O[1]='0')) then Exit(False);
  Result := True;
end;

procedure TScriptRuleFiles.CheckValues(const Body, Language: string;
  const Values: TArray<TNTizginScriptVariableBinding>; Issues: TScriptIssues);
begin
  if Length(FRules) = 0 then Exit;
  var Effective := Values;
  if Language = 'shell' then
  begin
    Effective := Copy(Values);
    for var I := 0 to High(Effective) do
      Effective[I].VariableDef.ShellDefault := '';
    for var D in ShellDefaults(Body) do
    begin
      var Index := 0;
      while (Index < Length(Effective)) and
        not SameText(Effective[Index].VariableDef.Name,D.Name) do Inc(Index);
      if Index = Length(Effective) then
      begin
        SetLength(Effective,Index+1);
        Effective[Index].VariableDef.Name := D.Name;
      end;
      if not Effective[Index].VariableDef.IsList then
        Effective[Index].VariableDef.ShellDefault := D.Value;
    end;
  end;
  for var V in Effective do
    for var R in FRules do
      if ((R.Language = '*') or (Language = R.Language)) and
         SameText(R.Operand,V.VariableDef.Name) and
         not MatchStr(R.Kind,['contains','missing','startsWith']) then
      begin
        var Empty := ScriptVariableValueIsEmpty(V.VariableDef,V.Value);
        if (R.Kind = 'required') and not Empty then Continue;
        if (R.Kind <> 'required') and Empty then Continue;
        var Items: TArray<string>;
        if V.VariableDef.IsList then Items := DecodeScriptVariableList(V.Value)
        else if V.Value <> '' then Items := [V.Value]
        else Items := [V.VariableDef.ShellDefault];
        var Bad := R.Kind = 'required';
        var Suffix := '';
        if not Bad then
          for var I := 0 to High(Items) do
            if not Valid(R.Kind,Items[I].Trim) then
            begin
              Bad := True;
              if V.VariableDef.IsList and not V.VariableDef.IsSecret then
                Suffix := Format(' (элемент %d)',[I+1]);
              Break;
            end;
        if Bad then Issues.Add(TScriptIssue.Create(R.Level,0,0,R.Id,
          V.VariableDef.Name + ' — ' + R.Description + Suffix));
      end;
end;

end.
