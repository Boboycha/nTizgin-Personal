unit NTizgin.Terminal.Pane;

interface

uses
  System.Classes, System.Actions, System.Types, System.UITypes, System.Rtti,
  FMX.Types, FMX.ActnList,
  FMX.Controls, FMX.Layouts, FMX.Objects, FMX.StdCtrls, FMX.Edit,
  nbDocking.Types, ModernSSHClient, Terminal.Control, nbCodeEditor, nbTextDocument,
  NTizgin.Servers.Model, NTizgin.Database.Local,
  NTizgin.SFTP.Types, NTizgin.SFTP.Control, NTizgin.SFTP.TransferManager,
  NTizgin.Scripts.Model, NTizgin.Scripts.Repository,
  NTizgin.Servers.Repository, NTizgin.Terminal.ScriptsPanel,
  UniList.Control, UniList.Items, NTizgin.UI.Shortcuts;

type
  TNTizginTerminalPane = class;
  TTerminalThemeRequestedEvent = procedure(Sender: TNTizginTerminalPane) of object;
  TTerminalInputEvent = procedure(Sender: TNTizginTerminalPane;
    const AData: string) of object;
  TTerminalBroadcastToggleEvent = procedure(
    Sender: TNTizginTerminalPane) of object;
  TTerminalFocusModeEvent = procedure(Sender: TNTizginTerminalPane) of object;
  TNTizginTerminalState = (mtsCreated, mtsConnecting, mtsAuthenticating,
    mtsConnected, mtsDisconnected, mtsError, mtsClosing);

  TNTizginTerminalPane = class(TnbDockingPaneContent)
  private
    FServerId: Integer;
    FInstanceNumber: Integer;
    FSSHClient: TnbSSHClient;
    FTerminal: TnbTerminalControl;
    FLocalTerminal: Boolean;
    FClosing: Boolean;
    FRetrying: Boolean;
    FWasConnected: Boolean;
    FReconnectAttempt: Integer;
    FReconnectTimer: TTimer;
    FState: TNTizginTerminalState;
    FStatusLabel: TLabel;
    FBroadcastLabel: TLabel;
    FErrorOverlay: TRectangle;
    FErrorCard: TRectangle;
    FErrorActions: TLayout;
    FErrorTitleLabel: TLabel;
    FErrorMessageLabel: TLabel;
    FRetryButton: TButton;
    FOverlayCloseButton: TButton;
    FAppBackground: TAlphaColor;
    FAppSurface: TAlphaColor;
    FAppText: TAlphaColor;
    FAppAccent: TAlphaColor;
    FTerminalThemeName: string;
    FTerminalThemePath: string;
    FServer: TLocalServer;
    FOnThemeRequested: TTerminalThemeRequestedEvent;
    FCommands: TActionList;
    FActTerminalTheme: TAction;
    FActTerminalBroadcast: TAction;
    FActTerminalFocus: TAction;
    FActTerminalScripts: TAction;
    FActTerminalRetry: TAction;
    FActTerminalClose: TAction;
    FInBroadcast: Boolean;
    FOnInput: TTerminalInputEvent;
    FOnBroadcastToggle: TTerminalBroadcastToggleEvent;
    FOnFocusModeRequested: TTerminalFocusModeEvent;
    FOnSFTPPathHistoryNeeded: TNTizginSFTPPathHistoryNeededEvent;
    FOnSFTPPathHistoryChanged: TNTizginSFTPPathHistoryChangedEvent;
    FSFTPDatabase: TNTizginLocalDatabase;
    FSFTPTransferManager: TNTizginSFTPTransferManager;
    FSFTPControl: TNTizginSFTPControl;
    FSFTPSplitter: TSplitter;
    FScriptRepository: TNTizginScriptsRepository;
    FScriptsFrame: TNTizginTerminalScriptsPanel;
    FScriptsPanel: TLayout;
    FScriptsToolbar: TLayout;
    FScriptsList: TUniListView;
    FScriptsDocument: TnbTextDocument;
    FScriptsEditor: TnbCodeEditor;
    FScriptsStatusLabel: TLabel;
    FScriptsVariableInfoLabel: TLabel;
    FScriptsVariableList: TUniListView;
    FScriptsVariableValueEdit: TEdit;
    FScriptsVariableValuesList: TUniListView;
    FScriptsVariableValueAddButton: TButton;
    FScriptsVariableValueDeleteButton: TButton;
    FScriptsVariableSaveButton: TButton;
    FScriptsRunButton: TButton;
    FScriptsCloseButton: TButton;
    FScriptsSplitter: TSplitter;
    FScripts: TNTizginScriptArray;
    FScriptVariables: TNTizginScriptVariableArray;
    FSelectedScriptId: Integer;
    FSelectedScriptVariableId: Integer;
    FPwdPending: Boolean;
    FPwdCapture: string;
    FPwdMarkerStart: string;
    FPwdMarkerEnd: string;
    FPwdNavigationSource: TNTizginSFTPNavigationSource;
    FPwdSyncTimer: TTimer;
    FTerminalInputLine: string;
    procedure BuildVisualShell;
    procedure HandleThemeAction(Sender: TnbDockingPaneContent;
      const AActionId: string);
    procedure HandleCloseAction(Sender: TnbDockingPaneContent;
      const AActionId: string);
    procedure ActTerminalThemeExecute(Sender: TObject);
    procedure ActTerminalBroadcastExecute(Sender: TObject);
    procedure ActTerminalFocusExecute(Sender: TObject);
    procedure ActTerminalScriptsExecute(Sender: TObject);
    procedure ActTerminalRetryExecute(Sender: TObject);
    procedure ActTerminalCloseExecute(Sender: TObject);
    procedure TerminalActionUpdate(Sender: TObject);
    procedure HandleTerminalEnter(Sender: TObject);
    procedure HandleTerminalMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Single);
    procedure HandleUserInput(const AData: string);
    procedure HandleBroadcastAction(Sender: TnbDockingPaneContent;
      const AActionId: string);
    procedure HandleFocusAction(Sender: TnbDockingPaneContent;
      const AActionId: string);
    procedure HandleSFTPAction(Sender: TnbDockingPaneContent;
      const AActionId: string);
    procedure HandleScriptsAction(Sender: TnbDockingPaneContent;
      const AActionId: string);
    procedure HandleSFTPNavigation(Sender: TObject; const APath: string;
      ASource: TNTizginSFTPNavigationSource);
    procedure HandleHostOutput(var S: string);
    procedure ToggleSFTP;
    procedure OpenSFTP;
    procedure CloseSFTP;
    function IsGroupedTerminal: Boolean;
    procedure ToggleScripts;
    procedure OpenScripts;
    procedure CloseScripts;
    procedure ReloadScripts;
    procedure RefreshScriptsList;
    procedure SelectScript(AIndex: Integer);
    procedure RefreshScriptVariables;
    procedure SelectScriptVariable(AIndex: Integer);
    procedure ScriptsListItemClick(Sender: TObject; const AItemIndex: Integer);
    procedure ScriptsVariableListItemClick(Sender: TObject; const AItemIndex: Integer);
    procedure ScriptsVariableSaveClick(Sender: TObject);
    procedure ScriptsVariableValueAddClick(Sender: TObject);
    procedure ScriptsVariableValueDeleteClick(Sender: TObject);
    procedure ScriptsVariableValueEdited(Sender: TObject; AItem: TUniListItem;
      const AFieldName: string; const AOldValue, ANewValue: TValue);
    procedure ScriptsRunButtonClick(Sender: TObject);
    procedure ScriptsCloseButtonClick(Sender: TObject);
    procedure ApplyScriptsTheme;
    function ScriptSyntaxFor(const AScript: TNTizginScript): string;
    function CurrentScriptVariable: TNTizginScriptVariable;
    function CurrentScriptListValue: string;
    function BuildScriptContext(const AScript: TNTizginScript): TNTizginScriptRunContext;
    function ExpandScriptForTerminal(const AScript: TNTizginScript): string;
    function EncodeScriptBody(const AText: string): string;
    function ShellQuote(const AText: string): string;
    procedure RunScriptInTerminal(const AScript: TNTizginScript);
    procedure RequestTerminalPath(ASource: TNTizginSFTPNavigationSource;
      const AChangeToPath: string = '');
    procedure HandlePwdSyncTimer(Sender: TObject);
    procedure HandleReconnectTimer(Sender: TObject);
    procedure ScheduleReconnect;
    procedure CancelReconnect;
    procedure UpdateBroadcastVisual;
    procedure HandleConnecting(Sender: TObject);
    procedure HandleAuthenticating(Sender: TObject);
    procedure HandleConnected(Sender: TObject);
    procedure HandleDisconnected(Sender: TObject);
    procedure HandleError(Sender: TObject; const AMsg: string);
    procedure SetSessionState(AState: TNTizginTerminalState;
      const AStatus: string);
    procedure ShowErrorOverlay(const ATitle, AMessage: string);
    procedure HideErrorOverlay;
    procedure ApplyBorderState;
    procedure LogLifecycle(const AMessage: string);
    function EndpointText: string;
  protected
    procedure DoPaneActivate; override;
    procedure DoPaneDeactivate; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function CanClose: Boolean; override;
    procedure Activate;
    procedure Prepare(const AServer: TLocalServer);
    procedure StartLocal;
    procedure Connect(const AServer: TLocalServer; const AKey: TLocalSSHKey);
    procedure Disconnect;
    procedure NetworkChanged;
    procedure SendRaw(const AData: string);
    procedure SetInBroadcast(AValue: Boolean);
    procedure UpdateFocusModeVisual(AEnabled: Boolean);
    procedure FocusTerminal;
    procedure ApplyTheme(const AThemeFile: string);
    procedure ApplyAppTheme(ABackground, ASurface, AText,
      AAccent: TAlphaColor);
    procedure ApplyFontSettings(const AFontFamily: string; AFontSize: Single;
      AFontStyle: TTerminalFontStyle);
    procedure UpdateServerSettings(const AServer: TLocalServer);
    procedure ConfigureSFTP(ADatabase: TNTizginLocalDatabase;
      ATransferManager: TNTizginSFTPTransferManager);
    procedure ConfigureScripts(ADatabase: TNTizginLocalDatabase;
      AServerRepository: TLocalServersRepository);
    function AcceptsSettings: Boolean;
    function TryHandleShortcut(ACommand: TNTizginShortcutCommand;
      AFocused: TFmxObject): Boolean;
    function TryHandleFindShortcut(var Key: Word; var KeyChar: WideChar;
      Shift: TShiftState; AFocused: TFmxObject): Boolean;
    property Server: TLocalServer read FServer;
    property IsLocalTerminal: Boolean read FLocalTerminal;
    property ServerId: Integer read FServerId;
    property InstanceNumber: Integer read FInstanceNumber
      write FInstanceNumber;
    property OnThemeRequested: TTerminalThemeRequestedEvent
      read FOnThemeRequested write FOnThemeRequested;
    property InBroadcast: Boolean read FInBroadcast;
    property OnInput: TTerminalInputEvent read FOnInput write FOnInput;
    property OnBroadcastToggle: TTerminalBroadcastToggleEvent
      read FOnBroadcastToggle write FOnBroadcastToggle;
    property OnFocusModeRequested: TTerminalFocusModeEvent
      read FOnFocusModeRequested write FOnFocusModeRequested;
    property OnSFTPPathHistoryNeeded: TNTizginSFTPPathHistoryNeededEvent
      read FOnSFTPPathHistoryNeeded write FOnSFTPPathHistoryNeeded;
    property OnSFTPPathHistoryChanged: TNTizginSFTPPathHistoryChangedEvent
      read FOnSFTPPathHistoryChanged write FOnSFTPPathHistoryChanged;
  end;

