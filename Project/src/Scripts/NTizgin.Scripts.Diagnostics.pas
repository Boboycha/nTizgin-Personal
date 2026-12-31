unit NTizgin.Scripts.Diagnostics;

interface

uses NTizgin.Scripts.Model, NTizgin.Scripts.CheckTypes;

type
  TScriptBindings = TArray<TNTizginScriptVariableBinding>;
  TScriptReport = TArray<TScriptIssue>;

function ScriptLanguage(const Body: string): string;
function InspectScript(const Body: string; const Values: TScriptBindings;
  HaveValues: Boolean): TScriptReport;
function CheckBeforeRun(const Body: string; const Contexts: TNTizginScriptRunContextArray;
  out Accepted: TNTizginScriptRunContextArray; out Report: TScriptReport): Boolean;

implementation

uses System.SysUtils, System.StrUtils, System.JSON, System.RegularExpressions, NTizgin.Scripts.RuleFiles,
  NTizgin.Scripts.VariableChecks, NTizgin.Scripts.ShellCheck;

function ScriptLanguage(const Body: string): string;
begin
  var S := Body.Trim;
  if S = '' then Exit('shell');
  var First := S.Split([#10], 2)[0].Trim.ToLower;
  if First.StartsWith('#!') then
  begin
    if First.Contains('python') then Exit('python');
    Exit('shell');
  end;
  if First.StartsWith('import ') or First.StartsWith('from ') then Exit('python');
  if (First.StartsWith('{') and not First.StartsWith('{{')) or
     (First.StartsWith('[') and not First.StartsWith('[[') and
      not First.StartsWith('[ ')) then Exit('json');
  if First.StartsWith('select ') or First.StartsWith('insert into ') or
    First.StartsWith('update ') or First.StartsWith('create ') or
    First.StartsWith('delete from ') or First.StartsWith('drop ') or
    First.StartsWith('truncate ') or First.StartsWith('with ') then Exit('sql');
  Result := 'shell';
end;

function Explain(Code: Integer): string;
begin
  // External messages can quote the source, including hard-coded passwords.
  case Code of
    1009: Result := 'Ошибка разбора конструкции.';
    1046,1047: Result := 'Проверьте закрывающий fi.';
    1049,1050: Result := 'После условия ожидается then.';
    1056,1057,1058: Result := 'Проверьте do и done в цикле.';
    1072,1073: Result := 'Ошибка синтаксиса Bash. Проверьте начало конструкции.';
    1078,1079: Result := 'Проверьте парные кавычки.';
    1114: Result := 'Уберите пробелы и табуляцию перед #! в первой строке.';
    2034: Result := 'Возможно, переменная не используется.';
    2086: Result := 'Заключите подстановку в двойные кавычки, если разбиение на слова не нужно.';
    2154: Result := 'Переменная используется без явного присваивания.';
  else Result := 'Подробности на www.shellcheck.net/wiki/SC' + Code.ToString;
  end;
end;

procedure InspectShell(const Body: string; Issues: TScriptIssues);
begin
  try
    // Placeholders are not Bash. Preserve offsets without sending any binding values.
    var Source := Body.Replace(#13#10,#10).Replace(#13,#10);
    var Masked := Source;
    UniqueString(Masked);
    for var M in TRegEx.Matches(Source,
      '\{\{(?:var\.[A-Za-z_][A-Za-z0-9_]*(?:\[\])?|host|user|port|server)\}\}',[roIgnoreCase]) do
      for var I := M.Index to M.Index+M.Length-1 do Masked[I] := 'x';
    var Root := TJSONObject.ParseJSONValue(RunShellCheck(Masked));
    try
      var Notes := Root.GetValue<TJSONArray>('comments');
      for var V in Notes do
      begin
        var Code := V.GetValue<Integer>('code');
        var Severity := V.GetValue<string>('level');
        var Level := siInfo;
        if Severity = 'error' then Level := siError
        else if Severity = 'warning' then Level := siWarning;
        Issues.Add(TScriptIssue.Create(Level,V.GetValue<Integer>('line'),
          V.GetValue<Integer>('column'),'SC' + Code.ToString,Explain(Code)));
      end;
    finally
      Root.Free;
    end;
  except
    on E: Exception do
      Issues.Add(TScriptIssue.Create(siWarning,0,0,'ShellCheck',
        'Bash не проверен. Проверьте установку и доступность ShellCheck.'));
  end;
end;

procedure InspectJSON(const Text: string; Issues: TScriptIssues);
begin
  var V := TJSONObject.ParseJSONValue(Text);
  if V = nil then
    Issues.Add(TScriptIssue.Create(siError,0,0,'JSON','Неверный синтаксис JSON.'));
  V.Free;
end;

function InspectScript(const Body: string; const Values: TScriptBindings;
  HaveValues: Boolean): TScriptReport;
begin
  var Issues := TScriptIssues.Create;
  try
    var Lang := ScriptLanguage(Body);
    var Rules := TScriptRuleFiles.Create;
    try
      Rules.CheckText(Body,Lang,Issues);
      CheckScriptVariables(Body,Values,HaveValues,Issues);
      if HaveValues then Rules.CheckValues(Body,Lang,Values,Issues)
      else Rules.CheckValues(Body,Lang,nil,Issues);
      if Lang = 'shell' then InspectShell(Body,Issues)
      else if (Lang = 'json') and not Body.Contains('{{') then InspectJSON(Body,Issues)
      else Issues.Add(TScriptIssue.Create(siInfo,0,0,'Шаблон',
        'Проверены шаблон и правила. Синтаксис языка не проверялся.'));
      Result := Issues.ToArray;
    finally
      Rules.Free;
    end;
  finally
    Issues.Free;
  end;
end;

function HasErrors(Issues: TScriptIssues): Boolean;
begin
  for var Issue in Issues do if Issue.Level = siError then Exit(True);
  Result := False;
end;

function CheckBeforeRun(const Body: string; const Contexts: TNTizginScriptRunContextArray;
  out Accepted: TNTizginScriptRunContextArray; out Report: TScriptReport): Boolean;
begin
  var Rules := TScriptRuleFiles.Create;
  var All := TScriptIssues.Create;
  var Local := TScriptIssues.Create;
  try
    var Lang := ScriptLanguage(Body);
    Rules.CheckText(Body,Lang,All);
    var Count := 0;
    SetLength(Accepted,Length(Contexts));
    if not HasErrors(All) then
      for var C in Contexts do
      begin
        Local.Clear;
        CheckScriptVariables(Body,C.Values,True,Local);
        Rules.CheckValues(Body,Lang,C.Values,Local);
        if Lang = 'json' then InspectJSON(ExpandScriptVariables(Body,C.Values),Local);
        if not HasErrors(Local) then
        begin
          Accepted[Count] := C;
          Inc(Count);
        end;
        for var Item in Local do
        begin
          var Row := Item;
          Row.MessageText := C.Server.DisplayName + ' · ' + Item.MessageText;
          if All.Count < 1000 then All.Add(Row)
          else if All.Count = 1000 then
            All.Add(TScriptIssue.Create(siInfo,0,0,'Лимит','Показана первая тысяча сообщений.'));
        end;
      end;
    SetLength(Accepted,Count);
    Report := All.ToArray;
    Result := Count > 0;
  finally
    Local.Free;
    All.Free;
    Rules.Free;
  end;
end;

end.
