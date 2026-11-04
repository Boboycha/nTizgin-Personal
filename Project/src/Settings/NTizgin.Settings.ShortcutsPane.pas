unit NTizgin.Settings.ShortcutsPane;

interface

uses
  System.Classes, System.SysUtils, System.Actions, System.UITypes,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Layouts, FMX.StdCtrls, FMX.Edit,
  FMX.ActnList, UniList.Control, UniList.Items, UniList.Columns,
  NTizgin.UI.Shortcuts;

type
  TNTizginShortcutSettingsPane = class(TFrame)
    RootLayout: TLayout;
    HeaderLayout: TLayout;
    TitleLabel: TLabel;
    SearchEdit: TEdit;
    ToolbarLayout: TLayout;
    CaptureButton: TButton;
    ClearButton: TButton;
    ResetButton: TButton;
    ResetAllButton: TButton;
    ShortcutList: TUniListView;
    CaptureLayout: TLayout;
    CaptureLabel: TLabel;
    ReplaceButton: TButton;
    CancelButton: TButton;
    StatusLabel: TLabel;
    Actions: TActionList;
    ActCapture: TAction;
    ActClear: TAction;
    ActReset: TAction;
    ActResetAll: TAction;
    ActReplace: TAction;
    ActCancelCapture: TAction;
    procedure SearchEditChangeTracking(Sender: TObject);
    procedure ShortcutListItemClick(Sender: TObject; const AItemIndex: Integer);
    procedure CaptureExecute(Sender: TObject);
    procedure ClearExecute(Sender: TObject);
    procedure ResetExecute(Sender: TObject);
    procedure ResetAllExecute(Sender: TObject);
    procedure ReplaceExecute(Sender: TObject);
    procedure CancelCaptureExecute(Sender: TObject);
    procedure SelectionActionUpdate(Sender: TObject);
    procedure CaptureActionUpdate(Sender: TObject);
  private
    FRegistry: TNTizginShortcutRegistry;
    FSelectedId: string;
    FCapturing: Boolean;
    FPendingChord: TNTizginShortcutChord;
    FPendingConflictId: string;
    procedure ConfigureList;
    procedure RefreshList;
    procedure SetCaptureState(AValue: Boolean);
    function BindingName(const AId: string): string;
  public
    procedure Initialize(ARegistry: TNTizginShortcutRegistry);
    function HandleCapturedKey(AKey: Word; AKeyChar: WideChar;
      AShift: TShiftState): Boolean;
    procedure CancelCapture;
    procedure LoadThemeFromFile(const AFileName: string);
    property CaptureActive: Boolean read FCapturing;
  end;

implementation

{$R *.fmx}

uses
  System.StrUtils;

procedure TNTizginShortcutSettingsPane.Initialize(
  ARegistry: TNTizginShortcutRegistry);
begin
  FRegistry := ARegistry;
  ConfigureList;
  SetCaptureState(False);
  RefreshList;
end;

procedure TNTizginShortcutSettingsPane.ConfigureList;
begin
  ShortcutList.ViewMode := uvmList;
  ShortcutList.Columns.Clear;
  with ShortcutList.Columns.Add do
  begin
    FieldName := 'command';
    Caption := 'Команда';
    WidthMode := ucwmFill;
    MinWidth := 220;
  end;
  with ShortcutList.Columns.Add do
  begin
    FieldName := 'category';
    Caption := 'Категория';
    Width := 160;
  end;
  with ShortcutList.Columns.Add do
  begin
    FieldName := 'shortcut';
    Caption := 'Сочетание';
    Width := 180;
  end;
  ShortcutList.Actions.Clear;
  ShortcutList.ShowCheckBoxes := False;
end;

procedure TNTizginShortcutSettingsPane.RefreshList;
var
  I: Integer;
  Binding: TNTizginShortcutBinding;
  Item: TUniListItem;
  Query: string;
begin
  if FRegistry = nil then Exit;
  Query := Trim(LowerCase(SearchEdit.Text));
  ShortcutList.Items.BeginUpdate;
  try
    ShortcutList.Items.Clear;
    for I := 0 to FRegistry.Count - 1 do
    begin
      Binding := FRegistry.Bindings[I];
      if (Query <> '') and
         not LowerCase(Binding.DisplayName + ' ' + Binding.Category + ' ' +
           Binding.Id).Contains(Query) then
        Continue;
      Item := ShortcutList.Items.Add;
      Item.ID := Binding.Id;
      Item.Title := Binding.DisplayName;
      Item.SetField('command', Binding.DisplayName);
      Item.SetField('category', Binding.Category);
      Item.SetField('shortcut', FRegistry.DisplayText(Binding.CurrentChord));
    end;
  finally
    ShortcutList.Items.EndUpdate;
  end;
end;

procedure TNTizginShortcutSettingsPane.SearchEditChangeTracking(
  Sender: TObject);
begin
  RefreshList;
end;

procedure TNTizginShortcutSettingsPane.ShortcutListItemClick(Sender: TObject;
  const AItemIndex: Integer);
begin
  if (AItemIndex < 0) or (AItemIndex >= ShortcutList.Items.Count) then Exit;
  FSelectedId := ShortcutList.Items[AItemIndex].ID;
  StatusLabel.Text := BindingName(FSelectedId);
  ActCapture.Update;
  ActClear.Update;
  ActReset.Update;
  ActReplace.Update;