implementation

uses
  System.SysUtils, System.StrUtils, System.Math, System.IOUtils, System.NetEncoding, FMX.Graphics,
  Terminal.Theme, GoghThemeLoader, NTizgin.Terminal.ThemePaths, NTizgin.UI.Icons,
  NTizgin.App.Paths, NTizgin.Platform.Fonts;

function TNTizginTerminalPane.TryHandleFindShortcut(var Key: Word;
  var KeyChar: WideChar; Shift: TShiftState; AFocused: TFmxObject): Boolean;
var
  Obj: TFmxObject;
begin
  Result := False;
  if FScriptsFrame = nil then
    Exit;
  Obj := AFocused;
  while Obj <> nil do
  begin
    if Obj = FScriptsFrame then
      Exit(FScriptsFrame.TryHandleFindShortcut(Key, KeyChar, Shift));
    if Obj = Self then
      Break;
    Obj := Obj.Parent;
  end;
end;
function TNTizginTerminalPane.TryHandleShortcut(
  ACommand: TNTizginShortcutCommand; AFocused: TFmxObject): Boolean;
var
  Obj: TFmxObject;

  function FocusedWithin(AParent: TFmxObject): Boolean;
  var
    Current: TFmxObject;
  begin
    Current := AFocused;
    while Current <> nil do
    begin
      if Current = AParent then Exit(True);
      Current := Current.Parent;
    end;
    Result := False;
  end;

begin
  Result := False;
  Obj := AFocused;
  while (Obj <> nil) and (Obj <> Self) do
    Obj := Obj.Parent;
  if Obj <> Self then Exit;

  if (FSFTPControl <> nil) and FocusedWithin(FSFTPControl) and
     FSFTPControl.TryHandleShortcut(ACommand, AFocused) then
    Exit(True);

  if (FScriptsFrame <> nil) and FocusedWithin(FScriptsFrame) and
     (ACommand = mscScriptExecute) then
  begin
    if FScriptsRunButton.Enabled then
    begin
      ScriptsRunButtonClick(nil);
      Exit(True);
    end;
  end;
end;
procedure TNTizginTerminalPane.BuildVisualShell;
begin
  EnsureFooter;
  Footer.Height := 24;
  Footer.Visible := True;
  FStatusLabel := TLabel.Create(Self);
  FStatusLabel.Parent := Footer;
  FStatusLabel.Align := TAlignLayout.Client;
  FStatusLabel.Margins.Rect := RectF(8, 0, 8, 0);
  FStatusLabel.AutoSize := False;
  FStatusLabel.TextSettings.VertAlign := TTextAlign.Center;
  FStatusLabel.HitTest := False;
  FBroadcastLabel := TLabel.Create(Self);
  FBroadcastLabel.Parent := Footer;
  FBroadcastLabel.Align := TAlignLayout.Right;
  FBroadcastLabel.Width := 84;
  FBroadcastLabel.Text := '';
  FBroadcastLabel.HitTest := False;
  FErrorOverlay := TRectangle.Create(Self);
  FErrorOverlay.Parent := Self;
  FErrorOverlay.Align := TAlignLayout.Client;
  FErrorOverlay.Fill.Color := $66000000;
  FErrorOverlay.Stroke.Kind := TBrushKind.None;
  FErrorOverlay.Visible := False;

  FErrorCard := TRectangle.Create(Self);
  FErrorCard.Parent := FErrorOverlay;
  FErrorCard.Align := TAlignLayout.Center;
  FErrorCard.Width := 380;
  FErrorCard.Height := 184;
  FErrorCard.XRadius := 6;
  FErrorCard.YRadius := 6;
  FErrorCard.Stroke.Thickness := 1;

  FErrorTitleLabel := TLabel.Create(Self);
  FErrorTitleLabel.Parent := FErrorCard;
  FErrorTitleLabel.Align := TAlignLayout.Top;
  FErrorTitleLabel.Height := 48;
  FErrorTitleLabel.Margins.Rect := RectF(18, 12, 18, 0);
  FErrorTitleLabel.TextSettings.Font.Size := 16;
  FErrorTitleLabel.TextSettings.VertAlign := TTextAlign.Center;
  FErrorTitleLabel.StyledSettings := FErrorTitleLabel.StyledSettings -
    [TStyledSetting.Size, TStyledSetting.FontColor];

  FErrorMessageLabel := TLabel.Create(Self);
  FErrorMessageLabel.Parent := FErrorCard;
  FErrorMessageLabel.Align := TAlignLayout.Client;
  FErrorMessageLabel.Margins.Rect := RectF(18, 2, 18, 8);
  FErrorMessageLabel.WordWrap := True;
  FErrorMessageLabel.StyledSettings := FErrorMessageLabel.StyledSettings -
    [TStyledSetting.FontColor];

  FErrorActions := TLayout.Create(Self);
  FErrorActions.Parent := FErrorCard;
  FErrorActions.Align := TAlignLayout.Bottom;
  FErrorActions.Height := 48;
  FErrorActions.Padding.Rect := RectF(12, 4, 12, 10);

  FOverlayCloseButton := TButton.Create(Self);
  FOverlayCloseButton.Parent := FErrorActions;
  FOverlayCloseButton.Align := TAlignLayout.Right;
  FOverlayCloseButton.Width := 118;
  FOverlayCloseButton.Margins.Left := 8;
  FOverlayCloseButton.Action := FActTerminalClose;

  FRetryButton := TButton.Create(Self);
  FRetryButton.Parent := FErrorActions;
  FRetryButton.Align := TAlignLayout.Right;
  FRetryButton.Width := 148;
  FRetryButton.Action := FActTerminalRetry;
end;

function BlendColor(A, B: TAlphaColor; T: Single): TAlphaColor;
var
  AR, AG, AB, BR, BG, BB: Byte;
begin
  AR := (A shr 16) and $FF; AG := (A shr 8) and $FF; AB := A and $FF;
  BR := (B shr 16) and $FF; BG := (B shr 8) and $FF; BB := B and $FF;
  Result := $FF000000 or
    (TAlphaColor(Round(AR + (BR - AR) * T)) shl 16) or
    (TAlphaColor(Round(AG + (BG - AG) * T)) shl 8) or
    TAlphaColor(Round(AB + (BB - AB) * T));
end;

