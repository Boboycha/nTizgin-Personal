unit NTizgin.Scripts.Repository;

interface

uses
  System.SysUtils, System.Generics.Collections, NTizgin.Scripts.Declarations, FireDAC.Comp.Client, NTizgin.Database.Local,
  NTizgin.Scripts.Model;

type
  ENTizginScriptsError = class(Exception);

  TNTizginScriptsRepository = class
  private
    FDatabase: TNTizginLocalDatabase;
    FSessionIds: TDictionary<Integer,Integer>;
    FSession: TDictionary<string,string>;
    function Connection: TFDConnection;
    function NewQuery: TFDQuery;
    function LastInsertId: Integer;
    procedure FillScript(AQuery: TFDQuery; out AScript: TNTizginScript);
    procedure FillVariable(AQuery: TFDQuery; out AVariable: TNTizginScriptVariable);
    procedure FillVariableValue(AQuery: TFDQuery; out AValue: TNTizginScriptVariableValue);
  public
    constructor Create(ADatabase: TNTizginLocalDatabase);
    destructor Destroy; override;
    procedure ClearSession;
    function LoadScripts: TNTizginScriptArray;
    function LoadScript(AId: Integer): TNTizginScript;
    procedure SaveScript(var AScript: TNTizginScript);
    procedure SaveHistoryMode(AId: Integer; Mode: TScriptHistoryMode);
    procedure SaveResultFormat(AId: Integer; const ADefinition: string);
    procedure DeleteScript(AId: Integer);

    function LoadVariables(AScriptId: Integer): TNTizginScriptVariableArray;
    function LoadScriptVariables(const AScript: TNTizginScript): TNTizginScriptVariableArray;
    function LoadVariable(AId: Integer): TNTizginScriptVariable;
    procedure SaveVariable(var AVariable: TNTizginScriptVariable);
    procedure DeleteVariable(AVariableId: Integer);
    function LoadValues(AScriptId, AServerId: Integer): TNTizginScriptVariableValueArray;
    function LoadValue(AScriptId, AVariableId, AServerId: Integer): string;
    procedure SaveValues(AScriptId, AServerId: Integer; const Changes: TNTizginScriptVariableValueArray);
    procedure SaveValue(AScriptId, AVariableId, AServerId: Integer; const AValue: string);
  end;

implementation

uses
  Data.DB, FireDAC.Stan.Param, System.RegularExpressions;

constructor TNTizginScriptsRepository.Create(ADatabase: TNTizginLocalDatabase);
begin
  inherited Create;
  if ADatabase = nil then
    raise ENTizginScriptsError.Create('Локальная база не инициализирована.');
  FDatabase := ADatabase;
  FSessionIds := TDictionary<Integer,Integer>.Create;
  FSession := TDictionary<string,string>.Create;
end;

destructor TNTizginScriptsRepository.Destroy;
begin
  FSession.Free;
  FSessionIds.Free;
  inherited;
end;

procedure TNTizginScriptsRepository.ClearSession;
begin
  FSession.Clear;
end;

function SessionKey(ScriptId,VariableId,ServerId: Integer): string;
begin
  Result := Format('%d/%d/%d',[ScriptId,VariableId,ServerId]);
end;

function TNTizginScriptsRepository.Connection: TFDConnection;
begin
  Result := FDatabase.Connection;
end;

function TNTizginScriptsRepository.NewQuery: TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := Connection;
end;

function TNTizginScriptsRepository.LastInsertId: Integer;
var
  Query: TFDQuery;
begin
  Query := NewQuery;
  try
    Query.SQL.Text := 'SELECT last_insert_rowid()';
    Query.Open;
    Result := Query.Fields[0].AsInteger;
  finally
    Query.Free;
  end;
end;

procedure TNTizginScriptsRepository.FillScript(AQuery: TFDQuery;
  out AScript: TNTizginScript);
