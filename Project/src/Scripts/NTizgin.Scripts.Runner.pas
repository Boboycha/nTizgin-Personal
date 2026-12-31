unit NTizgin.Scripts.Runner;

interface

uses
  System.Classes, System.SysUtils, System.Generics.Collections, FMX.Types,
  ModernSSHClient, NTizgin.Scripts.Model, NTizgin.Scripts.ShellLaunch, NTizgin.Servers.Model,
  NTizgin.Servers.Repository, NTizgin.Database.Local, NTizgin.Scripts.RunModel,
  NTizgin.Scripts.RunRepository;

type
  TScriptRunProgressEvent = procedure(Sender: TObject; AServerId: Integer;
    AStage: TScriptRunStage; ATaskState: TScriptTargetTaskState;
    AOutcome: TScriptRunOutcome; const AText: string) of object;
  TScriptBatchStateEvent = procedure(Sender: TObject; AActive: Boolean;
    const AText: string) of object;

  TNTizginScriptRunService = class;

  TNTizginScriptRunJob = class
  public
    SSH: TnbSSHClient;
    Timer: TTimer;
    Launch: TScriptShellLaunch;
    Script: TNTizginScript;
    Server: TLocalServer;
    Context: TNTizginScriptRunContext;
    Buffer: string;
    BeginMarker: string;
    EndMarker: string;
    ErrorText: string;
    StartedAt: TDateTime;
    Active: Boolean;
    Connected: Boolean;
    CommandSent: Boolean;
    Stage: TScriptRunStage;
    function PartialOutput: string;
    procedure Stop;
    destructor Destroy; override;
  end;

  TNTizginScriptRunService = class(TComponent)
  private
    FServerRepository: TLocalServersRepository;
    FRunRepository: TNTizginScriptRunRepository;
    FRunId: Int64;
    FParentRunId: Int64;
    FJobs: TObjectList<TNTizginScriptRunJob>;
    FRetiring: TObjectList<TNTizginScriptRunJob>;
    FRetireTimer: TTimer;
    FClosing: Boolean;
    FPumping: Boolean;
    FHasPersistenceError: Boolean;
    FBatchStatus: TScriptBatchRunStatus;
    FQueue: TLocalServerArray;
    FContextQueue: TNTizginScriptRunContextArray;
    FScript: TNTizginScript;
    FQueueIndex: Integer;
    FActiveCount: Integer;
    FParallelLimit: Integer;
    FTotal: Integer;
    FSucceeded: Integer;
    FFailed: Integer;
    FConnectionFailed: Integer;
    FAuthenticationFailed: Integer;
    FExecutionFailed: Integer;
    FStartedAt: TDateTime;
    FResults: TStringList;
    FLastResultFile: string;
    FActive: Boolean;
    FOnProgress: TScriptRunProgressEvent;
    FOnBatchState: TScriptBatchStateEvent;
    procedure ReapRetiring(Sender: TObject);
    procedure SaveStage(AJob: TNTizginScriptRunJob; AStarted: Boolean = False);
    procedure StartNext;
    procedure StartJob(const AContext: TNTizginScriptRunContext);
    procedure HandleAuthenticating(Sender: TObject);
    procedure HandleConnected(Sender: TObject);
    procedure HandleRead(Sender: TObject; const AData: string);
    procedure HandleError(Sender: TObject; const AMessage: string);
    procedure HandleDisconnected(Sender: TObject);
    procedure HandleTimeout(Sender: TObject);
    function FindBySSH(ASSH: TnbSSHClient): TNTizginScriptRunJob;
    function FindByTimer(ATimer: TTimer): TNTizginScriptRunJob;
    procedure FinishBatch;
    procedure NotifyProgress(AServerId: Integer; AStage: TScriptRunStage;
      ATaskState: TScriptTargetTaskState; AOutcome: TScriptRunOutcome;
      const AText: string);
    procedure NotifyBatch(const AText: string);
    function CleanTerminalOutput(const AText: string): string;
    function ExpandBuiltIns(const AText: string;
      const AServer: TLocalServer): string;
    function ExpandVariables(const AText: string; const AContext: TNTizginScriptRunContext): string;
    procedure ValidateContext(const AContext: TNTizginScriptRunContext);
    function NewMarker: string;
    function ClassifyConnectError(const AMessage: string;
      AStage: TScriptRunStage; out AErrorCode: string): TScriptRunOutcome;
    function WriteBatchResult: string;
  protected
    procedure ConfigureSSH(AJob: TNTizginScriptRunJob); virtual;
    procedure FinishJob(AJob: TNTizginScriptRunJob; AOutcome: TScriptRunOutcome;
      const AErrorCode, AOutput, AError: string; AExitCode: Integer;
      AHasExitCode: Boolean = True);
  public
    constructor Create(AOwner: TComponent; ADatabase: TNTizginLocalDatabase;
      AServerRepository: TLocalServersRepository); reintroduce;
    destructor Destroy; override;
    procedure Start(const AScript: TNTizginScript;
      const AServers: TLocalServerArray);
    procedure StartWithContexts(const AScript: TNTizginScript;
      const AContexts: TNTizginScriptRunContextArray; AParentRunId: Int64 = 0);
    property Active: Boolean read FActive;
    property LastResultFile: string read FLastResultFile;
    property RunId: Int64 read FRunId;
    property RunRepository: TNTizginScriptRunRepository read FRunRepository;
    property ParallelLimit: Integer read FParallelLimit write FParallelLimit;
    property OnProgress: TScriptRunProgressEvent read FOnProgress write FOnProgress;
    property OnBatchState: TScriptBatchStateEvent read FOnBatchState write FOnBatchState;
  end;