function EditorPaletteFromTheme(ATheme: TTerminalTheme): TnbCodeEditorPalette;
begin
  Result.Background := ATheme.DefaultBG;
  Result.Text := ATheme.DefaultFG;
  Result.MutedText := BlendColor(ATheme.DefaultFG, ATheme.DefaultBG, 0.35);
  Result.Selection := BlendColor(ATheme.DefaultBG, ATheme.AnsiColors[4], 0.35);
  Result.CurrentLine := BlendColor(ATheme.DefaultBG, ATheme.DefaultFG, 0.12);
  Result.GutterBackground := ATheme.DefaultBG;
  Result.GutterBorder := BlendColor(ATheme.DefaultBG, ATheme.DefaultFG, 0.18);
  Result.LineNumber := BlendColor(ATheme.DefaultBG, ATheme.DefaultFG, 0.45);
  Result.ActiveLineNumber := ATheme.AnsiColors[12];
  Result.Caret := ATheme.DefaultFG;
  Result.Keyword := ATheme.AnsiColors[4];
  Result.KeywordAlt := ATheme.AnsiColors[5];
  Result.KeywordControl := ATheme.AnsiColors[13];
  Result.StringColor := ATheme.AnsiColors[2];
  Result.NumberColor := ATheme.AnsiColors[3];
  Result.CommentColor := BlendColor(ATheme.DefaultFG, ATheme.DefaultBG, 0.4);
  Result.DirectiveColor := ATheme.AnsiColors[3];
  Result.FieldColor := ATheme.AnsiColors[6];
  Result.FunctionColor := ATheme.AnsiColors[14];
  Result.PunctuationColor := ATheme.DefaultFG;
  Result.SelectorColor := ATheme.AnsiColors[4];
  Result.AttributeColor := ATheme.AnsiColors[3];
  Result.ErrorColor := ATheme.AnsiColors[9];
end;

procedure TNTizginTerminalPane.ApplyAppTheme(ABackground, ASurface, AText,
  AAccent: TAlphaColor);
begin
  FAppBackground := ABackground;
  FAppSurface := ASurface;
  FAppText := AText;
  FAppAccent := AAccent;
  HeaderBgColor := ASurface;
  HeaderTextColor := AText;
  Footer.Fill.Color := ASurface;
  FStatusLabel.TextSettings.FontColor := AText;
  FBroadcastLabel.TextSettings.FontColor := AAccent;
  FErrorOverlay.Fill.Color := $66000000;
  FErrorCard.Fill.Color := ASurface;
  FErrorCard.Stroke.Color := BlendColor(ASurface, AAccent, 0.72);
  FErrorTitleLabel.TextSettings.FontColor := AAccent;
  FErrorMessageLabel.TextSettings.FontColor := AText;
  if FSFTPControl <> nil then
    FSFTPControl.ApplyColors(ABackground, ASurface, AText, AAccent);
  ApplyScriptsTheme;
  ApplyBorderState;
  UpdateBroadcastVisual;
end;

procedure TNTizginTerminalPane.UpdateBroadcastVisual;
begin
  if FBroadcastLabel = nil then Exit;
  if FInBroadcast then
  begin
    FBroadcastLabel.Text := 'BROADCAST';
    HeaderBgColor := BlendColor(FAppSurface, FAppAccent, 0.28);
  end
  else
  begin
    FBroadcastLabel.Text := '';
    HeaderBgColor := FAppSurface;
  end;
  if FState = mtsError then
    HeaderTextColor := FAppAccent
  else
    HeaderTextColor := FAppText;
  ApplyBorderState;
end;

procedure TNTizginTerminalPane.DoPaneActivate;
begin
  inherited;
  ApplyBorderState;
end;

procedure TNTizginTerminalPane.DoPaneDeactivate;
begin
  inherited;
  ApplyBorderState;
end;

procedure TNTizginTerminalPane.ActTerminalRetryExecute(Sender: TObject);
begin
  if FClosing or FRetrying or FLocalTerminal then Exit;
  CancelReconnect;
  FRetrying := True;
  try
    LogLifecycle('retry ' + EndpointText);
    HideErrorOverlay;
    FSSHClient.Disconnect;
    SetSessionState(mtsConnecting, 'Повторное подключение к ' + EndpointText + '...');
    FSSHClient.Connect;
  finally
    FRetrying := False;
  end;
end;

procedure TNTizginTerminalPane.SetSessionState(AState: TNTizginTerminalState;
  const AStatus: string);
begin
  FState := AState;
  if AState = mtsError then
    HeaderTextColor := FAppAccent
  else
    HeaderTextColor := FAppText;
  if FStatusLabel <> nil then
    FStatusLabel.Text := AStatus;
  ApplyBorderState;
end;

procedure TNTizginTerminalPane.ShowErrorOverlay(const ATitle,
  AMessage: string);
begin
  FErrorTitleLabel.Text := ATitle;
  FErrorMessageLabel.Text := AMessage;
  FErrorCard.Width := Min(380, Max(260, Width - 48));
  FErrorOverlay.Visible := True;
  FErrorOverlay.BringToFront;
  ApplyBorderState;
end;

procedure TNTizginTerminalPane.HideErrorOverlay;
begin
  if FErrorOverlay <> nil then
    FErrorOverlay.Visible := False;
end;

procedure TNTizginTerminalPane.ApplyBorderState;
begin
  Stroke.Kind := TBrushKind.Solid;
  if FInBroadcast then
    Stroke.Thickness := 2
  else
    Stroke.Thickness := 1;
  if FInBroadcast or (FState = mtsError) or Active then
  begin
    Stroke.Color := FAppAccent;
  end
  else
  begin
    Stroke.Color := BlendColor(FAppSurface, FAppText, 0.22);
  end;
end;

procedure TNTizginTerminalPane.LogLifecycle(const AMessage: string);
begin
  try
    TFile.AppendAllText(NTizginDataFile('ntizgin.log'),
      FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now) +
      ' [terminal] ' + AMessage + sLineBreak, TEncoding.UTF8);
  except
    // Logging must not break the SSH lifecycle.
  end;
end;

function TNTizginTerminalPane.EndpointText: string;
begin
  Result := Format('%s@%s:%d', [FServer.Username, FServer.Host, FServer.Port]);
end;
procedure TNTizginTerminalPane.ApplyFontSettings(const AFontFamily: string;
  AFontSize: Single; AFontStyle: TTerminalFontStyle);
var
  Family: string;
  Size: Single;
begin
  Family := ResolveMonospaceFontFamily(AFontFamily);

  Size := AFontSize;
  if Size <= 0 then
    Size := 13;
  FTerminal.FontFamily := Family;
  FTerminal.FontSize := Size;
  if FSFTPControl <> nil then
    FSFTPControl.SetListFontSize(Size);
  FTerminal.FontBold := AFontStyle in [tfsBold, tfsBoldItalic];
  FTerminal.FontItalic := AFontStyle in [tfsItalic, tfsBoldItalic];
end;

procedure TNTizginTerminalPane.ApplyTheme(const AThemeFile: string);
var
  ThemePath, ErrorMessage: string;
  ThemeInfo: TGoghThemeInfo;
begin
  ThemePath := NTizginResolveTerminalTheme(AThemeFile);
  FTerminalThemePath := ThemePath;
  FTerminalThemeName := '';
  if (ThemePath <> '') and TGoghThemeLoader.PeekInfo(ThemePath, ThemeInfo) then
    FTerminalThemeName := ThemeInfo.Name;
  if FTerminalThemeName = '' then
    FTerminalThemeName := TPath.GetFileNameWithoutExtension(AThemeFile);
  if (ThemePath = '') or
    not FTerminal.LoadThemeFromFile(ThemePath, ErrorMessage) then
    FTerminal.LoadDefaultTheme;
  ApplyAppTheme(FTerminal.Theme.DefaultBG,
    BlendColor(FTerminal.Theme.DefaultBG, FTerminal.Theme.DefaultFG, 0.08),
    FTerminal.Theme.DefaultFG, FTerminal.Theme.AnsiColors[6]);
  if FSFTPControl <> nil then
    FSFTPControl.LoadListThemeFromFile(FTerminalThemePath);
end;
procedure TNTizginTerminalPane.Activate;
begin
  RequestActivate;
end;

