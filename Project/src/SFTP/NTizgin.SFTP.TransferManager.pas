unit NTizgin.SFTP.TransferManager;

interface

uses
  System.Classes, System.Generics.Collections, FMX.Types,
  nbFilePane, nbSFTPClient, nbSFTPTransfer, nbSFTPTransfer.Queue;

type
  INTizginSFTPTransferEndpoint = interface
    ['{8A16D89D-211D-4F37-9268-7F837281B79B}']
    function GetFilePane: TnbFilePane;
    function GetClient: TnbSFTPClient;
    function GetSource: InbFileSource;
    function GetIsLocal: Boolean;
    function GetReady: Boolean;
    function GetDisplayName: string;
  end;

  TNTizginSFTPTransferStateEvent = procedure(Sender: TObject;
    const AStatus: string; ADone, ATotal: Int64; ABusy: Boolean) of object;

  TNTizginSFTPTransferManager = class(TComponent)
  private
    FQueue: TnbTransferQueue;
    FEndpoints: TList<INTizginSFTPTransferEndpoint>;
    FListeners: TList<TMethod>;
    FOnStateChanged: TNTizginSFTPTransferStateEvent;
    FLastStatus: string;
    FLastDone, FLastTotal, FRevision: Int64;
    FLastBusy: Boolean;
    FQueueTimer: TTimer;
    procedure QueueTick(Sender: TObject);
    procedure Publish;
    procedure NotifyState(const AStatus: string; ADone, ATotal: Int64;
      ABusy: Boolean);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure RegisterEndpoint(const AEndpoint: INTizginSFTPTransferEndpoint);
    procedure UnregisterEndpoint(const AEndpoint: INTizginSFTPTransferEndpoint);
    procedure Subscribe(const AListener: TNTizginSFTPTransferStateEvent);
    procedure Unsubscribe(const AListener: TNTizginSFTPTransferStateEvent);
    function FindEndpoint(AFilePane: TnbFilePane): INTizginSFTPTransferEndpoint;
    procedure Transfer(const ASource, ATarget: INTizginSFTPTransferEndpoint);
    procedure CancelCurrent;
    function Busy: Boolean;
    procedure SetParallelism(Value: Integer);
    procedure CancelItem(Index: Integer);
    procedure CancelBranch(Root: Integer; const Prefix: string);
    procedure Retry(Index: Integer);
    procedure Dismiss;
    property Queue: TnbTransferQueue read FQueue;
    property OnStateChanged: TNTizginSFTPTransferStateEvent
      read FOnStateChanged write FOnStateChanged;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.Math;

constructor TNTizginSFTPTransferManager.Create(AOwner: TComponent);
begin
  inherited;
  FEndpoints := TList<INTizginSFTPTransferEndpoint>.Create;
  FListeners := TList<TMethod>.Create;
  FQueueTimer := TTimer.Create(Self);
  FQueueTimer.Enabled := False;
  FQueueTimer.Interval := 120;
  FQueueTimer.OnTimer := QueueTick;
  FQueue := TnbTransferQueue.Create;
  FQueue.OnExpanded := QueueTick;
end;

destructor TNTizginSFTPTransferManager.Destroy;
begin
  if FQueueTimer <> nil then FQueueTimer.Enabled := False;
  FQueue.Free;
  FEndpoints.Clear;
  FEndpoints.Free;
  FListeners.Free;
  inherited;
end;

procedure TNTizginSFTPTransferManager.RegisterEndpoint(
  const AEndpoint: INTizginSFTPTransferEndpoint);
begin
  if (AEndpoint <> nil) and (FEndpoints.IndexOf(AEndpoint) < 0) then
    FEndpoints.Add(AEndpoint);
end;

procedure TNTizginSFTPTransferManager.UnregisterEndpoint(
  const AEndpoint: INTizginSFTPTransferEndpoint);
begin
  if AEndpoint <> nil then
    FEndpoints.Remove(AEndpoint);
end;

procedure TNTizginSFTPTransferManager.Subscribe(
  const AListener: TNTizginSFTPTransferStateEvent);
var
  Method: TMethod;
begin
  if not Assigned(AListener) then Exit;
  Method := TMethod(AListener);
  if FListeners.IndexOf(Method) < 0 then
    FListeners.Add(Method);
  if FLastStatus <> '' then
    AListener(Self, FLastStatus, FLastDone, FLastTotal, FLastBusy);
end;

procedure TNTizginSFTPTransferManager.Unsubscribe(
  const AListener: TNTizginSFTPTransferStateEvent);
begin
  if Assigned(AListener) then
    FListeners.Remove(TMethod(AListener));
end;

function TNTizginSFTPTransferManager.FindEndpoint(
  AFilePane: TnbFilePane): INTizginSFTPTransferEndpoint;
var
  Endpoint: INTizginSFTPTransferEndpoint;
begin
  Result := nil;
  for Endpoint in FEndpoints do
    if Endpoint.GetFilePane = AFilePane then
      Exit(Endpoint);
end;

procedure TNTizginSFTPTransferManager.Transfer(const ASource,
  ATarget: INTizginSFTPTransferEndpoint);