implementation

uses
  System.StrUtils, System.IOUtils, System.JSON, System.DateUtils, System.RegularExpressions,
  NTizgin.App.Paths;

function TNTizginScriptRunJob.PartialOutput: string;
var
  P, AfterMarker: Integer;
begin
  // The echoed receiver command also mentions the output markers.
  // Only a standalone begin marker separates it from actual output.
  Result := '';
  if BeginMarker = '' then Exit;
  P := Pos(BeginMarker, Buffer);
  while P > 0 do
  begin
    AfterMarker := P + Length(BeginMarker);
    if ((P = 1) or CharInSet(Buffer[P-1], [#10, #13])) and
       (AfterMarker <= Length(Buffer)) and CharInSet(Buffer[AfterMarker], [#10, #13]) then
      Exit(Copy(Buffer, AfterMarker, MaxInt));
    P := PosEx(BeginMarker, Buffer, AfterMarker);
  end;
end;

procedure TNTizginScriptRunJob.Stop;
begin
  if Timer <> nil then
    Timer.Enabled := False;
  Launch.Reset;
  if SSH <> nil then
  begin
    SSH.OnAuthenticating := nil;
    SSH.OnConnected := nil;
    SSH.OnReadData := nil;
    SSH.OnError := nil;
    SSH.OnDisconnected := nil;
    SSH.OnStatusChange := nil;
    SSH.OnConnecting := nil;
    SSH.OnCommandCompleted := nil;
    SSH.OnVerifyHostKey := nil;
    SSH.RequestStop;
  end;
end;

destructor TNTizginScriptRunJob.Destroy;
begin
  Stop;
  if SSH <> nil then SSH.Disconnect;
  Timer.Free;
  SSH.Free;
  inherited;
end;

constructor TNTizginScriptRunService.Create(AOwner: TComponent;
  ADatabase: TNTizginLocalDatabase; AServerRepository: TLocalServersRepository);
begin
  inherited Create(AOwner);
  if AServerRepository = nil then
    raise Exception.Create('Server Repository не инициализирован.');
  FServerRepository := AServerRepository;
  FRunRepository := TNTizginScriptRunRepository.Create(ADatabase);
  FRunRepository.RecoverInterruptedRuns;
  FJobs := TObjectList<TNTizginScriptRunJob>.Create(True);
  FRetiring := TObjectList<TNTizginScriptRunJob>.Create(True);
  FRetireTimer := TTimer.Create(nil);
  FRetireTimer.Enabled := False;
  FRetireTimer.Interval := 100;
  FRetireTimer.OnTimer := ReapRetiring;
  FResults := TStringList.Create;
  FParallelLimit := 4;
end;

destructor TNTizginScriptRunService.Destroy;
var
  Job: TNTizginScriptRunJob;
begin
  FClosing := True;
  FOnProgress := nil;
  FOnBatchState := nil;
  if FRetireTimer <> nil then FRetireTimer.Enabled := False;
  { Detach and cancel EVERY client before any Disconnect pumps callbacks. }
  if FJobs <> nil then
    for Job in FJobs do Job.Stop;
  if FRetiring <> nil then
    for Job in FRetiring do Job.Stop;
  if FActive and (FRunId <> 0) and (FRunRepository <> nil) then
  begin
    for Job in FJobs do
      if Job.CommandSent then
        try
          FRunRepository.SavePartialOutput(FRunId, Job.Server.Id,
            MaskScriptSecrets(CleanTerminalOutput(Job.PartialOutput), Job.Context));
        except
          // A failed output write must not prevent interruption of the batch.
        end;
    try
      FRunRepository.InterruptRun(FRunId);
    except
      { Destructors must not surface persistence errors during app shutdown. }
    end;
  end;
  FActive := False;
  FRetireTimer.Free;
  FJobs.Free;
  FRetiring.Free;
  FResults.Free;
  FRunRepository.Free;
  inherited;
end;

procedure TNTizginScriptRunService.ReapRetiring(Sender: TObject);
var
  I: Integer;
begin
  if FClosing then Exit;
  { Main-thread timer: never release a client inside its SSH callback, and
    never race WorkerFinished with a background Disconnect. }
  for I := FRetiring.Count - 1 downto 0 do
    if (FRetiring[I].SSH = nil) or not FRetiring[I].SSH.WorkerRunning then
      FRetiring.Delete(I);
  FRetireTimer.Enabled := FRetiring.Count > 0;
end;

procedure TNTizginScriptRunService.SaveStage(AJob: TNTizginScriptRunJob;
  AStarted: Boolean);
begin
  try
    FRunRepository.UpdateTargetStage(FRunId, AJob.Server.Id, AJob.Stage, AStarted);
  except
    { A local history failure is not a remote execution failure. }
    FHasPersistenceError := True;
  end;
end;

function TNTizginScriptRunService.NewMarker: string;
begin
  Result := GUIDToString(TGUID.NewGuid);
  Result := Result.Replace('{', '').Replace('}', '').Replace('-', '');
end;

function TNTizginScriptRunService.ClassifyConnectError(const AMessage: string;
  AStage: TScriptRunStage; out AErrorCode: string): TScriptRunOutcome;
var
  Text: string;
begin
  Text := LowerCase(AMessage);
  if (AStage = srsAuthenticating) or (Pos('authentication', Text) > 0) or
    (Pos('credential', Text) > 0) or (Pos('public key', Text) > 0) or
    (Pos('private key', Text) > 0) then
  begin
    Result := sroAuthenticationFailed;
    if (Pos('key', Text) > 0) and ((Pos('invalid', Text) > 0) or
      (Pos('too short', Text) > 0)) then
      AErrorCode := 'invalid_private_key'
    else if Pos('credential', Text) > 0 then
      AErrorCode := 'invalid_credentials'
    else
      AErrorCode := 'authentication_rejected';
    Exit;
  end;
  Result := sroConnectionFailed;
  if Pos('timed out', Text) > 0 then AErrorCode := 'connect_timeout'
  else if (Pos('resolve', Text) > 0) or (Pos('name or service', Text) > 0) then AErrorCode := 'dns_failed'
  else if Pos('refused', Text) > 0 then AErrorCode := 'connection_refused'
  else AErrorCode := 'network_unreachable';
end;
function TNTizginScriptRunService.CleanTerminalOutput(const AText: string): string;
var
  I, L: Integer;
  Ch: Char;
  Plain, Line, Trimmed: string;
  Lines: TArray<string>;
begin
  Plain := '';
  I := 1;
  L := Length(AText);
  while I <= L do
  begin
    Ch := AText[I];
    if Ch = #27 then
    begin
      Inc(I);
      if (I <= L) and (AText[I] = ']') then
      begin
        Inc(I);
        while (I <= L) and (AText[I] <> #7) do
          Inc(I);
      end
      else if (I <= L) and (AText[I] = '[') then
      begin
        Inc(I);
        while (I <= L) and not CharInSet(AText[I], ['A'..'Z', 'a'..'z']) do
          Inc(I);
      end;
    end
    else if Ch = #13 then
      Plain := Plain + #10
    else if (Ch = #10) or (Ch = #9) or (Ord(Ch) >= 32) then
      Plain := Plain + Ch;
    Inc(I);
  end;

  Plain := Plain.Replace(#10#10, #10);
  Lines := Plain.Split([#10]);
  Result := '';
  for Line in Lines do
  begin
    Trimmed := Trim(Line);
    if (Trimmed = '') or (Trimmed = '>') or
      TRegEx.IsMatch(Trimmed, '^\[[^\]]+\][#$]\s*$') then
      Continue;
    if Result <> '' then
      Result := Result + sLineBreak;
    Result := Result + Line;
  end;
  Result := Trim(Result);
end;
function TNTizginScriptRunService.ExpandBuiltIns(const AText: string;
  const AServer: TLocalServer): string;
begin
  Result := AText;
  Result := StringReplace(Result, '{{host}}', AServer.Host,
    [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '{{port}}', AServer.Port.ToString,
    [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '{{user}}', AServer.Username,
    [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '{{server}}', AServer.DisplayName,
    [rfReplaceAll, rfIgnoreCase]);
end;

function TNTizginScriptRunService.ExpandVariables(const AText: string;
  const AContext: TNTizginScriptRunContext): string;
begin
  Result := ExpandScriptVariables(AText, AContext.Values);
end;

procedure TNTizginScriptRunService.ValidateContext(
  const AContext: TNTizginScriptRunContext);
var
  Binding: TNTizginScriptVariableBinding;
  Match: TMatch;
  Matches: TMatchCollection;
  I: Integer;
  Found: Boolean;
  Name: string;
  ListMarker: Boolean;
begin
  for Binding in AContext.Values do
    if Binding.VariableDef.Required and
      ScriptVariableValueIsEmpty(Binding.VariableDef, Binding.Value) then
      raise Exception.CreateFmt('Переменная "%s" обязательна для сервера %s.',
        [Binding.VariableDef.DisplayLabel, AContext.Server.DisplayName]);

  Matches := TRegEx.Matches(FScript.Body,
    '\{\{var\.([A-Za-z_][A-Za-z0-9_]*)(\[\])?\}\}');
  for I := 0 to Matches.Count - 1 do
  begin
    Match := Matches.Item[I];
    Name := Match.Groups.Item[1].Value;
    ListMarker := EndsText('[]}}', Match.Value);
    Found := False;
    for Binding in AContext.Values do
      if SameText(Name, Binding.VariableDef.Name) then
      begin
        if Binding.VariableDef.IsList <> ListMarker then
          if Binding.VariableDef.IsList then
            raise Exception.CreateFmt(
              'Списочная переменная %s должна использоваться как {{var.%s[]}}.',
              [Binding.VariableDef.DisplayLabel, Binding.VariableDef.Name])
          else
            raise Exception.CreateFmt(
              'Обычная переменная %s не поддерживает маркер [].',
              [Binding.VariableDef.DisplayLabel]);
        Found := True;
        Break;
      end;
    if not Found then
      raise Exception.CreateFmt('Неизвестная переменная %s.', [Match.Value]);
  end;
end;
procedure TNTizginScriptRunService.Start(const AScript: TNTizginScript;
  const AServers: TLocalServerArray);
var
  Contexts: TNTizginScriptRunContextArray;
  I: Integer;
begin
  SetLength(Contexts, Length(AServers));
  for I := 0 to High(AServers) do
    Contexts[I].Server := AServers[I];
  StartWithContexts(AScript, Contexts, 0);
end;

procedure TNTizginScriptRunService.StartWithContexts(const AScript: TNTizginScript;
  const AContexts: TNTizginScriptRunContextArray; AParentRunId: Int64);
var
  I: Integer;
begin
  if FClosing then
    raise Exception.Create('Script runner is closing.');
  if FActive then
    raise Exception.Create('Скрипт уже выполняется.');
  if Trim(AScript.Body) = '' then
    raise Exception.Create('Скрипт пуст.');
  if Length(AContexts) = 0 then
    raise Exception.Create('Выберите хотя бы один сервер.');

  if FParallelLimit = 0 then FParallelLimit := Length(AContexts)
  else if FParallelLimit < 1 then FParallelLimit := 1;
  FHasPersistenceError := False;
  FBatchStatus := sbrActive;
  FScript := AScript;
  FContextQueue := Copy(AContexts);
  SetLength(FQueue, Length(AContexts));
  for I := 0 to High(AContexts) do
  begin
    ValidateContext(AContexts[I]);
    FQueue[I] := AContexts[I].Server;
  end;
  FQueueIndex := 0;
  FActiveCount := 0;
  FTotal := Length(FContextQueue);
  FSucceeded := 0;
  FFailed := 0;
  FConnectionFailed := 0;
  FAuthenticationFailed := 0;
  FExecutionFailed := 0;
  FParentRunId := AParentRunId;
  FStartedAt := Now;
  FResults.Clear;
  FRunId := FRunRepository.BeginRun(FScript, FContextQueue, FParallelLimit, AParentRunId);
  FActive := True;
  for I := 0 to High(FContextQueue) do
    NotifyProgress(FContextQueue[I].Server.Id, srsQueued, sttsPending, sroNone, '');
  NotifyBatch(Format('Запуск: 0 / %d', [FTotal]));
  StartNext;
end;

procedure TNTizginScriptRunService.StartNext;
var
  Context: TNTizginScriptRunContext;
begin
  if FClosing or FPumping or not FActive then Exit;
  FPumping := True;
  try
    repeat
      while FActive and (FActiveCount < FParallelLimit) and
        (FQueueIndex < Length(FContextQueue)) do
      begin
        Context := FContextQueue[FQueueIndex];
        Inc(FQueueIndex); // Reserve before a synchronous completion reenters.
        StartJob(Context);
      end;
      if FActive and (FQueueIndex >= Length(FContextQueue)) and
        (FActiveCount = 0) then
        FinishBatch
      else
        Break;
      { A final subscriber may have started a new batch under this guard. }
    until not FActive;
  finally
    FPumping := False;
  end;
end;

procedure TNTizginScriptRunService.StartJob(const AContext: TNTizginScriptRunContext);
var
  Job: TNTizginScriptRunJob;
  Marker, ErrorCode: string;
  Outcome: TScriptRunOutcome;
begin
  Marker := NewMarker;
  Job := TNTizginScriptRunJob.Create;
  Job.Context := AContext;
  Job.Script := FScript;
  Job.Script.Body := ExpandVariables(ExpandBuiltIns(FScript.Body, AContext.Server), AContext);
  Job.Server := AContext.Server;
  Job.BeginMarker := '__NTIZGIN_BEGIN_' + Marker + '__';
  Job.EndMarker := '__NTIZGIN_END_' + Marker + '__';
  Job.StartedAt := Now;
  Job.Active := True;
  Job.Stage := srsConnecting;
  Job.Timer := TTimer.Create(nil);
  Job.Timer.Enabled := False;
  Job.Timer.Interval := 15000;
  Job.Timer.OnTimer := HandleTimeout;
  FJobs.Add(Job);
  Inc(FActiveCount);
  SaveStage(Job, True);
  NotifyProgress(AContext.Server.Id, srsConnecting, sttsRunning, sroNone, '');
  try
    ConfigureSSH(Job);
  except
    on E: Exception do
    begin
      Outcome := ClassifyConnectError(E.Message, Job.Stage, ErrorCode);
      FinishJob(Job, Outcome, ErrorCode, '', E.Message, -1, False);
    end;
  end;
end;

procedure TNTizginScriptRunService.ConfigureSSH(AJob: TNTizginScriptRunJob);
var
  Key: TLocalSSHKey;
  ErrorCode: string;
  Outcome: TScriptRunOutcome;
begin
  AJob.SSH := TnbSSHClient.Create(nil);
  AJob.SSH.WakeOnConnect := False;
  AJob.SSH.ConnectionTimeoutMs := 10000;
  AJob.SSH.Host := Trim(AJob.Server.Host);
  AJob.SSH.Port := AJob.Server.Port.ToString;
  AJob.SSH.User := Trim(AJob.Server.Username);
  AJob.SSH.Password := '';
  AJob.SSH.KeyPath := '';
  AJob.SSH.Passphrase := '';
  AJob.SSH.OnAuthenticating := HandleAuthenticating;
  AJob.SSH.OnConnected := HandleConnected;
  AJob.SSH.OnReadData := HandleRead;
  AJob.SSH.OnError := HandleError;
  AJob.SSH.OnDisconnected := HandleDisconnected;
  case AJob.Server.AuthType of
    satPassword:
      AJob.SSH.Password := AJob.Server.Password;
    satPublicKey:
      begin
        Key := FServerRepository.LoadSSHKey(AJob.Server.KeyId);
        try
          AJob.SSH.SetPrivateKeyFromString(AnsiString(Key.KeyData));
        finally
          Key.KeyData := '';
          Key.KeyPub := '';
        end;
      end;
  end;
  AJob.Timer.Enabled := True;
  try
    AJob.SSH.Connect;
  except
    on E: Exception do
    begin
      Outcome := ClassifyConnectError(E.Message, AJob.Stage, ErrorCode);
      FinishJob(AJob, Outcome, ErrorCode, '', E.Message, -1, False);
    end;
  end;
end;

function TNTizginScriptRunService.FindBySSH(
  ASSH: TnbSSHClient): TNTizginScriptRunJob;
var
  Job: TNTizginScriptRunJob;
begin
  Result := nil;
  for Job in FJobs do
    if Job.SSH = ASSH then
      Exit(Job);
end;

function TNTizginScriptRunService.FindByTimer(
  ATimer: TTimer): TNTizginScriptRunJob;
var
  Job: TNTizginScriptRunJob;
begin
  Result := nil;
  for Job in FJobs do
    if Job.Timer = ATimer then
      Exit(Job);
end;

procedure TNTizginScriptRunService.HandleAuthenticating(Sender: TObject);
var
  Job: TNTizginScriptRunJob;
begin
  Job := FindBySSH(Sender as TnbSSHClient);
  if (Job = nil) or not Job.Active then Exit;
  Job.Stage := srsAuthenticating;
  SaveStage(Job);
  NotifyProgress(Job.Server.Id, Job.Stage, sttsRunning, sroNone, '');
end;
procedure TNTizginScriptRunService.HandleConnected(Sender: TObject);
var
  Job: TNTizginScriptRunJob;
begin
  Job := FindBySSH(Sender as TnbSSHClient);
  if (Job = nil) or not Job.Active then
    Exit;
  Job.Connected := True;
  Job.Stage := srsAuthenticating;
  Job.Timer.Enabled := False;
  Job.Timer.Interval := 20000;
  Job.Timer.Enabled := True;
  Job.SSH.WriteString(Job.Launch.Start(Job.Script.DisplayName, Job.Script.Body,
    Job.BeginMarker, Job.EndMarker));
end;

procedure TNTizginScriptRunService.HandleRead(Sender: TObject;
  const AData: string);
var
  Job: TNTizginScriptRunJob;
  BeginPos, EndPos, SearchPos, CodePos, LineEnd, ExitCode,
    CandidateExitCode: Integer;
  Output, ExitText, LowerData: string;
begin
  Job := FindBySSH(Sender as TnbSSHClient);
  if (Job = nil) or not Job.Active then
    Exit;
  if not Job.CommandSent then
  begin
    var Payload := Job.Launch.TakePayload(AData);
    if Payload = '' then Exit;
    Job.Timer.Enabled := False;
    Job.Timer.Interval := 180000;
    Job.Timer.Enabled := True;
    Job.CommandSent := True;
    Job.Stage := srsExecuting;
    SaveStage(Job);
    NotifyProgress(Job.Server.Id, Job.Stage, sttsRunning, sroNone, '');
    if Job.Active then Job.SSH.WriteString(Payload);
    Exit;
  end;
  Job.Buffer := Job.Buffer + AData;

  EndPos := 0;
  ExitCode := -1;
  SearchPos := Pos(Job.EndMarker + ':', Job.Buffer);
  while SearchPos > 0 do
  begin
    CodePos := SearchPos + Length(Job.EndMarker) + 1;
    LineEnd := CodePos;
    while (LineEnd <= Length(Job.Buffer)) and
      not CharInSet(Job.Buffer[LineEnd], [#10, #13]) do
      Inc(LineEnd);
    ExitText := Trim(Copy(Job.Buffer, CodePos, LineEnd - CodePos));
    if (LineEnd <= Length(Job.Buffer)) and
      TryStrToInt(ExitText, CandidateExitCode) then
    begin
      EndPos := SearchPos;
      ExitCode := CandidateExitCode;
    end;
    SearchPos := PosEx(Job.EndMarker + ':', Job.Buffer,
      SearchPos + Length(Job.EndMarker) + 1);
  end;

  BeginPos := 0;
  SearchPos := Pos(Job.BeginMarker, Job.Buffer);
  while (SearchPos > 0) and ((EndPos = 0) or (SearchPos < EndPos)) do
  begin
    BeginPos := SearchPos;
    SearchPos := PosEx(Job.BeginMarker, Job.Buffer,
      SearchPos + Length(Job.BeginMarker));
  end;

  if (BeginPos <= 0) or (EndPos <= 0) or (EndPos <= BeginPos) then
  begin
    LowerData := LowerCase(AData);
    if Job.CommandSent and
      ((Pos('[sudo] password', LowerData) > 0) or
       (Pos('password:', LowerData) > 0) or
       (Pos('passphrase:', LowerData) > 0) or
       (Pos('enter passphrase', LowerData) > 0) or
       (Pos('verification code:', LowerData) > 0)) then
      FinishJob(Job, sroExecutionFailed, 'interactive_prompt', Job.PartialOutput,
        'Script requested interactive input.', -1, False);
    Exit;
  end;

  Output := Trim(Copy(Job.Buffer, BeginPos + Length(Job.BeginMarker),
    EndPos - BeginPos - Length(Job.BeginMarker)));
  if ExitCode = 0 then
    FinishJob(Job, sroSuccess, '', Output, '', ExitCode)
  else
    FinishJob(Job, sroExecutionFailed, 'script_exit_code', Output, '', ExitCode);
end;
procedure TNTizginScriptRunService.HandleError(Sender: TObject;
  const AMessage: string);
var
  Job: TNTizginScriptRunJob;
  Outcome: TScriptRunOutcome;
  ErrorCode: string;
begin
  Job := FindBySSH(Sender as TnbSSHClient);
  if (Job <> nil) and Job.Active then
  begin
    if Job.Connected or Job.CommandSent then
      FinishJob(Job, sroExecutionFailed, 'connection_lost', Job.PartialOutput, AMessage, -1, False)
    else
    begin
      Outcome := ClassifyConnectError(AMessage, Job.Stage, ErrorCode);
      FinishJob(Job, Outcome, ErrorCode, Trim(Job.Buffer), AMessage, -1, False);
    end;
  end;
end;

procedure TNTizginScriptRunService.HandleDisconnected(Sender: TObject);
var
  Job: TNTizginScriptRunJob;
begin
  Job := FindBySSH(Sender as TnbSSHClient);
  if (Job <> nil) and Job.Active then
    if Job.Connected or Job.CommandSent then
      FinishJob(Job, sroExecutionFailed, 'connection_lost', Job.PartialOutput,
        'SSH connection lost.', -1, False)
    else if Job.Stage = srsAuthenticating then
      FinishJob(Job, sroAuthenticationFailed, 'authentication_rejected',
        Trim(Job.Buffer), 'SSH authentication failed.', -1, False)
    else
      FinishJob(Job, sroConnectionFailed, 'network_unreachable', Trim(Job.Buffer),
        'SSH connection failed.', -1, False);
end;

procedure TNTizginScriptRunService.HandleTimeout(Sender: TObject);
var
  Job: TNTizginScriptRunJob;
begin
  Job := FindByTimer(Sender as TTimer);
  if (Job <> nil) and Job.Active then
    if Job.CommandSent then
      FinishJob(Job, sroExecutionFailed, 'execution_timeout', Job.PartialOutput,
        'Script execution timed out.', -1, False)
    else if Job.Connected then
      FinishJob(Job, sroExecutionFailed, 'receiver_timeout', '',
        'Script receiver did not respond.', -1, False)
    else if Job.Stage = srsAuthenticating then
      FinishJob(Job, sroAuthenticationFailed, 'authentication_timeout',
        Trim(Job.Buffer), 'SSH authentication timed out.', -1, False)
    else
      FinishJob(Job, sroConnectionFailed, 'connect_timeout', Trim(Job.Buffer),
        'SSH connection timed out.', -1, False);
end;
procedure TNTizginScriptRunService.FinishJob(AJob: TNTizginScriptRunJob;
  AOutcome: TScriptRunOutcome; const AErrorCode, AOutput, AError: string;
  AExitCode: Integer; AHasExitCode: Boolean);
var
  Obj, VarsObj: TJSONObject;
  Binding: TNTizginScriptVariableBinding;
  Index: Integer;
  StatusText, OutputText, ErrorText: string;
begin
  if FClosing or (AJob = nil) or not AJob.Active then Exit;
  AJob.Active := False;
  AJob.Stop;
  try
    OutputText := MaskScriptSecrets(CleanTerminalOutput(AOutput), AJob.Context);
    ErrorText := MaskScriptSecrets(AError, AJob.Context);
    try
      FRunRepository.CompleteTarget(FRunId, AJob.Server.Id, AOutcome, AJob.Stage,
        AErrorCode, AExitCode, AHasExitCode, OutputText, ErrorText);
    except
      FHasPersistenceError := True;
    end;

    Obj := TJSONObject.Create;
    try
      Obj.AddPair('serverId', TJSONNumber.Create(AJob.Server.Id));
      Obj.AddPair('server', AJob.Server.DisplayName);
      Obj.AddPair('host', AJob.Server.Host);
      Obj.AddPair('port', TJSONNumber.Create(AJob.Server.Port));
      Obj.AddPair('username', AJob.Server.Username);
      Obj.AddPair('taskState', 'completed');
      Obj.AddPair('finalOutcome', ScriptRunOutcomeToDb(AOutcome));
      Obj.AddPair('finalStage', ScriptRunStageToDb(AJob.Stage));
      Obj.AddPair('errorCode', AErrorCode);
      if AHasExitCode then Obj.AddPair('exitCode', TJSONNumber.Create(AExitCode))
      else Obj.AddPair('exitCode', TJSONNull.Create);
      Obj.AddPair('output', OutputText);
      Obj.AddPair('error', ErrorText);
      VarsObj := TJSONObject.Create;
      for Binding in AJob.Context.Values do
        if Binding.VariableDef.IsSecret then VarsObj.AddPair(Binding.VariableDef.Name, '<redacted>')
        else VarsObj.AddPair(Binding.VariableDef.Name, Binding.Value);
      Obj.AddPair('variables', VarsObj);
      Obj.AddPair('startedAt', DateToISO8601(AJob.StartedAt, False));
      Obj.AddPair('finishedAt', DateToISO8601(Now, False));
      Obj.AddPair('durationMs', TJSONNumber.Create(MilliSecondsBetween(Now, AJob.StartedAt)));
      FResults.Add(Obj.ToJSON);
    finally
      Obj.Free;
    end;

    case AOutcome of
      sroSuccess: Inc(FSucceeded);
      sroConnectionFailed: begin Inc(FFailed); Inc(FConnectionFailed); end;
      sroAuthenticationFailed: begin Inc(FFailed); Inc(FAuthenticationFailed); end;
      sroExecutionFailed: begin Inc(FFailed); Inc(FExecutionFailed); end;
    end;
    StatusText := ScriptRunOutcomeToDb(AOutcome);
    NotifyProgress(AJob.Server.Id, AJob.Stage, sttsCompleted, AOutcome, StatusText);
  finally
    Dec(FActiveCount);
    Index := FJobs.IndexOf(AJob);
    if Index >= 0 then
    begin
      FRetiring.Add(FJobs.Extract(AJob));
      FRetireTimer.Enabled := True;
    end;
  end;
  NotifyBatch(Format('Готово %d/%d · успешно %d · сеть %d · авторизация %d · выполнение %d',
    [FSucceeded + FFailed, FTotal, FSucceeded, FConnectionFailed,
     FAuthenticationFailed, FExecutionFailed]));
  StartNext;
end;
procedure TNTizginScriptRunService.FinishBatch;
var
  FileName, Text, ReportError: string;
  HistorySaved: Boolean;
begin
  FBatchStatus := sbrCompleted;
  HistorySaved := False;
  try
    if FHasPersistenceError then
    begin
      FBatchStatus := sbrInterrupted;
      FRunRepository.InterruptRun(FRunId);
    end
    else
      FRunRepository.FinalizeRun(FRunId, sbrCompleted);
    HistorySaved := True;
  except
    FHasPersistenceError := True;
    FBatchStatus := sbrInterrupted;
    try
      FRunRepository.InterruptRun(FRunId);
      HistorySaved := True;
    except
      { The existing startup recovery will retry when storage is available. }
    end;
  end;
  FileName := '';
  ReportError := '';
  try
    FileName := WriteBatchResult;
  except
    on E: Exception do ReportError := E.ClassName;
  end;
  FLastResultFile := FileName;
  Text := Format('Завершено · успешно %d · сеть %d · авторизация %d · выполнение %d',
    [FSucceeded, FConnectionFailed, FAuthenticationFailed, FExecutionFailed]);
  if FHasPersistenceError then
    Text := Text + ' · история неполная (interrupted)';
  if not HistorySaved then
    Text := Text + ' · состояние истории не удалось сохранить';
  if FileName <> '' then Text := Text + ' · ' + TPath.GetFileName(FileName);
  if ReportError <> '' then Text := Text + ' · JSON не сохранён: ' + ReportError;
  SetLength(FQueue, 0);
  SetLength(FContextQueue, 0);
  FActive := False;
  { No old-batch mutation after this reentrant callback. }
  NotifyBatch(Text);
end;
function TNTizginScriptRunService.WriteBatchResult: string;
var
  Root, ScriptObj, RunObj, SummaryObj, GlobalVarsObj: TJSONObject;
  Results: TJSONArray;
  I: Integer;
  Dir, Name: string;
  Value: TJSONValue;
  Binding: TNTizginScriptVariableBinding;
begin
  Dir := NTizginDataSubdir('script-runs');
  Name := FormatDateTime('yyyy-mm-dd_hh-nn-ss', FStartedAt) + '_' + IntToStr(FRunId) + '_script_batch.json';
  Result := TPath.Combine(Dir, Name);
  Root := TJSONObject.Create;
  try
    Root.AddPair('schemaVersion', TJSONNumber.Create(4));
    Root.AddPair('runId', TJSONNumber.Create(FRunId));
    if FParentRunId <> 0 then Root.AddPair('parentRunId', TJSONNumber.Create(FParentRunId))
    else Root.AddPair('parentRunId', TJSONNull.Create);
    ScriptObj := TJSONObject.Create;
    ScriptObj.AddPair('id', TJSONNumber.Create(FScript.Id));
    ScriptObj.AddPair('name', FScript.DisplayName);
    ScriptObj.AddPair('bodySnapshot', FScript.Body);
    if FScript.ResultFormat <> '' then
      ScriptObj.AddPair('resultFormat', FScript.ResultFormat);
    Root.AddPair('script', ScriptObj);
    GlobalVarsObj := TJSONObject.Create;
    var Globals := CommonScriptVariables(FContextQueue);
    for Binding in Globals.Values do
      if Binding.VariableDef.IsSecret then
        GlobalVarsObj.AddPair(Binding.VariableDef.Name, '<redacted>')
      else
        GlobalVarsObj.AddPair(Binding.VariableDef.Name, Binding.Value);
    Root.AddPair('globalVariablesSnapshot', GlobalVarsObj);
    RunObj := TJSONObject.Create;
    RunObj.AddPair('status', ScriptBatchRunStatusToDb(FBatchStatus));
    RunObj.AddPair('mode', 'batch_isolated_parallel');
    RunObj.AddPair('parallelLimit', TJSONNumber.Create(FParallelLimit));
    RunObj.AddPair('startedAt', DateToISO8601(FStartedAt, False));
    RunObj.AddPair('finishedAt', DateToISO8601(Now, False));
    Root.AddPair('run', RunObj);
    SummaryObj := TJSONObject.Create;
    SummaryObj.AddPair('total', TJSONNumber.Create(FTotal));
    SummaryObj.AddPair('success', TJSONNumber.Create(FSucceeded));
    SummaryObj.AddPair('failed', TJSONNumber.Create(FFailed));
    SummaryObj.AddPair('connectionFailed', TJSONNumber.Create(FConnectionFailed));
    SummaryObj.AddPair('authenticationFailed', TJSONNumber.Create(FAuthenticationFailed));
    SummaryObj.AddPair('executionFailed', TJSONNumber.Create(FExecutionFailed));
    Root.AddPair('summary', SummaryObj);
    Results := TJSONArray.Create;
    for I := 0 to FResults.Count - 1 do
    begin
      Value := TJSONObject.ParseJSONValue(FResults[I]);
      if Value <> nil then
        Results.AddElement(Value);
    end;
    Root.AddPair('results', Results);
    TFile.WriteAllText(Result, Root.Format(2), TEncoding.UTF8);
  finally
    Root.Free;
  end;
end;

procedure TNTizginScriptRunService.NotifyProgress(AServerId: Integer;
  AStage: TScriptRunStage; ATaskState: TScriptTargetTaskState;
  AOutcome: TScriptRunOutcome; const AText: string);
begin
  if FClosing then Exit;
  try
    if Assigned(FOnProgress) then
      FOnProgress(Self, AServerId, AStage, ATaskState, AOutcome, AText);
  except
    { A UI subscriber must not strand a slot or become an SSH failure. }
  end;
end;

procedure TNTizginScriptRunService.NotifyBatch(const AText: string);
begin
  if FClosing then Exit;
  try
    if Assigned(FOnBatchState) then
      FOnBatchState(Self, FActive, AText);
  except
    { Batch state is already settled before notifying the UI. }
  end;
end;

end.
