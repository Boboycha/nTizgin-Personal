unit NTizgin.UI.MainForm;

interface

uses
  NTizgin.Servers.CatalogPane,
  NTizgin.Servers.KeysPane,
  NTizgin.Settings.PreferencesPane,
  NTizgin.UI.AboutPane,
  NTizgin.App.Language, NTizgin.UI.Appearance, NTizgin.Tools.ValueDialog,
  System.Threading, System.SysUtils, System.Classes, System.Generics.Collections, System.Actions, System.Types, System.UITypes,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Layouts, FMX.Objects, FMX.StdCtrls, FMX.Edit, FMX.ComboEdit, FMX.Memo, FMX.ListBox, FMX.TabControl,
  FMX.Menus, FMX.Controls.Presentation, FMX.ActnList, FMX.ImgList,
  nbDocking.PaneHost, nbDocking.PaneTree, nbDocking.Types,
  nbDocking.WindowTitleBar, nbVectorButton, nbVectorIcons,
  NTizgin.Auth.Session, NTizgin.Database.Local, NTizgin.Servers.Model, NTizgin.Servers.Search,
  NTizgin.UserNavigation.Repository,
  NTizgin.SSHKeys.Repository,
  UniList.Control, UniList.Items, UniList.Columns, UniList.Types,
  UniList.Search, UniList.Lookup, NTizgin.Servers.Repository,
  NTizgin.Terminal.Pane, NTizgin.Terminal.ThemeCoordinator,
  NTizgin.Broadcast.Coordinator,
  NTizgin.SFTP.Types, NTizgin.SFTP.Control, NTizgin.SFTP.TransferManager,
  NTizgin.FileEditor.Pane,
  NTizgin.Scripts.Pane,
  NTizgin.UI.BrowserPane,
  NTizgin.Workspace.ContentFactory, NTizgin.Workspace.Serializer,
  NTizgin.UI.TerminalWindow,
  NTizgin.App.Settings, NTizgin.App.NetworkAvailability, NTizgin.App.Update,
  NTizgin.Theme.Manager, NTizgin.UI.Shortcuts,
  NTizgin.UI.DockingChrome, NTizgin.UI.DeferredAction,
  NTizgin.UI.About, NTizgin.UI.Preferences, NTizgin.UI.WorkspaceNavigation,
  NTizgin.Settings.ShortcutsPane,
  Terminal.Clipboard,
  FMX.Memo.Types, FMX.ScrollBox;

type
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
    DocumentWorkspace: TLayout;
    DockHost: TnbDockingPaneHost;
    Commands: TActionList;
    ActTerminalTabDuplicate: TAction;
    ActTerminalTabDuplicateNewWindow: TAction;
    ActTerminalTabNewWindow: TAction;
    TerminalTabContextMenu: TPopupMenu;
    TerminalTabMenuDuplicate: TMenuItem;
    TerminalTabMenuDuplicateNewWindow: TMenuItem;
    TerminalTabMenuNewWindow: TMenuItem;
    ScriptsPane: TLayout;
    SftpPane: TLayout;
    AppStyleBook: TStyleBook;
    NavigationActions: TActionList;
    ActOpenServers: TAction;
    ActOpenLocalTerminal: TAction;
    ActOpenKeys: TAction;
    ActOpenScripts: TAction;
    ActOpenSFTP: TAction;
    ActOpenSettings: TAction;
    ActOpenAbout: TAction;
    TerminalServerLookup: TUniLookup;
    procedure OpenServerExecute(Sender: TObject);
    procedure SearchEditChangeTracking(Sender: TObject);
    procedure SearchEditEnter(Sender: TObject);
    procedure SearchEditExit(Sender: TObject);
    procedure SearchEditMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Single);
    procedure SearchEditKeyDown(Sender: TObject; var Key: Word;
      var KeyChar: WideChar; Shift: TShiftState);
    procedure ServerSearchHistoryExecute(Sender: TObject);
    procedure ServerListDblClick(Sender: TObject);
    procedure ServerListMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Single);
    procedure MainFormClose(Sender: TObject; var Action: TCloseAction);
    procedure NavToggleButtonClick(Sender: TObject);
    procedure ActOpenServersExecute(Sender: TObject);
    procedure ActOpenLocalTerminalExecute(Sender: TObject);
    procedure ActOpenKeysExecute(Sender: TObject);
    procedure ActOpenScriptsExecute(Sender: TObject);
    procedure ActOpenSFTPExecute(Sender: TObject);
    procedure ActOpenSettingsExecute(Sender: TObject);
    procedure ActOpenAboutExecute(Sender: TObject);
    procedure ShowReports(Sender: TObject);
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
  private const
    NAV_WIDTH_EXPANDED = 220;
    NAV_WIDTH_COLLAPSED = 56;
  private
    FUserNavigation: TNTizginUserNavigationRepository;
    FLocalSearchHistory: TArray<string>;
    FSearchHistoryUpdating: Boolean;
    FLocalSearchRefreshPending: Boolean;
    FSearchRefreshTimer: TTimer;
    FSearchDoubleClickEdit: TComboEdit;
    FSearchDoubleClickTick: UInt64;
    FLocalSearchPastePending: Boolean;
    FServerDragId: Integer;
    FServerDragOrigin: TPointF;
    FServerDragList: TUniListView;
    FAuth: TNTizginAuthSession;
    FWindowGroupMenu: TPopupMenu;
    FBrowserAction: TAction;
    FAddBrowserToGroup: TMenuItem;
    FDatabase: TNTizginLocalDatabase;
    FNavigationExpanded: Boolean;
    FTerminalPanes: TList<TNTizginTerminalPane>;
    FNetworkAvailability: TNTizginNetworkAvailabilityService;
    FUserSettings: TNTizginUserSettings;
    FThemeManager: TNTizginAppThemeManager;
    FGlass: TNTizginAppearance;
    FAppThemeColors: TNTizginAppThemeColors;
    FTerminalThemeCoordinator: TNTizginTerminalThemeCoordinator;
    FBroadcastCoordinator: TNTizginBroadcastCoordinator;
    FWorkspaceContentFactory: TNTizginWorkspaceContentFactory;
    FWorkspaceSerializer: TNTizginWorkspaceSerializer;
    FWorkspaceShutdownSaved: Boolean;
    FDeferredTerminalFocus: TNTizginDeferredAction;
    FStoppingDeferredActions: Boolean;
    FTerminalLookupTargetHost: TnbDockingPaneHost;
    FTerminalWindows: TList<TNTizginTerminalWindow>;
    FSFTPTransferManager: TNTizginSFTPTransferManager;
    FSFTPControl: TNTizginSFTPControl;
    FScriptsFrame: TNTizginScriptsPane;
    FShortcutRegistry: TNTizginShortcutRegistry;
    FShutdownTracking: Boolean;
    FShutdownComponent: string;
    procedure UpdatePastedIPSearchMode(AEdit: TComboEdit;
      var AExactIP: string; var APastePending: Boolean);
    function CreateBrowserPane: TnbDockingPaneContent;
    procedure OpenBrowser(Sender: TObject);
    procedure AddBrowserToGroup(Sender: TObject);
    procedure InitializeWorkspaceTools;
    function ResolveWorkspaceServer(Sender: TObject; AServerId: Integer;
      out AServer: TLocalServer): Boolean;
    function ResolveScriptServer(Sender: TObject; AServerId: Integer;
      out AServer: TLocalServer): Boolean;
    procedure RefreshServerConsumers;
    function CreateWorkspaceWindowHost(Sender: TObject;
      const ABounds: TRectF; AMaximized: Boolean): TnbDockingPaneHost;
    procedure SaveWorkspaceState;
    procedure DeliverTerminalTabFocus;
    procedure RefreshSearchHistories;
    procedure UpdateSearchSuggestions(AEdit: TComboEdit; ExplicitOpen: Boolean);
    procedure LocalCatalogChanged;
    procedure KeyBindingsChanged(ADeleted: Boolean);
  private
    FNavLogo: TnbVectorIcon;
    FServersView: TNTizginServerCatalogPane;
    FKeysView: TNTizginKeysPane;
    FSettingsView: TNTizginPreferencesPane;
    FAboutView: TNTizginAboutPane;
  private
    procedure DiagnosticFocusChanged(Sender: TObject);

    procedure StoreSearch(AEdit: TComboEdit; const AContext: string);
    function NavigateSearchHistory(AEdit: TComboEdit; var Key: Word;
      var KeyChar: WideChar): Boolean;
    procedure RequestOpenSelectedServer;
    procedure InitializeSFTPPane;
    procedure HandleSFTPServerOpened(Sender: TObject; AServerId: Integer);
    procedure HandleSFTPPathHistoryNeeded(Sender: TObject;
      const AKey: string; out AHistory: TArray<string>);
    procedure HandleSFTPPathHistoryChanged(Sender: TObject;
      const AKey: string; const AHistory: TArray<string>);
    procedure InitializeScriptsPane;
    procedure ApplyServersThemeFromFile(const AFileName: string);
    procedure ApplyAppearance;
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
    procedure BindServerCommands(AList: TUniListView; AMenu: TPopupMenu);
    procedure ServerMenuClick(Sender: TObject);
    procedure ServerListMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Single);
    procedure ServerListMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Single);
    procedure CancelServerDrag;
    function ServerDropTarget(AList: TUniListView; X, Y: Single; out AIndex: Integer): Boolean;
    procedure ConnectServerPane(Pane: TNTizginTerminalPane; AServerId, AIndex: Integer;
      ABackground: Boolean);
    function TabTerminalCount(AIndex: Integer; Host: TnbDockingPaneHost = nil): Integer;
    procedure OpenTerminalForServer(AServerId: Integer; AIndex: Integer = -1;
      ABackground: Boolean = False);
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
    procedure PrepareServerMenu(AMenu: TPopupMenu; AServerId: Integer);
    procedure OpenListedServer(AServerId, AIndex: Integer; ABackground: Boolean = False); virtual;
    procedure AttachServerPane(Pane: TNTizginTerminalPane; AIndex: Integer; ABackground: Boolean);
    function CreateTerminalWindow: TNTizginTerminalWindow;
{$IF Defined(MACOS) and not Defined(IOS)}
    procedure DoActivate; override;
{$ENDIF}
    procedure Resize; override;
    procedure Notification(AComponent: TComponent;
      Operation: TOperation); override;
  public
    procedure ApplyLanguage;
    constructor Create(AOwner: TComponent); override;
    procedure KeyDown(var Key: Word; var KeyChar: WideChar; Shift: TShiftState); override;
    destructor Destroy; override;
    procedure Initialize(AAuthorization: TNTizginAuthSession;
      ADatabase: TNTizginLocalDatabase);
  end;

