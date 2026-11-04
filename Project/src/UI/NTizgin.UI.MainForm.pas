unit NTizgin.UI.MainForm;

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections, System.Actions, System.Types, System.UITypes,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Layouts, FMX.Objects, FMX.StdCtrls, FMX.Edit, FMX.ComboEdit, FMX.Memo, FMX.ListBox, FMX.TabControl,
  FMX.Menus, FMX.Controls.Presentation, FMX.ActnList, FMX.ImgList,
  nbDocking.PaneHost, nbDocking.PaneTree, nbDocking.Types,
  nbDocking.WindowTitleBar, nbVectorButton,
  NTizgin.Auth.Session, NTizgin.Database.Local, NTizgin.Servers.Model,
  NTizgin.UserNavigation.Repository,
  NTizgin.SSHKeys.Repository,
  UniList.Control, UniList.Items, UniList.Columns, UniList.Types,
  UniList.Search, UniList.Lookup, NTizgin.Servers.Repository,
  NTizgin.Terminal.Pane, NTizgin.Terminal.ThemeCoordinator,
  NTizgin.Broadcast.Coordinator,
  NTizgin.SFTP.Types, NTizgin.SFTP.Control, NTizgin.SFTP.TransferManager,
  NTizgin.FileEditor.Pane,
  NTizgin.Scripts.Pane,
  NTizgin.Workspace.ContentFactory, NTizgin.Workspace.Serializer,
  NTizgin.UI.TerminalWindow,
  NTizgin.App.Settings, NTizgin.App.NetworkAvailability, NTizgin.App.Update,
  NTizgin.Theme.Manager, NTizgin.UI.Shortcuts,
  NTizgin.UI.DockingChrome,
  NTizgin.Settings.ShortcutsPane,
  Terminal.Clipboard,
  FMX.Memo.Types, FMX.ScrollBox;

type
  TServerEditorMode = (semNone, semCreate, semEdit);

  TNTizginMainForm = class(TForm)
    RootLayout: TLayout;
    WindowButtonsLayout: TLayout;
    WindowMinimizeButton: TnbVectorButton;
    WindowMaximizeButton: TnbVectorButton;
    WindowCloseButton: TnbVectorButton;
    WindowTitleBar: TnbWindowTitleBar;
    NavigationPanel: TPanel;
    NavHeaderLayout: TLayout;
    NavToggleButton: TButton;
    NavTitleLabel: TLabel;
    NavItemsLayout: TLayout;
    NavServersButton: TnbVectorButton;
    NavLocalTerminalButton: TnbVectorButton;
    NavKeysButton: TnbVectorButton;
    NavScriptsButton: TnbVectorButton;
    NavSftpButton: TnbVectorButton;
    NavSettingsButton: TnbVectorButton;
    NavAboutButton: TnbVectorButton;
    CentralHost: TLayout;
    TitleBarLayout: TLayout;
    TitleBarBackground: TRectangle;
    TabsHostLayout: TLayout;
    ServicePaneHost: TPanel;
    ServicePages: TTabControl;
    ServersTab: TTabItem;
    KeysTab: TTabItem;
    ScriptsTab: TTabItem;
    SftpTab: TTabItem;
    SettingsTab: TTabItem;
    AboutTab: TTabItem;
    AboutPane: TLayout;
    AboutContentLayout: TLayout;
    AboutTitleLabel: TLabel;
    AboutProductLabel: TLabel;
    AboutCurrentVersionCaptionLabel: TLabel;
    AboutCurrentVersionValueLabel: TLabel;
    AboutRemoteVersionCaptionLabel: TLabel;
    AboutRemoteVersionValueLabel: TLabel;
    AboutUpdateStatusLabel: TLabel;
    AboutReleaseSummaryLabel: TLabel;
    AboutCheckButton: TButton;
    AboutInstallButton: TButton;
    AboutRefreshTimer: TTimer;
    DocumentWorkspace: TLayout;
    DockHost: TnbDockingPaneHost;
    ServerHeaderContent: TLayout;
    SearchEdit: TComboEdit;
    ServersDockPane: TnbDockingPaneHost;
    ServerGroupsDockPanel: TnbDockingPaneContent;
    ServerBodyDockPanel: TnbDockingPaneContent;
    ServerEditDockPanel: TnbDockingPaneContent;
    GroupsPanel: TLayout;
    GroupsList: TUniListView;
    ServerList: TUniListView;
    EditorPanel: TLayout;
    EditorTitleLabel: TLabel;
    NameEdit: TEdit;
    HostEdit: TEdit;
    PortEdit: TEdit;
    UsernameEdit: TEdit;
    GroupCombo: TComboBox;
    AuthTypeCombo: TComboBox;
    PasswordEdit: TEdit;
    NotesMemo: TMemo;
    PublicKeyHintLabel: TLabel;
    ServerKeyCombo: TComboBox;
    SaveButton: TnbVectorButton;
    CancelButton: TnbVectorButton;
    Commands: TActionList;
    ActServerAdd: TAction;
    ActServerOpen: TAction;
    ActServerEdit: TAction;
    ActServerFavorite: TAction;
    ActServerSearchHistory: TAction;
    ActServerDuplicate: TAction;
    ActServerDelete: TAction;
    ActTerminalTabDuplicate: TAction;
    ActTerminalTabDuplicateNewWindow: TAction;
    ActTerminalTabNewWindow: TAction;
    ActToggleGroups: TAction;
    ActGroupAdd: TAction;
    ActGroupAddChild: TAction;
    ActGroupRename: TAction;
    ActGroupDelete: TAction;
    ActSave: TAction;
    ActCancel: TAction;
    ActKeyAdd: TAction;
    ActKeyEdit: TAction;
    ActKeyDelete: TAction;
    ActKeyImport: TAction;
    ActKeyGenerate: TAction;
    ActFleetImport: TAction;
    ActKeySave: TAction;
    ActKeyCancel: TAction;
    ServerContextMenu: TPopupMenu;
    ServerMenuOpen: TMenuItem;
    ServerMenuEdit: TMenuItem;
    ServerMenuDuplicate: TMenuItem;
    ServerMenuDelete: TMenuItem;
    TerminalTabContextMenu: TPopupMenu;
    TerminalTabMenuDuplicate: TMenuItem;
    TerminalTabMenuDuplicateNewWindow: TMenuItem;
    TerminalTabMenuNewWindow: TMenuItem;
    KeysDockPane: TnbDockingPaneHost;
    KeyListDockPanel: TnbDockingPaneContent;
    KeyList: TUniListView;
    KeyEditorDockPanel: TnbDockingPaneContent;
    KeyEditorPanel: TLayout;
    KeyNameEdit: TEdit;
    KeyGenerationLayout: TLayout;
    KeyGenerationControls: TLayout;
    KeyTypeCombo: TComboBox;
    KeyBitsCombo: TComboBox;
    KeyTypeLabel: TLabel;
    KeyPrivateMemo: TMemo;
    KeyPublicMemo: TMemo;
    KeyStatusLabel: TLabel;
    ScriptsPane: TLayout;
    SftpPane: TLayout;
    SettingsPane: TLayout;
    ContentLayout: TLayout;
    TitleLabel: TLabel;
    DescriptionLabel: TLabel;
    ThemeLabel: TLabel;
    ThemeCombo: TComboBox;
    StatusLabel: TLabel;
    AppStyleBook: TStyleBook;
    NavigationActions: TActionList;
    ActOpenServers: TAction;
    ActOpenLocalTerminal: TAction;
    ActOpenKeys: TAction;
    ActOpenScripts: TAction;
    ActOpenSFTP: TAction;
    ActOpenSettings: TAction;
    ActOpenAbout: TAction;
    ActCheckUpdates: TAction;
    ActInstallUpdate: TAction;
    UIScaleLabel: TLabel;
    UIScaleValueLabel: TLabel;
    UIScaleTrackBar: TTrackBar;
    Rectangle1: TRectangle;
    ActSortAscending: TAction;
    ActSortDescending: TAction;
    Layout1: TLayout;
    TerminalServerLookup: TUniLookup;
    procedure AddServerButtonClick(Sender: TObject);
    procedure OpenServerExecute(Sender: TObject);
    procedure EditServerButtonClick(Sender: TObject);
    procedure DuplicateServerExecute(Sender: TObject);
    procedure DeleteServerButtonClick(Sender: TObject);
    procedure ToggleGroupsActionExecute(Sender: TObject);
    procedure AddGroupButtonClick(Sender: TObject);
    procedure AddChildGroupButtonClick(Sender: TObject);
    procedure RenameGroupButtonClick(Sender: TObject);
    procedure DeleteGroupButtonClick(Sender: TObject);
    procedure SaveButtonClick(Sender: TObject);
    procedure CancelButtonClick(Sender: TObject);
    procedure SearchEditChangeTracking(Sender: TObject);
    procedure SearchEditEnter(Sender: TObject);
    procedure SearchEditExit(Sender: TObject);
    procedure SearchEditMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Single);
    procedure SearchEditKeyDown(Sender: TObject; var Key: Word;
      var KeyChar: WideChar; Shift: TShiftState);
    procedure ServerFavoriteExecute(Sender: TObject);
    procedure ServerSearchHistoryExecute(Sender: TObject);
    procedure SortAscendingExecute(Sender: TObject);
    procedure SortDescendingExecute(Sender: TObject);
    procedure AuthTypeComboChange(Sender: TObject);
    procedure KeyListItemClick(Sender: TObject; const AItemIndex: Integer);
    procedure KeyListItemAction(Sender: TObject; const AItemIndex: Integer;
      const AActionName: string);
    procedure KeyAddExecute(Sender: TObject);
    procedure KeyEditExecute(Sender: TObject);
    procedure KeyDeleteExecute(Sender: TObject);
    procedure KeyImportExecute(Sender: TObject);
    procedure KeyGenerateExecute(Sender: TObject);
    procedure KeyTypeComboChange(Sender: TObject);
    procedure FleetImportExecute(Sender: TObject);
    procedure KeySaveExecute(Sender: TObject);
    procedure KeyCancelExecute(Sender: TObject);
    procedure KeySelectionActionUpdate(Sender: TObject);
    procedure KeyEditorActionUpdate(Sender: TObject);
    procedure GroupsListItemClick(Sender: TObject; const AItemIndex: Integer);
    procedure ServerListItemClick(Sender: TObject; const AItemIndex: Integer);
    procedure ServerListDblClick(Sender: TObject);
    procedure ServerListMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Single);
    procedure ServerSelectionActionUpdate(Sender: TObject);
    procedure GroupSelectionActionUpdate(Sender: TObject);
    procedure EditorActionUpdate(Sender: TObject);
    procedure ThemeComboChange(Sender: TObject);
    procedure MainFormClose(Sender: TObject; var Action: TCloseAction);
    procedure NavToggleButtonClick(Sender: TObject);
    procedure ActOpenServersExecute(Sender: TObject);
    procedure ActOpenLocalTerminalExecute(Sender: TObject);
    procedure ActOpenKeysExecute(Sender: TObject);
    procedure ActOpenScriptsExecute(Sender: TObject);
    procedure ActOpenSFTPExecute(Sender: TObject);
    procedure ActOpenSettingsExecute(Sender: TObject);
    procedure ActOpenAboutExecute(Sender: TObject);
    procedure CheckUpdatesExecute(Sender: TObject);
    procedure InstallUpdateExecute(Sender: TObject);
    procedure AboutRefreshTimerTimer(Sender: TObject);
    procedure HandleDockFocusModeChanged(Sender: TObject);
    procedure DockHostActiveTabChanged(Sender: TObject; AOldIndex,
      ANewIndex: Integer);
    procedure DockHostTabClosed(Sender: TObject; AIndex: Integer);
    procedure DockHostTabContext(Sender: TObject; AIndex: Integer;
      const AScreenPoint: TPointF);
    procedure DockHostTabDragMove(Sender: TObject; AIndex: Integer;
      const AScreenPoint: TPointF);
    procedure DockHostTabDragEnd(Sender: TObject; AIndex: Integer;
      const AScreenPoint: TPointF; var AHandled: Boolean);
    procedure DockHostAddRequested(Sender: TObject);
    procedure TerminalServerLookupItemSelected(Sender: TObject;
      const AItem: TUniListItem);
    procedure TerminalWindowKeyDown(Sender: TObject; var Key: Word;
      var KeyChar: WideChar; Shift: TShiftState);
    procedure DuplicateTerminalTabExecute(Sender: TObject);
    procedure DuplicateTerminalTabUpdate(Sender: TObject);
    procedure DuplicateTerminalNewWindowExecute(Sender: TObject);
    procedure DuplicateTerminalNewWindowUpdate(Sender: TObject);
    procedure TerminalTabNewWindowExecute(Sender: TObject);
    procedure TerminalTabNewWindowUpdate(Sender: TObject);
    procedure DockHostTabInvoked(Sender: TObject; AIndex: Integer);
    procedure SearchRefreshTimerTimer(Sender: TObject);
    procedure UIScaleTrackBarChange(Sender: TObject);
  private const
    NAV_WIDTH_EXPANDED = 220;
    NAV_WIDTH_COLLAPSED = 56;
    NAV_GROUP_FAVORITES = -1;
    NAV_GROUP_RECENT = -2;
  private
    FRepository: TLocalServersRepository;
    FUserNavigation: TNTizginUserNavigationRepository;
    FLocalSearchHistory: TArray<string>;
    FSearchHistoryUpdating: Boolean;
    FLocalSearchRefreshPending: Boolean;
    FSearchRefreshTimer: TTimer;
    FSearchDoubleClickEdit: TComboEdit;
    FSearchDoubleClickTick: UInt64;
    FLocalSearchExactIP: string;
    FLocalSearchPastePending: Boolean;
    FKeyRepository: TLocalSSHKeysRepository;
    FKeyInfos: TLocalSSHKeyInfoArray;
    FSelectedKeyId: Integer;
    FEditingKeyId: Integer;
    FKeyEditing: Boolean;
    FGroups: TLocalServerGroupArray;
    FServers: TLocalServerArray;
    FFilteredServers: TLocalServerArray;
    FSelectedGroupId: Integer;
    FSelectedServerId: Integer;
    FEditorMode: TServerEditorMode;
    FPendingCreateServer: TLocalServer;
    FAppearanceUpdating: Boolean;
    FAuth: TNTizginAuthSession;
    FDatabase: TNTizginLocalDatabase;
    FNavigationExpanded: Boolean;
    FTerminalPanes: TList<TNTizginTerminalPane>;
    FNetworkAvailability: TNTizginNetworkAvailabilityService;
    FUserSettings: TNTizginUserSettings;
    FThemeManager: TNTizginAppThemeManager;
    FAppThemeColors: TNTizginAppThemeColors;
    FTerminalThemeCoordinator: TNTizginTerminalThemeCoordinator;
    FBroadcastCoordinator: TNTizginBroadcastCoordinator;
    FWorkspaceContentFactory: TNTizginWorkspaceContentFactory;
    FWorkspaceSerializer: TNTizginWorkspaceSerializer;
    FWorkspaceShutdownSaved: Boolean;
    FTerminalLookupTargetHost: TnbDockingPaneHost;
    FTerminalWindows: TList<TNTizginTerminalWindow>;
    FSFTPTransferManager: TNTizginSFTPTransferManager;
    FSFTPControl: TNTizginSFTPControl;
    FScriptsFrame: TNTizginScriptsPane;
    FServerSortDescending: Boolean;
    FShortcutRegistry: TNTizginShortcutRegistry;
    FShutdownTracking: Boolean;
    FShutdownComponent: string;
    FShortcutSettingsPane: TNTizginShortcutSettingsPane;
    procedure UpdatePastedIPSearchMode(AEdit: TComboEdit;
      var AExactIP: string; var APastePending: Boolean);
    procedure SetDockEditorVisible(AHost: TnbDockingPaneHost;
      AAnchor, AEditor: TnbDockingPaneContent; AVisible: Boolean);
    function ResolveWorkspaceServer(Sender: TObject; AServerId: Integer;
      out AServer: TLocalServer): Boolean;
    function ResolveScriptServer(Sender: TObject; AServerId: Integer;
      out AServer: TLocalServer): Boolean;
    procedure RefreshScriptServers;
    function CreateTerminalWindow: TNTizginTerminalWindow;
    function CreateWorkspaceWindowHost(Sender: TObject;
      const ABounds: TRectF; AMaximized: Boolean): TnbDockingPaneHost;
    procedure SaveWorkspaceState;
    procedure EnsureRepository;
    procedure RefreshSearchHistories;
    procedure UpdateSearchSuggestions(AEdit: TComboEdit;
      const AHistory: TArray<string>);
    procedure StoreSearch(AEdit: TComboEdit; const AContext: string);
    function NavigateSearchHistory(AEdit: TComboEdit; var Key: Word;
      var KeyChar: WideChar): Boolean;
    procedure LoadGroups;
    procedure LoadServers;
    procedure ApplyServerFilterAndSort;
    procedure RefreshServerSort;
    procedure RefreshGroupsList;
    procedure RefreshServerList;
    procedure RefreshGroupCombo;
    procedure SelectServerById(AServerId: Integer);
    procedure LoadServerToEditor(const AServer: TLocalServer);
    procedure ClearEditor;
    procedure SetEditorMode(AMode: TServerEditorMode);
    procedure UpdateAuthControls;
    procedure UpdateCommandState;
    procedure RequestOpenSelectedServer;
    function CurrentGroupId: Integer;
    function PromptGroupName(const ACaption: string; var AName: string): Boolean;
    function ReadEditorServer: TLocalServer;
    function DuplicateServerName(const ASourceName: string): string;
    procedure InitializeServersPane;
    procedure InitializeKeysPane;
    procedure InitializeSFTPPane;
    procedure HandleSFTPServerOpened(Sender: TObject; AServerId: Integer);
    procedure HandleSFTPPathHistoryNeeded(Sender: TObject;
      const AKey: string; out AHistory: TArray<string>);
    procedure HandleSFTPPathHistoryChanged(Sender: TObject;
      const AKey: string; const AHistory: TArray<string>);
    procedure InitializeScriptsPane;
    procedure LoadKeys;
    procedure RefreshKeyList;
    procedure RefreshServerKeyCombo(ASelectedKeyId: Integer = 0);
    procedure SetKeyEditorMode(AEditing: Boolean);
    procedure LoadSelectedKeyForEdit;
    procedure ApplyServersThemeFromFile(const AFileName: string);
    procedure PopulateAppearanceThemes;
    procedure InitializeAppearancePane;
    procedure UpdateAboutPane;
    procedure ApplyNavigationState;
    procedure ShowDefaultServicePane;
    procedure ShowServicePane(const ATab: TTabItem);
    procedure ShowDocumentWorkspace;
    procedure HandleAppThemeApplied(Sender: TObject;
      const AColors: TNTizginAppThemeColors);
    procedure HandleNetworkChanged(Sender: TObject);
    procedure HandleOpenTerminal(Sender: TObject; AServerId: Integer);
    procedure HandleTerminalThemeRequested(Sender: TNTizginTerminalPane);
    procedure HandleTerminalPaneCreated(Sender: TNTizginTerminalPane);
    procedure HandleTerminalFocusModeRequested(Sender: TNTizginTerminalPane);
    procedure HandleSFTPTransferState(Sender: TObject; const AStatus: string;
      ADone, ATotal: Int64; ABusy: Boolean);
    procedure OpenTerminalForServer(AServerId: Integer);
    procedure OpenLocalTerminal;
    function FocusedControlIsTerminal: Boolean;
    function FocusedControlIsTextInput: Boolean;
    function FocusedObject: TFmxObject;
    function FocusedWithin(AParent: TFmxObject): Boolean;
    function ExecuteEnabledAction(AAction: TCustomAction): Boolean;
    function TryHandleShortcut(ACommand: TNTizginShortcutCommand;
      ATerminalSafe: Boolean): Boolean;
    function TryHandleServiceShortcut(ACommand: TNTizginShortcutCommand): Boolean;
    function TryHandleWorkspaceShortcut(ACommand: TNTizginShortcutCommand): Boolean;
    procedure CollectTabControls(AParent: TFmxObject; AList: TList<TControl>);
    function MoveFocusByTab(AMoveForward: Boolean): Boolean;
    procedure ApplyUIScale(AScale: Single);
    procedure UpdateRootLayoutGeometry;
  protected
    procedure Resize; override;
    procedure Notification(AComponent: TComponent;
      Operation: TOperation); override;
  public
    procedure KeyDown(var Key: Word; var KeyChar: WideChar; Shift: TShiftState); override;
    destructor Destroy; override;
    procedure Initialize(AAuthorization: TNTizginAuthSession;
      ADatabase: TNTizginLocalDatabase);
  end;

