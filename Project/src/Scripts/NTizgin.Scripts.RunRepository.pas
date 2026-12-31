unit NTizgin.Scripts.RunRepository;

interface

uses
  System.SysUtils, FireDAC.Comp.Client, NTizgin.Database.Local,
  NTizgin.Scripts.Model, NTizgin.Scripts.RunModel;

type
  TNTizginScriptRunRepository = class
  private
    FDatabase: TNTizginLocalDatabase;
    function NewQuery: TFDQuery;
    function LastInsertId: Int64;
    function ContextVariablesJson(const AContext: TNTizginScriptRunContext): string;
    procedure FillRun(AQuery: TFDQuery; out ARun: TScriptRunSnapshot);
    procedure FillTarget(AQuery: TFDQuery; out ATarget: TScriptTargetSnapshot);
  public
    constructor Create(ADatabase: TNTizginLocalDatabase);
    procedure RecoverInterruptedRuns;
    function BeginRun(const AScript: TNTizginScript;
      const AContexts: TNTizginScriptRunContextArray; AParallelLimit: Integer;
      AParentRunId: Int64 = 0): Int64;
    procedure UpdateTargetStage(ARunId: Int64; AServerId: Integer;
      AStage: TScriptRunStage; AStarted: Boolean = False);
    procedure CompleteTarget(ARunId: Int64; AServerId: Integer;
      AOutcome: TScriptRunOutcome; AStage: TScriptRunStage;
      const AErrorCode: string; AExitCode: Integer; AHasExitCode: Boolean;
      const AOutput, AErrorText: string);
    procedure FinalizeRun(ARunId: Int64; AStatus: TScriptBatchRunStatus);
    procedure SavePartialOutput(ARunId: Int64; AServerId: Integer; const AOutput: string);
    procedure InterruptRun(ARunId: Int64);
    function LoadRuns(ALimit: Integer = 100): TScriptRunSnapshotArray;
    function LoadRun(ARunId: Int64): TScriptRunSnapshot;
    function LoadTargets(ARunId: Int64): TScriptTargetSnapshotArray;
  end;

function ReadTargetVariables(const Snapshot: string): TArray<TNTizginScriptVariableBinding>;

implementation

uses
  System.JSON, Data.DB, FireDAC.Stan.Param;

function ReadTargetVariables(const Snapshot: string): TArray<TNTizginScriptVariableBinding>;
var
  Value: TJSONValue;
  Pair: TJSONPair;
  Item: TJSONObject;
  I: Integer;
begin
  Result := nil;
  Value := TJSONObject.ParseJSONValue(Snapshot);
  try
    if not (Value is TJSONObject) then
      raise Exception.Create('Повреждён снимок переменных запуска.');
    SetLength(Result, TJSONObject(Value).Count);
    I := 0;
    for Pair in TJSONObject(Value) do
    begin
      if not (Pair.JsonValue is TJSONObject) then
        raise Exception.Create('Повреждён снимок переменной запуска.');
      Item := TJSONObject(Pair.JsonValue);
      Result[I].VariableDef.Name := Pair.JsonString.Value;
      // Old snapshots cannot distinguish global defaults from server overrides.
      Result[I].VariableDef.Scope :=
        ScriptVariableScopeFromDb(Item.GetValue<string>('scope', 'per_server'));
      Result[I].VariableDef.IsList := Item.GetValue<Boolean>('list', False);
      Result[I].VariableDef.IsSecret := Item.GetValue<Boolean>('secret', False) or
        SameText(Item.GetValue<string>('type', ''), 'password');
      Result[I].VariableDef.Decl.SessionOnly := Item.GetValue<Boolean>('omitted',False);
      Result[I].Value := Item.GetValue<string>('value');
      Inc(I);
    end;
  finally
    Value.Free;
  end;
end;

constructor TNTizginScriptRunRepository.Create(ADatabase: TNTizginLocalDatabase);
begin
  inherited Create;
  if ADatabase = nil then
    raise Exception.Create('Локальная база не инициализирована.');
  FDatabase := ADatabase;
end;

function TNTizginScriptRunRepository.NewQuery: TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := FDatabase.Connection;
end;

function TNTizginScriptRunRepository.LastInsertId: Int64;
var Q: TFDQuery;
begin
  Q := NewQuery;
  try
    Q.SQL.Text := 'SELECT last_insert_rowid()';
    Q.Open;
    Result := Q.Fields[0].AsLargeInt;
  finally
    Q.Free;
  end;
