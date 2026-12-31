unit NTizgin.UI.BrowserPane;

interface

uses
  NTizgin.UI.BrowserHistory, System.Classes, System.Types, System.UITypes, FMX.Types, FMX.Controls,
  FMX.Layouts, FMX.ListBox, FMX.Edit, FMX.StdCtrls, nbDocking.Types,
  Aelita.WebView.FMX, Aelita.WebView.Types, Aelita.WebView.Operations;

type
  TNTizginBrowserPane = class(TnbDockingPaneContent)
  private
    FHistory: TBrowserHistory;
{$IFDEF NTIZGIN_RENDER_POLICY}
    FRenderMenu: TComponent;
    FRenderButton: TSpeedButton;
{$ENDIF}
    FHistoryButton: TSpeedButton;
{$IFDEF NTIZGIN_RENDER_POLICY}
    procedure ShowRendering(Sender: TObject);
{$ENDIF}
    procedure OpenHistoryItem(Sender: TObject);
  private
    FAddress: TEdit;
    FDrop: TPopup;
    FMatches: TListBox;
    procedure Suggest(Sender: TObject);
    procedure Pick(const Sender: TCustomListBox; const Item: TListBoxItem);
  private
    FBack, FForward, FReload, FGo: TSpeedButton;
    FStatus: TLabel;
    FSlot: TLayout;
    FView: TAelitaWebView;
    FSync, FLocationTimer: TTimer;
    FLocationOp: IBrowserOperation;
    FCurrentURL, FDisplayed: string;
    FLastPage: string;
    FLoading, FRestorePending: Boolean;
    procedure ReadLocation(Sender: TObject);
    procedure ApplyLocation(const Value: string);
    procedure CancelLocation;
    procedure DisplayAddress(const Value: string);
    procedure AddressChanged(Sender: TObject);
    procedure AddressKey(Sender: TObject; var Key: Word; var KeyChar: Char; Shift: TShiftState);
    procedure Navigate(Sender: TObject);
    procedure Command(Sender: TObject);
    procedure Started(Sender: TObject);
    procedure Finished(Sender: TObject);
    procedure Failed(Sender: TObject; const Error: TBrowserError);
    procedure State(const Msg: string; Loading: Boolean = False);
    procedure ScheduleSync(Sender: TObject);
    procedure SyncView(Sender: TObject);
    procedure ReleaseView;
  protected
    procedure DoAbsoluteChanged; override;
    procedure DoRootChanged; override;
    procedure AncestorVisibleChanged(const Visible: Boolean); override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure FocusAddress;
    procedure RestorePage(const URL: string);
    property History: TBrowserHistory read FHistory;
    property HistoryButton: TSpeedButton read FHistoryButton;
    property LastPage: string read FLastPage;
  end;

implementation

uses NTizgin.App.Language,
{$IFDEF NTIZGIN_RENDER_POLICY}
  NTizgin.UI.BrowserRendering,
{$ENDIF} System.SysUtils, FMX.Forms, Aelita.WebView.Address,
{$IFDEF MSWINDOWS}
  Winapi.WebView2, Winapi.ActiveX,
{$ENDIF}
{$IFDEF MACOS}
  Macapi.AppKit, Macapi.WebKit, Macapi.Helpers, Macapi.Foundation, Macapi.ObjectiveC,
{$ENDIF}
  System.JSON;

{$IFDEF MACOS}
type
  // Delphi's WKWebView declaration omits the public customUserAgent setter.
  IDesktopWebView = interface(WKWebView)
    ['{F0B062E8-F538-476B-9253-1571C9BB21B4}']
    procedure setCustomUserAgent(Value: NSString); cdecl;
  end;
  TDesktopWebView = class(TOCGenericImport<WKWebViewClass, IDesktopWebView>);

procedure ConfigureSafariAgent(View: TAelitaWebView);
var
  Web: WKWebView;
  Bundle: NSBundle;
  VersionPtr: Pointer;
  Version: string;
