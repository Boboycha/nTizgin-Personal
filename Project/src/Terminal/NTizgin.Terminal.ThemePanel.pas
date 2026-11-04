unit NTizgin.Terminal.ThemePanel;

interface

uses
  System.Classes, System.UITypes,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Layouts, FMX.StdCtrls, FMX.Objects,
  FMX.ListBox, NTizgin.Servers.Model, FMX.Controls.Presentation;

type
  TTerminalThemeSelectedEvent = procedure(Sender: TObject;
    const AThemeFile: string) of object;
  TTerminalFontChangedEvent = procedure(Sender: TObject;
    const AFontFamily: string; AFontSize: Single;
    AFontStyle: TTerminalFontStyle) of object;

  TNTizginTerminalThemePanel = class(TFrame)
    BackgroundRect: TRectangle;
    HeaderLayout: TLayout;
    HeaderRect: TRectangle;
    TitleLabel: TLabel;
    CloseButton: TButton;
    FontLayout: TLayout;
    FontLabel: TLabel;
    FontFamilyCombo: TComboBox;
    FontRowLayout: TLayout;
    StyleLayout: TLayout;
    StyleLabel: TLabel;
    FontStyleCombo: TComboBox;
    SizeLayout: TLayout;
    SizeLabel: TLabel;
    FontSizeCombo: TComboBox;
    DividerRect: TRectangle;
    ThemeScrollBox: TVertScrollBox;
    ThemeContentLayout: TLayout;
    procedure CloseButtonClick(Sender: TObject);
    procedure FontComboChange(Sender: TObject);
  private
    FThemeFiles: TArray<string>;
    FSelectedIndex: Integer;
    FUpdating: Boolean;
    FOnThemeSelected: TTerminalThemeSelectedEvent;
    FOnFontChanged: TTerminalFontChangedEvent;
    FOnPanelClose: TNotifyEvent;
    procedure LoadThemeCards;
    procedure AddThemeCard(const AName, AFileName: string;
      ABackground, AForeground: TAlphaColor;
      const AAnsi: array of TAlphaColor);
    procedure HandleThemeCardClick(Sender: TObject);
    procedure SelectTheme(const AThemeFile: string);
    procedure UpdateSelection;
    procedure ApplyPanelColors(ABackground, AForeground: TAlphaColor);
  public
    constructor Create(AOwner: TComponent); override;
    procedure ShowForServer(const AServer: TLocalServer);

    property OnThemeSelected: TTerminalThemeSelectedEvent
      read FOnThemeSelected write FOnThemeSelected;
    property OnFontChanged: TTerminalFontChangedEvent
      read FOnFontChanged write FOnFontChanged;
    property OnPanelClose: TNotifyEvent read FOnPanelClose write FOnPanelClose;
  end;

implementation

{$R *.fmx}

uses
  System.SysUtils, System.IOUtils, System.Types,
  Terminal.Theme, GoghThemeLoader, NTizgin.Terminal.ThemePaths,
  NTizgin.Platform.Fonts;

const
  DEFAULT_BACKGROUND = TAlphaColor($FF000000);
  DEFAULT_FOREGROUND = TAlphaColor($FFE5E5E5);

constructor TNTizginTerminalThemePanel.Create(AOwner: TComponent);
const
  Sizes: array[0..7] of Integer = (10, 11, 12, 13, 14, 15, 16, 18);
var
  FontSize: Integer;

begin
  inherited;
  Visible := False;
  GetMonospaceFontFamilies(FontFamilyCombo.Items);
  FontStyleCombo.Items.Add('Обычный');
  FontStyleCombo.Items.Add('Полужирный');
  FontStyleCombo.Items.Add('Курсив');
  FontStyleCombo.Items.Add('Полужирный курсив');
  for FontSize in Sizes do
    FontSizeCombo.Items.Add(FontSize.ToString);
  LoadThemeCards;
end;

procedure TNTizginTerminalThemePanel.AddThemeCard(const AName, AFileName: string;
  ABackground, AForeground: TAlphaColor;
  const AAnsi: array of TAlphaColor);
