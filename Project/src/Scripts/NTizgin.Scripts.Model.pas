unit NTizgin.Scripts.Model;

interface

uses
  System.Classes, System.SysUtils, System.StrUtils, System.JSON,
  System.Generics.Collections,
  NTizgin.Servers.Model, NTizgin.Scripts.Declarations;

type
  TScriptVariableScope = (svsGlobal, svsPerServer);

  // Ordinals are stored in script_shell_history. Append new modes only.
  TScriptHistoryMode = (shmAuto, shmTitle, shmMarked, shmNone, shmCommands);

  TNTizginScript = record
    Id: Integer;
    Name: string;
    Body: string;
    ResultFormat: string;
    HistoryMode: TScriptHistoryMode;
    Created: TDateTime;
    function DisplayName: string;
  end;

  TNTizginScriptVariable = record
    Id: Integer;
    ScriptId: Integer;
    Name: string;
    LabelText: string;
    DefaultValue: string;
    Decl: TVarDeclaration;
    ShellDefault: string; // Derived from the current body, never persisted.
    Required: Boolean;
    IsList: Boolean;
    IsSecret: Boolean;
    Scope: TScriptVariableScope;
    SortOrder: Integer;
    function DisplayLabel: string;
    function DisplayDefault(out Source: string): string;
  end;

  TNTizginScriptVariableValue = record
    ScriptId: Integer;
    VariableId: Integer;
    ServerId: Integer;
    Value: string;
  end;

  TNTizginScriptVariableBinding = record
    VariableDef: TNTizginScriptVariable;
    Value: string;
  end;

  TNTizginScriptRunContext = record
    Server: TLocalServer;
    Values: TArray<TNTizginScriptVariableBinding>;
  end;

  TNTizginScriptArray = TArray<TNTizginScript>;
  TNTizginScriptVariableArray = TArray<TNTizginScriptVariable>;
  TNTizginScriptVariableValueArray = TArray<TNTizginScriptVariableValue>;
  TNTizginScriptRunContextArray = TArray<TNTizginScriptRunContext>;

  TShellDefault = record
    Name, Value: string;
    Offset, Count: Integer;
  end;

function ScriptHistoryCaption(Mode: TScriptHistoryMode): string;
function ShellDefaults(const Body: string): TArray<TShellDefault>;
function ScriptVariableScopeToDb(AValue: TScriptVariableScope): string;
function ScriptVariableScopeFromDb(const AValue: string): TScriptVariableScope;
function EncodeScriptVariableList(const AValues: TArray<string>): string;
function DecodeScriptVariableList(const AValue: string): TArray<string>;
function ScriptVariableValueIsEmpty(const AVariable: TNTizginScriptVariable;
  const AValue: string): Boolean;
function ExpandScriptVariables(const AText: string;
  const AValues: TArray<TNTizginScriptVariableBinding>): string;

function CommonScriptVariables(const Contexts: TNTizginScriptRunContextArray): TNTizginScriptRunContext;
function MaskScriptSecrets(const Text: string; const Context: TNTizginScriptRunContext): string;

procedure ApplyDeclaration(var V: TNTizginScriptVariable; const D: TVarDeclaration);
function DeclarationEnabled(const D: TVarDeclaration;
  const Bindings: TArray<TNTizginScriptVariableBinding>): Boolean;
function DeclaredValueError(const D: TVarDeclaration; const Value: string): string;

implementation

uses System.RegularExpressions, NTizgin.App.Language;

procedure ApplyDeclaration(var V: TNTizginScriptVariable; const D: TVarDeclaration);
begin
  V.Decl := D;
  V.IsList := D.IsList;
  V.IsSecret := V.IsSecret or (D.Kind='password') or D.SessionOnly;
  V.Required := D.Required and (D.Condition='');
  if D.Caption<>'' then V.LabelText := D.Caption;
  V.DefaultValue := D.Fallback;
  if V.IsSecret or D.SessionOnly then V.ShellDefault := '';
end;

function DeclarationEnabled(const D: TVarDeclaration;
  const Bindings: TArray<TNTizginScriptVariableBinding>): Boolean;
