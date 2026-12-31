unit NTizgin.Tools.Panel;

interface

uses
  System.Classes, System.SysUtils, System.UITypes, FMX.Types, FMX.Forms, FMX.Controls,
  FMX.Layouts, FMX.StdCtrls, FMX.Controls.Presentation, FMX.ListBox, FMX.Edit, FMX.Memo,
  UniList.Items, UniList.Control, NTizgin.Tools.RuleEditor, NTizgin.Tools.Rules, NTizgin.Tools.Transport;

type
  TNTizginToolsPanel = class(TFrame)
  published
    Selector, Commands, Footer, Body: TLayout;
    ToolBox, Zone, Duration: TComboBox;
    Port, Search: TEdit;
    Refresh, Detach, History, AddRule, EditRule, DeleteRule, MoveUp, MoveDown: TButton;
    Apply, Compare, Revert: TButton;
    Status, Endpoint: TLabel;
  private
    FClient: TToolTransport;
    FEndpoint: TToolEndpoint;
    FRules: TToolRules;
    FGrid: TUniListView;
    FEditor: TNTizginRuleEditor;
    FReview: TMemo;
    FLog: TStringList;
    FBusy, FUpdating, FDirty: Boolean;
    FAction: string;
    FEditing: Integer;
    FHostPane: TControl;
    FColumns: TArray<string>;
    FColors: array[0..3] of TAlphaColor;
    function Tool: TServerTool;
    function Selected: Integer;
    function Target: string;
    procedure Run(const Action: string);
    procedure Received(const Data, Error: string);
    procedure Say(const S: string);
    procedure UpdateButtons;
    procedure Render(Index: Integer = -1);
    procedure SelectTool(Sender: TObject);
    procedure HandleCommand(Sender: TObject);
    procedure Filter(Sender: TObject);
    procedure CheckChanging(Sender: TObject; const ID: string;
      const OldState, NewState: TUniCheckState; var Allow: Boolean);
    procedure CheckChanged(Sender: TObject; Item: TUniListItem; Checked: Boolean);
    procedure SelectRow(Sender: TObject; const Index: Integer);
    procedure GridKey(Sender: TObject; var Key: Word; var KeyChar: WideChar; Shift: TShiftState);
    procedure ShowDiff(Preview: TToolRules);
    procedure FitToolbar(Sender: TObject);
    procedure OpenTab;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Bind(const Connection: TToolEndpoint; HostPane: TControl);
    procedure Colors(Bg, Surface, Foreground, Accent: TAlphaColor);
    function CanLeave: Boolean;
  end;

implementation

uses System.Math, System.StrUtils, FMX.Menus, UniList.Types, UniList.Columns,
  UniList.Rules, nbDocking.Types, nbDocking.PaneHost, NTizgin.Platform.Confirmation;

{$R *.fmx}

type
  TToolTab = class(TnbDockingPaneContent)
    Panel: TNTizginToolsPanel;
    function CanClose: Boolean; override;
  end;

  TRulesGrid = class(TUniListView)
    Panel: TNTizginToolsPanel;
    procedure DoItemDoubleClick(const AItemIndex: Integer); override;
  end;

function TToolTab.CanClose: Boolean;
begin
  Result := inherited CanClose and Panel.CanLeave;
end;

procedure TRulesGrid.DoItemDoubleClick(const AItemIndex: Integer);
begin
  Panel.SelectRow(Self, AItemIndex);
  if Panel.EditRule.Enabled then Panel.HandleCommand(Panel.EditRule);
end;

