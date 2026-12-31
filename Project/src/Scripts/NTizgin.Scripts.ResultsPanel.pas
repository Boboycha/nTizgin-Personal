unit NTizgin.Scripts.ResultsPanel;

interface

uses
  System.Types, System.Classes, System.SysUtils, System.UITypes, FMX.Types, FMX.Controls,
  FMX.Objects, FMX.Layouts, FMX.StdCtrls, FMX.ListBox, FMX.Edit, FMX.Memo,
  UniList.RuleEditor, UniList.Editors, UniList.Control, NTizgin.Scripts.Results, NTizgin.Scripts.RunModel;

type
  TReportSave = procedure(const Definition: string) of object;
  TScriptResultsPanel = class(TRectangle)
  private
    Schema: TReportLayout;
    Grid: TUniListView;
    Title, Status: TLabel;
    Editor: TLayout;
    FilterBar: TUniFilterBar;
    RulesEditor: TUniHighlightEditor;
    Palette: TUniColorRulesEditor;
    RuleGrid: TUniListView;
    RuleHost: THorzScrollBox;
    ExportButton, FormatButton: TButton;
    Mode, Field, Kind: TComboBox;
    Example, Diagnostics: TMemo;
    Path, Heading, ColWidth, Search: TEdit;
    Shown: TCheckBox;
    Save, Issues, SwitchFormat: TButton;
    OriginalFormat, CurrentFormat: string;
    SavedTargets: TScriptTargetSnapshotArray;
    UsingOriginal: Boolean;
    Loading: Boolean;
    FieldsPath: string;
    procedure ToggleRules(Sender: TObject);
    procedure RulesChanged(Sender: TObject);
    procedure UpdateRuleControls;
    procedure MapRules(const Layout: TReportLayout);
    procedure ResetFilters(Sender: TObject);
    procedure UpdateCount(Sender: TObject);
    procedure ToggleFormat(Sender: TObject);
    procedure DrawTable(const Definition: string; const Targets: TScriptTargetSnapshotArray);
    procedure ClearFormats;
    procedure ChangeKind(Sender: TObject);
    procedure ReadColumn;
    procedure SelectColumn(Sender: TObject);
    procedure ReloadFields(Index: Integer);
    procedure MoveColumn(Sender: TObject);
    procedure ChangeMode(Sender: TObject);
    procedure Preview(Sender: TObject);
    procedure Detect(Sender: TObject);
    procedure Apply(Sender: TObject);
    procedure Dismiss(Sender: TObject);
    procedure ExportCsv(Sender: TObject);
    procedure Filter(Sender: TObject);
    procedure ToggleIssues(Sender: TObject);
    procedure Render(Report: TScriptReport);
    procedure BuildPreview(Discover: Boolean);
  public
    OnSave: TReportSave;
    constructor Create(AOwner: TComponent); override;
    procedure Colors(Bg, Surface, Text, Accent: TAlphaColor; const Theme: string);
    procedure Configure(const Definition, Sample: string);
    procedure Display(const Run: TScriptRunSnapshot; const Targets: TScriptTargetSnapshotArray);
    procedure WriteCsv(const FileName: string);
    property Table: TUniListView read Grid;
  end;

implementation

uses
  System.Math, System.JSON, System.UIConsts, FMX.Graphics, UniList.Types, UniList.Columns,
  FMX.Dialogs, NTizgin.Formatter.CSV, UniList.Items, UniList.Rules;