begin
  if D.Condition='' then Exit(True);
  for var Clause in D.Condition.Split(['|']) do
  begin
    var Pair := Clause.Split([':']);
    for var B in Bindings do
      if SameText(B.VariableDef.Name,Pair[0]) then
      begin
        var Value := B.Value;
        if Value='' then
        begin
          var Source: string;
          Value := B.VariableDef.DisplayDefault(Source);
        end;
        if B.VariableDef.Decl.Kind='bool' then
        begin
          Value := BoolValue(Value);
          Pair[1] := BoolValue(Pair[1]);
        end;
        if Value=Pair[1] then Exit(True);
      end;
  end;
  Result := False;
end;

function DeclaredValueError(const D: TVarDeclaration; const Value: string): string;
begin
  Result := '';
  if D.Kind='' then Exit;
  var Items: TArray<string>;
  if D.IsList then Items := DecodeScriptVariableList(Value)
  else Items := [Value];
  var Present := False;
  for var I := 0 to High(Items) do
  begin
    if Items[I].Trim<>'' then Present := True;
    Result := D.ErrorFor(Items[I]);
    if (Result<>'') and D.IsList then Result := Format('Элемент %d. %s',[I+1,Result]);
    if Result<>'' then Exit;
  end;
  if D.Required and not Present then Result := 'Обязательное значение';
end;


function ScriptHistoryCaption(Mode: TScriptHistoryMode): string;
begin
  case Mode of
    shmAuto: Result := UiText('Авто · простые команды или название');
    shmCommands: Result := UiText('Только команды');
    shmTitle: Result := UiText('Только название скрипта');
    shmMarked: Result := UiText('Только отмеченные · # @history');
    shmNone: Result := UiText('Не сохранять');
  else
    Result := '';
  end;
end;

function TNTizginScriptVariable.DisplayDefault(out Source: string): string;
begin
  Source := 'default';
  Result := DefaultValue;
  if (Result = '') and not IsList and (ShellDefault <> '') then
  begin
    Result := ShellDefault;
    Source := 'из скрипта';
  end;
end;

function ShellDefaults(const Body: string): TArray<TShellDefault>;
const
  // Match whole assignments only. Never evaluate a shell expression.
  Pattern = '(?m)^[ \t]*([A-Za-z_][A-Za-z0-9_]*)=(("?)\$\{\1:-([a-zA-Z0-9_./,:+@%-]+)\}\3)[ \t]*(?:[ \t]#[^\r\n]*)?\r?$';
  // A here-document may contain Python, SQL or arbitrary text. Only treat
  // the body of a quoted shell launcher as another shell script.
  HereDoc = '(?m)^[ \t]*([^#\s][^\r\n]*?)<<-?[ \t]*([''"]?)([a-zA-Z_][a-zA-Z0-9_]*)\2[ \t]*\r?$';
var
  Items: TList<TShellDefault>;
  Seen: TDictionary<string, TShellDefault>;
  D, Prev: TShellDefault;
begin
  Result := nil;
  if not Body.Contains(':-') then Exit;
  var Header := Body.TrimLeft;
  if Header.StartsWith('#!') and not TRegEx.IsMatch(Header,
    '^#![ \t]*(?:/[^ \t\r\n]*/)?(?:env[ \t]+)?(?:bash|sh)(?:\s|$)') then Exit;
  if Header.StartsWith('{') or Header.StartsWith('[') or
    TRegEx.IsMatch(Header, '(?i)^(?:select|insert|update|import|from)\s') then Exit;

  Items := TList<TShellDefault>.Create;
  Seen := TDictionary<string, TShellDefault>.Create;
  try
    var Docs := TRegEx.Matches(Body, HereDoc);
    var NextDoc := 0;
    var SkipUntil := 0;
    for var M in TRegEx.Matches(Body, Pattern) do
    begin
      while (NextDoc < Docs.Count) and (Docs[NextDoc].Index < M.Index) do
      begin
        var Doc := Docs[NextDoc];
        Inc(NextDoc);
        if Doc.Index < SkipUntil then Continue;
        if (Doc.Groups[2].Value <> '') and TRegEx.IsMatch(Doc.Groups[1].Value,
          '^\s*(?:sudo\s+)?(?:/bin/)?(?:bash|sh)(?:\s+-s)?\s*$') then Continue;
        var Stop := TRegEx.Create( '(?m)^\t*' + Doc.Groups[3].Value +
          '\r?$').Match(Body, Doc.Index + Doc.Length);
        if not Stop.Success then begin SkipUntil := MaxInt; Break; end;
        SkipUntil := Stop.Index + Stop.Length;
      end;
      if M.Index < SkipUntil then Continue;
      D.Name := M.Groups[1].Value;
      D.Value := M.Groups[4].Value;
      D.Offset := M.Groups[2].Index;
      D.Count := M.Groups[2].Length;
      Items.Add(D);
      // Bash names are case-sensitive, catalog names are not.
      var Key := UpperCase(D.Name);
      if Seen.TryGetValue(Key, Prev) and
        ((Prev.Name <> D.Name) or (Prev.Value <> D.Value)) then
        D.Value := '';
      Seen.AddOrSetValue(Key, D);
    end;
    for var I := Items.Count - 1 downto 0 do
      if Seen[UpperCase(Items[I].Name)].Value = '' then Items.Delete(I);
    Result := Items.ToArray;
  finally
    Seen.Free;
    Items.Free;
  end;
