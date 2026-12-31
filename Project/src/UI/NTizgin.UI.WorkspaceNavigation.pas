unit NTizgin.UI.WorkspaceNavigation;

interface

uses System.Classes, System.Types, System.Generics.Collections, FMX.Controls,
  nbDocking.PaneHost, NTizgin.UI.TerminalWindow;

procedure PreviewTabMove(SourceHost, DockHost: TnbDockingPaneHost;
  TabsHostLayout: TControl; Windows: TList<TNTizginTerminalWindow>; const AScreenPoint: TPointF);
function FinishTabMove(SourceHost, DockHost: TnbDockingPaneHost;
  TabsHostLayout: TControl; Windows: TList<TNTizginTerminalWindow>; AIndex: Integer;
  const AScreenPoint: TPointF; ShowDocuments, ShowDefault: TThreadMethod): Boolean;
procedure ShowDocumentsLayer(DockHost: TnbDockingPaneHost;
  DocumentWorkspace, ServicePaneHost, ServicePages: TControl);
procedure ShowServicesLayer(DockHost: TnbDockingPaneHost;
  DocumentWorkspace, ServicePaneHost, ServicePages: TControl);

implementation

uses NTizgin.Terminal.Pane;

function TabTarget(SourceHost, DockHost: TnbDockingPaneHost;
  TabsHostLayout: TControl; Windows: TList<TNTizginTerminalWindow>; const AScreenPoint: TPointF): TnbDockingPaneHost;

  function ContainsPoint(Control: TControl): Boolean;
  begin
    if (Control = nil) or not Control.Visible then Exit(False);
    var P := Control.ScreenToLocal(AScreenPoint);
    Result := (P.X >= 0) and (P.Y >= 0) and
      (P.X <= Control.Width) and (P.Y <= Control.Height);
  end;

  function IsTarget(Host: TnbDockingPaneHost; Tabs: TControl): Boolean;
  begin
    Result := (Host <> SourceHost) and (ContainsPoint(Host) or ContainsPoint(Tabs));
  end;

begin
  if IsTarget(DockHost, TabsHostLayout) then Exit(DockHost);
  if Windows <> nil then
    for var Window in Windows do
      if IsTarget(Window.DockHost, Window.TabsHostLayout) then Exit(Window.DockHost);
  Result := nil;
end;

procedure ClearPreviews(SourceHost, DockHost: TnbDockingPaneHost;
  Windows: TList<TNTizginTerminalWindow>);
begin
  if DockHost <> SourceHost then DockHost.CancelExternalTabDrag;
  if Windows <> nil then
    for var Window in Windows do
      if Window.DockHost <> SourceHost then Window.DockHost.CancelExternalTabDrag;
end;

procedure PreviewTabMove(SourceHost, DockHost: TnbDockingPaneHost;
  TabsHostLayout: TControl; Windows: TList<TNTizginTerminalWindow>; const AScreenPoint: TPointF);
begin
  ClearPreviews(SourceHost, DockHost, Windows);
  var Target := TabTarget(SourceHost, DockHost, TabsHostLayout, Windows, AScreenPoint);
  if Target <> nil then Target.UpdateExternalTabDrag(AScreenPoint);
end;

function FinishTabMove(SourceHost, DockHost: TnbDockingPaneHost;
  TabsHostLayout: TControl; Windows: TList<TNTizginTerminalWindow>; AIndex: Integer;
  const AScreenPoint: TPointF; ShowDocuments, ShowDefault: TThreadMethod): Boolean;
var
  TerminalWindow, SourceWindow: TNTizginTerminalWindow;
  DropOnTabBar: Boolean;
begin
  Result := False;
  var TargetHost := TabTarget(SourceHost, DockHost, TabsHostLayout, Windows, AScreenPoint);
  ClearPreviews(SourceHost, DockHost, Windows);
  if TargetHost = nil then Exit;
  DropOnTabBar := TargetHost.IsScreenPointOverTabBar(AScreenPoint);

  Result := True;
  if not SourceHost.MoveTabTo(AIndex, TargetHost, AScreenPoint, DropOnTabBar) then Exit;
  if TargetHost = DockHost then
    ShowDocuments();
  if TargetHost.ActiveLeafContent is TNTizginTerminalPane then
    TNTizginTerminalPane(TargetHost.ActiveLeafContent).FocusTerminal;

  SourceWindow := nil;
  if Windows <> nil then
    for TerminalWindow in Windows do
      if TerminalWindow.DockHost = SourceHost then
      begin
        SourceWindow := TerminalWindow;
        Break;
      end;
  if (SourceWindow <> nil) and (SourceHost.TabCount = 0) then
    SourceWindow.QueueCloseIfEmpty
  else if (SourceHost = DockHost) and (SourceHost.TabCount = 0) then
    ShowDefault();
end;

procedure ShowDocumentsLayer(DockHost: TnbDockingPaneHost;
  DocumentWorkspace, ServicePaneHost, ServicePages: TControl);
begin
  ServicePages.Visible := False;
  ServicePaneHost.Visible := False;
  ServicePaneHost.SendToBack;
  DocumentWorkspace.Visible := True;
  DockHost.SetWorkspaceContentVisible(True);
  DocumentWorkspace.BringToFront;
end;

procedure ShowServicesLayer(DockHost: TnbDockingPaneHost;
  DocumentWorkspace, ServicePaneHost, ServicePages: TControl);
begin
  DocumentWorkspace.Visible := True;
  DockHost.SetWorkspaceContentVisible(False);
  DocumentWorkspace.BringToFront;
  ServicePaneHost.Visible := True;
  ServicePages.Visible := True;
  ServicePaneHost.BringToFront;
end;

end.