end;

function TNTizginScriptRunRepository.ContextVariablesJson(
  const AContext: TNTizginScriptRunContext): string;
var
  Root, Item: TJSONObject;
  B: TNTizginScriptVariableBinding;
begin
  Root := TJSONObject.Create;
  try
    for B in AContext.Values do
    begin
      Item := TJSONObject.Create;
      if B.VariableDef.Decl.SessionOnly or (B.VariableDef.Decl.Kind='password') then
      begin
        Item.AddPair('value','');
        if B.Value<>'' then Item.AddPair('omitted',TJSONBool.Create(True));
      end
      else Item.AddPair('value', B.Value);
      Item.AddPair('scope', ScriptVariableScopeToDb(B.VariableDef.Scope));
      Item.AddPair('secret', TJSONBool.Create(B.VariableDef.IsSecret));
      Item.AddPair('list', TJSONBool.Create(B.VariableDef.IsList));
      Root.AddPair(B.VariableDef.Name, Item);
    end;
    Result := Root.ToJSON;
  finally
    Root.Free;
  end;
end;
procedure TNTizginScriptRunRepository.RecoverInterruptedRuns;
var Q: TFDQuery;
begin
  FDatabase.Connection.StartTransaction;
  try
    Q := NewQuery;
    try
      Q.SQL.Text := 'UPDATE script_run_targets SET task_state = ''interrupted'', '
        + 'finished_at = COALESCE(finished_at, :finished) WHERE run_id IN '
        + '(SELECT id FROM script_runs WHERE run_status = ''active'') '
        + 'AND task_state <> ''completed''';
      Q.ParamByName('finished').AsFloat := Now;
      Q.ExecSQL;
      Q.SQL.Text := 'UPDATE script_runs SET run_status = ''interrupted'', '
        + 'finished_at = COALESCE(finished_at, :finished) WHERE run_status = ''active''';
      Q.ParamByName('finished').AsFloat := Now;
      Q.ExecSQL;
    finally
      Q.Free;
    end;
    FDatabase.Connection.Commit;
  except
    FDatabase.Connection.Rollback;
    raise;
  end;
end;

function TNTizginScriptRunRepository.BeginRun(const AScript: TNTizginScript;
  const AContexts: TNTizginScriptRunContextArray; AParallelLimit: Integer;
  AParentRunId: Int64): Int64;
var Q: TFDQuery; C: TNTizginScriptRunContext; GlobalJson: string;
begin
  var Globals := CommonScriptVariables(AContexts);
  // Only the encrypted per-target snapshot is used to reconstruct a retry.
  for var I := 0 to High(Globals.Values) do
    if Globals.Values[I].VariableDef.IsSecret then Globals.Values[I].Value := '<redacted>';
  GlobalJson := ContextVariablesJson(Globals);
  FDatabase.Connection.StartTransaction;
  try
    Q := NewQuery;
    try
      Q.SQL.Text := 'INSERT INTO script_runs(parent_run_id, schema_version, run_status, '
        + 'script_id, script_name, script_body, started_at, parallel_limit, global_variables_json) '
        + 'VALUES(:parent, 4, ''active'', :script_id, :name, :body, :started, :parallel, :variables)';
      Q.ParamByName('parent').DataType := ftLargeint;
      if AParentRunId = 0 then Q.ParamByName('parent').Clear
      else Q.ParamByName('parent').AsLargeInt := AParentRunId;
      Q.ParamByName('script_id').AsInteger := AScript.Id;
      Q.ParamByName('name').AsWideString := AScript.DisplayName;
      Q.ParamByName('body').AsWideString := AScript.Body;
      Q.ParamByName('started').AsFloat := Now;
      Q.ParamByName('parallel').AsInteger := AParallelLimit;
      Q.ParamByName('variables').AsWideString := GlobalJson;
      Q.ExecSQL;
      Result := LastInsertId;
      if AScript.ResultFormat <> '' then
      begin
        Q.SQL.Text := 'INSERT INTO script_result_formats(run_id, definition) VALUES(:id,:definition)';
        Q.ParamByName('id').AsLargeInt := Result;
        Q.ParamByName('definition').AsWideString := AScript.ResultFormat;
        Q.ExecSQL;
      end;
      Q.SQL.Text := 'INSERT INTO script_run_targets(run_id, server_id, server_name, host, port, '
        + 'username, resolved_variables_json, task_state, final_stage) '
        + 'VALUES(:run_id, :server_id, :name, :host, :port, :username, :variables, ''pending'', ''queued'')';
      for C in AContexts do
      begin
        Q.ParamByName('run_id').AsLargeInt := Result;
        Q.ParamByName('server_id').AsInteger := C.Server.Id;
        Q.ParamByName('name').AsWideString := C.Server.DisplayName;
        Q.ParamByName('host').AsWideString := C.Server.Host;
        Q.ParamByName('port').AsInteger := C.Server.Port;
        Q.ParamByName('username').AsWideString := C.Server.Username;
        Q.ParamByName('variables').AsWideString := ContextVariablesJson(C);
        Q.ExecSQL;
      end;
    finally
      Q.Free;
    end;
    FDatabase.Connection.Commit;
  except
    FDatabase.Connection.Rollback;
    raise;
  end;