constructor TNTizginToolsPanel.Create(AOwner: TComponent);
begin
  inherited;
  FRules := TToolRules.Create;
  FLog := TStringList.Create;
  FEditor := TNTizginRuleEditor.Create(Self);
  FEditor.Parent := Body;
  FEditor.Align := TAlignLayout.Client;
  FEditor.Visible := False;
  FEditor.OkButton.OnClick := HandleCommand;
  FEditor.CancelButton.OnClick := HandleCommand;
  FReview := TMemo.Create(Self);
  FReview.Parent := Body;
  FReview.Align := TAlignLayout.Client;
  FReview.ReadOnly := True;
  FReview.Visible := False;
  FGrid := TRulesGrid.Create(Self);
  TRulesGrid(FGrid).Panel := Self;
  FGrid.Parent := Body;
  FGrid.Align := TAlignLayout.Client;
  FGrid.ViewMode := uvmList;
  FGrid.Actions.Clear;
  Duration.Items.Add('До включения');
  Duration.Items.Add('На 5 минут');
  Duration.Items.Add('На 30 минут');
  Duration.Items.Add('На 1 час');
  Duration.ItemIndex := 0;
  Duration.Hint := 'Срок отключения. Выберите срок перед снятием галочки.';
  FGrid.MultiCheck := True;
  FGrid.ShowCheckBoxes := True;
  FGrid.OnItemCheckChanging := CheckChanging;
  FGrid.OnItemCheckChanged := CheckChanged;
  FGrid.ContentPadding := 0;
  FGrid.ListRowHeight := 30;
  FGrid.ListHeaderHeight := 28;
  Zone.OnChange := Filter;
  Port.OnChangeTracking := Filter;
  FGrid.OnItemClick := SelectRow;
  FGrid.OnKeyDown := GridKey;
  var Menu := TPopupMenu.Create(Self);
  FGrid.PopupMenu := Menu;
  for var B in TArray<TButton>.Create(AddRule, EditRule, DeleteRule, MoveUp, MoveDown) do
  begin
    var Entry := TMenuItem.Create(Menu);
    Entry.Text := B.Text;
    Entry.TagObject := B;
    Entry.OnClick := HandleCommand;
    Menu.AddObject(Entry);
  end;
  for var I := 0 to ComponentCount-1 do
    if Components[I] is TButton then TButton(Components[I]).OnClick := HandleCommand;
  Status.HitTest := True;
  Status.ShowHint := True;
  Selector.OnResize := FitToolbar;
  FitToolbar(nil);
  Status.WordWrap := False;
  Endpoint.ShowHint := True;
  Search.OnChangeTracking := Filter;
  ToolBox.Items.Add('Firewall · rich rules');
  ToolBox.Items.Add('pg_hba.conf');
  ToolBox.ItemIndex := 0;
  ToolBox.OnChange := SelectTool;
  Port.Text := '5432';
  SelectTool(nil);
end;

destructor TNTizginToolsPanel.Destroy;
begin
  FUpdating := True;
  FClient.Free;
  FLog.Free;
  FRules.Free;
  inherited;
end;

procedure TNTizginToolsPanel.Bind(const Connection: TToolEndpoint; HostPane: TControl);
begin
  FEndpoint := Connection;
  Endpoint.Text := Connection.Display;
  Endpoint.Hint := Endpoint.Text;
  FHostPane := HostPane;
  Detach.Visible := HostPane <> nil;
  FClient := TToolTransport.Create(Connection);
  UpdateButtons;
end;

procedure TNTizginToolsPanel.Colors(Bg, Surface, Foreground, Accent: TAlphaColor);
begin
  FColors[0] := Bg;
  FColors[1] := Surface;
  FColors[2] := Foreground;
  FColors[3] := Accent;
  FGrid.BackgroundColor := Bg;
  FGrid.CardColor := Surface;
  FGrid.TextColor := Foreground;
  FGrid.SecondaryTextColor := Foreground;
  FGrid.AccentColor := Accent;
  FGrid.HeaderColor := Surface;
  FGrid.AlternateRowColor := Bg;
  FGrid.CardSelectedColor := (Accent and $FFFFFF) or $55000000;
  FGrid.CardHotColor := (Accent and $FFFFFF) or $30000000;
end;

procedure TNTizginToolsPanel.FitToolbar(Sender: TObject);
begin
  var Compact := Selector.Width < 660;
  AddRule.Width := IfThen(Compact, 36, 93);
  EditRule.Width := IfThen(Compact, 36, 92);
  DeleteRule.Width := IfThen(Compact, 36, 80);
  for var B in TArray<TButton>.Create(AddRule, EditRule, DeleteRule) do
  begin
    if B.Hint = '' then B.Hint := B.Text;
    B.ShowHint := Compact;
    B.Text := B.Hint;
  end;
  if Compact then
  begin
    AddRule.Text := '+';
    EditRule.Text := '✎';
    DeleteRule.Text := '−';
  end;
  ToolBox.Width := IfThen(Compact, 108, 150);
  Zone.Width := IfThen(Compact, 126, 185);
  History.Width := IfThen(Compact, 36, 82);
  History.Text := IfThen(Compact, '≡', 'Журнал');
  History.Hint := 'Журнал операций';
  History.ShowHint := True;
  Detach.Width := IfThen(Compact, 40, 112);
  Detach.Text := IfThen(Compact, '↗', 'Во вкладку');
  Detach.Hint := 'Открыть в отдельной вкладке';
  Detach.ShowHint := True;
  Refresh.Width := IfThen(Compact, 42, 94);
  Refresh.Text := IfThen(Compact, '↻', 'Загрузить');
  Refresh.Hint := 'Загрузить с сервера';
  Refresh.ShowHint := True;
