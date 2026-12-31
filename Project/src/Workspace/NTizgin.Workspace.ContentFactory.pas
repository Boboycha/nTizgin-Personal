unit NTizgin.Workspace.ContentFactory;

interface

uses
  System.Classes, System.Generics.Collections, System.JSON,
  nbDocking.Types,
  NTizgin.Database.Local, NTizgin.Servers.Model, NTizgin.Servers.Repository,
  NTizgin.SFTP.Types,
  NTizgin.Terminal.Pane,
  NTizgin.SFTP.TransferManager;

type
  TWorkspaceServerResolveEvent = function(Sender: TObject; AServerId: Integer;
    out AServer: TLocalServer): Boolean of object;
  TWorkspacePaneFactory = function: TnbDockingPaneContent of object;

  TNTizginWorkspaceContentFactory = class(TComponent)
  private type
    TPendingConnection = class
    public
      Pane: TNTizginTerminalPane;
      Server: TLocalServer;
    end;
  private
    FDatabase: TNTizginLocalDatabase;
    FPanes: TList<TNTizginTerminalPane>;
    FPending: TObjectList<TPendingConnection>;
    FOnThemeRequested: TTerminalThemeRequestedEvent;
    FOnPaneCreated: TTerminalBroadcastToggleEvent;
    FOnFocusModeRequested: TTerminalFocusModeEvent;
    FOnSFTPPathHistoryNeeded: TNTizginSFTPPathHistoryNeededEvent;
    FOnSFTPPathHistoryChanged: TNTizginSFTPPathHistoryChangedEvent;
    FSFTPTransferManager: TNTizginSFTPTransferManager;
    FServerRepository: TLocalServersRepository;
    FOnResolveServer: TWorkspaceServerResolveEvent;
    FCreateBrowser: TWorkspacePaneFactory;
    function AllocateInstance(AServerId, ARequested: Integer): Integer;
    function FindPending(APane: TNTizginTerminalPane): Integer;
    procedure Log(const AMessage: string);
    function LoadKeyForServer(const AServer: TLocalServer): TLocalSSHKey;
  protected
    procedure Notification(AComponent: TComponent;
      Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent; ADatabase: TNTizginLocalDatabase;
      APanes: TList<TNTizginTerminalPane>;
      AOnThemeRequested: TTerminalThemeRequestedEvent;
      AOnPaneCreated: TTerminalBroadcastToggleEvent;
      AOnFocusModeRequested: TTerminalFocusModeEvent;
      ASFTPTransferManager: TNTizginSFTPTransferManager;
      AOnSFTPPathHistoryNeeded: TNTizginSFTPPathHistoryNeededEvent = nil;
      AOnSFTPPathHistoryChanged: TNTizginSFTPPathHistoryChangedEvent = nil); reintroduce;
    destructor Destroy; override;
    function CreateTerminal(AServerId: Integer;
      ARequestedInstance: Integer = 0): TNTizginTerminalPane;
    function CreateLocalTerminal(
      ARequestedInstance: Integer = 0): TNTizginTerminalPane;
    (* Для серверов, которых нет (и не должно быть) в локальной таблице
       local_servers - например, полученных из внешнего каталога "на лету".
       AServer.Id используется только для группировки номеров вкладок при
       повторном подключении к тому же серверу - вызывающая сторона обязана
       передать какой-то стабильный, отличный от реальных local_servers.id
       идентификатор. *)
    function CreateTerminalForServer(const AServer: TLocalServer;
      ARequestedInstance: Integer = 0): TNTizginTerminalPane;
    function CreateContent(const AContentKind: string;
      const AData: TJSONObject): TnbDockingPaneContent;
    procedure Connect(APane: TNTizginTerminalPane);
    procedure ConnectPending;
    procedure ReleaseContent(APane: TnbDockingPaneContent);
    function PendingCount: Integer;
    property OnResolveServer: TWorkspaceServerResolveEvent read FOnResolveServer
      write FOnResolveServer;
    procedure SaveBrowserPages(const Workspace, Snapshot, Pages: string);
    procedure PruneBrowserPages(const Workspace, Snapshot: string);
    function LoadBrowserPages(const Workspace, Snapshot: string): string;
    property OnCreateBrowser: TWorkspacePaneFactory read FCreateBrowser write FCreateBrowser;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.Variants,
  NTizgin.App.Paths;

