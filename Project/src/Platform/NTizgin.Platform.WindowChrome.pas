unit NTizgin.Platform.WindowChrome;

interface

uses
  FMX.Controls, nbDocking.WindowTitleBar;

procedure ConfigureNTizginWindowChrome(ARoot, AHeader, ATabsHost: TControl;
  ATitleBar: TnbWindowTitleBar);

implementation

uses FMX.Types, FMX.Forms
{$IF Defined(MACOS) and not Defined(IOS)}
  , System.Classes, Macapi.AppKit, Macapi.Foundation, Macapi.ObjectiveC,
  Macapi.Helpers, Macapi.ObjCRuntime, FMX.Platform.Mac, FMX.Helpers.Mac
{$ENDIF}
  ;

{$IF Defined(MACOS) and not Defined(IOS)}
type
  IFullScreenObserver = interface(IObjectiveC)
    ['{6D510B01-B952-4579-A350-47F26D968F7B}']
    procedure didEnterFullScreen(Note: NSNotification); cdecl;
    procedure didExitFullScreen(Note: NSNotification); cdecl;
    procedure minimizeWindow(Sender: Pointer); cdecl;
  end;

  TFullScreenObserver = class(TOCLocal, IFullScreenObserver)
  private
    FButtons: array[0..2] of NSButton;
    FMinimize: Boolean;
    procedure RemoveButtons;
    procedure Configure(const Wnd: NSWindow);
  public
    procedure didEnterFullScreen(Note: NSNotification); cdecl;
    procedure didExitFullScreen(Note: NSNotification); cdecl;
    procedure minimizeWindow(Sender: Pointer); cdecl;
    property NativeID: Pointer read GetObjectID;
  end;

  TFullScreenChrome = class(TComponent)
  private
    FObserver: TFullScreenObserver;
  public
    constructor Attach(AOwner: TComponent; const Wnd: NSWindow);
    destructor Destroy; override;
  end;

procedure TFullScreenObserver.Configure(const Wnd: NSWindow);
var
  Button: NSButton;
  Overlay: NSWindow;
  Content, Frame: NSView;
begin
  if (Wnd = nil) or (Wnd.styleMask and NSFullScreenWindowMask = 0) then Exit;
  Button := Wnd.standardWindowButton(NSWindowCloseButton);
  if Button = nil then Exit;
  // AppKit moves the traffic lights to a transient child window. Never
  // hide the FMX window or touch the separate system menu bar.
  Overlay := Button.window;
  if (Overlay = nil) or (NSObjectToID(Overlay) = NSObjectToID(Wnd)) or
    (Overlay.parentWindow = nil) or
    (NSObjectToID(Overlay.parentWindow) <> NSObjectToID(Wnd)) then Exit;
  Content := TNSView.Wrap(Overlay.contentView);
  if Content = nil then Exit;
  Frame := TNSView.Wrap(Content.superview);
  if Frame = nil then Exit;
  // AppKit animates the overlay's alpha on hover. Hide its frame instead.
  Overlay.setIgnoresMouseEvents(True);
  Overlay.setHasShadow(False);
  Overlay.setOpaque(False);
  Overlay.setBackgroundColor(TNSColor.Wrap(TNSColor.OCClass.clearColor));
  Frame.setHidden(True);

  // Keep native controls in the reserved inset, independent of the sliding title bar.
  if FButtons[0] <> nil then Exit;
  Content := TNSView.Wrap(Wnd.contentView);
  for var I := 0 to High(FButtons) do
  begin
    Button := TNSWindow.OCClass.standardWindowButton(I,
      NSTitledWindowMask or NSClosableWindowMask or NSMiniaturizableWindowMask or NSResizableWindowMask);
    if Button = nil then
    begin
      RemoveButtons;
      Exit;
    end;
    FButtons[I] := Button;
    Button.setTarget(NSObjectToID(Wnd));
    case I of
      NSWindowCloseButton: Button.setAction(sel_getUid('performClose:'));
      NSWindowMiniaturizeButton:
        begin
          Button.setTarget(NativeID);
          Button.setAction(sel_getUid('minimizeWindow:'));
        end;
      NSWindowZoomButton: Button.setAction(sel_getUid('toggleFullScreen:'));
    end;
    if Content.isFlipped then
      Button.setFrame(NSMakeRect(12 + I * 23, 11, 14, 14))
    else
    begin
      Button.setFrame(NSMakeRect(12 + I * 23, Content.bounds.size.height - 25, 14, 14));
      Button.setAutoresizingMask(NSViewMinYMargin);
    end;
    Content.addSubview(Button);
    Button.setEnabled(True);
  end;