begin
  AScript := Default(TNTizginScript);
  AScript.Id := AQuery.FieldByName('id').AsInteger;
  AScript.Name := AQuery.FieldByName('name').AsWideString;
  AScript.ResultFormat := AQuery.FieldByName('result_format').AsWideString;
  var Mode := AQuery.FieldByName('history_mode');
  // An unknown future mode must not start recording commands.
  if not Mode.IsNull and (Mode.AsLargeInt >= Ord(Low(TScriptHistoryMode))) and
    (Mode.AsLargeInt <= Ord(High(TScriptHistoryMode))) then
    AScript.HistoryMode := TScriptHistoryMode(Mode.AsInteger)
  else
    AScript.HistoryMode := shmNone;
  AScript.Body := AQuery.FieldByName('body').AsWideString;
  if not AQuery.FieldByName('created').IsNull then
    AScript.Created := AQuery.FieldByName('created').AsFloat;
end;

procedure TNTizginScriptsRepository.FillVariable(AQuery: TFDQuery;
  out AVariable: TNTizginScriptVariable);
begin
  AVariable := Default(TNTizginScriptVariable);
  AVariable.Id := AQuery.FieldByName('id').AsInteger;
  AVariable.ScriptId := AQuery.FieldByName('script_id').AsInteger;
  AVariable.Name := AQuery.FieldByName('name').AsWideString;
  AVariable.LabelText := AQuery.FieldByName('label').AsWideString;
  AVariable.DefaultValue := AQuery.FieldByName('default_value').AsWideString;
  AVariable.Required := AQuery.FieldByName('required').AsInteger <> 0;
  AVariable.IsList := AQuery.FieldByName('is_list').AsInteger <> 0;
  AVariable.IsSecret := AQuery.FieldByName('is_secret').AsInteger <> 0;
  AVariable.Scope := ScriptVariableScopeFromDb(AQuery.FieldByName('scope').AsString);
  AVariable.SortOrder := AQuery.FieldByName('sort_order').AsInteger;
end;

procedure TNTizginScriptsRepository.FillVariableValue(AQuery: TFDQuery;
  out AValue: TNTizginScriptVariableValue);
begin
  AValue := Default(TNTizginScriptVariableValue);
  AValue.ScriptId := AQuery.FieldByName('script_id').AsInteger;
  AValue.VariableId := AQuery.FieldByName('variable_id').AsInteger;
  AValue.ServerId := AQuery.FieldByName('server_id').AsInteger;
  AValue.Value := AQuery.FieldByName('value').AsWideString;
end;

function TNTizginScriptsRepository.LoadScripts: TNTizginScriptArray;
var
  Query: TFDQuery;
  Count: Integer;
begin
  Query := NewQuery;
  try
    Query.FormatOptions.StrsTrim := False; // Keep script whitespace identical to the editor.
    Query.SQL.Text := 'SELECT id, name, body, created, (SELECT mode FROM script_shell_history WHERE script_id=scripts.id) history_mode, (SELECT definition FROM script_result_formats WHERE script_id=scripts.id) result_format FROM scripts ORDER BY name';
    Query.Open;
    SetLength(Result, 0);
    Count := 0;
    while not Query.Eof do
    begin
      SetLength(Result, Count + 1);
      FillScript(Query, Result[Count]);
      Inc(Count);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

function TNTizginScriptsRepository.LoadScript(AId: Integer): TNTizginScript;
var
  Query: TFDQuery;
begin
  Query := NewQuery;
  try
    Query.FormatOptions.StrsTrim := False; // Keep script whitespace identical to the editor.
    Query.SQL.Text := 'SELECT id, name, body, created, (SELECT mode FROM script_shell_history WHERE script_id=scripts.id) history_mode, (SELECT definition FROM script_result_formats WHERE script_id=scripts.id) result_format FROM scripts WHERE id = :id';
    Query.ParamByName('id').AsInteger := AId;
    Query.Open;
    if Query.Eof then
      raise ENTizginScriptsError.CreateFmt('Скрипт #%d не найден.', [AId]);
    FillScript(Query, Result);
  finally
    Query.Free;
  end;
end;

procedure TNTizginScriptsRepository.SaveResultFormat(AId: Integer;
  const ADefinition: string);
var
  Q: TFDQuery;
