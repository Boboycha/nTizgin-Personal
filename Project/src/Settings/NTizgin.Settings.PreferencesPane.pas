unit NTizgin.Settings.PreferencesPane;

interface

uses
  System.Classes, System.SysUtils, System.Types, System.UITypes,
  FMX.Forms, FMX.Types, FMX.Controls, FMX.Layouts, FMX.StdCtrls,
  FMX.ActnList, NTizgin.App.Language, FMX.ListBox,
  NTizgin.App.Settings, NTizgin.Theme.Manager, NTizgin.UI.Shortcuts,
  NTizgin.Settings.ShortcutsPane;

type
  TNTizginPreferencesPane = class(TFrame)
    SettingsPane: TLayout;
    ContentLayout: TLayout;
    TitleLabel: TLabel;
    DescriptionLabel: TLabel;
    ThemeLabel: TLabel;
    ThemeCombo: TComboBox;
    StatusLabel: TLabel;
    UIScaleLabel: TLabel;
    UIScaleValueLabel: TLabel;
    UIScaleTrackBar: TTrackBar;
    LanguageRow: TLayout;
    LanguageLabel: TLabel;
    LanguageCombo: TComboBox;
    AppearanceRow: TLayout;
    AppearanceLabel: TLabel;
    AppearanceCombo: TComboBox;
    procedure AppearanceComboChange(Sender: TObject);
    procedure LanguageComboChange(Sender: TObject);
    procedure ThemeComboChange(Sender: TObject);
    procedure UIScaleTrackBarChange(Sender: TObject);
  private
    FAppearanceUpdating: Boolean;
    FShortcutSettingsPane: TNTizginShortcutSettingsPane;
    FUserSettings: TNTizginUserSettings;
    FThemeManager: TNTizginAppThemeManager;
    procedure PopulateAppearanceThemes;
  public
    OnScale: procedure(AScale: Single) of object;
    OnAppearance: procedure of object;
    OnLanguage: procedure of object;
    procedure InitializeAppearancePane(ASettings: TNTizginUserSettings;
      ATheme: TNTizginAppThemeManager; ARegistry: TNTizginShortcutRegistry);
    procedure Stop;
    property ShortcutSettingsPane: TNTizginShortcutSettingsPane read FShortcutSettingsPane;
    procedure PopulateAppearanceModes;
    procedure ApplyLanguage;
  end;

implementation

{$R *.fmx}

uses
  NTizgin.UI.Preferences, NTizgin.UI.Appearance;

procedure TNTizginPreferencesPane.ApplyLanguage;
begin
  if Assigned(TitleLabel) and IsUiText(TitleLabel.Text, 'Внешний вид') then
    TitleLabel.Text := UiText('Внешний вид');
  if Assigned(DescriptionLabel) and IsUiText(DescriptionLabel.Text, 'Оформление оболочки nTizgin') then
    DescriptionLabel.Text := UiText('Оформление оболочки nTizgin');
  if Assigned(ThemeLabel) and IsUiText(ThemeLabel.Text, 'Тема приложения') then
    ThemeLabel.Text := UiText('Тема приложения');
  if Assigned(StatusLabel) and IsUiText(StatusLabel.Text, 'Изменения применяются сразу') then
    StatusLabel.Text := UiText('Изменения применяются сразу');
  if Assigned(UIScaleLabel) and IsUiText(UIScaleLabel.Text, 'Масштаб интерфейса') then
    UIScaleLabel.Text := UiText('Масштаб интерфейса');
  if Assigned(FUserSettings) then PopulateAppearanceModes;
  LanguageLabel.Text := UiText('Язык интерфейса');
  if Assigned(FShortcutSettingsPane) then FShortcutSettingsPane.ApplyLanguage;
end;

procedure TNTizginPreferencesPane.PopulateAppearanceModes;
begin
  var WasUpdating := FAppearanceUpdating;
  FAppearanceUpdating := True;
  try
    FillAppearanceModes(AppearanceLabel, AppearanceCombo, FUserSettings.AppearanceMode);
  finally
    FAppearanceUpdating := WasUpdating;
  end;
end;

