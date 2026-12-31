unit NTizgin.UI.DockingChrome;

interface

uses
  System.Types, System.UITypes,
  nbDocking.PaneHost, nbDocking.Types;

procedure ApplyNTizginDockHostChrome(AHost: TnbDockingPaneHost;
  ABackground, ASurface, AText, AAccent: TAlphaColor;
  AWindowHost: Boolean = False);
procedure ApplyNTizginDockPaneColors(AContent: TnbDockingPaneContent;
  ABackground, ASurface, AText: TAlphaColor;
  AAlwaysShowActive: Boolean = False);
procedure ApplyNTizginDockPaneChrome(AContent: TnbDockingPaneContent;
  ABackground, ASurface, AText: TAlphaColor;
  AAlwaysShowActive: Boolean = False);

function FilePaneBorderColor(ASurface, AText: TAlphaColor): TAlphaColor;

procedure SetDockEditorVisible(AHost: TnbDockingPaneHost;
      AAnchor, AEditor: TnbDockingPaneContent; AVisible: Boolean);

procedure ToggleServerGroups(AHost: TnbDockingPaneHost;
  ABody, AGroups: TnbDockingPaneContent; var AWidth: Single; const AHint: string);

implementation

procedure ToggleServerGroups(AHost: TnbDockingPaneHost;
  ABody, AGroups: TnbDockingPaneContent; var AWidth: Single; const AHint: string);
begin
  if AGroups.Parent <> nil then
  begin
    AHost.ActivateContent(AGroups);
    if AHost.ActiveLeafContent <> AGroups then Exit;
    AWidth := AGroups.Width + AGroups.Margins.Left + AGroups.Margins.Right;
    AHost.TakeActiveContent;
    AGroups.Visible := False;
    ABody.SetHeaderActionVisual('toggle-groups', 'forward',
      AHint);
  end
  else
  begin
    AHost.ActivateContent(ABody);
    if AHost.ActiveLeafContent <> ABody then Exit;
    AGroups.Visible := True;
    var Leaf := AHost.SplitActive(sdLeft, AGroups);
    AHost.SetLeafLogicalSize(Leaf, AWidth);
    ABody.SetHeaderActionVisual('toggle-groups', 'back',
      AHint);
  end;
  AHost.ActivateContent(ABody);
end;

procedure SetDockEditorVisible(AHost: TnbDockingPaneHost;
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

function BlendColor(const ABase, AOver: TAlphaColor;
  AAmount: Single): TAlphaColor;
var
  Base, Over, Mixed: TAlphaColorRec;
begin
  Base := TAlphaColorRec(ABase);
  Over := TAlphaColorRec(AOver);
  Mixed.A := $FF;
  Mixed.R := Round(Base.R + (Over.R - Base.R) * AAmount);
  Mixed.G := Round(Base.G + (Over.G - Base.G) * AAmount);
  Mixed.B := Round(Base.B + (Over.B - Base.B) * AAmount);
  Result := TAlphaColor(Mixed);
end;

function FilePaneBorderColor(ASurface, AText: TAlphaColor): TAlphaColor;
begin
  {$IFDEF MACOS}
  Result := BlendColor(ASurface, AText, 0.30);
  {$ELSE}
  Result := AText;
  {$ENDIF}
end;

procedure ApplyNTizginDockHostChrome(AHost: TnbDockingPaneHost;
  ABackground, ASurface, AText, AAccent: TAlphaColor;
  AWindowHost: Boolean);
begin
  if AHost = nil then Exit;
  {$IFDEF MACOS}
  // Leave the lower corners to AppKit. Nested hosts share the outer inset.
  if AWindowHost then
    AHost.Margins.Rect := RectF(4, 0, 4, 5);
  {$ENDIF}
  AHost.BackgroundColor := ABackground;
  AHost.TabBarColor := ASurface;
  AHost.TabActiveColor := BlendColor(ASurface, AAccent, 0.22);
  AHost.TabInactiveColor := ASurface;
  AHost.TabHoverColor := BlendColor(ASurface, AAccent, 0.10);
  AHost.TabTextColor := AText;
  AHost.AccentColor := AAccent;
  AHost.SplitterColor := ASurface;
end;

procedure ApplyNTizginDockPaneColors(AContent: TnbDockingPaneContent;
  ABackground, ASurface, AText: TAlphaColor;
  AAlwaysShowActive: Boolean);
begin
  if AContent = nil then Exit;
  AContent.HeaderBgColor := ASurface;
  AContent.HeaderTextColor := AText;
  AContent.Fill.Color := ABackground;
  AContent.AlwaysShowActive := AAlwaysShowActive;
end;

procedure ApplyNTizginDockPaneChrome(AContent: TnbDockingPaneContent;
  ABackground, ASurface, AText: TAlphaColor;
  AAlwaysShowActive: Boolean);
begin
  if AContent = nil then Exit;
  AContent.Padding.Rect := RectF(1, 1, 1, 1);
  AContent.XRadius := 4;
  AContent.YRadius := 4;
  ApplyNTizginDockPaneColors(AContent, ABackground, ASurface, AText,
    AAlwaysShowActive);
end;

end.
