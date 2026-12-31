unit NTizgin.Terminal.Pane;

interface

uses
  System.Classes, System.Actions, System.Types, System.UITypes, System.Rtti,
  FMX.Types, FMX.ActnList, FMX.Menus,
  FMX.Controls, FMX.Layouts, FMX.Objects, FMX.StdCtrls, FMX.Edit,
  nbDocking.Types, nbDocking.PaneHost, ModernSSHClient, Terminal.Control, nbCodeEditor, nbTextDocument,
  NTizgin.UI.Appearance, NTizgin.Servers.Model, NTizgin.Database.Local,
  NTizgin.SFTP.Types, NTizgin.SFTP.Control, NTizgin.SFTP.TransferManager,
  NTizgin.Tools.ValueDialog, NTizgin.Scripts.VariableUI, NTizgin.Scripts.Diagnostics, NTizgin.Scripts.Model, NTizgin.Scripts.ShellLaunch, NTizgin.Scripts.Repository,
  NTizgin.Servers.Repository, NTizgin.Terminal.ScriptsPanel,
  NTizgin.Tools.Panel, NTizgin.Tools.Transport,
  UniList.Control, UniList.Items, NTizgin.UI.Shortcuts;

type
  TScriptValueDraft = record
    Original, Value, Source: string;
  end;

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
    FGlass: TNTizginAppearance;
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
    FSFTPLayoutUpdatePending: Boolean;
    FSFTPLocalHiddenForGroup: Boolean;
    FSFTPLocalVisibleBeforeGroup: Boolean;
    FScriptRepository: TNTizginScriptsRepository;
    FTools: TNTizginToolsPanel;
    FToolsSplitter: TSplitter;
    FToolsKey, FToolsFingerprint: string;
    FScriptsFrame: TNTizginTerminalScriptsPanel;
    FScriptsPanel: TLayout;
    FScriptsToolbar: TLayout;
    FScriptsList: TUniListView;
    FScriptsDocument: TnbTextDocument;
    FScriptsEditor: TnbCodeEditor;
    FScriptsStatusLabel: TLabel;
    FScriptsVariableInfoLabel: TLabel;
    FScriptsVariableList: TUniListView;
    FScriptDrafts: TArray<TScriptValueDraft>;
    FScriptDraftServerId: Integer;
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
    FChoiceMenu: TPopupMenu;
    FHistoryPopup: TPopupMenu;
    FHistoryScriptId: Integer;
    FSelectedScriptVariableId: Integer;
    FScriptLaunch: TScriptShellLaunch;
    FPwdPending: Boolean;
    FNextNavigationPath: string;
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
    procedure ScheduleSFTPLayoutUpdate;
    procedure UpdateSFTPLayout;
    procedure CaptureHostKey(Sender: TObject; const Host, Fingerprint: string; var Accept: Boolean);
    procedure ToggleTools(Sender: TnbDockingPaneContent; const ActionId: string);
    function CloseTools: Boolean;
    procedure ToggleScripts;
    procedure OpenScripts;
    procedure CloseScripts;
    procedure ReloadScripts;
    procedure RefreshScriptsList;
    procedure FilterScripts(Sender: TObject);
    function SelectScript(AIndex: Integer): Boolean;
    function PrepareScriptCheck: Boolean;
    function ScriptPanelValue(const V: TNTizginScriptVariable; out Source: string): string;
    procedure RefreshScriptVariables(const AScript: TNTizginScript);
    procedure SelectScriptVariable(AIndex: Integer);
    procedure ScriptsListItemClick(Sender: TObject; const AItemIndex: Integer);
    procedure ScriptsVariableListItemClick(Sender: TObject; const AItemIndex: Integer);
    procedure ChoiceClick(Sender: TObject);
    procedure ScriptsVariableSaveClick(Sender: TObject);
    procedure ValueToolClick(Sender: TObject);
    procedure ScriptsVariableValueAddClick(Sender: TObject);
    procedure ListRowEdited(Sender: TObject; AItem: TUniListItem;
      const AFieldName: string; const AOldValue, ANewValue: TValue);
    procedure ScriptsVariableValueDeleteClick(Sender: TObject);
    function VariableIndex(AId: Integer): Integer;
    function ReadChecks(out Values: TScriptBindings): Boolean;
    function CommitVariableEdits: Boolean;
    function CanDiscardVariables: Boolean;
    procedure UpdateVariableStatus;
    function VariableEnabled(Index: Integer): Boolean;
    procedure PrepareVariableEdit(Sender: TObject; AItem: TUniListItem;
      const AFieldName: string; var AText: string; var APassword, AAllow: Boolean);
    procedure ValidateVariableEdit(Sender: TObject; AItem: TUniListItem;
      const AFieldName: string; var AValue: TValue; var AError: string);
    procedure SetListDraft(Index: Integer; const Values: TArray<string>);
    procedure ShowScriptHistory(Sender: TObject);
    procedure ChooseScriptHistory(Sender: TObject);
    procedure ScriptsRunButtonClick(Sender: TObject);
    procedure ScriptsCloseButtonClick(Sender: TObject);
    procedure ApplyScriptsTheme;
    function ScriptSyntaxFor(const AScript: TNTizginScript): string;
    function BuildScriptContext(const AScript: TNTizginScript): TNTizginScriptRunContext;
    function ExpandScriptForTerminal(const AScript: TNTizginScript;
      const Context: TNTizginScriptRunContext): string;
    procedure RunScriptInTerminal(const AScript: TNTizginScript;
      const Context: TNTizginScriptRunContext);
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
    function CanSubmitShellCommand: Boolean;
    function BeginPathCapture(ASource: TNTizginSFTPNavigationSource): string;
    procedure CancelPathCapture;
    procedure CreateEmbeddedSFTP;
    procedure Resize; override;
    procedure AncestorParentChanged; override;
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
    procedure FocusAfterDock; override;
    procedure ApplyTheme(const AThemeFile: string);
    procedure SetGlass(Value: TNTizginAppearance);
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
    function TryHandleScriptEditorKey(var Key: Word; var KeyChar: WideChar;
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
  System.SysUtils, System.StrUtils, System.Math, System.IOUtils, FMX.Graphics, FMX.Dialogs,
{$IFDEF MACOS}
  FMX.Forms, FMX.Platform.Mac, Macapi.AppKit, Macapi.ObjCRuntime, Posix.Dlfcn,
{$ENDIF}
  Terminal.Theme, GoghThemeLoader, NTizgin.Terminal.ThemePaths, NTizgin.UI.Icons,
  NTizgin.App.Language, NTizgin.Platform.ContextMenu,
  NTizgin.App.Paths, NTizgin.Platform.Fonts, NTizgin.Platform.Confirmation;

type
  TZoomTerminal = class(TnbTerminalControl)
  private
    FPinchDistance, FPinchSize: Single;
    procedure ZoomTo(Size: Single);
  protected
    procedure DoGesture(const EventInfo: TGestureEventInfo; var Handled: Boolean); override;
    procedure MouseWheel(Shift: TShiftState; WheelDelta: Integer; var Handled: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
{$IFDEF MACOS}
    destructor Destroy; override;
{$ENDIF}
  end;

{$IFDEF MACOS}
// AppKit supplies magnification deltas even when FMX cannot obtain two raw
// touches. Use a single local monitor and leave non-terminal events intact.
// Delphi's OCBlocks adapter discards callback results. AppKit needs the
// returned event, so use a capture-free global block (Apple Block ABI).
type
  TMagnifyDescriptor = record
    Reserved, Size: NativeUInt;
  end;
  TMagnifyBlock = record
    Isa: Pointer;
    Flags, Reserved: Integer;
    Invoke: Pointer;
    Descriptor: ^TMagnifyDescriptor;
  end;

var
  MagnifyDescriptor: TMagnifyDescriptor;
  MagnifyBlock: TMagnifyBlock;
  MagnifyMonitor: Pointer;
  PinchTarget: TZoomTerminal;

function HandleMagnify(Block, RawEvent: Pointer): Pointer; cdecl;
const
  PhaseBegan = 1;
  PhaseEnded = 8;
  PhaseCancelled = 16;
begin
  Result := RawEvent;
  try
    var E := TNSEvent.Wrap(RawEvent);
    var Phase := NativeUInt(objc_msgSend(RawEvent, sel_getUid('phase')));
    if (Phase and PhaseBegan) <> 0 then
    begin
      PinchTarget := nil;
      var Form: TCommonCustomForm := nil;
      var WindowId := E.windowNumber;
      for var I := 0 to Screen.FormCount - 1 do
      begin
        var Candidate := Screen.Forms[I];
        if Candidate.Visible and Candidate.IsHandleAllocated and
          (WindowHandleToPlatform(Candidate.Handle).Wnd.windowNumber = WindowId) then
        begin
          Form := Candidate;
          Break;
        end;
      end;
      if Form = nil then Exit;
      // ObjectAtPoint already takes screen coordinates.
      var Hit := Form.ObjectAtPoint(Screen.MousePos);
      if (Hit = nil) or not (Hit.GetObject is TZoomTerminal) then Exit;
      PinchTarget := TZoomTerminal(Hit.GetObject);
      PinchTarget.FPinchSize := PinchTarget.FontSize;
      PinchTarget.FPinchDistance := 1;
    end;
    if PinchTarget = nil then Exit;
    Result := nil;
    if (Phase and PhaseCancelled) = 0 then
    begin
      PinchTarget.FPinchDistance := PinchTarget.FPinchDistance + E.magnification;
      PinchTarget.ZoomTo(PinchTarget.FPinchSize * PinchTarget.FPinchDistance);
    end;
    if (Phase and (PhaseEnded or PhaseCancelled)) <> 0 then PinchTarget := nil;
  except
    // Never unwind a Delphi exception through the AppKit callback.
    PinchTarget := nil;
    Result := RawEvent;
  end;
end;

procedure InstallMagnifyMonitor;
const
  BlockIsGlobal = 1 shl 28;
begin
  if MagnifyMonitor <> nil then Exit;
  MagnifyBlock.Isa := dlsym(RTLD_DEFAULT, '_NSConcreteGlobalBlock');
  if MagnifyBlock.Isa = nil then Exit;
  MagnifyDescriptor.Size := SizeOf(MagnifyBlock);
  MagnifyBlock.Flags := BlockIsGlobal;
  MagnifyBlock.Invoke := @HandleMagnify;
  MagnifyBlock.Descriptor := @MagnifyDescriptor;
  MagnifyMonitor := objc_msgSendP2(objc_getClass('NSEvent'),
    sel_getUid('addLocalMonitorForEventsMatchingMask:handler:'),
    Pointer(NSEventMaskMagnify), @MagnifyBlock);
end;

destructor TZoomTerminal.Destroy;
begin
  if PinchTarget = Self then PinchTarget := nil;
  inherited;
end;
{$ENDIF}

constructor TZoomTerminal.Create(AOwner: TComponent);
begin
  inherited;
{$IFDEF MACOS}
  InstallMagnifyMonitor;
  if MagnifyMonitor <> nil then Exit;
{$ENDIF}
  Touch.InteractiveGestures := Touch.InteractiveGestures + [TInteractiveGesture.Zoom];
end;

procedure TZoomTerminal.ZoomTo(Size: Single);
begin
  var Target := EnsureRange(Round(Size), 6, 72);
  if Target = FontSize then Exit;
  FontSize := Target;
  // The terminal paint pass updates the grid and schedules a PTY resize.
  Repaint;
end;

procedure TZoomTerminal.MouseWheel(Shift: TShiftState; WheelDelta: Integer;
  var Handled: Boolean);
begin
  if ((ssCtrl in Shift) or (ssCommand in Shift)) and (WheelDelta <> 0) then
  begin
    FPinchDistance := 0;
    ZoomTo(FontSize + Sign(WheelDelta) * Max(1, Abs(WheelDelta) div 120));
    Handled := True;
    Exit;
  end;
  inherited;
end;

procedure TZoomTerminal.DoGesture(const EventInfo: TGestureEventInfo; var Handled: Boolean);
begin
  if EventInfo.GestureID <> igiZoom then
  begin
    inherited;
    Exit;
  end;
  Handled := True;
  if TInteractiveGestureFlag.gfBegin in EventInfo.Flags then FPinchDistance := 0;
  if EventInfo.Distance > 0 then
    if FPinchDistance = 0 then
    begin
      FPinchDistance := EventInfo.Distance;
      FPinchSize := FontSize;
    end
    else
      ZoomTo(FPinchSize * EventInfo.Distance / FPinchDistance);
  if TInteractiveGestureFlag.gfEnd in EventInfo.Flags then FPinchDistance := 0;
end;

function TNTizginTerminalPane.TryHandleScriptEditorKey(var Key: Word;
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
      Exit(FScriptsFrame.TryHandleScriptEditorKey(Key, KeyChar, Shift));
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
  {$IFDEF MACOS}
  // Keep the opaque status strip inside the rounded terminal outline.
  Footer.Margins.Rect := RectF(2, 0, 2, 2);
  {$ENDIF}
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
  FBroadcastLabel.Visible := False;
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

procedure TNTizginTerminalPane.SetGlass(Value: TNTizginAppearance);
begin
  if FGlass=Value then Exit;
  FGlass := Value;
  if Value<>nil then
  begin
    var OldX := XRadius;
    var OldY := YRadius;
    var OldRight := Header.Padding.Right;
    Value.Remember(Self,
      procedure
      begin
        XRadius := OldX;
        YRadius := OldY;
        Header.Padding.Right := OldRight;
        SetGlass(nil);
      end);
    Value.Surface(Self);
    Header.Padding.Right := OldRight + GlassActionInset;
    XRadius := 18;
    YRadius := 18;
    FTerminal.Renderer.BackgroundAlpha := GlassContentAlpha;
  end
  else
    FTerminal.Renderer.BackgroundAlpha := 255;
  if FSFTPControl<>nil then FSFTPControl.SetGlass(Value);
  if FScriptsEditor<>nil then
    if Value<>nil then FScriptsEditor.BackgroundAlpha := GlassContentAlpha
    else FScriptsEditor.BackgroundAlpha := 255;
  UpdateBroadcastVisual;
  FTerminal.Repaint;
end;

procedure TNTizginTerminalPane.ApplyAppTheme(ABackground, ASurface, AText,
  AAccent: TAlphaColor);
begin
  FAppBackground := ABackground;
  FAppSurface := ASurface;
  FAppText := AText;
  FAppAccent := AAccent;
  if FTools <> nil then FTools.Colors(ABackground, ASurface, AText, AAccent);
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
  FBroadcastLabel.Visible := FInBroadcast;
  if FInBroadcast then
  begin
    FBroadcastLabel.Text := 'BROADCAST';
    HeaderBgColor := BlendColor(FAppSurface, FAppAccent, 0.28);
  end
  else
  begin
    FBroadcastLabel.Text := '';
    if FGlass<>nil then HeaderBgColor := FGlass.TextColor and $FFFFFF
    else HeaderBgColor := FAppSurface;
  end;
  if FState = mtsError then
    HeaderTextColor := FAppAccent
  else if (FGlass<>nil) and not FInBroadcast then
    HeaderTextColor := FGlass.TextColor
  else
    HeaderTextColor := FAppText;
  if FGlass<>nil then
  begin
    Fill.Color := 0;
    FStatusLabel.TextSettings.FontColor := FGlass.TextColor;
    Footer.Fill.Color := 0;
  end
  else
  begin
    Fill.Color := HeaderBgColor;
    FStatusLabel.TextSettings.FontColor := FAppText;
    Footer.Fill.Color := FAppSurface;
  end;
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
  else if (FGlass<>nil) and not FInBroadcast then
    HeaderTextColor := FGlass.TextColor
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
  AddHeaderAction('tools', 'list', ToggleTools, 'Инструменты сервера · Firewall и pg_hba.conf');
  AddHeaderAction('scripts', NTizginIconGlyph(miScripts), HandleScriptsAction,
    FActTerminalScripts.Hint);
  AddHeaderAction('theme', NTizginIconGlyph(miTheme), HandleThemeAction,
    FActTerminalTheme.Hint);
  AddHeaderAction('close', NTizginIconGlyph(miClose), HandleCloseAction,
    FActTerminalClose.Hint);
  FSSHClient := TnbSSHClient.Create(Self);
  FSSHClient.OnVerifyHostKey := CaptureHostKey;
  FSSHClient.OnConnecting := HandleConnecting;
  FSSHClient.OnAuthenticating := HandleAuthenticating;
  FSSHClient.OnConnected := HandleConnected;
  FSSHClient.OnDisconnected := HandleDisconnected;
  FSSHClient.OnError := HandleError;

  FTerminal := TZoomTerminal.Create(Self);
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
  Result := inherited CanClose and ((FTools = nil) or FTools.CanLeave);
end;

procedure TNTizginTerminalPane.Connect(const AServer: TLocalServer;
  const AKey: TLocalSSHKey);
begin
  FLocalTerminal := False;
  FToolsFingerprint := '';
  FToolsKey := AKey.KeyData;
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
  RemoveHeaderAction('tools');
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

procedure TNTizginTerminalPane.FocusAfterDock;
begin
  if not FClosing and Active then FocusTerminal;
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

procedure TNTizginTerminalPane.CaptureHostKey(Sender: TObject; const Host, Fingerprint: string;
  var Accept: Boolean);
begin
  if Accept then FToolsFingerprint := Fingerprint;
end;

function TNTizginTerminalPane.CloseTools: Boolean;
begin
  Result := (FTools = nil) or FTools.CanLeave;
  if not Result then Exit;
  FreeAndNil(FToolsSplitter);
  FreeAndNil(FTools);
  if FSFTPControl <> nil then FSFTPControl.Visible := True;
  if FSFTPSplitter <> nil then FSFTPSplitter.Visible := True;
end;

procedure TNTizginTerminalPane.ToggleTools(Sender: TnbDockingPaneContent; const ActionId: string);
var
  Connection: TToolEndpoint;
begin
  if FTools <> nil then
  begin
    CloseTools;
    Exit;
  end;
  if FLocalTerminal or (FState <> mtsConnected) or (FToolsFingerprint = '') then
  begin
    FStatusLabel.Text := 'Для инструментов требуется подключённый SSH-терминал.';
    Exit;
  end;
  Connection.Server := FServer;
  Connection.KeyData := FToolsKey;
  Connection.Fingerprint := FToolsFingerprint;
  CloseScripts;
  if FScriptsFrame <> nil then Exit;
  FTools := TNTizginToolsPanel.Create(Self);
  try
    FTools.Bind(Connection, Self);
    FTools.Colors(FAppBackground, FAppSurface, FAppText, FAppAccent);
    FTools.Height := Max(240, Height * 0.48);
    FTools.Align := TAlignLayout.Bottom;
    FTools.Margins.Rect := RectF(6, 0, 6, 4);
    FTools.Parent := Self;
    FToolsSplitter := TSplitter.Create(Self);
    FToolsSplitter.Height := 5;
    FToolsSplitter.Align := TAlignLayout.Bottom;
    FToolsSplitter.Parent := Self;
    // Leave running transfers and unsaved remote editors intact.
    if FSFTPControl <> nil then FSFTPControl.Visible := False;
    if FSFTPSplitter <> nil then FSFTPSplitter.Visible := False;
  except
    FreeAndNil(FToolsSplitter);
    FreeAndNil(FTools);
    raise;
  end;
end;

procedure TNTizginTerminalPane.ToggleScripts;
begin
  if FScriptsPanel = nil then OpenScripts else CloseScripts;
end;

procedure TNTizginTerminalPane.OpenScripts;
begin
  if (FScriptsPanel <> nil) or (FScriptRepository = nil) or not CloseTools then Exit;
  if FSFTPControl <> nil then
    CloseSFTP;

  FScriptsFrame := TNTizginTerminalScriptsPanel.Create(Self);
  FScriptsFrame.Checks.PrepareCheck := PrepareScriptCheck;
  FScriptsFrame.Checks.ReadBindings := ReadChecks;
  FScriptsFrame.Parent := Self;
  FScriptsFrame.Align := TAlignLayout.Bottom;
  FScriptsFrame.Height := Max(220, Height * 0.34);
  FScriptsFrame.Margins.Rect := RectF(6, 0, 6, 6);

  FScriptsPanel := FScriptsFrame.RootLayout;
  FScriptsToolbar := FScriptsFrame.ToolbarLayout;
  FScriptsList := FScriptsFrame.ScriptList;
  FScriptsDocument := FScriptsFrame.Document;
  FScriptsEditor := FScriptsFrame.CodeEditor;
  if FGlass<>nil then FScriptsEditor.BackgroundAlpha := GlassContentAlpha;
  FScriptsStatusLabel := FScriptsFrame.StatusLabel;
  FScriptsStatusLabel.Align := TAlignLayout.Right;
  FScriptsStatusLabel.WordWrap := False;
  FScriptsStatusLabel.TextSettings.Trimming := TTextTrimming.Character;
  FScriptsStatusLabel.TextSettings.HorzAlign := TTextAlign.Trailing;
  FScriptsStatusLabel.HitTest := False;
  FScriptsStatusLabel.Parent := Footer;
  FScriptsVariableInfoLabel := FScriptsFrame.VariableInfoLabel;
  FScriptsVariableList := FScriptsFrame.VariableList;
  FScriptsVariableValuesList := FScriptsFrame.VariableValuesList;
  FScriptsVariableValueAddButton := FScriptsFrame.VariableValueAddButton;
  FScriptsVariableValueDeleteButton := FScriptsFrame.VariableValueDeleteButton;
  FScriptsVariableSaveButton := FScriptsFrame.VariableSaveButton;
  FScriptsRunButton := FScriptsFrame.RunButton;
  FScriptsCloseButton := FScriptsFrame.CloseButton;

  FScriptsFrame.Search.OnChangeTracking := FilterScripts;
  FScriptsList.OnItemClick := ScriptsListItemClick;
  FScriptsVariableList.OnItemClick := ScriptsVariableListItemClick;
  FScriptsVariableList.OnPrepareEdit := PrepareVariableEdit;
  FScriptsVariableList.OnValidateEdit := ValidateVariableEdit;
  FScriptsVariableValuesList.OnPrepareEdit := PrepareVariableEdit;
  FScriptsVariableValuesList.OnFieldEdited := ListRowEdited;
  FScriptsVariableValuesList.OnValidateEdit := ValidateVariableEdit;
  FScriptsVariableValueAddButton.OnClick := ScriptsVariableValueAddClick;
  FScriptsVariableValueDeleteButton.OnClick := ScriptsVariableValueDeleteClick;
  FScriptsVariableSaveButton.OnClick := ScriptsVariableSaveClick;
  AttachTools(FScriptsVariableSaveButton.ParentControl,ValueToolClick);
  FScriptsRunButton.OnClick := ScriptsRunButtonClick;
  FScriptsFrame.HistoryButton.OnClick := ShowScriptHistory;
  FHistoryPopup := TPopupMenu.Create(FScriptsFrame);
  for var Mode := Low(TScriptHistoryMode) to High(TScriptHistoryMode) do
  begin
    var Choice := TMenuItem.Create(FHistoryPopup);
    Choice.Text := ScriptHistoryCaption(Mode);
    Choice.Tag := Ord(Mode);
    Choice.OnClick := ChooseScriptHistory;
    FHistoryPopup.AddObject(Choice);
  end;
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
  if FScriptsFrame <> nil then
  begin
    if not FClosing and not CanDiscardVariables then Exit;
    FScriptsVariableList.CancelEdit;
    FScriptsVariableValuesList.CancelEdit;
  end;
  FreeAndNil(FScriptsSplitter);
  // Close can be called by a button inside the frame. FMX still accesses the
  // button after OnClick returns, so detach now and defer destruction.
  if FScriptsFrame <> nil then
  begin
    // The old frame stays owned until Release runs; allow immediate reopening.
    FScriptsStatusLabel.Parent := nil;
    FScriptsFrame.Name := '';
    FScriptsFrame.Release;
  end;
  FScriptsFrame := nil;
  FScriptsPanel := nil;
  FScriptsToolbar := nil;
  FScriptsList := nil;
  FScriptsEditor := nil;
  FScriptsDocument := nil;
  FScriptsStatusLabel := nil;
  FScriptsVariableInfoLabel := nil;
  FChoiceMenu := nil;
  if FScriptRepository<>nil then FScriptRepository.ClearSession;
  FScriptsVariableList := nil;
  FScriptDrafts := nil;
  FScriptsVariableValuesList := nil;
  FScriptsVariableValueAddButton := nil;
  FScriptsVariableValueDeleteButton := nil;
  FScriptsVariableSaveButton := nil;
  FHistoryPopup := nil;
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
    ScriptsListItemClick(FScriptsList, 0)
  else
  begin
    FScriptsStatusLabel.Text := 'Скриптов нет';
    FScriptsFrame.ShowScript('', 0, 0);
  end;
  FScriptsFrame.OpenCatalog;
end;

procedure TNTizginTerminalPane.FilterScripts(Sender: TObject);
begin
  if (FScriptsFrame <> nil) and (Sender = FScriptsFrame.Search) then
    RefreshScriptsList;
end;

procedure TNTizginTerminalPane.RefreshScriptsList;
begin
  if FScriptsList = nil then Exit;
  var Query := Trim(FScriptsFrame.Search.Text);
  FScriptsList.Items.BeginUpdate;
  try
    FScriptsList.Items.Clear;
    var Selected := -1;
    for var Pass := 0 to 1 do
      for var Script in FScripts do
      begin
        var Star := FScriptsFrame.Favorites.IndexOf(Script.Id.ToString) >= 0;
        if Star <> (Pass = 0) then Continue;
        if (Query <> '') and not ContainsText(Script.DisplayName, Query) and
          not ContainsText(Script.Body, Query) then Continue;
        var Item := FScriptsList.Items.Add;
        Item.ID := Script.Id.ToString;
        Item.Title := Script.DisplayName;
        if Star then Item.Title := '★ ' + Item.Title;
        Item.Detail := UpperCase(ScriptSyntaxFor(Script));
        if Script.Id = FSelectedScriptId then Selected := FScriptsList.Items.Count-1;
      end;
    FScriptsList.SelectedIndex := Selected;
  finally
    FScriptsList.Items.EndUpdate;
  end;
  FScriptsFrame.UpdateSelection;
end;

function TNTizginTerminalPane.PrepareScriptCheck: Boolean;
begin
  Result := False;
  if (FSelectedScriptId = 0) or not CommitVariableEdits then Exit;
  for var I := 0 to High(FScripts) do
    if FScripts[I].Id = FSelectedScriptId then
      Exit(SelectScript(I));
end;

function TNTizginTerminalPane.SelectScript(AIndex: Integer): Boolean;
begin
  Result := False;
  if (AIndex < 0) or (AIndex > High(FScripts)) then Exit;
  // The list is a snapshot taken when this terminal opened its scripts panel.
  var Latest: TNTizginScript;
  try
    Latest := FScriptRepository.LoadScript(FScripts[AIndex].Id);
  except
    on E: ENTizginScriptsError do
    begin
      ShowMessage(E.Message);
      Exit;
    end;
  end;
  if (FSelectedScriptId = Latest.Id) and (FScripts[AIndex].Body = Latest.Body) then
  begin
    FScriptsFrame.ShowScript(Latest.DisplayName, Length(FScriptVariables), Latest.Id);
    Exit(True);
  end;
  if not CanDiscardVariables then
  begin
    RefreshScriptsList;
    Exit;
  end;
  FScriptRepository.ClearSession;
  FScripts[AIndex] := Latest;
  FSelectedScriptId := Latest.Id;
  if FScriptsDocument <> nil then
  begin
    FScriptsDocument.LoadText(FScripts[AIndex].Body, False, leLF);
    FScriptsDocument.Identity := FScripts[AIndex].Id.ToString;
    FScriptsDocument.LanguageId := ScriptSyntaxFor(FScripts[AIndex]);
    FScriptsDocument.MarkClean;
  end;
  if FScriptsStatusLabel <> nil then
    FScriptsStatusLabel.Text := FScripts[AIndex].DisplayName;
  RefreshScriptVariables(Latest);
  FScriptsFrame.ShowScript(Latest.DisplayName, Length(FScriptVariables), Latest.Id);
  Result := True;
end;

function TNTizginTerminalPane.ScriptPanelValue(const V: TNTizginScriptVariable;
  out Source: string): string;
begin
  if V.Decl.SessionOnly then
  begin
    Source := UiText('Сеанс');
    Exit(FScriptRepository.LoadValue(FSelectedScriptId,V.Id,FServer.Id));
  end;
  Source := 'server';
  Result := FScriptRepository.LoadValue(FSelectedScriptId, V.Id, FServer.Id);
  if Result <> '' then Exit;
  Source := 'global';
  Result := FScriptRepository.LoadValue(FSelectedScriptId, V.Id, 0);
  if Result <> '' then Exit;
  Result := V.DisplayDefault(Source);
end;

procedure TNTizginTerminalPane.RefreshScriptVariables(const AScript: TNTizginScript);
var
  I, SelectedIndex: Integer;
  Variable: TNTizginScriptVariable;
  Item: TUniListItem;
  Value, Source: string;
begin
  if FScriptsVariableList = nil then Exit;
  if (FScriptRepository = nil) or (FSelectedScriptId = 0) then
    SetLength(FScriptVariables, 0)
  else
    FScriptVariables := FScriptRepository.LoadScriptVariables(AScript);

  FScriptDraftServerId := FServer.Id;
  SetLength(FScriptDrafts, Length(FScriptVariables));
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
      if Variable.Decl.Caption<>'' then Item.Title := Variable.DisplayLabel;
      if Variable.IsList then
        Item.Detail := 'список'
      else if Variable.IsSecret then
        Item.Detail := 'секрет'
      else
        Item.Detail := 'значение';
      Value := ScriptPanelValue(Variable, Source);
      FScriptDrafts[I].Original := Value;
      FScriptDrafts[I].Value := Value;
      FScriptDrafts[I].Source := Source;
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

  if Length(FScriptVariables) > 0 then
    SelectScriptVariable(Max(0, SelectedIndex))
  else
  begin
    FSelectedScriptVariableId := 0;
    FScriptsVariableValueAddButton.Visible := False;
    FScriptsVariableValueDeleteButton.Visible := False;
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

function TNTizginTerminalPane.VariableIndex(AId: Integer): Integer;
begin
  for var I := 0 to High(FScriptVariables) do
    if FScriptVariables[I].Id = AId then Exit(I);
  Result := -1;
end;

function TNTizginTerminalPane.ReadChecks(out Values: TScriptBindings): Boolean;
begin
  Result := (FSelectedScriptId <> 0) and (Length(FScriptVariables) = Length(FScriptDrafts));
  if not Result then Exit;
  SetLength(Values, Length(FScriptVariables));
  for var I := 0 to High(Values) do
  begin
    Values[I].VariableDef := FScriptVariables[I];
    Values[I].Value := FScriptDrafts[I].Value;
  end;
end;

function TNTizginTerminalPane.CommitVariableEdits: Boolean;
begin
  Result := FScriptsVariableList.CommitEdit and FScriptsVariableValuesList.CommitEdit;
end;

function TNTizginTerminalPane.CanDiscardVariables: Boolean;
begin
  if not CommitVariableEdits then Exit(False);
  for var I := 0 to High(FScriptDrafts) do
    if not FScriptVariables[I].Decl.SessionOnly and (FScriptDrafts[I].Value <> FScriptDrafts[I].Original) then
      Exit(ConfirmNTizginAction('Закрыть скрипт без сохранения изменений переменных?'));
  Result := True;
end;

function VisibleVariableValue(const Value: string; Secret: Boolean): string;
begin
  if Secret and (Value <> '') then Result := '<hidden>' else Result := Value;
end;

function TNTizginTerminalPane.VariableEnabled(Index: Integer): Boolean;
begin
  if (Index<0) or (Index>High(FScriptVariables)) then Exit(False);
  var D := FScriptVariables[Index].Decl;
  if D.Condition='' then Exit(True);
  var Bindings: TScriptBindings;
  Result := ReadChecks(Bindings) and DeclarationEnabled(D,Bindings);
end;

procedure TNTizginTerminalPane.UpdateVariableStatus;
begin
  var Count := 0;
  for var D in FScriptDrafts do
    if D.Value <> D.Original then Inc(Count);
  var Index := VariableIndex(FSelectedScriptVariableId);
  if Index < 0 then Exit;
  for var I := 0 to High(FScriptVariables) do
    if FScriptVariables[I].Decl.Condition<>'' then
      for var Row in FScriptsVariableList.Items do
        if Row.ID=FScriptVariables[I].Id.ToString then
        begin
          if not VariableEnabled(I) then Row.Text := '—'
          else Row.Text := VisibleVariableValue(FScriptDrafts[I].Value,FScriptVariables[I].IsSecret);
          Break;
        end;
  var Info := FScriptVariables[Index].Name + ' · ' + FServer.DisplayName +
    ' (' + FScriptDrafts[Index].Source + ')';
  if Count > 0 then Info := 'Изменено ' + Count.ToString + ' · ' + Info;
  FScriptsVariableInfoLabel.Text := Info;
  FScriptsVariableSaveButton.Enabled := True;
end;

procedure TNTizginTerminalPane.SelectScriptVariable(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex >= FScriptsVariableList.Items.Count) then Exit;
  if not FScriptsVariableValuesList.CommitEdit then Exit;
  var Index := VariableIndex(StrToIntDef(FScriptsVariableList.Items[AIndex].ID, 0));
  if Index < 0 then Exit;
  var V := FScriptVariables[Index];
  FSelectedScriptVariableId := V.Id;
  FScriptsVariableList.SelectedIndex := AIndex;
  FScriptsVariableValuesList.Visible := V.IsList;
  FScriptsVariableValueAddButton.Visible := V.IsList;
  FScriptsVariableValueDeleteButton.Visible := V.IsList;
  FScriptsVariableValuesList.Items.BeginUpdate;
  try
    FScriptsVariableValuesList.Items.Clear;
    if V.IsList then
    begin
      var Values := DecodeScriptVariableList(FScriptDrafts[Index].Value);
      for var I := 0 to High(Values) do
      begin
        var Item := FScriptsVariableValuesList.Items.Add;
        Item.ID := I.ToString;
        Item.Title := VisibleVariableValue(Values[I], V.IsSecret);
        Item.SetField('value', Item.Title);
      end;
    end;
  finally
    FScriptsVariableValuesList.Items.EndUpdate;
  end;
  FScriptsFrame.RefreshVariableLayout;
  if V.IsList then FScriptsVariableList.ScrollToItem(AIndex);
  UpdateVariableStatus;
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
  var I := VariableIndex(FSelectedScriptVariableId);
  if VariableEnabled(I) then ShowVariableChoices(FChoiceMenu,FScriptsVariableList,
    FScriptVariables[I],FScriptDrafts[I].Value,ChoiceClick);
end;

procedure TNTizginTerminalPane.ChoiceClick(Sender: TObject);
begin
  var Item := TMenuItem(Sender);
  if (FScriptsFrame=nil) or (Item.Tag<>FSelectedScriptVariableId) then Exit;
  var I := VariableIndex(FSelectedScriptVariableId);
  if I<0 then Exit;
  FScriptDrafts[I].Value := Item.Hint;
  for var Row in FScriptsVariableList.Items do
    if Row.ID=Item.Tag.ToString then Row.Text := Item.Hint;
  FScriptsFrame.Checks.InvalidateCheck;
  UpdateVariableStatus;
end;

procedure TNTizginTerminalPane.ScriptsVariableSaveClick(Sender: TObject);
var
  Changes: TNTizginScriptVariableValueArray;
begin
  if (FScriptRepository = nil) or (FSelectedScriptId = 0) or not CommitVariableEdits then Exit;
  if FScriptDraftServerId <> FServer.Id then
    raise Exception.Create('Сервер изменился. Откройте скрипт заново.');
  SetLength(Changes, Length(FScriptDrafts));
  var Count := 0;
  var PersistentCount := 0;
  for var I := 0 to High(FScriptDrafts) do
    if FScriptDrafts[I].Value <> FScriptDrafts[I].Original then
    begin
      if not FScriptVariables[I].Decl.SessionOnly then Inc(PersistentCount);
      Changes[Count].VariableId := FScriptVariables[I].Id;
      Changes[Count].Value := FScriptDrafts[I].Value;
      Inc(Count);
    end;
  SetLength(Changes, Count);
  var Latest := FScriptRepository.LoadScript(FSelectedScriptId);
  if Latest.Body.Replace(#13#10,#10)<>FScriptsDocument.Text.Replace(#13#10,#10) then
    raise Exception.Create('Код на диске изменился. Откройте скрипт заново.');
  FScriptRepository.SaveValues(FSelectedScriptId, FServer.Id, Changes);
  RefreshScriptVariables(FScriptRepository.LoadScript(FSelectedScriptId));
  FScriptsVariableInfoLabel.Text := Format('Сохранено для %s · %d', [FServer.DisplayName, PersistentCount]);
  if PersistentCount<Count then FScriptsVariableInfoLabel.Text := FScriptsVariableInfoLabel.Text +
    ' · '+UiText('Сеанс')+' · '+IntToStr(Count-PersistentCount);
end;

procedure TNTizginTerminalPane.ScriptsListItemClick(Sender: TObject;
  const AItemIndex: Integer);
begin
  if (FScriptsList = nil) or (AItemIndex < 0) or (AItemIndex >= FScriptsList.Items.Count) then Exit;
  var Id := StrToIntDef(FScriptsList.Items[AItemIndex].ID, 0);
  for var I := 0 to High(FScripts) do
    if FScripts[I].Id = Id then
    begin
      FScriptsList.SelectedIndex := AItemIndex;
      SelectScript(I);
      Exit;
    end;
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
    Vars := FScriptRepository.LoadScriptVariables(AScript);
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
    if Vars[I].Decl.SessionOnly and (AScript.Id=FSelectedScriptId) and
       (FScriptDraftServerId=ServerId) then
    begin
      var DraftIndex := VariableIndex(Vars[I].Id);
      if DraftIndex>=0 then Value := FScriptDrafts[DraftIndex].Value;
    end;
    Result.Values[I].Value := Value;
  end;
end;

function TNTizginTerminalPane.ExpandScriptForTerminal(
  const AScript: TNTizginScript; const Context: TNTizginScriptRunContext): string;
begin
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

procedure TNTizginTerminalPane.PrepareVariableEdit(Sender: TObject; AItem: TUniListItem;
  const AFieldName: string; var AText: string; var APassword, AAllow: Boolean);
begin
  AAllow := False;
  if Sender = FScriptsVariableList then
  begin
    var Index := VariableIndex(StrToIntDef(AItem.ID, 0));
    if not VariableEnabled(Index) or FScriptVariables[Index].IsList or (AFieldName <> 'text') then Exit;
    APassword := FScriptVariables[Index].IsSecret;
    AText := FScriptDrafts[Index].Value;
  end
  else
  begin
    var Index := VariableIndex(FSelectedScriptVariableId);
    if (Index < 0) or not FScriptVariables[Index].IsList then Exit;
    APassword := FScriptVariables[Index].IsSecret;
    if AItem.ID = PendingListItem then
    begin
      AText := '';
      AAllow := True;
      Exit;
    end;
    var Values := DecodeScriptVariableList(FScriptDrafts[Index].Value);
    var N := StrToIntDef(AItem.ID, -1);
    if (N < 0) or (N > High(Values)) then Exit;
    AText := Values[N];
  end;
  AAllow := True;
end;

procedure TNTizginTerminalPane.SetListDraft(Index: Integer; const Values: TArray<string>);
begin
  var Value := EncodeScriptVariableList(Values);
  FScriptDrafts[Index].Value := Value;
  FScriptsFrame.Checks.InvalidateCheck;
  for var Item in FScriptsVariableList.Items do
    if Item.ID = FScriptVariables[Index].Id.ToString then
    begin
      Item.Text := VisibleVariableValue(Value, FScriptVariables[Index].IsSecret);
      Break;
    end;
  UpdateVariableStatus;
end;

procedure TNTizginTerminalPane.ValidateVariableEdit(Sender: TObject; AItem: TUniListItem;
  const AFieldName: string; var AValue: TValue; var AError: string);
begin
  AError := 'Переменная больше недоступна';
  var Value := AValue.ToString;
  if Sender = FScriptsVariableList then
  begin
    var Index := VariableIndex(StrToIntDef(AItem.ID, 0));
    if (Index < 0) or FScriptVariables[Index].IsList then Exit;
    AError := FScriptVariables[Index].Decl.ErrorFor(Value);
    if AError<>'' then Exit;
    FScriptDrafts[Index].Value := Value;
    FScriptsFrame.Checks.InvalidateCheck;
    AValue := VisibleVariableValue(Value, FScriptVariables[Index].IsSecret);
    UpdateVariableStatus;
  end
  else
  begin
    var Index := VariableIndex(FSelectedScriptVariableId);
    if (Index < 0) or not FScriptVariables[Index].IsList then Exit;
    var Values := DecodeScriptVariableList(FScriptDrafts[Index].Value);
    var N := StrToIntDef(AItem.ID, -1);
    if AItem.ID = PendingListItem then
    begin
      if Value.Trim.IsEmpty then
      begin
        AValue := '';
        AError := '';
        Exit;
      end;
      N := Length(Values);
      SetLength(Values, N + 1);
    end;
    if (N < 0) or (N > High(Values)) then Exit;
    var Invalid := FScriptVariables[Index].Decl.ErrorFor(Value);
    if Invalid<>'' then
    begin
      AError := Invalid;
      Exit;
    end;
    Values[N] := Value;
    SetListDraft(Index, Values);
    AValue := VisibleVariableValue(Value, FScriptVariables[Index].IsSecret);
    AItem.Title := AValue.ToString;
  end;
  AError := '';
end;

procedure TNTizginTerminalPane.ValueToolClick(Sender: TObject);
var
  Values: TArray<string>;
  Initial: string;
begin
  if not CommitVariableEdits then Exit;
  var Id := FSelectedScriptVariableId;
  var ScriptId := FSelectedScriptId;
  var Index := VariableIndex(Id);
  var Target := vtCopy;
  if VariableEnabled(Index) then
  begin
    var V := FScriptVariables[Index];
    if V.IsSecret and not V.IsList then Target := vtSecret
    else if not V.IsSecret and V.IsList then Target := vtAddressList
    else if not V.IsSecret then
    begin
      Target := vtAddress;
      Initial := FScriptDrafts[Index].Value;
    end;
  end;
  var PasswordLength := 0;
  if Index>=0 then PasswordLength := FScriptVariables[Index].Decl.Generate;
  if not ChooseValue(Sender,Target,Initial,Values,PasswordLength) then Exit;
  if (FScriptsFrame=nil) or (ScriptId<>FSelectedScriptId) or
     (Id<>FSelectedScriptVariableId) or (VariableIndex(Id)<>Index) then Exit;
  if Target=vtAddressList then
  begin
    SetListDraft(Index,DecodeScriptVariableList(FScriptDrafts[Index].Value)+Values);
    SelectScriptVariable(FScriptsVariableList.SelectedIndex);
    FScriptsVariableValuesList.ScrollToItem(FScriptsVariableValuesList.Items.Count-1);
  end
  else
  begin
    FScriptDrafts[Index].Value := Values[0];
    FScriptsFrame.Checks.InvalidateCheck;
    for var Item in FScriptsVariableList.Items do
      if Item.ID=Id.ToString then
        Item.Text := VisibleVariableValue(Values[0],FScriptVariables[Index].IsSecret);
    UpdateVariableStatus;
  end;
end;

procedure TNTizginTerminalPane.ScriptsVariableValueAddClick(Sender: TObject);
begin
  if not CommitVariableEdits then Exit;
  var Index := VariableIndex(FSelectedScriptVariableId);
  if (Index < 0) or not FScriptVariables[Index].IsList then Exit;
  AddListRow(FScriptsVariableValuesList);
end;

procedure TNTizginTerminalPane.ListRowEdited(Sender: TObject; AItem: TUniListItem;
  const AFieldName: string; const AOldValue, ANewValue: TValue);
begin
  FinishListRow(FScriptsVariableValuesList, AItem, ANewValue.ToString);
end;

procedure TNTizginTerminalPane.ScriptsVariableValueDeleteClick(Sender: TObject);
begin
  if not CommitVariableEdits then Exit;
  var Index := VariableIndex(FSelectedScriptVariableId);
  var Row := FScriptsVariableValuesList.SelectedIndex;
  if (Index < 0) or not FScriptVariables[Index].IsList or (Row < 0) then Exit;
  var Values := DecodeScriptVariableList(FScriptDrafts[Index].Value);
  var N := StrToIntDef(FScriptsVariableValuesList.Items[Row].ID, -1);
  if (N < 0) or (N > High(Values)) then Exit;
  Delete(Values, N, 1);
  SetListDraft(Index, Values);
  SelectScriptVariable(FScriptsVariableList.SelectedIndex);
end;

procedure TNTizginTerminalPane.RunScriptInTerminal(const AScript: TNTizginScript;
  const Context: TNTizginScriptRunContext);
var
  Command, Caption: string;
begin
  if (FSSHClient = nil) or (FSSHClient.Status <> ssConnected) then
  begin
    if FScriptsStatusLabel <> nil then
      FScriptsStatusLabel.Text := 'Терминал не подключен';
    Exit;
  end;

  if FScriptLaunch.Pending or FPwdPending then
  begin
    if FScriptsStatusLabel <> nil then
      FScriptsStatusLabel.Text := 'Дождитесь ответа терминала';
    Exit;
  end;
  if not CanSubmitShellCommand then
  begin
    if FScriptsStatusLabel <> nil then
      FScriptsStatusLabel.Text := 'Нужна пустая строка оболочки. Сброс ввода — Ctrl+C';
    Exit;
  end;
  Caption := AScript.DisplayName;
  var Mode := AScript.HistoryMode;
  for var B in Context.Values do
    if (B.VariableDef.Decl.SessionOnly or (B.VariableDef.Decl.Kind='password')) and
       (B.Value<>'') and (Mode<>shmNone) then Mode := shmTitle;
  Command := FScriptLaunch.Start(Caption, ExpandScriptForTerminal(AScript,Context),
    '', '', Mode, AScript.Body);
  SendRaw(Command);
  if FScriptsStatusLabel <> nil then
    FScriptsStatusLabel.Text := 'Отправлено в терминал: ' + Caption;
end;
procedure TNTizginTerminalPane.ShowScriptHistory(Sender: TObject);
begin
  if (FSelectedScriptId <= 0) or (FScriptRepository = nil) then Exit;
  FHistoryScriptId := FSelectedScriptId;
  var Script := FScriptRepository.LoadScript(FHistoryScriptId);
  for var I := 0 to FHistoryPopup.ItemsCount-1 do
    FHistoryPopup.Items[I].IsChecked := FHistoryPopup.Items[I].Tag = Ord(Script.HistoryMode);
  var Button := FScriptsFrame.HistoryButton;
  ShowNTizginContextMenu(FHistoryPopup,Button,Button.LocalToScreen(PointF(0,Button.Height)));
end;

procedure TNTizginTerminalPane.ChooseScriptHistory(Sender: TObject);
begin
  if (FHistoryScriptId <> FSelectedScriptId) or (FScriptRepository = nil) then Exit;
  var Mode := TScriptHistoryMode(TMenuItem(Sender).Tag);
  FScriptRepository.SaveHistoryMode(FHistoryScriptId,Mode);
  FScriptsStatusLabel.Text := UiText('История Bash') + ' · ' + ScriptHistoryCaption(Mode);
end;

procedure TNTizginTerminalPane.ScriptsRunButtonClick(Sender: TObject);
var
  I: Integer;
  Script: TNTizginScript;
begin
  if (FScriptRepository = nil) or not CommitVariableEdits then Exit;
  for I := 0 to High(FScriptDrafts) do
    if not FScriptVariables[I].Decl.SessionOnly and (FScriptDrafts[I].Value <> FScriptDrafts[I].Original) then
    begin
      if not ConfirmNTizginAction('Сохранить изменения переменных для сервера и запустить скрипт?') then Exit;
      ScriptsVariableSaveClick(Self);
      Break;
    end;
  for I := 0 to High(FScripts) do
    if FScripts[I].Id = FSelectedScriptId then
    begin
      Script := FScriptRepository.LoadScript(FSelectedScriptId);
      if (FScriptDraftServerId<>FServer.Id) or
         (Script.Body.Replace(#13#10,#10)<>FScriptsDocument.Text.Replace(#13#10,#10)) then
        raise Exception.Create('Сервер или код изменился. Откройте скрипт заново.');
      var Targets: TNTizginScriptRunContextArray := [BuildScriptContext(Script)];
      if not FScriptsFrame.Checks.Preflight(Script.Body,Targets) then
      begin
        FScriptsFrame.ShowChecks;
        Exit;
      end;
      RunScriptInTerminal(Script,Targets[0]);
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
  Obj: TFmxObject;
  Host: TnbDockingPaneHost;
begin
  Obj := Parent;
  while Obj <> nil do
  begin
    if Obj is TnbDockingPaneHost then
    begin
      Host := TnbDockingPaneHost(Obj);
      Exit((Host.Tree <> nil) and (Host.Tree.LeafCount > 1) and
        not Host.FocusMode);
    end;
    Obj := Obj.Parent;
  end;
  Result := False;
end;

procedure TNTizginTerminalPane.ScheduleSFTPLayoutUpdate;
begin
  if (FSFTPControl = nil) or FSFTPLayoutUpdatePending or
    (csDestroying in ComponentState) then Exit;
  FSFTPLayoutUpdatePending := True;
  // Docking temporarily detaches content while rebuilding its visual tree.
  // Inspect the final parent chain after that rebuild has finished.
  TThread.ForceQueue(nil, UpdateSFTPLayout);
end;

procedure TNTizginTerminalPane.UpdateSFTPLayout;
begin
  FSFTPLayoutUpdatePending := False;
  if (FSFTPControl = nil) or (csDestroying in ComponentState) then Exit;
  if IsGroupedTerminal then
  begin
    if not FSFTPLocalHiddenForGroup then
    begin
      FSFTPLocalVisibleBeforeGroup := FSFTPControl.LocalPaneVisible;
      FSFTPLocalHiddenForGroup := True;
    end;
    FSFTPControl.LocalPaneVisible := False;
  end
  else if FSFTPLocalHiddenForGroup then
  begin
    FSFTPLocalHiddenForGroup := False;
    FSFTPControl.LocalPaneVisible := FSFTPLocalVisibleBeforeGroup;
  end;
end;

procedure TNTizginTerminalPane.Resize;
begin
  inherited;
  ScheduleSFTPLayoutUpdate;
end;

procedure TNTizginTerminalPane.AncestorParentChanged;
begin
  inherited;
  ScheduleSFTPLayoutUpdate;
end;
procedure TNTizginTerminalPane.ToggleSFTP;
begin
  if FSFTPControl = nil then OpenSFTP else CloseSFTP;
end;

procedure TNTizginTerminalPane.OpenSFTP;
begin
  if FLocalTerminal or not CloseTools then Exit;
  if (FSFTPControl <> nil) or (FSFTPDatabase = nil) or
    (FSFTPTransferManager = nil) then Exit;
  CreateEmbeddedSFTP;
  FSFTPControl.ConnectSingle(FServer);
  if (FSSHClient <> nil) and (FSSHClient.Status = ssConnected) then
    RequestTerminalPath(snsInitialOpen);
end;

procedure TNTizginTerminalPane.CreateEmbeddedSFTP;
var
  PixelScale, PaneHeight: Single;
  procedure AlignBelowTerminal(Control: TControl);
  begin
    Control.Margins.Rect := RectF(FTerminal.Margins.Left, 0, FTerminal.Margins.Right, 0);
    Control.Align := TAlignLayout.Bottom;
    Control.Parent := Self;
  end;
begin
  FSFTPControl := TNTizginSFTPControl.Create(Self, smDual, FSFTPDatabase,
    FSFTPTransferManager);
  FSFTPControl.EmbeddedPresentation := True;
  AlignBelowTerminal(FSFTPControl);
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
  FSFTPControl.SetGlass(FGlass);
  FSFTPControl.SetListFontSize(FTerminal.FontSize);
  UpdateSFTPLayout;
  FSFTPSplitter := TSplitter.Create(Self);
  AlignBelowTerminal(FSFTPSplitter);
  FSFTPSplitter.Height := 5;
end;

procedure TNTizginTerminalPane.CloseSFTP;
begin
  TThread.RemoveQueuedEvents(UpdateSFTPLayout);
  FSFTPLayoutUpdatePending := False;
  FSFTPLocalHiddenForGroup := False;
  CancelPathCapture;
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
  begin
    if FPwdPending or (FNextNavigationPath <> '') then
      FNextNavigationPath := APath
    else
      RequestTerminalPath(snsTerminalSync, APath);
  end;
end;

function TNTizginTerminalPane.CanSubmitShellCommand: Boolean;
begin
  Result := False;
  if FClosing or (FTerminal = nil) or (FTerminalInputLine <> '') then Exit;
  var Buffer := FTerminal.Buffer;
  if Buffer.IsAlternateBuffer or (Buffer.ViewportOffset <> 0) then Exit;
  var Cursor := Buffer.Cursor;
  var Cells := Buffer.Lines[Cursor.Y].Cells;
  if (Cursor.X < 1) or (Cursor.X > Length(Cells)) then Exit;
  // Do not insert shell commands into a line being edited or a nested REPL.
  for var I := Cursor.X to High(Cells) do
    if Trim(Cells[I].Char) <> '' then Exit;
  var Last := Cursor.X - 1;
  while (Last >= 0) and (Trim(Cells[Last].Char) = '') do Dec(Last);
  if Last < 0 then Exit;
  var Mark := Cells[Last].Char;
  if (Mark <> '#') and (Mark <> '$') and (Mark <> '%') then Exit;
  // psql prompt states include =#, -#, (#, '#, "#, $#, *# and !#.
  if Last > 0 then
  begin
    var Prev := Cells[Last - 1].Char;
    if (Prev <> '') and CharInSet(Prev[1], ['=', '-', '(', #39, '"', '$', '*', '!', '^']) then Exit;
  end;
  Result := True;
end;

function TNTizginTerminalPane.BeginPathCapture(ASource: TNTizginSFTPNavigationSource): string;
begin
  var Token := IntToHex(NativeInt(Self), 8) + IntToHex(TThread.GetTickCount, 8);
  Result := Token;
  FPwdMarkerStart := '__NTIZGIN_PWD_BEGIN_' + Token + '__';
  FPwdMarkerEnd := '__NTIZGIN_PWD_END_' + Token + '__';
  FPwdCapture := '';
  FPwdPending := True;
  FPwdNavigationSource := ASource;
  FPwdSyncTimer.Enabled := False;
  FPwdSyncTimer.Interval := 2000;
  FPwdSyncTimer.Enabled := True;
end;

procedure TNTizginTerminalPane.CancelPathCapture;
begin
  if FPwdSyncTimer <> nil then FPwdSyncTimer.Enabled := False;
  FPwdPending := False;
  FNextNavigationPath := '';
  if not FClosing and (FPwdCapture <> '') and (FTerminal <> nil) then
    FTerminal.WriteText(FPwdCapture);
  FPwdCapture := '';
end;

procedure TNTizginTerminalPane.RequestTerminalPath(
  ASource: TNTizginSFTPNavigationSource; const AChangeToPath: string);
var
  Command, QuotedPath: string;
  I: Integer;
  NeedsQuote: Boolean;
begin
  if FScriptLaunch.Pending or FPwdPending or (FSSHClient = nil) or
    (FSSHClient.Status <> ssConnected) or (FSFTPControl = nil) or
    not CanSubmitShellCommand then Exit;
  BeginPathCapture(ASource);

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
  if FScriptLaunch.Pending then
  begin
    var Payload := FScriptLaunch.TakePayload(S);
    if (Payload <> '') and not FClosing then SendRaw(Payload);
  end;
  if not FPwdPending then Exit;
  if Length(FPwdCapture) + Length(S) > 32768 then
  begin
    CancelPathCapture;
    Exit;
  end;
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
  // A PTY can split the marker's CRLF across SSH reads.
  if Suffix = #13 then Exit;
  if Suffix.StartsWith(#13#10) then
    Delete(Suffix, 1, 2)
  else if (Suffix <> '') and CharInSet(Suffix[1], [#10, #13]) then
    Delete(Suffix, 1, 1);
  // A standalone pwd probe starts on an already displayed shell prompt.
  // Redraw that line in place. Keep the visible cd and its output when
  // navigation started in the file pane.
  if HideFrom = 1 then
    Tail := #13#27'[2K' + Suffix
  else
    Tail := Copy(FPwdCapture, 1, HideFrom - 1) + Suffix;

  // Remove only the PTY line delimiters. Spaces are part of the path.
  Path := Path.Trim([#13, #10]);
  if Path.Contains(#13) or Path.Contains(#10) then Path := '';
  FPwdSyncTimer.Enabled := False;
  FPwdPending := False;
  FPwdCapture := '';
  S := Tail;
  if FNextNavigationPath <> '' then
  begin
    // Let the terminal consume the prompt before testing CanSubmitShellCommand.
    FPwdSyncTimer.Interval := 150;
    FPwdSyncTimer.Enabled := True;
    Exit;
  end;
  if (Path <> '') and (FSFTPControl <> nil) then
    FSFTPControl.NavigateSingle(Path, FPwdNavigationSource);
end;
procedure TNTizginTerminalPane.HandlePwdSyncTimer(Sender: TObject);
begin
  FPwdSyncTimer.Enabled := False;
  if FPwdPending then
    CancelPathCapture
  else
  begin
    var NextPath := FNextNavigationPath;
    FNextNavigationPath := '';
    if not FClosing then RequestTerminalPath(snsTerminalSync, NextPath);
  end;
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
  if FPwdPending or (FNextNavigationPath <> '') then CancelPathCapture;
  // Keep any unsubmitted suffix of a multiline paste. A recalled history
  // entry also counts as input, even before its echo arrives from the PTY.
  var Start := 1;
  for var I := 1 to Length(AData) do
    if CharInSet(AData[I], [#3, #13, #10]) then
    begin
      if (AData[I] <> #3) and (FSFTPControl <> nil) then
      begin
        var Line := Trim(FTerminalInputLine + Copy(AData, Start, I - Start));
        if StartsText('cd ', Line) or SameText(Line, 'cd') then
        begin
          FPwdSyncTimer.Enabled := False;
          FPwdSyncTimer.Interval := 150;
          FPwdSyncTimer.Enabled := True;
        end;
      end;
      FTerminalInputLine := '';
      Start := I + 1;
    end;
  if Start <= Length(AData) then
    FTerminalInputLine := FTerminalInputLine + Copy(AData, Start, MaxInt);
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
    if Active and IsVisible then FocusTerminal;
  end;
end;

procedure TNTizginTerminalPane.HandleConnecting(Sender: TObject);
begin
  FScriptLaunch.Reset;
  CancelPathCapture;
  FTerminalInputLine := '';
  if not FClosing then
  begin
    SetSessionState(mtsConnecting, 'Подключение к ' + EndpointText + '...');
    LogLifecycle('connecting ' + EndpointText);
  end;
end;

procedure TNTizginTerminalPane.HandleDisconnected(Sender: TObject);
begin
  FScriptLaunch.Reset;
  CancelPathCapture;
  FTerminalInputLine := '';
  if FClosing or FRetrying then Exit;
  SetSessionState(mtsDisconnected, 'Соединение потеряно: ' + EndpointText);
  LogLifecycle('remote disconnect ' + EndpointText);
  if FWasConnected then ScheduleReconnect
  else ShowErrorOverlay('Соединение закрыто',
    'Удалённый сервер закрыл SSH-соединение.');
end;

procedure TNTizginTerminalPane.HandleError(Sender: TObject; const AMsg: string);
begin
  FScriptLaunch.Reset;
  CancelPathCapture;
  FTerminalInputLine := '';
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


{$IFDEF MACOS}
initialization
  MagnifyMonitor := nil;
finalization
  if MagnifyMonitor <> nil then TNSEvent.OCClass.removeMonitor(MagnifyMonitor);
{$ENDIF}
end.
