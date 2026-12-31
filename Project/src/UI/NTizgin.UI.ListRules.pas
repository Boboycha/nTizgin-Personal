unit NTizgin.UI.ListRules;

interface

uses
  System.Classes, System.UITypes, FMX.Types, FMX.Forms, FMX.Controls,
  FMX.StdCtrls, FMX.Menus, UniList.Control, UniList.Rules, UniList.RuleEditor;

type
  TListRulesDialog = class(TForm)
  private
    FDefaults: TUniColorRules;
    FEditor: TUniColorRulesEditor;
    FStatus: TLabel;
    FSave: TButton;
    FPreview: TUniListView;
    FOnSave: TNotifyEvent;
    procedure FinishDialog(AResult: TModalResult);
    procedure SaveClick(Sender: TObject);
    procedure CancelClick(Sender: TObject);
    procedure Reset(Sender: TObject);
    procedure Changed(Sender: TObject);
  public
    constructor CreateFor(Source: TUniListView; Defaults: TUniColorRules);
    property OnSave: TNotifyEvent read FOnSave write FOnSave;
    property Preview: TUniListView read FPreview;
  end;

  TListRulesBinding = class(TComponent)
  private
    FList: TUniListView;
    FMenu: TPopupMenu;
    FDefaults: TUniColorRules;
    FFileName: string;
    FOpenTimer: TTimer;
    FEditing: Boolean;
    procedure OpenEditor(Sender: TObject);
    procedure SaveEditor(Sender: TObject);
    procedure Edit(Sender: TObject);
    procedure MouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
      X, Y: Single);
  public
    constructor Attach(AList: TUniListView; Menu: TPopupMenu; Toolbar: TControl);
    destructor Destroy; override;
    procedure Load(const FileName: string);
    procedure Save(Rules: TUniColorRules);
  end;

procedure BindListRules(List: TUniListView; const Key: string;
  Menu: TPopupMenu = nil; Toolbar: TControl = nil);

implementation

uses
  System.SysUtils, System.TypInfo, System.Math, System.Types, System.IOUtils, System.JSON,
  FMX.Layouts, FMX.Graphics, UniList.Types, UniList.Columns, UniList.Items,
  NTizgin.App.Paths, NTizgin.Platform.ContextMenu
  {$IF Defined(MACOS) and not Defined(IOS)}
  , FMX.Platform.Mac, Macapi.AppKit, Macapi.Helpers
  {$ENDIF}
  {$IFDEF MSWINDOWS}, Winapi.Windows{$ENDIF};

procedure CopySample(Source, Dest: TUniListView);
  procedure CardField(const Field, Caption: string);
  begin
    if Field = '' then Exit;
    for var I := 0 to Dest.Columns.Count-1 do
      if SameText(Dest.Columns[I].FieldName, Field) then Exit;
    var Column := Dest.Columns.Add;
    Column.FieldName := Field;
    Column.Caption := Caption;
  end;
begin
  Dest.DesignPreviewMode := dpmNone;
  Dest.Actions.Clear;
  Dest.ThemeName := Source.ThemeName;
  Dest.BackgroundColor := Source.BackgroundColor;
  Dest.CardColor := Source.CardColor;
  Dest.CardHotColor := Source.CardHotColor;
  Dest.CardSelectedColor := Source.CardSelectedColor;
  Dest.HeaderColor := Source.HeaderColor;
  Dest.AlternateRowColor := Source.AlternateRowColor;
  Dest.GridColor := Source.GridColor;
  Dest.TextColor := Source.TextColor;
  Dest.SecondaryTextColor := Source.SecondaryTextColor;
  Dest.AccentColor := Source.AccentColor;
  Dest.ViewMode := Source.ViewMode;
  Dest.CardLayout := Source.CardLayout;
  Dest.CardHeight := Source.CardHeight;
  Dest.CardTemplate.Assign(Source.CardTemplate);
  Dest.Columns.Assign(Source.Columns);
  if Source.ViewMode = uvmCards then
  begin
    if (Dest.Columns.Count = 3) and (Dest.Columns[0].FieldName = 'name')
      and (Dest.Columns[1].FieldName = 'status')
      and (Dest.Columns[2].FieldName = 'latency_ms') then Dest.Columns.Clear;
    CardField(Source.CardTemplate.TitleField, 'Заголовок');
    CardField(Source.CardTemplate.TextField, 'Текст');
    CardField(Source.CardTemplate.DetailField, 'Подробности');
  end;
  Dest.ColorRules.Assign(Source.ColorRules);
  Dest.Items.BeginUpdate;
  try
    Dest.Items.Clear;
    for var I := 0 to Min(100, Source.Items.Count)-1 do
    begin
      var Item := Dest.Items.Add;
      for var Pair in Source.Items[I].Data do
        if Pair.Value.Kind in [tkInteger, tkInt64, tkFloat, tkEnumeration,
          tkString, tkLString, tkWString, tkUString, tkChar, tkWChar] then
          Item.SetField(Pair.Key, Pair.Value);
    end;
  finally
    Dest.Items.EndUpdate;
  end;
end;

