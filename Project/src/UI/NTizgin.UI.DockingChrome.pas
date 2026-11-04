unit NTizgin.UI.DockingChrome;

interface

uses
  System.Types, System.UITypes,
  nbDocking.PaneHost, nbDocking.Types;

procedure ApplyNTizginDockHostChrome(AHost: TnbDockingPaneHost;
  ABackground, ASurface, AText, AAccent: TAlphaColor);
procedure ApplyNTizginDockPaneColors(AContent: TnbDockingPaneContent;
  ABackground, ASurface, AText: TAlphaColor;
  AAlwaysShowActive: Boolean = False);
procedure ApplyNTizginDockPaneChrome(AContent: TnbDockingPaneContent;
  ABackground, ASurface, AText: TAlphaColor;
  AAlwaysShowActive: Boolean = False);

implementation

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

procedure ApplyNTizginDockHostChrome(AHost: TnbDockingPaneHost;
  ABackground, ASurface, AText, AAccent: TAlphaColor);
begin
  if AHost = nil then Exit;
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
