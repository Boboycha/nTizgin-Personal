unit NTizgin.UI.Appearance;

interface

uses
  System.Classes, System.UITypes, System.SysUtils, System.Generics.Collections,
  System.Types, FMX.Types, FMX.Graphics, FMX.Objects, FMX.Controls, FMX.StdCtrls, nbDocking.PaneHost, nbDocking.Types, UniList.Control,
  NTizgin.App.Settings, NTizgin.Theme.Manager, NTizgin.UI.Glass;

const
  GlassContentAlpha = 170;
  GlassActionInset = 5;

type
  // Owned by the form only while Glass is enabled. The application controls
  // stay with their original owners and parents.
  TNTizginAppearance = class(TComponent)
  private
    FScene: TGlassScene;
    FPalette: TGlassPalette;
    FText, FSecondary: TAlphaColor;
    FRestore: TDictionary<TComponent,TProc>;
    FServices: TControl;
    procedure NavStateChanged(Sender: TObject);
    procedure PaintNav(Sender: TObject; Canvas: TCanvas; const ARect: TRectF);
    procedure NavItem(Button: TButton; const Lookup: string);
    procedure Heading(Title: TLabel; Branded: Boolean);
    procedure TintPath(Glyph: TPath);
    procedure HeaderGap(Header: TControl);
    procedure HostBackdrop(Host: TnbDockingPaneHost; Container: TControl);
    procedure DecoratePane(Pane: TnbDockingPaneContent);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    property TextColor: TAlphaColor read FText;
    procedure Remember(Target: TComponent; const Restore: TProc);
    procedure ListView(List: TUniListView);
    procedure Lists(Owner: TComponent);
    procedure Document(Pane: TnbDockingPaneContent);
    procedure Docked(Host: TnbDockingPaneHost; const Panes: array of TnbDockingPaneContent);
    constructor CreateGlass(Root: TControl; const Colors: TNTizginAppThemeColors;
      Mode: TNTizginAppearanceMode; const YamlPath: string);
    destructor Destroy; override;
    procedure Surface(Parent: TControl; Before: TControl = nil; Embedded: Boolean = False);
    procedure Navigation(Header, Items, Services: TControl; Styles: TFmxObject);
    procedure WindowBar(Host: TnbDockingPaneHost; Background, Center: TControl);
    procedure Servers(Host: TnbDockingPaneHost; Groups, Body, Editor: TnbDockingPaneContent;
      GroupList, ServersList: TUniListView);
  end;

implementation

uses FMX.Layouts, FMX.ActnList, nbVectorButton, nbVectorIcons, uFmxStyleRecolor;

type
  // Draw only the exposed regions of service pages, never a full frame
  // behind a busy terminal. This control supplies window coordinates.
  TWindowSource = class(TGlassScene)
  protected
    procedure Paint; override;
  end;

procedure TWindowSource.Paint;
begin
end;

constructor TNTizginAppearance.CreateGlass(Root: TControl;
  const Colors: TNTizginAppThemeColors; Mode: TNTizginAppearanceMode; const YamlPath: string);
var
  Scheme: TThemeScheme;

  function Color(const Hex: string; Fallback: TAlphaColor): TAlphaColor;
  var Value: Integer;
  begin
    if (Length(Hex)=6) and TryStrToInt('$'+Hex,Value) and (Value>=0) then
      Result := $FF000000 or Cardinal(Value)
    else Result := Fallback;
  end;

begin
  inherited Create(nil);
  FRestore := TDictionary<TComponent,TProc>.Create;
  if YamlPath<>'' then
    try
      Scheme := LoadThemeScheme(YamlPath);
    except
      on E: EInOutError do Scheme := Default(TThemeScheme);
      on E: EStreamError do Scheme := Default(TThemeScheme);
      on E: EEncodingError do Scheme := Default(TThemeScheme);
    end;
  var Base := Color(Scheme.Background,Colors.Background);
  var Offset := 8*Ord(DarkBase(Base));
  // Termius YAML numbers ANSI colors from 01. Yellow is 04 or bright 12.
  var Ribbon := Color(Scheme.Colors[4+Offset],Palettes[gtAmber].Accent);
  case Mode of
    amAmber: Ribbon := Palettes[gtAmber].Accent;
    amAurora: Ribbon := Palettes[gtAurora].Accent;
    amOrchid: Ribbon := Palettes[gtOrchid].Accent;
  end;
  FPalette := GlassPalette(Base,Color(Scheme.Foreground,Colors.Text),
    Color(Scheme.Colors[5+Offset],Colors.Accent),
    Color(Scheme.Colors[7+Offset],Colors.Surface),
    Color(Scheme.Colors[6],Colors.Accent),Ribbon);
  FText := FPalette.Text;
  FSecondary := FPalette.Muted;
  FScene := TWindowSource.CreateBackdrop(Self,FPalette);
  FScene.Align := TAlignLayout.Contents;
  FScene.Parent := Root;
  FScene.SendToBack;