constructor TNTizginTerminalPane.Create(AOwner: TComponent);
begin
  inherited;
  FState := mtsCreated;
  FReconnectTimer := TTimer.Create(Self);
  FReconnectTimer.Enabled := False;
  FReconnectTimer.Interval := 2000;
  FReconnectTimer.OnTimer := HandleReconnectTimer;
  FPwdSyncTimer := TTimer.Create(Self);
  FPwdSyncTimer.Enabled := False;
  FPwdSyncTimer.Interval := 150;
  FPwdSyncTimer.OnTimer := HandlePwdSyncTimer;
  FCommands := TActionList.Create(Self);
  FActTerminalTheme := TAction.Create(FCommands);
  FActTerminalTheme.ActionList := FCommands;
  FActTerminalTheme.Category := 'Terminal';
  FActTerminalTheme.Text := 'Тема терминала';
  FActTerminalTheme.Hint := 'Изменить тему терминала';
  FActTerminalTheme.ImageIndex := NTizginIconIndex(miTheme);
  FActTerminalTheme.OnExecute := ActTerminalThemeExecute;
  FActTerminalTheme.OnUpdate := TerminalActionUpdate;
  FActTerminalBroadcast := TAction.Create(FCommands);
  FActTerminalBroadcast.ActionList := FCommands;
  FActTerminalBroadcast.Category := 'Terminal';
  FActTerminalBroadcast.Text := 'B';
  FActTerminalBroadcast.Hint := 'Broadcast';
  FActTerminalBroadcast.OnExecute := ActTerminalBroadcastExecute;
  FActTerminalBroadcast.OnUpdate := TerminalActionUpdate;
  FActTerminalFocus := TAction.Create(FCommands);
  FActTerminalFocus.ActionList := FCommands;
  FActTerminalFocus.Category := 'Terminal';
  FActTerminalFocus.Text := 'Focus';
  FActTerminalFocus.Hint := 'Режим фокусировки';
  FActTerminalFocus.OnExecute := ActTerminalFocusExecute;
  FActTerminalFocus.OnUpdate := TerminalActionUpdate;
  FActTerminalScripts := TAction.Create(FCommands);
  FActTerminalScripts.ActionList := FCommands;
  FActTerminalScripts.Category := 'Terminal';
  FActTerminalScripts.Text := 'Скрипты';
  FActTerminalScripts.Hint := 'Скрипты';
  FActTerminalScripts.ImageIndex := NTizginIconIndex(miScripts);
  FActTerminalScripts.OnExecute := ActTerminalScriptsExecute;
  FActTerminalScripts.OnUpdate := TerminalActionUpdate;
  FActTerminalRetry := TAction.Create(FCommands);
  FActTerminalRetry.ActionList := FCommands;
  FActTerminalRetry.Category := 'Terminal';
  FActTerminalRetry.Text := 'Повторить';
  FActTerminalRetry.Hint := 'Переподключиться';
  FActTerminalRetry.OnExecute := ActTerminalRetryExecute;
  FActTerminalRetry.OnUpdate := TerminalActionUpdate;
  FActTerminalClose := TAction.Create(FCommands);
  FActTerminalClose.ActionList := FCommands;
  FActTerminalClose.Category := 'Terminal';
  FActTerminalClose.Text := 'Закрыть';
  FActTerminalClose.Hint := 'Закрыть терминал';
  FActTerminalClose.ImageIndex := NTizginIconIndex(miClose);
  FActTerminalClose.OnExecute := ActTerminalCloseExecute;
  FActTerminalClose.OnUpdate := TerminalActionUpdate;
  RemoveHeaderAction('close');
  AddHeaderAction('broadcast', 'B', HandleBroadcastAction, 'Broadcast');
  AddHeaderAction('focus', 'focus', HandleFocusAction,
    FActTerminalFocus.Hint);
  AddHeaderAction('sftp', NTizginIconGlyph(miSFTP), HandleSFTPAction,
    'Файлы SFTP');
  AddHeaderAction('scripts', NTizginIconGlyph(miScripts), HandleScriptsAction,
    FActTerminalScripts.Hint);
  AddHeaderAction('theme', NTizginIconGlyph(miTheme), HandleThemeAction,
    FActTerminalTheme.Hint);
  AddHeaderAction('close', NTizginIconGlyph(miClose), HandleCloseAction,
    FActTerminalClose.Hint);
  FSSHClient := TnbSSHClient.Create(Self);
  FSSHClient.OnConnecting := HandleConnecting;
  FSSHClient.OnAuthenticating := HandleAuthenticating;
  FSSHClient.OnConnected := HandleConnected;
  FSSHClient.OnDisconnected := HandleDisconnected;
  FSSHClient.OnError := HandleError;

  FTerminal := TnbTerminalControl.Create(Self);
  FTerminal.Parent := Self;
  FTerminal.Align := TAlignLayout.Client;
  FTerminal.Margins.Rect := RectF(6, 1, 6, 1);
  FTerminal.SSHClient := FSSHClient;
  FTerminal.OnEnter := HandleTerminalEnter;
  FTerminal.OnMouseDown := HandleTerminalMouseDown;
  FTerminal.OnUserInput := HandleUserInput;
  FTerminal.OnHostOutput := HandleHostOutput;
  FTerminal.SemanticHighlighting := True;
  BuildVisualShell;
  ApplyFontSettings('', 0, tfsRegular);
  SetSessionState(mtsCreated, 'Готово');
end;

destructor TNTizginTerminalPane.Destroy;
begin
  FClosing := True;
  CancelReconnect;
  CloseScripts;
  CloseSFTP;
  FreeAndNil(FScriptRepository);
  if FTerminal <> nil then
  begin
    FTerminal.OnUserInput := nil;
    FTerminal.OnHostOutput := nil;
    FTerminal.StopLocalSession;
    FTerminal.SSHClient := nil;
  end;
  if FSSHClient <> nil then
  begin
    FSSHClient.OnConnecting := nil;
    FSSHClient.OnAuthenticating := nil;
    FSSHClient.OnConnected := nil;
    FSSHClient.OnDisconnected := nil;
    FSSHClient.OnError := nil;
    FSSHClient.Disconnect;
  end;
  inherited;
end;

function TNTizginTerminalPane.CanClose: Boolean;
begin
  if FSFTPControl <> nil then
    FSFTPControl.RestoreEditor;
  Result := inherited CanClose;
end;

procedure TNTizginTerminalPane.Connect(const AServer: TLocalServer;
  const AKey: TLocalSSHKey);
begin
  FLocalTerminal := False;
  CancelReconnect;
  FTerminal.ShowSSHErrors := False;
  FWasConnected := False;
  FReconnectAttempt := 0;
  Prepare(AServer);
  FSSHClient.Host := Trim(AServer.Host);
  FSSHClient.Port := AServer.Port.ToString;
  FSSHClient.User := Trim(AServer.Username);
  FSSHClient.Password := '';
  FSSHClient.KeyPath := '';
  FSSHClient.Passphrase := '';
  FSSHClient.ClearPrivateKeyData;

  if FSSHClient.Host = '' then
  begin
    SetSessionState(mtsError, 'Ошибка подключения');
    ShowErrorOverlay('Не удалось подключиться', 'Host обязателен.');
    Exit;
  end;
  if (AServer.Port < 1) or (AServer.Port > 65535) then
  begin
    SetSessionState(mtsError, 'Ошибка подключения');
    ShowErrorOverlay('Не удалось подключиться',
      'Port должен быть в диапазоне 1..65535.');
    Exit;
  end;
  if FSSHClient.User = '' then
  begin
    SetSessionState(mtsError, 'Ошибка подключения');
    ShowErrorOverlay('Не удалось подключиться', 'Username обязателен.');
    Exit;
  end;

  case AServer.AuthType of
    satPassword:
      begin
        if AServer.Password = '' then
        begin
          SetSessionState(mtsError, 'Ошибка подключения');
          ShowErrorOverlay('Не удалось подключиться', 'Password обязателен.');
          Exit;
        end;
        FSSHClient.Password := AServer.Password;
      end;
    satPublicKey:
      begin
        if AKey.KeyData = '' then
        begin
          SetSessionState(mtsError, 'Ошибка подключения');
          ShowErrorOverlay('Не удалось подключиться',
            'Данные приватного SSH-ключа отсутствуют.');
          Exit;
        end;
        try
          FSSHClient.SetPrivateKeyFromString(AnsiString(AKey.KeyData));
        except
          on E: Exception do
          begin
            SetSessionState(mtsError, 'Ошибка SSH-ключа');
            LogLifecycle('key error ' + E.ClassName + ': ' + E.Message);
            ShowErrorOverlay('Не удалось загрузить SSH-ключ', E.Message);
            Exit;
          end;
        end;
      end;
  end;

  HideErrorOverlay;
  SetSessionState(mtsConnecting, 'Подключение к ' + EndpointText + '...');
  LogLifecycle('connect start ' + EndpointText);
  try
    FSSHClient.Connect;
  except
    on E: Exception do
    begin
      SetSessionState(mtsError, 'Ошибка подключения');
      LogLifecycle('connect exception ' + E.ClassName + ': ' + E.Message);
      ShowErrorOverlay('Не удалось подключиться', E.Message);
    end;
  end;
end;

procedure TNTizginTerminalPane.StartLocal;
var
  LocalServer: TLocalServer;
begin
  CancelReconnect;
  FLocalTerminal := True;
  FWasConnected := False;
  FReconnectAttempt := 0;
  FClosing := False;
  LocalServer := Default(TLocalServer);
  LocalServer.Id := -1;
  LocalServer.Name := 'Local terminal';
  LocalServer.Host := 'localhost';
  LocalServer.Username := GetEnvironmentVariable('USERNAME');
  if LocalServer.Username = '' then
    LocalServer.Username := GetEnvironmentVariable('USER');
  FServer := LocalServer;
  FServerId := LocalServer.Id;
  if FInstanceNumber <= 1 then
    Caption := 'Local terminal'
  else
    Caption := Format('Local terminal (%d)', [FInstanceNumber]);
  RemoveHeaderAction('sftp');
  ApplyTheme(LocalServer.ThemeFile);
  ApplyFontSettings(LocalServer.FontFamily, LocalServer.FontSize,
    LocalServer.FontStyle);
  HideErrorOverlay;
  SetSessionState(mtsConnecting, 'Запуск локального терминала...');
  LogLifecycle('local terminal start');
  try
    FTerminal.StartLocalSession;
    FWasConnected := True;
    SetSessionState(mtsConnected, 'Локальный терминал');
    FocusTerminal;
  except
    on E: Exception do
    begin
      SetSessionState(mtsError, 'Ошибка локального терминала');
      LogLifecycle('local terminal exception ' + E.ClassName + ': ' + E.Message);
      ShowErrorOverlay('Не удалось запустить локальный терминал', E.Message);
    end;
  end;
end;

procedure TNTizginTerminalPane.Prepare(const AServer: TLocalServer);
begin
  FServer := AServer;
  FClosing := False;
  FServerId := AServer.Id;
  if FInstanceNumber <= 1 then
    Caption := AServer.DisplayName
  else
    Caption := Format('%s (%d)', [AServer.DisplayName, FInstanceNumber]);
  ApplyTheme(AServer.ThemeFile);
  ApplyFontSettings(AServer.FontFamily, AServer.FontSize, AServer.FontStyle);
end;

