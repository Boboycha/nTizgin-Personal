unit NTizgin.SFTP.TransferManager;

interface

uses
  System.Classes, System.Generics.Collections,
  nbFilePane, nbSFTPClient, nbSFTPTransfer;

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
    FTransfer: TnbSFTPTransfer;
    FEndpoints: TList<INTizginSFTPTransferEndpoint>;
    FListeners: TList<TMethod>;
    FOnStateChanged: TNTizginSFTPTransferStateEvent;
    FBatchTotal: Integer;
    FBatchCompleted: Integer;
    FLastStatus: string;
    FLastDone: Int64;
    FLastTotal: Int64;
    FLastBusy: Boolean;
    procedure QueueEntry(const ASource, ATarget: INTizginSFTPTransferEndpoint;
      const AEntry: TnbFileEntry);
    procedure HandleProgress(Sender: TObject; APhase: TnbTransferPhase;
      ADone, ATotal: Int64);
    procedure HandleDone(Sender: TObject);
    procedure HandleError(Sender: TObject; const AMsg: string);
    function BatchPercent(ADone, ATotal: Int64): Integer;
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
  FTransfer := TnbSFTPTransfer.Create(Self);
  FTransfer.OnProgress := HandleProgress;
  FTransfer.OnDone := HandleDone;
  FTransfer.OnError := HandleError;
end;

destructor TNTizginSFTPTransferManager.Destroy;
begin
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

procedure TNTizginSFTPTransferManager.QueueEntry(const ASource,
  ATarget: INTizginSFTPTransferEndpoint; const AEntry: TnbFileEntry);
var
  SourcePath, TargetPath: string;
begin
  SourcePath := ASource.GetSource.Combine(
    ASource.GetFilePane.CurrentPath, AEntry.Name);
  TargetPath := ATarget.GetSource.Combine(
    ATarget.GetFilePane.CurrentPath, AEntry.Name);

  if ASource.GetIsLocal and ATarget.GetIsLocal then
    FTransfer.StartLocalCopy(SourcePath, TargetPath, AEntry.IsDir)
  else if ASource.GetIsLocal then
    FTransfer.StartUpload(SourcePath, ATarget.GetClient, TargetPath,
      AEntry.IsDir)
  else if ATarget.GetIsLocal then
    FTransfer.StartDownload(ASource.GetClient, SourcePath, TargetPath,
      AEntry.IsDir)
  else
    FTransfer.Start(ASource.GetClient, SourcePath, ATarget.GetClient,
      TargetPath, AEntry.IsDir);
end;

procedure TNTizginSFTPTransferManager.Transfer(const ASource,
  ATarget: INTizginSFTPTransferEndpoint);
var
  Entries: TnbFileEntryArray;
  Entry: TnbFileEntry;
  WasBusy: Boolean;
begin
  if (ASource = nil) or (ATarget = nil) or (ASource = ATarget) then Exit;
  if not ASource.GetReady then
    raise Exception.Create('Источник SFTP не подключён.');
  if not ATarget.GetReady then
    raise Exception.Create('Назначение SFTP не подключено.');
  Entries := ASource.GetFilePane.SelectedEntries;
  if Length(Entries) = 0 then
    raise Exception.Create('Выберите файл или каталог для передачи.');

  WasBusy := FTransfer.Busy;
  if not WasBusy then
  begin
    FBatchTotal := 0;
    FBatchCompleted := 0;
  end;
  Inc(FBatchTotal, Length(Entries));
  for Entry in Entries do
    QueueEntry(ASource, ATarget, Entry);
  NotifyState(Format('%d/%d | файл 0%% | всего %d%%',
    [FBatchCompleted + 1, FBatchTotal, BatchPercent(0, 0)]),
    BatchPercent(0, 0), 100, True);
end;

procedure TNTizginSFTPTransferManager.CancelCurrent;
begin
  if FTransfer.Busy then
  begin
    FTransfer.ClearQueue;
    FTransfer.Cancel;
  end;
end;

function TNTizginSFTPTransferManager.Busy: Boolean;
begin
  Result := FTransfer.Busy;
end;

procedure TNTizginSFTPTransferManager.HandleProgress(Sender: TObject;
  APhase: TnbTransferPhase; ADone, ATotal: Int64);
var
  FilePercent, OverallPercent: Integer;
begin
  if ATotal > 0 then
    FilePercent := Round(Min(1.0, ADone / ATotal) * 100)
  else
    FilePercent := 0;
  OverallPercent := BatchPercent(ADone, ATotal);
  NotifyState(Format('%d/%d | файл %d%% | всего %d%%',
    [FBatchCompleted + 1, FBatchTotal, FilePercent, OverallPercent]),
    OverallPercent, 100, True);
end;

procedure TNTizginSFTPTransferManager.HandleDone(Sender: TObject);
var
  Endpoint: INTizginSFTPTransferEndpoint;
begin
  Inc(FBatchCompleted);
  for Endpoint in FEndpoints do
    if Endpoint.GetFilePane <> nil then
      Endpoint.GetFilePane.Refresh;
  if FTransfer.PendingCount > 0 then
    NotifyState(Format('%d/%d | всего %d%%',
      [FBatchCompleted + 1, FBatchTotal, BatchPercent(0, 0)]),
      BatchPercent(0, 0), 100, True)
  else
    NotifyState(Format('Передано объектов: %d', [FBatchCompleted]),
      100, 100, False);
end;

procedure TNTizginSFTPTransferManager.HandleError(Sender: TObject;
  const AMsg: string);
begin
  if SameText(AMsg, 'Transfer cancelled') then
  begin
    FBatchTotal := 0;
    FBatchCompleted := 0;
    NotifyState('Передача отменена', 0, 100, False);
    Exit;
  end;
  Inc(FBatchCompleted);
  if FTransfer.PendingCount > 0 then
    NotifyState(Format('Ошибка объекта %d из %d: %s',
      [FBatchCompleted, FBatchTotal, AMsg]), BatchPercent(0, 0), 100, True)
  else
    NotifyState('Ошибка передачи: ' + AMsg, 0, 100, False);
end;

function TNTizginSFTPTransferManager.BatchPercent(ADone,
  ATotal: Int64): Integer;
var
  CompletedPart: Double;
begin
  if FBatchTotal <= 0 then
    Exit(0);
  CompletedPart := FBatchCompleted;
  if (ATotal > 0) and (ADone > 0) then
    CompletedPart := CompletedPart + Min(1.0, ADone / ATotal);
  Result := Round(CompletedPart * 100 / FBatchTotal);
  if Result < 0 then
    Result := 0
  else if Result > 100 then
    Result := 100;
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