begin
  if (View.ControlsCount = 0) or not Supports(View.Controls[0], WKWebView, Web) then Exit;
  Bundle := TNSBundle.Wrap(TNSBundle.OCClass.bundleWithPath(StrToNSStr('/Applications/Safari.app')));
  if Bundle = nil then Exit;
  VersionPtr := Bundle.objectForInfoDictionaryKey(StrToNSStr('CFBundleShortVersionString'));
  if VersionPtr = nil then Exit;
  Version := NSStrToStr(TNSString.Wrap(VersionPtr));
  if Version = '' then Exit;
  for var C in Version do
    if not CharInSet(C, ['0'..'9', '.']) then Exit;
  TDesktopWebView.Wrap((Web as ILocalObject).GetObjectID).setCustomUserAgent(
    StrToNSStr('Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 ' +
      '(KHTML, like Gecko) Version/' + Version + ' Safari/605.1.15'));
end;
{$ENDIF}

constructor TNTizginBrowserPane.Create(AOwner: TComponent);
var
  Bar: TLayout;

  function Button(const Title, Tip: string; X: Single): TSpeedButton;
  begin
    Result := TSpeedButton.Create(Self);
    Result.Parent := Bar;
    Result.SetBounds(X, 0, 26, 26);
    Result.Text := UiText(Title);
    Result.Hint := UiText(Tip);
    Result.ShowHint := True;
    Result.OnClick := Command;
  end;

begin
  inherited;
  Caption := UiText('Браузер');
  HeaderVisible := True;
  HeaderDragEnabled := True;
  MinPaneWidth := 350;
  MinPaneHeight := 180;
  var Header := TLayout.Create(Self);
  Header.Height := 32;
  HeaderContent := Header;
  Bar := TLayout.Create(Self);
  Bar.Parent := Header;
  Bar.Align := TAlignLayout.Client;
  Bar.Margins.Rect := RectF(4, 3, 4, 2);
  FBack := Button('‹', 'Назад', 0);
  FForward := Button('›', 'Вперёд', 29);
  FReload := Button('↻', 'Обновить', 58);
  FBack.Font.Size := 21;
  FForward.Font.Size := 21;
  FBack.StyledSettings := FBack.StyledSettings - [TStyledSetting.Size];
  FForward.StyledSettings := FForward.StyledSettings - [TStyledSetting.Size];
  FGo := Button('→', 'Открыть адрес (Enter)', 88);
  FGo.Visible := False;
  FGo.Align := TAlignLayout.Right;
  FGo.OnClick := Navigate;
  FHistory := TBrowserHistory.Create(Self);
  FHistory.Parent := Self;
  FHistory.OnOpen := OpenHistoryItem;
  FHistoryButton := Button('◷','История посещений',117);
  FHistoryButton.Align := TAlignLayout.Right;
  FHistoryButton.OnClick := FHistory.Toggle;
  FHistoryButton.Enabled := False;
{$IFDEF NTIZGIN_RENDER_POLICY}
  FRenderButton := Button('⚙', 'Отрисовка браузера', 146);
  FRenderButton.Align := TAlignLayout.Right;
  FRenderButton.OnClick := ShowRendering;
  FRenderMenu := TBrowserRenderMenu.Create(Self);
{$ENDIF}
  FAddress := TEdit.Create(Self);
  FAddress.Parent := Bar;
  FAddress.Margins.Rect := RectF(88, 0, 4, 0);
  FAddress.Align := TAlignLayout.Client;
  FAddress.TextPrompt := UiText('Адрес сайта');
  FAddress.Hint := UiText('Адрес страницы. Esc возвращает текущий адрес.');
  FAddress.ShowHint := True;
  FAddress.OnKeyDown := AddressKey;
  FAddress.AutoSelect := True;
  FDrop := TPopup.Create(Self);
  FDrop.Parent := FAddress;
  FDrop.PlacementTarget := FAddress;
  FDrop.StyleLookup := 'combopopupstyle';
  FDrop.DragWithParent := True;
  FDrop.AniDuration := 0;
  FMatches := TListBox.Create(FDrop);
  FMatches.Parent := FDrop;
  FMatches.Align := TAlignLayout.Client;
  FMatches.CanFocus := False;
  FMatches.ItemHeight := 30;
  FMatches.OnItemClick := Pick;
  FAddress.OnClick := Suggest;
  FAddress.OnChangeTracking := AddressChanged;
  FStatus := TLabel.Create(Self);
  FStatus.Parent := Self;
  FStatus.Align := TAlignLayout.Bottom;
  FStatus.Margins.Rect := RectF(6, 0, 6, 0);
  FStatus.Height := 26;
  FSlot := TLayout.Create(Self);
  FSlot.Parent := Self;
  FSlot.Align := TAlignLayout.Client;
  FSync := TTimer.Create(Self);
  FSync.Enabled := False;
  FSlot.OnResize := ScheduleSync;
  FSync.Interval := 16;
  FSync.OnTimer := SyncView;
  FLocationTimer := TTimer.Create(Self);
  FLocationTimer.Enabled := False;
  FLocationTimer.Interval := 500;
  FLocationTimer.OnTimer := ReadLocation;
  State('Введите адрес сайта и нажмите Enter');