end;

procedure TNTizginScriptRunRepository.UpdateTargetStage(ARunId: Int64;
  AServerId: Integer; AStage: TScriptRunStage; AStarted: Boolean);
var Q: TFDQuery;
begin
  Q := NewQuery;
  try
    Q.SQL.Text := 'UPDATE script_run_targets SET final_stage = :stage, task_state = ''running'', '
      + 'started_at = CASE WHEN :set_started = 1 THEN COALESCE(started_at, :started) ELSE started_at END '
      + 'WHERE run_id = :run_id AND server_id = :server_id AND task_state <> ''completed'' AND EXISTS '
      + '(SELECT 1 FROM script_runs r WHERE r.id = :run_id AND r.run_status = ''active'')';
    Q.ParamByName('stage').AsString := ScriptRunStageToDb(AStage);
    Q.ParamByName('set_started').AsInteger := Ord(AStarted);
    Q.ParamByName('started').AsFloat := Now;
    Q.ParamByName('run_id').AsLargeInt := ARunId;
    Q.ParamByName('server_id').AsInteger := AServerId;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TNTizginScriptRunRepository.CompleteTarget(ARunId: Int64;
  AServerId: Integer; AOutcome: TScriptRunOutcome; AStage: TScriptRunStage;
  const AErrorCode: string; AExitCode: Integer; AHasExitCode: Boolean;
  const AOutput, AErrorText: string);
var Q: TFDQuery;
begin
  Q := NewQuery;
  try
    Q.SQL.Text := 'UPDATE script_run_targets SET task_state = ''completed'', '
      + 'final_outcome = :outcome, final_stage = :stage, error_code = :error_code, '
      + 'exit_code = :exit_code, finished_at = :finished, output = :output, error_text = :error '
      + 'WHERE run_id = :run_id AND server_id = :server_id AND task_state <> ''completed'' AND EXISTS '
      + '(SELECT 1 FROM script_runs r WHERE r.id = :run_id AND r.run_status = ''active'')';
    Q.ParamByName('outcome').AsString := ScriptRunOutcomeToDb(AOutcome);
    Q.ParamByName('stage').AsString := ScriptRunStageToDb(AStage);
    Q.ParamByName('error_code').AsString := AErrorCode;
    Q.ParamByName('exit_code').DataType := ftInteger;
    if AHasExitCode then Q.ParamByName('exit_code').AsInteger := AExitCode
    else Q.ParamByName('exit_code').Clear;
    Q.ParamByName('finished').AsFloat := Now;
    Q.ParamByName('output').AsWideString := AOutput;
    Q.ParamByName('error').AsWideString := AErrorText;
    Q.ParamByName('run_id').AsLargeInt := ARunId;
    Q.ParamByName('server_id').AsInteger := AServerId;
    Q.ExecSQL;
    if Q.RowsAffected <> 1 then
      raise Exception.Create('Script history update did not affect exactly one row.');
  finally
    Q.Free;
  end;
end;

procedure TNTizginScriptRunRepository.FinalizeRun(ARunId: Int64;
  AStatus: TScriptBatchRunStatus);
var Q: TFDQuery;
begin
  Q := NewQuery;
  try
    Q.SQL.Text := 'UPDATE script_runs SET run_status = :status, finished_at = :finished '
      + 'WHERE id = :id AND run_status = ''active''';
    Q.ParamByName('status').AsString := ScriptBatchRunStatusToDb(AStatus);
    Q.ParamByName('finished').AsFloat := Now;
    Q.ParamByName('id').AsLargeInt := ARunId;
    Q.ExecSQL;
    if Q.RowsAffected <> 1 then
      raise Exception.Create('Script history update did not affect exactly one row.');
  finally
    Q.Free;
  end;