function JsonInteger(AObject: TJSONObject; const AName: string;
  ADefault: Integer): Integer;
var
  Value: TJSONValue;
begin
  Result := ADefault;
  if AObject = nil then Exit;
  Value := AObject.GetValue(AName);
  if Value <> nil then
    Result := StrToIntDef(Value.Value, ADefault);
end;

function JsonText(AObject: TJSONObject; const AName,
  ADefault: string): string;
var
  Value: TJSONValue;
begin
  Result := ADefault;
  if AObject = nil then Exit;
  Value := AObject.GetValue(AName);
  if Value <> nil then
    Result := Value.Value;
end;

function JsonSingle(AObject: TJSONObject; const AName: string;
  ADefault: Single): Single;
var
  Value: TJSONValue;
  Number: Double;
begin
  Result := ADefault;
  if AObject = nil then Exit;
  Value := AObject.GetValue(AName);
  if (Value <> nil) and TryStrToFloat(Value.Value, Number,
    TFormatSettings.Invariant) then
    Result := Number;
end;

constructor TNTizginWorkspaceContentFactory.Create(AOwner: TComponent;
  ADatabase: TNTizginLocalDatabase; APanes: TList<TNTizginTerminalPane>;
  AOnThemeRequested: TTerminalThemeRequestedEvent;
  AOnPaneCreated: TTerminalBroadcastToggleEvent;
  AOnFocusModeRequested: TTerminalFocusModeEvent;
  ASFTPTransferManager: TNTizginSFTPTransferManager;
  AOnSFTPPathHistoryNeeded: TNTizginSFTPPathHistoryNeededEvent;
  AOnSFTPPathHistoryChanged: TNTizginSFTPPathHistoryChangedEvent);
begin
  inherited Create(AOwner);
  if ADatabase = nil then
    raise EArgumentNilException.Create('ADatabase');
  if APanes = nil then
    raise EArgumentNilException.Create('APanes');
  FDatabase := ADatabase;
  FPanes := APanes;
  FOnThemeRequested := AOnThemeRequested;
  FOnPaneCreated := AOnPaneCreated;
  FOnFocusModeRequested := AOnFocusModeRequested;
  FOnSFTPPathHistoryNeeded := AOnSFTPPathHistoryNeeded;
  FOnSFTPPathHistoryChanged := AOnSFTPPathHistoryChanged;
  FSFTPTransferManager := ASFTPTransferManager;
  FPending := TObjectList<TPendingConnection>.Create(True);
  FServerRepository := TLocalServersRepository.Create(FDatabase);
end;

destructor TNTizginWorkspaceContentFactory.Destroy;
begin
  FPending.Free;
  FServerRepository.Free;
  inherited;
end;

procedure TNTizginWorkspaceContentFactory.Log(const AMessage: string);
begin
  try
    TFile.AppendAllText(NTizginDataFile('ntizgin.log'),
      FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now) +
      ' workspace factory: ' + AMessage + sLineBreak, TEncoding.UTF8);
  except
    // Logging must never prevent workspace recovery.
  end;
end;

function TNTizginWorkspaceContentFactory.AllocateInstance(AServerId,
  ARequested: Integer): Integer;
var
  Pane: TNTizginTerminalPane;
  RequestedAvailable: Boolean;
begin
  RequestedAvailable := ARequested > 0;
  Result := 1;
  for Pane in FPanes do
    if Pane.ServerId = AServerId then
    begin
      if Pane.InstanceNumber >= Result then
        Result := Pane.InstanceNumber + 1;
      if Pane.InstanceNumber = ARequested then
        RequestedAvailable := False;
    end;
  if RequestedAvailable then
    Result := ARequested;
end;

function TNTizginWorkspaceContentFactory.LoadKeyForServer(
  const AServer: TLocalServer): TLocalSSHKey;
var
  Repository: TLocalServersRepository;
begin
  Result := Default(TLocalSSHKey);
  if (AServer.AuthType <> satPublicKey) or (AServer.KeyId = 0) then Exit;
  Repository := TLocalServersRepository.Create(FDatabase);
  try
    try
      Result := Repository.LoadSSHKey(AServer.KeyId);
    except
      on E: Exception do
        Log(Format('SSH key %d for server %d is unavailable: %s',
          [AServer.KeyId, AServer.Id, E.Message]));
    end;
  finally
    Repository.Free;
  end;