end;

procedure TNTizginAppearance.Remember(Target: TComponent; const Restore: TProc);
begin
  Target.FreeNotification(Self);
  FRestore.Add(Target,Restore);
end;

procedure TNTizginAppearance.Notification(AComponent: TComponent; Operation: TOperation);
begin
  if (Operation=opRemove) and Assigned(FRestore) then FRestore.Remove(AComponent);
  inherited;
end;

destructor TNTizginAppearance.Destroy;
begin
  if Assigned(FRestore) then
    for var Target in FRestore.Keys.ToArray do
    begin
      var Undo: TProc;
      if FRestore.TryGetValue(Target,Undo) then
      begin
        Target.RemoveFreeNotification(Self);
        if not (csDestroying in Target.ComponentState) then Undo();
      end;
    end;
  FreeAndNil(FRestore);
  inherited;
end;

procedure TNTizginAppearance.Surface(Parent, Before: TControl; Embedded: Boolean);
begin
  var Layer := TnbGlassPanel.CreatePanel(Self,FScene);
  Layer.Embedded := Embedded;
  Layer.Align := TAlignLayout.Contents;
  Layer.Parent := Parent;
  if Assigned(Before) then Layer.Index := Before.Index
  else Layer.SendToBack;
end;

procedure TNTizginAppearance.HeaderGap(Header: TControl);
begin
  var Strip := TGlassBackdrop.Create(Self);
  Strip.Source := FScene;
  Strip.HitTest := False;
  Strip.SetBounds(0,Header.Position.Y+Header.Height,8,8);
  Strip.Align := TAlignLayout.Top;
  Strip.Parent := Header.Parent;
end;

procedure TNTizginAppearance.TintPath(Glyph: TPath);
begin
  var Color := Glyph.Stroke.Color;
  Remember(Glyph,procedure begin Glyph.Stroke.Color := Color end);
  Glyph.Stroke.Color := FText;
end;

procedure TNTizginAppearance.Heading(Title: TLabel; Branded: Boolean);
begin
  var Settings := Title.StyledSettings;
  var Color := Title.TextSettings.FontColor;
  var OldStyle := Title.TextSettings.Font.Style;
  var OldSize := Title.TextSettings.Font.Size;
  var Left := Title.Margins.Left;
  Remember(Title,
    procedure
    begin
      Title.Margins.Left := Left;
      Title.TextSettings.FontColor := Color;
      Title.TextSettings.Font.Style := OldStyle;
      Title.TextSettings.Font.Size := OldSize;
      Title.StyledSettings := Settings;
    end);
  Title.StyledSettings := Settings - [TStyledSetting.FontColor,TStyledSetting.Style,TStyledSetting.Size];
  Title.TextSettings.FontColor := FText;
  Title.TextSettings.Font.Style := [TFontStyle.fsBold];
  if not Branded then
  begin
    Title.TextSettings.Font.Size := 14;
    Exit;
  end;
  Title.Margins.Left := 52;
  for var I := 0 to Title.ControlsCount - 1 do
    if Title.Controls[I] is TnbVectorIcon then
      TnbVectorIcon(Title.Controls[I]).IconColor := FPalette.Accent;
end;

procedure TNTizginAppearance.NavStateChanged(Sender: TObject);
begin
  // The plain Glass style has no FMX state animations to invalidate the face.
  TButton(Sender).Repaint;
end;