implementation

{$R *.fmx}

uses
  System.StrUtils, System.Generics.Defaults, FMX.Dialogs, FMX.DialogService.Sync,
  NTizgin.Terminal.ThemePaths, NTizgin.UI.Icons, NTizgin.App.Paths,
  NTizgin.SSHKeys.Service, NTizgin.Platform.SecretStore;

procedure TNTizginMainForm.ApplyNavigationState;
begin
  if FNavigationExpanded then
  begin
    NavigationPanel.Width := NAV_WIDTH_EXPANDED;
    NavToggleButton.Text := '<';
    NavTitleLabel.Visible := True;
    ActOpenServers.Text := 'Серверы';
    ActOpenLocalTerminal.Text := 'Терминал';
    ActOpenAbout.Text := 'О программе';
  end
  else
  begin
    NavigationPanel.Width := NAV_WIDTH_COLLAPSED;
    NavToggleButton.Text := '>';
    NavTitleLabel.Visible := False;
    ActOpenServers.Text := '';
    ActOpenLocalTerminal.Text := '';
    ActOpenAbout.Text := '';
  end;
end;

destructor TNTizginMainForm.Destroy;
var
  Pane: TNTizginTerminalPane;
  I: Integer;
  Stage: string;
begin
  Stage := 'theme shutdown';
  try
    ThemeCombo.OnChange := nil;
    UIScaleTrackBar.OnChange := nil;
    if FThemeManager <> nil then
      FThemeManager.BeginShutdown;
    FreeAndNil(FThemeManager);
    Stage := 'workspace save';
    SaveWorkspaceState;
    Stage := 'terminal disconnect';
    if FTerminalPanes <> nil then
      for Pane in FTerminalPanes do
        Pane.Disconnect;
    Stage := 'network availability';
    FreeAndNil(FNetworkAvailability);
    Stage := 'shortcut registry';
    FShortcutRegistry.Free;
    Stage := 'user navigation';
    FUserNavigation.Free;
    Stage := 'key repository';
    FKeyRepository.Free;
    Stage := 'server repository';
    FRepository.Free;
    Stage := 'service SFTP control';
    FreeAndNil(FSFTPControl);
    Stage := 'workspace serializer';
    FWorkspaceSerializer.Free;
    Stage := 'terminal theme coordinator';
    FTerminalThemeCoordinator.Free;
    Stage := 'workspace content factory';
    FWorkspaceContentFactory.Free;
    Stage := 'broadcast coordinator';
    FBroadcastCoordinator.Free;
    Stage := 'FMX owned components';

    FShutdownTracking := True;
    FShutdownComponent := '';
    for I := 0 to ComponentCount - 1 do
      Components[I].FreeNotification(Self);
    inherited;
    Stage := 'user settings';
    FreeAndNil(FUserSettings);
    Stage := 'terminal pane registry';
    FTerminalWindows.Free;
    FTerminalPanes.Free;
  except
    on E: Exception do
    begin
      if FShutdownComponent <> '' then
        Stage := Stage + ' / ' + FShutdownComponent;
      raise Exception.CreateFmt('MainForm.Destroy [%s]: %s', [Stage, E.Message]);
    end;
  end;
end;

procedure TNTizginMainForm.HandleAppThemeApplied(Sender: TObject;
  const AColors: TNTizginAppThemeColors);
var
  TerminalWindow: TNTizginTerminalWindow;
begin
  FAppThemeColors := AColors;
  TitleBarBackground.Fill.Color := AColors.Surface;
  ApplyNTizginDockHostChrome(DockHost, AColors.Background, AColors.Surface,
    AColors.Text, AColors.Accent);
  if FTerminalWindows <> nil then
    for TerminalWindow in FTerminalWindows do
      TerminalWindow.ApplyColors(AColors.Background, AColors.Surface,
        AColors.Text, AColors.Accent);
  ApplyNTizginDockHostChrome(ServersDockPane, AColors.Background,
    AColors.Surface, AColors.Text, AColors.Accent);
  ApplyNTizginDockPaneChrome(ServerGroupsDockPanel, AColors.Background,
    AColors.Surface, AColors.Text);
  ApplyNTizginDockPaneChrome(ServerBodyDockPanel, AColors.Background,
    AColors.Surface, AColors.Text);
  ApplyNTizginDockPaneChrome(ServerEditDockPanel, AColors.Background,
    AColors.Surface, AColors.Text);


  ApplyNTizginDockHostChrome(KeysDockPane, AColors.Background, AColors.Surface,
    AColors.Text, AColors.Accent);
  ApplyNTizginDockPaneColors(KeyListDockPanel, AColors.Background,
    AColors.Surface, AColors.Text);
  ApplyNTizginDockPaneColors(KeyEditorDockPanel, AColors.Background,
    AColors.Surface, AColors.Text);
  if FScriptsFrame <> nil then
    FScriptsFrame.ApplyColors(AColors.Background, AColors.Surface,
      AColors.Text, AColors.Accent);

  ApplyServersThemeFromFile(FThemeManager.SelectedUniThemeFile);
  if FSFTPControl <> nil then
  begin
    FSFTPControl.ApplyColors(AColors.Background, AColors.Surface,
      AColors.Text, AColors.Accent);
    FSFTPControl.LoadListThemeFromFile(FThemeManager.SelectedUniThemeFile);
  end;
end;

procedure TNTizginMainForm.HandleSFTPTransferState(Sender: TObject;
  const AStatus: string; ADone, ATotal: Int64; ABusy: Boolean);
begin
  if FSFTPControl <> nil then
    FSFTPControl.UpdateTransferState(AStatus, ADone, ATotal, ABusy);
end;
procedure TNTizginMainForm.HandleTerminalThemeRequested(
  Sender: TNTizginTerminalPane);
begin
  FTerminalThemeCoordinator.OpenPanel(Sender);
end;

procedure TNTizginMainForm.HandleTerminalPaneCreated(
  Sender: TNTizginTerminalPane);
begin
  if FBroadcastCoordinator <> nil then
    FBroadcastCoordinator.RegisterPane(Sender);
  TNTizginUpdateMonitor.CheckAsync('terminal_created');
  if ServicePages.Visible and (ServicePages.ActiveTab = AboutTab) then
    AboutRefreshTimer.Enabled := True;
end;

procedure TNTizginMainForm.HandleDockFocusModeChanged(Sender: TObject);
var
  Pane: TNTizginTerminalPane;
begin
  if FTerminalPanes = nil then Exit;
  for Pane in FTerminalPanes do
    Pane.UpdateFocusModeVisual(DockHost.FocusMode);
end;

procedure TNTizginMainForm.HandleTerminalFocusModeRequested(
  Sender: TNTizginTerminalPane);
var
  ParentObject: TFmxObject;
  Host: TnbDockingPaneHost;
begin
  if Sender = nil then Exit;
  Host := nil;
  ParentObject := Sender.Parent;
  while ParentObject <> nil do
  begin
    if ParentObject is TnbDockingPaneHost then
    begin
      Host := TnbDockingPaneHost(ParentObject);
      Break;
    end;
    ParentObject := ParentObject.Parent;
  end;
  if Host = nil then Exit;
  Host.ActivateContent(Sender);
  Host.ToggleFocusMode;
end;

procedure TNTizginMainForm.HandleNetworkChanged(Sender: TObject);
var
  Pane: TNTizginTerminalPane;
begin
  if FTerminalPanes <> nil then
    for Pane in FTerminalPanes do
      Pane.NetworkChanged;

  if FSFTPControl <> nil then
    FSFTPControl.DropRemoteConnections('network changed');
end;

procedure TNTizginMainForm.HandleOpenTerminal(Sender: TObject;
  AServerId: Integer);
begin
  OpenTerminalForServer(AServerId);
end;

procedure TNTizginMainForm.Initialize(AAuthorization: TNTizginAuthSession;
  ADatabase: TNTizginLocalDatabase);
begin
  FAuth := AAuthorization;
  FDatabase := ADatabase;
  FUserNavigation := TNTizginUserNavigationRepository.Create(FDatabase);
  FNavigationExpanded := False;
  FShortcutRegistry := TNTizginShortcutRegistry.Create(
    NTizginConfigFile('keybindings.json'));
  FShortcutRegistry.Load;
  FSearchRefreshTimer := TTimer.Create(Self);
  FSearchRefreshTimer.Enabled := False;
  FSearchRefreshTimer.Interval := 1;
  FSearchRefreshTimer.OnTimer := SearchRefreshTimerTimer;
  FTerminalPanes := TList<TNTizginTerminalPane>.Create;
  FTerminalWindows := TList<TNTizginTerminalWindow>.Create;
  FNetworkAvailability := TNTizginNetworkAvailabilityService.Create(Self);
  FNetworkAvailability.OnNetworkChanged := HandleNetworkChanged;
  FUserSettings := TNTizginUserSettings.Create;
  FUserSettings.Load;
  FThemeManager := TNTizginAppThemeManager.Create(AppStyleBook, FUserSettings);
  FThemeManager.OnApplied := HandleAppThemeApplied;
  FThemeManager.Restore;
  FSFTPTransferManager := TNTizginSFTPTransferManager.Create(Self);
  FSFTPTransferManager.OnStateChanged := HandleSFTPTransferState;
  FBroadcastCoordinator := TNTizginBroadcastCoordinator.Create(Self);
  FWorkspaceContentFactory := TNTizginWorkspaceContentFactory.Create(Self,
    FDatabase, FTerminalPanes, HandleTerminalThemeRequested,
    HandleTerminalPaneCreated, HandleTerminalFocusModeRequested,
    FSFTPTransferManager, HandleSFTPPathHistoryNeeded,
    HandleSFTPPathHistoryChanged);
  FWorkspaceContentFactory.OnResolveServer := ResolveWorkspaceServer;
  FTerminalThemeCoordinator := TNTizginTerminalThemeCoordinator.Create(Self,
    DockHost, FDatabase, FTerminalPanes
    );
  FWorkspaceSerializer := TNTizginWorkspaceSerializer.Create(DockHost,
    FWorkspaceContentFactory, NTizginDataFile('ntizgin.workspace.json'));
  FWorkspaceSerializer.OnCreateWindowHost := CreateWorkspaceWindowHost;
  InitializeServersPane;
  RefreshSearchHistories;
  InitializeKeysPane;
  InitializeScriptsPane;
  InitializeSFTPPane;
  ApplyServersThemeFromFile(FThemeManager.SelectedUniThemeFile);
    InitializeAppearancePane;
  ApplyNavigationState;
  if FWorkspaceSerializer.Restore and (DockHost.TabCount > 0) then
    ShowDocumentWorkspace
  else
    ShowDefaultServicePane;
  TThread.Queue(nil,
    procedure
    begin
      if FWorkspaceContentFactory <> nil then
        FWorkspaceContentFactory.ConnectPending;
    end);
end;

procedure TNTizginMainForm.InitializeScriptsPane;
begin
  FScriptsFrame := TNTizginScriptsPane.Create(Self);
  FScriptsFrame.Parent := ScriptsPane;
  FScriptsFrame.Align := TAlignLayout.Client;
  FScriptsFrame.Initialize(FDatabase, FRepository);
  FScriptsFrame.OnResolveServer := ResolveScriptServer;
  RefreshScriptServers;
  FScriptsFrame.ApplyColors(FAppThemeColors.Background, FAppThemeColors.Surface,
    FAppThemeColors.Text, FAppThemeColors.Accent);