begin
  Q := NewQuery;
  try
    if ADefinition = '' then
      Q.SQL.Text := 'DELETE FROM script_result_formats WHERE script_id=:id'
    else
    begin
      Q.SQL.Text := 'INSERT OR REPLACE INTO script_result_formats(script_id, definition) VALUES(:id,:definition)';
      Q.ParamByName('definition').AsWideString := ADefinition;
    end;
    Q.ParamByName('id').AsInteger := AId;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TNTizginScriptsRepository.SaveHistoryMode(AId: Integer; Mode: TScriptHistoryMode);
begin
  var Query := NewQuery;
  try
    Query.SQL.Text := 'INSERT OR REPLACE INTO script_shell_history(script_id, mode) ' +
      'SELECT id, :mode FROM scripts WHERE id = :id';
    Query.ParamByName('id').AsInteger := AId;
    Query.ParamByName('mode').AsInteger := Ord(Mode);
    Query.ExecSQL;
    if Query.RowsAffected = 0 then
      raise Exception.Create('Скрипт не найден');
  finally
    Query.Free;
  end;
end;

procedure TNTizginScriptsRepository.SaveScript(var AScript: TNTizginScript);
var
  Query: TFDQuery;
  Id: Integer;
  OwnTransaction: Boolean;
begin
  AScript.Name := Trim(AScript.Name);
  if AScript.Name = '' then
    AScript.Name := 'Script';
  if AScript.Created = 0 then
    AScript.Created := Now;
  Query := NewQuery;
  try
    Query.FormatOptions.StrsTrim := False; // Keep script whitespace identical to the editor.
    if AScript.Id = 0 then
      Query.SQL.Text := 'INSERT INTO scripts (name, body, created) VALUES (:name, :body, :created)'
    else
    begin
      Query.SQL.Text := 'UPDATE scripts SET name = :name, body = :body, created = :created WHERE id = :id';
      Query.ParamByName('id').AsInteger := AScript.Id;
    end;
    Query.ParamByName('name').AsWideString := AScript.Name;
    Query.ParamByName('body').AsWideString := AScript.Body;
    Query.ParamByName('created').AsFloat := AScript.Created;
    OwnTransaction := not Connection.InTransaction;
    if OwnTransaction then Connection.StartTransaction;
    try
      Query.ExecSQL;
      Id := AScript.Id;
      if Id = 0 then Id := LastInsertId;
      SaveHistoryMode(Id, AScript.HistoryMode);
      SaveResultFormat(Id, AScript.ResultFormat);
      if OwnTransaction then Connection.Commit;
      AScript.Id := Id;
    except
      if OwnTransaction then Connection.Rollback;
      raise;
    end;
  finally
    Query.Free;
  end;
end;

procedure TNTizginScriptsRepository.DeleteScript(AId: Integer);
var
  Query: TFDQuery;
begin
  Query := NewQuery;
  try
    Query.SQL.Text := 'DELETE FROM scripts WHERE id = :id';
    Query.ParamByName('id').AsInteger := AId;
    Query.ExecSQL;
  finally
    Query.Free;
  end;
end;

function TNTizginScriptsRepository.LoadVariables(AScriptId: Integer): TNTizginScriptVariableArray;
var
  Query: TFDQuery;
  Count: Integer;
begin
  Query := NewQuery;
  try
    Query.SQL.Text := 'SELECT * FROM script_variables WHERE script_id = :script_id ORDER BY sort_order, id';
    Query.ParamByName('script_id').AsInteger := AScriptId;
    Query.Open;
    SetLength(Result, 0);
    Count := 0;
    while not Query.Eof do
    begin
      SetLength(Result, Count + 1);
      FillVariable(Query, Result[Count]);
      Inc(Count);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

function TNTizginScriptsRepository.LoadScriptVariables(
  const AScript: TNTizginScript): TNTizginScriptVariableArray;
var
  V: TNTizginScriptVariable;
  Index: Integer;