var
  Card, Border, Bar: TRectangle;
  LabelControl: TLabel;
  I, Index: Integer;
begin
  Index := Length(FThemeFiles);
  SetLength(FThemeFiles, Index + 1);
  FThemeFiles[Index] := AFileName;

  Card := TRectangle.Create(ThemeContentLayout);
  Card.Parent := ThemeContentLayout;
  Card.Align := TAlignLayout.Top;
  Card.Height := 72;
  Card.Margins.Rect := RectF(8, 6, 8, 0);
  Card.Fill.Color := ABackground;
  Card.Stroke.Kind := TBrushKind.None;
  Card.Tag := Index;
  Card.OnClick := HandleThemeCardClick;

  LabelControl := TLabel.Create(Card);
  LabelControl.Parent := Card;
  LabelControl.Align := TAlignLayout.Bottom;
  LabelControl.Height := 26;
  LabelControl.Margins.Left := 10;
  LabelControl.StyledSettings := [];
  LabelControl.Text := AName;
  LabelControl.TextSettings.FontColor := AForeground;
  LabelControl.HitTest := False;

  for I := 0 to 5 do
  begin
    Bar := TRectangle.Create(Card);
    Bar.Parent := Card;
    Bar.Position.X := 10 + I * 35;
    Bar.Position.Y := 14;
    Bar.Width := 27;
    Bar.Height := 7;
    if I <= High(AAnsi) then
      Bar.Fill.Color := AAnsi[I]
    else
      Bar.Fill.Color := AForeground;
    Bar.Stroke.Kind := TBrushKind.None;
    Bar.HitTest := False;
  end;

  Border := TRectangle.Create(Card);
  Border.Parent := Card;
  Border.Align := TAlignLayout.Contents;
  Border.Fill.Kind := TBrushKind.None;
  Border.Stroke.Color := AForeground;
  Border.Stroke.Thickness := 1;
  Border.StyleName := 'selection';
  Border.HitTest := False;

  ThemeContentLayout.Height := ThemeContentLayout.Height + 78;
end;

procedure TNTizginTerminalThemePanel.ApplyPanelColors(ABackground,
  AForeground: TAlphaColor);
begin
  BackgroundRect.Fill.Color := ABackground;
  HeaderRect.Fill.Color := ABackground;
  DividerRect.Fill.Color := AForeground and $30FFFFFF;
  TitleLabel.TextSettings.FontColor := AForeground;
  FontLabel.TextSettings.FontColor := AForeground;
  StyleLabel.TextSettings.FontColor := AForeground;
  SizeLabel.TextSettings.FontColor := AForeground;
end;

procedure TNTizginTerminalThemePanel.CloseButtonClick(Sender: TObject);
begin
  Visible := False;
  GetMonospaceFontFamilies(FontFamilyCombo.Items);
  if Assigned(FOnPanelClose) then
    FOnPanelClose(Self);
end;

procedure TNTizginTerminalThemePanel.FontComboChange(Sender: TObject);
var
  Family: string;
  Size: Single;
  Style: TTerminalFontStyle;
begin
  if FUpdating then
    Exit;
  Family := FontFamilyCombo.Text;
  Size := StrToFloatDef(FontSizeCombo.Text, 13);
  if FontStyleCombo.ItemIndex < 0 then
    Style := tfsRegular
  else
    Style := TTerminalFontStyle(FontStyleCombo.ItemIndex);
  if Assigned(FOnFontChanged) then
    FOnFontChanged(Self, Family, Size, Style);
end;

procedure TNTizginTerminalThemePanel.HandleThemeCardClick(Sender: TObject);
begin
  if not (Sender is TControl) then
    Exit;
  FSelectedIndex := TControl(Sender).Tag;
  UpdateSelection;
  if not FUpdating and Assigned(FOnThemeSelected) then
    FOnThemeSelected(Self, FThemeFiles[FSelectedIndex]);
end;

procedure TNTizginTerminalThemePanel.LoadThemeCards;
var
  Themes: TGoghThemeInfoArray;
  Theme: TTerminalTheme;
  Info: TGoghThemeInfo;
  Colors: array[0..5] of TAlphaColor;
  I: Integer;