end;

procedure TNTizginMainForm.InitializeSFTPPane;
begin
  FSFTPControl := TNTizginSFTPControl.Create(Self, smDual, FDatabase,
    FSFTPTransferManager);
  FSFTPControl.Parent := SftpPane;
  FSFTPControl.Align := TAlignLayout.Client;
  FSFTPControl.OnServerOpened := HandleSFTPServerOpened;
  FSFTPControl.OnPathHistoryNeeded := HandleSFTPPathHistoryNeeded;
  FSFTPControl.OnPathHistoryChanged := HandleSFTPPathHistoryChanged;
  FSFTPControl.SetServers(FServers);
  FSFTPControl.ApplyColors(FAppThemeColors.Background, FAppThemeColors.Surface,
    FAppThemeColors.Text, FAppThemeColors.Accent);
  FSFTPControl.LoadListThemeFromFile(FThemeManager.SelectedUniThemeFile);
end;

procedure TNTizginMainForm.HandleSFTPServerOpened(Sender: TObject;
  AServerId: Integer);
begin
  if FUserNavigation <> nil then
    FUserNavigation.RecordServerOpened('local', AServerId);
end;

procedure TNTizginMainForm.HandleSFTPPathHistoryNeeded(Sender: TObject;
  const AKey: string; out AHistory: TArray<string>);
begin
  AHistory := nil;
  if FUserSettings <> nil then
    AHistory := FUserSettings.GetSFTPPathHistory(AKey);
end;

procedure TNTizginMainForm.HandleSFTPPathHistoryChanged(Sender: TObject;
  const AKey: string; const AHistory: TArray<string>);
begin
  if FUserSettings = nil then
    Exit;
  FUserSettings.SetSFTPPathHistory(AKey, AHistory);
  FUserSettings.Save;
end;

procedure TNTizginMainForm.Notification(AComponent: TComponent;
  Operation: TOperation);
begin
  if FShutdownTracking and (Operation = opRemove) and (AComponent <> nil) then
    FShutdownComponent := AComponent.Name + ':' + AComponent.ClassName;
  inherited;
  if (Operation = opRemove) and (FTerminalPanes <> nil) and
    (AComponent is TNTizginTerminalPane) then
  begin
    FTerminalPanes.Remove(TNTizginTerminalPane(AComponent));

  end;
  if (Operation = opRemove) and (FTerminalWindows <> nil) and
    (AComponent is TNTizginTerminalWindow) then
    FTerminalWindows.Remove(TNTizginTerminalWindow(AComponent));
end;

procedure TNTizginMainForm.ActOpenServersExecute(Sender: TObject);
begin
  ShowServicePane(ServersTab);
end;

procedure TNTizginMainForm.ActOpenLocalTerminalExecute(Sender: TObject);
begin
  OpenLocalTerminal;
end;

function TNTizginMainForm.FocusedControlIsTerminal: Boolean;
var
  Obj: TFmxObject;
begin
  Result := False;
  if (Focused = nil) or (Focused.GetObject = nil) then
    Exit;

  Obj := Focused.GetObject;
  while Obj <> nil do
  begin
    if SameText(Obj.ClassName, 'TnbTerminalControl') then
      Exit(True);
    Obj := Obj.Parent;
  end;
end;

function TNTizginMainForm.FocusedControlIsTextInput: Boolean;
var
  Obj: TFmxObject;
begin
  Obj := FocusedObject;
  while Obj <> nil do
  begin
    if (Obj is TCustomEdit) or (Obj is TCustomMemo) then
      Exit(True);
    Obj := Obj.Parent;
  end;
  Result := False;
end;

procedure TNTizginMainForm.CollectTabControls(AParent: TFmxObject;
  AList: TList<TControl>);
var
  Children: TList<TFmxObject>;
  I: Integer;
  InsertAt: Integer;
  Child: TFmxObject;
  Control: TControl;

  function ChildTabOrder(AChild: TFmxObject): Integer;
  begin
    if AChild is TControl then
      Result := TControl(AChild).TabOrder
    else
      Result := MaxInt;
  end;

  procedure AddChildOrdered(AChild: TFmxObject);
  begin
    InsertAt := Children.Count;
    while (InsertAt > 0) and
          ((ChildTabOrder(Children[InsertAt - 1]) > ChildTabOrder(AChild)) or
           ((ChildTabOrder(Children[InsertAt - 1]) = ChildTabOrder(AChild)) and
            (Children[InsertAt - 1].Index > AChild.Index))) do
      Dec(InsertAt);
    Children.Insert(InsertAt, AChild);
  end;

begin
  if AParent = nil then
    Exit;

  Children := TList<TFmxObject>.Create;
  try
    for I := 0 to AParent.ChildrenCount - 1 do
      AddChildOrdered(AParent.Children[I]);

    for Child in Children do
    begin
      if Child is TControl then
      begin
        Control := TControl(Child);
        if Control.ParentedVisible and Control.AbsoluteEnabled and
           Control.CanFocus and Control.TabStop then
          AList.Add(Control);
      end;
      CollectTabControls(Child, AList);
    end;
  finally
    Children.Free;
  end;
end;

function TNTizginMainForm.MoveFocusByTab(AMoveForward: Boolean): Boolean;
var
  Controls: TList<TControl>;
  CurrentObj: TFmxObject;
  CurrentIndex: Integer;
  NextIndex: Integer;
  I: Integer;
begin
  Result := False;
  Controls := TList<TControl>.Create;
  try
    CollectTabControls(Self, Controls);
    if Controls.Count = 0 then
      Exit;

    CurrentObj := nil;
    if (Focused <> nil) then
      CurrentObj := Focused.GetObject;

    CurrentIndex := -1;
    for I := 0 to Controls.Count - 1 do
      if Controls[I] = CurrentObj then
      begin
        CurrentIndex := I;
        Break;
      end;

    if AMoveForward then
      NextIndex := CurrentIndex + 1
    else
      NextIndex := CurrentIndex - 1;

    if NextIndex >= Controls.Count then
      NextIndex := 0
    else if NextIndex < 0 then
      NextIndex := Controls.Count - 1;

    Controls[NextIndex].SetFocus;
    Result := True;
  finally
    Controls.Free;
  end;
end;

function TNTizginMainForm.FocusedObject: TFmxObject;
begin
  Result := nil;
  if Focused <> nil then
    Result := Focused.GetObject;
end;

function TNTizginMainForm.FocusedWithin(AParent: TFmxObject): Boolean;
var
  Obj: TFmxObject;
begin
  Obj := FocusedObject;
  while Obj <> nil do
  begin
    if Obj = AParent then Exit(True);
    Obj := Obj.Parent;
  end;
  Result := False;
end;

function TNTizginMainForm.ExecuteEnabledAction(AAction: TCustomAction): Boolean;
begin
  Result := False;
  if AAction = nil then Exit;
  AAction.Update;
  if not AAction.Enabled then Exit;
  AAction.Execute;
  Result := True;
end;

function TNTizginMainForm.TryHandleWorkspaceShortcut(
  ACommand: TNTizginShortcutCommand): Boolean;
var
  Index: Integer;
begin
  Result := False;
  if ACommand = mscTerminalNew then
  begin
    DockHostAddRequested(DockHost);
    Exit(True);
  end;
  if DockHost.TabCount = 0 then Exit;
  case ACommand of
    mscWorkspaceTabClose:
      begin
        if ServicePages.Visible then Exit;
        Index := DockHost.ActiveTabIndex;
        if Index < 0 then Exit;
        DockHost.CloseTab(Index);
        Result := True;
      end;
    mscWorkspaceTabNext:
      begin
        Index := DockHost.ActiveTabIndex;
        if Index < 0 then Index := 0
        else Index := (Index + 1) mod DockHost.TabCount;
        ShowDocumentWorkspace;
        DockHost.ActivateTab(Index);
        Result := True;
      end;
    mscWorkspaceTabPrevious:
      begin
        Index := DockHost.ActiveTabIndex;
        if Index < 0 then Index := 0
        else
        begin
          Dec(Index);
          if Index < 0 then Index := DockHost.TabCount - 1;
        end;
        ShowDocumentWorkspace;
        DockHost.ActivateTab(Index);
        Result := True;
      end;
  end;
end;

function TNTizginMainForm.TryHandleServiceShortcut(
  ACommand: TNTizginShortcutCommand): Boolean;
begin
  Result := False;
  if not ServicePages.Visible then Exit;

  if ServicePages.ActiveTab = ScriptsTab then
  begin
    if FScriptsFrame = nil then Exit;
    case ACommand of
      mscDocumentSave:
        if FocusedWithin(FScriptsFrame.EditorPanel) then
          Result := ExecuteEnabledAction(FScriptsFrame.ActSave);
      mscEditCancel:
        if FocusedWithin(FScriptsFrame.EditorPanel) then
          Result := ExecuteEnabledAction(FScriptsFrame.ActCancel);
      mscSearchFocus:
        begin
          FScriptsFrame.SearchEdit.SetFocus;
          FScriptsFrame.SearchEdit.SelectAll;
          Result := True;
        end;
      mscItemCreate:
        if FocusedWithin(FScriptsFrame.ScriptList) then
          Result := ExecuteEnabledAction(FScriptsFrame.ActAdd);
      mscItemEdit:
        if FocusedWithin(FScriptsFrame.ScriptList) then
          Result := ExecuteEnabledAction(FScriptsFrame.ActEdit);
      mscItemDelete:
        if FocusedWithin(FScriptsFrame.ScriptList) then
          Result := ExecuteEnabledAction(FScriptsFrame.ActDelete);
      mscScriptExecute:
        Result := ExecuteEnabledAction(FScriptsFrame.ActExecute);
      mscScriptFormat:
        if FocusedWithin(FScriptsFrame.CodeEditor) then
          Result := ExecuteEnabledAction(FScriptsFrame.ActFormat);
    end;
    Exit;
  end;

  if ServicePages.ActiveTab = ServersTab then
  begin
    case ACommand of
      mscDocumentSave:
        if FocusedWithin(EditorPanel) then Result := ExecuteEnabledAction(ActSave);
      mscEditCancel:
        if FocusedWithin(EditorPanel) then Result := ExecuteEnabledAction(ActCancel);
      mscSearchFocus:
        begin
          SearchEdit.SetFocus;
          SearchEdit.SelectAll;
          Result := True;
        end;
      mscItemCreate:
        if FocusedWithin(ServerList) then Result := ExecuteEnabledAction(ActServerAdd);
      mscItemEdit:
        if FocusedWithin(ServerList) then Result := ExecuteEnabledAction(ActServerEdit);
      mscItemDelete:
        if FocusedWithin(ServerList) then Result := ExecuteEnabledAction(ActServerDelete);
      mscServerOpen:
        if FocusedWithin(ServerList) and (FSelectedServerId <> 0) then
        begin RequestOpenSelectedServer; Result := True; end;
    end;
    Exit;
  end;


  if ServicePages.ActiveTab = SftpTab then
  begin
    if FSFTPControl <> nil then
      Result := FSFTPControl.TryHandleShortcut(ACommand, FocusedObject);
    Exit;
  end;

  if ServicePages.ActiveTab = KeysTab then
  begin
    case ACommand of
      mscDocumentSave:
        if FocusedWithin(KeyEditorPanel) then Result := ExecuteEnabledAction(ActKeySave);
      mscEditCancel:
        if FocusedWithin(KeyEditorPanel) then Result := ExecuteEnabledAction(ActKeyCancel);
      mscItemCreate:
        if FocusedWithin(KeyList) then Result := ExecuteEnabledAction(ActKeyAdd);
      mscItemEdit:
        if FocusedWithin(KeyList) then Result := ExecuteEnabledAction(ActKeyEdit);
      mscItemDelete:
        if FocusedWithin(KeyList) then Result := ExecuteEnabledAction(ActKeyDelete);
    end;
  end;
end;

function TNTizginMainForm.TryHandleShortcut(
  ACommand: TNTizginShortcutCommand; ATerminalSafe: Boolean): Boolean;
var
  Content: TnbDockingPaneContent;
begin
  if FocusedControlIsTerminal then
  begin
    if not ATerminalSafe then Exit(False);
    if TryHandleWorkspaceShortcut(ACommand) then
      Exit(True);
    if ACommand = mscLocalTerminalOpen then
    begin
      OpenLocalTerminal;
      Exit(True);
    end;
    Exit(False);
  end;

  Result := False;
  if ACommand = mscLocalTerminalOpen then
  begin
    OpenLocalTerminal;
    Exit(True);
  end;

  if not ServicePages.Visible then
  begin
    Content := DockHost.ActiveLeafContent;
    if Content is TNTizginTerminalPane then
      Result := TNTizginTerminalPane(Content).TryHandleShortcut(
        ACommand, FocusedObject);
  end;
  if not Result then
    Result := TryHandleServiceShortcut(ACommand);
  if not Result then
    Result := TryHandleWorkspaceShortcut(ACommand);
end;

procedure TNTizginMainForm.KeyDown(var Key: Word; var KeyChar: WideChar;
  Shift: TShiftState);
var
  Command: TNTizginShortcutCommand;
  TerminalSafe: Boolean;
begin
  if (FShortcutSettingsPane <> nil) and
     FShortcutSettingsPane.CaptureActive and
     FShortcutSettingsPane.HandleCapturedKey(Key, KeyChar, Shift) then
  begin
    Key := 0;
    KeyChar := #0;
    Exit;
  end;

  if TNTizginShortcutRegistry.IsModifierOnlyInput(Key, KeyChar) then
  begin
    Key := 0;
    KeyChar := #0;
    Exit;
  end;

  if FocusedControlIsTextInput and
     ((ssCtrl in Shift) or (ssCommand in Shift)) and
     (Key in [Ord('A'), Ord('C'), Ord('V'), Ord('X'), Ord('Y'), Ord('Z')]) then
  begin
    inherited;
    Exit;
  end;

  if ServicePages.Visible and (ServicePages.ActiveTab = ScriptsTab) and
     (FScriptsFrame <> nil) and FocusedWithin(FScriptsFrame.EditorPanel) and
     FScriptsFrame.TryHandleFindShortcut(Key, KeyChar, Shift) then
    Exit;

  if (not ServicePages.Visible) and (DockHost.ActiveLeafContent is TNTizginTerminalPane) and
     TNTizginTerminalPane(DockHost.ActiveLeafContent).TryHandleFindShortcut(Key,
       KeyChar, Shift, FocusedObject) then
    Exit;

  if (FShortcutRegistry <> nil) and
     FShortcutRegistry.Match(Key, KeyChar, Shift, Command, TerminalSafe) and
     TryHandleShortcut(Command, TerminalSafe) then
  begin
    Key := 0;
    KeyChar := #0;
    Exit;
  end;

  if (Key = vkTab) and not FocusedControlIsTerminal then
  begin
    if MoveFocusByTab(not (ssShift in Shift)) then
    begin
      Key := 0;
      KeyChar := #0;
      Exit;
    end;
  end;

  inherited;
end;
procedure TNTizginMainForm.ActOpenKeysExecute(Sender: TObject);
begin
  ShowServicePane(KeysTab);
end;

procedure TNTizginMainForm.ActOpenScriptsExecute(Sender: TObject);
begin
  ShowServicePane(ScriptsTab);
end;

procedure TNTizginMainForm.ActOpenSFTPExecute(Sender: TObject);
begin
  ShowServicePane(SftpTab);
end;

procedure TNTizginMainForm.ActOpenSettingsExecute(Sender: TObject);
begin
  ShowServicePane(SettingsTab);
end;

procedure TNTizginMainForm.ActOpenAboutExecute(Sender: TObject);
begin
  ShowServicePane(AboutTab);
  UpdateAboutPane;
end;

procedure TNTizginMainForm.CheckUpdatesExecute(Sender: TObject);
begin
  TNTizginUpdateMonitor.CheckAsync('about_manual');
  AboutRefreshTimer.Enabled := True;
  UpdateAboutPane;