procedure TNTizginTerminalPane.Disconnect;
begin
  FClosing := True;
  CancelReconnect;
  if FTerminal <> nil then
    FTerminal.StopLocalSession;
  if FSSHClient <> nil then
    FSSHClient.Disconnect;
end;

procedure TNTizginTerminalPane.SendRaw(const AData: string);
begin
  if AData = '' then
    Exit;
  if FLocalTerminal and (FTerminal <> nil) and (FTerminal.LocalSession <> nil)
    and FTerminal.LocalSession.Running then
  begin
    FTerminal.LocalSession.SendText(AData);
    Exit;
  end;
  if (FSSHClient <> nil) and
    (FSSHClient.Status = ssConnected) then
    FSSHClient.WriteString(AData);
end;

procedure TNTizginTerminalPane.SetInBroadcast(AValue: Boolean);
begin
  if FInBroadcast = AValue then Exit;
  FInBroadcast := AValue;
  UpdateBroadcastVisual;
end;

procedure TNTizginTerminalPane.UpdateFocusModeVisual(AEnabled: Boolean);
begin
  if AEnabled then
    SetHeaderActionVisual('focus', 'restore', 'Восстановить раскладку')
  else
    SetHeaderActionVisual('focus', 'focus', 'Режим фокусировки');
end;

procedure TNTizginTerminalPane.FocusTerminal;
begin
  if FTerminal <> nil then
    FTerminal.SetFocus;
end;

procedure TNTizginTerminalPane.HandleThemeAction(
  Sender: TnbDockingPaneContent; const AActionId: string);
begin
  FActTerminalTheme.Update;
  if FActTerminalTheme.Enabled then
    FActTerminalTheme.Execute;
end;

procedure TNTizginTerminalPane.HandleCloseAction(
  Sender: TnbDockingPaneContent; const AActionId: string);
begin
  FActTerminalClose.Update;
  if FActTerminalClose.Enabled then
    FActTerminalClose.Execute;
end;

procedure TNTizginTerminalPane.ActTerminalThemeExecute(Sender: TObject);
begin
  if Assigned(FOnThemeRequested) then
    FOnThemeRequested(Self);
end;

procedure TNTizginTerminalPane.ActTerminalBroadcastExecute(Sender: TObject);
begin
  if Assigned(FOnBroadcastToggle) then
    FOnBroadcastToggle(Self);
end;

procedure TNTizginTerminalPane.ActTerminalFocusExecute(Sender: TObject);
begin
  if Assigned(FOnFocusModeRequested) then
    FOnFocusModeRequested(Self);
end;

procedure TNTizginTerminalPane.HandleFocusAction(
  Sender: TnbDockingPaneContent; const AActionId: string);
begin
  FActTerminalFocus.Update;
  if FActTerminalFocus.Enabled then
    FActTerminalFocus.Execute;
end;

procedure TNTizginTerminalPane.ConfigureScripts(ADatabase: TNTizginLocalDatabase;
  AServerRepository: TLocalServersRepository);
begin
  FreeAndNil(FScriptRepository);
  if ADatabase = nil then
    Exit;
  FScriptRepository := TNTizginScriptsRepository.Create(ADatabase);
end;

procedure TNTizginTerminalPane.HandleScriptsAction(
  Sender: TnbDockingPaneContent; const AActionId: string);
begin
  FActTerminalScripts.Update;
  if FActTerminalScripts.Enabled then
    FActTerminalScripts.Execute;
end;

procedure TNTizginTerminalPane.ActTerminalScriptsExecute(Sender: TObject);
begin
  ToggleScripts;
end;

procedure TNTizginTerminalPane.ToggleScripts;
begin
  if FScriptsPanel = nil then OpenScripts else CloseScripts;
end;

procedure TNTizginTerminalPane.OpenScripts;
begin
  if (FScriptsPanel <> nil) or (FScriptRepository = nil) then Exit;
  if FSFTPControl <> nil then
    CloseSFTP;

  FScriptsFrame := TNTizginTerminalScriptsPanel.Create(Self);
  FScriptsFrame.Parent := Self;
  FScriptsFrame.Align := TAlignLayout.Bottom;
  FScriptsFrame.Height := Max(220, Height * 0.34);
  FScriptsFrame.Margins.Rect := RectF(6, 0, 6, 6);

  FScriptsPanel := FScriptsFrame.RootLayout;
  FScriptsToolbar := FScriptsFrame.ToolbarLayout;
  FScriptsList := FScriptsFrame.ScriptList;
  FScriptsDocument := FScriptsFrame.Document;
  FScriptsEditor := FScriptsFrame.CodeEditor;
  FScriptsStatusLabel := FScriptsFrame.StatusLabel;
  FScriptsVariableInfoLabel := FScriptsFrame.VariableInfoLabel;
  FScriptsVariableList := FScriptsFrame.VariableList;
  FScriptsVariableValueEdit := FScriptsFrame.VariableValueEdit;
  FScriptsVariableValuesList := FScriptsFrame.VariableValuesList;
  FScriptsVariableValueAddButton := FScriptsFrame.VariableValueAddButton;
  FScriptsVariableValueDeleteButton := FScriptsFrame.VariableValueDeleteButton;
  FScriptsVariableSaveButton := FScriptsFrame.VariableSaveButton;
  FScriptsRunButton := FScriptsFrame.RunButton;
  FScriptsCloseButton := FScriptsFrame.CloseButton;

  FScriptsList.OnItemClick := ScriptsListItemClick;
  FScriptsVariableList.OnItemClick := ScriptsVariableListItemClick;
  FScriptsVariableValuesList.OnFieldEdited := ScriptsVariableValueEdited;
  FScriptsVariableValueAddButton.OnClick := ScriptsVariableValueAddClick;
  FScriptsVariableValueDeleteButton.OnClick := ScriptsVariableValueDeleteClick;
  FScriptsVariableSaveButton.OnClick := ScriptsVariableSaveClick;
  FScriptsRunButton.OnClick := ScriptsRunButtonClick;
  FScriptsCloseButton.OnClick := ScriptsCloseButtonClick;
  ApplyScriptsTheme;

  FScriptsSplitter := TSplitter.Create(Self);
  FScriptsSplitter.Parent := Self;
  FScriptsSplitter.Align := TAlignLayout.Bottom;
  FScriptsSplitter.Height := 4;
  FScriptsSplitter.ShowGrip := False;

  ReloadScripts;
end;
procedure TNTizginTerminalPane.CloseScripts;
begin
  FreeAndNil(FScriptsSplitter);
  FreeAndNil(FScriptsFrame);
  FScriptsFrame := nil;
  FScriptsPanel := nil;
  FScriptsToolbar := nil;
  FScriptsList := nil;
  FScriptsEditor := nil;
  FScriptsDocument := nil;
  FScriptsStatusLabel := nil;
  FScriptsVariableInfoLabel := nil;
  FScriptsVariableList := nil;
  FScriptsVariableValueEdit := nil;
  FScriptsVariableValuesList := nil;
  FScriptsVariableValueAddButton := nil;
  FScriptsVariableValueDeleteButton := nil;
  FScriptsVariableSaveButton := nil;
  FScriptsRunButton := nil;
  FScriptsCloseButton := nil;
  SetLength(FScripts, 0);
  SetLength(FScriptVariables, 0);
  FSelectedScriptId := 0;
  FSelectedScriptVariableId := 0;
end;

procedure TNTizginTerminalPane.ReloadScripts;
begin
  if FScriptRepository = nil then
    SetLength(FScripts, 0)
  else
    FScripts := FScriptRepository.LoadScripts;
  RefreshScriptsList;
  if Length(FScripts) > 0 then
    SelectScript(0)
  else if FScriptsStatusLabel <> nil then
    FScriptsStatusLabel.Text := 'Скриптов нет';
end;

procedure TNTizginTerminalPane.RefreshScriptsList;
var
  I: Integer;
  Item: TUniListItem;
begin
  if FScriptsList = nil then Exit;
  FScriptsList.Items.BeginUpdate;
  try
    FScriptsList.Items.Clear;
    for I := 0 to High(FScripts) do
    begin
      Item := FScriptsList.Items.Add;
      Item.ID := FScripts[I].Id.ToString;
      Item.Title := FScripts[I].DisplayName;
      if FScripts[I].Created > 0 then
        Item.Text := FormatDateTime('dd.mm.yyyy', FScripts[I].Created)
      else
        Item.Text := '';
      if FScripts[I].Id = FSelectedScriptId then
        FScriptsList.SelectedIndex := I;
    end;
  finally
    FScriptsList.Items.EndUpdate;
  end;
end;

procedure TNTizginTerminalPane.SelectScript(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex > High(FScripts)) then Exit;
  FSelectedScriptId := FScripts[AIndex].Id;
  if FScriptsDocument <> nil then
  begin
    FScriptsDocument.LoadText(FScripts[AIndex].Body, False, leLF);
    FScriptsDocument.Identity := FScripts[AIndex].Id.ToString;
    FScriptsDocument.LanguageId := ScriptSyntaxFor(FScripts[AIndex]);
    FScriptsDocument.MarkClean;
  end;
  if FScriptsStatusLabel <> nil then
    FScriptsStatusLabel.Text := FScripts[AIndex].DisplayName;
  RefreshScriptsList;
  RefreshScriptVariables;
end;

procedure TNTizginTerminalPane.RefreshScriptVariables;
var
  I, SelectedIndex, ServerId: Integer;
  Variable: TNTizginScriptVariable;
  Item: TUniListItem;
  Value, Source: string;