begin
  Result := LoadVariables(AScript.Id);
  if AScript.Id <= 0 then Exit;
  for var D in ShellDefaults(AScript.Body) do
  begin
    Index := 0;
    while (Index < Length(Result)) and not SameText(Result[Index].Name, D.Name) do
      Inc(Index);
    if Index = Length(Result) then
    begin
      V := Default(TNTizginScriptVariable);
      V.ScriptId := AScript.Id;
      V.Name := D.Name;
      V.IsSecret := TRegEx.IsMatch(D.Name, '(?i)(password|passwd|secret|token|api_?key|private_?key|(^|_)pwd($|_))');
      V.SortOrder := Index + 1;
      SaveVariable(V);
      SetLength(Result, Index + 1);
      Result[Index] := V;
    end;
    if not Result[Index].IsList then Result[Index].ShellDefault := D.Value;
  end;
  // Declarations describe this revision only. Preserve manual settings in the DB.
  var Schema: TVarDeclarations;
  var Line: Integer;
  var Error: string;
  if not ReadDeclarations(AScript.Body,Schema,Line,Error) then
    raise ENTizginScriptsError.CreateFmt('@var (%d) %s',[Line,Error]);
  for var Id in FSessionIds.Keys.ToArray do
    if FSessionIds[Id]=AScript.Id then FSessionIds.Remove(Id);
  for var D in Schema do
  begin
    Index := 0;
    while (Index<Length(Result)) and not SameText(Result[Index].Name,D.Name) do Inc(Index);
    if Index=Length(Result) then
    begin
      V := Default(TNTizginScriptVariable);
      V.Name := D.Name;
      V.ScriptId := AScript.Id;
      V.SortOrder := Index+1;
      V.IsList := D.IsList;
      V.IsSecret := D.Kind='password';
      SaveVariable(V);
      Result := Result+[V];
    end;
    ApplyDeclaration(Result[Index],D);
    if D.SessionOnly then FSessionIds.AddOrSetValue(Result[Index].Id,AScript.Id);
  end;
  if Length(Schema)>0 then
  begin
    // Stable header order, followed by any manually defined variables.
    var Ordered := Copy(Result);
    Index := 0;
    for var D in Schema do
      for var Entry in Result do
        if Entry.Decl.Line=D.Line then
        begin
          Ordered[Index] := Entry;
          Inc(Index);
          Break;
        end;
    for var Entry in Result do
      if Entry.Decl.Line=0 then
      begin
        Ordered[Index] := Entry;
        Inc(Index);
      end;
    Result := Ordered;
  end;
end;

function TNTizginScriptsRepository.LoadVariable(AId: Integer): TNTizginScriptVariable;
var
  Query: TFDQuery;
begin
  Query := NewQuery;
  try
    Query.SQL.Text := 'SELECT * FROM script_variables WHERE id = :id';
    Query.ParamByName('id').AsInteger := AId;
    Query.Open;
    if Query.Eof then
      raise ENTizginScriptsError.CreateFmt('Переменная #%d не найдена.', [AId]);
    FillVariable(Query, Result);
  finally
    Query.Free;
  end;
end;

procedure TNTizginScriptsRepository.SaveVariable(var AVariable: TNTizginScriptVariable);
var
  Query: TFDQuery;
begin
  AVariable.Name := Trim(AVariable.Name);
  if AVariable.Name = '' then
    raise ENTizginScriptsError.Create('Имя переменной обязательно.');
  if AVariable.LabelText = '' then
    AVariable.LabelText := AVariable.Name;
  Query := NewQuery;
  try
    if AVariable.Id = 0 then
      Query.SQL.Text := 'INSERT INTO script_variables (script_id, name, label, var_type, default_value, required, is_list, is_secret, scope, sort_order) VALUES (:script_id, :name, :label, ''string'', :default_value, :required, :is_list, :is_secret, :scope, :sort_order)'
    else
    begin
      Query.SQL.Text := 'UPDATE script_variables SET name=:name, label=:label, var_type=''string'', default_value=:default_value, required=:required, is_list=:is_list, is_secret=:is_secret, scope=:scope, sort_order=:sort_order WHERE id=:id';
      Query.ParamByName('id').AsInteger := AVariable.Id;
    end;
    Query.ParamByName('script_id').AsInteger := AVariable.ScriptId;
    Query.ParamByName('name').AsWideString := AVariable.Name;
    Query.ParamByName('label').AsWideString := AVariable.LabelText;
    Query.ParamByName('default_value').AsWideString := AVariable.DefaultValue;
    Query.ParamByName('required').AsInteger := Ord(AVariable.Required);
    Query.ParamByName('is_list').AsInteger := Ord(AVariable.IsList);
    Query.ParamByName('is_secret').AsInteger := Ord(AVariable.IsSecret);
    Query.ParamByName('scope').AsString := ScriptVariableScopeToDb(AVariable.Scope);
    Query.ParamByName('sort_order').AsInteger := AVariable.SortOrder;
    Query.ExecSQL;
    if AVariable.Id = 0 then
      AVariable.Id := LastInsertId;
  finally
    Query.Free;
  end;