end;

procedure TNTizginMainForm.InstallUpdateExecute(Sender: TObject);
begin
  if TDialogServiceSync.MessageDialog(
    'Скачать обновление, закрыть nTizgin и установить новую версию?',
    TMsgDlgType.mtConfirmation, [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo],
    TMsgDlgBtn.mbNo, 0) <> mrYes then
    Exit;
  TNTizginUpdateMonitor.InstallAsync;
  UpdateAboutPane;
  AboutRefreshTimer.Enabled := True;
end;

procedure TNTizginMainForm.AboutRefreshTimerTimer(Sender: TObject);
begin
  UpdateAboutPane;
end;

procedure TNTizginMainForm.DockHostActiveTabChanged(Sender: TObject;
  AOldIndex, ANewIndex: Integer);
var
  Pane: TNTizginTerminalPane;
begin
  if not (DockHost.TabActiveContent(ANewIndex) is TNTizginTerminalPane) then Exit;
  Pane := TNTizginTerminalPane(DockHost.TabActiveContent(ANewIndex));
  TThread.ForceQueue(nil,
    procedure
    begin
      if (not (csDestroying in Pane.ComponentState)) and
        (DockHost.ActiveLeafContent = Pane) and (not ServicePages.Visible) then
        Pane.FocusTerminal;
    end);
end;

procedure TNTizginMainForm.DockHostTabContext(Sender: TObject; AIndex: Integer;
  const AScreenPoint: TPointF);
begin
  ActTerminalTabDuplicate.Update;
  ActTerminalTabDuplicateNewWindow.Update;
  ActTerminalTabNewWindow.Update;
  if ActTerminalTabDuplicate.Enabled or
    ActTerminalTabDuplicateNewWindow.Enabled or
    ActTerminalTabNewWindow.Enabled then
    TerminalTabContextMenu.Popup(AScreenPoint.X, AScreenPoint.Y);
end;

procedure TNTizginMainForm.DockHostAddRequested(Sender: TObject);
var
  TargetHost: TnbDockingPaneHost;
  Item: TUniListItem;
  Server: TLocalServer;
  I: Integer;
begin
  if not (Sender is TnbDockingPaneHost) then Exit;
  TargetHost := TnbDockingPaneHost(Sender);
  FTerminalLookupTargetHost := TargetHost;

  TerminalServerLookup.Columns.Clear;
  with TerminalServerLookup.Columns.Add do
  begin
    FieldName := 'title';
    Caption := 'Сервер';
    Width := 240;
  end;
  with TerminalServerLookup.Columns.Add do
  begin
    FieldName := 'host';
    Caption := 'IP';
    Width := 180;
  end;
  with TerminalServerLookup.Columns.Add do
  begin
    FieldName := 'connection';
    Caption := 'Подключение';
    Width := 260;
  end;
  TerminalServerLookup.CardTemplate.TitleField := 'title';
  TerminalServerLookup.CardTemplate.TextField := 'host';
  TerminalServerLookup.CardTemplate.DetailField := 'connection';
  TerminalServerLookup.CardTemplate.IconField := 'icon';
  TerminalServerLookup.ListView.CardLayout := uclFullWidth;
  TerminalServerLookup.ListView.CardHeight := 72;
  TerminalServerLookup.ListView.CardMinWidth := 420;
  TerminalServerLookup.ListView.CardMaxWidth := 640;
  TerminalServerLookup.ListView.ContentPadding := 8;
  TerminalServerLookup.ListView.HorizontalGap := 8;
  TerminalServerLookup.ListView.VerticalGap := 8;

  TerminalServerLookup.Items.BeginUpdate;
  try
    TerminalServerLookup.Items.Clear;
    Item := TerminalServerLookup.Items.Add;
    Item.Title := 'Локальный терминал';
    Item.Text := 'Этот компьютер';
    Item.SetField('host', 'Этот компьютер');
    Item.SetField('connection', 'Локальная командная оболочка');
    Item.IconText := 'Term';
    Item.SetField('choice_kind', 0);
    Item.SetField('choice_index', -1);

    for I := 0 to High(FServers) do
    begin
      Server := FServers[I];
      Item := TerminalServerLookup.Items.Add;
      Item.Title := Server.DisplayName;
      Item.Text := Server.Host;
      Item.Detail := Server.Username + '@' + Server.Host;
      if Server.Port <> 22 then
        Item.Detail := Item.Detail + ':' + Server.Port.ToString;
      Item.Detail := Item.Detail + '  ·  Локальный';
      Item.SetField('host', Server.Host);
      Item.SetField('connection', Item.Detail);
      Item.IconText := 'Srv';
      Item.SetField('choice_kind', 1);
      Item.SetField('choice_index', I);
    end;

  finally
    TerminalServerLookup.Items.EndUpdate;
  end;

  if (FThemeManager <> nil) and
    FileExists(FThemeManager.SelectedUniThemeFile) then
    TerminalServerLookup.ListView.LoadThemeFromFile(
      FThemeManager.SelectedUniThemeFile);
  TerminalServerLookup.ThemeName := TerminalServerLookup.ListView.ThemeName;
  TerminalServerLookup.Parent := TargetHost.TabBarControl;
  TerminalServerLookup.SetBounds(TargetHost.AddButtonControl.Position.X,
    TargetHost.AddButtonControl.Position.Y,
    TargetHost.AddButtonControl.Width, TargetHost.AddButtonControl.Height);
  TerminalServerLookup.Visible := True;
  TerminalServerLookup.BringToFront;
  TerminalServerLookup.ClearSelection;
  TerminalServerLookup.OpenDropDown;
end;

procedure TNTizginMainForm.TerminalServerLookupItemSelected(Sender: TObject;
  const AItem: TUniListItem);
var
  ChoiceKind, ChoiceIndex: Integer;
  Server: TLocalServer;
  Pane, SourcePane: TNTizginTerminalPane;
  TabAdded: Boolean;
begin
  if (AItem = nil) or (FTerminalLookupTargetHost = nil) then Exit;
  ChoiceKind := AItem.FieldAsInteger('choice_kind', -1);
  ChoiceIndex := AItem.FieldAsInteger('choice_index', -1);
  Pane := nil;
  SourcePane := nil;
  if FTerminalLookupTargetHost.ActiveLeafContent is TNTizginTerminalPane then
    SourcePane := TNTizginTerminalPane(
      FTerminalLookupTargetHost.ActiveLeafContent);
  case ChoiceKind of
    0:
      Pane := FWorkspaceContentFactory.CreateLocalTerminal;
    1:
      if (ChoiceIndex >= 0) and (ChoiceIndex <= High(FServers)) then
      begin
        Server := FServers[ChoiceIndex];
        if SourcePane <> nil then
        begin
          Server.ThemeFile := SourcePane.Server.ThemeFile;
          Server.FontFamily := SourcePane.Server.FontFamily;
          Server.FontSize := SourcePane.Server.FontSize;
          Server.FontStyle := SourcePane.Server.FontStyle;
        end;
        Pane := FWorkspaceContentFactory.CreateTerminalForServer(Server);
      end;
  end;
  if Pane = nil then Exit;
  if (ChoiceKind = 0) and (SourcePane <> nil) then
  begin
    Pane.ApplyTheme(SourcePane.Server.ThemeFile);
    Pane.ApplyFontSettings(SourcePane.Server.FontFamily,
      SourcePane.Server.FontSize, SourcePane.Server.FontStyle);
  end;

  TabAdded := False;
  try
    FTerminalLookupTargetHost.AddTabWithContent(Pane.Caption, Pane);
    TabAdded := True;
    if ChoiceKind <> 0 then
      FWorkspaceContentFactory.Connect(Pane);
    if FTerminalLookupTargetHost = DockHost then
      ShowDocumentWorkspace;
    Pane.Activate;
    Pane.FocusTerminal;
  except
    if not TabAdded then
      FWorkspaceContentFactory.ReleaseContent(Pane);
    raise;
  end;
end;

procedure TNTizginMainForm.TerminalWindowKeyDown(Sender: TObject;
  var Key: Word; var KeyChar: WideChar; Shift: TShiftState);
var
  Command: TNTizginShortcutCommand;
  TerminalSafe: Boolean;
begin
  if TNTizginShortcutRegistry.IsModifierOnlyInput(Key, KeyChar) then
  begin
    Key := 0;
    KeyChar := #0;
    Exit;
  end;
  if (FShortcutRegistry = nil) or
    not FShortcutRegistry.Match(Key, KeyChar, Shift, Command,
      TerminalSafe) then Exit;
  if (Command = mscTerminalNew) and TerminalSafe and
    (Sender is TNTizginTerminalWindow) then
  begin
    DockHostAddRequested(TNTizginTerminalWindow(Sender).DockHost);
    Key := 0;
    KeyChar := #0;
  end;
end;

procedure TNTizginMainForm.DockHostTabDragMove(Sender: TObject;
  AIndex: Integer; const AScreenPoint: TPointF);
var
  SourceHost, TargetHost: TnbDockingPaneHost;
  TerminalWindow: TNTizginTerminalWindow;
  LocalPoint: TPointF;

  function ContainsPoint(AControl: TControl): Boolean;
  begin
    Result := False;
    if (AControl = nil) or not AControl.Visible then Exit;
    LocalPoint := AControl.ScreenToLocal(AScreenPoint);
    Result := (LocalPoint.X >= 0) and (LocalPoint.Y >= 0) and
      (LocalPoint.X <= AControl.Width) and
      (LocalPoint.Y <= AControl.Height);
  end;

begin
  if not (Sender is TnbDockingPaneHost) then Exit;
  SourceHost := TnbDockingPaneHost(Sender);
  TargetHost := nil;

  if DockHost <> SourceHost then
    DockHost.CancelExternalTabDrag;
  if FTerminalWindows <> nil then
    for TerminalWindow in FTerminalWindows do
      if TerminalWindow.DockHost <> SourceHost then
        TerminalWindow.DockHost.CancelExternalTabDrag;

  if (DockHost <> SourceHost) and
    (ContainsPoint(DockHost) or ContainsPoint(TabsHostLayout)) then
    TargetHost := DockHost
  else if FTerminalWindows <> nil then
    for TerminalWindow in FTerminalWindows do
      if (TerminalWindow.DockHost <> SourceHost) and
        (ContainsPoint(TerminalWindow.DockHost) or
         ContainsPoint(TerminalWindow.TabsHostLayout)) then
      begin
        TargetHost := TerminalWindow.DockHost;
        Break;
      end;

  if TargetHost <> nil then
    TargetHost.UpdateExternalTabDrag(AScreenPoint);
end;

procedure TNTizginMainForm.DockHostTabDragEnd(Sender: TObject;
  AIndex: Integer; const AScreenPoint: TPointF; var AHandled: Boolean);
var
  SourceHost, TargetHost: TnbDockingPaneHost;
  TerminalWindow, SourceWindow: TNTizginTerminalWindow;
  LocalPoint: TPointF;
  Node: TPaneNode;
  ActiveLeaf: TPaneLeaf;
  Caption: string;
  DropOnTabBar, Docked: Boolean;

  function ContainsPoint(AHost: TnbDockingPaneHost): Boolean;
  begin
    Result := False;
    if (AHost = nil) or not AHost.Visible then Exit;
    LocalPoint := AHost.ScreenToLocal(AScreenPoint);
    Result := (LocalPoint.X >= 0) and (LocalPoint.Y >= 0) and
      (LocalPoint.X <= AHost.Width) and (LocalPoint.Y <= AHost.Height);
  end;

  function ContainsControlPoint(AControl: TControl): Boolean;
  begin
    Result := False;
    if (AControl = nil) or not AControl.Visible then Exit;
    LocalPoint := AControl.ScreenToLocal(AScreenPoint);
    Result := (LocalPoint.X >= 0) and (LocalPoint.Y >= 0) and
      (LocalPoint.X <= AControl.Width) and (LocalPoint.Y <= AControl.Height);
  end;

begin
  AHandled := False;
  if not (Sender is TnbDockingPaneHost) then Exit;
  SourceHost := TnbDockingPaneHost(Sender);
  TargetHost := nil;

  if (DockHost <> SourceHost) and
    (ContainsPoint(DockHost) or ContainsControlPoint(TabsHostLayout)) then
    TargetHost := DockHost
  else if FTerminalWindows <> nil then
    for TerminalWindow in FTerminalWindows do
      if (TerminalWindow.DockHost <> SourceHost) and
        (ContainsPoint(TerminalWindow.DockHost) or
         ContainsControlPoint(TerminalWindow.TabsHostLayout)) then
      begin
        TargetHost := TerminalWindow.DockHost;
        Break;
      end;
  if DockHost <> SourceHost then
    DockHost.CancelExternalTabDrag;
  if FTerminalWindows <> nil then
    for TerminalWindow in FTerminalWindows do
      if TerminalWindow.DockHost <> SourceHost then
        TerminalWindow.DockHost.CancelExternalTabDrag;
  if TargetHost = nil then Exit;

  DropOnTabBar := TargetHost.IsScreenPointOverTabBar(AScreenPoint);

  Node := SourceHost.TakeTabTree(AIndex, Caption, ActiveLeaf);
  if Node = nil then Exit;
  AHandled := True;
  Docked := False;
  try
    if DropOnTabBar then
    begin
      TargetHost.AddTabWithTree(Caption, Node, ActiveLeaf);
      Docked := True;
    end
    else
      Docked := TargetHost.DockTreeAtScreenPoint(AScreenPoint, Node,
        ActiveLeaf);
    if not Docked then
    begin
      SourceHost.AddTabWithTree(Caption, Node, ActiveLeaf);
      Exit;
    end;
  except
    if not Docked then
      SourceHost.AddTabWithTree(Caption, Node, ActiveLeaf);
    raise;
  end;
  if TargetHost = DockHost then
    ShowDocumentWorkspace;
  if TargetHost.ActiveLeafContent is TNTizginTerminalPane then
    TNTizginTerminalPane(TargetHost.ActiveLeafContent).FocusTerminal;

  SourceWindow := nil;
  if FTerminalWindows <> nil then
    for TerminalWindow in FTerminalWindows do
      if TerminalWindow.DockHost = SourceHost then
      begin
        SourceWindow := TerminalWindow;
        Break;
      end;
  if (SourceWindow <> nil) and (SourceHost.TabCount = 0) then
    TThread.ForceQueue(nil,
      procedure
      begin
        if not (csDestroying in SourceWindow.ComponentState) then
          SourceWindow.Close;
      end)
  else if (SourceHost = DockHost) and (SourceHost.TabCount = 0) then
    ShowDefaultServicePane;
end;

function TNTizginMainForm.CreateTerminalWindow: TNTizginTerminalWindow;
begin
  Result := TNTizginTerminalWindow.Create(Self);
  try
    Result.Initialize(DockHost, AppStyleBook, DockHostTabDragMove,
      DockHostTabDragEnd, DockHostAddRequested, TerminalWindowKeyDown);
    Result.FreeNotification(Self);
    FTerminalWindows.Add(Result);
    Result.ApplyColors(FAppThemeColors.Background, FAppThemeColors.Surface,
      FAppThemeColors.Text, FAppThemeColors.Accent);
  except
    Result.Free;
    raise;
  end;
end;

function TNTizginMainForm.CreateWorkspaceWindowHost(Sender: TObject;
  const ABounds: TRectF; AMaximized: Boolean): TnbDockingPaneHost;
var
  TerminalWindow: TNTizginTerminalWindow;
begin
  TerminalWindow := CreateTerminalWindow;
  TerminalWindow.Position := TFormPosition.Designed;
  TerminalWindow.SetBounds(Round(ABounds.Left), Round(ABounds.Top),
    Round(ABounds.Width), Round(ABounds.Height));
  if AMaximized then
    TerminalWindow.WindowState := TWindowState.wsMaximized;
  TerminalWindow.Show;
  Result := TerminalWindow.DockHost;
end;

procedure TNTizginMainForm.SaveWorkspaceState;
var
  Hosts: TArray<TnbDockingPaneHost>;
  TerminalWindow: TNTizginTerminalWindow;
  Count: Integer;