implementation

{$R *.fmx}

uses
  NTizgin.UI.PasswordButton, Terminal.Control, NTizgin.App.Diagnostics,
  NTizgin.UI.ServerSearch, NTizgin.UI.ListRules,
  System.StrUtils, FMX.Dialogs, FMX.DialogService.Sync,
  NTizgin.Terminal.ThemePaths, NTizgin.UI.Icons, NTizgin.App.Paths,
  NTizgin.SSHKeys.Service, NTizgin.Platform.SSHKeyDialog, NTizgin.Platform.SecretStore,
  NTizgin.Platform.WindowChrome, NTizgin.Platform.ContextMenu
  ;

procedure TNTizginMainForm.LocalCatalogChanged;
begin
  if FSFTPControl <> nil then
    FSFTPControl.SetServers(FServersView.Servers);
  RefreshServerConsumers;
end;


procedure TNTizginMainForm.KeyBindingsChanged(ADeleted: Boolean);
begin
end;

procedure TNTizginMainForm.DiagnosticFocusChanged(Sender: TObject);
begin
  if (Focused <> nil) and not (csDestroying in ComponentState) then
    ReportFocus(Focused.GetObject);
end;

procedure TNTizginMainForm.ShowReports(Sender: TObject);
begin
  ShowDiagnostics;
{$IF Defined(MACOS) and not Defined(IOS)}
  FAboutView.RefreshReportCaption;
  ApplyNavigationState;
{$ENDIF}
end;

procedure TNTizginMainForm.ApplyLanguage;
begin
  if Assigned(ServersTab) and IsUiText(ServersTab.Text, 'Серверы') then
    ServersTab.Text := UiText('Серверы');
  if Assigned(KeysTab) and IsUiText(KeysTab.Text, 'SSH-ключи') then
    KeysTab.Text := UiText('SSH-ключи');
  if Assigned(ScriptsTab) and IsUiText(ScriptsTab.Text, 'Скрипты') then
    ScriptsTab.Text := UiText('Скрипты');
  if Assigned(SettingsTab) and IsUiText(SettingsTab.Text, 'Настройки') then
    SettingsTab.Text := UiText('Настройки');
  if Assigned(AboutTab) and IsUiText(AboutTab.Text, 'О программе') then
    AboutTab.Text := UiText('О программе');
  if Assigned(ActTerminalTabDuplicate) and IsUiText(ActTerminalTabDuplicate.Text, 'Дублировать терминал') then
    ActTerminalTabDuplicate.Text := UiText('Дублировать терминал');
  if Assigned(ActTerminalTabDuplicateNewWindow) and IsUiText(ActTerminalTabDuplicateNewWindow.Text, 'Дублировать в новом окне') then
    ActTerminalTabDuplicateNewWindow.Text := UiText('Дублировать в новом окне');
  if Assigned(ActTerminalTabNewWindow) and IsUiText(ActTerminalTabNewWindow.Text, 'Открыть в новом окне') then
    ActTerminalTabNewWindow.Text := UiText('Открыть в новом окне');
  if Assigned(ActOpenServers) then ActOpenServers.Hint := UiText('Открыть список серверов');
  if Assigned(ActOpenLocalTerminal) then ActOpenLocalTerminal.Hint := UiText('Открыть локальный терминал');
  if Assigned(ActOpenKeys) then ActOpenKeys.Hint := UiText('Открыть SSH-ключи');
  if Assigned(ActOpenScripts) then ActOpenScripts.Hint := UiText('Открыть список скриптов');
  if Assigned(ActOpenSFTP) then ActOpenSFTP.Hint := UiText('Открыть SFTP');
  if Assigned(ActOpenSettings) then ActOpenSettings.Hint := UiText('Открыть настройки приложения');
  if Assigned(ActOpenAbout) then ActOpenAbout.Hint := UiText('Открыть информацию о приложении');
  FServersView.ApplyLanguage;
  FKeysView.ApplyLanguage;
  FSettingsView.ApplyLanguage;
  FAboutView.ApplyLanguage;
  if Assigned(FScriptsFrame) then FScriptsFrame.ApplyLanguage;
  ApplyNavigationState;
end;