end;

procedure TNTizginScriptsRepository.DeleteVariable(AVariableId: Integer);
var
  Query: TFDQuery;
begin
  Query := NewQuery;
  try
    Query.SQL.Text := 'DELETE FROM script_variables WHERE id = :id';
    Query.ParamByName('id').AsInteger := AVariableId;
    Query.ExecSQL;
  finally
    Query.Free;
  end;
end;

function TNTizginScriptsRepository.LoadValues(AScriptId, AServerId: Integer): TNTizginScriptVariableValueArray;
var
  Query: TFDQuery;
  Count: Integer;
begin
  Query := NewQuery;
  try
    Query.SQL.Text := 'SELECT * FROM script_variable_values WHERE script_id = :script_id AND server_id = :server_id';
    Query.ParamByName('script_id').AsInteger := AScriptId;
    Query.ParamByName('server_id').AsInteger := AServerId;
    Query.Open;
    SetLength(Result, 0);
    Count := 0;
    while not Query.Eof do
    begin
      SetLength(Result, Count + 1);
      FillVariableValue(Query, Result[Count]);
      Inc(Count);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

function TNTizginScriptsRepository.LoadValue(AScriptId, AVariableId, AServerId: Integer): string;
var
  Query: TFDQuery;
begin
  Result := '';
  if FSessionIds.ContainsKey(AVariableId) then
  begin
    FSession.TryGetValue(SessionKey(AScriptId,AVariableId,AServerId),Result);
    Exit;
  end;
  Query := NewQuery;
  try
    Query.SQL.Text := 'SELECT value FROM script_variable_values WHERE script_id=:script_id AND variable_id=:variable_id AND server_id=:server_id';
    Query.ParamByName('script_id').AsInteger := AScriptId;
    Query.ParamByName('variable_id').AsInteger := AVariableId;
    Query.ParamByName('server_id').AsInteger := AServerId;
    Query.Open;
    if not Query.Eof then
      Result := Query.Fields[0].AsWideString;
  finally
    Query.Free;
  end;
end;

procedure TNTizginScriptsRepository.SaveValues(AScriptId, AServerId: Integer;
  const Changes: TNTizginScriptVariableValueArray);
begin
  if Length(Changes) = 0 then Exit;
  var DB := Connection;
  DB.StartTransaction;
  try
    for var Change in Changes do
    begin
      if LoadVariable(Change.VariableId).ScriptId <> AScriptId then
        raise ENTizginScriptsError.Create('Список переменных изменился. Откройте скрипт заново.');
      SaveValue(AScriptId, Change.VariableId, AServerId, Change.Value);
    end;
    DB.Commit;
  except
    DB.Rollback;
    raise;
  end;
end;

procedure TNTizginScriptsRepository.SaveValue(AScriptId, AVariableId, AServerId: Integer; const AValue: string);
var
  Query: TFDQuery;
begin
  if FSessionIds.ContainsKey(AVariableId) then
  begin
    FSession.AddOrSetValue(SessionKey(AScriptId,AVariableId,AServerId),AValue);
    Exit;
  end;
  Query := NewQuery;
  try
    Query.SQL.Text := 'INSERT OR REPLACE INTO script_variable_values (script_id, variable_id, server_id, value) VALUES (:script_id, :variable_id, :server_id, :value)';
    Query.ParamByName('script_id').AsInteger := AScriptId;
    Query.ParamByName('variable_id').AsInteger := AVariableId;
    Query.ParamByName('server_id').AsInteger := AServerId;
    Query.ParamByName('value').AsWideString := AValue;
    Query.ExecSQL;
  finally
    Query.Free;
  end;
end;

end.