constructor TListRulesDialog.CreateFor(Source: TUniListView; Defaults: TUniColorRules);
  function AddButton(const Title: string; Side: TAlignLayout; Bar: TLayout): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := Bar;
    Result.Text := Title;
    Result.Width := 125;
    Result.Margins.Left := 5;
    Result.Align := Side;
  end;
begin
  var HostForm: TCommonCustomForm := Application.MainForm;
  if (Source.Root <> nil) and (Source.Root.GetObject is TCommonCustomForm) then
    HostForm := TCommonCustomForm(Source.Root.GetObject);
  inherited CreateNew(HostForm);
  FDefaults := Defaults;
  Caption := 'Условное форматирование';
  var Area := Screen.WorkAreaRect;
  if HostForm <> nil then
  begin
    var MonitorArea := Screen.DisplayFromForm(HostForm).Workarea;
    if not MonitorArea.IsEmpty then Area := MonitorArea;
  end;
  Position := TFormPosition.Designed;
  ClientWidth := Max(1, Min(1020, Trunc(Area.Width)-48));
  ClientHeight := Max(1, Min(680, Trunc(Area.Height)-96));
  // Center the outer window, including its native title bar, on the originating form.
  var Center := Area.CenterPoint;
  if HostForm <> nil then Center := HostForm.BoundsF.CenterPoint;
  SetBoundsF(EnsureRange(Round(Center.X - Width/2), Ceil(Area.Left),
      Max(Ceil(Area.Left), Floor(Area.Right)-Width)),
    EnsureRange(Round(Center.Y - Height/2), Ceil(Area.Top),
      Max(Ceil(Area.Top), Floor(Area.Bottom)-Height)), Width, Height);
  Fill.Kind := TBrushKind.Solid;
  Fill.Color := Source.BackgroundColor;
  var Bar := TLayout.Create(Self);
  Bar.Parent := Self;
  Bar.Align := TAlignLayout.Bottom;
  Bar.Height := 50;
  Bar.Padding.Rect := RectF(6,8,8,8);
  AddButton('По умолчанию', TAlignLayout.Left, Bar).OnClick := Reset;
  var Cancel := AddButton('Отмена', TAlignLayout.Right, Bar);
  Cancel.OnClick := CancelClick;
  Cancel.Cancel := True;
  FSave := AddButton('Сохранить', TAlignLayout.Right, Bar);
  FSave.OnClick := SaveClick;
  FSave.Default := True;
  FStatus := TLabel.Create(Self);
  FStatus.Parent := Bar;
  FStatus.Align := TAlignLayout.Client;
  FStatus.Margins.Left := 12;
  FStatus.StyledSettings := [];
  FStatus.TextSettings.FontColor := Source.TextColor;
  var Host := THorzScrollBox.Create(Self);
  Host.Parent := Self;
  Host.Align := TAlignLayout.Top;
  Host.Height := 316;
  FPreview := TUniListView.Create(Self);
  FPreview.Parent := Self;
  FPreview.Align := TAlignLayout.Client;
  CopySample(Source, FPreview);
  FEditor := TUniColorRulesEditor.Create(Self);
  FEditor.Parent := Host;
  for var I := 0 to FEditor.ComponentCount-1 do
  begin
    var C := FEditor.Components[I];
    if C is TLabel then
    begin
      TLabel(C).StyledSettings := [];
      TLabel(C).TextSettings.FontColor := Source.TextColor;
    end
    else if C is TCheckBox then
    begin
      TCheckBox(C).StyledSettings := [];
      TCheckBox(C).TextSettings.FontColor := Source.TextColor;
    end;
  end;
  FEditor.OnChange := Changed;
  FEditor.Bind(FPreview);
  Changed(nil);
end;

procedure TListRulesDialog.FinishDialog(AResult: TModalResult);
begin
  ModalResult := AResult;
  {$IF Defined(MACOS) and not Defined(IOS)}
  // End only this dialog's AppKit session without waiting for the next
  // ModalResult poll. The aborted-session path in
  // FMX runs CloseModal and hides the window, preserving the Delphi result.
  var App := TNSApplication.Wrap(TNSApplication.OCClass.sharedApplication);
  var Window := App.modalWindow;
  if (Window <> nil) and
    (NSObjectToID(Window) = NSObjectToID(WindowHandleToPlatform(Handle).Wnd)) then
    App.abortModal;
  {$ENDIF}
end;

procedure TListRulesDialog.SaveClick(Sender: TObject);
begin
  Changed(nil);
  if not FSave.Enabled then Exit;
  try
    if Assigned(FOnSave) then FOnSave(Self);
  except
    on E: Exception do
    begin
      FStatus.Text := 'Не удалось сохранить правила. ' + E.Message;
      FStatus.Hint := FStatus.Text;
      FStatus.ShowHint := True;
      Exit;
    end;
  end;
  FinishDialog(mrOK);
end;

procedure TListRulesDialog.CancelClick(Sender: TObject);
begin
  FinishDialog(mrCancel);
end;

procedure TListRulesDialog.Changed(Sender: TObject);
begin
  FSave.Enabled := FEditor.ErrorText = '';
  if FSave.Enabled then
    FStatus.Text := 'Строк в предпросмотре: ' + FPreview.Items.Count.ToString
  else FStatus.Text := FEditor.ErrorText;
