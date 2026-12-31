unit NTizgin.SFTP.Control;

interface

uses
  System.Classes, System.SysUtils, System.Types, System.UITypes,
  System.Generics.Collections, FMX.Types, FMX.Controls, FMX.Layouts, FMX.Graphics,
  FMX.StdCtrls, FMX.ListBox, NTizgin.Database.Local, NTizgin.Servers.Model,
  NTizgin.SFTP.Types, NTizgin.SFTP.TransferManager, nbFilePane, nbFileSources,
  nbSFTPClient, nbDocking.Types, nbDocking.PaneHost, NTizgin.SFTP.Frame,
  NTizgin.FileEditor.Pane, NTizgin.UI.Shortcuts, NTizgin.UI.Appearance;

type
  TNTizginSFTPControl = class;
  TNTizginSFTPServerEvent = procedure(Sender: TObject; AServerId: Integer) of object;

  TNTizginSFTPPanelBackend = class(TInterfacedObject,
    INTizginSFTPTransferEndpoint)
  private
    FOwner: TNTizginSFTPControl;
    FFilePane: TnbFilePane;
    FClient: TnbSFTPClient;
    FSource: InbFileSource;
    FObservedSource: InbFileSource;
    FIsLocal: Boolean;
    FConnected: Boolean;
    FRecovery: (srNormal, srDisconnected, srResuming);
    FDisplayName: string;
    FServerId: Integer;
    FRecordOnConnected: Boolean;
    FPendingSource: TNTizginSFTPNavigationSource;
    FNavigationPending: Boolean;
    FHistoryKey: string;
    FDeferredPath: string;
    FDeferredSource: TNTizginSFTPNavigationSource;
    FHasDeferredNavigation: Boolean;
    FHistory: TList<string>;
    procedure ResumeForCommand;
    procedure HandleConnected(Sender: TObject);
    procedure HandleDisconnected(Sender: TObject);
    procedure HandleError(Sender: TObject; const AMsg: string);
    procedure DropConnection(const AReason: string);
    function GetFilePane: TnbFilePane;
    function GetClient: TnbSFTPClient;
    function GetSource: InbFileSource;
    function GetIsLocal: Boolean;
    function GetReady: Boolean;
    function GetDisplayName: string;
    procedure SourceListingConfirmed(const APath: string);
    procedure SourceError(const AMsg: string);
    procedure SetHistoryKey(const AKey: string);
    procedure LoadStoredHistory;
    procedure NotifyHistoryChanged;
  public
    constructor Create(AOwner: TNTizginSFTPControl; AFilePane: TnbFilePane);
    destructor Destroy; override;
    procedure SetSource(const ASource: InbFileSource; AIsLocal: Boolean);
    procedure Navigate(const APath: string;
      ASource: TNTizginSFTPNavigationSource);
    property Client: TnbSFTPClient read FClient;
    property Connected: Boolean read FConnected write FConnected;
    property DisplayName: string read FDisplayName write FDisplayName;
  end;

  TNTizginSFTPControl = class(TLayout)
  private
    FMode: TNTizginSFTPMode;
    FDatabase: TNTizginLocalDatabase;
    FTransferManager: TNTizginSFTPTransferManager;
    FServers: TLocalServerArray;
    FSFTPFrame: TNTizginSFTPFrame;
    FNestedDockHost: TnbDockingPaneHost;
    FFileManagerPane: TnbDockingPaneContent;
    FFilePanelsHost: TnbDockingPaneHost;
    FLeftLayout: TnbDockingPaneContent;
    FRightLayout: TnbDockingPaneContent;
    FLeftSelector: TComboBox;
    FRightSelector: TComboBox;
    FLeftPane: TnbFilePane;
    FRightPane: TnbFilePane;
    FLocalPaneButton: TSpeedButton;
    FEmbeddedPresentation: Boolean;
    FLeftBackend: INTizginSFTPTransferEndpoint;
    FRightBackend: INTizginSFTPTransferEndpoint;
    FLocalPaneVisible: Boolean;
    FLocalPaneAttached: Boolean;
    FStatusLabel: TLabel;
    FTransferLabel: TLabel;
    FProgressBar: TProgressBar;
    FCancelButton: TButton;
    FEditorPane: TNTizginFileEditorPane;
    FEditorDockHost: TnbDockingPaneHost;
    FOnNavigationConfirmed: TNTizginSFTPNavigationEvent;
    FOnPathHistoryNeeded: TNTizginSFTPPathHistoryNeededEvent;
    FOnPathHistoryChanged: TNTizginSFTPPathHistoryChangedEvent;
    FOnServerOpened: TNTizginSFTPServerEvent;
    FGlass: TNTizginAppearance;
    FListThemeFile: string;
    FBackground: TAlphaColor;
    FSurface: TAlphaColor;
    FText: TAlphaColor;
    FAccent: TAlphaColor;
    FListFontSize: Single;
    procedure BuildUI;
    procedure PopulateSelector(ASelector: TComboBox);
    procedure HandleSelectorChange(Sender: TObject);
    procedure HandleLeftTransfer(Sender: TObject);
    procedure HandleRightTransfer(Sender: TObject);
    procedure HandleCancelTransfer(Sender: TObject);
    procedure HandleLocalPaneButton(Sender: TObject);
    procedure UpdateLocalPaneAction;
    procedure RequestTransfer(const ASource, ATarget:
      INTizginSFTPTransferEndpoint);
    procedure HandleFileDrop(Sender: TObject; ASourcePane: TnbFilePane);
    class function ResolveDropSource(APane: TnbFilePane):
      INTizginSFTPTransferEndpoint; static;
    procedure HandlePaneError(Sender: TObject; const AMsg: string);
    procedure HandleOpenFile(Sender: TObject; const AFullPath: string;
      const AEntry: TnbFileEntry);
    procedure HandleEditorLayout(Sender: TObject; AExpanded: Boolean);
    procedure HandleEditorClose(Sender: TObject);
    procedure AttachEditor;
    procedure DetachEditor;
    function PromptValue(const ATitle, ALabel: string;
      var AValue: string): Boolean;
    function ConfirmDelete(const AMsg: string): Boolean;
    procedure ConnectBackend(const ABackend: INTizginSFTPTransferEndpoint;
      AServerIndex: Integer);
    procedure ConfigureRemote(TBackend: TNTizginSFTPPanelBackend;
      const AServer: TLocalServer);
    procedure ConfigureLocal(TBackend: TNTizginSFTPPanelBackend);
    procedure AddLocalPaneHeaderAction;
    procedure AddFilePaneActions(AContent: TnbDockingPaneContent;
      APane: TnbFilePane; const ATransferGlyph, ATransferHint: string);
    procedure HandleFilePaneHeaderAction(Sender: TnbDockingPaneContent;
      const AActionId: string);
    procedure SetLocalPaneVisible(AValue: Boolean);
    procedure SetEmbeddedPresentation(AValue: Boolean);
    function GetLocalPaneVisible: Boolean;
    function BackendObject(
      const ABackend: INTizginSFTPTransferEndpoint): TNTizginSFTPPanelBackend;
    procedure NotifyServerConnected(AServerId: Integer);
    procedure BackendNavigationConfirmed(TBackend: TNTizginSFTPPanelBackend;
      const APath: string; ASource: TNTizginSFTPNavigationSource);
    procedure SetStatus(const AText: string);
    procedure HandleTransferState(Sender: TObject; const AStatus: string;
      ADone, ATotal: Int64; ABusy: Boolean);
  public
    constructor Create(AOwner: TComponent; AMode: TNTizginSFTPMode;
      ADatabase: TNTizginLocalDatabase;
      ATransferManager: TNTizginSFTPTransferManager); reintroduce;
    destructor Destroy; override;
    procedure SetServers(const AServers: TLocalServerArray);
    procedure ConnectSingle(AServerId: Integer); overload;
    procedure ConnectSingle(const AServer: TLocalServer); overload;
    procedure NavigateSingle(const APath: string;
      ASource: TNTizginSFTPNavigationSource);
    function CurrentSinglePath: string;
    procedure SetGlass(Value: TNTizginAppearance);
    procedure ApplyColors(ABackground, ASurface, AText, AAccent: TAlphaColor);
    procedure LoadListThemeFromFile(const AFileName: string);
    procedure SetListFontSize(AFontSize: Single);
    procedure UpdateTransferState(const AStatus: string; ADone, ATotal: Int64;
      ABusy: Boolean);
    procedure RestoreEditor;
    procedure DropRemoteConnections(const AReason: string);
    function TryHandleShortcut(ACommand: TNTizginShortcutCommand;
      AFocused: TFmxObject): Boolean;
    function TryHandleFindShortcut(var Key: Word; var KeyChar: WideChar;
      Shift: TShiftState; AFocused: TFmxObject): Boolean;
    property Mode: TNTizginSFTPMode read FMode;
    property LocalPaneVisible: Boolean read GetLocalPaneVisible write SetLocalPaneVisible;
    property EmbeddedPresentation: Boolean read FEmbeddedPresentation
      write SetEmbeddedPresentation;
    property OnNavigationConfirmed: TNTizginSFTPNavigationEvent
      read FOnNavigationConfirmed write FOnNavigationConfirmed;
    property OnPathHistoryNeeded: TNTizginSFTPPathHistoryNeededEvent
      read FOnPathHistoryNeeded write FOnPathHistoryNeeded;
    property OnPathHistoryChanged: TNTizginSFTPPathHistoryChangedEvent
      read FOnPathHistoryChanged write FOnPathHistoryChanged;
    property OnServerOpened: TNTizginSFTPServerEvent
      read FOnServerOpened write FOnServerOpened;
  end;

