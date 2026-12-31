unit NTizgin.Settings.AppearancePane;

interface

uses
  System.Classes, FMX.Types, FMX.Controls, FMX.Forms, FMX.Layouts, FMX.StdCtrls,
  FMX.ListBox, FMX.Controls.Presentation,
  NTizgin.Theme.Manager;

type
  TNTizginAppearancePane = class(TFrame)
    RootLayout: TLayout;
    ContentLayout: TLayout;
    TitleLabel: TLabel;
    DescriptionLabel: TLabel;
    ThemeLabel: TLabel;
    ThemeCombo: TComboBox;
    StatusLabel: TLabel;
    procedure ThemeComboChange(Sender: TObject);
  private
    FThemeManager: TNTizginAppThemeManager;
    FUpdating: Boolean;
    procedure PopulateThemes;
  public
    destructor Destroy; override;
    procedure Initialize(AThemeManager: TNTizginAppThemeManager);
  end;

implementation

{$R *.fmx}

uses
  System.SysUtils;

destructor TNTizginAppearancePane.Destroy;
begin
  ThemeCombo.OnChange := nil;
  FThemeManager := nil;
  inherited;
end;

procedure TNTizginAppearancePane.Initialize(
  AThemeManager: TNTizginAppThemeManager);
begin
  if AThemeManager = nil then
    raise EArgumentNilException.Create('AThemeManager');
  FThemeManager := AThemeManager;
  PopulateThemes;
end;

procedure TNTizginAppearancePane.PopulateThemes;
var
  Theme: TNTizginAppThemeInfo;
begin
  FUpdating := True;
  ThemeCombo.Items.BeginUpdate;
  try
    ThemeCombo.Items.Clear;
    for Theme in FThemeManager.Themes do
      ThemeCombo.Items.Add(Theme.DisplayName);
    ThemeCombo.ItemIndex := FThemeManager.IndexOf(
      FThemeManager.SelectedFileName);
  finally
    ThemeCombo.Items.EndUpdate;
    FUpdating := False;
  end;
  StatusLabel.Text := 'Изменения применяются сразу';
end;

procedure TNTizginAppearancePane.ThemeComboChange(Sender: TObject);
var
  Index: Integer;
begin
  if FUpdating or (FThemeManager = nil) then
    Exit;
  Index := ThemeCombo.ItemIndex;
  if (Index < 0) or (Index > High(FThemeManager.Themes)) then
    Exit;
  FUpdating := True;
  try
    if FThemeManager.Apply(FThemeManager.Themes[Index].FileName) then
    begin
      ThemeCombo.ItemIndex := FThemeManager.IndexOf(FThemeManager.SelectedFileName);
      StatusLabel.Text := 'Применена тема ' + ThemeCombo.Items[ThemeCombo.ItemIndex];
    end
    else
    begin
      if FThemeManager.SelectedFileName = '' then
        ThemeCombo.ItemIndex := -1
      else
        ThemeCombo.ItemIndex := FThemeManager.IndexOf(FThemeManager.SelectedFileName);
      StatusLabel.Text := 'Не удалось загрузить тему';
    end;
  finally
    FUpdating := False;
  end;
end;

end.