end;

procedure TNTizginToolsPanel.OpenTab;
begin
  var Node: TFmxObject := FHostPane;
  while (Node <> nil) and not (Node is TnbDockingPaneHost) do Node := Node.Parent;
  if Node = nil then
  begin
    Say('Не удалось найти панель вкладок.');
    Exit;
  end;
  var Pane := TToolTab.Create(nil);
  try
    Pane.Caption := ToolBox.Items[ToolBox.ItemIndex] + ' · ' + FEndpoint.Server.Host;
    Pane.Fill.Color := FColors[0];
    Pane.Panel := TNTizginToolsPanel.Create(Pane);
    Pane.Panel.Parent := Pane;
    Pane.Panel.Align := TAlignLayout.Client;
    Pane.Panel.Bind(FEndpoint, nil);
    Pane.Panel.Colors(FColors[0], FColors[1], FColors[2], FColors[3]);
    Pane.Panel.ToolBox.ItemIndex := ToolBox.ItemIndex;
    Pane.Panel.ToolBox.Visible := False;
    Pane.Panel.Port.Text := Port.Text;
    Pane.Panel.Zone.Items.Assign(Zone.Items);
    Pane.Panel.Zone.ItemIndex := Zone.ItemIndex;
    TnbDockingPaneHost(Node).AddTabWithContent(Pane.Caption, Pane);
  except
    Pane.Free;
    raise;
  end;
  Pane.Panel.Run('load');
end;

function TNTizginToolsPanel.Tool: TServerTool;
begin
  Result := TServerTool(ToolBox.ItemIndex);
end;

function TNTizginToolsPanel.Target: string;
begin
  if Tool = stHBA then Exit(Trim(Port.Text));
  Result := '';
  if Zone.ItemIndex >= 0 then Result := Zone.Items[Zone.ItemIndex];
end;

function TNTizginToolsPanel.Selected: Integer;
begin
  Result := -1;
  var I := FGrid.SelectedIndex;
  if (I >= 0) and (I < FGrid.Items.Count) then Result := StrToIntDef(FGrid.Items[I].ID,-1);
end;

procedure TNTizginToolsPanel.Say(const S: string);
begin
  Status.Text := S;
  Status.Hint := S;
end;

procedure TNTizginToolsPanel.SelectTool(Sender: TObject);
begin
  if FUpdating then Exit;
  Zone.Visible := Tool = stFirewall;
  Port.Visible := not Zone.Visible;
  MoveUp.Visible := Port.Visible;
  MoveDown.Visible := Port.Visible;
  if Zone.Visible then
    FColumns := TArray<string>.Create('Источник', 'Порт', 'Протокол', 'Действие')
  else
    FColumns := TArray<string>.Create('Тип', 'База', 'Роль', 'Адрес', 'Метод');
  FreeAndNil(FRules);
  FRules := TToolRules.Create;
  FGrid.Columns.Clear;
  for var I := -2 to Length(FColumns) do
  begin
    var C := FGrid.Columns.Add;
    C.ReadOnly := True;
    C.Sortable := False;
    C.FieldName := 'c' + I.ToString;
    if I = -2 then
    begin
      C.FieldName := 'activity';
      C.Caption := 'Активно';
      C.Width := 122;
    end
    else if I < 0 then
    begin
      C.Caption := '№';
      C.MinWidth := 38;
      C.Width := 48;
    end
    else if I = Length(FColumns) then
    begin
      C.Caption := 'Примечание';
      C.FieldName := 'warning';
      C.MinWidth := 140;
      C.WidthMode := ucwmFill;
    end
    else
    begin
      C.Caption := FColumns[I];
      C.Width := 110;
      if (C.Caption = 'Источник') or (C.Caption = 'Адрес') then C.Width := 174;
    end;
  end;
  FGrid.ColorRules.Clear;
  var R := FGrid.ColorRules.Add;
  R.FieldName := 'inactive';
  R.Operator := ucroIsNotEmpty;
  R.Scope := ucrsRow;
  R.UseThemeColors := False;
  R.UseTextColor := True;
  R.TextColor := $FF8993A1;
  R := FGrid.ColorRules.Add;
  R.FieldName := 'warning';
  R.Operator := ucroIsNotEmpty;
  R.UseThemeColors := True;
  R.ThemeTone := ucrttWarning;
  R.UseBackgroundColor := True;
  Search.Text := '';
  Say('Выберите инструмент и нажмите «Загрузить».');
  Render;