procedure TNTizginAppearance.PaintNav(Sender: TObject; Canvas: TCanvas; const ARect: TRectF);
begin
  var Button := TButton(Sender);
  var Active := FServices.Visible and (Button.Action is TAction) and TAction(Button.Action).Checked;
  if not (Active or Button.IsMouseOver or Button.IsPressed or Button.IsFocused) then Exit;
  Canvas.Fill.Kind := TBrushKind.Solid;
  if Active or Button.IsPressed then Canvas.Fill.Color := FPalette.Selected
  else Canvas.Fill.Color := FPalette.Hover;
  if Active or Button.IsPressed or Button.IsMouseOver then
    Canvas.FillRect(ARect,15,15,AllCorners,Button.AbsoluteOpacity);
  if Active or Button.IsFocused then
  begin
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Thickness := 1;
    Canvas.Stroke.Color := FText;
    Canvas.DrawRect(RectF(0.5,0.5,Button.Width-0.5,Button.Height-0.5),
      15,15,AllCorners,Button.AbsoluteOpacity*0.36);
  end;
end;

procedure TNTizginAppearance.NavItem(Button: TButton; const Lookup: string);
begin
  var OldStyle := Button.StyleLookup;
  var OldSide := Button.Align;
  var OldMargins := Button.Margins.Rect;
  var OldPainting := Button.OnPainting;
  var OldMouseEnter := Button.OnMouseEnter;
  var OldMouseLeave := Button.OnMouseLeave;
  var OldEnter := Button.OnEnter;
  var OldExit := Button.OnExit;
  var OldSettings := Button.StyledSettings;
  var OldColor := Button.TextSettings.FontColor;
  var OldAlign := Button.TextSettings.HorzAlign;
  var OldSize := Button.TextSettings.Font.Size;
  var OldFont := Button.TextSettings.Font.Style;
  var OldIcon := TAlphaColors.Null;
  if Button is TnbVectorButton then OldIcon := TnbVectorButton(Button).IconColor;
  Remember(Button,
    procedure
    begin
      Button.OnPainting := OldPainting;
      Button.OnMouseEnter := OldMouseEnter;
      Button.OnMouseLeave := OldMouseLeave;
      Button.OnEnter := OldEnter;
      Button.OnExit := OldExit;
      Button.Align := OldSide;
      Button.Margins.Rect := OldMargins;
      Button.StyleLookup := OldStyle;
      Button.TextSettings.HorzAlign := OldAlign;
      Button.TextSettings.FontColor := OldColor;
      Button.TextSettings.Font.Size := OldSize;
      Button.TextSettings.Font.Style := OldFont;
      Button.StyledSettings := OldSettings;
      if Button is TnbVectorButton then TnbVectorButton(Button).IconColor := OldIcon;
    end);
  Button.StyleLookup := Lookup;
  Button.ApplyStyleLookup;
  Button.OnPainting := PaintNav;
  if not Assigned(OldMouseEnter) then Button.OnMouseEnter := NavStateChanged;
  if not Assigned(OldMouseLeave) then Button.OnMouseLeave := NavStateChanged;
  if not Assigned(OldEnter) then Button.OnEnter := NavStateChanged;
  if not Assigned(OldExit) then Button.OnExit := NavStateChanged;
  Button.StyledSettings := OldSettings - [TStyledSetting.FontColor,TStyledSetting.Size,
    TStyledSetting.Style,TStyledSetting.Other];
  Button.TextSettings.FontColor := FText;
  Button.TextSettings.Font.Size := 14;
  Button.TextSettings.Font.Style := [TFontStyle.fsBold];
  if OldSide=TAlignLayout.Left then
  begin
    Button.Align := TAlignLayout.Right;
    Button.Margins.Rect := RectF(0,8,8,8);
    Button.TextSettings.HorzAlign := TTextAlign.Center;
  end
  else Button.TextSettings.HorzAlign := TTextAlign.Leading;
  if Button is TnbVectorButton then TnbVectorButton(Button).IconColor := FText
  else
    for var I := 0 to Button.ComponentCount-1 do
      if Button.Components[I] is TPath then TintPath(TPath(Button.Components[I]));
end;