begin
  if FWorkspaceShutdownSaved or (FWorkspaceSerializer = nil) then Exit;
  if FTerminalWindows = nil then
  begin
    FWorkspaceSerializer.Save;
    FWorkspaceShutdownSaved := True;
    Exit;
  end;
  SetLength(Hosts, FTerminalWindows.Count);
  Count := 0;
  for TerminalWindow in FTerminalWindows do
    if (TerminalWindow <> nil) and
      not (csDestroying in TerminalWindow.ComponentState) and
      (TerminalWindow.DockHost.TabCount > 0) then
    begin
      Hosts[Count] := TerminalWindow.DockHost;
      Inc(Count);
    end;
  SetLength(Hosts, Count);
  FWorkspaceSerializer.Save(Hosts);
  FWorkspaceShutdownSaved := True;
end;

procedure TNTizginMainForm.TerminalTabNewWindowExecute(Sender: TObject);
var
  TerminalWindow: TNTizginTerminalWindow;
  Node: TPaneNode;
  ActiveLeaf: TPaneLeaf;
  Caption: string;
  AddedToWindow: Boolean;
begin
  if DockHost.ActiveTabIndex < 0 then Exit;
  Node := DockHost.TakeTabTree(DockHost.ActiveTabIndex, Caption, ActiveLeaf);
  if Node = nil then Exit;

  TerminalWindow := nil;
  AddedToWindow := False;
  try
    TerminalWindow := CreateTerminalWindow;
    TerminalWindow.DockHost.AddTabWithTree(Caption, Node, ActiveLeaf);
    AddedToWindow := True;
    TerminalWindow.Show;
  except
    if not AddedToWindow then
      DockHost.AddTabWithTree(Caption, Node, ActiveLeaf);
    TerminalWindow.Free;
    raise;
  end;
  if DockHost.TabCount = 0 then
    ShowDefaultServicePane;
end;

procedure TNTizginMainForm.TerminalTabNewWindowUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := (not ServicePages.Visible) and
    (DockHost.ActiveTabIndex >= 0) and
    (DockHost.ActiveLeafContent is TNTizginTerminalPane);
end;

procedure TNTizginMainForm.DuplicateTerminalTabExecute(Sender: TObject);
var
  SourcePane: TNTizginTerminalPane;
  NewPane: TNTizginTerminalPane;
  TabAdded: Boolean;
begin
  if not (DockHost.ActiveLeafContent is TNTizginTerminalPane) then Exit;
  SourcePane := TNTizginTerminalPane(DockHost.ActiveLeafContent);
  if SourcePane.IsLocalTerminal then
    NewPane := FWorkspaceContentFactory.CreateLocalTerminal
  else
    NewPane := FWorkspaceContentFactory.CreateTerminalForServer(SourcePane.Server);
  if NewPane = nil then Exit;
  TabAdded := False;
  try
    DockHost.AddTabWithContent(NewPane.Caption, NewPane);
    TabAdded := True;
    ShowDocumentWorkspace;
    FWorkspaceContentFactory.Connect(NewPane);
    NewPane.Activate;
    NewPane.FocusTerminal;
  except
    if not TabAdded then
      FWorkspaceContentFactory.ReleaseContent(NewPane);
    raise;
  end;
end;

procedure TNTizginMainForm.DuplicateTerminalTabUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := (FWorkspaceContentFactory <> nil) and
    (not ServicePages.Visible) and
    (DockHost.ActiveLeafContent is TNTizginTerminalPane);
end;

procedure TNTizginMainForm.DuplicateTerminalNewWindowExecute(Sender: TObject);
var
  SourcePane, NewPane: TNTizginTerminalPane;
  TerminalWindow: TNTizginTerminalWindow;
begin
  if not (DockHost.ActiveLeafContent is TNTizginTerminalPane) then Exit;
  SourcePane := TNTizginTerminalPane(DockHost.ActiveLeafContent);
  if SourcePane.IsLocalTerminal then
    NewPane := FWorkspaceContentFactory.CreateLocalTerminal
  else
    NewPane := FWorkspaceContentFactory.CreateTerminalForServer(
      SourcePane.Server);
  if NewPane = nil then Exit;

  TerminalWindow := nil;
  try
    if SourcePane.IsLocalTerminal then
    begin
      NewPane.ApplyTheme(SourcePane.Server.ThemeFile);
      NewPane.ApplyFontSettings(SourcePane.Server.FontFamily,
        SourcePane.Server.FontSize, SourcePane.Server.FontStyle);
    end;
    TerminalWindow := CreateTerminalWindow;
    TerminalWindow.DockHost.AddTabWithContent(NewPane.Caption, NewPane);
    TerminalWindow.Show;
    FWorkspaceContentFactory.Connect(NewPane);
    NewPane.Activate;
    NewPane.FocusTerminal;
  except
    TerminalWindow.Free;
    FWorkspaceContentFactory.ReleaseContent(NewPane);
    raise;
  end;
end;

procedure TNTizginMainForm.DuplicateTerminalNewWindowUpdate(Sender: TObject);
begin
  DuplicateTerminalTabUpdate(Sender);
end;

procedure TNTizginMainForm.DockHostTabInvoked(Sender: TObject;
  AIndex: Integer);
begin
  if AIndex >= 0 then
    ShowDocumentWorkspace;
end;

procedure TNTizginMainForm.DockHostTabClosed(Sender: TObject;
  AIndex: Integer);
begin
  if DockHost.TabCount = 1 then
    ShowDefaultServicePane;
end;

procedure TNTizginMainForm.MainFormClose(Sender: TObject;
  var Action: TCloseAction);
begin
  SaveWorkspaceState;
end;

procedure TNTizginMainForm.NavToggleButtonClick(Sender: TObject);
begin
  FNavigationExpanded := not FNavigationExpanded;
  ApplyNavigationState;
end;

procedure TNTizginMainForm.ShowDocumentWorkspace;
begin
  ServicePages.Visible := False;
  ServicePaneHost.Visible := False;
  ServicePaneHost.SendToBack;
  DocumentWorkspace.Visible := True;
  DockHost.SetWorkspaceContentVisible(True);
  DocumentWorkspace.BringToFront;
end;

procedure TNTizginMainForm.ShowServicePane(const ATab: TTabItem);
begin
  if ATab = nil then Exit;

  ServicePages.ActiveTab := ATab;

  if FTerminalThemeCoordinator <> nil then
    FTerminalThemeCoordinator.DeactivateContext;

  ActOpenServers.Checked := ATab = ServersTab;
  ActOpenKeys.Checked := ATab = KeysTab;
  ActOpenScripts.Checked := ATab = ScriptsTab;
  ActOpenSFTP.Checked := ATab = SftpTab;
  ActOpenSettings.Checked := ATab = SettingsTab;
  ActOpenAbout.Checked := ATab = AboutTab;

  DocumentWorkspace.Visible := True;
  DockHost.SetWorkspaceContentVisible(False);
  DocumentWorkspace.BringToFront;
  ServicePaneHost.Visible := True;
  ServicePages.Visible := True;
  ServicePaneHost.BringToFront;
  ATab.SetFocus;
end;

procedure TNTizginMainForm.ShowDefaultServicePane;
begin
  ShowServicePane(ServersTab);
end;

procedure TNTizginMainForm.UpdateAboutPane;
var
  State: TNTizginUpdateSnapshot;
begin
  State := TNTizginUpdateMonitor.Snapshot;
  AboutCurrentVersionValueLabel.Text := NTIZGIN_APP_VERSION;
  if State.RemoteVersion <> '' then
    AboutRemoteVersionValueLabel.Text := State.RemoteVersion
  else
    AboutRemoteVersionValueLabel.Text := '-';
  AboutReleaseSummaryLabel.Text := State.Summary;
  AboutReleaseSummaryLabel.Visible := State.Summary <> '';

  case State.Status of
    nusIdle:
      AboutUpdateStatusLabel.Text := 'Проверка ещё не выполнялась.';
    nusChecking:
      AboutUpdateStatusLabel.Text := 'Проверяем обновления...';
    nusUpToDate:
      AboutUpdateStatusLabel.Text := 'Установлена актуальная версия.';
    nusUpdateAvailable:
      if State.ArtifactPresent then
        AboutUpdateStatusLabel.Text := 'Доступно обновление.'
      else
        AboutUpdateStatusLabel.Text :=
          'Доступна новая версия, пакет ещё не опубликован.';
    nusDownloading:
      AboutUpdateStatusLabel.Text := 'Скачиваем и проверяем обновление...';
    nusInstalling:
      AboutUpdateStatusLabel.Text :=
        'Обновление подготовлено. nTizgin будет перезапущен.';
    nusFailed:
      if State.ErrorText <> '' then
        AboutUpdateStatusLabel.Text := 'Ошибка обновления: ' + State.ErrorText
      else
        AboutUpdateStatusLabel.Text :=
          'Не удалось проверить обновления. Работа приложения не затронута.';
    nusDisabled:
      AboutUpdateStatusLabel.Text := 'Проверка обновлений отключена.';
  end;
  AboutInstallButton.Visible := (State.Status = nusUpdateAvailable) and
    State.ArtifactPresent;
  ActInstallUpdate.Enabled := AboutInstallButton.Visible;
  AboutRefreshTimer.Enabled := State.Status in
    [nusChecking, nusDownloading, nusInstalling];
end;
procedure TNTizginMainForm.OpenTerminalForServer(AServerId: Integer);
var
  Pane: TNTizginTerminalPane;
  TabAdded: Boolean;
begin
  Pane := FWorkspaceContentFactory.CreateTerminal(AServerId);
  if Pane = nil then
    raise Exception.CreateFmt('Сервер #%d не найден.', [AServerId]);
  TabAdded := False;
  try
    DockHost.AddTabWithContent(Pane.Caption, Pane);
    TabAdded := True;
    ShowDocumentWorkspace;
    FWorkspaceContentFactory.Connect(Pane);
    Pane.Activate;
    Pane.FocusTerminal;
    FUserNavigation.RecordServerOpened('local', AServerId);
  except
    if not TabAdded then
      FWorkspaceContentFactory.ReleaseContent(Pane);
    raise;
  end;
end;

procedure TNTizginMainForm.OpenLocalTerminal;
var
  Pane: TNTizginTerminalPane;
  TabAdded: Boolean;
begin
  Pane := FWorkspaceContentFactory.CreateLocalTerminal;
  if Pane = nil then Exit;
  TabAdded := False;
  try
    DockHost.AddTabWithContent(Pane.Caption, Pane);
    TabAdded := True;
    ShowDocumentWorkspace;
    Pane.Activate;
    Pane.FocusTerminal;
  except
    if not TabAdded then
      FWorkspaceContentFactory.ReleaseContent(Pane);
    raise;
  end;
end;

function TryNormalizePastedIPSearch(const AValue: string; out ASearch: string;
  out APort: Integer): Boolean;
var
  Value, HostPart, PortPart: string;
  Parts: TArray<string>;
  I, N, ColonPos: Integer;
  Ch: Char;
begin
  Result := False;
  ASearch := '';
  APort := 0;
  Value := Trim(AValue);
  if Value = '' then
    Exit;

  ColonPos := Pos(':', Value);
  if ColonPos > 0 then
  begin
    HostPart := Copy(Value, 1, ColonPos - 1);
    PortPart := Copy(Value, ColonPos + 1, MaxInt);
    if (HostPart = '') or (PortPart = '') or (Pos(':', PortPart) > 0) or
      not TryStrToInt(PortPart, APort) or (APort < 1) or (APort > 65535) then
      Exit;
  end
  else
    HostPart := Value;

  if HostPart.StartsWith('.') or HostPart.EndsWith('.') then
    Exit;
  for Ch in HostPart do
    if not CharInSet(Ch, ['0'..'9', '.']) then
      Exit;

  Parts := HostPart.Split(['.']);
  if not (Length(Parts) in [3, 4]) then
    Exit;
  for I := 0 to High(Parts) do
  begin
    if (Parts[I] = '') or not TryStrToInt(Parts[I], N) or
      (N < 0) or (N > 255) then
      Exit;
  end;

  ASearch := HostPart;
  if APort > 0 then
    ASearch := ASearch + ':' + APort.ToString;
  Result := True;
end;

function ServerHostMatchesExactIP(const AServer: TLocalServer;
  const AExactIP: string): Boolean;
var
  Host: string;
  Port: Integer;
begin
  if AExactIP = '' then
    Exit(False);
  if not TryNormalizePastedIPSearch(AExactIP, Host, Port) then
    Exit(False);
  Result := SameText(Trim(AServer.Host), Host) and
    ((Port = 0) or (AServer.Port = Port));
end;

procedure TNTizginMainForm.UpdatePastedIPSearchMode(AEdit: TComboEdit;
  var AExactIP: string; var APastePending: Boolean);
var
  Text, ClipboardText, Normalized: string;
  Port: Integer;
  IsPaste: Boolean;
begin
  Text := Trim(AEdit.Text);
  if Text = '' then
  begin
    AExactIP := '';
    APastePending := False;
    Exit;
  end;

  if (AExactIP <> '') and not SameText(Text, AExactIP) then
    AExactIP := '';

  IsPaste := APastePending;
  APastePending := False;
  if TTerminalClipboard.ReadText(ClipboardText) then
  begin
    ClipboardText := Trim(ClipboardText);
    if ClipboardText <> '' then
      IsPaste := IsPaste or SameText(Text, ClipboardText);
  end;

  if IsPaste and TryNormalizePastedIPSearch(Text, Normalized, Port) then
    AExactIP := Normalized;
end;

procedure TNTizginMainForm.UpdateSearchSuggestions(AEdit: TComboEdit;
  const AHistory: TArray<string>);
var
  Value, Query, CurrentText: string;
  CurrentSelStart, CurrentSelLength: Integer;
begin
  if FSearchHistoryUpdating then
    Exit;
  CurrentText := AEdit.Text;
  CurrentSelStart := AEdit.SelStart;
  CurrentSelLength := AEdit.SelLength;
  Query := LowerCase(Trim(CurrentText));
  FSearchHistoryUpdating := True;
  try
    if AEdit.DroppedDown then
      AEdit.CloseDropDown;
    AEdit.ItemIndex := -1;
    AEdit.Items.BeginUpdate;
    try
      AEdit.Items.Clear;
      for Value in AHistory do
        if (Query = '') or LowerCase(Value).Contains(Query) then
          AEdit.Items.Add(Value);
    finally
      AEdit.Items.EndUpdate;
    end;
    AEdit.Text := CurrentText;
    AEdit.SelStart := CurrentSelStart;
    AEdit.SelLength := CurrentSelLength;
    if (Query <> '') and (AEdit.Items.Count > 0) then
    begin
      if not AEdit.DroppedDown then
        AEdit.DropDown;
    end
    else if AEdit.DroppedDown then
      AEdit.CloseDropDown;
  finally
    FSearchHistoryUpdating := False;
  end;
end;

procedure TNTizginMainForm.SearchEditMouseUp(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Single);
const
  TripleClickInterval = 500;
var
  Edit: TComboEdit;
  Tick: UInt64;
begin
  if (Button <> TMouseButton.mbLeft) or not (Sender is TComboEdit) then
    Exit;

  Edit := TComboEdit(Sender);
  Tick := TThread.GetTickCount64;
  if ssDouble in Shift then
  begin
    FSearchDoubleClickEdit := Edit;
    FSearchDoubleClickTick := Tick;
  end
  else if (FSearchDoubleClickEdit = Edit) and
    (Tick - FSearchDoubleClickTick <= TripleClickInterval) then
  begin
    Edit.SelectAll;
    FSearchDoubleClickEdit := nil;
    FSearchDoubleClickTick := 0;
  end
  else
  begin
    FSearchDoubleClickEdit := nil;
    FSearchDoubleClickTick := 0;
  end;
end;

procedure TNTizginMainForm.RefreshSearchHistories;
begin
  FLocalSearchHistory := FUserNavigation.LoadSearchHistory('local');
  UpdateSearchSuggestions(SearchEdit, FLocalSearchHistory);