end;

procedure TListRulesDialog.Reset(Sender: TObject);
begin
  FPreview.ColorRules.Assign(FDefaults);
  FEditor.Bind(FPreview);
  Changed(nil);
end;

constructor TListRulesBinding.Attach(AList: TUniListView; Menu: TPopupMenu; Toolbar: TControl);
begin
  inherited Create(AList);
  FList := AList;
  FDefaults := TUniColorRules.Create(Self);
  FDefaults.Assign(AList.ColorRules);
  FMenu := Menu;
  if FMenu = nil then
  begin
    FMenu := TPopupMenu.Create(Self);
    AList.OnMouseUp := MouseUp;
  end;
  var Entry := TMenuItem.Create(FMenu);
  Entry.Text := 'Условное форматирование…';
  Entry.OnClick := Edit;
  FMenu.AddObject(Entry);
  if Toolbar <> nil then
  begin
    var B := TButton.Create(Toolbar);
    B.Parent := Toolbar;
    B.Align := TAlignLayout.Right;
    B.Width := 78;
    B.Margins.Rect := RectF(3,2,2,2);
    B.Text := 'Формат';
    B.Hint := Entry.Text;
    B.ShowHint := True;
    B.OnClick := Edit;
  end;
end;

destructor TListRulesBinding.Destroy;
begin
  FDefaults.Free;
  inherited;
end;

procedure TListRulesBinding.MouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Single);
begin
  if Button <> TMouseButton.mbRight then Exit;
  if (FList.ViewMode = uvmList) and (Y <= FList.ListHeaderHeight) then Exit;
  ShowNTizginContextMenu(FMenu, FList, FList.LocalToScreen(PointF(X,Y)));
end;

procedure TListRulesBinding.Load(const FileName: string);
begin
  if FFileName = FileName then Exit;
  FFileName := FileName;
  FList.ColorRules.Assign(FDefaults);
  if not TFile.Exists(FileName) then Exit;
  var Value := TJSONObject.ParseJSONValue(TFile.ReadAllText(FileName, TEncoding.UTF8));
  try
    if Value is TJSONArray then FList.ColorRules.LoadJSON(TJSONArray(Value));
  finally
    Value.Free;
  end;
end;

procedure TListRulesBinding.Save(Rules: TUniColorRules);
begin
  var Temp := FFileName + TGUID.NewGuid.ToString + '.tmp';
  var Data := Rules.ToJSON;
  try
    TFile.WriteAllText(Temp, Data.ToJSON, TEncoding.UTF8);
    {$IFDEF MSWINDOWS}
    if not MoveFileEx(PChar(Temp), PChar(FFileName),
      MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then RaiseLastOSError;
    {$ELSE}
    if not RenameFile(Temp, FFileName) then RaiseLastOSError;
    {$ENDIF}
  finally
    Data.Free;
    if TFile.Exists(Temp) then TFile.Delete(Temp);
  end;
  FList.ColorRules.Assign(Rules);
end;

procedure TListRulesBinding.Edit(Sender: TObject);
begin
  // Finish dispatching the toolbar MouseUp or menu click before the Cocoa
  // modal loop starts. A timer owned by the binding dies with the source list.
  if FEditing then Exit;
  if FOpenTimer = nil then
  begin
    FOpenTimer := TTimer.Create(Self);
    FOpenTimer.Enabled := False;
    FOpenTimer.Interval := 1;
    FOpenTimer.OnTimer := OpenEditor;
  end;
  FOpenTimer.Enabled := True;
end;

procedure TListRulesBinding.SaveEditor(Sender: TObject);
begin
  Save(TListRulesDialog(Sender).Preview.ColorRules);
end;

procedure TListRulesBinding.OpenEditor(Sender: TObject);
begin
  FOpenTimer.Enabled := False;
  if FEditing or (csDestroying in FList.ComponentState) then Exit;
  FEditing := True;
  try
    var Dialog := TListRulesDialog.CreateFor(FList, FDefaults);
    try
      Dialog.OnSave := SaveEditor;
      Dialog.ShowModal;
    finally
      Dialog.Free;
    end;
  finally
    FEditing := False;
  end;
end;

procedure BindListRules(List: TUniListView; const Key: string;
  Menu: TPopupMenu; Toolbar: TControl);
begin
  if List = nil then Exit;
  var Binding: TListRulesBinding := nil;
  for var I := 0 to List.ComponentCount-1 do
    if List.Components[I] is TListRulesBinding then
      Binding := TListRulesBinding(List.Components[I]);
  if Binding = nil then Binding := TListRulesBinding.Attach(List, Menu, Toolbar);
  try
    if (Key = '') or Key.Contains('/') or Key.Contains('\') or Key.Contains(':') then
      raise EArgumentException.Create('Недопустимое имя списка');
    Binding.Load(NTizginConfigFile('list-rules-' + Key + '.json'));
  except
    // A broken optional preference must not prevent the pane from opening.
    List.ColorRules.Assign(Binding.FDefaults);
  end;
end;

end.