end;

procedure TNTizginScriptRunRepository.SavePartialOutput(ARunId: Int64;
  AServerId: Integer; const AOutput: string);
var
  Q: TFDQuery;
begin
  if AOutput = '' then Exit;
  Q := NewQuery;
  try
    Q.SQL.Text := 'UPDATE script_run_targets SET output = :output '
      + 'WHERE run_id = :run_id AND server_id = :server_id AND task_state <> ''completed'' '
      + 'AND EXISTS (SELECT 1 FROM script_runs r WHERE r.id = :run_id AND r.run_status = ''active'')';
    Q.ParamByName('output').AsWideString := AOutput;
    Q.ParamByName('run_id').AsLargeInt := ARunId;
    Q.ParamByName('server_id').AsInteger := AServerId;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TNTizginScriptRunRepository.InterruptRun(ARunId: Int64);
var Q: TFDQuery;
begin
  if ARunId = 0 then Exit;
  FDatabase.Connection.StartTransaction;
  try
    Q := NewQuery;
    try
      Q.SQL.Text := 'UPDATE script_run_targets SET task_state = ''interrupted'', '
        + 'finished_at = COALESCE(finished_at, :finished) WHERE run_id IN (SELECT id FROM script_runs WHERE id = :id AND run_status = ''active'') '
        + 'AND task_state <> ''completed''';
      Q.ParamByName('finished').AsFloat := Now;
      Q.ParamByName('id').AsLargeInt := ARunId;
      Q.ExecSQL;
      Q.SQL.Text := 'UPDATE script_runs SET run_status = ''interrupted'', finished_at = :finished '
        + 'WHERE id = :id AND run_status = ''active''';
      Q.ParamByName('finished').AsFloat := Now;
      Q.ParamByName('id').AsLargeInt := ARunId;
      Q.ExecSQL;
    finally
      Q.Free;
    end;
    FDatabase.Connection.Commit;
  except
    FDatabase.Connection.Rollback;
    raise;
  end;
end;

procedure TNTizginScriptRunRepository.FillRun(AQuery: TFDQuery; out ARun: TScriptRunSnapshot);
begin
  ARun := Default(TScriptRunSnapshot);
  ARun.Id := AQuery.FieldByName('id').AsLargeInt;
  if not AQuery.FieldByName('parent_run_id').IsNull then ARun.ParentRunId := AQuery.FieldByName('parent_run_id').AsLargeInt;
  ARun.SchemaVersion := AQuery.FieldByName('schema_version').AsInteger;
  ARun.Status := ScriptBatchRunStatusFromDb(AQuery.FieldByName('run_status').AsString);
  ARun.ScriptId := AQuery.FieldByName('script_id').AsInteger;
  ARun.ScriptName := AQuery.FieldByName('script_name').AsWideString;
  ARun.ResultFormat := AQuery.FieldByName('result_format').AsWideString;
  ARun.CurrentResultFormat := AQuery.FieldByName('current_format').AsWideString;
  ARun.ScriptBody := AQuery.FieldByName('script_body').AsWideString;
  ARun.StartedAt := AQuery.FieldByName('started_at').AsFloat;
  if not AQuery.FieldByName('finished_at').IsNull then ARun.FinishedAt := AQuery.FieldByName('finished_at').AsFloat;
  ARun.ParallelLimit := AQuery.FieldByName('parallel_limit').AsInteger;
  ARun.GlobalVariablesJson := AQuery.FieldByName('global_variables_json').AsWideString;
  ARun.TotalCount := AQuery.FieldByName('total_count').AsInteger;
  ARun.SuccessCount := AQuery.FieldByName('success_count').AsInteger;
  ARun.ConnectionFailedCount := AQuery.FieldByName('connection_failed_count').AsInteger;
  ARun.AuthenticationFailedCount := AQuery.FieldByName('authentication_failed_count').AsInteger;
  ARun.ExecutionFailedCount := AQuery.FieldByName('execution_failed_count').AsInteger;
  ARun.InterruptedCount := AQuery.FieldByName('interrupted_count').AsInteger;
end;