end;

{$IFDEF NTIZGIN_RENDER_POLICY}
procedure TNTizginBrowserPane.ShowRendering(Sender: TObject);
begin
  TBrowserRenderMenu(FRenderMenu).OpenFor(FRenderButton, FCurrentURL);
end;
{$ENDIF}

destructor TNTizginBrowserPane.Destroy;
begin
  FreeAndNil(FDrop);
  CancelLocation;
  FreeAndNil(FLocationTimer);
  FreeAndNil(FSync);
  FreeAndNil(FView);
  inherited;
end;

procedure TNTizginBrowserPane.Notification(AComponent: TComponent; Operation: TOperation);
begin
  if (Operation = opRemove) and (AComponent = FView) then FView := nil;
  inherited;
end;

procedure TNTizginBrowserPane.Suggest(Sender: TObject);
begin
  if not FAddress.IsFocused or not FHistoryButton.Enabled then Exit;
  var Filter := FAddress.Text;
  if Filter=FDisplayed then Filter := '';
  var URLs: TArray<string>;
  try
    URLs := FHistory.Suggestions(Filter);
  except
    on E: Exception do FHistoryButton.Hint := UiText('История недоступна');
  end;
  if Length(URLs)=0 then
  begin
    FDrop.IsOpen := False;
    Exit;
  end;
  FMatches.BeginUpdate;
  try
    FMatches.Clear;
    for var URL in URLs do FMatches.Items.Add(URL);
    FMatches.ItemIndex := -1;
  finally
    FMatches.EndUpdate;
  end;
  FDrop.Width := FAddress.Width;
  FDrop.Height := FMatches.ItemHeight*FMatches.Count + 6;
  FDrop.IsOpen := True;
end;

procedure TNTizginBrowserPane.Pick(const Sender: TCustomListBox; const Item: TListBoxItem);
begin
  if Item=nil then Exit;
  var URL := Item.Text;
  FDrop.IsOpen := False;
  DisplayAddress(URL);
  Navigate(Self);
end;

procedure TNTizginBrowserPane.AddressChanged(Sender: TObject);
begin
  if csDestroying in ComponentState then Exit;
  FGo.Visible := (Trim(FAddress.Text)<>'') and (FAddress.Text<>FDisplayed);
  if Sender=FAddress then
    if FAddress.Text<>FDisplayed then Suggest(Sender)
    else FDrop.IsOpen := False;
end;

procedure TNTizginBrowserPane.OpenHistoryItem(Sender: TObject);
begin
  DisplayAddress(FHistory.SelectedURL);
  Navigate(Self);
end;

procedure TNTizginBrowserPane.FocusAddress;
begin
  if FAddress.CanFocus then
  begin
    FAddress.SetFocus;
    FAddress.SelectAll;
    Suggest(Self);
  end;
end;

procedure TNTizginBrowserPane.State(const Msg: string; Loading: Boolean);
begin
  FStatus.Text := UiText(Msg);
  FStatus.Hint := UiText(Msg);
  FStatus.ShowHint := True;
  FLoading := Loading;
  FReload.Enabled := Assigned(FView) and (FView.Engine.State = bsReady);
  FBack.Enabled := FReload.Enabled;
  FForward.Enabled := FReload.Enabled;
  if Loading then
  begin
    FReload.Text := '×';
    FReload.Hint := UiText('Остановить');
  end
  else
  begin
    FReload.Text := '↻';
    FReload.Hint := UiText('Обновить');
  end;