begin
  if FScriptsVariableList = nil then Exit;
  if (FScriptRepository = nil) or (FSelectedScriptId = 0) then
    SetLength(FScriptVariables, 0)
  else
    FScriptVariables := FScriptRepository.LoadVariables(FSelectedScriptId);

  SelectedIndex := -1;
  FScriptsVariableList.Items.BeginUpdate;
  try
    FScriptsVariableList.Items.Clear;
    for I := 0 to High(FScriptVariables) do
    begin
      Variable := FScriptVariables[I];
      Item := FScriptsVariableList.Items.Add;
      Item.ID := Variable.Id.ToString;
      Item.Title := Variable.Name;
      if Variable.IsList then
        Item.Detail := 'список'
      else if Variable.IsSecret then
        Item.Detail := 'секрет'
      else
        Item.Detail := 'значение';
      ServerId := FServer.Id;
      Value := FScriptRepository.LoadValue(FSelectedScriptId, Variable.Id, ServerId);
      if Value <> '' then
        Source := 'server'
      else
      begin
        Value := FScriptRepository.LoadValue(FSelectedScriptId, Variable.Id, 0);
        if Value <> '' then
          Source := 'global'
        else
        begin
          Value := Variable.DefaultValue;
          Source := 'default';
        end;
      end;
      if Variable.IsSecret and (Value <> '') then
        Item.Text := '<hidden>'
      else
        Item.Text := Value;
      Item.Detail := Item.Detail + ' / ' + Source;
      if Variable.Id = FSelectedScriptVariableId then
        SelectedIndex := I;
    end;
    FScriptsVariableList.SelectedIndex := SelectedIndex;
  finally
    FScriptsVariableList.Items.EndUpdate;
  end;

  if (SelectedIndex < 0) and (Length(FScriptVariables) > 0) then
    SelectScriptVariable(0)
  else if SelectedIndex < 0 then
  begin
    FSelectedScriptVariableId := 0;
    if FScriptsVariableValueEdit <> nil then
    begin
      FScriptsVariableValueEdit.Text := '';
      FScriptsVariableValueEdit.TextPrompt := 'Нет переменных';
      FScriptsVariableValueEdit.Enabled := False;
    end;
    if FScriptsVariableValuesList <> nil then
    begin
      FScriptsVariableValuesList.Items.Clear;
      FScriptsVariableValuesList.Visible := False;
    end;
    if FScriptsVariableInfoLabel <> nil then
      FScriptsVariableInfoLabel.Text := 'Нет переменных';
    if FScriptsVariableSaveButton <> nil then
      FScriptsVariableSaveButton.Enabled := False;
  end;
end;

function TNTizginTerminalPane.CurrentScriptVariable: TNTizginScriptVariable;
var
  Variable: TNTizginScriptVariable;
begin
  Result := Default(TNTizginScriptVariable);
  for Variable in FScriptVariables do
    if Variable.Id = FSelectedScriptVariableId then
      Exit(Variable);
end;

procedure TNTizginTerminalPane.SelectScriptVariable(AIndex: Integer);
var
  Variable: TNTizginScriptVariable;
  ServerId, I: Integer;
  Value, Source: string;
  Item: TUniListItem;
  Values: TArray<string>;
begin
  if (AIndex < 0) or (AIndex > High(FScriptVariables)) then Exit;
  Variable := FScriptVariables[AIndex];
  FSelectedScriptVariableId := Variable.Id;
  if FScriptsVariableValueEdit = nil then Exit;

  ServerId := FServer.Id;
  FScriptsVariableValueEdit.Password := Variable.IsSecret;
  Value := FScriptRepository.LoadValue(FSelectedScriptId, Variable.Id, ServerId);
  if Value <> '' then
    Source := 'server'
  else
  begin
    Value := FScriptRepository.LoadValue(FSelectedScriptId, Variable.Id, 0);
    if Value <> '' then
      Source := 'global'
    else
    begin
      Value := Variable.DefaultValue;
      Source := 'default';
    end;
  end;

  FScriptsVariableValueEdit.Text := Value;
  FScriptsVariableValueEdit.Visible := not Variable.IsList;
  FScriptsVariableValuesList.Visible := Variable.IsList;
  FScriptsVariableValueAddButton.Visible := Variable.IsList;
  FScriptsVariableValueDeleteButton.Visible := Variable.IsList;
  FScriptsVariableValuesList.Items.BeginUpdate;
  try
    FScriptsVariableValuesList.Items.Clear;
    if Variable.IsList then
    begin
      Values := DecodeScriptVariableList(Value);
      for I := 0 to High(Values) do
      begin
        Item := FScriptsVariableValuesList.Items.Add;
        Item.Title := Values[I];
        Item.SetField('value', Values[I]);
      end;
    end;
  finally
    FScriptsVariableValuesList.Items.EndUpdate;
  end;
  FScriptsVariableValueEdit.TextPrompt := 'server #' + ServerId.ToString + ' / ' + Source;
  FScriptsVariableValueEdit.Enabled := True;
  if FScriptsVariableInfoLabel <> nil then
    FScriptsVariableInfoLabel.Text := Variable.Name + ': value для ' +
      FServer.DisplayName + ' (' + Source + ')';
  if FScriptsVariableSaveButton <> nil then
  begin
    FScriptsVariableSaveButton.Text := 'Сохранить для сервера';
    FScriptsVariableSaveButton.Enabled := True;
  end;
end;
procedure TNTizginTerminalPane.ApplyScriptsTheme;
begin
  if (FTerminal = nil) or (FScriptsFrame = nil) then
    Exit;
  FScriptsFrame.ApplyTerminalTheme(FTerminal.Theme, FTerminalThemeName,
    FAppText);
end;

function TNTizginTerminalPane.ScriptSyntaxFor(const AScript: TNTizginScript): string;
var
  Body, FirstLine: string;
  P: Integer;