end;

procedure TFullScreenObserver.RemoveButtons;
begin
  for var I := 0 to High(FButtons) do
    if FButtons[I] <> nil then
    begin
      FButtons[I].setTarget(nil);
      FButtons[I].removeFromSuperview;
      FButtons[I] := nil;
    end;
end;

procedure TFullScreenObserver.minimizeWindow(Sender: Pointer);
begin
  // AppKit only allows minimization once the fullscreen transition has ended.
  FMinimize := True;
  TNSButton.Wrap(Sender).window.toggleFullScreen(nil);
end;

procedure TFullScreenObserver.didExitFullScreen(Note: NSNotification);
begin
  RemoveButtons;
  if FMinimize then
  begin
    FMinimize := False;
    TNSWindow.Wrap(Note.&object).performMiniaturize(nil);
  end;
end;

procedure TFullScreenObserver.didEnterFullScreen(Note: NSNotification);
begin
  Configure(TNSWindow.Wrap(Note.&object));
end;

constructor TFullScreenChrome.Attach(AOwner: TComponent; const Wnd: NSWindow);
var Name: NSString;
begin
  inherited Create(AOwner);
  FObserver := TFullScreenObserver.Create;
  Name := CocoaNSStringConst('/System/Library/Frameworks/AppKit.framework/AppKit',
    'NSWindowDidEnterFullScreenNotification');
  TNSNotificationCenter.Wrap(TNSNotificationCenter.OCClass.defaultCenter).addObserver(
    FObserver.NativeID, sel_getUid('didEnterFullScreen:'), NSObjectToID(Name), NSObjectToID(Wnd));
  Name := CocoaNSStringConst('/System/Library/Frameworks/AppKit.framework/AppKit',
    'NSWindowDidExitFullScreenNotification');
  TNSNotificationCenter.Wrap(TNSNotificationCenter.OCClass.defaultCenter).addObserver(
    FObserver.NativeID, sel_getUid('didExitFullScreen:'), NSObjectToID(Name), NSObjectToID(Wnd));
  FObserver.Configure(Wnd);
end;

destructor TFullScreenChrome.Destroy;
begin
  if FObserver <> nil then
  begin
    TNSNotificationCenter.Wrap(TNSNotificationCenter.OCClass.defaultCenter).removeObserver(
      FObserver.NativeID);
    FObserver.RemoveButtons;
    FObserver.Free;
  end;
  inherited;
end;
{$ENDIF}

type TWindowChromeControlAccess = class(TControl);

procedure ConfigureNTizginWindowChrome(ARoot, AHeader, ATabsHost: TControl;
  ATitleBar: TnbWindowTitleBar);
{$IF Defined(MACOS) and not Defined(IOS)}
var Scale: Single;
{$ENDIF}
begin
{$IF Defined(MACOS) and not Defined(IOS)}
  // Let FMX manage native fullscreen transitions and window restoration.
  if (ARoot.Root <> nil) and (ARoot.Root.GetObject is TForm) then
    TForm(ARoot.Root.GetObject).ShowFullScreenIcon := True;
  AHeader.Parent := ARoot;
  AHeader.Index := 0;
  AHeader.Align := TAlignLayout.Top;
  // Keep the compact header height configured in the FMX form.
  if ATitleBar.DockingHost <> nil then
    ATitleBar.DockingHost.TabBarSize := AHeader.Height;
  TWindowChromeControlAccess(ARoot).Realign;
  ATitleBar.MacUnifiedTitleBar := True;
  ATitleBar.Apply;
  Scale := TWindowChromeControlAccess(ARoot).Scale.X;
  if Scale <= 0 then Scale := 1;
  ATabsHost.Padding.Left := ATitleBar.MacSystemButtonsInset / Scale;
  TWindowChromeControlAccess(ARoot).Realign;
  ATitleBar.Apply;
  if (ARoot.Root <> nil) and (ARoot.Root.GetObject is TForm) then
  begin
    for var I := 0 to ATitleBar.ComponentCount - 1 do
      if ATitleBar.Components[I] is TFullScreenChrome then Exit;
    TFullScreenChrome.Attach(ATitleBar,
      WindowHandleToPlatform(TForm(ARoot.Root.GetObject).Handle).Wnd);
  end;
{$ENDIF}
end;

end.
