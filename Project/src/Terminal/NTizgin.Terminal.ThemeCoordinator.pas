unit NTizgin.Terminal.ThemeCoordinator;

interface

uses
  System.Classes, System.Generics.Collections, FMX.Types, FMX.Controls,
  nbDocking.PaneHost, nbDocking.PaneTree, nbDocking.Types,
  NTizgin.Database.Local, NTizgin.Servers.Model,
  NTizgin.Terminal.Pane, NTizgin.Terminal.ThemePanel;

type
  TNTizginTerminalThemeDockPane = class(TnbDockingPaneContent)
  private
    FTargetPane: TNTizginTerminalPane;
    FGroupTree: TPaneTree;
    FPanel: TNTizginTerminalThemePanel;
    FOnCloseRequested: TNotifyEvent;
    procedure HandleCloseAction(Sender: TnbDockingPaneContent;
      const AActionId: string);
    procedure SyncColorsFromTarget;
  protected
    procedure Notification(AComponent: TComponent;
      Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent; AGroupTree: TPaneTree;
      ATargetPane: TNTizginTerminalPane); reintroduce;
    procedure SetTargetPane(AValue: TNTizginTerminalPane);
    property TargetPane: TNTizginTerminalPane read FTargetPane;
    property GroupTree: TPaneTree read FGroupTree;
    property Panel: TNTizginTerminalThemePanel read FPanel;
    property OnCloseRequested: TNotifyEvent read FOnCloseRequested
      write FOnCloseRequested;
  end;

  TNTizginTerminalThemeCoordinator = class(TComponent)
  private
    FDockHost: TnbDockingPaneHost;
    FDatabase: TNTizginLocalDatabase;
    FPanes: TList<TNTizginTerminalPane>;
    FThemePanes: TList<TNTizginTerminalThemeDockPane>;
    function ActiveTerminalPane: TNTizginTerminalPane;
    function FindThemePane(AGroupTree: TPaneTree):
      TNTizginTerminalThemeDockPane;
    function FindThemePaneByPanel(Sender: TObject):
      TNTizginTerminalThemeDockPane;
    procedure HandleThemeSelected(Sender: TObject; const AThemeFile: string);
    procedure HandleFontChanged(Sender: TObject; const AFontFamily: string;
      AFontSize: Single; AFontStyle: TTerminalFontStyle);
    procedure HandlePanelCloseRequested(Sender: TObject);
    procedure SaveAndSync(APane: TNTizginTerminalPane;
      const AThemeFile, AFontFamily: string; AFontSize: Single;
      AFontStyle: TTerminalFontStyle);
  protected
    procedure Notification(AComponent: TComponent;
      Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent; ADockHost: TnbDockingPaneHost;
      ADatabase: TNTizginLocalDatabase; APanes: TList<TNTizginTerminalPane>
      ); reintroduce;
    destructor Destroy; override;
    procedure OpenPanel(ATarget: TNTizginTerminalPane = nil);
    procedure DeactivateContext;
  end;

implementation

uses
  System.SysUtils, NTizgin.Servers.Repository,
  NTizgin.Terminal.ThemePaths;

constructor TNTizginTerminalThemeDockPane.Create(AOwner: TComponent;
  AGroupTree: TPaneTree; ATargetPane: TNTizginTerminalPane);
begin
  inherited Create(AOwner);
  FGroupTree := AGroupTree;
  SetTargetPane(ATargetPane);
  Caption := 'Тема терминала';
  CaptionEditable := False;
  HeaderDragEnabled := False;
  IncludeInGroupCount := False;
  MinPaneWidth := 260;
  Width := 300;
  RemoveHeaderAction('close');
  AddHeaderAction('close', 'x', HandleCloseAction, 'Закрыть');
  if FTargetPane <> nil then
  begin
    Fill.Color := FTargetPane.Fill.Color;
    HeaderBgColor := FTargetPane.HeaderBgColor;
    HeaderTextColor := FTargetPane.HeaderTextColor;
  end;
  FPanel := TNTizginTerminalThemePanel.Create(Self);
  FPanel.Parent := Self;
  FPanel.Align := TAlignLayout.Client;
  FPanel.HeaderLayout.Visible := False;
  FPanel.Visible := True;
end;

procedure TNTizginTerminalThemeDockPane.HandleCloseAction(
  Sender: TnbDockingPaneContent; const AActionId: string);
begin
  if Assigned(FOnCloseRequested) then
    FOnCloseRequested(Self);
end;

