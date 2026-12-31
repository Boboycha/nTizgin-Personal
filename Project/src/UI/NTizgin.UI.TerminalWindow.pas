unit NTizgin.UI.TerminalWindow;

interface

uses
  System.Classes, System.UITypes, System.Types, FMX.Forms, FMX.Types, FMX.Controls,
  FMX.Styles, FMX.Layouts,
  FMX.Objects, nbDocking.PaneHost, nbDocking.PaneTree,
  nbDocking.WindowTitleBar, nbVectorButton, NTizgin.UI.DeferredAction;

type
  TTerminalWindowKeyEvent = procedure(Sender: TObject; var Key: Word;
    var KeyChar: WideChar; Shift: TShiftState) of object;

  TNTizginTerminalWindow = class(TForm)
    RootLayout: TLayout;
    TitleBarLayout: TLayout;
    TitleBarBackground: TRectangle;
    TabsHostLayout: TLayout;
    WindowButtonsLayout: TLayout;
    WindowMinimizeButton: TnbVectorButton;
    WindowMaximizeButton: TnbVectorButton;
    WindowCloseButton: TnbVectorButton;
    DockHost: TnbDockingPaneHost;
    WindowTitleBar: TnbWindowTitleBar;
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
  private
    FReturnHost: TnbDockingPaneHost;
    FReturningTabs: Boolean;
    FDeferredClose: TNTizginDeferredAction;
    FStoppingDeferredActions: Boolean;
    FOnWindowKeyDown: TTerminalWindowKeyEvent;
    procedure DeliverCloseIfEmpty;
  public
    destructor Destroy; override;
    procedure KeyDown(var Key: Word; var KeyChar: WideChar;
      Shift: TShiftState); override;
    procedure Initialize(AReturnHost: TnbDockingPaneHost;
      AStyleBook: TStyleBook; AOnTabDragMove: TPaneHostTabDragMoveEvent;
      AOnTabDragEnd: TPaneHostTabDragEndEvent;
      AOnAddRequested: TNotifyEvent; AOnWindowKeyDown: TTerminalWindowKeyEvent);
    procedure ApplyColors(ABackground, ASurface, AText, AAccent: TAlphaColor);
    procedure ReturnTabs;
    procedure QueueCloseIfEmpty;
  end;

implementation

{$R *.fmx}

uses
  System.SysUtils, NTizgin.UI.DockingChrome, NTizgin.Platform.WindowChrome;

destructor TNTizginTerminalWindow.Destroy;
begin
  FStoppingDeferredActions := True;
  FreeAndNil(FDeferredClose);
  inherited;
end;

procedure TNTizginTerminalWindow.QueueCloseIfEmpty;
begin
  if FStoppingDeferredActions or (csDestroying in ComponentState) then Exit;
  if FDeferredClose = nil then
    FDeferredClose := TNTizginDeferredAction.Create(Self, DeliverCloseIfEmpty);
  FDeferredClose.Post;
end;

procedure TNTizginTerminalWindow.DeliverCloseIfEmpty;
begin
  if not FStoppingDeferredActions and (DockHost.TabCount = 0) then Close;
end;

procedure TNTizginTerminalWindow.Initialize(AReturnHost: TnbDockingPaneHost;
  AStyleBook: TStyleBook; AOnTabDragMove: TPaneHostTabDragMoveEvent;
  AOnTabDragEnd: TPaneHostTabDragEndEvent;
  AOnAddRequested: TNotifyEvent; AOnWindowKeyDown: TTerminalWindowKeyEvent);
begin
  ConfigureNTizginWindowChrome(RootLayout, TitleBarLayout, TabsHostLayout,
    WindowTitleBar);
  FReturnHost := AReturnHost;
  StyleBook := AStyleBook;
  DockHost.OnTabDragMove := AOnTabDragMove;
  DockHost.OnTabDragEnd := AOnTabDragEnd;
  DockHost.OnAddRequested := AOnAddRequested;
  FOnWindowKeyDown := AOnWindowKeyDown;
end;

procedure TNTizginTerminalWindow.KeyDown(var Key: Word; var KeyChar: WideChar;
  Shift: TShiftState);
begin
  if Assigned(FOnWindowKeyDown) then
    FOnWindowKeyDown(Self, Key, KeyChar, Shift);
  if (Key <> 0) or (KeyChar <> #0) then
    inherited;
end;

procedure TNTizginTerminalWindow.ApplyColors(ABackground, ASurface, AText,
  AAccent: TAlphaColor);
begin
  Fill.Color := ABackground;
  TitleBarBackground.Fill.Color := ASurface;
  ApplyNTizginDockHostChrome(DockHost, ABackground, ASurface, AText, AAccent, True);
end;

procedure TNTizginTerminalWindow.ReturnTabs;
begin
  if FReturningTabs or (FReturnHost = nil) then Exit;
  FReturningTabs := True;
  try
    while DockHost.TabCount > 0 do
      if not DockHost.MoveTabTo(0, FReturnHost, PointF(0, 0), True) then
        raise EInvalidOperation.Create('Unable to return terminal tab');
  finally
    FReturningTabs := False;
  end;
end;

procedure TNTizginTerminalWindow.FormClose(Sender: TObject;
  var Action: TCloseAction);
begin
  ReturnTabs;
  Action := TCloseAction.caFree;
end;

end.