procedure TNTizginMainForm.ApplyNavigationState;
begin
  if FNavigationExpanded then
  begin
    NavigationPanel.Width := NAV_WIDTH_EXPANDED;
    NavToggleButton.Text := '<';
    NavTitleLabel.Visible := True;
    ActOpenServers.Text := UiText('Серверы');
    ActOpenLocalTerminal.Text := UiText('Терминал');
    if FBrowserAction <> nil then FBrowserAction.Text := UiText('Браузер');
    ActOpenKeys.Text := UiText('SSH-ключи');
    ActOpenScripts.Text := UiText('Скрипты');
    ActOpenSFTP.Text := 'SFTP';
    ActOpenSettings.Text := UiText('Настройки');
    ActOpenAbout.Text := UiText('О программе');
{$IF Defined(MACOS) and not Defined(IOS)}
    if HasPendingDiagnostics then ActOpenAbout.Text := ActOpenAbout.Text + ' ●';
{$ENDIF}
  end
  else
  begin
    NavigationPanel.Width := NAV_WIDTH_COLLAPSED;
    NavToggleButton.Text := '>';
    NavTitleLabel.Visible := False;
    ActOpenServers.Text := '';
    ActOpenLocalTerminal.Text := '';
    if FBrowserAction <> nil then FBrowserAction.Text := '';
    ActOpenKeys.Text := '';
    ActOpenScripts.Text := '';
    ActOpenSFTP.Text := '';
    ActOpenSettings.Text := '';
    ActOpenAbout.Text := '';
  end;
end;

constructor TNTizginMainForm.Create(AOwner: TComponent);
begin
  inherited;
  LoadNTizginIcons;
  FNavLogo := TnbVectorIcon.Create(Self);
  FNavLogo.IconName := 'logo';
  FNavLogo.SetBounds(-37, (NavTitleLabel.Height - 28) / 2, 28, 28);
  FNavLogo.Parent := NavTitleLabel;
  FServersView := TNTizginServerCatalogPane.Create(Self);
  FServersView.Align := TAlignLayout.Client;
  FServersView.Parent := ServersTab;
  FServersView.ServerList.OnDblClick := ServerListDblClick;
  FServersView.ServerList.OnMouseDown := ServerListMouseDown;
  FServersView.SearchEdit.OnChangeTracking := SearchEditChangeTracking;
  FServersView.SearchEdit.OnKeyDown := SearchEditKeyDown;
  FServersView.SearchEdit.OnEnter := SearchEditEnter;
  FServersView.SearchEdit.OnExit := SearchEditExit;
  FServersView.SearchEdit.OnMouseUp := SearchEditMouseUp;
  FServersView.ActServerOpen.OnExecute := OpenServerExecute;
  FServersView.ActServerSearchHistory.OnExecute := ServerSearchHistoryExecute;
  FServersView.OnCatalogChanged := LocalCatalogChanged;
  FKeysView := TNTizginKeysPane.Create(Self);
  FKeysView.Align := TAlignLayout.Client;
  FKeysView.Parent := KeysTab;
  FKeysView.OnKeysLoaded := FServersView.SetKeys;
  FKeysView.OnBindingsChanged := KeyBindingsChanged;
  FKeysView.OnReloadGroups := FServersView.LoadGroups;
  FKeysView.OnReloadServers := FServersView.LoadServers;
  FSettingsView := TNTizginPreferencesPane.Create(Self);
  FSettingsView.Align := TAlignLayout.Client;
  FSettingsView.Parent := SettingsTab;
  FSettingsView.OnScale := ApplyUIScale;
  FSettingsView.OnAppearance := ApplyAppearance;
  FSettingsView.OnLanguage := ApplyLanguage;
  FAboutView := TNTizginAboutPane.Create(Self);
  FAboutView.Align := TAlignLayout.Client;
  FAboutView.Parent := AboutTab;
  FAboutView.ReportsButton.OnClick := ShowReports;
  FAboutView.AboutRefreshTimer.OnTimer := AboutRefreshTimerTimer;
  FAboutView.OnRefresh := UpdateAboutPane;
  OnFocusChanged := DiagnosticFocusChanged;
  AddPasswordButton(FServersView.PasswordEdit);
  ConfigureServerSearch(FServersView.SearchEdit);
  if TerminalServerLookup <> nil then
    BindListRules(TerminalServerLookup.ListView, 'terminal.lookup');
  BindListRules(FServersView.GroupsList, 'UI.MainForm.GroupsList');
  BindListRules(FKeysView.KeyList, 'UI.MainForm.KeyList');
  BindServerCommands(FServersView.ServerList, FServersView.ServerContextMenu);
  BindListRules(FServersView.ServerList, 'local.servers', FServersView.ServerContextMenu, FServersView.Rectangle1.ParentControl);
  FTerminalWindows := TList<TNTizginTerminalWindow>.Create;
end;

destructor TNTizginMainForm.Destroy;
var
  Pane: TNTizginTerminalPane;
  I: Integer;
  Stage, DeferredError: string;

  procedure RememberError(E: Exception);
  begin
    if DeferredError = '' then
      DeferredError := Format('%s [%s]: %s', [Stage, E.ClassName, E.Message]);
  end;

begin
  TraceUI(duDestroyBegin);
  OnFocusChanged := nil;
  if FSearchRefreshTimer <> nil then FSearchRefreshTimer.Enabled := False;
  if Assigned(FAboutView) and Assigned(FAboutView.AboutRefreshTimer) then FAboutView.AboutRefreshTimer.Enabled := False;
  Stage := 'theme shutdown';
  try
    FStoppingDeferredActions := True;
    if Assigned(FSettingsView) then FSettingsView.Stop;
    FreeAndNil(FDeferredTerminalFocus);
    if TerminalServerLookup <> nil then
      TerminalServerLookup.CloseDropDown;
    FreeAndNil(FGlass);
    if FThemeManager <> nil then
      FThemeManager.BeginShutdown;
    FreeAndNil(FThemeManager);
    Stage := 'workspace save';
    // A failed write must not leave terminal workers alive when the
    // startup owner releases the database and authentication objects.
    try
      SaveWorkspaceState;
    except
      on E: Exception do RememberError(E);
    end;
    Stage := 'terminal disconnect';
    if FTerminalPanes <> nil then
      for Pane in FTerminalPanes.ToArray do
        if FTerminalPanes.Contains(Pane) then
          try
            Pane.Disconnect;
          except
            on E: Exception do RememberError(E);
          end;
    Stage := 'network availability';
    FreeAndNil(FNetworkAvailability);
    Stage := 'shortcut registry';
    FShortcutRegistry.Free;
    Stage := 'user navigation';
    FUserNavigation.Free;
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
    try
      inherited;
    finally
      // Notification needs these registries until FMX has freed its children.
      FreeAndNil(FUserSettings);
      FreeAndNil(FTerminalWindows);
      FreeAndNil(FTerminalPanes);
    end;
    TraceUI(duDestroyEnd);
  except
    on E: Exception do
    begin
      if FShutdownComponent <> '' then
        Stage := Stage + ' / ' + FShutdownComponent;
      E.Message := Format('MainForm.Destroy [%s]: %s', [Stage, E.Message]);
      raise;
    end;
  end;
  if DeferredError <> '' then
    raise Exception.Create('MainForm.Destroy: ' + DeferredError);
end;

procedure TNTizginMainForm.HandleAppThemeApplied(Sender: TObject;
  const AColors: TNTizginAppThemeColors);
var
  TerminalWindow: TNTizginTerminalWindow;
