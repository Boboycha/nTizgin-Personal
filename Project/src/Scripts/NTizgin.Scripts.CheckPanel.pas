unit NTizgin.Scripts.CheckPanel;

interface

uses System.Classes, System.Threading, FMX.Types, FMX.Layouts, FMX.StdCtrls,
  FMX.Forms, FMX.Menus, UniList.Control, nbCodeEditor, nbTextDocument,
  NTizgin.Scripts.CheckTypes, NTizgin.Scripts.Diagnostics, NTizgin.Scripts.Model;

type
  TPrepareCheck = function: Boolean of object;
  TReadBindings = function(out Values: TScriptBindings): Boolean of object;

  TScriptCheckPanel = class(TLayout)
  private
    FEditor: TnbCodeEditor;
    FDocument: TnbTextDocument;
    FRead: TReadBindings;
    FPrepare: TPrepareCheck;
    FTimer: TTimer;
    FJob: IFuture<TScriptReport>;
    FGeneration, FStarted: Integer;
    FGrid: TUniListView;
    FStatus, FRun, FMore, FHelp: TButton;
    FGuide: TForm;
    FMenu: TPopupMenu;
    FReport, FEditorReport: TScriptReport;
    FChecked: string;
    procedure Changed(Sender: TObject; Changes: TnbTextDocumentChanges);
    procedure Tick(Sender: TObject);
    procedure ClickButton(Sender: TObject);
    procedure Manage(Sender: TObject);
    procedure Render(const Report: TScriptReport);
    procedure Expand(Show: Boolean);
    procedure Jump(Index: Integer);
  public
    constructor Attach(Host: TLayout; Editor: TnbCodeEditor);
    destructor Destroy; override;
    procedure InvalidateCheck;
    function Preflight(const Body: string; var Targets: TNTizginScriptRunContextArray): Boolean;
    property PrepareCheck: TPrepareCheck read FPrepare write FPrepare;
    property ReadBindings: TReadBindings read FRead write FRead;
  end;

implementation

uses System.SysUtils, System.StrUtils, System.IOUtils, System.Math, System.Types,
  FMX.Memo, FMX.ListBox, FMX.Platform, System.Rtti, System.UITypes, FMX.Dialogs, FMX.Controls, UniList.Items, UniList.Columns, UniList.Types,
  UniList.Rules, NTizgin.Platform.Confirmation, NTizgin.Platform.ContextMenu,
  NTizgin.Scripts.RuleFiles;

{$R ScriptChecks.res}

type
  TCheckGuide = class(TForm)
  private
    FFiles: TListBox;
    FText: TMemo;
    FInstall, FCopy, FSave: TButton;
    FSource: string;
    procedure SelectFile(Sender: TObject);
    procedure ActionClick(Sender: TObject);
  public
    constructor CreateGuide(Panel: TScriptCheckPanel);
  end;

const
  FirstRule = 2;
  GuideResources: array[0..5] of string = ('NT_CHECK_HELP','NT_CHECK_AI','NT_CHECK_PG',
    'NT_CHECK_HA','NT_CHECK_BASH','NT_CHECK_SQL');
  GuideFiles: array[0..5] of string = ('README.md','ai-prompt.txt','postgres-network.json',
    'haproxy.json','bash-review.json','sql-review.json');

constructor TCheckGuide.CreateGuide(Panel: TScriptCheckPanel);
var Bar: TLayout;
  function AddButton(const Caption: string; W: Single): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := Bar;
    Result.Position.X := Bar.Width;
    Result.Align := TAlignLayout.Left;
    Result.Width := W;
    Result.Text := Caption;
    Result.Margins.Right := 6;
    Result.OnClick := ActionClick;
  end;
