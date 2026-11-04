unit NTizgin.UI.TerminalWindow;

interface

uses
  System.Classes, System.UITypes, FMX.Forms, FMX.Types, FMX.Controls,
  FMX.Styles, FMX.Layouts,
  FMX.Objects, nbDocking.PaneHost, nbDocking.PaneTree,
  nbDocking.WindowTitleBar, nbVectorButton;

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
    FOnWindowKeyDown: TTerminalWindowKeyEvent;
  public
    procedure KeyDown(var Key: Word; var KeyChar: WideChar;
      Shift: TShiftState); override;
    procedure Initialize(AReturnHost: TnbDockingPaneHost;
      AStyleBook: TStyleBook; AOnTabDragMove: TPaneHostTabDragMoveEvent;
      AOnTabDragEnd: TPaneHostTabDragEndEvent;
      AOnAddRequested: TNotifyEvent; AOnWindowKeyDown: TTerminalWindowKeyEvent);
    procedure ApplyColors(ABackground, ASurface, AText, AAccent: TAlphaColor);
    procedure ReturnTabs;
  end;

implementation

{$R *.fmx}

uses
  NTizgin.UI.DockingChrome;

procedure TNTizginTerminalWindow.Initialize(AReturnHost: TnbDockingPaneHost;
  AStyleBook: TStyleBook; AOnTabDragMove: TPaneHostTabDragMoveEvent;
  AOnTabDragEnd: TPaneHostTabDragEndEvent;
  AOnAddRequested: TNotifyEvent; AOnWindowKeyDown: TTerminalWindowKeyEvent);
begin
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
  if Key <> 0 then
    inherited;
end;

procedure TNTizginTerminalWindow.ApplyColors(ABackground, ASurface, AText,
  AAccent: TAlphaColor);
begin
  Fill.Color := ABackground;
  TitleBarBackground.Fill.Color := ASurface;
  ApplyNTizginDockHostChrome(DockHost, ABackground, ASurface, AText, AAccent);
end;

procedure TNTizginTerminalWindow.ReturnTabs;
var
  Node: TPaneNode;
  ActiveLeaf: TPaneLeaf;
  Caption: string;
begin
  if FReturningTabs or (FReturnHost = nil) then Exit;
  FReturningTabs := True;
  try
    while DockHost.TabCount > 0 do
    begin
      Node := DockHost.TakeTabTree(0, Caption, ActiveLeaf);
      if Node <> nil then
        FReturnHost.AddTabWithTree(Caption, Node, ActiveLeaf);
    end;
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