begin
  if (ASource = nil) or (ATarget = nil) or (ASource = ATarget) then Exit;
  if not ASource.GetReady then
    raise Exception.Create('Источник SFTP не подключён.');
  if not ATarget.GetReady then
    raise Exception.Create('Назначение SFTP не подключено.');
  var Entries := ASource.GetFilePane.SelectedEntries;
  if Length(Entries) = 0 then
    raise Exception.Create('Выберите файл или каталог для передачи.');

  var Job := Default(TnbSFTPTransferJob);
  Job.SourceIsLocal := ASource.GetIsLocal;
  Job.TargetIsLocal := ATarget.GetIsLocal;
  if not Job.SourceIsLocal then ASource.GetClient.ExportConnectionInfo(Job.SourceInfo);
  if not Job.TargetIsLocal then ATarget.GetClient.ExportConnectionInfo(Job.TargetInfo);
  if not Busy then FQueue.Clear;
  try
    for var Entry in Entries do
    begin
      Job.SourcePath := ASource.GetSource.Combine(ASource.GetFilePane.CurrentPath, Entry.Name);
      Job.TargetPath := ATarget.GetSource.Combine(ATarget.GetFilePane.CurrentPath, Entry.Name);
      Job.IsDir := Entry.IsDir;
      FQueue.Add(Job, Entry.Name);
    end;
  finally
    FQueue.StartPending;
    Publish;
  end;
end;

procedure TNTizginSFTPTransferManager.SetParallelism(Value: Integer);
begin
  FQueue.Limit := Value;
  Publish;
end;

procedure TNTizginSFTPTransferManager.CancelItem(Index: Integer);
begin
  FQueue.Cancel(Index);
  Publish;
end;

procedure TNTizginSFTPTransferManager.CancelBranch(Root: Integer; const Prefix: string);
begin
  if (Root < 0) or (Root >= FQueue.Count) or not Prefix.EndsWith('/') then Exit;
  for var I := Root + 1 to FQueue.Count - 1 do
    if (FQueue[I].Parent = FQueue[Root]) and FQueue[I].Name.StartsWith(Prefix) then
      FQueue.Cancel(I);
  Publish;
end;

procedure TNTizginSFTPTransferManager.CancelCurrent;
begin
  FQueue.CancelAll;
  Publish;
end;

procedure TNTizginSFTPTransferManager.Retry(Index: Integer);
begin
  if Index = -1 then
  begin
    for var I := 0 to FQueue.Count-1 do
      if FQueue[I].State = jsFailed then FQueue.Retry(I);
  end
  else FQueue.Retry(Index);
  FQueue.StartPending;
  Publish;
end;

procedure TNTizginSFTPTransferManager.Dismiss;
begin
  if Busy then Exit;
  FQueue.Clear;
  NotifyState(FLastStatus,FLastDone,FLastTotal,False);
end;

function TNTizginSFTPTransferManager.Busy: Boolean;
begin
  Result := FLastBusy or FQueue.Busy;
end;

procedure TNTizginSFTPTransferManager.QueueTick(Sender: TObject);
begin
  if (FRevision <> FQueue.Revision) or not FQueue.Busy then Publish;
end;

procedure TNTizginSFTPTransferManager.Publish;
var
  Complete, Errors, Cancelled, Total: Integer;
  Percent: Int64;
  Status, FirstError: string;
begin
  FRevision := FQueue.Revision;
  Complete := 0;
  Errors := 0;
  Cancelled := 0;
  Total := 0;
  Percent := 0;
  for var I := 0 to FQueue.Count-1 do
  begin
    var Item := FQueue[I];
    // A prepared folder is a summary, not another copy of its children.
    if Item.HasChildren then Continue;
    Inc(Total);
    case Item.State of
      jsDone: Inc(Complete);
      jsCancelled: Inc(Cancelled);
      jsFailed:
        begin
          Inc(Errors);
          if FirstError = '' then FirstError := Item.Name + ': ' + Item.Error;
        end;
    end;
    if Item.State in [jsFailed,jsCancelled] then Inc(Percent,100)
    else Inc(Percent,Item.Percent);
  end;
  var Running := FQueue.Busy;
  FQueueTimer.Enabled := Running;
  if Running then
    Status := Format('Готово %d из %d · в работе %d · %d%%',
      [Complete,Total,FQueue.ActiveCount,Percent div Max(1,Total)])
  else
  begin
    Status := Format('Передано объектов: %d', [Complete]);
    if Errors > 0 then Status := Status + Format(', ошибок: %d. %s',[Errors,FirstError]);
    if Cancelled > 0 then Status := Status + Format(' · отменено: %d',[Cancelled]);
    if FQueue.Skipped > 0 then Status := Status +
      Format(' · пропущено служебных объектов: %d',[FQueue.Skipped]);
  end;
  var Refresh := FLastBusy and not Running;
  NotifyState(Status, Percent div Max(1,Total), 100, Running);
  if Refresh then
    for var Endpoint in FEndpoints.ToArray do
      if Endpoint.GetFilePane <> nil then Endpoint.GetFilePane.Refresh;
end;

procedure TNTizginSFTPTransferManager.NotifyState(const AStatus: string;
  ADone, ATotal: Int64; ABusy: Boolean);
var
  Method: TMethod;
  Listener: TNTizginSFTPTransferStateEvent;
begin
  FLastStatus := AStatus;
  FLastDone := ADone;
  FLastTotal := ATotal;
  FLastBusy := ABusy;
  if Assigned(FOnStateChanged) then
    FOnStateChanged(Self, AStatus, ADone, ATotal, ABusy);
  for Method in FListeners.ToArray do
  begin
    TMethod(Listener) := Method;
    Listener(Self, AStatus, ADone, ATotal, ABusy);
  end;
end;

end.
