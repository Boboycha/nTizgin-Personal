unit NTizgin.Scripts.VariableUI;

interface

uses
  System.Classes, System.UITypes, FMX.Menus, UniList.Control, UniList.Items, NTizgin.Scripts.Model;

const
  PendingListItem = 'new';

function LoadVariablePin(ScriptId: Integer): Boolean;
procedure SaveVariablePin(ScriptId: Integer; Pinned: Boolean);
procedure AddListRow(Grid: TUniListView);
procedure FinishListRow(Grid: TUniListView; Item: TUniListItem; const Value: string);
function HandleListKey(Grid: TUniListView; var Key: Word;
  var KeyChar: WideChar; Shift: TShiftState): Boolean;

procedure ShowVariableChoices(var Menu: TPopupMenu; Grid: TUniListView;
  const Variable: TNTizginScriptVariable; const Current: string; Click: TNotifyEvent);

implementation

uses
  System.SysUtils, System.IniFiles, FMX.Types, FMX.Forms, NTizgin.App.Paths,
  NTizgin.App.Language, NTizgin.Platform.ContextMenu, NTizgin.Scripts.Declarations;

procedure ShowVariableChoices(var Menu: TPopupMenu; Grid: TUniListView;
  const Variable: TNTizginScriptVariable; const Current: string; Click: TNotifyEvent);
begin
  if Variable.IsList then Exit;
  var Options := Variable.Decl.Choices;
  if Variable.Decl.Kind='bool' then Options := ['0','1'];
  if Length(Options)=0 then Exit;
  FreeAndNil(Menu);
  Menu := TPopupMenu.Create(Grid);
  for var Option in Options do
  begin
    var Item := TMenuItem.Create(Menu);
    Item.Tag := Variable.Id;
    Item.Hint := Option;
    Item.Text := Option;
    if Variable.Decl.Kind='bool' then
    begin
      if Option='1' then Item.Text := UiText('Да')+' (1)' else Item.Text := UiText('Нет')+' (0)';
      Item.IsChecked := BoolValue(Current)=Option;
    end
    else Item.IsChecked := Current=Option;
    Item.OnClick := Click;
    Menu.AddObject(Item);
  end;
  ShowNTizginContextMenu(Menu,Grid,Screen.MousePos);
end;

const
  PinSection = 'PinnedVariables';

function LoadVariablePin(ScriptId: Integer): Boolean;
begin
  if ScriptId <= 0 then Exit(False);
  var Settings := TMemIniFile.Create(NTizginConfigFile('script-layout.ini'));
  try
    Result := Settings.ReadBool(PinSection, ScriptId.ToString, False);
  finally
    Settings.Free;
  end;
end;

procedure SaveVariablePin(ScriptId: Integer; Pinned: Boolean);
begin
  if ScriptId <= 0 then Exit;
  ForceDirectories(NTizginConfigDir);
  var Settings := TMemIniFile.Create(NTizginConfigFile('script-layout.ini'));
  try
    if Settings.ReadBool(PinSection, ScriptId.ToString, False) = Pinned then Exit;
    if Pinned then Settings.WriteBool(PinSection, ScriptId.ToString, True)
    else Settings.DeleteKey(PinSection, ScriptId.ToString);
    Settings.UpdateFile;
  finally
    Settings.Free;
  end;
end;

procedure EditRow(Grid: TUniListView; Row: Integer);
begin
  Grid.SelectedIndex := Row;
  Grid.ScrollToItem(Row);
  if not Grid.BeginFieldEdit(Row, 'value') and (Grid.Items[Row].ID = PendingListItem) then
    Grid.Items.Delete(Row);
end;

procedure AddListRow(Grid: TUniListView);
begin
  if not Grid.CommitEdit then Exit;
  var Row := Grid.Items.Count - 1;
  if (Row < 0) or (Grid.Items[Row].ID <> PendingListItem) then
  begin
    var Item := Grid.Items.Add;
    Item.ID := PendingListItem;
    Item.SetField('value', '');
    Row := Grid.Items.IndexOf(Item);
  end;
  EditRow(Grid, Row);
end;

procedure FinishListRow(Grid: TUniListView; Item: TUniListItem; const Value: string);
begin
  if Item.ID = PendingListItem then
  begin
    var Row := Grid.Items.IndexOf(Item);
    if Value.Trim.IsEmpty then
    begin
      Grid.Items.Delete(Row);
      Exit;
    end;
    Item.ID := Row.ToString;
  end;
  Item.Title := Value;
end;

function HandleListKey(Grid: TUniListView; var Key: Word;
  var KeyChar: WideChar; Shift: TShiftState): Boolean;
begin
  Result := False;
  if (Shift <> []) or not (Key in [vkReturn, vkEscape]) or
     not Grid.Editing or (Grid.Root = nil) or (Grid.Root.Focused = nil) or
     not Grid.IsChild(Grid.Root.Focused.GetObject) then Exit;
  var Row := Grid.SelectedIndex;
  if (Row < 0) or (Row >= Grid.Items.Count) then Exit;
  var Pending := Grid.Items[Row].ID = PendingListItem;
  if (Key = vkEscape) and not Pending then Exit;
  Result := True;
  var Cancel := Pending and ((Key = vkEscape) or Grid.EditText.Trim.IsEmpty);
  Key := 0;
  KeyChar := #0;
  if Cancel then
  begin
    Grid.CancelEdit;
    Grid.Items.Delete(Row);
    Grid.SetFocus;
    Exit;
  end;
  if not Grid.CommitEdit then Exit;
  if Row + 1 < Grid.Items.Count then EditRow(Grid, Row + 1)
  else AddListRow(Grid);
end;

end.