constructor TScriptResultsPanel.Create(AOwner: TComponent);
var Bar: TLayout;
  function Line(Container: TControl; H: Single): TLayout;
  begin
    Result := TLayout.Create(Self);
    Result.Parent := Container;
    Result.Height := H;
    Result.Position.Y := 10000;
    Result.Align := TAlignLayout.Top;
    Result.Margins.Bottom := 6;
  end;

  procedure Place(C: TControl; W: Single);
  begin
    C.Parent := Bar;
    C.Width := Abs(W);
    if W = 0 then C.Align := TAlignLayout.Client
    else if W < 0 then
    begin
      C.Position.X := -1;
      C.Align := TAlignLayout.Right;
      C.Margins.Left := 6;
    end
    else
    begin
      C.Position.X := 10000;
      C.Align := TAlignLayout.Left;
      C.Margins.Right := 6;
    end;
  end;

  function Btn(const S: string; W: Single; Click: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(Self);
    Place(Result,W);
    Result.Text := S;
    Result.OnClick := Click;
  end;

  function Input(const Hint: string; W: Single): TEdit;
  begin
    Result := TEdit.Create(Self);
    Place(Result,W);
    Result.TextPrompt := Hint;
    Result.Hint := Hint;
    Result.ShowHint := True;
  end;

  function Choice(W: Single): TComboBox;
  begin
    Result := TComboBox.Create(Self);
    Place(Result,W);
  end;
begin
  inherited;
  Loading := True;
  Visible := False;
  Align := TAlignLayout.Contents;
  Stroke.Kind := TBrushKind.None;
  Padding.Rect := TRectF.Create(12,12,12,12);
  Bar := Line(Self,32);
  Btn('Закрыть',-100,Dismiss);
  ExportButton := Btn('CSV',-70,ExportCsv);
  ExportButton.Visible := False;
  Save := Btn('Применить',-120,Apply);
  FormatButton := Btn('Условное форматирование',-220,ToggleRules);
  FormatButton.Visible := False;
  SwitchFormat := Btn('Формат запуска',-172,ToggleFormat);
  SwitchFormat.Visible := False;
  Title := TLabel.Create(Self);
  Place(Title,0);
  Title.StyledSettings := [];
  Title.TextSettings.Font.Size := 16;

  RuleGrid := TUniListView.Create(Self);
  RuleGrid.ViewMode := uvmList;
  RuleGrid.DesignPreviewMode := dpmNone;
  RuleHost := THorzScrollBox.Create(Self);
  RuleHost.Parent := Self;
  RuleHost.Position.Y := 10000;
  RuleHost.Align := TAlignLayout.Top;
  RuleHost.Height := 316;
  RuleHost.Visible := False;
  Palette := TUniColorRulesEditor.Create(Self);
  Palette.Parent := RuleHost;
  Palette.OnChange := RulesChanged;
  Editor := Line(Self,232);
  Bar := Line(Editor,30);
  Mode := Choice(160);
  Mode.Name := 'OutputMode';
  Mode.Items.Add('Обычный текст');
  Mode.Items.Add('JSON');
  Mode.Items.Add('JSON Lines');
  Mode.OnChange := ChangeMode;
  Btn('Определить поля',-152,Detect);
  Path := Input('Массив строк, например disks[] · корень оставьте пустым',0);
  Path.Name := 'RowPath';
  Bar := Line(Editor,82);
  Example := TMemo.Create(Self);
  Place(Example,0);
  Example.WordWrap := False;

  Bar := Line(Editor,30);
  Btn('←',38,MoveColumn).Tag := -1;
  Btn('→',38,MoveColumn).Tag := 1;
  Shown := TCheckBox.Create(Self);
  Place(Shown,-112);
  Shown.Text := 'Показывать';
  Shown.OnChange := Preview;
  Field := Choice(0);
  Field.Name := 'ColumnPath';
  Field.OnChange := SelectColumn;
  Bar := Line(Editor,30);
  Kind := Choice(170);
  for var S in ['Текст','Число','Процент','Байты → GiB','Байты → MiB'] do Kind.Items.Add(S);
  Kind.OnChange := ChangeKind;
  ColWidth := Input('Ширина, px',-104);
  Heading := Input('Заголовок колонки',0);
  Heading.Name := 'ColumnTitle';
  Bar := Line(Editor,30);
  Btn('Предпросмотр',-142,Preview);
  RulesEditor := TUniHighlightEditor.Create(Self);
  Place(RulesEditor,0);
  RulesEditor.OnChange := Preview;
  for var E in [Heading,ColWidth] do E.OnChangeTracking := Preview;
  Bar := Line(Self,30);
  Issues := Btn('Диагностика',-160,ToggleIssues);
  Search := Input('Поиск по таблице',0);
  Search.Name := 'ReportSearch';
  Search.OnChangeTracking := Filter;
  FilterBar := TUniFilterBar.Create(Self);
  FilterBar.Parent := Self;
  FilterBar.Position.Y := 10000;
  FilterBar.Align := TAlignLayout.Top;
  FilterBar.Margins.Bottom := 6;
  FilterBar.OnChange := UpdateCount;
  FilterBar.OnReset := ResetFilters;
  FilterBar.Visible := False;
  Status := TLabel.Create(Self);
  Status.Parent := Self;
  Status.StyledSettings := [];
  Status.Height := 32;
  Status.Align := TAlignLayout.Bottom;
  Diagnostics := TMemo.Create(Self);
  Diagnostics.Parent := Self;
  Diagnostics.Align := TAlignLayout.Bottom;
  Diagnostics.ReadOnly := True;
  Diagnostics.Visible := False;
  Diagnostics.Height := 100;
  Grid := TUniListView.Create(Self);
  Grid.Parent := Self;
  Grid.Align := TAlignLayout.Client;
  Grid.ViewMode := uvmList;
  Grid.ListRowHeight := 32;
  Grid.DesignPreviewMode := dpmNone;
  Grid.OnSearchChanged := UpdateCount;
  Loading := False;
end;

procedure TScriptResultsPanel.Colors(Bg, Surface, Text, Accent: TAlphaColor; const Theme: string);
begin
  Fill.Color := Bg;
  Title.TextSettings.FontColor := Text;
  Status.TextSettings.FontColor := Text;
  RulesEditor.SetTextColor(Text);
  RuleGrid.ThemeName := Theme;
  RuleGrid.CardColor := Surface;
  RuleGrid.TextColor := Text;
  RuleGrid.AccentColor := Accent;
  for var I := 0 to Palette.ComponentCount-1 do
  begin
    var C := Palette.Components[I];
    if C is TLabel then
    begin
      TLabel(C).StyledSettings := [];
      TLabel(C).TextSettings.FontColor := Text;
    end
    else if C is TCheckBox then
    begin
      TCheckBox(C).StyledSettings := [];
      TCheckBox(C).TextSettings.FontColor := Text;
    end;
  end;
  Shown.StyledSettings := [];
  Shown.TextSettings.FontColor := Text;
  Grid.ThemeName := Theme;
  Grid.BackgroundColor := Bg;
  Grid.CardColor := Surface;
  Grid.HeaderColor := Surface;
  Grid.AlternateRowColor := Surface;
  Grid.TextColor := Text;
  Grid.SecondaryTextColor := Text;
  Grid.AccentColor := Accent;
end;

procedure LoadRules(Rules: TUniColorRules; const Definition: string);
begin
  if Definition = '' then
  begin
    Rules.Clear;
    Exit;
  end;
  var Arr := TJSONObject.ParseJSONValue(Definition);
  try
    if not (Arr is TJSONArray) then raise EConvertError.Create('Неверные правила подсветки.');
    Rules.LoadJSON(TJSONArray(Arr));
  finally Arr.Free; end;
end;

// Report definitions use JSON paths. Only the rendered table uses positional keys.
procedure TScriptResultsPanel.MapRules(const Layout: TReportLayout);
  function FindKey(const Path: string; Input: Boolean): string;
  begin
    Result := '';
    for var I := 0 to High(Layout.Columns) do
      if (Layout.Columns[I].Path=Path) and Layout.Columns[I].Visible then
      begin
        Result := 'c'+I.ToString;
        if Input then
          for var J := 0 to Grid.Columns.Count-1 do
            if (Grid.Columns[J].FieldName=Result) and (Grid.Columns[J].HighlightField<>'') then
              Exit(Grid.Columns[J].HighlightField);
        Exit;
      end;
  end;
begin
  Grid.ColorRules.BeginUpdate;
  try
    Grid.ColorRules.Clear;
    for var I := 0 to RuleGrid.ColorRules.Count-1 do
    begin
      var Rule := RuleGrid.ColorRules[I];
      var SourceKey := FindKey(Rule.FieldName,True);
      if SourceKey = '' then Continue;
      var TargetKey := '';
      if (Rule.Scope=ucrsCell) and (Rule.TargetColumn<>'') then
      begin
        TargetKey := FindKey(Rule.TargetColumn,False);
        if TargetKey='' then Continue;
      end;
      var Dest := Grid.ColorRules.Add;
      Dest.Assign(Rule);
      Dest.FieldName := SourceKey;
      Dest.TargetColumn := TargetKey;
    end;
  finally Grid.ColorRules.EndUpdate; end;
end;

procedure TScriptResultsPanel.UpdateRuleControls;
begin
  FormatButton.Visible := Save.Visible and (Mode.ItemIndex>0) and (Length(Schema.Columns)>0);
  RulesEditor.Visible := Schema.ColorRulesJSON='';
  if RuleHost.Visible then FormatButton.Text := 'К колонкам'
  else FormatButton.Text := 'Условное форматирование';
end;

procedure TScriptResultsPanel.ToggleRules(Sender: TObject);
begin
  if RuleHost.Visible then
  begin
    if Palette.ErrorText<>'' then
    begin
      Status.Text := Palette.ErrorText;
      Exit;
    end;
    RuleHost.Visible := False;
    Editor.Visible := True;
    Palette.Bind(nil);
    SelectColumn(nil);
    Preview(nil);
    Exit;
  end;
  Preview(nil);
  RuleGrid.Columns.BeginUpdate;
  try
    RuleGrid.Columns.Clear;
    for var C in Schema.Columns do
    begin
      var Col := RuleGrid.Columns.Add;
      Col.FieldName := C.Path;
      Col.Caption := C.Caption;
      Col.Highlight := C.Highlight;
    end;
    LoadRules(RuleGrid.ColorRules,Schema.ColorRulesJSON);
    ExpandColumnHighlights(RuleGrid);
  finally RuleGrid.Columns.EndUpdate; end;
  Editor.Visible := False;
  RuleHost.Visible := True;
  Palette.Bind(RuleGrid);
  UpdateRuleControls;
end;

procedure TScriptResultsPanel.RulesChanged(Sender: TObject);
begin
  if Loading or not RuleHost.Visible then Exit;
  if Palette.ErrorText<>'' then
  begin
    Status.Text := Palette.ErrorText;
    Exit;
  end;
  Status.Text := 'Предпросмотр · правила применяются сверху вниз. Нажмите «Применить» для сохранения.';
  if not Palette.Modified then Exit;
  var Rules := RuleGrid.ColorRules.ToJSON;
  try
    if Rules.Count=0 then Schema.ColorRulesJSON := ''
    else Schema.ColorRulesJSON := Rules.ToJSON;
  finally Rules.Free; end;
  for var I := 0 to High(Schema.Columns) do
    Schema.Columns[I].Highlight := Default(TUniHighlight);
  Grid.Columns.BeginUpdate;
  try
    for var I := 0 to Grid.Columns.Count-1 do
      with Grid.Columns[I].Highlight do
        if (Warn <> '') or (Danger <> '') then
          Grid.Columns[I].Highlight := Default(TUniHighlight);
  finally Grid.Columns.EndUpdate; end;
  MapRules(Schema);
end;

procedure TScriptResultsPanel.ChangeKind(Sender: TObject);
begin
  if not Loading then RulesEditor.SetTextMode(Kind.ItemIndex = Ord(rfText));
end;

procedure TScriptResultsPanel.ReadColumn;
var I: Integer;
begin
  I := Field.ItemIndex;
  if (I < 0) or (I > High(Schema.Columns)) then Exit;
  with Schema.Columns[I] do
  begin
    Caption := Heading.Text.Trim;
    Width := StrToIntDef(ColWidth.Text,0);
    Visible := Shown.IsChecked;
    Kind := TReportFormat(Self.Kind.ItemIndex);
    if not RuleHost.Visible and (Schema.ColorRulesJSON = '') then Highlight := RulesEditor.Value;
  end;
end;

procedure TScriptResultsPanel.SelectColumn(Sender: TObject);
var I: Integer;
begin
  if Loading then Exit;
  I := Field.ItemIndex;
  Loading := True;
  try
    if (I >= 0) and (I < Length(Schema.Columns)) then
    begin
      var C := Schema.Columns[I];
      Heading.Text := C.Caption;
      ColWidth.Text := C.Width.ToString;
      Shown.IsChecked := C.Visible;
      Kind.ItemIndex := Ord(C.Kind);
      RulesEditor.Load(C.Highlight,C.Kind = rfText);
    end
    else
    begin
      Heading.Text := '';
      ColWidth.Text := '';
      Shown.IsChecked := False;
      Kind.ItemIndex := 0;
      RulesEditor.Load(Default(TUniHighlight),True);
    end;
  finally Loading := False; end;
end;

procedure TScriptResultsPanel.ReloadFields(Index: Integer);
begin
  Loading := True;
  try
    Field.Items.Clear;
    for var C in Schema.Columns do Field.Items.Add(C.Path);
    Field.ItemIndex := Min(Index,High(Schema.Columns));
  finally Loading := False; end;
  SelectColumn(nil);
end;

procedure TScriptResultsPanel.MoveColumn(Sender: TObject);
var I,J: Integer; C: TReportColumn;
begin
  I := Field.ItemIndex;
  J := I + TButton(Sender).Tag;
  if (I < 0) or (J < 0) or (J > High(Schema.Columns)) then Exit;
  ReadColumn;
  C := Schema.Columns[I];
  Schema.Columns[I] := Schema.Columns[J];
  Schema.Columns[J] := C;
  ReloadFields(J);
  Preview(nil);
end;

procedure TScriptResultsPanel.ChangeMode(Sender: TObject);
begin
  if Loading then Exit;
  if Mode.ItemIndex > 0 then Detect(nil) else Preview(nil);
end;

procedure TScriptResultsPanel.Detect(Sender: TObject);
begin
  if Mode.ItemIndex = 0 then
  begin
    Loading := True;
    try Mode.ItemIndex := 1; finally Loading := False; end;
  end;
  BuildPreview(True);
end;

procedure TScriptResultsPanel.BuildPreview(Discover: Boolean);
var Report: TScriptReport; Draft: TReportLayout;
begin
  if Loading or (Mode.ItemIndex < 0) then Exit;
  ReadColumn;
  Schema.Mode := TReportMode(Mode.ItemIndex);
  Schema.ArrayPath := Path.Text.Trim;
  Draft := Schema;
  if Discover then Draft.Columns := nil;
  Report := TScriptReport.Create(Draft,Discover);
  try
    if (Draft.Mode <> rmText) and (Trim(Example.Text) <> '') then Report.Sample(Example.Text);
    if Discover and (Report.Rows.Count > 0) then
    begin
      for var I := 0 to High(Report.Layout.Columns) do
        for var Old in Schema.Columns do
          if Old.Path = Report.Layout.Columns[I].Path then Report.Layout.Columns[I] := Old;
      Schema := Report.Layout;
      FieldsPath := Schema.ArrayPath;
      ReloadFields(Min(6,High(Schema.Columns)));
    end;
    Render(Report);
    UpdateRuleControls;
    if Draft.Mode = rmText then Status.Text := 'Текстовый вывод. Для настройки таблицы выберите JSON.'
    else if Report.Issues.Count > 0 then Status.Text := Report.Issues[0]
    else if Example.Text.Trim = '' then Status.Text := 'Вставьте пример JSON и нажмите «Определить поля».'
    else Status.Text := 'Предпросмотр · до 100 строк. Выберите поле для настройки колонки.';
  finally Report.Free; end;
end;

procedure TScriptResultsPanel.Preview(Sender: TObject);
begin
  if not Loading then BuildPreview(False);
end;

procedure TScriptResultsPanel.Apply(Sender: TObject);
begin
  try
    if RuleHost.Visible and (Palette.ErrorText <> '') then
      raise EConvertError.Create(Palette.ErrorText);
    ReadColumn;
    Schema.Mode := TReportMode(Mode.ItemIndex);
    Schema.ArrayPath := Path.Text.Trim;
    if (Schema.Mode <> rmText) and (FieldsPath <> Schema.ArrayPath) then
      raise Exception.Create('Путь изменился. Нажмите «Определить поля» и проверьте колонки.');
    if Assigned(OnSave) then OnSave(Schema.Encode);
    Dismiss(nil);
  except on E: Exception do Status.Text := E.Message; end;
end;

procedure TScriptResultsPanel.Filter(Sender: TObject);
begin
  Grid.SearchText := Search.Text.Trim;
  UpdateCount(nil);
end;

procedure TScriptResultsPanel.UpdateCount(Sender: TObject);
begin
  if (csDestroying in ComponentState) or not FilterBar.Visible then Exit;
  Status.Text := FilterBar.Summary;
  Status.Hint := Status.Text;
  Status.ShowHint := True;
end;

procedure TScriptResultsPanel.ResetFilters(Sender: TObject);
begin
  Search.Text := '';
end;

procedure TScriptResultsPanel.ToggleIssues(Sender: TObject);
begin
  Diagnostics.Visible := not Diagnostics.Visible;
end;

procedure TScriptResultsPanel.ClearFormats;
begin
  RuleHost.Visible := False;
  Palette.Bind(nil);
  FormatButton.Visible := False;
  SavedTargets := nil;
  OriginalFormat := '';
  CurrentFormat := '';
  UsingOriginal := False;
  SwitchFormat.Visible := False;
end;

procedure TScriptResultsPanel.ExportCsv(Sender: TObject);
begin
  var Dialog := TSaveDialog.Create(nil);
  try
    Dialog.Filter := 'CSV (*.csv)|*.csv';
    Dialog.DefaultExt := 'csv';
    Dialog.FileName := 'results.csv';
    Dialog.Options := Dialog.Options + [TOpenOption.ofOverwritePrompt];
    if Dialog.Execute then
      try WriteCsv(Dialog.FileName);
      except on E: Exception do Status.Text := 'Ошибка CSV: '+E.Message; end;
  finally Dialog.Free; end;
end;

procedure TScriptResultsPanel.WriteCsv(const FileName: string);
var Fields: TArray<string>;
begin
  var Lines := TStringList.Create;
  try
    for var Row := -1 to Grid.NavigationItemCount-1 do
    begin
      var Index := -1;
      if Row >= 0 then Index := Grid.NavigationItemIndex(Row);
      SetLength(Fields,0);
      for var I := 0 to Grid.Columns.Count-1 do
      begin
        var C := Grid.Columns[I];
        if not C.Visible then Continue;
        SetLength(Fields,Length(Fields)+1);
        if Index < 0 then Fields[High(Fields)] := C.Caption
        else Fields[High(Fields)] := Grid.ItemColumnDisplayText(Index,C.FieldName);
      end;
      Lines.Add(CsvTextRow(Fields));
    end;
    Lines.SaveToFile(FileName,TEncoding.UTF8);
  finally Lines.Free; end;
end;

procedure TScriptResultsPanel.Dismiss(Sender: TObject);
begin
  ClearFormats;
  Visible := False;
  FilterBar.Visible := False;
  FilterBar.Bind(nil);
  Status.Hint := '';
  Example.Text := '';
  Diagnostics.Text := '';
  Grid.Items.Clear;
end;

procedure TScriptResultsPanel.Configure(const Definition, Sample: string);
begin
  ClearFormats;
  Schema := TReportLayout.Decode(Definition);
  Loading := True;
  try
    FilterBar.Visible := False;
    Status.Hint := '';
    Editor.Visible := True;
    Save.Visible := True;
    ExportButton.Visible := False;
    Search.Text := '';
    Diagnostics.Visible := False;
    Title.Text := 'Формат результата  ·  пример JSON и колонки';
    Mode.ItemIndex := Ord(Schema.Mode);
    Example.Text := Sample;
    FieldsPath := Schema.ArrayPath;
    Path.Text := Schema.ArrayPath;
  finally Loading := False; end;
  ReloadFields(0);
  Preview(nil);
  Visible := True;
  BringToFront;
end;

procedure TScriptResultsPanel.Display(const Run: TScriptRunSnapshot; const Targets: TScriptTargetSnapshotArray);
begin
  ClearFormats;
  Title.Text := Run.ScriptName + '  ·  ' + FormatDateTime('dd.mm.yyyy hh:nn',Run.StartedAt);
  if (Run.CurrentResultFormat = '') or (Run.CurrentResultFormat = Run.ResultFormat) then
  begin
    DrawTable(Run.ResultFormat,Targets);
    Exit;
  end;
  if Run.ResultFormat <> '' then
  begin
    OriginalFormat := Run.ResultFormat;
    CurrentFormat := Run.CurrentResultFormat;
    SavedTargets := Targets;
    SwitchFormat.Text := 'Формат запуска';
    SwitchFormat.Visible := True;
  end;
  DrawTable(Run.CurrentResultFormat,Targets);
end;

procedure TScriptResultsPanel.ToggleFormat(Sender: TObject);
begin
  if UsingOriginal then
  begin
    DrawTable(CurrentFormat,SavedTargets);
    SwitchFormat.Text := 'Формат запуска';
  end
  else
  begin
    DrawTable(OriginalFormat,SavedTargets);
    SwitchFormat.Text := 'Текущий формат';
  end;
  UsingOriginal := not UsingOriginal;
end;

procedure TScriptResultsPanel.DrawTable(const Definition: string;
  const Targets: TScriptTargetSnapshotArray);
var Report: TScriptReport;
begin
  Schema := TReportLayout.Decode(Definition);
  Report := TScriptReport.Create(Schema,False);
  try
    for var Target in Targets do Report.Append(Target);
    FilterBar.Visible := False;
    Search.Text := '';
    Editor.Visible := False;
    Save.Visible := False;
    ExportButton.Visible := True;
    Diagnostics.Visible := False;
    Render(Report);
    FilterBar.Bind(Grid);
    FilterBar.Visible := True;
    UpdateCount(nil);
    Visible := True;
    BringToFront;
  finally Report.Free; end;
end;

procedure TScriptResultsPanel.Render(Report: TScriptReport);
const
  Suffix: array[TReportFormat] of string = ('','','%',' GiB',' MiB');
var
  LayoutDef: TReportLayout;
  C: TReportColumn;
  Col: TUniListColumn;
  N: Double;
  S, Key: string;
  IsNumber: Boolean;
  Item: TUniListItem;
  Numeric: TArray<Boolean>;
begin
  LayoutDef := Report.Layout;
  Diagnostics.Text := Report.Issues.Text;
  Issues.Text := 'Диагностика (' + Report.Issues.Count.ToString + ')';
  Issues.Enabled := Report.Issues.Count > 0;
  if not Issues.Enabled then Diagnostics.Visible := False;
  Status.Text := Format('Строк: %d   ·   Серверов без данных: %d',
    [Report.Rows.Count, Report.Issues.Count]);
  Grid.BeginUpdate;
  try
    Grid.SelectedIndex := -1;
    Grid.Items.Clear;
    Grid.ColorRules.Clear;
    Grid.Columns.Clear;
    if LayoutDef.Mode = rmText then Exit;
    SetLength(Numeric,Length(LayoutDef.Columns));
    for var I := 0 to High(LayoutDef.Columns) do
    begin
      C := LayoutDef.Columns[I];
      if not C.Visible then Continue;
      Key := 'c'+I.ToString;
      Col := Grid.Columns.Add;
      Col.FieldName := Key;
      Col.Caption := C.Caption;
      Col.Width := EnsureRange(C.Width,50,800);
      Col.ReadOnly := True;
      Col.Sortable := True;
      // UniList formats absent numeric values as zero. Keep blanks in mixed columns.
      Numeric[I] := C.Kind <> rfText;
      if Numeric[I] then
        for var R in Report.Rows do
          if not R.TryGetValue(C.Path,S) or not ReportNumber(S,C.Kind,N) then
          begin
            Numeric[I] := False;
            Break;
          end;
      if Numeric[I] then
      begin
        Col.DataType := ucdtFloat;
        Col.Format := '0.##"' + Suffix[C.Kind] + '"';
      end;
      Col.Highlight := C.Highlight;
      if not Numeric[I] and (C.Kind <> rfText) then Col.HighlightField := 'number'+Key;
    end;
    if LayoutDef.ColorRulesJSON <> '' then
    begin
      LoadRules(RuleGrid.ColorRules,LayoutDef.ColorRulesJSON);
      MapRules(LayoutDef);
    end;
    for var R in Report.Rows do
    begin
      Item := Grid.Items.Add;
      Item.ID := Grid.Items.Count.ToString;
      for var I := 0 to High(LayoutDef.Columns) do
      begin
        C := LayoutDef.Columns[I];
        if not C.Visible or not R.TryGetValue(C.Path,S) then Continue;
        Key := 'c'+I.ToString;
        IsNumber := ReportNumber(S,C.Kind,N);
        if Numeric[I] and IsNumber then Item.SetField(Key,N)
        else if IsNumber and (C.Kind <> rfText) then Item.SetField(Key,FormatFloat('0.##',N)+Suffix[C.Kind])
        else Item.SetField(Key,S);
        if IsNumber and not Numeric[I] and (C.Kind <> rfText) then
          Item.SetField('number'+Key,N);
      end;
    end;
  finally Grid.EndUpdate; end;
end;

end.
