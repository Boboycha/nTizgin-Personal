unit NTizgin.Scripts.VariableChecks;

interface

uses
  NTizgin.Scripts.Model, NTizgin.Scripts.CheckTypes;

procedure CheckScriptVariables(const Body: string;
  const Bindings: TArray<TNTizginScriptVariableBinding>;
  const HaveBindings: Boolean; const Issues: TScriptIssues);

implementation

uses
  System.SysUtils, System.RegularExpressions, NTizgin.Scripts.Declarations;

procedure CheckScriptVariables(const Body: string;
  const Bindings: TArray<TNTizginScriptVariableBinding>;
  const HaveBindings: Boolean; const Issues: TScriptIssues);
const
  // First alternative matches ValidateContext and SyncVariablesFromScript.
  // Consume only the prefix on failure so a later marker is still checked.
  Marker = '\{\{var\.([A-Za-z_][A-Za-z0-9_]*)(\[\])?\}\}|' +
           '\{\{[ \t]*(?i:var)\b';
var
  Missing: TArray<Boolean>;
  Defaults: TArray<TShellDefault>;
  Def: TNTizginScriptVariable;
  I, Cursor, Line, LineStart, Column: Integer;
  Name: string;
begin
  var Schema: TVarDeclarations;
  var Error: string;
  if not ReadDeclarations(Body,Schema,Line,Error) then
  begin
    Issues.Add(TScriptIssue.Create(siError,Line,1,'var.declaration',Error));
    Exit;
  end;
  if HaveBindings then
    for var D in Schema do
    begin
      var Found := False;
      for var Binding in Bindings do
        if SameText(Binding.VariableDef.Name,D.Name) then
        begin
          Found := True;
          if D.IsList<>Binding.VariableDef.IsList then
            Error := 'Форма значения не совпадает с объявлением'
          else if not DeclarationEnabled(D,Bindings) then Error := ''
          else
          begin
            var Value := Binding.Value;
            if Value='' then Value := D.Fallback;
            Error := DeclaredValueError(D,Value);
          end;
          if Error<>'' then
            Issues.Add(TScriptIssue.Create(siError,D.Line,1,'var.type',D.Name+' — '+Error));
          Break;
        end;
      if not Found then Issues.Add(TScriptIssue.Create(siError,D.Line,1,'var.undefined',
        D.Name+' — сохраните скрипт для обновления переменных'));
    end;
  if HaveBindings then
  begin
    SetLength(Missing, Length(Bindings));
    Defaults := ShellDefaults(Body);
    for I := 0 to High(Bindings) do
    begin
      Def := Bindings[I].VariableDef;
      if (Def.Decl.Line>0) or not Def.Required then Continue;
      // The editor body may have changed since the bindings were loaded.
      Def.ShellDefault := '';
      if not Def.IsList then
        for var D in Defaults do
          if SameText(D.Name, Def.Name) then
          begin
            Def.ShellDefault := D.Value;
            Break;
          end;
      Missing[I] := ScriptVariableValueIsEmpty(Def, Bindings[I].Value);
    end;
  end;

  Cursor := 1;
  LineStart := 1;
  Line := 1;
  for var M in TRegEx.Matches(Body, Marker) do
  begin
    while Cursor < M.Index do
    begin
      if CharInSet(Body[Cursor], [#13, #10]) then
      begin
        if (Body[Cursor] = #13) and (Body[Cursor + 1] = #10) then
          Inc(Cursor);
        Inc(Line);
        LineStart := Cursor + 1;
      end;
      Inc(Cursor);
    end;
    Column := M.Index - LineStart + 1;
    if not M.Value.EndsWith('}}') then
    begin
      Issues.Add(TScriptIssue.Create(siError, Line, Column, 'var.syntax',
        'Неверный маркер переменной. Ожидается {{var.NAME}} или {{var.NAME[]}}.'));
      Continue;
    end;
    if not HaveBindings then Continue;

    Name := M.Groups[1].Value;
    I := 0;
    while (I < Length(Bindings)) and
      not SameText(Bindings[I].VariableDef.Name, Name) do Inc(I);
    if I = Length(Bindings) then
    begin
      Issues.Add(TScriptIssue.Create(siError, Line, Column, 'var.undefined',
        'Для переменной нет определения.'));
      Continue;
    end;
    if Bindings[I].VariableDef.IsList <> M.Value.EndsWith('[]}}') then
      if Bindings[I].VariableDef.IsList then
        Issues.Add(TScriptIssue.Create(siError, Line, Column, 'var.list',
          'Для списочной переменной нужны скобки [] после имени.'))
      else
        Issues.Add(TScriptIssue.Create(siError, Line, Column, 'var.scalar',
          'Обычная переменная не поддерживает скобки [].'));
    if Missing[I] then
    begin
      Issues.Add(TScriptIssue.Create(siError, Line, Column, 'var.required',
        'Не задано значение обязательной переменной.'));
      Missing[I] := False;
    end;
  end;

  // The runner checks required bindings even without a template reference.
  for I := 0 to High(Missing) do
    if Missing[I] then
      Issues.Add(TScriptIssue.Create(siError, 0, 0, 'var.required',
        'Не задано значение обязательной переменной.'));
end;

end.