procedure TNTizginPreferencesPane.AppearanceComboChange(Sender: TObject);
begin
  if FAppearanceUpdating or (FUserSettings = nil) or
    (AppearanceCombo.ItemIndex < 0) or
    (AppearanceCombo.ItemIndex > Ord(High(TNTizginAppearanceMode))) then Exit;
  var Previous := FUserSettings.AppearanceMode;
  if Ord(Previous) = AppearanceCombo.ItemIndex then Exit;
  FUserSettings.AppearanceMode := TNTizginAppearanceMode(AppearanceCombo.ItemIndex);
  try
    OnAppearance;
    FUserSettings.Save;
  except
    FUserSettings.AppearanceMode := Previous;
    PopulateAppearanceModes;
    OnAppearance;
    raise;
  end;
end;

procedure TNTizginPreferencesPane.LanguageComboChange(Sender: TObject);
var
  Previous: TUILanguage;
begin
  if FAppearanceUpdating or (FUserSettings = nil) or
     (LanguageCombo.ItemIndex < 0) or (LanguageCombo.ItemIndex > Ord(High(TUILanguage))) then Exit;
  Previous := FUserSettings.UILanguage;
  if Ord(Previous) = LanguageCombo.ItemIndex then Exit;
  FUserSettings.UILanguage := TUILanguage(LanguageCombo.ItemIndex);
  try
    FUserSettings.Save;
  except
    FUserSettings.UILanguage := Previous;
    LanguageCombo.ItemIndex := Ord(Previous);
    raise;
  end;
  SetUILanguage(FUserSettings.UILanguage);
  StatusLabel.Text := UiText('Изменения применяются сразу');
  OnLanguage;
end;

procedure TNTizginPreferencesPane.InitializeAppearancePane(ASettings: TNTizginUserSettings;
      ATheme: TNTizginAppThemeManager; ARegistry: TNTizginShortcutRegistry);
begin
  FUserSettings := ASettings;
  FThemeManager := ATheme;
  if FShortcutSettingsPane = nil then
  begin
    FShortcutSettingsPane := TNTizginShortcutSettingsPane.Create(Self);
    FShortcutSettingsPane.Parent := SettingsPane;
    FShortcutSettingsPane.Align := TAlignLayout.Client;
    FShortcutSettingsPane.Initialize(ARegistry);
    FShortcutSettingsPane.LoadThemeFromFile(
      FThemeManager.SelectedUniThemeFile);
  end;
  PopulateAppearanceThemes;
  FAppearanceUpdating := True;
  try
    FillLanguages(LanguageCombo, FUserSettings.UILanguage);
    UIScaleTrackBar.Value := FUserSettings.UIScale * 100;
    OnScale(FUserSettings.UIScale);
    UIScaleValueLabel.Text := Format('%.0f%%', [UIScaleTrackBar.Value]);
  finally
    FAppearanceUpdating := False;
  end;
end;

procedure TNTizginPreferencesPane.PopulateAppearanceThemes;
begin
  var WasUpdating := FAppearanceUpdating;
  FAppearanceUpdating := True;
  try
    FillThemes(ThemeCombo, FThemeManager);
  finally
    FAppearanceUpdating := WasUpdating;
  end;
  StatusLabel.Text := UiText('Изменения применяются сразу');
end;

procedure TNTizginPreferencesPane.ThemeComboChange(Sender: TObject);
begin
  if FAppearanceUpdating or (FThemeManager = nil) then Exit;
  FAppearanceUpdating := True;
  try
    var MessageText := ApplySelectedTheme(ThemeCombo, FThemeManager);
    if MessageText <> '' then StatusLabel.Text := MessageText;
  finally
    FAppearanceUpdating := False;
  end;
end;

procedure TNTizginPreferencesPane.UIScaleTrackBarChange(Sender: TObject);
var
  ScaleValue: Single;
begin
  if FAppearanceUpdating or (FUserSettings = nil) then Exit;
  ScaleValue := UIScaleTrackBar.Value / 100;
  OnScale(ScaleValue);
  UIScaleValueLabel.Text := Format('%.0f%%', [UIScaleTrackBar.Value]);
  FUserSettings.UIScale := ScaleValue;
  FUserSettings.Save;
end;

procedure TNTizginPreferencesPane.Stop;
begin
  FAppearanceUpdating := True;
  AppearanceCombo.OnChange := nil;
  LanguageCombo.OnChange := nil;
  ThemeCombo.OnChange := nil;
  UIScaleTrackBar.OnChange := nil;
end;

end.