begin
  inherited CreateNew(Panel);
  Caption := 'Проверки скриптов · Справка и файлы';
  Position := TFormPosition.MainFormCenter;
  Width := 840;
  Height := 540;
  Constraints.MinWidth := 600;
  Constraints.MinHeight := 300;
  Padding.Rect := RectF(10,10,10,10);
  Bar := TLayout.Create(Self);
  Bar.Parent := Self;
  Bar.Align := TAlignLayout.Bottom;
  Bar.Height := 34;
  Bar.Margins.Top := 8;
  FInstall := AddButton('Подключить',145);
  FCopy := AddButton('Копировать',155);
  FSave := AddButton('Сохранить в файл…',165);
  AddButton('Закрыть',98).Align := TAlignLayout.Right;
  FFiles := TListBox.Create(Self);
  FFiles.Parent := Self;
  FFiles.Align := TAlignLayout.Left;
  FFiles.Width := 202;
  FFiles.Margins.Right := 8;
  FFiles.ItemHeight := 36;
  FFiles.Items.Add('Инструкция');
  FFiles.Items.Add('Инструкция для ИИ');
  for var I := FirstRule to High(GuideFiles) do FFiles.Items.Add(GuideFiles[I]);
  FText := TMemo.Create(Self);
  FText.Parent := Self;
  FText.Align := TAlignLayout.Client;
  FText.ReadOnly := True;
  FText.WordWrap := True;
  FFiles.ItemIndex := 0;
  FFiles.OnChange := SelectFile;
  SelectFile(nil);
end;

