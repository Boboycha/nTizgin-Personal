unit NTizgin.Scripts.RunModel;

interface

uses System.SysUtils;

type
  TScriptRunStage = (srsQueued, srsConnecting, srsAuthenticating, srsExecuting);
  TScriptTargetTaskState = (sttsPending, sttsRunning, sttsCompleted, sttsInterrupted);
  TScriptRunOutcome = (sroNone, sroSuccess, sroConnectionFailed,
    sroAuthenticationFailed, sroExecutionFailed);
  TScriptBatchRunStatus = (sbrActive, sbrCompleted, sbrInterrupted);

  TScriptRunSnapshot = record
    Id, ParentRunId: Int64;
    SchemaVersion: Integer;
    Status: TScriptBatchRunStatus;
    ScriptId: Integer;
    ScriptName, ScriptBody, ResultFormat: string;
    CurrentResultFormat: string; // View only. Never use for replay or persist as the run snapshot.
    StartedAt, FinishedAt: TDateTime;
    ParallelLimit: Integer;
    GlobalVariablesJson: string;
    TotalCount, SuccessCount, ConnectionFailedCount: Integer;
    AuthenticationFailedCount, ExecutionFailedCount, InterruptedCount: Integer;
  end;
  TScriptRunSnapshotArray = TArray<TScriptRunSnapshot>;

  TScriptTargetSnapshot = record
    Id, RunId: Int64;
    ServerId: Integer;
    ServerName, Host: string;
    Port: Integer;
    UserName, ResolvedVariablesJson: string;
    TaskState: TScriptTargetTaskState;
    FinalOutcome: TScriptRunOutcome;
    FinalStage: TScriptRunStage;
    ErrorCode: string;
    ExitCode: Integer;
    HasExitCode: Boolean;
    StartedAt, FinishedAt: TDateTime;
    Output, ErrorText: string;
  end;
  TScriptTargetSnapshotArray = TArray<TScriptTargetSnapshot>;

function ScriptRunStageToDb(AValue: TScriptRunStage): string;
function ScriptRunStageFromDb(const AValue: string): TScriptRunStage;
function ScriptTargetTaskStateToDb(AValue: TScriptTargetTaskState): string;
function ScriptTargetTaskStateFromDb(const AValue: string): TScriptTargetTaskState;
function ScriptRunOutcomeToDb(AValue: TScriptRunOutcome): string;
function ScriptRunOutcomeFromDb(const AValue: string): TScriptRunOutcome;
function ScriptBatchRunStatusToDb(AValue: TScriptBatchRunStatus): string;
function ScriptBatchRunStatusFromDb(const AValue: string): TScriptBatchRunStatus;

implementation

function ScriptRunStageToDb(AValue: TScriptRunStage): string;
const V: array[TScriptRunStage] of string = ('queued', 'connecting', 'authenticating', 'executing');
begin Result := V[AValue]; end;
function ScriptRunStageFromDb(const AValue: string): TScriptRunStage;
begin
  if SameText(AValue, 'connecting') then Exit(srsConnecting);
  if SameText(AValue, 'authenticating') then Exit(srsAuthenticating);
  if SameText(AValue, 'executing') then Exit(srsExecuting);
  Result := srsQueued;
end;
function ScriptTargetTaskStateToDb(AValue: TScriptTargetTaskState): string;
const V: array[TScriptTargetTaskState] of string = ('pending', 'running', 'completed', 'interrupted');
begin Result := V[AValue]; end;
function ScriptTargetTaskStateFromDb(const AValue: string): TScriptTargetTaskState;
begin
  if SameText(AValue, 'running') then Exit(sttsRunning);
  if SameText(AValue, 'completed') then Exit(sttsCompleted);
  if SameText(AValue, 'interrupted') then Exit(sttsInterrupted);
  Result := sttsPending;
end;
function ScriptRunOutcomeToDb(AValue: TScriptRunOutcome): string;
const V: array[TScriptRunOutcome] of string = ('', 'success', 'connection_failed', 'authentication_failed', 'execution_failed');
begin Result := V[AValue]; end;
function ScriptRunOutcomeFromDb(const AValue: string): TScriptRunOutcome;
begin
  if SameText(AValue, 'success') then Exit(sroSuccess);
  if SameText(AValue, 'connection_failed') then Exit(sroConnectionFailed);
  if SameText(AValue, 'authentication_failed') then Exit(sroAuthenticationFailed);
  if SameText(AValue, 'execution_failed') then Exit(sroExecutionFailed);
  Result := sroNone;
end;
function ScriptBatchRunStatusToDb(AValue: TScriptBatchRunStatus): string;
const V: array[TScriptBatchRunStatus] of string = ('active', 'completed', 'interrupted');
begin Result := V[AValue]; end;
function ScriptBatchRunStatusFromDb(const AValue: string): TScriptBatchRunStatus;
begin
  if SameText(AValue, 'completed') then Exit(sbrCompleted);
  if SameText(AValue, 'interrupted') then Exit(sbrInterrupted);
  Result := sbrActive;
end;

end.