end;

function TNTizginWorkspaceContentFactory.CreateTerminal(AServerId,
  ARequestedInstance: Integer): TNTizginTerminalPane;
var
  Repository: TLocalServersRepository;
  Server: TLocalServer;
begin
  Result := nil;
  Repository := TLocalServersRepository.Create(FDatabase);
  try
    try
      Server := Repository.LoadServer(AServerId);
    except
      on E: Exception do
        if not Assigned(FOnResolveServer) or
           not FOnResolveServer(Self, AServerId, Server) then
        begin
          Log(Format('server %d skipped: %s', [AServerId, E.Message]));
          Exit;
        end;
    end;
  finally
    Repository.Free;
  end;
  Result := CreateTerminalForServer(Server, ARequestedInstance);
end;

function TNTizginWorkspaceContentFactory.CreateTerminalForServer(
  const AServer: TLocalServer; ARequestedInstance: Integer): TNTizginTerminalPane;
var
  Pending: TPendingConnection;
begin
  Result := TNTizginTerminalPane.Create(Owner);
  try
    Result.InstanceNumber := AllocateInstance(AServer.Id, ARequestedInstance);
    Result.Prepare(AServer);
    Result.ConfigureSFTP(FDatabase,
      // The manager must outlive this pane's embedded SFTP control.
      TNTizginSFTPTransferManager.Create(Result));
    Result.OnSFTPPathHistoryNeeded := FOnSFTPPathHistoryNeeded;
    Result.OnSFTPPathHistoryChanged := FOnSFTPPathHistoryChanged;
    Result.ConfigureScripts(FDatabase, FServerRepository);
    Result.OnThemeRequested := FOnThemeRequested;
    Result.OnFocusModeRequested := FOnFocusModeRequested;
    FPanes.Add(Result);
    Result.FreeNotification(Self);
    if Assigned(FOnPaneCreated) then
      FOnPaneCreated(Result);

    Pending := TPendingConnection.Create;
    Pending.Pane := Result;
    Pending.Server := AServer;
    FPending.Add(Pending);
  except
    FPanes.Remove(Result);
    Result.Free;
    raise;
  end;
end;

function TNTizginWorkspaceContentFactory.CreateLocalTerminal(
  ARequestedInstance: Integer): TNTizginTerminalPane;
const
  LOCAL_TERMINAL_ID = -1;
begin
  Result := TNTizginTerminalPane.Create(Owner);
  try
    Result.InstanceNumber := AllocateInstance(LOCAL_TERMINAL_ID,
      ARequestedInstance);
    Result.ConfigureScripts(FDatabase, FServerRepository);
    Result.OnThemeRequested := FOnThemeRequested;
    Result.OnFocusModeRequested := FOnFocusModeRequested;
    FPanes.Add(Result);
    Result.FreeNotification(Self);
    if Assigned(FOnPaneCreated) then
      FOnPaneCreated(Result);
    Result.StartLocal;
  except
    FPanes.Remove(Result);
    Result.Free;
    raise;
  end;
end;

procedure TNTizginWorkspaceContentFactory.SaveBrowserPages(
  const Workspace, Snapshot, Pages: string);
begin
  FDatabase.Connection.ExecSQL(
    'INSERT INTO browser_workspace(workspace,snapshot,pages) VALUES(?,?,?)',
    [Workspace, Snapshot, Pages]);
end;

procedure TNTizginWorkspaceContentFactory.PruneBrowserPages(
  const Workspace, Snapshot: string);
begin
  if FDatabase.IsOpen then
    FDatabase.Connection.ExecSQL(
      'DELETE FROM browser_workspace WHERE workspace=? AND snapshot<>?',
      [Workspace, Snapshot]);
end;

function TNTizginWorkspaceContentFactory.LoadBrowserPages(
  const Workspace, Snapshot: string): string;
begin
  Result := '';
  if (Snapshot = '') or not FDatabase.IsOpen then Exit;
  var Q := FDatabase.Connection.ExecSQLScalar(
    'SELECT pages FROM browser_workspace WHERE workspace=? AND snapshot=?',
    [Workspace, Snapshot]);
  if not VarIsNull(Q) and not VarIsEmpty(Q) then Result := Q;