procedure TNTizginAppearance.Navigation(Header, Items, Services: TControl; Styles: TFmxObject);
const
  Lookup = 'ntglassnavigation';
  Toggle = 'ntglasstoggle';

  procedure ButtonStyle(const Name: string; Offset: Single);
  begin
    if Styles.FindStyleResource(Name,False)<>nil then Exit;
    // The style tree owns its templates across mode changes.
    var Face := TLayout.Create(nil);
    Face.StyleName := Name;
    Face.HitTest := False;
    var LabelText := TText.Create(Face);
    LabelText.StyleName := 'text';
    LabelText.HitTest := False;
    LabelText.Align := TAlignLayout.Client;
    LabelText.Margins.Left := Offset;
    LabelText.TextSettings.WordWrap := False;
    LabelText.Parent := Face;
    Face.Parent := Styles;
  end;

begin
  FServices := Services;
  if Styles=nil then Exit;
  // Retain the original action buttons and their vector icons in both modes.
  ButtonStyle(Lookup,44);
  ButtonStyle(Toggle,0);
  for var I := 0 to Header.ControlsCount-1 do
    if Header.Controls[I] is TLabel then Heading(TLabel(Header.Controls[I]),True)
    else if Header.Controls[I] is TButton then NavItem(TButton(Header.Controls[I]),Toggle);
  for var I := 0 to Items.ControlsCount-1 do
    if Items.Controls[I] is TButton then NavItem(TButton(Items.Controls[I]),Lookup);
end;

procedure TNTizginAppearance.WindowBar(Host: TnbDockingPaneHost; Background, Center: TControl);
begin
  var BG := Host.BackgroundColor;
  var Divider := Host.SplitterColor;
  var TabBar := Host.TabBarColor;
  var TabText := Host.TabTextColor;
  var Inactive := Host.TabInactiveColor;
  Remember(Host,
    procedure
    begin
      Host.SplitterColor := Divider;
      Host.BackgroundColor := BG;
      Host.TabBarColor := TabBar;
      Host.TabTextColor := TabText;
      Host.TabInactiveColor := Inactive;
    end);
  // A single Contents layer spans the navigation gap and AppKit safe area.
  // Client-aligned pages respect padding, the backdrop covers it too.
  var OldLeft := Center.Padding.Left;
  Remember(Center,procedure begin Center.Padding.Left := OldLeft end);
  Center.Padding.Left := OldLeft + 8;
  HostBackdrop(Host,Center);
  Surface(Background);
  HeaderGap(Background.ParentControl);
  Host.TabBarColor := 0;
  Host.TabTextColor := FText;
  Host.TabInactiveColor := (Inactive and $FFFFFF) or $77000000;
end;

procedure TNTizginAppearance.DecoratePane(Pane: TnbDockingPaneContent);
var
  Bar: TControl;
begin
  Bar := Pane.HeaderContent;
  if Bar = nil then Bar := Pane.Header;
  for var I := 0 to Bar.ControlsCount-1 do
    if (Bar.Controls[I] is TLabel) and (Bar.Controls[I].Owner=Pane) then
      Heading(TLabel(Bar.Controls[I]),False);
  var OldPadding := Bar.Padding.Rect;
  var OldFill := Pane.Fill.Color;
  var OldHeader := Pane.HeaderBgColor;
  var OldText := Pane.HeaderTextColor;
  var OldX := Pane.XRadius;
  var OldY := Pane.YRadius;
  Remember(Pane,
    procedure
    begin
      Bar.Padding.Rect := OldPadding;
      Pane.HeaderBgColor := OldHeader;
      Pane.HeaderTextColor := OldText;
      Pane.Fill.Color := OldFill;
      Pane.XRadius := OldX;
      Pane.YRadius := OldY;
    end);
  // Inset each action strip once, keeping the button slots and hit areas.
  var Insets := OldPadding;
  for var I := 0 to Pane.HeaderActions.Count-1 do
    case Pane.HeaderActions[I].Side of
      hasLeft: Insets.Left := OldPadding.Left + GlassActionInset;
      hasRight: Insets.Right := OldPadding.Right + GlassActionInset;
    end;
  Bar.Padding.Rect := Insets;
  // Docking derives hover and checked fills from the header and glyph.
  // Keep the glyph hue at zero alpha so hover stays translucent.
  Pane.HeaderBgColor := FText and $00FFFFFF;
  Pane.HeaderTextColor := FText;
  Pane.Fill.Color := 0;
  Pane.XRadius := 18;
  Pane.YRadius := 18;
  Surface(Pane);
end;