function TNTizginScriptRunRepository.LoadRuns(ALimit: Integer): TScriptRunSnapshotArray;
var Q: TFDQuery; N: Integer;
begin
  Q := NewQuery;
  try
    Q.SQL.Text := 'SELECT r.*, (SELECT definition FROM script_result_formats WHERE run_id=r.id) result_format, '
      + '(SELECT definition FROM script_result_formats WHERE script_id=r.script_id) current_format, '
      + 'COUNT(t.id) total_count, '
      + 'SUM(CASE WHEN t.final_outcome=''success'' THEN 1 ELSE 0 END) success_count, '
      + 'SUM(CASE WHEN t.final_outcome=''connection_failed'' THEN 1 ELSE 0 END) connection_failed_count, '
      + 'SUM(CASE WHEN t.final_outcome=''authentication_failed'' THEN 1 ELSE 0 END) authentication_failed_count, '
      + 'SUM(CASE WHEN t.final_outcome=''execution_failed'' THEN 1 ELSE 0 END) execution_failed_count, '
      + 'SUM(CASE WHEN t.task_state=''interrupted'' THEN 1 ELSE 0 END) interrupted_count '
      + 'FROM script_runs r LEFT JOIN script_run_targets t ON t.run_id=r.id '
      + 'GROUP BY r.id ORDER BY r.started_at DESC LIMIT :limit';
    Q.ParamByName('limit').AsInteger := ALimit;
    Q.Open;
    N := 0; SetLength(Result, 0);
    while not Q.Eof do begin SetLength(Result, N+1); FillRun(Q, Result[N]); Inc(N); Q.Next; end;
  finally Q.Free; end;
end;

function TNTizginScriptRunRepository.LoadRun(ARunId: Int64): TScriptRunSnapshot;
var Runs: TScriptRunSnapshotArray; I: Integer;
begin
  Runs := LoadRuns(10000);
  for I := 0 to High(Runs) do if Runs[I].Id = ARunId then Exit(Runs[I]);
  raise Exception.CreateFmt('Запуск #%d не найден.', [ARunId]);
end;

procedure TNTizginScriptRunRepository.FillTarget(AQuery: TFDQuery; out ATarget: TScriptTargetSnapshot);
begin
  ATarget := Default(TScriptTargetSnapshot);
  ATarget.Id := AQuery.FieldByName('id').AsLargeInt; ATarget.RunId := AQuery.FieldByName('run_id').AsLargeInt;
  ATarget.ServerId := AQuery.FieldByName('server_id').AsInteger; ATarget.ServerName := AQuery.FieldByName('server_name').AsWideString;
  ATarget.Host := AQuery.FieldByName('host').AsWideString; ATarget.Port := AQuery.FieldByName('port').AsInteger;
  ATarget.UserName := AQuery.FieldByName('username').AsWideString; ATarget.ResolvedVariablesJson := AQuery.FieldByName('resolved_variables_json').AsWideString;
  ATarget.TaskState := ScriptTargetTaskStateFromDb(AQuery.FieldByName('task_state').AsString);
  ATarget.FinalOutcome := ScriptRunOutcomeFromDb(AQuery.FieldByName('final_outcome').AsString);
  ATarget.FinalStage := ScriptRunStageFromDb(AQuery.FieldByName('final_stage').AsString);
  ATarget.ErrorCode := AQuery.FieldByName('error_code').AsString;
  ATarget.HasExitCode := not AQuery.FieldByName('exit_code').IsNull; if ATarget.HasExitCode then ATarget.ExitCode := AQuery.FieldByName('exit_code').AsInteger;
  if not AQuery.FieldByName('started_at').IsNull then ATarget.StartedAt := AQuery.FieldByName('started_at').AsFloat;
  if not AQuery.FieldByName('finished_at').IsNull then ATarget.FinishedAt := AQuery.FieldByName('finished_at').AsFloat;
  ATarget.Output := AQuery.FieldByName('output').AsWideString; ATarget.ErrorText := AQuery.FieldByName('error_text').AsWideString;
end;

function TNTizginScriptRunRepository.LoadTargets(ARunId: Int64): TScriptTargetSnapshotArray;
var Q: TFDQuery; N: Integer;
begin
  Q := NewQuery;
  try
    Q.SQL.Text := 'SELECT * FROM script_run_targets WHERE run_id=:id ORDER BY id';
    Q.ParamByName('id').AsLargeInt := ARunId; Q.Open; N := 0; SetLength(Result, 0);
    while not Q.Eof do begin SetLength(Result,N+1); FillTarget(Q,Result[N]); Inc(N); Q.Next; end;
  finally Q.Free; end;
end;

end.