end;

function ApplyShellOverrides(const Body: string;
  const Bindings: TArray<TNTizginScriptVariableBinding>): string;
begin
  Result := Body;
  if (Length(Bindings) = 0) or not Body.Contains(':-') then Exit;
  var Defaults := ShellDefaults(Body);
  for var I := High(Defaults) downto 0 do
    for var B in Bindings do
      if not B.VariableDef.IsList and (B.Value <> '') and
        SameText(Defaults[I].Name, B.VariableDef.Name) then
      begin
        // Quote a literal, including apostrophes. Split braces so the later
        // template pass cannot expand markers supplied in a value.
        var Literal := #39 + B.Value.Replace(#39, #39 + '\' + #39#39)
          .Replace('{', '{' + #39#39) + #39;
        Delete(Result, Defaults[I].Offset, Defaults[I].Count);
        Insert(Literal, Result, Defaults[I].Offset);
        Break;
      end;
end;

function CommonScriptVariables(const Contexts: TNTizginScriptRunContextArray): TNTizginScriptRunContext;
var
  Candidate, Other: TNTizginScriptVariableBinding;
  I, N: Integer;
  Matches: Boolean;
begin
  Result := Default(TNTizginScriptRunContext);
  if Length(Contexts) = 0 then Exit;
  SetLength(Result.Values, Length(Contexts[0].Values));
  N := 0;
  for Candidate in Contexts[0].Values do
  begin
    if Candidate.VariableDef.Scope <> svsGlobal then Continue;
    Matches := True;
    for I := 1 to High(Contexts) do
    begin
      Matches := False;
      for Other in Contexts[I].Values do
        if SameText(Other.VariableDef.Name, Candidate.VariableDef.Name) then
        begin
          Matches := (Other.VariableDef.Scope = svsGlobal) and
            (Other.VariableDef.IsList = Candidate.VariableDef.IsList) and
            (Other.VariableDef.IsSecret = Candidate.VariableDef.IsSecret) and
            (Other.Value = Candidate.Value);
          Break;
        end;
      if not Matches then Break;
    end;
    if Matches then
    begin
      Result.Values[N] := Candidate;
      Inc(N);
    end;
  end;
  SetLength(Result.Values, N);
end;

function MaskScriptSecrets(const Text: string; const Context: TNTizginScriptRunContext): string;
var
  Binding: TNTizginScriptVariableBinding;
  Item: string;
  Mask: TBytes;
  Builder: TStringBuilder;
  I, Start: Integer;

  procedure Mark(const Value: string);
  var P: Integer;
  begin
    if Value = '' then Exit;
    P := Pos(Value, Text);
    while P > 0 do
    begin
      if Mask = nil then SetLength(Mask, Length(Text));
      FillChar(Mask[P-1], Length(Value), 1);
      P := PosEx(Value, Text, P+1);
    end;
  end;

begin
  Result := Text;
  if Text = '' then Exit;
  // Mark ranges before replacing so overlapping values cannot expose a suffix.
  for Binding in Context.Values do
    if Binding.VariableDef.IsSecret then
    begin
      Mark(Binding.Value);
      if Binding.VariableDef.IsList then
        for Item in DecodeScriptVariableList(Binding.Value) do Mark(Item);
    end;
  if Mask = nil then Exit;
  Builder := TStringBuilder.Create;
  try
    I := 0;
    while I < Length(Mask) do
    begin
      Start := I;
      while (I < Length(Mask)) and (Mask[I] = 0) do Inc(I);
      if I > Start then Builder.Append(Copy(Text, Start+1, I-Start));
      if I = Length(Mask) then Break;
      Builder.Append('<redacted>');
      while (I < Length(Mask)) and (Mask[I] <> 0) do Inc(I);
    end;
    Result := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

function TNTizginScript.DisplayName: string;
begin
  Result := Trim(Name);
  if Result = '' then
    Result := 'Script';
end;

function TNTizginScriptVariable.DisplayLabel: string;
begin
  Result := Trim(LabelText);
  if Result = '' then
    Result := Name;
end;

function ScriptVariableScopeToDb(AValue: TScriptVariableScope): string;
begin
  if AValue = svsPerServer then
    Result := 'per_server'
  else
    Result := 'global';
end;

function EncodeScriptVariableList(const AValues: TArray<string>): string;
var
  Json: TJSONArray;
  Value: string;
begin
  Json := TJSONArray.Create;
  try
    for Value in AValues do
      Json.AddElement(TJSONString.Create(Value));
    Result := Json.ToJSON;
  finally
    Json.Free;
  end;
end;

function DecodeScriptVariableList(const AValue: string): TArray<string>;
var
  JsonValue: TJSONValue;
  Json: TJSONArray;
  I: Integer;
begin
  SetLength(Result, 0);
  if Trim(AValue) = '' then
    Exit;
  JsonValue := TJSONObject.ParseJSONValue(AValue);
  if not (JsonValue is TJSONArray) then
  begin
    JsonValue.Free;
    SetLength(Result, 1);
    Result[0] := AValue;
    Exit;
  end;
  Json := TJSONArray(JsonValue);
  try
    SetLength(Result, Json.Count);
    for I := 0 to Json.Count - 1 do
      Result[I] := Json.Items[I].Value;
  finally
    Json.Free;
  end;
end;

function ScriptVariableValueIsEmpty(const AVariable: TNTizginScriptVariable;
  const AValue: string): Boolean;
var
  Values: TArray<string>;
  Value: string;
begin
  if not AVariable.IsList then
    Exit((Trim(AValue) = '') and (AVariable.ShellDefault = ''));
  Values := DecodeScriptVariableList(AValue);
  for Value in Values do
    if Trim(Value) <> '' then
      Exit(False);
  Result := True;
end;

function ExpandScriptVariables(const AText: string;
  const AValues: TArray<TNTizginScriptVariableBinding>): string;
var
  Binding: TNTizginScriptVariableBinding;
  Lines, Expanded: TStringList;
  Values: TArray<string>;
  Marker, Line, Value: string;
begin
  var Effective := Copy(AValues);
  for var I := 0 to High(Effective) do
    if not DeclarationEnabled(Effective[I].VariableDef.Decl,AValues) then
      Effective[I].Value := ''
    else if Effective[I].Value='' then
      Effective[I].Value := Effective[I].VariableDef.Decl.Fallback;
  Result := ApplyShellOverrides(AText, Effective);
  for Binding in Effective do
  begin
    if Binding.VariableDef.IsList then
    begin
      Marker := '{{var.' + Binding.VariableDef.Name + '[]}}';
      Values := DecodeScriptVariableList(Binding.Value);
      Lines := TStringList.Create;
      Expanded := TStringList.Create;
      try
        Lines.Text := Result.Replace(#13#10, #10).Replace(#13, #10);
        for Line in Lines do
          if ContainsText(Line, Marker) then
          begin
            for Value in Values do
              Expanded.Add(StringReplace(Line, Marker, Value,
                [rfReplaceAll, rfIgnoreCase]));
          end
          else
            Expanded.Add(Line);
        Result := Expanded.Text;
      finally
        Expanded.Free;
        Lines.Free;
      end;
    end
    else
      Result := StringReplace(Result,
        '{{var.' + Binding.VariableDef.Name + '}}', Binding.Value,
        [rfReplaceAll, rfIgnoreCase]);
  end;
end;

function ScriptVariableScopeFromDb(const AValue: string): TScriptVariableScope;
begin
  if SameText(Trim(AValue), 'per_server') then
    Result := svsPerServer
  else
    Result := svsGlobal;
end;

end.