end;

procedure TNTizginBrowserPane.ReleaseView;
begin
  CancelLocation;
  FCurrentURL := '';
  FSync.Enabled := False;
  FreeAndNil(FView);
  State('Нажмите «Открыть», чтобы снова загрузить страницу');
end;

// Docking temporarily unparents every leaf on layout rebuild. Keep the native
// browser on its form so the FMX backend does not recreate it on every split.
procedure TNTizginBrowserPane.ScheduleSync(Sender: TObject);
begin
  if (FSync <> nil) and (FRestorePending or
    ((FView <> nil) and (FView.Engine.State <> bsFailed))) then
    FSync.Enabled := True;
end;

procedure TNTizginBrowserPane.DoAbsoluteChanged;
begin
  inherited;
  ScheduleSync(Self);
end;

procedure TNTizginBrowserPane.DoRootChanged;
begin
  inherited;
  if Assigned(FView) then
  begin
    FView.Visible := False;
  end;
  ScheduleSync(Self);
end;

procedure TNTizginBrowserPane.AncestorVisibleChanged(const Visible: Boolean);
begin
  inherited;
  if not Visible and Assigned(FDrop) then FDrop.IsOpen := False;
  if Assigned(FView) then
  begin
    if not Visible then FView.Visible := False;
  end;
  ScheduleSync(Self);
end;

procedure TNTizginBrowserPane.RestorePage(const URL: string);
begin
  if not (URL.StartsWith('https://', True) or URL.StartsWith('http://', True)) then Exit;
  try
    FLastPage := NormalizeAddress(URL);
  except
    on E: EArgumentException do Exit;
  end;
  DisplayAddress(FLastPage);
  FRestorePending := True;
  ScheduleSync(Self);
end;

procedure TNTizginBrowserPane.SyncView(Sender: TObject);
begin
  FSync.Enabled := False;
  if FRestorePending then
  begin
    if (Root = nil) or not FSlot.ParentedVisible or
      (FSlot.Width <= 1) or (FSlot.Height <= 1) then Exit;
    FRestorePending := False;
    if FAddress.Text = FLastPage then Navigate(Self);
    Exit;
  end;
  if (FView = nil) or (FView.Engine.State = bsFailed) then Exit;
  if (Root <> nil) and (FView.Parent <> Root.GetObject) then
  begin
    ReleaseView;
    Exit;
  end;
  if (Root = nil) or not FSlot.ParentedVisible then
  begin
    CancelLocation;
    // The SDK's GTK widget has no native hide operation.
{$IFDEF LINUX}
    ReleaseView;
{$ELSE}
    FView.Visible := False;
{$ENDIF}
    Exit;
  end;
  var R := FSlot.AbsoluteRect;
  FView.SetBounds(R.Left, R.Top, R.Width, R.Height);
  FView.Visible := (R.Width > 1) and (R.Height > 1);
  FLocationTimer.Enabled := FView.Visible and not FLoading and (FView.Engine.State = bsReady);
end;