end;
procedure TNTizginMainForm.StoreSearch(AEdit: TComboEdit;
  const AContext: string);
begin
  if Trim(AEdit.Text) = '' then Exit;
  FUserNavigation.AddSearch(AContext, AEdit.Text);
  RefreshSearchHistories;
end;

procedure TNTizginMainForm.ServerSearchHistoryExecute(Sender: TObject);
begin
  SearchEdit.SetFocus;
  SearchEdit.DropDown;
end;

function TNTizginMainForm.NavigateSearchHistory(AEdit: TComboEdit;
  var Key: Word; var KeyChar: WideChar): Boolean;
var
  NewIndex: Integer;
begin
  Result := Key in [vkUp, vkDown];
  if not Result then Exit;
  if AEdit.Items.Count = 0 then Exit(True);
  if not AEdit.DroppedDown then AEdit.DropDown;
  NewIndex := AEdit.ItemIndex;
  if Key = vkDown then
  begin
    if NewIndex < AEdit.Items.Count - 1 then Inc(NewIndex);
  end
  else
  begin
    if NewIndex < 0 then NewIndex := AEdit.Items.Count
    else if NewIndex > 0 then Dec(NewIndex);
  end;
  FSearchHistoryUpdating := True;
  try
    AEdit.ItemIndex := NewIndex;
  finally
    FSearchHistoryUpdating := False;
  end;
  Key := 0;
  KeyChar := #0;
end;
procedure TNTizginMainForm.SearchEditKeyDown(Sender: TObject; var Key: Word;
  var KeyChar: WideChar; Shift: TShiftState);
begin
  if NavigateSearchHistory(SearchEdit, Key, KeyChar) then Exit;
  if ((ssCtrl in Shift) and (Key = vkV)) or
    ((ssShift in Shift) and (Key = vkInsert)) then
    FLocalSearchPastePending := True;
  if Key = vkReturn then
  begin
    SearchEditChangeTracking(SearchEdit);
    StoreSearch(SearchEdit, 'local');
    Key := 0;
    KeyChar := #0;
  end;
end;

procedure TNTizginMainForm.SearchRefreshTimerTimer(Sender: TObject);
begin
  FSearchRefreshTimer.Enabled := False;
  if FLocalSearchRefreshPending then
  begin
    FLocalSearchRefreshPending := False;
    UpdateSearchSuggestions(SearchEdit, FLocalSearchHistory);
    ApplyServerFilterAndSort;
    RefreshServerList;
  end;
end;

procedure TNTizginMainForm.SetDockEditorVisible(AHost: TnbDockingPaneHost;
  AAnchor, AEditor: TnbDockingPaneContent; AVisible: Boolean);
begin
  if (AHost = nil) or (AAnchor = nil) or (AEditor = nil) then
    Exit;

  if AVisible then
  begin
    AEditor.Visible := True;
    if AEditor.Parent = nil then
    begin
      AHost.ActivateContent(AAnchor);
      if AHost.ActiveLeafContent = AAnchor then
        AHost.SplitActive(sdRight, AEditor);
    end;
  end
  else
  begin
    if AEditor.Parent <> nil then
    begin
      AHost.ActivateContent(AEditor);
      if AHost.ActiveLeafContent = AEditor then
        AHost.TakeActiveContent;
    end;
    AEditor.Visible := False;
  end;
end;

procedure TNTizginMainForm.RefreshScriptServers;
var
  LocalServers, AllServers: TLocalServerArray;
  I: Integer;
begin
  if (FScriptsFrame = nil) or (FRepository = nil) then
    Exit;
  LocalServers := FRepository.LoadServers(-1);
  SetLength(AllServers, Length(LocalServers));
  for I := 0 to High(LocalServers) do
    AllServers[I] := LocalServers[I];
  FScriptsFrame.SetServers(AllServers);
end;

function TNTizginMainForm.ResolveScriptServer(Sender: TObject;
  AServerId: Integer; out AServer: TLocalServer): Boolean;
begin
  AServer := Default(TLocalServer);
  try
    AServer := FRepository.LoadServer(AServerId);
    Result := AServer.Id <> 0;
  except
    Result := False;
  end;
end;

function TNTizginMainForm.ResolveWorkspaceServer(Sender: TObject;
  AServerId: Integer; out AServer: TLocalServer): Boolean;
begin
  Result := False;
  AServer := Default(TLocalServer);
end;

procedure TNTizginMainForm.ApplyServersThemeFromFile(const AFileName: string);
begin
  if (AFileName = '') or not FileExists(AFileName) then
    Exit;
  GroupsList.LoadThemeFromFile(AFileName);
  ServerList.LoadThemeFromFile(AFileName);
  KeyList.LoadThemeFromFile(AFileName);
  if FScriptsFrame <> nil then
    FScriptsFrame.LoadThemeFromFile(AFileName);
  if FShortcutSettingsPane <> nil then
    FShortcutSettingsPane.LoadThemeFromFile(AFileName);
  GroupsList.Repaint;
  ServerList.Repaint;
  KeyList.Repaint;
end;
procedure TNTizginMainForm.AddChildGroupButtonClick(Sender: TObject);
var
  Group: TLocalServerGroup;
  Name: string;
begin
  EnsureRepository;
  if FSelectedGroupId <= 0 then
  begin
    ShowMessage('Сначала выберите родительскую группу.');
    Exit;
  end;
  Name := '';
  if not PromptGroupName('Новая дочерняя группа', Name) then
    Exit;
  Group := Default(TLocalServerGroup);
  Group.ParentId := FSelectedGroupId;
  Group.Name := Name;
  FRepository.SaveGroup(Group);
  LoadGroups;
end;

procedure TNTizginMainForm.ToggleGroupsActionExecute(Sender: TObject);
begin
  ServerGroupsDockPanel.Visible := TAction(Sender).Checked;
end;

procedure TNTizginMainForm.AddGroupButtonClick(Sender: TObject);
var
  Group: TLocalServerGroup;
  Name: string;
begin
  EnsureRepository;
  Name := '';
  if not PromptGroupName('Новая группа', Name) then
    Exit;
  Group := Default(TLocalServerGroup);
  Group.Name := Name;
  FRepository.SaveGroup(Group);
  LoadGroups;
end;

procedure TNTizginMainForm.AddServerButtonClick(Sender: TObject);
begin
  FPendingCreateServer := Default(TLocalServer);
  FPendingCreateServer.GroupId := FSelectedGroupId;
  FPendingCreateServer.Port := 22;
  FPendingCreateServer.AuthType := satPassword;
  FPendingCreateServer.FontFamily := 'Source Code Pro';
  FPendingCreateServer.FontSize := 13;
  FPendingCreateServer.FontStyle := tfsRegular;
  LoadServerToEditor(FPendingCreateServer);
  SetEditorMode(semCreate);
end;

procedure TNTizginMainForm.ApplyServerFilterAndSort;
var
  Filter: string;
  Items: TList<TLocalServer>;
  Server: TLocalServer;
  Ids: TArray<Integer>;
  IdSet, Rank: TDictionary<Integer, Integer>;
  I: Integer;

  function MatchServer(const AServer: TLocalServer): Boolean;
  begin
    Result := ((IdSet = nil) or IdSet.ContainsKey(AServer.Id)) and
      ((Filter = '') or
       ((FLocalSearchExactIP <> '') and
        ServerHostMatchesExactIP(AServer, FLocalSearchExactIP)) or
       ((FLocalSearchExactIP = '') and
        (ContainsText(AServer.DisplayName, Filter) or
         ContainsText(AServer.Host, Filter) or
         ContainsText(AServer.Username, Filter) or
         ContainsText(AServer.Notes, Filter))));
  end;
begin
  Filter := Trim(SearchEdit.Text);
  IdSet := nil;
  Rank := nil;
  if FSelectedGroupId = NAV_GROUP_FAVORITES then
    Ids := FUserNavigation.LoadFavoriteIds('local')
  else if FSelectedGroupId = NAV_GROUP_RECENT then
    Ids := FUserNavigation.LoadRecentIds('local', 20)
  else
    Ids := nil;
  if ((FSelectedGroupId = NAV_GROUP_FAVORITES) or
    (FSelectedGroupId = NAV_GROUP_RECENT)) then
  begin
    IdSet := TDictionary<Integer, Integer>.Create;
    Rank := TDictionary<Integer, Integer>.Create;
    for I := 0 to High(Ids) do
    begin
      IdSet.AddOrSetValue(Ids[I], I);
      Rank.AddOrSetValue(Ids[I], I);
    end;
  end;
  Items := TList<TLocalServer>.Create;
  try
    for Server in FServers do
      if MatchServer(Server) then
        Items.Add(Server);
    Items.Sort(TComparer<TLocalServer>.Construct(
      function(const Left, Right: TLocalServer): Integer
      var
        LeftRank, RightRank: Integer;
      begin
        if FSelectedGroupId = NAV_GROUP_RECENT then
        begin
          Rank.TryGetValue(Left.Id, LeftRank);
          Rank.TryGetValue(Right.Id, RightRank);
          Exit(LeftRank - RightRank);
        end;
        Result := CompareText(Left.DisplayName, Right.DisplayName);
        if FServerSortDescending then Result := -Result;
      end));
    FFilteredServers := Items.ToArray;
  finally
    Items.Free;
    Rank.Free;
    IdSet.Free;
  end;
end;

procedure TNTizginMainForm.AuthTypeComboChange(Sender: TObject);
begin
  UpdateAuthControls;
end;

procedure TNTizginMainForm.CancelButtonClick(Sender: TObject);
begin
  FPendingCreateServer := Default(TLocalServer);
  if FSelectedServerId <> 0 then
    LoadServerToEditor(FRepository.LoadServer(FSelectedServerId))
  else
    ClearEditor;
  SetEditorMode(semNone);
end;

procedure TNTizginMainForm.ClearEditor;
begin
  NameEdit.Text := '';
  HostEdit.Text := '';
  PortEdit.Text := '22';
  UsernameEdit.Text := '';
  GroupCombo.ItemIndex := 0;
  AuthTypeCombo.ItemIndex := 0;
  PasswordEdit.Text := '';
  NotesMemo.Text := '';
  ServerKeyCombo.ItemIndex := -1;
  UpdateAuthControls;
  UpdateCommandState;
end;

procedure TNTizginMainForm.DeleteGroupButtonClick(Sender: TObject);
begin
  EnsureRepository;
  if FSelectedGroupId <= 0 then
  begin
    ShowMessage('Выберите группу для удаления.');
    Exit;
  end;
  if TDialogServiceSync.MessageDialog('Удалить группу? Серверы и дочерние группы будут перенесены к родителю.',
    TMsgDlgType.mtConfirmation, [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], TMsgDlgBtn.mbNo, 0) <> mrYes then
    Exit;
  FRepository.DeleteGroup(FSelectedGroupId);
  FSelectedGroupId := 0;
  LoadGroups;
  LoadServers;
end;

procedure TNTizginMainForm.DeleteServerButtonClick(Sender: TObject);
begin
  EnsureRepository;
  if FSelectedServerId = 0 then
  begin
    ShowMessage('Выберите сервер для удаления.');
    Exit;
  end;
  if TDialogServiceSync.MessageDialog('Удалить выбранный сервер?', TMsgDlgType.mtConfirmation,
    [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], TMsgDlgBtn.mbNo, 0) <> mrYes then
    Exit;
  FRepository.DeleteServer(FSelectedServerId);
  FSelectedServerId := 0;
  ClearEditor;
  LoadServers;
end;

function TNTizginMainForm.DuplicateServerName(
  const ASourceName: string): string;
var
  Candidate: string;
  Existing: TLocalServer;
  Number: Integer;
  Used: Boolean;
begin
  Number := 1;
  repeat
    if Number = 1 then
      Candidate := ASourceName + ' (копия)'
    else
      Candidate := Format('%s (копия %d)', [ASourceName, Number]);
    Used := False;
    for Existing in FRepository.LoadServers(-1) do
      if SameText(Trim(Existing.Name), Trim(Candidate)) then
      begin
        Used := True;
        Break;
      end;
    Inc(Number);
  until not Used;
  Result := Candidate;
end;

procedure TNTizginMainForm.DuplicateServerExecute(Sender: TObject);
begin
  EnsureRepository;
  if FSelectedServerId = 0 then
    Exit;
  FPendingCreateServer := FRepository.LoadServer(FSelectedServerId);
  FPendingCreateServer.Id := 0;
  FPendingCreateServer.LastConnected := 0;
  FPendingCreateServer.Name := DuplicateServerName(
    FPendingCreateServer.DisplayName);
  LoadServerToEditor(FPendingCreateServer);
  SetEditorMode(semCreate);
end;

procedure TNTizginMainForm.EditServerButtonClick(Sender: TObject);
begin
  EnsureRepository;
  if FSelectedServerId = 0 then
  begin
    ShowMessage('Выберите сервер для редактирования.');
    Exit;
  end;
  LoadServerToEditor(FRepository.LoadServer(FSelectedServerId));
  SetEditorMode(semEdit);
end;

procedure TNTizginMainForm.EnsureRepository;
begin
  if FRepository = nil then
    raise ENTizginServersError.Create('Раздел серверов не инициализирован.');
end;

function TNTizginMainForm.CurrentGroupId: Integer;
begin
  Result := 0;
  if (GroupCombo.ItemIndex > 0) and (GroupCombo.ItemIndex - 1 <= High(FGroups)) then
    Result := FGroups[GroupCombo.ItemIndex - 1].Id;
end;


procedure TNTizginMainForm.GroupsListItemClick(Sender: TObject; const AItemIndex: Integer);
var
  GroupId: Integer;
begin
  if (AItemIndex < 0) or (AItemIndex >= GroupsList.Items.Count) then
    Exit;
  if SameText(GroupsList.Items[AItemIndex].ID, 'favorites') then
    FSelectedGroupId := NAV_GROUP_FAVORITES
  else if SameText(GroupsList.Items[AItemIndex].ID, 'recent') then
    FSelectedGroupId := NAV_GROUP_RECENT
  else if SameText(GroupsList.Items[AItemIndex].ID, 'all') then
    FSelectedGroupId := 0
  else if TryStrToInt(GroupsList.Items[AItemIndex].ID, GroupId) then
    FSelectedGroupId := GroupId
  else
    Exit;
  FSelectedServerId := 0;
  ClearEditor;
  LoadServers;
  UpdateCommandState;
end;

procedure TNTizginMainForm.InitializeServersPane;
begin
  GroupsList.Actions.Clear;
  GroupsList.Columns.Clear;
  with GroupsList.Columns.Add do
  begin
    FieldName := 'title';
    Caption := 'Название';
    WidthMode := ucwmFill;
    MinWidth := 100;
  end;

  ServerList.Actions.Clear;
  with ServerList.Actions.Add do
  begin
    Name := 'favorite-add';
    Caption := 'Добавить в избранное';
    Icon := uviStar;
    Width := 30;
    VisibleField := 'not_favorite';
    Action := ActServerFavorite;
  end;
  with ServerList.Actions.Add do
  begin
    Name := 'favorite-remove';
    Caption := 'Убрать из избранного';
    Icon := uviStarFilled;
    Width := 30;
    VisibleField := 'is_favorite';
    Visibility := ucavAlways;
    Action := ActServerFavorite;
  end;
  with ServerList.Actions.Add do
  begin
    Name := 'edit';
    Caption := 'Изменить';
    Icon := uviEdit;
    Width := 30;
    Action := ActServerEdit;
  end;
  with ServerList.Actions.Add do
  begin
    Name := 'delete';
    Caption := 'Удалить';
    Icon := uviDelete;
    Width := 30;
    Action := ActServerDelete;
  end;

  FRepository.Free;
  FRepository := TLocalServersRepository.Create(FDatabase);
  FSelectedGroupId := 0;
  FSelectedServerId := 0;
  SetEditorMode(semNone);
  LoadGroups;
  LoadServers;
end;