end;

procedure TNTizginToolsPanel.Render(Index: Integer);
begin
  FUpdating := True;
  FGrid.Items.BeginUpdate;
  try
    FGrid.Items.Clear;
    var Pick := -1;
    for var I := 0 to High(FRules.Rows) do
    begin
      var Row := FRules.Rows[I];
      if Row.Comment or not (Search.Text.Trim.IsEmpty or
        ContainsText(Row.Summary + ' ' + Row.Warning, Search.Text.Trim)) then Continue;
      var Item := FGrid.Items.Add;
      Item.ID := I.ToString;
      Item.Checked := Row.Active;
      Item.SetField('activity', Row.Activity);
      if not Row.Active then Item.SetField('inactive', '1');
      Item.SetField('c-1', (I+1).ToString);
      for var J := 0 to High(Row.Values) do Item.SetField('c' + J.ToString, Row.Values[J]);
      if not (FDirty and Row.Editable) then Item.SetField('warning', Row.Warning);
      if I = Index then Pick := FGrid.Items.Count-1;
    end;
    FGrid.SelectedIndex := Pick;
  finally
    FGrid.Items.EndUpdate;
    FUpdating := False;
  end;
  UpdateButtons;
end;

procedure TNTizginToolsPanel.Filter(Sender: TObject);
begin
  if FUpdating then Exit;
  if Sender = Search then Render
  else
  begin
    if Target <> FRules.Scope then Say('Нажмите «Загрузить» для выбранной зоны или порта.');
    UpdateButtons;
  end;
end;

procedure TNTizginToolsPanel.CheckChanging(Sender: TObject; const ID: string;
  const OldState, NewState: TUniCheckState; var Allow: Boolean);
begin
  var I := StrToIntDef(ID, -1);
  Allow := not FUpdating and not FBusy and AddRule.Enabled and
    (I >= 0) and (I < Length(FRules.Rows)) and FRules.Rows[I].Editable and
    not FRules.Rows[I].Modified;
  if not Allow and not FUpdating and not FBusy then
    Say('Переключать можно только сохранённые редактируемые правила.');
end;

procedure TNTizginToolsPanel.CheckChanged(Sender: TObject; Item: TUniListItem; Checked: Boolean);
const
  Delays: array[0..3] of Integer = (0, 5, 30, 60);
begin
  if FUpdating then Exit;
  var I := StrToIntDef(Item.ID, -1);
  if (I < 0) or (I >= Length(FRules.Rows)) then Exit;
  FRules.SetActive(I, Checked, Delays[Max(0, Duration.ItemIndex)]);
  Item.SetField('activity', FRules.Rows[I].Activity);
  Item.SetField('inactive', IfThen(Checked, '', '1'));
  FDirty := FRules.Diff <> '';
  Say(IfThen(FDirty, 'Черновик. Проверьте изменения через «Сравнить».', 'Нет изменений.'));
  UpdateButtons;
end;

procedure TNTizginToolsPanel.SelectRow(Sender: TObject; const Index: Integer);
begin
  if FUpdating then Exit;
  FGrid.SelectedIndex := Index;
  UpdateButtons;
end;