implementation

uses
  NTizgin.UI.ListRules,
  System.IOUtils, FMX.Dialogs, NTizgin.Servers.Repository,
  NTizgin.UI.DockingChrome, NTizgin.Platform.Confirmation;

type
  TNTizginObservedFileSource = class(TnbFileSourceBase)
  private
    FInner: InbFileSource;
    FOwner: TNTizginSFTPPanelBackend;
    procedure HandleListing(Sender: TObject; const APath: string;
      const AEntries: TnbFileEntryArray);
    procedure HandleError(Sender: TObject; const AMsg: string);
    procedure HandleChanged(Sender: TObject);
  public
    constructor Create(const AInner: InbFileSource;
      AOwner: TNTizginSFTPPanelBackend);
    destructor Destroy; override;
    procedure ListDir(const APath: string); override;
    function ParentDir(const APath: string): string; override;
    function Combine(const ADir, AName: string): string; override;
    procedure MakeDir(const APath: string); override;
    procedure CreateFile(const APath: string); override;
    procedure Rename(const AOldPath, ANewPath: string); override;
    procedure Delete(const APath: string; AIsDir: Boolean); override;
  end;

function NormalizeRemotePath(const APath: string): string;
begin
  Result := Trim(APath).Replace('\', '/');
  while (Length(Result) > 1) and Result.EndsWith('/') do
    Delete(Result, Length(Result), 1);
  if Result = '' then
    Result := '.';
end;

function SFTPHistoryKeyLocal: string;
begin
  Result := 'local';
end;

function SFTPHistoryKeyRemote(AServerId: Integer): string;
begin
  Result := 'remote:' + AServerId.ToString;
end;

constructor TNTizginObservedFileSource.Create(const AInner: InbFileSource;
  AOwner: TNTizginSFTPPanelBackend);
begin
  inherited Create;
  FInner := AInner;
  FOwner := AOwner;
  FInner.OnListing := HandleListing;
  FInner.OnError := HandleError;
  FInner.OnChanged := HandleChanged;
end;

destructor TNTizginObservedFileSource.Destroy;
begin
  if FInner <> nil then
  begin
    FInner.OnListing := nil;
    FInner.OnError := nil;
    FInner.OnChanged := nil;
  end;
  FInner := nil;
  inherited;
end;

procedure TNTizginObservedFileSource.ListDir(const APath: string);
begin
  FOwner.ResumeForCommand;
  FInner.ListDir(APath);
end;

function TNTizginObservedFileSource.ParentDir(const APath: string): string;
begin
  Result := FInner.ParentDir(APath);
end;

function TNTizginObservedFileSource.Combine(const ADir, AName: string): string;
begin
  Result := FInner.Combine(ADir, AName);
end;

procedure TNTizginObservedFileSource.MakeDir(const APath: string);
begin
  FOwner.ResumeForCommand;
  FInner.MakeDir(APath);
end;

procedure TNTizginObservedFileSource.CreateFile(const APath: string);
begin
  FOwner.ResumeForCommand;
  FInner.CreateFile(APath);
end;

procedure TNTizginObservedFileSource.Rename(const AOldPath,
  ANewPath: string);
begin
  FOwner.ResumeForCommand;
  FInner.Rename(AOldPath, ANewPath);
end;

procedure TNTizginObservedFileSource.Delete(const APath: string;
  AIsDir: Boolean);
begin
  FOwner.ResumeForCommand;
  FInner.Delete(APath, AIsDir);
end;

procedure TNTizginObservedFileSource.HandleListing(Sender: TObject;
  const APath: string; const AEntries: TnbFileEntryArray);
begin
  DoListing(APath, AEntries);
  if FOwner <> nil then
    FOwner.SourceListingConfirmed(APath);
end;

procedure TNTizginObservedFileSource.HandleError(Sender: TObject;
  const AMsg: string);
begin
  if FOwner <> nil then
    FOwner.SourceError(AMsg);
  DoError(AMsg);
end;

procedure TNTizginObservedFileSource.HandleChanged(Sender: TObject);
begin
  DoChanged;
end;

constructor TNTizginSFTPPanelBackend.Create(AOwner: TNTizginSFTPControl;
  AFilePane: TnbFilePane);
begin
  inherited Create;
  FOwner := AOwner;
  FFilePane := AFilePane;
  FClient := TnbSFTPClient.Create(nil);
  FClient.OnConnected := HandleConnected;
  FClient.OnDisconnected := HandleDisconnected;
  FClient.OnError := HandleError;
  FHistory := TList<string>.Create;
  FPendingSource := snsUser;
end;

destructor TNTizginSFTPPanelBackend.Destroy;
begin
  FClient.Disconnect;
  FObservedSource := nil;
  FSource := nil;
  FClient.Free;
  FHistory.Free;
  inherited;
end;

procedure TNTizginSFTPPanelBackend.ResumeForCommand;
begin
  if FIsLocal or (FRecovery <> srDisconnected) then
    Exit;
  // Replace the stopped worker before queuing the new command. Never replay
  // the previous queue: a mutation may already have reached the server.
  FClient.Disconnect;
  FRecovery := srResuming;
  try
    FClient.Connect;
  except
    FRecovery := srDisconnected;
    raise;
  end;
  if FOwner <> nil then
    FOwner.SetStatus('Переподключение SFTP: ' + FDisplayName + '...');
end;

procedure TNTizginSFTPPanelBackend.HandleConnected(Sender: TObject);
var
  Path: string;
  Source: TNTizginSFTPNavigationSource;
begin
  FConnected := True;
  // The pane has already queued its command against the displayed path.
  // Opening "." here would move the pane away from the selected directory.
  if (FRecovery = srResuming) and not FHasDeferredNavigation then
  begin
    FRecovery := srNormal;
    if FOwner <> nil then
      FOwner.SetStatus('Подключено: ' + FDisplayName);
    Exit;
  end;
  FRecovery := srNormal;
  if FHasDeferredNavigation then
  begin
    Path := FDeferredPath;
    Source := FDeferredSource;
    FHasDeferredNavigation := False;
    FDeferredPath := '';
  end
  else
  begin
    Path := '.';
    Source := snsInitialOpen;
  end;
  Navigate(Path, Source);
  if FOwner <> nil then
  begin
    FOwner.SetStatus('Подключено: ' + FDisplayName);
    if FRecordOnConnected then
      FOwner.NotifyServerConnected(FServerId);
  end;
  FRecordOnConnected := False;
end;

procedure TNTizginSFTPPanelBackend.HandleDisconnected(Sender: TObject);
begin
  FConnected := False;
  FFilePane.ClearBusy;
  if FRecovery = srDisconnected then
    Exit; // Keep the original error visible.
  FRecovery := srDisconnected;
  if FOwner <> nil then
    FOwner.SetStatus('Отключено: ' + FDisplayName);
end;

procedure TNTizginSFTPPanelBackend.DropConnection(const AReason: string);
begin
  if FIsLocal then
    Exit;

  FConnected := False;
  FRecovery := srDisconnected;
  FRecordOnConnected := False;
  FNavigationPending := False;
  FHasDeferredNavigation := False;
  FDeferredPath := '';
  if FFilePane <> nil then
    FFilePane.ClearBusy;
  if FClient <> nil then
    FClient.RequestDisconnect;
end;

procedure TNTizginSFTPPanelBackend.HandleError(Sender: TObject;
  const AMsg: string);
begin
  DropConnection(AMsg);
  if FOwner <> nil then
    FOwner.SetStatus('Ошибка SFTP: ' + AMsg);
end;

procedure TNTizginSFTPPanelBackend.SourceError(const AMsg: string);
begin
  DropConnection(AMsg);
  if FOwner <> nil then
    FOwner.SetStatus('Ошибка SFTP: ' + AMsg);
end;

procedure TNTizginSFTPPanelBackend.SetSource(const ASource: InbFileSource;
  AIsLocal: Boolean);
var
  Observed: TNTizginObservedFileSource;
begin
  FObservedSource := nil;
  FSource := ASource;
  FIsLocal := AIsLocal;
  FRecovery := srNormal;
  FHasDeferredNavigation := False;
  Observed := TNTizginObservedFileSource.Create(FSource, Self);
  FObservedSource := Observed;
  FFilePane.SetSource(FObservedSource);
end;

procedure TNTizginSFTPPanelBackend.Navigate(const APath: string;
  ASource: TNTizginSFTPNavigationSource);
begin
  if not FIsLocal and not FConnected then
  begin
    FDeferredPath := APath;
    FDeferredSource := ASource;
    FHasDeferredNavigation := True;
    Exit;
  end;
  if (Trim(FFilePane.CurrentPath) <> '') and
    SameText(NormalizeRemotePath(APath),
      NormalizeRemotePath(FFilePane.CurrentPath)) then
    Exit;
  FPendingSource := ASource;
  FNavigationPending := True;
  FFilePane.Navigate(APath);
end;

procedure TNTizginSFTPPanelBackend.SourceListingConfirmed(
  const APath: string);
var
  Path: string;
  Source: TNTizginSFTPNavigationSource;
begin
  Path := NormalizeRemotePath(APath);
  NotifyHistoryChanged;

  if FNavigationPending then
  begin
    FNavigationPending := False;
    Source := FPendingSource;
    FPendingSource := snsUser;
    if Source = snsUser then
      if (FHistory.Count = 0) or not SameText(FHistory.Last, Path) then
        FHistory.Add(Path);
    if FOwner <> nil then
      FOwner.BackendNavigationConfirmed(Self, Path, Source);
  end
  else if (FHistory.Count = 0) or not SameText(FHistory.Last, Path) then
    FHistory.Add(Path);
end;

procedure TNTizginSFTPPanelBackend.SetHistoryKey(const AKey: string);
begin
  FHistoryKey := Trim(AKey);
  FHistory.Clear;
end;

procedure TNTizginSFTPPanelBackend.LoadStoredHistory;
var
  Items: TArray<string>;
begin
  if (FOwner = nil) or (FFilePane = nil) or (FHistoryKey = '') or
    not Assigned(FOwner.FOnPathHistoryNeeded) then
    Exit;
  FOwner.FOnPathHistoryNeeded(FOwner, FHistoryKey, Items);
  FFilePane.SetPathHistory(Items);
  FHistory.Clear;
  FHistory.AddRange(Items);
end;

procedure TNTizginSFTPPanelBackend.NotifyHistoryChanged;
var
  Items: TArray<string>;
begin
  if (FOwner = nil) or (FFilePane = nil) or (FHistoryKey = '') or
    not Assigned(FOwner.FOnPathHistoryChanged) then
    Exit;
  Items := FFilePane.GetPathHistory;
  FOwner.FOnPathHistoryChanged(FOwner, FHistoryKey, Items);
end;

function TNTizginSFTPPanelBackend.GetFilePane: TnbFilePane;
begin
  Result := FFilePane;
end;

function TNTizginSFTPPanelBackend.GetClient: TnbSFTPClient;
begin
  Result := FClient;
end;

function TNTizginSFTPPanelBackend.GetSource: InbFileSource;
begin
  Result := FObservedSource;
end;

function TNTizginSFTPPanelBackend.GetIsLocal: Boolean;
begin
  Result := FIsLocal;
end;

function TNTizginSFTPPanelBackend.GetReady: Boolean;
begin
  Result := FIsLocal or FConnected;
end;

function TNTizginSFTPPanelBackend.GetDisplayName: string;
begin
  Result := FDisplayName;
end;

constructor TNTizginSFTPControl.Create(AOwner: TComponent;
  AMode: TNTizginSFTPMode; ADatabase: TNTizginLocalDatabase;
  ATransferManager: TNTizginSFTPTransferManager);
begin
  inherited Create(AOwner);
  FMode := AMode;
  FDatabase := ADatabase;
  FTransferManager := ATransferManager;
  FLocalPaneVisible := True;
  FBackground := $FF101318;
  FSurface := $FF1B2028;
  FText := $FFE8ECF2;
  FAccent := $FF4FC3F7;
  FListFontSize := 13;
  BuildUI;
  if FTransferManager <> nil then
    FTransferManager.Subscribe(HandleTransferState);
end;

destructor TNTizginSFTPControl.Destroy;
begin
  RestoreEditor;
  if FTransferManager <> nil then
  begin
    FTransferManager.Unsubscribe(HandleTransferState);
    FTransferManager.UnregisterEndpoint(FLeftBackend);
    FTransferManager.UnregisterEndpoint(FRightBackend);
  end;
  FLeftBackend := nil;
  FRightBackend := nil;
  inherited;
end;

procedure TNTizginSFTPControl.BuildUI;

  procedure BindFiles(Host: TControl; const Key: string);
  begin
    for var I := 0 to Host.ControlsCount-1 do
    begin
      var Child := Host.Controls[I];
      if Child is TnbFileListView then
        BindListRules(TnbFileListView(Child), Key)
      else
        BindFiles(Child, Key);
    end;
  end;

  procedure ConfigurePane(APane: TnbFilePane);
  begin
    APane.OnError := HandlePaneError;
    APane.OnFileDrop := HandleFileDrop;
    APane.OnOpenFile := HandleOpenFile;
    APane.OnPrompt :=
      function(const ATitle, ALabel: string; var AValue: string): Boolean
      begin
        Result := PromptValue(ATitle, ALabel, AValue);
      end;
    APane.OnConfirmDelete :=
      function(AMsg: string): Boolean
      begin
        Result := ConfirmDelete(AMsg);
      end;
    APane.ToolbarVisible := False;
  end;

begin
  ClipChildren := True;

  FNestedDockHost := TnbDockingPaneHost.Create(Self);
  FNestedDockHost.Parent := Self;
  FNestedDockHost.Align := TAlignLayout.Client;
  FNestedDockHost.VisibleTabs := False;
  FNestedDockHost.ShowAddButton := False;

  FFileManagerPane := TnbDockingPaneContent.Create(Self);
  FFileManagerPane.Caption := 'Файлы';
  FFileManagerPane.HeaderVisible := False;
  FFileManagerPane.HeaderDragEnabled := False;
  FFileManagerPane.ShowCloseButton := False;
  FFileManagerPane.CanClosePane := False;
  FFileManagerPane.Margins.Rect := RectF(0, 0, 0, 0);
  FFileManagerPane.Padding.Rect := RectF(0, 0, 0, 0);
  FFileManagerPane.Stroke.Kind := TBrushKind.None;
  FFileManagerPane.XRadius := 0;
  FFileManagerPane.YRadius := 0;

  FSFTPFrame := TNTizginSFTPFrame.Create(FFileManagerPane);
  FSFTPFrame.Parent := FFileManagerPane;
  FSFTPFrame.Align := TAlignLayout.Client;
  FNestedDockHost.AddTabWithContent('', FFileManagerPane);

  FSFTPFrame.SetupQueue;
  FTransferLabel := FSFTPFrame.TransferLabel;
  FProgressBar := FSFTPFrame.ProgressBar;
  FCancelButton := FSFTPFrame.CancelButton;
  FStatusLabel := FSFTPFrame.StatusLabel;
  FFilePanelsHost := FSFTPFrame.FilePanelsHost;
  FLeftLayout := FSFTPFrame.LeftLayout;
  FRightLayout := FSFTPFrame.RightLayout;
  FLeftSelector := FSFTPFrame.LeftSelector;
  FRightSelector := FSFTPFrame.RightSelector;
  FLeftPane := FSFTPFrame.LeftPane;
  FRightPane := FSFTPFrame.RightPane;
  FLocalPaneButton := FSFTPFrame.LocalPaneButton;
  FLocalPaneButton.OnClick := HandleLocalPaneButton;
  FLocalPaneButton.Visible := False;

  FCancelButton.OnClick := HandleCancelTransfer;
  FSFTPFrame.SetTransferVisible(False, FMode = smDual);

  FLeftSelector.Tag := 0;
  FLeftSelector.OnChange := HandleSelectorChange;
  FRightSelector.Tag := 1;
  FRightSelector.OnChange := HandleSelectorChange;

  ConfigurePane(FLeftPane);
  ConfigurePane(FRightPane);
  BindFiles(FLeftPane, 'files.left');
  BindFiles(FRightPane, 'files.right');

  FLeftBackend := TNTizginSFTPPanelBackend.Create(Self, FLeftPane);
  FRightBackend := TNTizginSFTPPanelBackend.Create(Self, FRightPane);
  if FTransferManager <> nil then
  begin
    FTransferManager.RegisterEndpoint(FLeftBackend);
    FTransferManager.RegisterEndpoint(FRightBackend);
  end;

  FLeftLayout.HeaderDragEnabled := False;
  FRightLayout.HeaderDragEnabled := False;
  FLeftLayout.CanClosePane := False;
  FRightLayout.CanClosePane := False;
  FLocalPaneAttached := True;

  if FMode = smDual then
  begin
    FLeftPane.OnTransfer := HandleLeftTransfer;
    FRightPane.OnTransfer := HandleRightTransfer;
    AddLocalPaneHeaderAction;
    AddFilePaneActions(FLeftLayout, FLeftPane, '>', 'Передать вправо');
    AddFilePaneActions(FRightLayout, FRightPane, '<', 'Передать влево');
  end
  else
  begin
    FFilePanelsHost.ActivateContent(FRightLayout);
    if FFilePanelsHost.TakeActiveContent = FRightLayout then
      FRightLayout.Parent := nil;
    FLeftSelector.Visible := False;
    FLocalPaneAttached := False;
  end;
  ApplyColors(FBackground, FSurface, FText, FAccent);
  UpdateLocalPaneAction;
end;
function TNTizginSFTPControl.TryHandleShortcut(
  ACommand: TNTizginShortcutCommand; AFocused: TFmxObject): Boolean;
begin
  Result := (FEditorPane <> nil) and
    FEditorPane.TryHandleShortcut(ACommand, AFocused);
end;
function TNTizginSFTPControl.TryHandleFindShortcut(var Key: Word;
  var KeyChar: WideChar; Shift: TShiftState; AFocused: TFmxObject): Boolean;
begin
  Result := (FEditorPane <> nil) and
    FEditorPane.TryHandleFindShortcut(Key, KeyChar, Shift, AFocused);
end;
procedure TNTizginSFTPControl.SetServers(const AServers: TLocalServerArray);
begin
  FServers := Copy(AServers);
  PopulateSelector(FLeftSelector);
  PopulateSelector(FRightSelector);
  if FMode = smDual then
  begin
    FLeftSelector.ItemIndex := 0;
    ConfigureLocal(BackendObject(FLeftBackend));
    if Length(FServers) > 0 then
    begin
      FRightSelector.ItemIndex := 1;
      ConnectBackend(FRightBackend, 0);
    end;
  end;
end;

procedure TNTizginSFTPControl.PopulateSelector(ASelector: TComboBox);
var
  Server: TLocalServer;
begin
  if ASelector = nil then
    Exit;
  ASelector.Items.BeginUpdate;
  try
    ASelector.Items.Clear;
    ASelector.Items.Add('Локальный компьютер');
    for Server in FServers do
      ASelector.Items.Add(Server.DisplayName);
  finally
    ASelector.Items.EndUpdate;
  end;
end;

procedure TNTizginSFTPControl.HandleSelectorChange(Sender: TObject);
var
  Selector: TComboBox;
  Backend: INTizginSFTPTransferEndpoint;
begin
  Selector := TComboBox(Sender);
  if Selector.Tag = 0 then
    Backend := FLeftBackend
  else
    Backend := FRightBackend;
  if Selector.ItemIndex = 0 then
    ConfigureLocal(BackendObject(Backend))
  else if Selector.ItemIndex > 0 then
  begin
    BackendObject(Backend).FRecordOnConnected := True;
    ConnectBackend(Backend, Selector.ItemIndex - 1);
  end;
end;

procedure TNTizginSFTPControl.ConnectBackend(
  const ABackend: INTizginSFTPTransferEndpoint; AServerIndex: Integer);
begin
  if (AServerIndex < 0) or (AServerIndex > High(FServers)) then
    Exit;
  ConfigureRemote(BackendObject(ABackend), FServers[AServerIndex]);
end;

procedure TNTizginSFTPControl.ConfigureLocal(
  TBackend: TNTizginSFTPPanelBackend);
var
  Source: InbFileSource;
  Path: string;
begin
  if TBackend = nil then
    Exit;
  TBackend.Client.Disconnect;
  TBackend.Connected := True;
  TBackend.DisplayName := 'Локальный компьютер';
  Source := TnbLocalFileSource.Create;
  TBackend.SetHistoryKey(SFTPHistoryKeyLocal);
  TBackend.SetSource(Source, True);
  TBackend.LoadStoredHistory;
  Path := TPath.GetHomePath;
  if (Path = '') or not TDirectory.Exists(Path) then
    Path := GetCurrentDir;
  TBackend.Navigate(Path, snsInitialOpen);
  SetStatus('Локальная файловая система');
end;
function TNTizginSFTPControl.GetLocalPaneVisible: Boolean;
begin
  Result := FLocalPaneVisible;
end;

procedure TNTizginSFTPControl.SetEmbeddedPresentation(AValue: Boolean);
begin
  if FEmbeddedPresentation = AValue then
    Exit;
  FEmbeddedPresentation := AValue;
  FLeftSelector.Visible := not AValue;
  FRightSelector.Visible := not AValue;
  FLocalPaneButton.Visible := False;
  UpdateLocalPaneAction;
end;

procedure TNTizginSFTPControl.HandleLocalPaneButton(Sender: TObject);
begin
  LocalPaneVisible := not LocalPaneVisible;
end;

procedure TNTizginSFTPControl.UpdateLocalPaneAction;
var
  Hint: string;
begin
  if FLocalPaneVisible then
    Hint := 'Скрыть локальную панель'
  else
    Hint := 'Показать локальную панель';

  if FLocalPaneButton <> nil then
  begin
    FLocalPaneButton.Hint := Hint;
    FLocalPaneButton.Visible := False;
    if FLocalPaneVisible then
      FLocalPaneButton.Text := '<'
    else
      FLocalPaneButton.Text := '>';
  end;

  if FRightLayout <> nil then
    if FLocalPaneVisible then
      FRightLayout.SetHeaderActionVisual('file-local-toggle', 'back', Hint)
    else
      FRightLayout.SetHeaderActionVisual('file-local-toggle', 'forward', Hint);
end;
procedure TNTizginSFTPControl.SetLocalPaneVisible(AValue: Boolean);
var
  Taken: TnbDockingPaneContent;
begin
  if FMode <> smDual then
    AValue := False;
  if (FLocalPaneVisible = AValue) and
    (FLocalPaneAttached = AValue) then
  begin
    UpdateLocalPaneAction;
    Exit;
  end;

  if AValue and not FLocalPaneAttached then
  begin
    FFilePanelsHost.ActivateContent(FRightLayout);
    FFilePanelsHost.SplitActive(sdLeft, FLeftLayout);
    FLocalPaneAttached := True;
  end
  else if (not AValue) and FLocalPaneAttached then
  begin
    FFilePanelsHost.ActivateContent(FLeftLayout);
    Taken := FFilePanelsHost.TakeActiveContent;
    if Taken = FLeftLayout then
    begin
      FLeftLayout.Parent := nil;
      FLocalPaneAttached := False;
    end;
  end;

  FLocalPaneVisible := AValue;
  UpdateLocalPaneAction;
end;
procedure TNTizginSFTPControl.AddLocalPaneHeaderAction;
var
  Action: TDockingPaneHeaderAction;
begin
  if FRightLayout = nil then
    Exit;
  Action := FRightLayout.FindHeaderAction('file-local-toggle');
  if Action = nil then
    Action := FRightLayout.AddHeaderAction('file-local-toggle', 'back',
      HandleFilePaneHeaderAction, 'Скрыть локальную панель');
  Action.Side := hasLeft;
  UpdateLocalPaneAction;
end;
procedure TNTizginSFTPControl.AddFilePaneActions(AContent: TnbDockingPaneContent;
  APane: TnbFilePane; const ATransferGlyph, ATransferHint: string);

  procedure AddAction(const AId, AGlyph, AHint: string);
  begin
    if AContent.FindHeaderAction(AId) = nil then
      AContent.AddHeaderAction(AId, AGlyph, HandleFilePaneHeaderAction, AHint);
  end;

begin
  if (AContent = nil) or (APane = nil) then
    Exit;

  AddAction('file-up', 'up', 'Вверх');
  AddAction('file-refresh', 'refresh', 'Обновить');
  AddAction('file-delete', 'delete', 'Удалить');
  AddAction('file-rename', 'rename', 'Переименовать');
  AddAction('file-new-folder', 'add', 'Новая папка');
  AddAction('file-new-file', 'file', 'Новый файл');
  if ATransferGlyph <> '' then
    AddAction('file-transfer', ATransferGlyph, ATransferHint);
end;

procedure TNTizginSFTPControl.HandleFilePaneHeaderAction(
  Sender: TnbDockingPaneContent; const AActionId: string);
var
  Pane: TnbFilePane;
begin
  Pane := nil;
  if Sender = FLeftLayout then
    Pane := FLeftPane
  else if Sender = FRightLayout then
    Pane := FRightPane;
  if Pane = nil then
    Exit;

  if SameText(AActionId, 'file-local-toggle') then
    LocalPaneVisible := not LocalPaneVisible
  else if SameText(AActionId, 'file-up') then
    Pane.CommandUp
  else if SameText(AActionId, 'file-refresh') then
    Pane.CommandRefresh
  else if SameText(AActionId, 'file-delete') then
    Pane.CommandDelete
  else if SameText(AActionId, 'file-rename') then
    Pane.CommandRename
  else if SameText(AActionId, 'file-new-folder') then
    Pane.CommandNewFolder
  else if SameText(AActionId, 'file-new-file') then
    Pane.CommandCreateFile
  else if SameText(AActionId, 'file-transfer') then
    Pane.CommandTransfer;
end;
procedure TNTizginSFTPControl.ConfigureRemote(
  TBackend: TNTizginSFTPPanelBackend; const AServer: TLocalServer);
var
  Repository: TLocalServersRepository;
  Key: TLocalSSHKey;
  Source: InbFileSource;
begin
  if TBackend = nil then
    Exit;
  TBackend.Client.Disconnect;
  TBackend.GetFilePane.ClearBusy;
  TBackend.Connected := False;
  TBackend.DisplayName := AServer.DisplayName;
  TBackend.FServerId := AServer.Id;
  TBackend.SetHistoryKey(SFTPHistoryKeyRemote(AServer.Id));
  TBackend.Client.Host := Trim(AServer.Host);
  TBackend.Client.Port := AServer.Port.ToString;
  TBackend.Client.User := Trim(AServer.Username);
  TBackend.Client.Password := '';
  TBackend.Client.Passphrase := '';
  TBackend.Client.ClearPrivateKeyData;

  if AServer.AuthType = satPassword then
    TBackend.Client.Password := AServer.Password
  else if AServer.KeyId > 0 then
  begin
    Repository := TLocalServersRepository.Create(FDatabase);
    try
      Key := Repository.LoadSSHKey(AServer.KeyId);
      try
        TBackend.Client.SetPrivateKeyFromString(AnsiString(Key.KeyData));
      finally
        Key.KeyData := '';
        Key.KeyPub := '';
      end;
    finally
      Repository.Free;
    end;
  end;

  Source := TnbSFTPFileSource.Create(TBackend.Client);
  TBackend.SetSource(Source, False);
  TBackend.LoadStoredHistory;
  SetStatus('Подключение: ' + TBackend.DisplayName + '...');
  TBackend.Client.Connect;
end;

function TNTizginSFTPControl.BackendObject(
  const ABackend: INTizginSFTPTransferEndpoint): TNTizginSFTPPanelBackend;
begin
  if ABackend = nil then
    Exit(nil);
  Result := ABackend as TNTizginSFTPPanelBackend;
end;

procedure TNTizginSFTPControl.HandleLeftTransfer(Sender: TObject);
begin
  RequestTransfer(FLeftBackend, FRightBackend);
end;

procedure TNTizginSFTPControl.HandleRightTransfer(Sender: TObject);
begin
  RequestTransfer(FRightBackend, FLeftBackend);
end;

procedure TNTizginSFTPControl.HandleCancelTransfer(Sender: TObject);
begin
  if FTransferManager <> nil then
    if FTransferManager.Busy then FTransferManager.CancelCurrent
    else FTransferManager.Dismiss;
end;

procedure TNTizginSFTPControl.RequestTransfer(const ASource,
  ATarget: INTizginSFTPTransferEndpoint);
var
  Entries: TnbFileEntryArray;
  Entry: TnbFileEntry;
  ExistingIsDir: Boolean;
  ExistingCount: Integer;
begin
  if (FTransferManager = nil) or (ASource = nil) or (ATarget = nil) then
    Exit;
  try
    Entries := ASource.GetFilePane.SelectedEntries;
    if Length(Entries) = 0 then
      raise Exception.Create('Выберите файл или каталог для передачи.');
    ExistingCount := 0;
    for Entry in Entries do
      if ATarget.GetFilePane.EntryExists(Entry.Name, ExistingIsDir) then
      begin
        if ExistingIsDir <> Entry.IsDir then
          raise Exception.CreateFmt(
            'Тип объекта назначения отличается: %s', [Entry.Name]);
        Inc(ExistingCount);
      end;
    if (ExistingCount > 0) and
      not ConfirmNTizginAction(Format('Объектов для перезаписи: %d. Продолжить?',
        [ExistingCount])) then
      Exit;
    FTransferManager.Transfer(ASource, ATarget);
  except
    on E: Exception do
      SetStatus('Ошибка передачи: ' + E.Message);
  end;
end;

class function TNTizginSFTPControl.ResolveDropSource(APane: TnbFilePane):
  INTizginSFTPTransferEndpoint;
var
  Component: TComponent;
  Control: TNTizginSFTPControl;
begin
  Result := nil;
  // Component ownership survives visual reparenting between docking hosts.
  Component := APane;
  while Component <> nil do
  begin
    if Component is TNTizginSFTPControl then
    begin
      Control := TNTizginSFTPControl(Component);
      if APane = Control.FLeftPane then Result := Control.FLeftBackend
      else if APane = Control.FRightPane then Result := Control.FRightBackend;
      Exit;
    end;
    Component := Component.Owner;
  end;
end;

procedure TNTizginSFTPControl.HandleFileDrop(Sender: TObject;
  ASourcePane: TnbFilePane);
var
  SourceEndpoint, TargetEndpoint: INTizginSFTPTransferEndpoint;
begin
  if (FTransferManager = nil) or not (Sender is TnbFilePane) then
    Exit;
  SourceEndpoint := ResolveDropSource(ASourcePane);
  TargetEndpoint := FTransferManager.FindEndpoint(TnbFilePane(Sender));
  if (SourceEndpoint = nil) or (TargetEndpoint = nil) then
  begin
    SetStatus('Ошибка передачи: панель источника или назначения недоступна.');
    Exit;
  end;
  RequestTransfer(SourceEndpoint, TargetEndpoint);
end;

procedure TNTizginSFTPControl.HandleOpenFile(Sender: TObject;
  const AFullPath: string; const AEntry: TnbFileEntry);
var
  Backend: TNTizginSFTPPanelBackend;
  Info: TnbSFTPConnectionInfo;
begin
  Backend := nil;
  if Sender = FLeftPane then
    Backend := BackendObject(FLeftBackend)
  else if Sender = FRightPane then
    Backend := BackendObject(FRightBackend);
  if (Backend = nil) or Backend.GetIsLocal or not Backend.Connected then
    Exit;

  if FEditorPane = nil then
  begin
    FEditorPane := TNTizginFileEditorPane.Create(Self);
    FEditorPane.OnLayoutRequested := HandleEditorLayout;
    FEditorPane.OnEditorClose := HandleEditorClose;
    if FGlass<>nil then
    begin
      FGlass.Surface(FEditorPane,nil,FEmbeddedPresentation);
      FEditorPane.SetGlass(True);
    end;
    FEditorPane.ApplyColors(FBackground, FSurface, FText, FAccent);
    FEditorPane.SetFontSize(FListFontSize);
  end;
  AttachEditor;
  Backend.Client.ExportConnectionInfo(Info);
  try
    FEditorPane.OpenRemoteFile(Info, AFullPath);
  finally
    Info.Password := '';
    Info.Passphrase := '';
    Info.KeyData := '';
    Info.PubKeyData := '';
  end;
end;

procedure TNTizginSFTPControl.AttachEditor;
begin
  if (FEditorPane = nil) or (FNestedDockHost = nil) then
    Exit;
  if (FEditorPane.Parent <> nil) and not FEditorPane.Expanded then
  begin
    FNestedDockHost.ActivateContent(FEditorPane);
    Exit;
  end;
  FNestedDockHost.ActivateContent(FFileManagerPane);
  FNestedDockHost.SplitActive(sdRight, FEditorPane);
  FEditorPane.Expanded := False;
end;

procedure TNTizginSFTPControl.DetachEditor;
var
  Taken: TnbDockingPaneContent;
begin
  if (FEditorPane = nil) or FEditorPane.Expanded or
    (FNestedDockHost = nil) or (FEditorPane.Parent = nil) then
    Exit;
  FNestedDockHost.ActivateContent(FEditorPane);
  Taken := FNestedDockHost.TakeActiveContent;
  if Taken = FEditorPane then
    FEditorPane.Parent := nil;
end;

procedure TNTizginSFTPControl.RestoreEditor;
var
  Obj: TFmxObject;
  Host: TnbDockingPaneHost;
  Taken: TnbDockingPaneContent;
begin
  if (FEditorPane = nil) or not FEditorPane.Expanded then
    Exit;
  Host := FEditorDockHost;
  Obj := Parent;
  while (Host = nil) and (Obj <> nil) do
  begin
    if Obj is TnbDockingPaneHost then
    begin
      Host := TnbDockingPaneHost(Obj);
      Break;
    end;
    Obj := Obj.Parent;
  end;
  if Host = nil then
    Exit;
  Host.ActivateContent(FEditorPane);
  Taken := Host.TakeActiveContent;
  if Taken = FEditorPane then
    AttachEditor;
  FEditorDockHost := nil;
end;

procedure TNTizginSFTPControl.HandleEditorLayout(Sender: TObject;
  AExpanded: Boolean);
var
  Obj: TFmxObject;
  Host: TnbDockingPaneHost;
  TerminalContent: TnbDockingPaneContent;
begin
  if FEditorPane = nil then
    Exit;
  if not AExpanded then
  begin
    RestoreEditor;
    Exit;
  end;

  Host := nil;
  TerminalContent := nil;
  Obj := Parent;
  while Obj <> nil do
  begin
    if (TerminalContent = nil) and (Obj is TnbDockingPaneContent) then
      TerminalContent := TnbDockingPaneContent(Obj);
    if Obj is TnbDockingPaneHost then
    begin
      Host := TnbDockingPaneHost(Obj);
      Break;
    end;
    Obj := Obj.Parent;
  end;
  if (Host = nil) or (TerminalContent = nil) then
    Exit;

  DetachEditor;
  Host.ActivateContent(TerminalContent);
  Host.SplitActive(sdRight, FEditorPane);
  FEditorDockHost := Host;
  FEditorPane.Expanded := True;
end;

procedure TNTizginSFTPControl.HandleEditorClose(Sender: TObject);
begin
  RestoreEditor;
  DetachEditor;
end;
procedure TNTizginSFTPControl.HandlePaneError(Sender: TObject;
  const AMsg: string);
var
  Backend: TNTizginSFTPPanelBackend;
begin
  Backend := nil;
  if Sender = FLeftPane then
    Backend := BackendObject(FLeftBackend)
  else if Sender = FRightPane then
    Backend := BackendObject(FRightBackend);

  if (Backend <> nil) and not Backend.GetIsLocal then
    Backend.DropConnection(AMsg);

  SetStatus('Ошибка SFTP: ' + AMsg);
end;

function TNTizginSFTPControl.PromptValue(const ATitle, ALabel: string;
  var AValue: string): Boolean;
begin
  Result := PromptNTizginName(ATitle, ALabel, AValue);
end;

function TNTizginSFTPControl.ConfirmDelete(const AMsg: string): Boolean;
begin
  Result := ConfirmNTizginAction(AMsg);
end;

procedure TNTizginSFTPControl.NotifyServerConnected(AServerId: Integer);
begin
  if (AServerId > 0) and Assigned(FOnServerOpened) then
    FOnServerOpened(Self, AServerId);
end;

procedure TNTizginSFTPControl.BackendNavigationConfirmed(
  TBackend: TNTizginSFTPPanelBackend; const APath: string;
  ASource: TNTizginSFTPNavigationSource);
begin
  if Assigned(FOnNavigationConfirmed) and
    (((FMode = smSingle) and (TBackend = BackendObject(FLeftBackend))) or
     ((FMode = smDual) and (TBackend = BackendObject(FRightBackend)))) then
    FOnNavigationConfirmed(Self, APath, ASource);
end;

procedure TNTizginSFTPControl.ConnectSingle(AServerId: Integer);
var
  Repository: TLocalServersRepository;
  Server: TLocalServer;
begin
  if not (FMode in [smSingle, smDual]) then
    Exit;
  Repository := TLocalServersRepository.Create(FDatabase);
  try
    Server := Repository.LoadServer(AServerId);
  finally
    Repository.Free;
  end;
  ConnectSingle(Server);
end;

procedure TNTizginSFTPControl.ConnectSingle(const AServer: TLocalServer);
begin
  (* Сервер уже известен целиком и может отсутствовать в локальной таблице,
     поэтому дополнительный поиск по БД не нужен. *)
  if FMode = smSingle then
    ConfigureRemote(BackendObject(FLeftBackend), AServer)
  else if FMode = smDual then
  begin
    if FLeftSelector <> nil then
      FLeftSelector.ItemIndex := 0;
    ConfigureLocal(BackendObject(FLeftBackend));
    if FRightSelector <> nil then
    begin
      FRightSelector.Items.Clear;
      FRightSelector.Items.Add(AServer.DisplayName);
      FRightSelector.ItemIndex := 0;
    end;
    ConfigureRemote(BackendObject(FRightBackend), AServer);
    SetLocalPaneVisible(FLocalPaneVisible);
  end;
end;

procedure TNTizginSFTPControl.DropRemoteConnections(const AReason: string);
var
  Backend: TNTizginSFTPPanelBackend;
  Dropped: Boolean;
begin
  Dropped := False;

  Backend := BackendObject(FLeftBackend);
  if (Backend <> nil) and not Backend.GetIsLocal and Backend.Connected then
  begin
    Backend.DropConnection(AReason);
    Dropped := True;
  end;

  Backend := BackendObject(FRightBackend);
  if (Backend <> nil) and not Backend.GetIsLocal and Backend.Connected then
  begin
    Backend.DropConnection(AReason);
    Dropped := True;
  end;

  if Dropped then
    SetStatus('Сеть изменилась. SFTP подключится при следующей операции.');
end;

procedure TNTizginSFTPControl.NavigateSingle(const APath: string;
  ASource: TNTizginSFTPNavigationSource);
begin
  if (FMode = smSingle) and (FLeftBackend <> nil) then
    BackendObject(FLeftBackend).Navigate(APath, ASource)
  else if (FMode = smDual) and (FRightBackend <> nil) then
    BackendObject(FRightBackend).Navigate(APath, ASource);
end;

function TNTizginSFTPControl.CurrentSinglePath: string;
begin
  Result := '';
  if (FMode = smSingle) and (FLeftPane <> nil) then
    Result := FLeftPane.CurrentPath
  else if (FMode = smDual) and (FRightPane <> nil) then
    Result := FRightPane.CurrentPath;
end;

procedure TNTizginSFTPControl.SetGlass(Value: TNTizginAppearance);
begin
  if FGlass=Value then Exit;
  FGlass := Value;
  if Value<>nil then
  begin
    Value.Remember(Self,procedure begin SetGlass(nil) end);
    Value.Surface(FFileManagerPane,nil,FEmbeddedPresentation);
    if FEditorPane<>nil then Value.Surface(FEditorPane,nil,FEmbeddedPresentation);
  end;
  if FEditorPane<>nil then FEditorPane.SetGlass(Value<>nil);
  ApplyColors(FBackground,FSurface,FText,FAccent);
  if (Value=nil) and (FListThemeFile<>'') then LoadListThemeFromFile(FListThemeFile);
end;

procedure TNTizginSFTPControl.ApplyColors(ABackground, ASurface, AText,
  AAccent: TAlphaColor);
begin
  FBackground := ABackground;
  FSurface := ASurface;
  FText := AText;
  FAccent := AAccent;
  if FStatusLabel <> nil then
  begin
    FStatusLabel.StyledSettings := FStatusLabel.StyledSettings -
      [TStyledSetting.FontColor];
    FStatusLabel.TextSettings.FontColor := AText;
  end;
  if FTransferLabel <> nil then
  begin
    FTransferLabel.StyledSettings := FTransferLabel.StyledSettings -
      [TStyledSetting.FontColor];
    FTransferLabel.TextSettings.FontColor := AText;
  end;
  FSFTPFrame.ApplyQueueColors(ABackground, ASurface, AText, AAccent);

  FFileManagerPane.Stroke.Kind := TBrushKind.None;
  var FileBG := ABackground;
  if FGlass<>nil then
  begin
    FNestedDockHost.BackgroundColor := 0;
    FNestedDockHost.SplitterColor := 0;
    FFileManagerPane.Fill.Color := 0;
    FSFTPFrame.Margins.Rect := RectF(5,5,5,5);
    FProgressBar.Margins.Rect := RectF(8,2,8,4);
    FSFTPFrame.TransferFooter.Margins.Rect := RectF(4,0,4,0);
    FileBG := (ABackground and $FFFFFF) or $21000000;
    FFilePanelsHost.SplitterColor := 0;
    FFilePanelsHost.BackgroundColor := 0;
  end
  else
  begin
    ApplyNTizginDockHostChrome(FNestedDockHost, ABackground, ASurface, AText, AAccent);
    FFileManagerPane.Fill.Color := ABackground;
    FSFTPFrame.Margins.Rect := RectF(0,0,0,0);
    FProgressBar.Margins.Rect := RectF(0,0,0,0);
    FSFTPFrame.TransferFooter.Margins.Rect := RectF(0,0,0,0);
    FFilePanelsHost.SplitterColor := ASurface;
    ApplyNTizginDockHostChrome(FFilePanelsHost, ABackground, ASurface, AText, AAccent);
  end;
  ApplyNTizginDockPaneChrome(FLeftLayout, ABackground, ASurface, AText);
  ApplyNTizginDockPaneChrome(FRightLayout, ABackground, ASurface, AText);
  if FGlass<>nil then
  begin
    FLeftLayout.HeaderBgColor := AText and $FFFFFF;
    FRightLayout.HeaderBgColor := AText and $FFFFFF;
    FLeftLayout.Fill.Color := 0;
    FRightLayout.Fill.Color := 0;
  end;
  var Border := FilePaneBorderColor(ASurface, AText);
  if FGlass<>nil then Border := (Border and $FFFFFF) or $26000000;
  if FLeftPane <> nil then
    FLeftPane.ApplyColors(FileBG, ASurface, Border, AText, AAccent);
  if FRightPane <> nil then
    FRightPane.ApplyColors(FileBG, ASurface, Border, AText, AAccent);
  if FEditorPane <> nil then
    FEditorPane.ApplyColors(ABackground, ASurface, AText, AAccent);
end;

procedure TNTizginSFTPControl.HandleTransferState(Sender: TObject;
  const AStatus: string; ADone, ATotal: Int64; ABusy: Boolean);
begin
  UpdateTransferState(AStatus, ADone, ATotal, ABusy);
end;

procedure TNTizginSFTPControl.LoadListThemeFromFile(
  const AFileName: string);
begin
  FListThemeFile := AFileName;
  if FGlass<>nil then Exit;
  if FLeftPane <> nil then
    FLeftPane.LoadThemeFromFile(AFileName);
  if FRightPane <> nil then
    FRightPane.LoadThemeFromFile(AFileName);
end;

procedure TNTizginSFTPControl.SetListFontSize(AFontSize: Single);
begin
  if AFontSize <= 0 then Exit;
  FListFontSize := AFontSize;
  if FLeftPane <> nil then
    FLeftPane.SetListFontSize(AFontSize);
  if FRightPane <> nil then
    FRightPane.SetListFontSize(AFontSize);
  if FEditorPane <> nil then
    FEditorPane.SetFontSize(AFontSize);
end;

procedure TNTizginSFTPControl.UpdateTransferState(const AStatus: string;
  ADone, ATotal: Int64; ABusy: Boolean);
begin
  SetStatus(AStatus);
  if FTransferLabel <> nil then
  begin
    FTransferLabel.Text := AStatus;
    FTransferLabel.Hint := AStatus;
  end;
  if FProgressBar <> nil then
  begin
    if ATotal > 0 then
    begin
      FProgressBar.Max := ATotal;
      FProgressBar.Value := ADone;
    end
    else
    begin
      FProgressBar.Max := 1;
      FProgressBar.Value := 0;
    end;
  end;
  if FSFTPFrame <> nil then
  begin
    FSFTPFrame.UpdateQueue(FTransferManager, ABusy);
    FSFTPFrame.SetTransferVisible(ABusy, FMode = smDual);
  end;
end;

procedure TNTizginSFTPControl.SetStatus(const AText: string);
begin
  if FStatusLabel <> nil then
    FStatusLabel.Text := AText;
end;

end.