procedure TNTizginMainForm.LoadGroups;
var
  Group: TLocalServerGroup;
  SelectionExists: Boolean;
begin
  EnsureRepository;
  FGroups := FRepository.LoadGroups;
  SelectionExists := FSelectedGroupId <= 0;
  for Group in FGroups do
    if Group.Id = FSelectedGroupId then
    begin
      SelectionExists := True;
      Break;
    end;
  if not SelectionExists then
    FSelectedGroupId := 0;
  RefreshGroupsList;
  RefreshGroupCombo;
  UpdateCommandState;
end;

procedure TNTizginMainForm.LoadServers;
var
  OldSelected: Integer;
begin
  EnsureRepository;
  OldSelected := FSelectedServerId;
  if FSelectedGroupId <= 0 then
    FServers := FRepository.LoadServers(-1)
  else
    FServers := FRepository.LoadServers(FSelectedGroupId);
  ApplyServerFilterAndSort;
  RefreshServerList;
  SelectServerById(OldSelected);
  if FSFTPControl <> nil then
    FSFTPControl.SetServers(FServers);
  RefreshScriptServers;
end;

procedure TNTizginMainForm.LoadServerToEditor(const AServer: TLocalServer);
var
  I: Integer;
begin
  NameEdit.Text := AServer.Name;
  HostEdit.Text := AServer.Host;
  PortEdit.Text := AServer.Port.ToString;
  UsernameEdit.Text := AServer.Username;
  GroupCombo.ItemIndex := 0;
  for I := 0 to High(FGroups) do
    if FGroups[I].Id = AServer.GroupId then
    begin
      GroupCombo.ItemIndex := I + 1;
      Break;
    end;
  AuthTypeCombo.ItemIndex := Ord(AServer.AuthType);
  PasswordEdit.Text := AServer.Password;
  NotesMemo.Text := AServer.Notes;
  RefreshServerKeyCombo(AServer.KeyId);
  UpdateAuthControls;
end;

function TNTizginMainForm.PromptGroupName(const ACaption: string;
  var AName: string): Boolean;
var
  Values: array[0..0] of string;
begin
  Values[0] := AName;
  Result := TDialogServiceSync.InputQuery(ACaption, ['Имя группы'], Values);
  if Result then
    AName := Trim(Values[0]);
  Result := Result and (AName <> '');
end;

function TNTizginMainForm.ReadEditorServer: TLocalServer;
begin
  if FEditorMode = semEdit then
    Result := FRepository.LoadServer(FSelectedServerId)
  else
    Result := FPendingCreateServer;
  Result.GroupId := CurrentGroupId;
  Result.Name := Trim(NameEdit.Text);
  Result.Host := Trim(HostEdit.Text);
  Result.Port := StrToIntDef(Trim(PortEdit.Text), 0);
  Result.Username := Trim(UsernameEdit.Text);
  if AuthTypeCombo.ItemIndex = Ord(satPublicKey) then
    Result.AuthType := satPublicKey
  else
    Result.AuthType := satPassword;
  Result.Password := PasswordEdit.Text;
  Result.KeyId := 0;
  if (Result.AuthType = satPublicKey) and (ServerKeyCombo.ItemIndex >= 0)
    and (ServerKeyCombo.ItemIndex <= High(FKeyInfos)) then
    Result.KeyId := FKeyInfos[ServerKeyCombo.ItemIndex].Id;
  Result.Notes := NotesMemo.Text;
end;
procedure TNTizginMainForm.RefreshGroupCombo;
var
  Group: TLocalServerGroup;
begin
  GroupCombo.Items.Clear;
  GroupCombo.Items.Add('(без группы)');
  for Group in FGroups do
    GroupCombo.Items.Add(Group.Name);
  GroupCombo.ItemIndex := 0;
end;

procedure TNTizginMainForm.RefreshGroupsList;
var
  Item: TUniListItem;
  Group: TLocalServerGroup;
  SelectedIndex: Integer;
begin
  GroupsList.Items.BeginUpdate;
  try
    GroupsList.Items.Clear;
    SelectedIndex := 0;
    Item := GroupsList.Items.Add;
    Item.ID := 'favorites';
    Item.Title := '★ Избранные';
    Item.IconText := 'Fav';
    if FSelectedGroupId = NAV_GROUP_FAVORITES then
      SelectedIndex := GroupsList.Items.Count - 1;
    Item := GroupsList.Items.Add;
    Item.ID := 'recent';
    Item.Title := 'Недавние';
    Item.IconText := 'Recent';
    if FSelectedGroupId = NAV_GROUP_RECENT then
      SelectedIndex := GroupsList.Items.Count - 1;
    Item := GroupsList.Items.Add;
    Item.ID := 'all';
    Item.Title := 'Все серверы';
    Item.IconText := 'All';
    if FSelectedGroupId = 0 then
      SelectedIndex := GroupsList.Items.Count - 1;
    for Group in FGroups do
    begin
      Item := GroupsList.Items.Add;
      Item.ID := Group.Id.ToString;
      if Group.ParentId <> 0 then
        Item.ParentID := Group.ParentId.ToString;
      Item.Title := Group.Name;
      Item.IconText := 'Grp';
      if Group.Id = FSelectedGroupId then
        SelectedIndex := GroupsList.Items.Count - 1;
    end;
  finally
    GroupsList.Items.EndUpdate;
  end;
  GroupsList.SelectedIndex := SelectedIndex;
end;

procedure TNTizginMainForm.RefreshServerList;
var
  Item: TUniListItem;
  Server: TLocalServer;
  Detail: string;
  FavoriteIds: TArray<Integer>;
  I: Integer;
  IsFavorite: Boolean;
begin
  FavoriteIds := FUserNavigation.LoadFavoriteIds('local');
  ServerList.Items.BeginUpdate;
  try
    ServerList.Items.Clear;
    for Server in FFilteredServers do
    begin
      Item := ServerList.Items.Add;
      Item.ID := Server.Id.ToString;
      Item.Title := Server.DisplayName;
      IsFavorite := False;
      for I := 0 to High(FavoriteIds) do
        if FavoriteIds[I] = Server.Id then
        begin
          IsFavorite := True;
          Break;
        end;
      Item.SetField('is_favorite', IsFavorite);
      Item.SetField('not_favorite', not IsFavorite);
      Item.Text := Server.Host;
      Detail := Server.Username + '@' + Server.Host;
      if Server.Port <> 22 then
        Detail := Detail + ':' + Server.Port.ToString;
      Item.Detail := Detail;
      Item.IconText := 'Srv';
      Item.SetField('server_id', Server.Id);
      Item.SetField('host', Server.Host);
      Item.SetField('username', Server.Username);

    end;
  finally
    ServerList.Items.EndUpdate;
  end;
end;

procedure TNTizginMainForm.RenameGroupButtonClick(Sender: TObject);
var
  Group: TLocalServerGroup;
  Name: string;
begin
  EnsureRepository;
  if FSelectedGroupId <= 0 then
  begin
    ShowMessage('Выберите группу для переименования.');
    Exit;
  end;
  Group := FRepository.LoadGroup(FSelectedGroupId);
  Name := Group.Name;
  if not PromptGroupName('Переименовать группу', Name) then
    Exit;
  Group.Name := Name;
  FRepository.SaveGroup(Group);
  LoadGroups;
end;

procedure TNTizginMainForm.OpenServerExecute(Sender: TObject);
begin
  RequestOpenSelectedServer;
end;

procedure TNTizginMainForm.RequestOpenSelectedServer;
begin
  if (FSelectedServerId <> 0) and True then
    HandleOpenTerminal(Self, FSelectedServerId);
end;

procedure TNTizginMainForm.SaveButtonClick(Sender: TObject);
var
  Server: TLocalServer;
begin
  EnsureRepository;
  try
    Server := ReadEditorServer;
    FRepository.SaveServer(Server);
    FPendingCreateServer := Default(TLocalServer);
    FSelectedServerId := Server.Id;
    SetEditorMode(semNone);
    LoadServers;
  except
    on E: Exception do
      ShowMessage(E.Message);
  end;
end;

procedure TNTizginMainForm.SearchEditEnter(Sender: TObject);
begin
  if Sender = SearchEdit then
    Rectangle1.Stroke.Thickness := 2
end;

procedure TNTizginMainForm.SearchEditExit(Sender: TObject);
begin
  if Sender = SearchEdit then
    Rectangle1.Stroke.Thickness := 1
end;

procedure TNTizginMainForm.SearchEditChangeTracking(Sender: TObject);
begin
  if FSearchHistoryUpdating then Exit;
  UpdatePastedIPSearchMode(SearchEdit, FLocalSearchExactIP,
    FLocalSearchPastePending);
  FLocalSearchRefreshPending := True;
  if FSearchRefreshTimer <> nil then
  begin
    FSearchRefreshTimer.Enabled := False;
    FSearchRefreshTimer.Enabled := True;
  end;
end;

procedure TNTizginMainForm.SelectServerById(AServerId: Integer);
var
  I: Integer;
begin
  ServerList.SelectedIndex := -1;
  if AServerId = 0 then
    Exit;
  for I := 0 to High(FFilteredServers) do
    if FFilteredServers[I].Id = AServerId then
    begin
      ServerList.SelectedIndex := I;
      UpdateCommandState;
      Exit;
    end;
  FSelectedServerId := 0;
  ClearEditor;
  UpdateCommandState;
end;

procedure TNTizginMainForm.ServerListDblClick(Sender: TObject);
begin
  RequestOpenSelectedServer;
end;

procedure TNTizginMainForm.ServerListMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Single);
var
  ItemIndex: Integer;
  ScreenPoint: TPointF;
begin
  if Button <> TMouseButton.mbRight then
    Exit;
  ItemIndex := ServerList.ItemIndexAt(PointF(X, Y));
  if (ItemIndex < 0) or (ItemIndex > High(FFilteredServers)) then
    Exit;
  ServerList.SelectedIndex := ItemIndex;
  ServerListItemClick(ServerList, ItemIndex);
  ScreenPoint := ServerList.LocalToScreen(PointF(X, Y));
  ServerContextMenu.Popup(ScreenPoint.X, ScreenPoint.Y);
end;

procedure TNTizginMainForm.ServerFavoriteExecute(Sender: TObject);
var
  Index, ServerId: Integer;
begin
  Index := ServerList.ActionItemIndex;
  if (Index < 0) or (Index >= ServerList.Items.Count) then Exit;
  if not TryStrToInt(ServerList.Items[Index].ID, ServerId) then Exit;
  FUserNavigation.ToggleFavorite('local', ServerId);
  RefreshGroupsList;
  ApplyServerFilterAndSort;
  RefreshServerList;
  SelectServerById(FSelectedServerId);
end;
procedure TNTizginMainForm.ServerListItemClick(Sender: TObject; const AItemIndex: Integer);
begin
  if (AItemIndex < 0) or (AItemIndex > High(FFilteredServers)) then
    Exit;
  FSelectedServerId := FFilteredServers[AItemIndex].Id;
  LoadServerToEditor(FFilteredServers[AItemIndex]);
  SetEditorMode(semNone);
  UpdateCommandState;
end;

procedure TNTizginMainForm.SetEditorMode(AMode: TServerEditorMode);
begin
  FEditorMode := AMode;
  SetDockEditorVisible(ServersDockPane, ServerBodyDockPanel,
    ServerEditDockPanel, AMode in [semCreate, semEdit]);
  NameEdit.Enabled := AMode in [semCreate, semEdit];
  HostEdit.Enabled := AMode in [semCreate, semEdit];
  PortEdit.Enabled := AMode in [semCreate, semEdit];
  UsernameEdit.Enabled := AMode in [semCreate, semEdit];
  GroupCombo.Enabled := AMode in [semCreate, semEdit];
  AuthTypeCombo.Enabled := AMode in [semCreate, semEdit];
  ServerKeyCombo.Enabled := AMode in [semCreate, semEdit];
  NotesMemo.Enabled := AMode in [semCreate, semEdit];
  EditorTitleLabel.Text := 'Редактор сервера';
  if AMode = semCreate then
    EditorTitleLabel.Text := 'Новый сервер'
  else if AMode = semEdit then
    EditorTitleLabel.Text := 'Редактирование сервера';
  UpdateAuthControls;
  UpdateCommandState;
end;

procedure TNTizginMainForm.RefreshServerSort;
begin
  ApplyServerFilterAndSort;
  RefreshServerList;
  SelectServerById(FSelectedServerId);
end;

procedure TNTizginMainForm.SortAscendingExecute(Sender: TObject);
begin
  if not FServerSortDescending then Exit;
  FServerSortDescending := False;
  RefreshServerSort;
end;

procedure TNTizginMainForm.SortDescendingExecute(Sender: TObject);
begin
  if FServerSortDescending then Exit;
  FServerSortDescending := True;
  RefreshServerSort;
end;

procedure TNTizginMainForm.UpdateAuthControls;
begin
  PasswordEdit.Enabled := (FEditorMode in [semCreate, semEdit]) and
    (AuthTypeCombo.ItemIndex <> Ord(satPublicKey));
  PublicKeyHintLabel.Visible := AuthTypeCombo.ItemIndex = Ord(satPublicKey);
  ServerKeyCombo.Visible := PublicKeyHintLabel.Visible;
  ServerKeyCombo.Enabled := PublicKeyHintLabel.Visible and
    (FEditorMode in [semCreate, semEdit]);
  if AuthTypeCombo.ItemIndex = Ord(satPublicKey) then
    PasswordEdit.Text := ''
  else
    ServerKeyCombo.ItemIndex := -1;
end;

procedure TNTizginMainForm.UpdateCommandState;
begin
  ActServerOpen.Update;
  ActServerEdit.Update;
  ActServerDuplicate.Update;
  ActServerDelete.Update;
  ActGroupAddChild.Update;
  ActGroupRename.Update;
  ActGroupDelete.Update;
  ActSave.Update;
  ActCancel.Update;
end;

procedure TNTizginMainForm.ServerSelectionActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := FSelectedServerId <> 0;
end;

procedure TNTizginMainForm.GroupSelectionActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := FSelectedGroupId > 0;
end;

procedure TNTizginMainForm.EditorActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := FEditorMode in [semCreate, semEdit];
end;


procedure TNTizginMainForm.InitializeKeysPane;
begin
  FKeyRepository.Free;
  FKeyRepository := TLocalSSHKeysRepository.Create(FDatabase);
  FSelectedKeyId := 0;
  FEditingKeyId := 0;
  KeyTypeCombo.ItemIndex := 0;
  KeyTypeComboChange(KeyTypeCombo);
  SetKeyEditorMode(False);
  LoadKeys;
end;

procedure TNTizginMainForm.LoadKeys;
var
  SelectedServerKeyId: Integer;
begin
  if FKeyRepository = nil then Exit;
  SelectedServerKeyId := 0;
  if (ServerKeyCombo.ItemIndex >= 0)
    and (ServerKeyCombo.ItemIndex <= High(FKeyInfos)) then
    SelectedServerKeyId := FKeyInfos[ServerKeyCombo.ItemIndex].Id;
  FKeyInfos := FKeyRepository.LoadInfos;
  RefreshKeyList;
  RefreshServerKeyCombo(SelectedServerKeyId);
end;

procedure TNTizginMainForm.RefreshKeyList;
var
  Item: TUniListItem;
  Info: TLocalSSHKeyInfo;
  SelectedIndex, I: Integer;
begin
  KeyList.Items.BeginUpdate;
  try
    KeyList.Items.Clear;
    SelectedIndex := -1;
    I := 0;
    for Info in FKeyInfos do
    begin
      Item := KeyList.Items.Add;
      Item.ID := Info.Id.ToString;
      Item.Title := Info.Name;
      Item.Text := Info.KeyType;
      Item.Detail := Format('%d сервер(ов)', [Info.ServerCount]);
      Item.IconText := 'Key';
      Item.SetField('key_id', Info.Id);
      if Info.Id = FSelectedKeyId then
        SelectedIndex := I;
      Inc(I);
    end;
    KeyList.SelectedIndex := SelectedIndex;
  finally
    KeyList.Items.EndUpdate;
  end;
  if KeyList.SelectedIndex < 0 then
    FSelectedKeyId := 0;
  KeyStatusLabel.Text := Format('Ключей: %d', [Length(FKeyInfos)]);
