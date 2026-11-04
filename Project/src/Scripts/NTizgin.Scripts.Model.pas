unit NTizgin.Scripts.Model;

interface

uses
  System.Classes, System.SysUtils, System.StrUtils, System.JSON,
  System.Generics.Collections,
  NTizgin.Servers.Model;

type
  TScriptVariableScope = (svsGlobal, svsPerServer);

  TNTizginScript = record
    Id: Integer;
    Name: string;
    Body: string;
    Created: TDateTime;
    function DisplayName: string;
  end;

  TNTizginScriptVariable = record
    Id: Integer;
    ScriptId: Integer;
    Name: string;
    LabelText: string;
    DefaultValue: string;
    Required: Boolean;
    IsList: Boolean;
    IsSecret: Boolean;
    Scope: TScriptVariableScope;
    SortOrder: Integer;
    function DisplayLabel: string;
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

function ScriptVariableScopeToDb(AValue: TScriptVariableScope): string;
function ScriptVariableScopeFromDb(const AValue: string): TScriptVariableScope;
function EncodeScriptVariableList(const AValues: TArray<string>): string;
function DecodeScriptVariableList(const AValue: string): TArray<string>;
function ScriptVariableValueIsEmpty(const AVariable: TNTizginScriptVariable;
  const AValue: string): Boolean;
function ExpandScriptVariables(const AText: string;
  const AValues: TArray<TNTizginScriptVariableBinding>): string;

implementation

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
    Exit(Trim(AValue) = '');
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
  Result := AText;
  for Binding in AValues do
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