function IsBrowserCopyKey(Key: Word; KeyChar: Char; Shift: TShiftState): Boolean;
{$IFDEF MACOS}
const ANSIKeyC = $08;
{$ENDIF}
begin
  if not ((ssCtrl in Shift) or (ssCommand in Shift)) or
     (ssAlt in Shift) or (ssShift in Shift) then Exit(False);
{$IFDEF MACOS}
  // macOS virtual key codes identify physical positions across input sources.
  var Event := TNSApplication.Wrap(TNSApplication.OCClass.sharedApplication).currentEvent;
  if (Event <> nil) and (Event.&type = NSKeyDown) then Exit(Event.keyCode = ANSIKeyC);
{$ENDIF}
  Result := (Key = Ord('C')) or (KeyChar = #3) or CharInSet(KeyChar,['c','C']) or
    (KeyChar = 'с') or (KeyChar = 'С') or (Key = Ord('с')) or (Key = Ord('С'));
end;

procedure TNTizginBrowserPane.AddressKey(Sender: TObject; var Key: Word;
  var KeyChar: Char; Shift: TShiftState);
begin
  if IsBrowserCopyKey(Key,KeyChar,Shift) then
  begin
    FAddress.CopyToClipboard;
    Key := 0;
    KeyChar := #0;
    Exit;
  end;
  if (Key=vkDown) and not FDrop.IsOpen then Suggest(Self);
  if FDrop.IsOpen then
  begin
    case Key of
      vkEscape: FDrop.IsOpen := False;
      vkDown: if FMatches.ItemIndex<FMatches.Count-1 then
        FMatches.ItemIndex := FMatches.ItemIndex+1;
      vkUp: if FMatches.ItemIndex>=0 then
        FMatches.ItemIndex := FMatches.ItemIndex-1;
      vkReturn:
        if FMatches.Selected<>nil then Pick(FMatches,FMatches.Selected)
        else Navigate(Sender);
    else
      if Key=vkTab then FDrop.IsOpen := False;
      Exit;
    end;
    Key := 0;
    KeyChar := #0;
    Exit;
  end;
  if (Key = vkEscape) and (FCurrentURL <> '') then
  begin
    DisplayAddress(FCurrentURL);
    Key := 0;
    KeyChar := #0;
    Exit;
  end;
  if Key <> vkReturn then Exit;
  Key := 0;
  KeyChar := #0;
  Navigate(Sender);
end;

procedure TNTizginBrowserPane.Navigate(Sender: TObject);
var URL: string;
begin
  if (Root = nil) or not ParentedVisible then Exit;
  FRestorePending := False;
  try
    URL := NormalizeAddress(FAddress.Text);
  except
    on E: EArgumentException do
    begin
      State('Проверьте адрес. Допустимы HTTP и HTTPS без логина и пароля.');
      Exit;
    end;
  end;
  CancelLocation;
  DisplayAddress(URL);
  if Assigned(FView) and ((FView.Engine.State = bsFailed) or
    (FView.Parent <> Root.GetObject)) then ReleaseView;
  try
    if FView = nil then
    begin
      FView := TAelitaWebView.Create(Self);
      FView.AutoInitialize := False;
{$IFDEF NTIZGIN_RENDER_POLICY}
      TBrowserRenderMenu(FRenderMenu).Attach(FView);
{$ENDIF}
      FView.Parent := Root.GetObject;
      FView.OnNavigationStarted := Started;
      FView.OnNavigationFinished := Finished;
      FView.OnError := Failed;
      SyncView(nil);
    end;
    State('Загрузка…', True);
{$IFDEF MACOS}
    // Initialize creates WKWebView and starts about:blank before the first site.
    if FView.Engine.State = bsCreated then
    begin
      FView.Initialize;
      if FView.Engine.State = bsFailed then Exit;
      ConfigureSafariAgent(FView);
    end;
{$ENDIF}
    FView.Navigate(URL);
{$IFNDEF MACOS}
    if FView.Engine.State = bsCreated then FView.Initialize;
{$ENDIF}
  except
    on E: Exception do
    begin
      ReleaseView;
      State('Не удалось запустить браузер');
    end;
  end;
end;

procedure TNTizginBrowserPane.Command(Sender: TObject);
begin
  if (FView = nil) or (FView.Engine.State <> bsReady) then Exit;
  try
    if Sender = FBack then FView.GoBack
    else if Sender = FForward then FView.GoForward
    else if FLoading then
    begin
      FView.Stop;
      State('Остановлено');
      FLocationTimer.Enabled := FView.Visible;
    end
    else FView.Reload;
  except
    on E: Exception do State('Не удалось выполнить команду браузера');
  end;
end;

procedure TNTizginBrowserPane.DisplayAddress(const Value: string);
begin
  FDrop.IsOpen := False;
  FDisplayed := Value;
  FAddress.Text := Value;
  FAddress.CaretPosition := 0;
  AddressChanged(nil);
end;

procedure TNTizginBrowserPane.CancelLocation;
begin
  if FLocationTimer <> nil then FLocationTimer.Enabled := False;
  if FLocationOp <> nil then FLocationOp.Cancel;
  FLocationOp := nil;
end;

procedure TNTizginBrowserPane.ApplyLocation(const Value: string);
var URL: string;
begin
  if FLoading or (FView = nil) or not FView.Visible then Exit;
  if not (Value.StartsWith('https://', True) or Value.StartsWith('http://', True)) then Exit;
  try
    URL := NormalizeAddress(Value);
  except
    on E: EArgumentException do Exit;
  end;
  if URL = FCurrentURL then Exit;
  FCurrentURL := URL;
  FLastPage := URL;
  try
    FHistory.Visit(URL);
  except
    on E: Exception do FHistoryButton.Hint := UiText('История недоступна');
  end;
  // A draft typed while a redirect was in flight belongs to the user.
  if FAddress.Text = FDisplayed then DisplayAddress(URL);
  if URL.StartsWith('http://', True) then State('HTTP без шифрования')
  else State('Готово');
end;

procedure TNTizginBrowserPane.ReadLocation(Sender: TObject);
{$IFDEF MSWINDOWS}
var Core: ICoreWebView2; Source: PWideChar;
{$ENDIF}
{$IFDEF MACOS}
var Web: WKWebView;
{$ENDIF}
begin
  if FLoading or (FView = nil) or not FView.Visible or
    (FView.Engine.State <> bsReady) or (FView.ControlsCount = 0) then Exit;
  // The SDK URL is the requested address, not the current document location.
{$IFDEF MSWINDOWS}
  if Supports(FView.Controls[0], ICoreWebView2, Core) then
  begin
    Source := nil;
    try
      if (Core.Get_Source(Source) = 0) and (Source <> nil) then ApplyLocation(string(Source));
    finally
      CoTaskMemFree(Source);
    end;
  end;
{$ELSEIF Defined(MACOS)}
  if Supports(FView.Controls[0], WKWebView, Web) and (Web.URL <> nil) then
    ApplyLocation(NSStrToStr(Web.URL.absoluteString));
{$ELSE}
  if (FLocationOp <> nil) and not FLocationOp.IsCompleted then Exit;
  FLocationOp := FView.ExecuteJavaScript('window.location.href',
    procedure(const Reply: TJavaScriptResult)
    begin
      if not Reply.Succeeded then Exit;
      var Value := TJSONObject.ParseJSONValue(Reply.JSON);
      try
        if Value is TJSONString then ApplyLocation(Value.Value);
      finally
        Value.Free;
      end;
    end);
{$ENDIF}
end;

procedure TNTizginBrowserPane.Started(Sender: TObject);
begin
  CancelLocation;
  State('Загрузка…', True);
end;

procedure TNTizginBrowserPane.Finished(Sender: TObject);
const
  // Native WebViews receive page keystrokes before the FMX form. Use the
  // physical key and let the browser handle selection, format and clipboard.
  CopyShortcut =
    '(()=>{if(window.__ntCopyKey)return;window.__ntCopyKey=true;' +
    'window.addEventListener("keydown",e=>{' +
    'if(!e.isTrusted||e.defaultPrevented||e.isComposing||e.code!=="KeyC"||' +
    'e.altKey||e.shiftKey||!(e.ctrlKey||e.metaKey))return;' +
    'if(document.execCommand("copy"))e.preventDefault();' +
    '},true)})()';
begin
  FCurrentURL := '';
  State('Готово');
  if FView.Engine.State = bsReady then
    FView.ExecuteJavaScript(CopyShortcut,
      procedure(const Reply: TJavaScriptResult)
      begin
        // Unsupported documents keep their native keyboard handling.
      end);
  FLocationTimer.Enabled := FView.Visible;
  ReadLocation(Self);
end;

procedure TNTizginBrowserPane.Failed(Sender: TObject; const Error: TBrowserError);
begin
  CancelLocation;
  if FView.Engine.State = bsFailed then
  begin
    FView.Visible := False;
    FSync.Enabled := False;
{$IFDEF MSWINDOWS}
    State('Проверьте WebView2 Runtime и WebView2Loader.dll');
{$ELSEIF Defined(LINUX)}
    State('Проверьте WebKitGTK 4.1 и JavaScriptCore');
{$ELSE}
    State('Не удалось запустить WebKit');
{$ENDIF}
  end
  else State('Не удалось загрузить страницу');
end;

end.