end;

procedure TNTizginMainForm.RefreshServerKeyCombo(ASelectedKeyId: Integer);
var
  Info: TLocalSSHKeyInfo;
  I: Integer;
begin
  if (ASelectedKeyId = 0) and (ServerKeyCombo.ItemIndex >= 0)
    and (ServerKeyCombo.ItemIndex <= High(FKeyInfos)) then
    ASelectedKeyId := FKeyInfos[ServerKeyCombo.ItemIndex].Id;
  ServerKeyCombo.Items.BeginUpdate;
  try
    ServerKeyCombo.Items.Clear;
    ServerKeyCombo.ItemIndex := -1;
    I := 0;
    for Info in FKeyInfos do
    begin
      ServerKeyCombo.Items.Add(Info.Name);
      if Info.Id = ASelectedKeyId then
        ServerKeyCombo.ItemIndex := I;
      Inc(I);
    end;
  finally
    ServerKeyCombo.Items.EndUpdate;
  end;
end;

procedure TNTizginMainForm.SetKeyEditorMode(AEditing: Boolean);
begin
  if AEditing then
  begin
    KeyEditorDockPanel.Visible := True;
    if KeyEditorDockPanel.Parent = nil then
    begin
      KeysDockPane.ActivateContent(KeyListDockPanel);
      if KeysDockPane.ActiveLeafContent = KeyListDockPanel then
        KeysDockPane.SplitActive(sdRight, KeyEditorDockPanel);
    end;
  end
  else if KeyEditorDockPanel.Parent <> nil then
  begin
    KeysDockPane.ActivateContent(KeyEditorDockPanel);
    if KeysDockPane.ActiveLeafContent = KeyEditorDockPanel then
      KeysDockPane.TakeActiveContent;
    KeyEditorDockPanel.Visible := False;
  end;

  FKeyEditing := AEditing;
  KeyNameEdit.Enabled := AEditing;
  KeyPrivateMemo.Enabled := AEditing;
  KeyGenerationLayout.Enabled := AEditing;
  if not AEditing then
    KeyPrivateMemo.Text := '';
  ActKeySave.Update;
  ActKeyCancel.Update;
end;

procedure TNTizginMainForm.LoadSelectedKeyForEdit;
var
  Key: TLocalSSHKey;
begin
  if FSelectedKeyId = 0 then Exit;
  Key := FKeyRepository.LoadKey(FSelectedKeyId);
  try
    FEditingKeyId := Key.Id;
    KeyNameEdit.Text := Key.Name;
    KeyPrivateMemo.Text := Key.KeyData;
    KeyTypeLabel.Text := Key.KeyType;
    KeyPublicMemo.Text := Key.KeyPub;
    SetKeyEditorMode(True);
  finally
    Key.KeyData := '';
    Key.KeyPub := '';
  end;
end;

procedure TNTizginMainForm.KeyListItemClick(Sender: TObject;
  const AItemIndex: Integer);
var
  Info: TLocalSSHKeyInfo;
begin
  if (AItemIndex < 0) or (AItemIndex > High(FKeyInfos)) then
  begin
    FSelectedKeyId := 0;
    KeyNameEdit.Text := '';
    KeyTypeLabel.Text := '';
    KeyPublicMemo.Text := '';
    Exit;
  end;
  Info := FKeyInfos[AItemIndex];
  FSelectedKeyId := Info.Id;
  if FEditingKeyId = 0 then
  begin
    KeyNameEdit.Text := Info.Name;
    KeyTypeLabel.Text := Info.KeyType;
    KeyPublicMemo.Text := Info.KeyPub;
  end;
end;

procedure TNTizginMainForm.KeyListItemAction(Sender: TObject;
  const AItemIndex: Integer; const AActionName: string);
begin
  if (AItemIndex < 0) or (AItemIndex > High(FKeyInfos)) then Exit;
  KeyList.SelectedIndex := AItemIndex;
  KeyListItemClick(KeyList, AItemIndex);
  if SameText(AActionName, 'edit') then
    ActKeyEdit.Execute
  else if SameText(AActionName, 'delete') then
    ActKeyDelete.Execute;
end;
procedure TNTizginMainForm.KeyTypeComboChange(Sender: TObject);
begin
  KeyBitsCombo.Items.BeginUpdate;
  try
    KeyBitsCombo.Items.Clear;
    case KeyTypeCombo.ItemIndex of
      1:
        begin
          KeyBitsCombo.Items.Add('256');
          KeyBitsCombo.Items.Add('384');
          KeyBitsCombo.Items.Add('521');
          KeyBitsCombo.ItemIndex := 0;
          KeyBitsCombo.Enabled := True;
        end;
      2:
        begin
          KeyBitsCombo.Items.Add('2048');
          KeyBitsCombo.Items.Add('3072');
          KeyBitsCombo.Items.Add('4096');
          KeyBitsCombo.ItemIndex := 2;
          KeyBitsCombo.Enabled := True;
        end;
    else
      KeyBitsCombo.Items.Add('');
      KeyBitsCombo.ItemIndex := 0;
      KeyBitsCombo.Enabled := False;
    end;
  finally
    KeyBitsCombo.Items.EndUpdate;
  end;
end;

procedure TNTizginMainForm.KeyGenerateExecute(Sender: TObject);
var
  Options: TSSHKeyGenerationOptions;
  Pair: TSSHKeyPair;
begin
  if not FKeyEditing then Exit;
  if Trim(KeyNameEdit.Text) = '' then
    KeyNameEdit.Text := FormatDateTime('"key-"yyyymmdd"-"hhnnss', Now);
  Options := DefaultSSHKeyGenerationOptions;
  case KeyTypeCombo.ItemIndex of
    1: Options.KeyType := sktECDSA;
    2: Options.KeyType := sktRSA;
  else
    Options.KeyType := sktED25519;
  end;
  if Options.KeyType = sktECDSA then
    case KeyBitsCombo.ItemIndex of
      1: Options.ECDSABits := ecb384;
      2: Options.ECDSABits := ecb521;
    else
      Options.ECDSABits := ecb256;
    end
  else if Options.KeyType = sktRSA then
    case KeyBitsCombo.ItemIndex of
      0: Options.RSABits := rb2048;
      1: Options.RSABits := rb3072;
    else
      Options.RSABits := rb4096;
    end;
  Options.Comment := Trim(KeyNameEdit.Text);
  Pair := Default(TSSHKeyPair);
  try
    Pair := GenerateSSHKey(Options);
    KeyPrivateMemo.Text := Trim(Pair.PrivateKey);
    KeyPublicMemo.Text := Trim(Pair.PublicKey);
    KeyTypeLabel.Text := KeyTypeCombo.Items[KeyTypeCombo.ItemIndex];
  except
    on E: Exception do
      ShowMessage('Генерация ключа не выполнена: ' + E.Message);
  end;
  Pair.PrivateKey := '';
  Pair.PublicKey := '';
end;
procedure TNTizginMainForm.KeyAddExecute(Sender: TObject);
begin
  FEditingKeyId := 0;
  KeyNameEdit.Text := '';
  KeyPrivateMemo.Text := '';
  KeyTypeLabel.Text := '';
  KeyPublicMemo.Text := '';
  SetKeyEditorMode(True);
  KeyNameEdit.SetFocus;
end;

procedure TNTizginMainForm.KeyEditExecute(Sender: TObject);
begin
  LoadSelectedKeyForEdit;
end;

procedure TNTizginMainForm.KeyDeleteExecute(Sender: TObject);
var
  Used: Integer;
  MessageText: string;
begin
  if FSelectedKeyId = 0 then Exit;
  Used := FKeyRepository.CountServersUsingKey(FSelectedKeyId);
  if Used > 0 then
    MessageText := Format('Ключ используется %d сервер(ами). Удалить ключ и очистить связи?', [Used])
  else
    MessageText := 'Удалить выбранный SSH-ключ?';
  if TDialogServiceSync.MessageDialog(MessageText, TMsgDlgType.mtConfirmation,
    [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], TMsgDlgBtn.mbNo, 0) <> mrYes then Exit;
  FKeyRepository.DeleteKey(FSelectedKeyId);
  FSelectedKeyId := 0;
  FEditingKeyId := 0;
  KeyTypeCombo.ItemIndex := 0;
  KeyTypeComboChange(KeyTypeCombo);
  SetKeyEditorMode(False);
  LoadKeys;
  LoadServers;
end;

procedure TNTizginMainForm.KeyImportExecute(Sender: TObject);
var
  Dialog: TOpenDialog;
  Pair: TSSHKeyPair;
  PublicKey, KeyType: string;
begin
  Dialog := TOpenDialog.Create(nil);
  try

    Dialog.Title := 'Выберите SSH-ключ или пару ключей';
    Dialog.Filter := 'Все файлы (*)|*|SSH public keys (*.pub)|*.pub|PEM keys (*.pem)|*.pem';
    if not Dialog.Execute then Exit;

    Pair := Default(TSSHKeyPair);
    try
      Pair := ReadSSHKeyPairFile(Dialog.FileName);
      ValidateAndDescribeSSHKey(Pair.PrivateKey, Pair.PublicKey, PublicKey,
        KeyType);
      Pair.PublicKey := PublicKey;
      FEditingKeyId := 0;
      KeyNameEdit.Text := ExtractFileName(Dialog.FileName);
      if SameText(ExtractFileExt(KeyNameEdit.Text), '.pub') then
        KeyNameEdit.Text := ChangeFileExt(KeyNameEdit.Text, '');
      KeyPrivateMemo.Text := Trim(Pair.PrivateKey);
      KeyPublicMemo.Text := Trim(Pair.PublicKey);
      KeyTypeLabel.Text := KeyType;
      SetKeyEditorMode(True);
    finally
      Pair.PrivateKey := '';
      Pair.PublicKey := '';
    end;
  finally
    Dialog.Free;
  end;
end;

procedure TNTizginMainForm.FleetImportExecute(Sender: TObject);
var
  Dialog: TOpenDialog;
  Summary: TFleetImportSummary;
begin
  Dialog := TOpenDialog.Create(nil);
  try
    Dialog.Title := 'Выберите fleet.db';
    Dialog.Filter := 'SQLite database (*.db)|*.db|Все файлы (*.*)|*.*';
    if not Dialog.Execute then Exit;
    try
      Summary := FKeyRepository.ImportFromFleet(Dialog.FileName);
      LoadKeys;
      LoadGroups;
      LoadServers;
      ShowMessage(Format('Импорт завершён.' + sLineBreak
        + 'Ключи: добавлено %d, использовано существующих %d.' + sLineBreak
        + 'Серверы: добавлено %d, пропущено %d.',
        [Summary.KeysAdded, Summary.KeysReused,
         Summary.ServersAdded, Summary.ServersSkipped]));
    except
      on E: Exception do
        ShowMessage('Импорт не выполнен: ' + E.Message);
    end;
  finally
    Dialog.Free;
  end;
end;

procedure TNTizginMainForm.KeySaveExecute(Sender: TObject);
var
  Key: TLocalSSHKey;
begin
  Key := Default(TLocalSSHKey);
  try
    Key.Id := FEditingKeyId;
    Key.Name := Trim(KeyNameEdit.Text);
    Key.KeyData := KeyPrivateMemo.Text;
    try
      FKeyRepository.SaveKey(Key);
      FSelectedKeyId := Key.Id;
      FEditingKeyId := 0;
      SetKeyEditorMode(False);
      LoadKeys;
      LoadServers;
    except
      on E: Exception do
        ShowMessage(E.Message);
    end;
  finally
    Key.KeyData := '';
    Key.KeyPub := '';
  end;
end;

procedure TNTizginMainForm.KeyCancelExecute(Sender: TObject);
begin
  FEditingKeyId := 0;
  KeyTypeCombo.ItemIndex := 0;
  KeyTypeComboChange(KeyTypeCombo);
  SetKeyEditorMode(False);
  KeyListItemClick(KeyList, KeyList.SelectedIndex);
end;

procedure TNTizginMainForm.KeySelectionActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := (FSelectedKeyId <> 0) and not FKeyEditing;
end;

procedure TNTizginMainForm.KeyEditorActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := FKeyEditing;
end;
procedure TNTizginMainForm.ApplyUIScale(AScale: Single);
begin
  if AScale <= 0 then
    AScale := 1.0;
  RootLayout.Scale.X := AScale;
  RootLayout.Scale.Y := AScale;
  UpdateRootLayoutGeometry;
end;

procedure TNTizginMainForm.UpdateRootLayoutGeometry;
var
  ScaleValue: Single;
begin
  if RootLayout = nil then Exit;
  ScaleValue := RootLayout.Scale.X;
  if ScaleValue <= 0 then
    ScaleValue := 1.0;
  RootLayout.Align := TAlignLayout.None;
  RootLayout.RotationCenter.Point := TPointF.Create(0, 0);
  RootLayout.SetBounds(0, 0, ClientWidth / ScaleValue,
    ClientHeight / ScaleValue);

end;

procedure TNTizginMainForm.Resize;
begin
  inherited;
  UpdateRootLayoutGeometry;
end;
procedure TNTizginMainForm.InitializeAppearancePane;
begin
  if FShortcutSettingsPane = nil then
  begin
    FShortcutSettingsPane := TNTizginShortcutSettingsPane.Create(Self);
    FShortcutSettingsPane.Parent := SettingsPane;
    FShortcutSettingsPane.Align := TAlignLayout.Client;
    FShortcutSettingsPane.Initialize(FShortcutRegistry);
    FShortcutSettingsPane.LoadThemeFromFile(
      FThemeManager.SelectedUniThemeFile);
  end;
  PopulateAppearanceThemes;
  FAppearanceUpdating := True;
  try
    UIScaleTrackBar.Value := FUserSettings.UIScale * 100;
    ApplyUIScale(FUserSettings.UIScale);
    UIScaleValueLabel.Text := Format('%.0f%%', [UIScaleTrackBar.Value]);
  finally
    FAppearanceUpdating := False;
  end;
end;

procedure TNTizginMainForm.PopulateAppearanceThemes;
var
  Theme: TNTizginAppThemeInfo;
begin
  FAppearanceUpdating := True;
  ThemeCombo.Items.BeginUpdate;
  try
    ThemeCombo.Items.Clear;
    for Theme in FThemeManager.Themes do
      ThemeCombo.Items.Add(Theme.DisplayName);
    ThemeCombo.ItemIndex := FThemeManager.IndexOf(
      FThemeManager.SelectedFileName);
  finally
    ThemeCombo.Items.EndUpdate;
    FAppearanceUpdating := False;
  end;
  StatusLabel.Text := 'Изменения применяются сразу';
end;

procedure TNTizginMainForm.ThemeComboChange(Sender: TObject);
var
  Index: Integer;
begin
  if FAppearanceUpdating or (FThemeManager = nil) then
    Exit;
  Index := ThemeCombo.ItemIndex;
  if (Index < 0) or (Index > High(FThemeManager.Themes)) then
    Exit;
  if FThemeManager.Apply(FThemeManager.Themes[Index].FileName) then
    StatusLabel.Text := 'Тема применена'
  else
    StatusLabel.Text := 'Использована тема nTizgin Default';
  ThemeCombo.ItemIndex := FThemeManager.IndexOf(
    FThemeManager.SelectedFileName);
end;

procedure TNTizginMainForm.UIScaleTrackBarChange(Sender: TObject);
var
  ScaleValue: Single;
begin
  if FAppearanceUpdating or (FUserSettings = nil) then Exit;
  ScaleValue := UIScaleTrackBar.Value / 100;
  ApplyUIScale(ScaleValue);
  UIScaleValueLabel.Text := Format('%.0f%%', [UIScaleTrackBar.Value]);
  FUserSettings.UIScale := ScaleValue;
  FUserSettings.Save;
end;


end.