procedure TNTizginToolsPanel.UpdateButtons;
begin
  var Pending := FRules.Token <> '';
  var Review := FReview.Visible;
  var Idle := not (FBusy or FEditor.Visible or Review);
  var Ready := Idle and not Pending and (FRules.Revision <> '') and (Target = FRules.Scope);
  var I := Selected;
  var Editable := Ready and (I >= 0) and FRules.Rows[I].CanEdit;
  Duration.Enabled := Ready;
  ToolBox.Enabled := Idle and not Pending and not FDirty;
  Zone.Enabled := ToolBox.Enabled;
  Port.Enabled := ToolBox.Enabled;
  Refresh.Enabled := Idle and not FDirty;
  Detach.Enabled := ToolBox.Enabled;
  History.Enabled := Idle;
  Commands.Visible := not (FEditor.Visible or Review);
  FGrid.Visible := Commands.Visible and ((Target = FRules.Scope) or (FRules.Revision = ''));
  AddRule.Enabled := Ready;
  EditRule.Enabled := Editable;
  DeleteRule.Enabled := Editable;
  var Movable := Editable and (Tool = stHBA) and Search.Text.Trim.IsEmpty;
  var Prev := I - 1;
  var Next := I + 1;
  while (Prev >= 0) and FRules.Rows[Prev].Comment do Dec(Prev);
  while (Next < Length(FRules.Rows)) and FRules.Rows[Next].Comment do Inc(Next);
  MoveUp.Enabled := Movable and (Prev >= 0) and FRules.Rows[Prev].InitiallyActive;
  MoveDown.Enabled := Movable and (Next < Length(FRules.Rows)) and FRules.Rows[Next].InitiallyActive;
  Apply.Text := IfThen(Pending, 'Подтвердить', 'Применить');
  Apply.Enabled := not FBusy and ((Pending and Idle) or (Review and FDirty and (FAction = 'diff')));
  Compare.Text := IfThen(Review, 'Назад', 'Сравнить');
  Compare.Enabled := not FBusy and (Review or (FDirty and Ready));
  Revert.Text := IfThen(Pending, 'Откатить', 'Сбросить');
  Revert.Enabled := Idle and (Pending or FDirty);
end;

procedure TNTizginToolsPanel.Run(const Action: string);
begin
  if FBusy then Exit;
  FAction := Action;
  FBusy := True;
  FReview.Visible := False;
  Say('Ожидаю ответ сервера…');
  UpdateButtons;
  try
    FClient.Execute(Tool, FRules.Request(Action, Target), Received);
  except
    on E: Exception do Received('', E.Message);
  end;
end;

procedure TNTizginToolsPanel.Received(const Data, Error: string);
var
  Msg: string;
begin
  FBusy := False;
  FUpdating := True;
  try
    try
      if Error <> '' then raise Exception.Create(Error);
      if FAction = 'preview' then
      begin
        var Preview := TToolRules.Create;
        try
          Preview.Load(Data, Length(FColumns));
          ShowDiff(Preview);
          Say(Preview.MessageText);
        finally
          Preview.Free;
        end;
        Exit;
      end;
      FRules.Load(Data, Length(FColumns));
      FDirty := False;
      if Tool = stFirewall then
      begin
        Zone.Clear;
        for var S in FRules.Scopes do Zone.Items.Add(S);
        Zone.ItemIndex := Zone.Items.IndexOf(FRules.Scope);
      end
      else Port.Text := FRules.Scope;
      Search.Text := '';
      Msg := FRules.MessageText;
    except
      on E: Exception do Msg := 'Ошибка. ' + E.Message;
    end;
    FLog.Add(FormatDateTime('hh:nn:ss', Now) + '  ' + ToolBox.Items[ToolBox.ItemIndex] +
      '  ' + Target + '  ' + FAction + '  ' + Msg);
    Say(Msg);
  finally
    FUpdating := False;
    Render;
  end;
end;

procedure TNTizginToolsPanel.ShowDiff(Preview: TToolRules);
begin
  FAction := 'diff';
  FReview.Text := Endpoint.Text + ' · ' + ToolBox.Items[ToolBox.ItemIndex] +
    ' · ' + FRules.Scope + sLineBreak + FRules.Diff;
  for var Rule in FRules.Rows do
    if Rule.Active <> Rule.InitiallyActive then
    begin
      FReview.Lines.Add('Проверьте итоговый доступ. Отключение запрета может открыть доступ, отключение разрешения — заблокировать.');
      Break;
    end;
  for var Draft in FRules.Rows do
    if Draft.Minutes > 0 then
    begin
      FReview.Lines.Add('Таймер работает на сервере после закрытия nTizgin. При перезагрузке сервера таймер пропадёт.');
      Break;
    end;
  if FRules.Scope.EndsWith('/runtime') then
    FReview.Lines.Add('После применения подтвердите доступ по SSH в течение 120 секунд, иначе сервер отменит изменения.')
  else if Tool = stFirewall then
    FReview.Lines.Add('Постоянные правила. Проверьте доступ SSH до перечитывания настроек firewalld.')
  else
  begin
    for var Row in Preview.Rows do
      if Row.Editable and (Row.Warning <> '') then
        FReview.Lines.Add('⚠ ' + Row.ID + ' · ' + Row.Summary + ' · ' + Row.Warning);
    FReview.Lines.Add('Будет запрошено перечитывание конфигурации PostgreSQL. Проверьте новое подключение перед подтверждением.');
  end;
  FReview.Visible := True;
end;