procedure TCheckGuide.SelectFile(Sender: TObject);
begin
  var I := FFiles.ItemIndex;
  FInstall.Enabled := False;
  if (I < 0) or (I > High(GuideFiles)) then Exit;
  var Stream := TResourceStream.Create(HInstance,GuideResources[I],PChar(10));
  try
    var Bytes: TBytes;
    SetLength(Bytes,Stream.Size);
    Stream.ReadBuffer(Bytes[0],Length(Bytes));
    FSource := TEncoding.UTF8.GetString(Bytes).TrimLeft([#$FEFF]);
  finally
    Stream.Free;
  end;
  FText.Text := FSource;
  FText.SelStart := 0;
  FText.GoToTextBegin;
  FInstall.Visible := I >= FirstRule;
  if I = 1 then FCopy.Text := 'Копировать для ИИ' else FCopy.Text := 'Копировать';
  if I < FirstRule then Exit;
  FInstall.Text := 'Подключить';
  for var Path in TScriptRuleFiles.Files do
    if SameText(TPath.GetFileName(Path),'rules-' + GuideFiles[I]) then
    begin
      FInstall.Text := 'Уже подключён';
      Exit;
    end;
  FInstall.Enabled := True;
end;

procedure TCheckGuide.ActionClick(Sender: TObject);
var Clipboard: IFMXClipboardService;
begin
  try
    var I := FFiles.ItemIndex;
    if Sender = FCopy then
    begin
      if not TPlatformServices.Current.SupportsPlatformService(IFMXClipboardService,Clipboard) then
        raise Exception.Create('Буфер обмена недоступен.');
      Clipboard.SetClipboard(TValue.From<string>(FSource));
    end
    else if Sender = FSave then
    begin
      if I < 0 then Exit;
      var D := TSaveDialog.Create(nil);
      try
        D.FileName := GuideFiles[I];
        D.Options := D.Options + [TOpenOption.ofOverwritePrompt];
        D.DefaultExt := TPath.GetExtension(GuideFiles[I]).Substring(1);
        case I of
          0: D.Filter := 'Markdown|*.md';
          1: D.Filter := 'Текст|*.txt';
        else D.Filter := 'JSON|*.json';
        end;
        if D.Execute then TFile.WriteAllBytes(D.FileName,TEncoding.UTF8.GetBytes(FSource));
      finally
        D.Free;
      end;
    end
    else if Sender = FInstall then
    begin
      if I < FirstRule then Exit;
      var Temp := TPath.GetTempFileName;
      try
        TFile.WriteAllBytes(Temp,TEncoding.UTF8.GetBytes(FSource));
        TScriptRuleFiles.ImportFile(Temp);
      finally
        TFile.Delete(Temp);
      end;
      SelectFile(nil);
      TScriptCheckPanel(Owner).InvalidateCheck;
    end
    else Hide;
  except
    on E: Exception do ShowMessage(E.Message);
  end;
end;

type
  TIssueGrid = class(TUniListView)
    procedure DoItemDoubleClick(const AItemIndex: Integer); override;
  end;

procedure TIssueGrid.DoItemDoubleClick(const AItemIndex: Integer);
begin
  if (AItemIndex >= 0) and (AItemIndex < Items.Count) then
    TScriptCheckPanel(Owner).Jump(StrToIntDef(Items[AItemIndex].ID,-1));
end;

// The task captures only copied input. It never dereferences an editor or a form.
function StartInspection(const Text: string; const Bindings: TScriptBindings;
  HaveValues: Boolean): IFuture<TScriptReport>;
begin
  var Body := Text;
  var Values := Copy(Bindings);
  var Known := HaveValues;
  Result := TTask.Future<TScriptReport>(
    function: TScriptReport
    begin
      try
        Result := InspectScript(Body,Values,Known);
      except
        on E: Exception do Result := [TScriptIssue.Create(siError,0,0,'Проверки',
          'Не удалось выполнить диагностику. Проверьте установленные наборы.')];
      end;
    end);
end;

constructor TScriptCheckPanel.Attach(Host: TLayout; Editor: TnbCodeEditor);
var Bar: TLayout;
  function Button(const Caption: string; W: Single; Side: TAlignLayout): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := Bar;
    Result.Align := Side;
    Result.Width := W;
    Result.Margins.Right := 3;
    Result.Text := Caption;
    Result.OnClick := ClickButton;
  end;
  procedure Col(const Key, Caption: string; W: Single);
  begin
    var C := FGrid.Columns.Add;
    C.FieldName := Key;
    C.Caption := Caption;
    C.Sortable := False;
    C.ReadOnly := True;
    if W > 0 then C.Width := W else C.WidthMode := ucwmFill;
  end;
begin
  inherited Create(Host);
  Parent := Host;
  Align := TAlignLayout.Bottom;
  FEditor := Editor;
  FDocument := Editor.Document;
  Bar := TLayout.Create(Self);
  Bar.Parent := Self;
  Bar.Align := TAlignLayout.Top;
  Bar.Height := 30;
  FRun := Button('Проверить',98,TAlignLayout.Left);
  FHelp := Button('?',30,TAlignLayout.Right);
  FHelp.Hint := 'Инструкция и готовые файлы проверок';
  FHelp.ShowHint := True;
  FMore := Button('Правила ▾',94,TAlignLayout.Right);
  FStatus := Button('Диагностика',120,TAlignLayout.Client);
  FMenu := TPopupMenu.Create(Self);
  FGrid := TIssueGrid.Create(Self);
  FGrid.Parent := Self;
  FGrid.Align := TAlignLayout.Client;
  FGrid.ViewMode := uvmList;
  FGrid.Actions.Clear;
  FGrid.Columns.Clear;
  FGrid.ContentPadding := 0;
  FGrid.ListRowHeight := 28;
  FGrid.ListHeaderHeight := 26;
  Col('level','Уровень',102);
  Col('loc','Стр.',64);
  Col('message','Сообщение',0);
  Col('code','Код',110);
  for var K := 0 to 1 do
  begin
    var Rule := FGrid.ColorRules.Add;
    Rule.FieldName := 'mark' + K.ToString;
    Rule.Operator := ucroIsNotEmpty;
    Rule.UseThemeColors := True;
    Rule.UseBackgroundColor := True;
    if K = 0 then Rule.ThemeTone := ucrttDanger else Rule.ThemeTone := ucrttWarning;
  end;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.OnTimer := Tick;
  FDocument.Subscribe(Changed);
  Expand(False);
  InvalidateCheck;
end;

destructor TScriptCheckPanel.Destroy;
begin
  FreeAndNil(FGuide);
  if Assigned(FTimer) then FTimer.Enabled := False;
  if Assigned(FDocument) then FDocument.Unsubscribe(Changed);
  inherited;
end;

procedure TScriptCheckPanel.Changed(Sender: TObject; Changes: TnbTextDocumentChanges);
begin
  if Changes * [dcMetadata,dcContent] <> [] then InvalidateCheck;
end;

procedure TScriptCheckPanel.InvalidateCheck;
begin
  Inc(FGeneration);
  FChecked := '';
  FTimer.Enabled := False;
  FTimer.Interval := 650;
  FTimer.Enabled := True;
  FGrid.Enabled := False;
  FStatus.Text := 'Ожидание…';
end;

procedure TScriptCheckPanel.Tick(Sender: TObject);
var Values: TScriptBindings;
begin
  if Assigned(FJob) then
  begin
    if not (FJob.Status in [TTaskStatus.Completed,TTaskStatus.Canceled,TTaskStatus.Exception]) then Exit;
    var Job := FJob;
    FJob := nil;
    if FGeneration = FStarted then
    begin
      FTimer.Enabled := False;
      if Job.Status <> TTaskStatus.Completed then
      begin
        FStatus.Text := 'Проверка прервана';
        Exit;
      end;
      FChecked := FDocument.Text;
      FEditorReport := Job.Value;
      Render(FEditorReport);
      Exit;
    end;
  end;
  FTimer.Enabled := False;
  if FDocument.Text.Trim = '' then
  begin
    Render(nil);
    FStatus.Text := 'Нет кода';
    Exit;
  end;
  try
    var HaveValues := Assigned(FRead) and FRead(Values);
    FStarted := FGeneration;
    FStatus.Text := 'Проверяю…';
    FJob := StartInspection(FDocument.Text,Values,HaveValues);
    FTimer.Interval := 100;
    FTimer.Enabled := True;
  except
    FStatus.Text := 'Проверка недоступна';
  end;
end;

procedure TScriptCheckPanel.Expand(Show: Boolean);
begin
  FGrid.Visible := Show;
  if Show then Height := EnsureRange(ParentControl.Height * 0.44,90.0,200.0)
  else Height := 30;
end;

procedure TScriptCheckPanel.Render(const Report: TScriptReport);
const Names: array[TScriptIssueLevel] of string = ('Ошибка','Внимание','Справка');
begin
  FReport := Report;
  FGrid.Enabled := True;
  var Errors := 0;
  var Warnings := 0;
  FGrid.Items.BeginUpdate;
  try
    FGrid.Items.Clear;
    for var I := 0 to High(Report) do
    begin
      var Issue := Report[I];
      if Issue.Level = siError then Inc(Errors);
      if Issue.Level = siWarning then Inc(Warnings);
      var Item := FGrid.Items.Add;
      Item.ID := I.ToString;
      Item.SetField('level',Names[Issue.Level]);
      Item.SetField('mark'+Ord(Issue.Level).ToString,'1');
      if Issue.Line > 0 then Item.SetField('loc',Issue.Line.ToString+':'+Issue.Column.ToString);
      Item.SetField('code',Issue.Code);
      Item.SetField('message',Issue.MessageText);
    end;
  finally
    FGrid.Items.EndUpdate;
  end;
  if Length(Report) = 0 then FStatus.Text := 'Ошибок не найдено'
  else if (Length(Report) = 1) and (Report[0].Code = 'ShellCheck') then FStatus.Text := 'Bash не проверен'
  else FStatus.Text := Format('Ошибки %d · Предупреждения %d · Всего %d',[Errors,Warnings,Length(Report)]);
  if FDocument.Modified then FStatus.Text := FStatus.Text + ' · Несохранённый текст';
  FStatus.Hint := FStatus.Text;
  FStatus.ShowHint := True;
end;

procedure TScriptCheckPanel.Jump(Index: Integer);
begin
  if (Index < 0) or (Index > High(FReport)) or not FGrid.Enabled then Exit;
  var Issue := FReport[Index];
  if Issue.Line <= 0 then Exit;
  var Text := FDocument.Text;
  var P := 1;
  for var I := 2 to Issue.Line do
  begin
    P := Pos(#10,Text,P);
    if P = 0 then Exit;
    Inc(P);
  end;
  var Last := Pos(#10,Text,P);
  if Last = 0 then Last := Length(Text)+1;
  FEditor.SetFocus;
  FEditor.SelStart := P-1;
  FEditor.SelLength := Last-P;
  FEditor.EnsureCaretVisible;
end;

procedure TScriptCheckPanel.ClickButton(Sender: TObject);
  procedure Entry(const Caption, FileName: string);
  begin
    var M := TMenuItem.Create(FMenu);
    M.Text := Caption;
    M.TagString := FileName;
    M.OnClick := Manage;
    FMenu.AddObject(M);
  end;
begin
  if Sender = FHelp then
  begin
    if FGuide = nil then FGuide := TCheckGuide.CreateGuide(Self);
    TCheckGuide(FGuide).SelectFile(nil);
    FGuide.Show;
    FGuide.BringToFront;
  end
  else if Sender = FMore then
  begin
    while FMenu.ItemsCount > 0 do FMenu.Items[0].Free;
    Entry('Загрузить проверки из файла…','');
    for var Path in TScriptRuleFiles.Files do
      Entry('Удалить · ' + TPath.GetFileNameWithoutExtension(Path).Substring(6),TPath.GetFileName(Path));
    ShowNTizginContextMenu(FMenu,FMore,FMore.LocalToScreen(PointF(0,FMore.Height)));
  end
  else if Sender = FStatus then Expand(not FGrid.Visible)
  else
  begin
    if Assigned(FPrepare) and not FPrepare() then Exit;
    Expand(True);
    InvalidateCheck;
    Tick(nil);
  end;
end;

procedure TScriptCheckPanel.Manage(Sender: TObject);
begin
  try
    var FileName := TMenuItem(Sender).TagString;
    if FileName = '' then
    begin
      var D := TOpenDialog.Create(nil);
      try
        D.Filter := 'Проверки nTizgin (*.json)|*.json';
        if not D.Execute then Exit;
        TScriptRuleFiles.ImportFile(D.FileName);
      finally
        D.Free;
      end;
    end
    else if ConfirmNTizginAction('Удалить из nTizgin набор ' + FileName + '?') then
      TScriptRuleFiles.Uninstall(FileName)
    else Exit;
    ClickButton(FRun);
  except
    on E: Exception do ShowMessage(E.Message);
  end;
end;

function TScriptCheckPanel.Preflight(const Body: string; var Targets: TNTizginScriptRunContextArray): Boolean;
var Accepted: TNTizginScriptRunContextArray;
    Report: TScriptReport;
begin
  Result := False;
  var Normalized := Body.Replace(#13#10,#10).Replace(#13,#10);
  if Normalized <> FDocument.Text then
  begin
    ShowMessage('Код на диске изменился. Откройте скрипт заново.');
    Exit;
  end;
  if (ScriptLanguage(Body) = 'shell') and (FChecked <> Normalized) then
  begin
    if FJob = nil then Tick(nil);
    ShowMessage('Идёт проверка скрипта. Повторите запуск после проверки.');
    Exit;
  end;
  for var I in FEditorReport do
    if (FChecked = Normalized) and I.Code.StartsWith('SC') and (I.Level = siError) then
    begin
      Render(FEditorReport);
      Expand(True);
      ShowMessage('ShellCheck обнаружил ошибки. Исправьте их перед запуском.');
      Exit;
    end;
  try
    CheckBeforeRun(Body,Targets,Accepted,Report);
  except
    on E: Exception do
    begin
      ShowMessage('Проверка не завершена. ' + E.Message);
      Exit;
    end;
  end;
  if Length(Accepted)<Length(Targets) then
  begin
    Render(Report);
    Expand(True);
    if Length(Accepted)=0 then
    begin
      ShowMessage('Есть ошибки. Откройте диагностику скрипта.');
      Exit;
    end;
    var Detail := '';
    for var I in Report do
      if (I.Level = siError) and (Length(Detail) < 360) then
        Detail := Detail + sLineBreak + I.MessageText;
    if not ConfirmNTizginAction(Format('Готовы %d из %d. Запустить только на этих серверах?',
      [Length(Accepted),Length(Targets)]) + Detail) then Exit;
  end;
  Targets := Accepted;
  Result := True;
end;

end.