end;

function TNTizginWorkspaceContentFactory.CreateContent(
  const AContentKind: string; const AData: TJSONObject): TnbDockingPaneContent;
var
  ServerId, InstanceNumber, FontStyleValue: Integer;
  LocalPane: TNTizginTerminalPane;
begin
  Result := nil;
  if SameText(Trim(AContentKind), 'browser') then
  begin
    if Assigned(FCreateBrowser) then Result := FCreateBrowser();
    Exit;
  end;
  if SameText(Trim(AContentKind), 'localTerminal') then
  begin
    InstanceNumber := JsonInteger(AData, 'instance', 0);
    LocalPane := CreateLocalTerminal(InstanceNumber);
    LocalPane.ApplyTheme(JsonText(AData, 'themeFile', ''));
    FontStyleValue := JsonInteger(AData, 'fontStyle', Ord(tfsRegular));
    if (FontStyleValue < Ord(Low(TTerminalFontStyle))) or
      (FontStyleValue > Ord(High(TTerminalFontStyle))) then
      FontStyleValue := Ord(tfsRegular);
    LocalPane.ApplyFontSettings(JsonText(AData, 'fontFamily', ''),
      JsonSingle(AData, 'fontSize', 0), TTerminalFontStyle(FontStyleValue));
    Exit(LocalPane);
  end;
  if not SameText(Trim(AContentKind), 'terminal') then
  begin
    Log('unsupported contentKind skipped: ' + AContentKind);
    Exit;
  end;
  ServerId := JsonInteger(AData, 'serverId', 0);
  if ServerId <= 0 then
  begin
    Log('terminal leaf without valid serverId skipped');
    Exit;
  end;
  InstanceNumber := JsonInteger(AData, 'instance', 0);
  Result := CreateTerminal(ServerId, InstanceNumber);
end;

function TNTizginWorkspaceContentFactory.FindPending(
  APane: TNTizginTerminalPane): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to FPending.Count - 1 do
    if FPending[I].Pane = APane then
      Exit(I);
end;

procedure TNTizginWorkspaceContentFactory.Connect(APane: TNTizginTerminalPane);
var
  Index: Integer;
  Pending: TPendingConnection;
  Server: TLocalServer;
  Key: TLocalSSHKey;
begin
  Index := FindPending(APane);
  if Index < 0 then Exit;
  Pending := FPending[Index];
  Server := Pending.Server;
  FPending.Delete(Index);
  if (APane <> nil) and not (csDestroying in APane.ComponentState) then
  begin
    Key := LoadKeyForServer(Server);
    try
      APane.Connect(Server, Key);
    finally
      Key.KeyData := '';
      Key.KeyPub := '';
    end;
  end;
end;

procedure TNTizginWorkspaceContentFactory.ConnectPending;
var
  Items: TArray<TNTizginTerminalPane>;
  I: Integer;
begin
  SetLength(Items, FPending.Count);
  for I := 0 to FPending.Count - 1 do
    Items[I] := FPending[I].Pane;
  for I := 0 to High(Items) do
    Connect(Items[I]);
end;

procedure TNTizginWorkspaceContentFactory.ReleaseContent(
  APane: TnbDockingPaneContent);
var
  Index: Integer;
begin
  if APane = nil then Exit;
  if APane is TNTizginTerminalPane then
  begin
    Index := FindPending(TNTizginTerminalPane(APane));
    if Index >= 0 then
      FPending.Delete(Index);
    FPanes.Remove(TNTizginTerminalPane(APane));
    APane.RemoveFreeNotification(Self);
  end;
  APane.Free;
end;

function TNTizginWorkspaceContentFactory.PendingCount: Integer;
begin
  Result := FPending.Count;
end;

procedure TNTizginWorkspaceContentFactory.Notification(AComponent: TComponent;
  Operation: TOperation);
var
  Index: Integer;
begin
  inherited;
  if (Operation = opRemove) and (AComponent is TNTizginTerminalPane) then
  begin
    Index := FindPending(TNTizginTerminalPane(AComponent));
    if Index >= 0 then
      FPending.Delete(Index);
    FPanes.Remove(TNTizginTerminalPane(AComponent));
  end;
end;

end.