begin
  FreeAndNil(FGlass);
  FAppThemeColors := AColors;
  FNavLogo.IconColor := AColors.Accent;
  Fill.Color := AColors.Background;
  TitleBarBackground.Fill.Color := AColors.Surface;
  ApplyNTizginDockHostChrome(DockHost, AColors.Background, AColors.Surface,
    AColors.Text, AColors.Accent, True);
  if FTerminalWindows <> nil then
    for TerminalWindow in FTerminalWindows do
      TerminalWindow.ApplyColors(AColors.Background, AColors.Surface,
        AColors.Text, AColors.Accent);
  ApplyNTizginDockHostChrome(FServersView.ServersDockPane, AColors.Background,
    AColors.Surface, AColors.Text, AColors.Accent);
  ApplyNTizginDockPaneChrome(FServersView.ServerGroupsDockPanel, AColors.Background,
    AColors.Surface, AColors.Text);
  ApplyNTizginDockPaneChrome(FServersView.ServerBodyDockPanel, AColors.Background,
    AColors.Surface, AColors.Text);
  ApplyNTizginDockPaneChrome(FServersView.ServerEditDockPanel, AColors.Background,
    AColors.Surface, AColors.Text);


  ApplyNTizginDockHostChrome(FKeysView.KeysDockPane, AColors.Background, AColors.Surface,
    AColors.Text, AColors.Accent);
  ApplyNTizginDockPaneColors(FKeysView.KeyListDockPanel, AColors.Background,
    AColors.Surface, AColors.Text);
  ApplyNTizginDockPaneColors(FKeysView.KeyEditorDockPanel, AColors.Background,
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
  for var I := 0 to ComponentCount - 1 do
    if Components[I] is TNTizginBrowserPane then
      ApplyNTizginDockPaneChrome(TNTizginBrowserPane(Components[I]),
        AColors.Background, AColors.Surface, AColors.Text);
  if FSettingsView.AppearanceCombo.Items.Count > 0 then ApplyAppearance;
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
  if FGlass<>nil then Sender.SetGlass(FGlass);
  if FBroadcastCoordinator <> nil then
    FBroadcastCoordinator.RegisterPane(Sender);
  TNTizginUpdateMonitor.CheckAsync('terminal_created');
  if ServicePages.Visible and (ServicePages.ActiveTab = AboutTab) then
    FAboutView.AboutRefreshTimer.Enabled := True;
end;

procedure TNTizginMainForm.HandleDockFocusModeChanged(Sender: TObject);
var
  Host: TnbDockingPaneHost;
begin
  if not (Sender is TnbDockingPaneHost) then Exit;
  Host := TnbDockingPaneHost(Sender);
  for var I := 0 to Host.TabCount - 1 do
    Host.TabTree(I).EnumerateLeaves(
      procedure(Leaf: TPaneLeaf)
      begin
        if Leaf.Content is TNTizginTerminalPane then
          TNTizginTerminalPane(Leaf.Content).UpdateFocusModeVisual(Host.FocusMode);
      end);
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
  ConfigureNTizginWindowChrome(RootLayout, TitleBarLayout, TabsHostLayout,
    WindowTitleBar);
  FAuth := AAuthorization;
  FDatabase := ADatabase;
  FUserNavigation := TNTizginUserNavigationRepository.Create(FDatabase);
  FNavigationExpanded := False;
  FShortcutRegistry := TNTizginShortcutRegistry.Create(
    NTizginConfigFile('keybindings.json'));
  FShortcutRegistry.Load;
  FSearchRefreshTimer := TTimer.Create(Self);
  FSearchRefreshTimer.Enabled := False;
  FSearchRefreshTimer.Interval := 100;
  FSearchRefreshTimer.OnTimer := SearchRefreshTimerTimer;
  FTerminalPanes := TList<TNTizginTerminalPane>.Create;
  FNetworkAvailability := TNTizginNetworkAvailabilityService.Create(Self);
  FNetworkAvailability.OnNetworkChanged := HandleNetworkChanged;
  FUserSettings := TNTizginUserSettings.Create;
  FUserSettings.Load;
  SetUILanguage(FUserSettings.UILanguage);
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
  InitializeWorkspaceTools;
  FWorkspaceContentFactory.OnResolveServer := ResolveWorkspaceServer;
  FTerminalThemeCoordinator := TNTizginTerminalThemeCoordinator.Create(Self,
    DockHost, FDatabase, FTerminalPanes
    );
  FWorkspaceSerializer := TNTizginWorkspaceSerializer.Create(DockHost,
    FWorkspaceContentFactory, NTizginDataFile('ntizgin.workspace.json'));
  FWorkspaceSerializer.OnCreateWindowHost := CreateWorkspaceWindowHost;
  FServersView.InitializeServersPane(FDatabase, FUserNavigation);
  RefreshSearchHistories;
  FKeysView.InitializeKeysPane(FDatabase);
  InitializeScriptsPane;
  InitializeSFTPPane;
  ApplyServersThemeFromFile(FThemeManager.SelectedUniThemeFile);
  FSettingsView.InitializeAppearancePane(FUserSettings, FThemeManager, FShortcutRegistry);
  ApplyLanguage;
  ApplyAppearance;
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
  AttachTools(NavScriptsButton);
  FScriptsFrame := TNTizginScriptsPane.Create(Self);
  FScriptsFrame.Parent := ScriptsPane;
  FScriptsFrame.Align := TAlignLayout.Client;
  FScriptsFrame.Initialize(FDatabase, FServersView.Repository);
  FScriptsFrame.OnResolveServer := ResolveScriptServer;
  RefreshServerConsumers;
  FScriptsFrame.ApplyColors(FAppThemeColors.Background, FAppThemeColors.Surface,
    FAppThemeColors.Text, FAppThemeColors.Accent);
end;

procedure TNTizginMainForm.InitializeWorkspaceTools;
  function NavigationButton(Action: TAction; const Tip, Icon: string;
    Click: TNotifyEvent; Offset: Integer): TnbVectorButton;
  begin
    Action.ActionList := NavigationActions;
    Action.Category := 'Navigation';
    Action.Hint := Tip;
    Action.OnExecute := Click;
    Result := TnbVectorButton.Create(Self);
    Result.Parent := NavItemsLayout;
    Result.Index := NavScriptsButton.Index + Offset;
    Result.Action := Action;
    Result.Align := TAlignLayout.Top;
    Result.Margins.Rect := TRectF.Create(8,4,8,0);
    Result.Size.PlatformDefault := False;
    Result.Height := NavServersButton.Height;
    Result.ShowHint := True;
    Result.IconSize := NavServersButton.IconSize;
    Result.IconMargin := NavServersButton.IconMargin;
    Result.IconName := Icon;
  end;
begin
  FWorkspaceContentFactory.OnCreateBrowser := CreateBrowserPane;
  FWindowGroupMenu := TPopupMenu.Create(Self);
  FAddBrowserToGroup := TMenuItem.Create(TerminalTabContextMenu);
  FAddBrowserToGroup.Text := 'Добавить браузер в группу';
  FAddBrowserToGroup.OnClick := AddBrowserToGroup;
  TerminalTabContextMenu.AddObject(FAddBrowserToGroup);
  var WindowItem := TMenuItem.Create(FWindowGroupMenu);
  WindowItem.Text := FAddBrowserToGroup.Text;
  WindowItem.OnClick := AddBrowserToGroup;
  FWindowGroupMenu.AddObject(WindowItem);
  FBrowserAction := TAction.Create(Self);
  NavigationButton(FBrowserAction, 'Новая вкладка браузера',
    'browser',
    OpenBrowser, 1);
end;

function TNTizginMainForm.CreateBrowserPane: TnbDockingPaneContent;
begin
  var Browser := TNTizginBrowserPane.Create(Self);
  Result := Browser;
  if (FAuth<>nil) and (FAuth.Sub<>'') and (FDatabase<>nil) then
    try
      Browser.History.Connect(FDatabase.Connection,FAuth.Sub);
      Browser.HistoryButton.Enabled := True;
    except
      on E: Exception do Browser.HistoryButton.Hint := UiText('История недоступна');
    end;
  ApplyNTizginDockPaneChrome(Result, FAppThemeColors.Background,
    FAppThemeColors.Surface, FAppThemeColors.Text);
  if FGlass<>nil then FGlass.Document(Result);
end;

procedure TNTizginMainForm.OpenBrowser(Sender: TObject);
begin
  var Pane := TNTizginBrowserPane(CreateBrowserPane);
  try
    DockHost.AddTabWithContent(Pane.Caption, Pane);
  except
    Pane.Free;
    raise;
  end;
  ShowDocumentWorkspace;
  Pane.FocusAddress;
end;

procedure TNTizginMainForm.AddBrowserToGroup(Sender: TObject);
  function TryHost(Host: TnbDockingPaneHost): Boolean;
  begin
    Result := False;
    for var I := 0 to Host.TabCount - 1 do
      if (Host.TabTree(I) = TMenuItem(Sender).TagObject) and (TabTerminalCount(I, Host) > 0) then
      begin
        if Host = DockHost then ShowDocumentWorkspace;
        Host.ActivateTab(I);
        Host.ExitFocusMode;
        var Pane := TNTizginBrowserPane(CreateBrowserPane);
        var Leaf := Host.SplitRoot(sdRight, Pane);
        if Leaf = nil then
        begin
          Pane.Free;
          Exit;
        end;
        Host.SetLeafLogicalSize(Leaf, Host.Width / 2);
        Host.ActivateContent(Pane);
        Pane.FocusAddress;
        Exit(True);
      end;
  end;
begin
  if TryHost(DockHost) then Exit;
  if FTerminalWindows <> nil then
    for var Window in FTerminalWindows do
      if not (csDestroying in Window.ComponentState) and TryHost(Window.DockHost) then Exit;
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
  FSFTPControl.SetServers(FServersView.Servers);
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
  if (Operation = opRemove) and (AComponent = FTerminalLookupTargetHost) then
    FTerminalLookupTargetHost := nil;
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
    if Obj is TnbTerminalControl then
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
          FScriptsFrame.FocusSearch;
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
        if FocusedWithin(FServersView.EditorPanel) then Result := ExecuteEnabledAction(FServersView.ActSave);
      mscEditCancel:
        if FocusedWithin(FServersView.EditorPanel) then Result := ExecuteEnabledAction(FServersView.ActCancel);
      mscSearchFocus:
        begin
          FServersView.SearchEdit.SetFocus;
          FServersView.SearchEdit.SelectAll;
          Result := True;
        end;
      mscItemCreate:
        if FocusedWithin(FServersView.ServerList) then Result := ExecuteEnabledAction(FServersView.ActServerAdd);
      mscItemEdit:
        if FocusedWithin(FServersView.ServerList) then Result := ExecuteEnabledAction(FServersView.ActServerEdit);
      mscItemDelete:
        if FocusedWithin(FServersView.ServerList) then Result := ExecuteEnabledAction(FServersView.ActServerDelete);
      mscServerOpen:
        if FocusedWithin(FServersView.ServerList) and (FServersView.SelectedServerId <> 0) then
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
        if FocusedWithin(FKeysView.KeyEditorPanel) then Result := ExecuteEnabledAction(FKeysView.ActKeySave);
      mscEditCancel:
        if FocusedWithin(FKeysView.KeyEditorPanel) then Result := ExecuteEnabledAction(FKeysView.ActKeyCancel);
      mscItemCreate:
        if FocusedWithin(FKeysView.KeyList) then Result := ExecuteEnabledAction(FKeysView.ActKeyAdd);
      mscItemEdit:
        if FocusedWithin(FKeysView.KeyList) then Result := ExecuteEnabledAction(FKeysView.ActKeyEdit);
      mscItemDelete:
        if FocusedWithin(FKeysView.KeyList) then Result := ExecuteEnabledAction(FKeysView.ActKeyDelete);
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
  if (Key = vkEscape) and (FServerDragList <> nil) then
  begin
    CancelServerDrag;
    Key := 0;
    Exit;
  end;
  if (FSettingsView.ShortcutSettingsPane <> nil) and
     FSettingsView.ShortcutSettingsPane.CaptureActive and
     FSettingsView.ShortcutSettingsPane.HandleCapturedKey(Key, KeyChar, Shift) then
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
     FScriptsFrame.TryHandleScriptEditorKey(Key, KeyChar, Shift) then
    Exit;

  if (not ServicePages.Visible) and (DockHost.ActiveLeafContent is TNTizginTerminalPane) and
     TNTizginTerminalPane(DockHost.ActiveLeafContent).TryHandleScriptEditorKey(Key,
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


procedure TNTizginMainForm.AboutRefreshTimerTimer(Sender: TObject);
begin
  if FStoppingDeferredActions or (csDestroying in ComponentState) then Exit;
{$IF Defined(MACOS) and Defined(CPUARM64) and not Defined(IOS)}
  TNTizginUpdateMonitor.TraceUpdateTimer;
  if TNTizginUpdateMonitor.Snapshot.Status = nusInstalling then
    TNTizginUpdateMonitor.ProcessPendingRestart;
  // The queued close can also fail between timer ticks.
  if TNTizginUpdateMonitor.Snapshot.Status = nusFailed then
    FWorkspaceShutdownSaved := False;
{$ENDIF}
  UpdateAboutPane;
end;

procedure TNTizginMainForm.DockHostActiveTabChanged(Sender: TObject;
  AOldIndex, ANewIndex: Integer);
begin
  if FStoppingDeferredActions or (csDestroying in ComponentState) then Exit;
  if not (DockHost.TabActiveContent(ANewIndex) is TNTizginTerminalPane) then Exit;
  if FDeferredTerminalFocus = nil then
    FDeferredTerminalFocus := TNTizginDeferredAction.Create(Self,
      DeliverTerminalTabFocus);
  FDeferredTerminalFocus.Post;
end;

procedure TNTizginMainForm.DeliverTerminalTabFocus;
var
  Pane: TNTizginTerminalPane;
begin
  if FStoppingDeferredActions or ServicePages.Visible then Exit;
  if not (DockHost.ActiveLeafContent is TNTizginTerminalPane) then Exit;
  Pane := TNTizginTerminalPane(DockHost.ActiveLeafContent);
  if not (csDestroying in Pane.ComponentState) then Pane.FocusTerminal;
end;

procedure TNTizginMainForm.DockHostTabContext(Sender: TObject; AIndex: Integer;
  const AScreenPoint: TPointF);
begin
  if Sender <> DockHost then
  begin
    var Host := Sender as TnbDockingPaneHost;
    if (FWindowGroupMenu <> nil) and (TabTerminalCount(AIndex, Host) > 0) then
    begin
      for var I := 0 to FWindowGroupMenu.ItemsCount - 1 do
        FWindowGroupMenu.Items[I].TagObject := Host.TabTree(AIndex);
      ShowNTizginContextMenu(FWindowGroupMenu, Host, AScreenPoint);
    end;
    Exit;
  end;
  ActTerminalTabDuplicate.Update;
  ActTerminalTabDuplicateNewWindow.Update;
  ActTerminalTabNewWindow.Update;
  if FAddBrowserToGroup <> nil then
  begin
    FAddBrowserToGroup.TagObject := DockHost.TabTree(AIndex);
    FAddBrowserToGroup.Visible := TabTerminalCount(AIndex) > 0;
  end;
  if
    ((FAddBrowserToGroup <> nil) and FAddBrowserToGroup.Visible) or
    ActTerminalTabDuplicate.Enabled or
    ActTerminalTabDuplicateNewWindow.Enabled or
    ActTerminalTabNewWindow.Enabled then
  begin
    ShowNTizginContextMenu(TerminalTabContextMenu, DockHost, AScreenPoint);
  end;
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
  if FStoppingDeferredActions then Exit;
  TerminalServerLookup.CloseDropDown;
  if FTerminalLookupTargetHost <> nil then
    FTerminalLookupTargetHost.RemoveFreeNotification(Self);
  FTerminalLookupTargetHost := TargetHost;
  TargetHost.FreeNotification(Self);

  TerminalServerLookup.Columns.Clear;
  with TerminalServerLookup.Columns.Add do
  begin
    FieldName := 'title';
    Caption := UiText('Сервер');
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

    for I := 0 to High(FServersView.Servers) do
    begin
      Server := FServersView.Servers[I];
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
  TerminalServerLookup.ClearSelection;
  TerminalServerLookup.OpenDropDown(TargetHost.AddButtonControl);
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
      if (ChoiceIndex >= 0) and (ChoiceIndex <= High(FServersView.Servers)) then
      begin
        Server := FServersView.Servers[ChoiceIndex];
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
begin
  if Sender is TnbDockingPaneHost then
    PreviewTabMove(TnbDockingPaneHost(Sender), DockHost, TabsHostLayout,
      FTerminalWindows, AScreenPoint);
end;

procedure TNTizginMainForm.DockHostTabDragEnd(Sender: TObject;
  AIndex: Integer; const AScreenPoint: TPointF; var AHandled: Boolean);
begin
  AHandled := False;
  if Sender is TnbDockingPaneHost then
    AHandled := FinishTabMove(TnbDockingPaneHost(Sender), DockHost, TabsHostLayout,
      FTerminalWindows, AIndex, AScreenPoint, ShowDocumentWorkspace, ShowDefaultServicePane);
end;

function TNTizginMainForm.CreateTerminalWindow: TNTizginTerminalWindow;
begin
  Result := TNTizginTerminalWindow.Create(Self);
  try
    Result.Initialize(DockHost, AppStyleBook, DockHostTabDragMove,
      DockHostTabDragEnd, DockHostAddRequested, TerminalWindowKeyDown);
    Result.DockHost.OnFocusModeChanged := HandleDockFocusModeChanged;
    Result.DockHost.OnTabContext := DockHostTabContext;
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
  Index: Integer;
begin
  Index := DockHost.ActiveTabIndex;
  if Index < 0 then Exit;
  TerminalWindow := CreateTerminalWindow;
  try
    if not DockHost.MoveTabTo(Index, TerminalWindow.DockHost, PointF(0, 0), True) then
    begin
      FreeAndNil(TerminalWindow);
      Exit;
    end;
    TerminalWindow.Show;
  except
    if TerminalWindow <> nil then
    begin
      try
        TerminalWindow.ReturnTabs;
      finally
        if TerminalWindow.DockHost.TabCount = 0 then TerminalWindow.Free;
      end;
    end;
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
  TraceUI(duDocuments);
  ShowDocumentsLayer(DockHost, DocumentWorkspace, ServicePaneHost, ServicePages);
  if FGlass <> nil then NavItemsLayout.Repaint;
end;

procedure TNTizginMainForm.ShowServicePane(const ATab: TTabItem);
begin
  if ATab = nil then Exit;

  if ATab = ServersTab then TraceUI(duServers)
  else if ATab = ScriptsTab then TraceUI(duScripts)
  else if ATab = SftpTab then TraceUI(duFiles)
  else if ATab = SettingsTab then TraceUI(duSettings)
  else TraceUI(duOtherPane);
  ServicePages.ActiveTab := ATab;

  if FTerminalThemeCoordinator <> nil then
    FTerminalThemeCoordinator.DeactivateContext;

  ActOpenServers.Checked := ATab = ServersTab;
  ActOpenKeys.Checked := ATab = KeysTab;
  ActOpenScripts.Checked := ATab = ScriptsTab;
  ActOpenSFTP.Checked := ATab = SftpTab;
  ActOpenSettings.Checked := ATab = SettingsTab;
  ActOpenAbout.Checked := ATab = AboutTab;

  ShowServicesLayer(DockHost, DocumentWorkspace, ServicePaneHost, ServicePages);
  if FGlass <> nil then NavItemsLayout.Repaint;
  TraceUI(duTabFocusBegin);
  ATab.SetFocus;
  TraceUI(duTabFocusEnd);
end;

procedure TNTizginMainForm.ShowDefaultServicePane;
begin
  ShowServicePane(ServersTab);
end;

procedure TNTizginMainForm.UpdateAboutPane;
begin
  if FStoppingDeferredActions or (csDestroying in ComponentState) then Exit;
  FAboutView.RenderUpdate;
end;
procedure TNTizginMainForm.OpenTerminalForServer(AServerId: Integer; AIndex: Integer;
  ABackground: Boolean);
begin
  var Pane := FWorkspaceContentFactory.CreateTerminal(AServerId);
  if Pane = nil then
    raise Exception.CreateFmt('Сервер #%d не найден.', [AServerId]);
  ConnectServerPane(Pane, AServerId, AIndex, ABackground);
end;

procedure TNTizginMainForm.OpenListedServer(AServerId, AIndex: Integer; ABackground: Boolean);
begin
  if (AServerId <= 0) or FStoppingDeferredActions then Exit;
  OpenTerminalForServer(AServerId, AIndex, ABackground);
end;

function TNTizginMainForm.TabTerminalCount(AIndex: Integer; Host: TnbDockingPaneHost): Integer;
var
  Count: Integer;
begin
  Count := 0;
  if Host = nil then Host := DockHost;
  var Tree := Host.TabTree(AIndex);
  if Tree <> nil then
    Tree.EnumerateLeaves(
      procedure(Leaf: TPaneLeaf)
      begin
        if Leaf.Content is TNTizginTerminalPane then Inc(Count);
      end);
  Result := Count;
end;

procedure TNTizginMainForm.AttachServerPane(Pane: TNTizginTerminalPane; AIndex: Integer; ABackground: Boolean);
begin
  if AIndex = -1 then
    DockHost.AddTabWithContent(Pane.Caption, Pane)
  else
  begin
    if TabTerminalCount(AIndex) = 0 then
      raise Exception.Create('Вкладка терминала уже закрыта');
    if ABackground then
    begin
      if DockHost.SplitTabInBackground(AIndex, sdRight, Pane) = nil then
        raise Exception.Create('Не удалось добавить терминал во вкладку');
    end
    else
    begin
      DockHost.ActivateTab(AIndex);
      DockHost.SplitRoot(sdRight, Pane);
    end;
  end;
end;

procedure TNTizginMainForm.ConnectServerPane(Pane: TNTizginTerminalPane;
  AServerId, AIndex: Integer; ABackground: Boolean);
var
  TabAdded: Boolean;
begin
  TabAdded := False;
  try
    AttachServerPane(Pane, AIndex, ABackground);
    TabAdded := True;
    if not ABackground then ShowDocumentWorkspace;
    FWorkspaceContentFactory.Connect(Pane);
    if not ABackground then
    begin
      Pane.Activate;
      Pane.FocusTerminal;
    end;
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
  // Never ask the system clipboard while typing an ordinary search term.
  if not TryNormalizePastedIPSearch(Text, Normalized, Port) then Exit;
  if not IsPaste and TTerminalClipboard.ReadText(ClipboardText) then
    IsPaste := SameText(Text, Trim(ClipboardText));
  if IsPaste then AExactIP := Normalized;
end;

procedure TNTizginMainForm.UpdateSearchSuggestions(AEdit: TComboEdit; ExplicitOpen: Boolean);
var
  History: TArray<string>;
  function CanUpdate: Boolean;
  begin
    Result := not FStoppingDeferredActions and not (csDestroying in ComponentState)
      and (ExplicitOpen or Active) and ServicePages.Visible and AEdit.IsVisible
      and FocusedWithin(AEdit);
  end;
begin
  // A pending filter can outlive focus. Never reopen a popup for an inactive edit.
{$IFDEF LINUX}
  // GTK popup focus transitions can re-enter the combo while it is rebuilding.
  if not ExplicitOpen then Exit;
{$ENDIF}
  if FSearchHistoryUpdating or not CanUpdate then Exit;
  if ExplicitOpen and AEdit.DroppedDown then Exit;
  if AEdit = FServersView.SearchEdit then History := FLocalSearchHistory
  else Exit;

  var CurrentText := AEdit.Text;
  var Query := LowerCase(Trim(CurrentText));
  var Start := AEdit.SelStart;
  var Count := AEdit.SelLength;
  FSearchHistoryUpdating := True;
  try
    if AEdit.DroppedDown then AEdit.CloseDropDown;
    if not CanUpdate then Exit;
    if (Query = '') and not ExplicitOpen then Exit;
    TraceUI(duSuggestions);
    AEdit.ItemIndex := -1;
    AEdit.Items.BeginUpdate;
    try
      AEdit.Items.Clear;
      for var Value in History do
        if (Query = '') or LowerCase(Value).Contains(Query) then
          AEdit.Items.Add(Value);
    finally
      AEdit.Items.EndUpdate;
    end;
    if AEdit.Text <> CurrentText then AEdit.Text := CurrentText;
    if not CanUpdate then Exit;
    AEdit.SelStart := Start;
    AEdit.SelLength := Count;
    if (AEdit.Items.Count > 0) and not AEdit.DroppedDown and CanUpdate then
    begin
      TraceUI(duPopup);
      AEdit.DropDown;
    end;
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
  FServersView.SearchEdit.SetFocus;
  UpdateSearchSuggestions(FServersView.SearchEdit, True);
end;

function TNTizginMainForm.NavigateSearchHistory(AEdit: TComboEdit;
  var Key: Word; var KeyChar: WideChar): Boolean;
var
  NewIndex: Integer;
begin
  Result := Key in [vkUp, vkDown];
  if not Result then Exit;
  if not AEdit.DroppedDown then UpdateSearchSuggestions(AEdit, True);
  if not AEdit.DroppedDown or (AEdit.Items.Count = 0) then Exit;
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
  if NavigateSearchHistory(FServersView.SearchEdit, Key, KeyChar) then Exit;
  if ((ssCtrl in Shift) and (Key = vkV)) or
    ((ssShift in Shift) and (Key = vkInsert)) then
    FLocalSearchPastePending := True;
  if Key = vkReturn then
  begin
    SearchEditChangeTracking(FServersView.SearchEdit);
    StoreSearch(FServersView.SearchEdit, 'local');
    Key := 0;
    KeyChar := #0;
  end;
end;

procedure TNTizginMainForm.SearchRefreshTimerTimer(Sender: TObject);
begin
  FSearchRefreshTimer.Enabled := False;
  if FStoppingDeferredActions or (csDestroying in ComponentState) then Exit;
  if FSearchHistoryUpdating then
  begin
    FSearchRefreshTimer.Enabled := True;
    Exit;
  end;
  if FLocalSearchRefreshPending then
  begin
    FLocalSearchRefreshPending := False;
    UpdateSearchSuggestions(FServersView.SearchEdit, False);
    FServersView.ApplyServerFilterAndSort;
    FServersView.RefreshServerList;
  end;
end;


procedure TNTizginMainForm.RefreshServerConsumers;
var
  LocalServers, AllServers: TLocalServerArray;
  I: Integer;
begin
  if (FScriptsFrame = nil) or (FServersView.Repository = nil) then
    Exit;
  LocalServers := FServersView.Repository.LoadServers(-1);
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
    AServer := FServersView.Repository.LoadServer(AServerId);
    Result := AServer.Id <> 0;
  except
    Result := False;
  end;
end;

function TNTizginMainForm.ResolveWorkspaceServer(Sender: TObject;
  AServerId: Integer; out AServer: TLocalServer): Boolean;
begin
  // Resolve across the full catalogue; navigation filters must not limit
  // restored tabs or server actions.
  Result := ResolveScriptServer(Sender, AServerId, AServer);
end;

procedure TNTizginMainForm.ApplyServersThemeFromFile(const AFileName: string);
begin
  if (AFileName = '') or not FileExists(AFileName) then
    Exit;
  FServersView.GroupsList.LoadThemeFromFile(AFileName);
  FServersView.ServerList.LoadThemeFromFile(AFileName);
  FKeysView.KeyList.LoadThemeFromFile(AFileName);
  if FScriptsFrame <> nil then
    FScriptsFrame.LoadThemeFromFile(AFileName);
  if FSettingsView.ShortcutSettingsPane <> nil then
    FSettingsView.ShortcutSettingsPane.LoadThemeFromFile(AFileName);
  FServersView.GroupsList.Repaint;
  FServersView.ServerList.Repaint;
  FKeysView.KeyList.Repaint;
end;

procedure TNTizginMainForm.OpenServerExecute(Sender: TObject);
begin
  RequestOpenSelectedServer;
end;

procedure TNTizginMainForm.RequestOpenSelectedServer;
begin
  if (FServersView.SelectedServerId <> 0) and True then
    HandleOpenTerminal(Self, FServersView.SelectedServerId);
end;

procedure TNTizginMainForm.SearchEditEnter(Sender: TObject);
begin
  if Sender = FServersView.SearchEdit then
    FServersView.Rectangle1.Stroke.Thickness := 2
end;

procedure TNTizginMainForm.SearchEditExit(Sender: TObject);
begin
  if Sender = FServersView.SearchEdit then
    FServersView.Rectangle1.Stroke.Thickness := 1
end;

procedure TNTizginMainForm.SearchEditChangeTracking(Sender: TObject);
begin
  if FSearchHistoryUpdating then Exit;
  UpdatePastedIPSearchMode(FServersView.SearchEdit, FServersView.SearchExactIP,
    FLocalSearchPastePending);
  FLocalSearchRefreshPending := True;
  if FSearchRefreshTimer <> nil then
  begin
    FSearchRefreshTimer.Enabled := False;
    FSearchRefreshTimer.Enabled := True;
  end;
end;

procedure TNTizginMainForm.ServerListDblClick(Sender: TObject);
begin
  RequestOpenSelectedServer;
end;

type
  TServerTargetItem = class(TMenuItem)
  public
    Background: Boolean;
  end;

procedure TNTizginMainForm.BindServerCommands(AList: TUniListView; AMenu: TPopupMenu);
var
  Entry: TMenuItem;
begin
  if AMenu = FServersView.ServerContextMenu then
  begin
    Entry := FServersView.ServerMenuOpen;
    Entry.Action := nil;
  end
  else
  begin
    Entry := TMenuItem.Create(AMenu);
    AMenu.AddObject(Entry);
  end;
  Entry.Text := UiText('Открыть');
  Entry.OnClick := ServerMenuClick;
  Entry := TMenuItem.Create(AMenu);
  Entry.Text := 'Открыть в группе';
  AMenu.InsertObject(1, Entry);
  Entry := TMenuItem.Create(AMenu);
  Entry.Text := 'Создать группу с…';
  AMenu.InsertObject(2, Entry);
  Entry := TMenuItem.Create(AMenu);
  Entry.Text := 'Добавить в группу';
  AMenu.InsertObject(3, Entry);
  Entry := TMenuItem.Create(AMenu);
  Entry.Text := 'Добавить к…';
  AMenu.InsertObject(4, Entry);
  AList.PanMode := upmTouch;
  AList.OnMouseDown := ServerListMouseDown;
  AList.OnMouseMove := ServerListMouseMove;
  AList.OnMouseUp := ServerListMouseUp;
end;

procedure TNTizginMainForm.PrepareServerMenu(AMenu: TPopupMenu; AServerId: Integer);
var
  ParentIndex: Integer;

  procedure AddTarget(ParentItem: TMenuItem; Index: Integer; Background: Boolean);
  begin
    var Entry := TServerTargetItem.Create(ParentItem);
    Entry.Text := DockHost.TabCaption(Index);
    Entry.Tag := AServerId;
    Entry.TagObject := DockHost.TabTree(Index);
    Entry.Background := Background;
    Entry.OnClick := ServerMenuClick;
    ParentItem.AddObject(Entry);
  end;

begin
  AMenu.Items[0].Tag := AServerId;
  AMenu.Items[0].Enabled := AServerId > 0;
  for var I := 1 to 4 do AMenu.Items[I].Clear;
  if AServerId > 0 then
    for var I := 0 to DockHost.TabCount - 1 do
    begin
      case TabTerminalCount(I) of
        0: Continue;
        1: ParentIndex := 2;
      else
        ParentIndex := 1;
      end;
      AddTarget(AMenu.Items[ParentIndex], I, False);
      AddTarget(AMenu.Items[ParentIndex + 2], I, True);
    end;
  for var I := 1 to 4 do
    AMenu.Items[I].Enabled := AMenu.Items[I].ItemsCount > 0;
end;

procedure TNTizginMainForm.ServerMenuClick(Sender: TObject);
var
  Entry: TMenuItem;
begin
  Entry := Sender as TMenuItem;
  if Entry.TagObject = nil then
    OpenListedServer(Entry.Tag, -1)
  else
    // Resolve the live tab again because FMX can queue menu clicks.
    for var I := 0 to DockHost.TabCount - 1 do
      if DockHost.TabTree(I) = Entry.TagObject then
      begin
        OpenListedServer(Entry.Tag, I, (Entry as TServerTargetItem).Background);
        Exit;
      end;
end;

procedure TNTizginMainForm.ServerListMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Single);
var
  List: TUniListView;
  ItemIndex, ServerId: Integer;
  Menu: TPopupMenu;
begin
  CancelServerDrag;
  List := Sender as TUniListView;
  ItemIndex := List.ItemIndexAt(PointF(X, Y));
  ServerId := 0;
  if (ItemIndex >= 0) and (ItemIndex < List.Items.Count) then
    ServerId := StrToIntDef(List.Items[ItemIndex].ID, 0);
  if (Button = TMouseButton.mbLeft) and (ServerId > 0) and not (ssDouble in Shift) then
  begin
    FServerDragList := List;
    FServerDragId := ServerId;
    FServerDragOrigin := PointF(X, Y);
  end;
  if Button <> TMouseButton.mbRight then Exit;
  if List = FServersView.ServerList then
  begin
    if (ServerId <= 0) or (ItemIndex > High(FServersView.FilteredServers)) then Exit;
    List.SelectedIndex := ItemIndex;
    FServersView.ServerListItemClick(List, ItemIndex);
    Menu := FServersView.ServerContextMenu;
  end
  else Exit;
  PrepareServerMenu(Menu, ServerId);
  ShowNTizginContextMenu(Menu, List, List.LocalToScreen(PointF(X, Y)));
end;

procedure TNTizginMainForm.CancelServerDrag;
begin
  if FServerDragList <> nil then FServerDragList.Cursor := crDefault;
  FServerDragList := nil;
  FServerDragId := 0;
end;

function TNTizginMainForm.ServerDropTarget(AList: TUniListView; X, Y: Single;
  out AIndex: Integer): Boolean;
begin
  Result := (AList = FServerDragList) and
    (PointF(X, Y).Distance(FServerDragOrigin) >= 5) and
    DockHost.TryTabDropAt(AList.LocalToScreen(PointF(X, Y)), AIndex) and
    ((AIndex = -1) or (TabTerminalCount(AIndex) > 0));
end;

procedure TNTizginMainForm.ServerListMouseMove(Sender: TObject;
  Shift: TShiftState; X, Y: Single);
var
  Index: Integer;
begin
  if Sender <> FServerDragList then Exit;
  if not (ssLeft in Shift) then CancelServerDrag
  else if ServerDropTarget(FServerDragList, X, Y, Index) then
    FServerDragList.Cursor := crDrag
  else if PointF(X, Y).Distance(FServerDragOrigin) >= 5 then
    FServerDragList.Cursor := crNoDrop;
end;

procedure TNTizginMainForm.ServerListMouseUp(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Single);
var
  Index, ServerId: Integer;
begin
  if Sender <> FServerDragList then Exit;
  try
    if (Button <> TMouseButton.mbLeft) or
      not ServerDropTarget(FServerDragList, X, Y, Index) then Exit;
    ServerId := FServerDragId;
  finally
    CancelServerDrag;
  end;
  OpenListedServer(ServerId, Index);
end;

procedure TNTizginMainForm.ApplyUIScale(AScale: Single);
begin
  if AScale <= 0 then
    AScale := 1.0;
  RootLayout.Scale.X := AScale;
  RootLayout.Scale.Y := AScale;
  UpdateRootLayoutGeometry;
{$IF Defined(MACOS) and not Defined(IOS)}
  WindowTitleBar.Apply;
  if WindowTitleBar.MacUnifiedTitleBar then
    TabsHostLayout.Padding.Left := WindowTitleBar.MacSystemButtonsInset / AScale;
{$ENDIF}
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

{$IF Defined(MACOS) and not Defined(IOS)}
procedure TNTizginMainForm.DoActivate;
begin
  inherited;
  // After another app covered the window, partial terminal updates can
  // leave the rest of the FMX surface blank. Request a full AppKit redraw.
  Invalidate;
end;
{$ENDIF}

procedure TNTizginMainForm.Resize;
begin
  inherited;
  UpdateRootLayoutGeometry;
end;


procedure TNTizginMainForm.ApplyAppearance;
begin
  FreeAndNil(FGlass);
  FNavLogo.IconColor := FAppThemeColors.Accent;
  if FUserSettings.AppearanceMode = amClassic then Exit;
  FGlass := TNTizginAppearance.CreateGlass(RootLayout, FAppThemeColors,
    FUserSettings.AppearanceMode, FThemeManager.SelectedUniThemeFile);
  try
    FGlass.Surface(NavigationPanel, NavHeaderLayout);
    FGlass.Navigation(NavHeaderLayout, NavItemsLayout, ServicePaneHost, AppStyleBook.Style);
    FGlass.WindowBar(DockHost, TitleBarBackground, CentralHost);
    FGlass.Servers(FServersView.ServersDockPane, FServersView.ServerGroupsDockPanel, FServersView.ServerBodyDockPanel,
      FServersView.ServerEditDockPanel, FServersView.GroupsList, FServersView.ServerList);
    FGlass.Docked(FKeysView.KeysDockPane,[FKeysView.KeyListDockPanel,FKeysView.KeyEditorDockPanel]);
    FGlass.ListView(FKeysView.KeyList);
    if FSettingsView.ShortcutSettingsPane<>nil then FGlass.ListView(FSettingsView.ShortcutSettingsPane.ShortcutList);
    FGlass.Surface(FSettingsView.SettingsPane);
    FGlass.Surface(FAboutView.AboutPane);
    if FScriptsFrame<>nil then
    begin
      FGlass.Surface(FScriptsFrame.Workspace);
      FGlass.Lists(FScriptsFrame);
      var Editor := FScriptsFrame.CodeEditor;
      var OldAlpha := Editor.BackgroundAlpha;
      FGlass.Remember(Editor,procedure begin Editor.BackgroundAlpha := OldAlpha end);
      Editor.BackgroundAlpha := GlassContentAlpha;
    end;
    if FSFTPControl<>nil then FSFTPControl.SetGlass(FGlass);
    if FTerminalPanes<>nil then
      for var TerminalPane in FTerminalPanes do TerminalPane.SetGlass(FGlass);
    for var I := 0 to ComponentCount-1 do
      if Components[I] is TNTizginBrowserPane then
        FGlass.Document(TNTizginBrowserPane(Components[I]));
  except
    FreeAndNil(FGlass);
    raise;
  end;
end;

end.