procedure TNTizginAppearance.ListView(List: TUniListView);
begin
  var BG := List.BackgroundColor;
  var Card := List.CardColor;
  var ParentCard := List.CardTreeParentBackgroundColor;
  var PathText := List.CardTreeBreadcrumbTextColor;
  var PathHot := List.CardTreeBreadcrumbHotColor;
  var NavIcon := List.CardTreeNavigationIconColor;
  var Row := List.ListRowColor;
  var Alt := List.AlternateRowColor;
  var Head := List.HeaderColor;
  var Text := List.TextColor;
  var Secondary := List.SecondaryTextColor;
  var Hot := List.CardHotColor;
  var Selected := List.CardSelectedColor;
  var Grid := List.GridColor;
  var Accent := List.AccentColor;
  Remember(List,
    procedure
    begin
      List.BackgroundColor := BG;
      List.CardColor := Card;
      List.CardTreeParentBackgroundColor := ParentCard;
      List.CardTreeBreadcrumbTextColor := PathText;
      List.CardTreeBreadcrumbHotColor := PathHot;
      List.CardTreeNavigationIconColor := NavIcon;
      List.ListRowColor := Row;
      List.AlternateRowColor := Alt;
      List.HeaderColor := Head;
      List.TextColor := Text;
      List.SecondaryTextColor := Secondary;
      List.CardHotColor := Hot;
      List.CardSelectedColor := Selected;
      List.GridColor := Grid;
      List.AccentColor := Accent;
      List.Repaint;
    end);
  List.BackgroundColor := 0;
  // Shell styles may have no matching list YAML. Use a single pair of
  // foreground and surface colors, leaving field and row rules intact.
  List.TextColor := FText;
  List.SecondaryTextColor := FSecondary;
  List.CardColor := FPalette.Card;
  List.CardTreeParentBackgroundColor := List.CardColor;
  List.CardTreeBreadcrumbTextColor := FSecondary;
  List.CardTreeBreadcrumbHotColor := FText;
  List.CardTreeNavigationIconColor := FText;
  if FPalette.Dark then List.ListRowColor := $18000000
  else List.ListRowColor := FPalette.Card;
  List.CardHotColor := FPalette.Hover;
  List.CardSelectedColor := FPalette.Selected;
  List.AlternateRowColor := (FPalette.Card and $FFFFFF) or $08000000;
  List.HeaderColor := (FPalette.Surface and $FFFFFF) or $B8000000;
  List.GridColor := FPalette.Grid;
  List.AccentColor := FText;
  List.Repaint;
end;

procedure TNTizginAppearance.Servers(Host: TnbDockingPaneHost;
  Groups, Body, Editor: TnbDockingPaneContent; GroupList, ServersList: TUniListView);
begin
  Docked(Host,[Groups,Body,Editor]);
  ListView(GroupList);
  ListView(ServersList);
end;

procedure TNTizginAppearance.Lists(Owner: TComponent);
begin
  if Owner=nil then Exit;
  for var I := 0 to Owner.ComponentCount-1 do
    if (Owner.Components[I] is TUniListView) and not FRestore.ContainsKey(Owner.Components[I]) then
      ListView(TUniListView(Owner.Components[I]));
end;

procedure TNTizginAppearance.Document(Pane: TnbDockingPaneContent);
begin
  if (Pane<>nil) and not FRestore.ContainsKey(Pane) then DecoratePane(Pane);
end;

procedure TNTizginAppearance.HostBackdrop(Host: TnbDockingPaneHost; Container: TControl);
begin
  var Back := TGlassBackdrop.Create(Self);
  Back.Source := FScene;
  Back.HitTest := False;
  Back.Align := TAlignLayout.Contents;
  Back.Parent := Container;
  Back.SendToBack;
  // BackgroundColor rebuilds the splitters using the current SplitterColor.
  Host.SplitterColor := 0;
  Host.BackgroundColor := 0;
end;

procedure TNTizginAppearance.Docked(Host: TnbDockingPaneHost;
  const Panes: array of TnbDockingPaneContent);
begin
  var BG := Host.BackgroundColor;
  var Divider := Host.SplitterColor;
  Remember(Host,
    procedure
    begin
      Host.SplitterColor := Divider;
      Host.BackgroundColor := BG;
      Host.Repaint;
    end);
  HostBackdrop(Host,Host);
  for var Pane in Panes do Document(Pane);
end;

end.
