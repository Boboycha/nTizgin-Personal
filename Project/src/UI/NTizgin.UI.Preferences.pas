unit NTizgin.UI.Preferences;

interface

uses FMX.StdCtrls, FMX.ListBox, NTizgin.App.Settings, NTizgin.App.Language,
  NTizgin.Theme.Manager;

procedure FillAppearanceModes(LabelControl: TLabel; Combo: TComboBox;
  Mode: TNTizginAppearanceMode);
procedure FillThemes(Combo: TComboBox; Manager: TNTizginAppThemeManager);
function ApplySelectedTheme(Combo: TComboBox; Manager: TNTizginAppThemeManager): string;
procedure FillLanguages(Combo: TComboBox; Language: TUILanguage);

implementation

procedure FillAppearanceModes(LabelControl: TLabel; Combo: TComboBox;
  Mode: TNTizginAppearanceMode);
begin
  Combo.Items.BeginUpdate;
  try
    LabelControl.Text := UiText('Режим оформления');
    Combo.Items.Clear;
    Combo.Items.Add(UiText('Классический'));
    Combo.Items.Add(UiText('Glass · Цвет темы'));
    Combo.Items.Add(UiText('Glass · Янтарь'));
    Combo.Items.Add(UiText('Glass · Аврора'));
    Combo.Items.Add(UiText('Glass · Орхидея'));
    Combo.ItemIndex := Ord(Mode);
  finally
    Combo.Items.EndUpdate;
  end;
end;

procedure FillThemes(Combo: TComboBox; Manager: TNTizginAppThemeManager);
var
  Theme: TNTizginAppThemeInfo;
begin
  Combo.Items.BeginUpdate;
  try
    Combo.Items.Clear;
    for Theme in Manager.Themes do
      Combo.Items.Add(Theme.DisplayName);
    Combo.ItemIndex := Manager.IndexOf(
      Manager.SelectedFileName);
  finally
    Combo.Items.EndUpdate;
  end;
end;

function ApplySelectedTheme(Combo: TComboBox; Manager: TNTizginAppThemeManager): string;
begin
  var Index := Combo.ItemIndex;
  if (Index < 0) or (Index > High(Manager.Themes)) then Exit('');
  var Applied := Manager.Apply(Manager.Themes[Index].FileName);
  if not Applied and (Manager.SelectedFileName = '') then Combo.ItemIndex := -1
  else Combo.ItemIndex := Manager.IndexOf(Manager.SelectedFileName);
  if not Applied then Exit(UiText('Не удалось загрузить тему'));
  if (Combo.ItemIndex < 0) or (Combo.ItemIndex >= Combo.Items.Count) then
    Exit(UiText('Изменения применяются сразу'));
  Result := UiText('Применена тема ') + Combo.Items[Combo.ItemIndex];
end;

procedure FillLanguages(Combo: TComboBox; Language: TUILanguage);
begin
  Combo.Items.BeginUpdate;
  try
    Combo.Items.Clear;
    for var Lang := Low(TUILanguage) to High(TUILanguage) do
      Combo.Items.Add(LanguageNames[Lang]);
    Combo.ItemIndex := Ord(Language);
  finally
    Combo.Items.EndUpdate;
  end;
end;

end.