end;

function TNTizginShortcutSettingsPane.BindingName(const AId: string): string;
var
  I: Integer;
begin
  Result := AId;
  if FRegistry = nil then Exit;
  for I := 0 to FRegistry.Count - 1 do
    if SameText(FRegistry.Bindings[I].Id, AId) then
      Exit(FRegistry.Bindings[I].DisplayName);
end;

procedure TNTizginShortcutSettingsPane.SetCaptureState(AValue: Boolean);
begin
  FCapturing := AValue;
  CaptureLayout.Visible := AValue or (FPendingConflictId <> '');
  ReplaceButton.Visible := FPendingConflictId <> '';
  CancelButton.Visible := CaptureLayout.Visible;
  if AValue then
  begin
    CaptureLabel.Text := 'Нажмите новое сочетание. Esc - отмена.';
    CaptureButton.SetFocus;
  end;
  ActCapture.Update;
  ActClear.Update;
  ActReset.Update;
  ActReplace.Update;
end;

procedure TNTizginShortcutSettingsPane.CaptureExecute(Sender: TObject);
begin
  if FSelectedId = '' then Exit;
  FPendingConflictId := '';
  FPendingChord := TNTizginShortcutChord.Empty;
  SetCaptureState(True);
end;

function TNTizginShortcutSettingsPane.HandleCapturedKey(AKey: Word;
  AKeyChar: WideChar; AShift: TShiftState): Boolean;
var
  ConflictId, Error: string;
begin
  Result := False;
  if not FCapturing or (FRegistry = nil) then Exit;
  Result := True;
  if AKey = vkEscape then
  begin
    CancelCaptureExecute(nil);
    Exit;
  end;
  if AKey in [$10, $11, $12, $5B, $5C] then
  begin
    CaptureLabel.Text := 'Нажмите клавишу вместе с нужными модификаторами';
    Exit;
  end;
  if not FRegistry.NormalizeInput(AKey, AKeyChar, AShift, FPendingChord) then
  begin
    CaptureLabel.Text := 'Нажмите клавишу вместе с нужными модификаторами';
    Exit;
  end;
  if FRegistry.TryAssign(FSelectedId, FPendingChord, ConflictId, Error) then
  begin
    StatusLabel.Text := 'Сочетание сохранено';
    FPendingConflictId := '';
    SetCaptureState(False);
    RefreshList;
  end
  else if ConflictId <> '' then
  begin
    FCapturing := False;
    FPendingConflictId := ConflictId;
    CaptureLabel.Text := 'Сочетание используется командой «' +
      BindingName(ConflictId) + '»';
    SetCaptureState(False);
  end
  else
  begin
    CaptureLabel.Text := Error;
    FPendingChord := TNTizginShortcutChord.Empty;
  end;
end;

procedure TNTizginShortcutSettingsPane.ClearExecute(Sender: TObject);
begin
  if (FRegistry <> nil) and (FSelectedId <> '') and
     FRegistry.Clear(FSelectedId) then
  begin
    StatusLabel.Text := 'Сочетание очищено';
    RefreshList;
  end;
end;

procedure TNTizginShortcutSettingsPane.ResetExecute(Sender: TObject);
begin
  if (FRegistry <> nil) and (FSelectedId <> '') and
     FRegistry.Reset(FSelectedId) then
  begin
    StatusLabel.Text := 'Восстановлено значение по умолчанию';
    RefreshList;
  end;
end;

procedure TNTizginShortcutSettingsPane.ResetAllExecute(Sender: TObject);
begin
  if FRegistry = nil then Exit;
  FRegistry.ResetAll;
  StatusLabel.Text := 'Все сочетания восстановлены';
  RefreshList;
end;

procedure TNTizginShortcutSettingsPane.ReplaceExecute(Sender: TObject);
var
  Error: string;
begin
  if (FRegistry = nil) or (FSelectedId = '') or
     FPendingChord.IsEmpty then Exit;
  if FRegistry.ReplaceConflict(FSelectedId, FPendingChord, Error) then
  begin
    StatusLabel.Text := 'Конфликтующее сочетание заменено';
    FPendingConflictId := '';
    FPendingChord := TNTizginShortcutChord.Empty;
    SetCaptureState(False);
    RefreshList;
  end
  else
    CaptureLabel.Text := Error;
end;

procedure TNTizginShortcutSettingsPane.CancelCaptureExecute(Sender: TObject);
begin
  FPendingConflictId := '';
  FPendingChord := TNTizginShortcutChord.Empty;
  SetCaptureState(False);
  StatusLabel.Text := 'Назначение отменено';
end;

procedure TNTizginShortcutSettingsPane.CancelCapture;
begin
  if FCapturing or (FPendingConflictId <> '') then
    CancelCaptureExecute(nil);
end;

procedure TNTizginShortcutSettingsPane.SelectionActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := (FSelectedId <> '') and not FCapturing;
end;

procedure TNTizginShortcutSettingsPane.CaptureActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := FPendingConflictId <> '';
end;

procedure TNTizginShortcutSettingsPane.LoadThemeFromFile(
  const AFileName: string);
begin
  if (AFileName <> '') and FileExists(AFileName) then
    ShortcutList.LoadThemeFromFile(AFileName);
end;

end.