procedure TNTizginTerminalThemeDockPane.SetTargetPane(
  AValue: TNTizginTerminalPane);
begin
  if FTargetPane = AValue then
  begin
    SyncColorsFromTarget;
    Exit;
  end;
  if FTargetPane <> nil then
    FTargetPane.RemoveFreeNotification(Self);
  FTargetPane := AValue;
  if FTargetPane <> nil then
    FTargetPane.FreeNotification(Self);
  SyncColorsFromTarget;
end;

procedure TNTizginTerminalThemeDockPane.SyncColorsFromTarget;
begin
  if FTargetPane = nil then Exit;
  Fill.Color := FTargetPane.Fill.Color;
  HeaderBgColor := FTargetPane.HeaderBgColor;
  HeaderTextColor := FTargetPane.HeaderTextColor;
end;

procedure TNTizginTerminalThemeDockPane.Notification(AComponent: TComponent;
  Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (AComponent = FTargetPane) then
    FTargetPane := nil;
end;

constructor TNTizginTerminalThemeCoordinator.Create(AOwner: TComponent;
  ADockHost: TnbDockingPaneHost; ADatabase: TNTizginLocalDatabase;
  APanes: TList<TNTizginTerminalPane>
  );
begin
  inherited Create(AOwner);
  if ADockHost = nil then raise EArgumentNilException.Create('ADockHost');
  if ADatabase = nil then raise EArgumentNilException.Create('ADatabase');
  if APanes = nil then raise EArgumentNilException.Create('APanes');
  FDockHost := ADockHost;
  FDatabase := ADatabase;
  FPanes := APanes;
  FThemePanes := TList<TNTizginTerminalThemeDockPane>.Create;
  FDockHost.FreeNotification(Self);
end;

destructor TNTizginTerminalThemeCoordinator.Destroy;
var
  ThemePane: TNTizginTerminalThemeDockPane;
begin
  for ThemePane in FThemePanes do
  begin
    ThemePane.RemoveFreeNotification(Self);
    ThemePane.OnCloseRequested := nil;
    if ThemePane.Panel <> nil then
    begin
      ThemePane.Panel.OnThemeSelected := nil;
      ThemePane.Panel.OnFontChanged := nil;
    end;
  end;
  FThemePanes.Free;
  inherited;
end;

function TNTizginTerminalThemeCoordinator.ActiveTerminalPane:
  TNTizginTerminalPane;
begin
  Result := nil;
  if (FDockHost <> nil) and
     (FDockHost.ActiveLeafContent is TNTizginTerminalPane) then
    Result := TNTizginTerminalPane(FDockHost.ActiveLeafContent);
end;

function TNTizginTerminalThemeCoordinator.FindThemePane(
  AGroupTree: TPaneTree): TNTizginTerminalThemeDockPane;
var
  Item: TNTizginTerminalThemeDockPane;
begin
  Result := nil;
  for Item in FThemePanes do
    if Item.GroupTree = AGroupTree then Exit(Item);
end;

function TNTizginTerminalThemeCoordinator.FindThemePaneByPanel(
  Sender: TObject): TNTizginTerminalThemeDockPane;
var
  Item: TNTizginTerminalThemeDockPane;
begin
  Result := nil;
  for Item in FThemePanes do
    if Item.Panel = Sender then Exit(Item);
end;

procedure TNTizginTerminalThemeCoordinator.OpenPanel(
  ATarget: TNTizginTerminalPane);
var
  ThemePane: TNTizginTerminalThemeDockPane;
  ThemeLeaf: TPaneLeaf;
begin
  if ATarget = nil then ATarget := ActiveTerminalPane;
  if (ATarget = nil) or (FDockHost = nil) then Exit;
  ThemePane := FindThemePane(FDockHost.Tree);
  if ThemePane <> nil then
  begin
    ThemePane.SetTargetPane(ATarget);
    FDockHost.ActivateContent(ThemePane);
    ThemePane.Panel.ShowForServer(ATarget.Server);
    Exit;
  end;
  ThemePane := TNTizginTerminalThemeDockPane.Create(FDockHost,
    FDockHost.Tree, ATarget);
  ThemePane.FreeNotification(Self);
  ThemePane.OnCloseRequested := HandlePanelCloseRequested;
  ThemePane.Panel.OnThemeSelected := HandleThemeSelected;
  ThemePane.Panel.OnFontChanged := HandleFontChanged;
  ThemePane.Panel.ShowForServer(ATarget.Server);
  FThemePanes.Add(ThemePane);
  ThemeLeaf := FDockHost.SplitActive(sdRight, ThemePane);
  FDockHost.SetLeafLogicalSize(ThemeLeaf, 300);
end;

procedure TNTizginTerminalThemeCoordinator.HandlePanelCloseRequested(
  Sender: TObject);
var
  ThemePane: TNTizginTerminalThemeDockPane;
begin
  if not (Sender is TNTizginTerminalThemeDockPane) then Exit;
  ThemePane := TNTizginTerminalThemeDockPane(Sender);

  { CloseActive frees content asynchronously. Remove it from the coordinator
    first so OpenPanel cannot reactivate an object already queued for Free. }
  FThemePanes.Remove(ThemePane);
  ThemePane.OnCloseRequested := nil;
  ThemePane.Panel.OnThemeSelected := nil;
  ThemePane.Panel.OnFontChanged := nil;
  ThemePane.SetTargetPane(nil);

  if FDockHost = nil then Exit;
  FDockHost.ActivateContent(ThemePane);
  if FDockHost.ActiveLeafContent = ThemePane then
    FDockHost.CloseActive;
end;

procedure TNTizginTerminalThemeCoordinator.DeactivateContext;
begin
end;

procedure TNTizginTerminalThemeCoordinator.HandleThemeSelected(Sender: TObject;
  const AThemeFile: string);
var
  ThemePane: TNTizginTerminalThemeDockPane;
  Pane: TNTizginTerminalPane;
begin
  ThemePane := FindThemePaneByPanel(Sender);
  if ThemePane = nil then Exit;
  Pane := ThemePane.TargetPane;
  if Pane = nil then Exit;
  SaveAndSync(Pane, AThemeFile, Pane.Server.FontFamily,
    Pane.Server.FontSize, Pane.Server.FontStyle);
end;

procedure TNTizginTerminalThemeCoordinator.HandleFontChanged(Sender: TObject;
  const AFontFamily: string; AFontSize: Single;
  AFontStyle: TTerminalFontStyle);
var
  ThemePane: TNTizginTerminalThemeDockPane;
  Pane: TNTizginTerminalPane;
begin
  ThemePane := FindThemePaneByPanel(Sender);
  if ThemePane = nil then Exit;
  Pane := ThemePane.TargetPane;
  if Pane = nil then Exit;
  SaveAndSync(Pane, Pane.Server.ThemeFile, AFontFamily, AFontSize, AFontStyle);
end;

procedure TNTizginTerminalThemeCoordinator.SaveAndSync(
  APane: TNTizginTerminalPane; const AThemeFile, AFontFamily: string;
  AFontSize: Single; AFontStyle: TTerminalFontStyle);
var
  Repository: TLocalServersRepository;
  Server: TLocalServer;
  Pane: TNTizginTerminalPane;
  ThemePane: TNTizginTerminalThemeDockPane;
begin
  if APane = nil then Exit;
  Server := APane.Server;
  Server.ThemeFile := NTizginTerminalThemeStorageName(AThemeFile);
  Server.FontFamily := AFontFamily;
  Server.FontSize := AFontSize;
  Server.FontStyle := AFontStyle;
  begin
    Repository := TLocalServersRepository.Create(FDatabase);
    try
      Repository.SaveTerminalSettings(Server.Id, Server.ThemeFile,
        Server.FontFamily, Server.FontSize, Server.FontStyle);
    finally
      Repository.Free;
    end;
  end;
  for Pane in FPanes do
    if (Pane.ServerId = Server.Id) and Pane.AcceptsSettings then
      Pane.UpdateServerSettings(Server);
  for ThemePane in FThemePanes do
    if (ThemePane.TargetPane <> nil) and
       (ThemePane.TargetPane.ServerId = Server.Id) then
    begin
      ThemePane.SetTargetPane(ThemePane.TargetPane);
      ThemePane.Panel.ShowForServer(Server);
    end;
end;

procedure TNTizginTerminalThemeCoordinator.Notification(AComponent: TComponent;
  Operation: TOperation);
var
  Index: Integer;
begin
  inherited;
  if Operation <> opRemove then Exit;
  if AComponent = FDockHost then FDockHost := nil;
  if (FThemePanes <> nil) and
     (AComponent is TNTizginTerminalThemeDockPane) then
  begin
    Index := FThemePanes.IndexOf(TNTizginTerminalThemeDockPane(AComponent));
    if Index >= 0 then FThemePanes.Delete(Index);
  end;
end;

end.