procedure TNTizginToolsPanel.HandleCommand(Sender: TObject);
var
  Values: TArray<string>;
  Error: string;
begin
  if FBusy then Exit;
  if Sender is TMenuItem then Sender := TMenuItem(Sender).TagObject;
  UpdateButtons;
  if (Sender is TButton) and not TButton(Sender).Enabled then Exit;
  var I := Selected;
  if Sender = Refresh then
  begin
    if (FRules.Token <> '') and not ConfirmNTizginAction(
      'Перечитать состояние? Для Firewall будет потеряна возможность подтвердить изменения до автоотката.') then Exit;
    Run('load');
  end
  else if Sender = Detach then OpenTab
  else if (Sender = AddRule) or (Sender = EditRule) then
  begin
    if Sender = AddRule then I := -1;
    FEditing := I;
    if I >= 0 then Values := FRules.Rows[I].Values;
    FEditor.BeginEdit(Tool = stFirewall, Values);
    FEditor.Visible := True;
    Say(IfThen(I < 0, 'Новое правило', 'Изменение правила'));
  end
  else if Sender = FEditor.CancelButton then
  begin
    FEditor.Visible := False;
    Say('Редактирование отменено.');
  end
  else if (Sender = FEditor.OkButton) or (Sender = DeleteRule) or
          (Sender = MoveUp) or (Sender = MoveDown) then
  begin
    if Sender = FEditor.OkButton then
    begin
      if not FEditor.ReadValues(Values, Error) then
      begin
        Say(Error);
        Exit;
      end;
      FRules.Put(FEditing, Values);
      I := FEditing;
      if I < 0 then I := High(FRules.Rows);
      FEditor.Visible := False;
      Search.Text := '';
    end
    else if Sender = DeleteRule then
    begin
      FRules.Remove(I);
      I := -1;
    end
    else
    begin
      var Dest := I;
      repeat
        if Sender = MoveUp then Dec(Dest) else Inc(Dest);
      until not FRules.Rows[Dest].Comment;
      FRules.Move(I, Dest);
      I := Dest;
    end;
    FDirty := FRules.Diff <> '';
    Say(IfThen(FDirty, 'Черновик. Проверьте изменения через «Сравнить».', 'Нет изменений.'));
    Render(I);
  end
  else if (Sender = Compare) or (Sender = History) then
  begin
    if FReview.Visible then FReview.Visible := False
    else if Sender = History then
    begin
      FAction := 'history';
      FReview.Lines.Assign(FLog);
      if FLog.Count = 0 then FReview.Text := 'За этот сеанс операций ещё не было.';
      FReview.Visible := True;
    end
    else if Tool = stHBA then Run('preview')
    else ShowDiff(nil);
  end
  else if Sender = Revert then
  begin
    if FRules.Token <> '' then
    begin
      if ConfirmNTizginAction('Восстановить прежние правила на ' + Endpoint.Text + '?') then Run('rollback');
    end
    else
    begin
      FRules.Reset;
      FDirty := False;
      Say('Изменения сброшены.');
      Render;
    end;
  end
  else if Sender = Apply then
  begin
    if FRules.Token <> '' then
    begin
      if ConfirmNTizginAction('Доступ проверен? Оставить изменения на ' + Endpoint.Text + '?') then Run('confirm');
    end
    else if ConfirmNTizginAction('Применить изменения на ' + Endpoint.Text + ' · ' + Target + '?') then
      Run('apply');
  end;
  UpdateButtons;
end;

procedure TNTizginToolsPanel.GridKey(Sender: TObject; var Key: Word; var KeyChar: WideChar; Shift: TShiftState);
begin
  if Shift <> [] then Exit;
  case Key of
    vkInsert: HandleCommand(AddRule);
    vkReturn, vkF2: HandleCommand(EditRule);
    vkDelete: HandleCommand(DeleteRule);
    vkF5: HandleCommand(Refresh);
  else Exit;
  end;
  Key := 0;
  KeyChar := #0;
end;

function TNTizginToolsPanel.CanLeave: Boolean;
begin
  if FBusy then Exit(False);
  if FRules.Token <> '' then
    Exit(ConfirmNTizginAction(IfThen(Tool = stFirewall,
      'Без подтверждения сервер отменит изменения по таймеру. Закрыть?',
      'Изменения уже применены. Подтвердить или откатить их можно после повторной загрузки. Закрыть?')));
  Result := not (FDirty or FEditor.Visible) or ConfirmNTizginAction('Закрыть без сохранения черновика?');
end;

end.