begin
  FThemeFiles := nil;
  ThemeContentLayout.DeleteChildren;
  ThemeContentLayout.Height := 0;
  for I := 0 to High(Colors) do
    Colors[I] := DEFAULT_FOREGROUND;
  AddThemeCard('По умолчанию', '', DEFAULT_BACKGROUND, DEFAULT_FOREGROUND,
    Colors);

  if NTizginTerminalThemesDir = '' then
    Exit;
  Themes := TGoghThemeLoader.EnumThemes(NTizginTerminalThemesDir);
  Theme := TTerminalTheme.Create;
  try
    for Info in Themes do
      if TGoghThemeLoader.LoadIntoTheme(Info.FileName, Theme) then
      begin
        for I := 0 to High(Colors) do
          Colors[I] := Theme.AnsiColors[I];
        AddThemeCard(Info.Name, TPath.GetFileName(Info.FileName),
          Theme.DefaultBG, Theme.DefaultFG, Colors);
      end;
  finally
    Theme.Free;
  end;
end;

procedure TNTizginTerminalThemePanel.SelectTheme(const AThemeFile: string);
var
  I: Integer;
  ThemeFile: string;
begin
  ThemeFile := Trim(AThemeFile);
  if ThemeFile = '' then
    ThemeFile := NTIZGIN_DEFAULT_TERMINAL_THEME;
  FSelectedIndex := 0;
  for I := 1 to High(FThemeFiles) do
    if SameText(FThemeFiles[I], TPath.GetFileName(ThemeFile)) then
    begin
      FSelectedIndex := I;
      Break;
    end;
  UpdateSelection;
end;

procedure TNTizginTerminalThemePanel.ShowForServer(const AServer: TLocalServer);
var
  Theme: TTerminalTheme;
  ThemePath, ErrorMessage, FontFamily: string;
begin
  FUpdating := True;
  try
    SelectTheme(AServer.ThemeFile);
    FontFamily := ResolveMonospaceFontFamily(AServer.FontFamily);
    FontFamilyCombo.ItemIndex := FontFamilyCombo.Items.IndexOf(FontFamily);
    if (FontFamilyCombo.ItemIndex < 0) and
      (FontFamilyCombo.Items.Count > 0) then
      FontFamilyCombo.ItemIndex := 0;
    FontSizeCombo.ItemIndex := FontSizeCombo.Items.IndexOf(
      Round(AServer.FontSize).ToString);
    if FontSizeCombo.ItemIndex < 0 then
      FontSizeCombo.ItemIndex := 3;
    FontStyleCombo.ItemIndex := Ord(AServer.FontStyle);

    Theme := TTerminalTheme.Create;
    try
      ThemePath := NTizginResolveTerminalTheme(AServer.ThemeFile);
      if (ThemePath <> '') and
        TGoghThemeLoader.LoadIntoTheme(ThemePath, Theme, ErrorMessage) then
        ApplyPanelColors(Theme.DefaultBG, Theme.DefaultFG)
      else
        ApplyPanelColors(DEFAULT_BACKGROUND, DEFAULT_FOREGROUND);
    finally
      Theme.Free;
    end;
  finally
    FUpdating := False;
  end;
  Visible := True;
  BringToFront;
end;

procedure TNTizginTerminalThemePanel.UpdateSelection;
var
  I, J: Integer;
  Card: TControl;
begin
  for I := 0 to ThemeContentLayout.ChildrenCount - 1 do
    if ThemeContentLayout.Children[I] is TControl then
    begin
      Card := TControl(ThemeContentLayout.Children[I]);
      for J := 0 to Card.ChildrenCount - 1 do
        if (Card.Children[J] is TRectangle) and
          SameText(Card.Children[J].StyleName, 'selection') then
          if Card.Tag = FSelectedIndex then
            TRectangle(Card.Children[J]).Stroke.Thickness := 3
          else
            TRectangle(Card.Children[J]).Stroke.Thickness := 1;
    end;
end;

end.