begin
  Body := Trim(AScript.Body);
  P := Pos(#10, Body);
  if P > 0 then
    FirstLine := LowerCase(Trim(Copy(Body, 1, P - 1)))
  else
    FirstLine := LowerCase(Body);

  if StartsText('{', Body) or StartsText('[', Body) then
    Exit('json');
  if ContainsText(FirstLine, 'python') then
    Exit('python');
  if ContainsText(FirstLine, 'sql') then
    Exit('sql');
  if ContainsText(FirstLine, 'bash') or ContainsText(FirstLine, 'sh') or
    StartsText('#!', FirstLine) then
    Exit('shell');
  Result := 'shell';
end;
procedure TNTizginTerminalPane.ScriptsVariableListItemClick(Sender: TObject;
  const AItemIndex: Integer);
begin
  SelectScriptVariable(AItemIndex);
end;

procedure TNTizginTerminalPane.ScriptsVariableSaveClick(Sender: TObject);
var
  Variable: TNTizginScriptVariable;
begin
  if (FScriptRepository = nil) or (FSelectedScriptId = 0) or
    (FScriptsVariableValueEdit = nil) then
    Exit;
  Variable := CurrentScriptVariable;
  if Variable.Id = 0 then
    Exit;
  FScriptRepository.SaveValue(FSelectedScriptId, Variable.Id, FServer.Id,
    IfThen(Variable.IsList, CurrentScriptListValue,
      FScriptsVariableValueEdit.Text));
  RefreshScriptVariables;
  if FScriptsStatusLabel <> nil then
    FScriptsStatusLabel.Text := 'Value сохранён для ' + FServer.DisplayName;
end;
procedure TNTizginTerminalPane.ScriptsListItemClick(Sender: TObject;
  const AItemIndex: Integer);
begin
  SelectScript(AItemIndex);
end;

function TNTizginTerminalPane.BuildScriptContext(
  const AScript: TNTizginScript): TNTizginScriptRunContext;
var
  Vars: TNTizginScriptVariableArray;
  I, ServerId: Integer;
  Value: string;
begin
  Result.Server := FServer;
  if FScriptRepository = nil then
    SetLength(Vars, 0)
  else
    Vars := FScriptRepository.LoadVariables(AScript.Id);
  SetLength(Result.Values, Length(Vars));
  for I := 0 to High(Vars) do
  begin
    Result.Values[I].VariableDef := Vars[I];
    ServerId := FServer.Id;
    Value := FScriptRepository.LoadValue(AScript.Id, Vars[I].Id, ServerId);
    if Value = '' then
      Value := FScriptRepository.LoadValue(AScript.Id, Vars[I].Id, 0);
    if Value = '' then
      Value := Vars[I].DefaultValue;
    Result.Values[I].Value := Value;
  end;
end;

function TNTizginTerminalPane.ExpandScriptForTerminal(
  const AScript: TNTizginScript): string;
var
  Context: TNTizginScriptRunContext;
begin
  Context := BuildScriptContext(AScript);
  Result := AScript.Body;
  Result := StringReplace(Result, '{{server}}', FServer.DisplayName,
    [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '{{host}}', FServer.Host,
    [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '{{user}}', FServer.Username,
    [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '{{port}}', FServer.Port.ToString,
    [rfReplaceAll, rfIgnoreCase]);
  Result := ExpandScriptVariables(Result, Context.Values);
end;

function TNTizginTerminalPane.CurrentScriptListValue: string;
var
  I: Integer;
  Values: TArray<string>;
begin
  SetLength(Values, FScriptsVariableValuesList.Items.Count);
  for I := 0 to FScriptsVariableValuesList.Items.Count - 1 do
    Values[I] := FScriptsVariableValuesList.Items[I].FieldAsString('value');
  Result := EncodeScriptVariableList(Values);
end;

procedure TNTizginTerminalPane.ScriptsVariableValueAddClick(Sender: TObject);
var
  Item: TUniListItem;
begin
  Item := FScriptsVariableValuesList.Items.Add;
  Item.SetField('value', '');
  FScriptsVariableValuesList.SelectedIndex :=
    FScriptsVariableValuesList.Items.Count - 1;
  FScriptsVariableValuesList.BeginFieldEdit(
    FScriptsVariableValuesList.SelectedIndex, 'value');
end;

procedure TNTizginTerminalPane.ScriptsVariableValueDeleteClick(Sender: TObject);
begin
  if FScriptsVariableValuesList.SelectedIndex >= 0 then
    FScriptsVariableValuesList.Items.Delete(
      FScriptsVariableValuesList.SelectedIndex);
end;

procedure TNTizginTerminalPane.ScriptsVariableValueEdited(Sender: TObject;
  AItem: TUniListItem; const AFieldName: string;
  const AOldValue, ANewValue: TValue);
begin
  if SameText(AFieldName, 'value') then
    AItem.Title := ANewValue.ToString;
end;

function TNTizginTerminalPane.EncodeScriptBody(const AText: string): string;
var
  Bytes: TBytes;
begin
  Bytes := TEncoding.UTF8.GetBytes(AText.Replace(#13#10, #10).Replace(#13, #10));
  Result := TNetEncoding.Base64.EncodeBytesToString(Bytes);
  Result := Result.Replace(#13, '').Replace(#10, '');
end;

function TNTizginTerminalPane.ShellQuote(const AText: string): string;
begin
  Result := '''' + StringReplace(AText, '''', '''\''''', [rfReplaceAll]) + '''';
end;

procedure TNTizginTerminalPane.RunScriptInTerminal(const AScript: TNTizginScript);
var
  Command, EncodedBody, Caption: string;
begin
  if (FSSHClient = nil) or (FSSHClient.Status <> ssConnected) then
  begin
    if FScriptsStatusLabel <> nil then
      FScriptsStatusLabel.Text := 'Терминал не подключен';
    Exit;
  end;

  Caption := AScript.DisplayName;
  EncodedBody := EncodeScriptBody(ExpandScriptForTerminal(AScript));
  Command :=
    '__ntizgin_tmp=$(mktemp /tmp/ntizgin_terminal_script.XXXXXX); ' +
    'printf %s ' + ShellQuote(EncodedBody) + ' | base64 -d > "$__ntizgin_tmp"; ' +
    'stty echo; ' +
    'printf ''\n# nTizgin: run script %s\n'' ' + ShellQuote(Caption) + '; ' +
    'bash "$__ntizgin_tmp"; __ntizgin_exit=$?; ' +
    'rm -f "$__ntizgin_tmp"; ' +
    'printf ''\n# nTizgin: script finished: %d\n'' "$__ntizgin_exit"; ' +
    'set -o history; ' +
    'unset __ntizgin_tmp __ntizgin_exit' + #13;
  SendRaw('stty -echo; set +o history' + #13);
  TThread.CreateAnonymousThread(
    procedure
    begin
      TThread.Sleep(150);
      TThread.Queue(nil,
        procedure
        begin
          if not FClosing then
            SendRaw(Command);
        end);
    end).Start;
  if FScriptsStatusLabel <> nil then
    FScriptsStatusLabel.Text := 'Отправлено в терминал: ' + Caption;
end;
procedure TNTizginTerminalPane.ScriptsRunButtonClick(Sender: TObject);
var
  I: Integer;
  Script: TNTizginScript;
begin
  if FScriptRepository = nil then
    Exit;
  for I := 0 to High(FScripts) do
    if FScripts[I].Id = FSelectedScriptId then
    begin
      Script := FScriptRepository.LoadScript(FSelectedScriptId);
      RunScriptInTerminal(Script);
      Exit;
    end;
end;

procedure TNTizginTerminalPane.ScriptsCloseButtonClick(Sender: TObject);
begin
  CloseScripts;
end;

procedure TNTizginTerminalPane.ConfigureSFTP(ADatabase: TNTizginLocalDatabase;
  ATransferManager: TNTizginSFTPTransferManager);
begin
  FSFTPDatabase := ADatabase;
  FSFTPTransferManager := ATransferManager;
end;

procedure TNTizginTerminalPane.HandleSFTPAction(
  Sender: TnbDockingPaneContent; const AActionId: string);
begin
  ToggleSFTP;
end;
function TNTizginTerminalPane.IsGroupedTerminal: Boolean;
var
  I, Count: Integer;
begin
  Result := False;
  if Parent = nil then
    Exit;
  Count := 0;
  for I := 0 to Parent.ChildrenCount - 1 do
    if Parent.Children[I] is TNTizginTerminalPane then
      Inc(Count);
  Result := Count > 1;
end;
procedure TNTizginTerminalPane.ToggleSFTP;
begin
  if FSFTPControl = nil then OpenSFTP else CloseSFTP;
end;

procedure TNTizginTerminalPane.OpenSFTP;
var
  PixelScale, PaneHeight: Single;
begin
  if FLocalTerminal then Exit;
  if (FSFTPControl <> nil) or (FSFTPDatabase = nil) or
    (FSFTPTransferManager = nil) then Exit;
  FSFTPControl := TNTizginSFTPControl.Create(Self, smDual, FSFTPDatabase,
    FSFTPTransferManager);
  FSFTPControl.EmbeddedPresentation := True;
  FSFTPControl.Parent := Self;
  FSFTPControl.Align := TAlignLayout.Bottom;
  FSFTPControl.OnPathHistoryNeeded := FOnSFTPPathHistoryNeeded;
  FSFTPControl.OnPathHistoryChanged := FOnSFTPPathHistoryChanged;
  PixelScale := Abs(AbsoluteScale.Y);
  if PixelScale <= 0 then
    PixelScale := 1;
  PaneHeight := Max(220, Height * 0.38);
  FSFTPControl.Height := Round(PaneHeight * PixelScale) / PixelScale;
  FSFTPControl.OnNavigationConfirmed := HandleSFTPNavigation;
  FSFTPControl.ApplyColors(FAppBackground, FAppSurface, FAppText, FAppAccent);
  FSFTPControl.LoadListThemeFromFile(FTerminalThemePath);
  FSFTPControl.SetListFontSize(FTerminal.FontSize);
  FSFTPControl.LocalPaneVisible := not IsGroupedTerminal;
  FSFTPSplitter := TSplitter.Create(Self);
  FSFTPSplitter.Parent := Self;
  FSFTPSplitter.Align := TAlignLayout.Bottom;
  FSFTPSplitter.Height := 5;
  FSFTPControl.ConnectSingle(FServer);
  if (FSSHClient <> nil) and (FSSHClient.Status = ssConnected) then
    RequestTerminalPath(snsInitialOpen);
end;

procedure TNTizginTerminalPane.CloseSFTP;
begin
  FPwdPending := False;
  FPwdCapture := '';
  if FSFTPControl <> nil then
  begin
    FSFTPControl.OnNavigationConfirmed := nil;
    FreeAndNil(FSFTPControl);
  end;
  FreeAndNil(FSFTPSplitter);
end;

procedure TNTizginTerminalPane.HandleSFTPNavigation(Sender: TObject;
  const APath: string; ASource: TNTizginSFTPNavigationSource);
begin
  if (ASource = snsUser) and (FSSHClient <> nil) and
    (FSSHClient.Status = ssConnected) then
    RequestTerminalPath(snsTerminalSync, APath);
end;

procedure TNTizginTerminalPane.RequestTerminalPath(
  ASource: TNTizginSFTPNavigationSource; const AChangeToPath: string);
var
  Token, Command, QuotedPath: string;
  I: Integer;
  NeedsQuote: Boolean;
begin
  if FPwdPending or (FSSHClient = nil) or
    (FSSHClient.Status <> ssConnected) then Exit;
  Token := IntToHex(NativeInt(Self), 8) + IntToHex(TThread.GetTickCount, 8);
  FPwdMarkerStart := '__NTIZGIN_PWD_BEGIN_' + Token + '__';
  FPwdMarkerEnd := '__NTIZGIN_PWD_END_' + Token + '__';
  FPwdCapture := '';
  FPwdPending := True;
  FPwdNavigationSource := ASource;

  if AChangeToPath <> '' then
  begin
    NeedsQuote := False;
    for I := 1 to Length(AChangeToPath) do
      if not CharInSet(AChangeToPath[I],
        ['a'..'z', 'A'..'Z', '0'..'9', '_', '-', '.', '/', '~']) then
      begin
        NeedsQuote := True;
        Break;
      end;
    if NeedsQuote then
      QuotedPath := #39 + StringReplace(AChangeToPath, #39,
        #39 + '"' + #39 + '"' + #39, [rfReplaceAll]) + #39
    else
      QuotedPath := AChangeToPath;
    FSSHClient.WriteString('cd ' + QuotedPath + #13);
  end;

  Command := 'printf ''' + FPwdMarkerStart + '\n''; pwd; printf ''' +
    FPwdMarkerEnd + '\n''; history -d "$(history 1 | sed -E ' +
    '''s/^[[:space:]]*([0-9]+).*/\1/'')" 2>/dev/null || true' + #13;
  FSSHClient.WriteString(Command);
end;

procedure TNTizginTerminalPane.HandleHostOutput(var S: string);
var
  P1, P2, EchoPos, HideFrom: Integer;
  Path, Tail, Suffix: string;

  function MarkerLinePos(const AMarker, AHaystack: string): Integer;
  var
    P, AfterMarker: Integer;
    BeforeLineBreak, AfterLineBreak: Boolean;
  begin
    Result := 0;
    P := Pos(AMarker, AHaystack);
    while P > 0 do
    begin
      AfterMarker := P + Length(AMarker);
      BeforeLineBreak := (P = 1) or
        CharInSet(AHaystack[P - 1], [#10, #13]);
      AfterLineBreak := (AfterMarker <= Length(AHaystack)) and
        CharInSet(AHaystack[AfterMarker], [#10, #13]);
      if BeforeLineBreak and AfterLineBreak then
        Exit(P);
      P := PosEx(AMarker, AHaystack, P + Length(AMarker));
    end;
  end;
begin
  if not FPwdPending then Exit;
  FPwdCapture := FPwdCapture + S;
  S := '';
  P1 := MarkerLinePos(FPwdMarkerStart, FPwdCapture);
  P2 := MarkerLinePos(FPwdMarkerEnd, FPwdCapture);
  if (P1 <= 0) or (P2 <= P1) then Exit;

  Path := Copy(FPwdCapture, P1 + Length(FPwdMarkerStart),
    P2 - P1 - Length(FPwdMarkerStart));

  EchoPos := Pos(FPwdMarkerStart, FPwdCapture);
  HideFrom := EchoPos;
  while (HideFrom > 1) and
    not CharInSet(FPwdCapture[HideFrom - 1], [#10, #13]) do
    Dec(HideFrom);
  Suffix := Copy(FPwdCapture, P2 + Length(FPwdMarkerEnd), MaxInt);
  if HideFrom > 1 then
  begin
    if Suffix.StartsWith(#13#10) then
      Delete(Suffix, 1, 2)
    else if (Suffix <> '') and CharInSet(Suffix[1], [#10, #13]) then
      Delete(Suffix, 1, 1);
  end;
  Tail := Copy(FPwdCapture, 1, HideFrom - 1) + Suffix;

  Path := Trim(StringReplace(StringReplace(Path, #13, '', [rfReplaceAll]),
    #10, ' ', [rfReplaceAll]));
  if Pos(' ', Path) > 0 then
    Path := Trim(Copy(Path, 1, Pos(' ', Path) - 1));
  FPwdPending := False;
  FPwdCapture := '';
  S := Tail;
  if (Path <> '') and (FSFTPControl <> nil) then
    FSFTPControl.NavigateSingle(Path, FPwdNavigationSource);
end;
procedure TNTizginTerminalPane.HandlePwdSyncTimer(Sender: TObject);
begin
  FPwdSyncTimer.Enabled := False;
  RequestTerminalPath(snsTerminalSync);
end;

procedure TNTizginTerminalPane.HandleBroadcastAction(
  Sender: TnbDockingPaneContent; const AActionId: string);
begin
  FActTerminalBroadcast.Update;
  if FActTerminalBroadcast.Enabled then
    FActTerminalBroadcast.Execute;
end;

procedure TNTizginTerminalPane.ActTerminalCloseExecute(Sender: TObject);
begin
  FClosing := True;
  SetSessionState(mtsClosing, 'Закрытие...');
  LogLifecycle('close requested ' + EndpointText);
  RequestClose;
end;

procedure TNTizginTerminalPane.TerminalActionUpdate(Sender: TObject);
begin
  if Sender = FActTerminalRetry then
    TAction(Sender).Enabled := (not FClosing) and (not FLocalTerminal)
  else
    TAction(Sender).Enabled := not FClosing;
end;
procedure TNTizginTerminalPane.HandleTerminalEnter(Sender: TObject);
begin
  RequestActivate;
end;

procedure TNTizginTerminalPane.HandleTerminalMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Single);
begin
  RequestActivate;
end;

procedure TNTizginTerminalPane.HandleUserInput(const AData: string);
begin
  if Assigned(FOnInput) then
    FOnInput(Self, AData);
  FTerminalInputLine := FTerminalInputLine + AData;
  if (Pos(#13, AData) > 0) or (Pos(#10, AData) > 0) then
  begin
    if (FSFTPControl <> nil) and
      (StartsText('cd ', Trim(FTerminalInputLine)) or
       SameText(Trim(FTerminalInputLine), 'cd')) then
    begin
      FPwdSyncTimer.Enabled := False;
      FPwdSyncTimer.Enabled := True;
    end;
    FTerminalInputLine := '';
  end;
end;

procedure TNTizginTerminalPane.HandleAuthenticating(Sender: TObject);
begin
  if not FClosing then
  begin
    SetSessionState(mtsAuthenticating, 'Аутентификация ' + EndpointText + '...');
    LogLifecycle('authenticating ' + EndpointText);
  end;
end;

procedure TNTizginTerminalPane.HandleConnected(Sender: TObject);
begin
  if not FClosing then
  begin
    CancelReconnect;
    FWasConnected := True;
    FReconnectAttempt := 0;
    FTerminal.ShowSSHErrors := False;
    HideErrorOverlay;
    SetSessionState(mtsConnected, 'Подключено: ' + EndpointText);
    LogLifecycle('connected ' + EndpointText);
    FocusTerminal;
  end;
end;

procedure TNTizginTerminalPane.HandleConnecting(Sender: TObject);
begin
  if not FClosing then
  begin
    SetSessionState(mtsConnecting, 'Подключение к ' + EndpointText + '...');
    LogLifecycle('connecting ' + EndpointText);
  end;
end;

procedure TNTizginTerminalPane.HandleDisconnected(Sender: TObject);
begin
  if FClosing or FRetrying then Exit;
  SetSessionState(mtsDisconnected, 'Соединение потеряно: ' + EndpointText);
  LogLifecycle('remote disconnect ' + EndpointText);
  if FWasConnected then ScheduleReconnect
  else ShowErrorOverlay('Соединение закрыто',
    'Удалённый сервер закрыл SSH-соединение.');
end;

procedure TNTizginTerminalPane.HandleError(Sender: TObject; const AMsg: string);
begin
  if FClosing then Exit;
  SetSessionState(mtsError, 'Ошибка подключения');
  LogLifecycle('ssh error ' + AMsg);
  if FWasConnected then ScheduleReconnect
  else ShowErrorOverlay('Не удалось подключиться', AMsg);
end;

procedure TNTizginTerminalPane.CancelReconnect;
begin
  if FReconnectTimer <> nil then FReconnectTimer.Enabled := False;
end;

procedure TNTizginTerminalPane.NetworkChanged;
begin
  if FClosing or not FWasConnected or (FSSHClient = nil) then Exit;
  if FSSHClient.Status = ssConnected then
    FSSHClient.ProbeConnection
  else if (FReconnectTimer <> nil) and FReconnectTimer.Enabled then
  begin
    FReconnectTimer.Enabled := False;
    FReconnectTimer.Interval := 1;
    FReconnectTimer.Enabled := True;
    LogLifecycle('network changed; reconnect accelerated');
  end;
end;

procedure TNTizginTerminalPane.ScheduleReconnect;
const
  RetryDelays: array[0..4] of Cardinal = (2000, 5000, 10000, 20000, 30000);
var
  DelayIndex: Integer;
begin
  if FClosing or not FWasConnected or (FReconnectTimer = nil) then Exit;
  if FReconnectTimer.Enabled then Exit;
  DelayIndex := Min(FReconnectAttempt, High(RetryDelays));
  FReconnectTimer.Interval := RetryDelays[DelayIndex];
  FReconnectTimer.Enabled := True;
  SetSessionState(mtsDisconnected, Format(
    'Связь потеряна. Переподключение через %.0f сек.',
    [FReconnectTimer.Interval / 1000]));
  LogLifecycle(Format('reconnect scheduled in %d ms',
    [FReconnectTimer.Interval]));
end;

procedure TNTizginTerminalPane.HandleReconnectTimer(Sender: TObject);
begin
  FReconnectTimer.Enabled := False;
  if FClosing or not FWasConnected or (FSSHClient = nil) then Exit;
  if FSSHClient.Status <> ssIdle then
  begin
    ScheduleReconnect;
    Exit;
  end;
  Inc(FReconnectAttempt);
  FTerminal.ShowSSHErrors := False;
  HideErrorOverlay;
  SetSessionState(mtsConnecting, Format(
    'Фоновое переподключение к %s (попытка %d)...',
    [EndpointText, FReconnectAttempt]));
  LogLifecycle(Format('background reconnect attempt %d %s',
    [FReconnectAttempt, EndpointText]));
  try
    FSSHClient.Connect;
  except
    on E: Exception do
    begin
      LogLifecycle('reconnect exception ' + E.ClassName + ': ' + E.Message);
      ScheduleReconnect;
    end;
  end;
end;
function TNTizginTerminalPane.AcceptsSettings: Boolean;
begin
  Result := not FClosing;
end;

procedure TNTizginTerminalPane.UpdateServerSettings(
  const AServer: TLocalServer);
begin
  FServer := AServer;
  ApplyTheme(AServer.ThemeFile);
  ApplyFontSettings(AServer.FontFamily, AServer.FontSize, AServer.FontStyle);
end;


end.
