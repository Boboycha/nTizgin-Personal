unit NTizgin.Scripts.Pane;

interface

uses
  System.Classes, System.SysUtils, System.Actions, System.UITypes, System.Rtti,
  System.Generics.Collections, System.RegularExpressions, System.IOUtils, System.JSON, FMX.Types, FMX.Controls,
  FMX.Forms, FMX.Layouts, FMX.StdCtrls, FMX.Edit, FMX.ListBox, FMX.ActnList, FMX.Objects,
  UniList.Control, UniList.Items, UniList.Columns, UniList.Search, nbCodeEditor, nbTextDocument, nbCodeEditorFindBar,
  nbDocking.PaneHost, nbDocking.Types,
  NTizgin.Database.Local, NTizgin.Servers.Model, NTizgin.Servers.Repository,
  NTizgin.Scripts.Model, NTizgin.Scripts.Repository, NTizgin.Scripts.Runner,
  NTizgin.Scripts.RunModel, NTizgin.Scripts.RunRepository, FMX.Memo.Types, FMX.ScrollBox, FMX.Memo,
  FMX.Controls.Presentation;

type
  TNTizginResolveScriptServerEvent = function(Sender: TObject;
    AServerId: Integer; out AServer: TLocalServer): Boolean of object;

  TNTizginScriptsPane = class(TFrame)
    RootLayout: TLayout;
    SearchEdit: TEdit;
    ScriptsDockPane: TnbDockingPaneHost;
    ScriptListDockPanel: TnbDockingPaneContent;
    ScriptListHeaderContent: TLayout;
    ScriptSearchBorder: TRectangle;
    ScriptList: TUniListView;
    ScriptEditorDockPanel: TnbDockingPaneContent;
    ScriptEditorHeaderContent: TLayout;
    ScriptNameBorder: TRectangle;
    EditorPanel: TLayout;
    ScriptEditorInnerDockPane: TnbDockingPaneHost;
    ScriptCodeDockPanel: TnbDockingPaneContent;
    ScriptVariablesDockPanel: TnbDockingPaneContent;
    VariablePanel: TLayout;
    VariableList: TUniListView;
    VarNameEdit: TEdit;
    VarLabelEdit: TEdit;
    VarScopeCombo: TComboBox;
    VarDefaultEdit: TEdit;
    VarRunValueEdit: TEdit;
    VariableValuesList: TUniListView;
    VarValueAddButton: TButton;
    VarValueDeleteButton: TButton;
    VarRunValueSaveButton: TButton;
    VarRequiredCheck: TCheckBox;
    VarListCheck: TCheckBox;
    VarSecretCheck: TCheckBox;
    VarAddButton: TButton;
    VarSaveButton: TButton;
    VarDeleteButton: TButton;
    NameEdit: TEdit;
    CodeEditor: TnbCodeEditor;
    EditorStatusLabel: TLabel;
    ScriptServersDockPanel: TnbDockingPaneContent;
    RunPanel: TLayout;
    RunTitleLabel: TLabel;
    RunHistoryCombo: TComboBox;
    OutcomeFilterCombo: TComboBox;
    ServerSearchEdit: TEdit;
    ShowSelectedCheck: TCheckBox;
    RetryButton: TButton;
    ServerList: TUniListView;
    RunStatusLabel: TLabel;
    Actions: TActionList;
    ActAdd: TAction;
    ActAddTransient: TAction;
    ActEdit: TAction;
    ActDelete: TAction;
    ActRunMode: TAction;
    ActSave: TAction;
    ActCancel: TAction;
    ActBack: TAction;
    ActExecute: TAction;
    ActFormat: TAction;
    ActFind: TAction;
    ActReplace: TAction;
    ActWrap: TAction;
    ActRetry: TAction;
    EditorFindHost: TLayout;
    FFindBar: TnbCodeEditorFindBar;
    procedure SearchEditChangeTracking(Sender: TObject);
    procedure SearchEditEnter(Sender: TObject);
    procedure SearchEditExit(Sender: TObject);
    procedure ScriptListItemClick(Sender: TObject; const AItemIndex: Integer);
    procedure AddExecute(Sender: TObject);
    procedure AddTransientExecute(Sender: TObject);
    procedure EditExecute(Sender: TObject);
    procedure DeleteExecute(Sender: TObject);
    procedure RunModeExecute(Sender: TObject);
    procedure SaveExecute(Sender: TObject);
    procedure CancelExecute(Sender: TObject);
    procedure BackExecute(Sender: TObject);
    procedure ExecuteScript(Sender: TObject);
    procedure FormatExecute(Sender: TObject);
    procedure FindExecute(Sender: TObject);
    procedure ReplaceExecute(Sender: TObject);
    procedure WrapExecute(Sender: TObject);
    procedure SelectionActionUpdate(Sender: TObject);
    procedure RunModeActionUpdate(Sender: TObject);
    procedure SaveActionUpdate(Sender: TObject);
    procedure FormatActionUpdate(Sender: TObject);
    procedure FindReplaceActionUpdate(Sender: TObject);
    procedure ExecuteActionUpdate(Sender: TObject);
    procedure VariableListItemClick(Sender: TObject; const AItemIndex: Integer);
    procedure VariableListValidateEdit(Sender: TObject; AItem: TUniListItem;
      const AFieldName: string; var AValue: TValue; var AError: string);
    procedure VariableListFieldEdited(Sender: TObject; AItem: TUniListItem;
      const AFieldName: string; const AOldValue, ANewValue: TValue);
    procedure VariableValuesFieldEdited(Sender: TObject; AItem: TUniListItem;
      const AFieldName: string; const AOldValue, ANewValue: TValue);
    procedure VarValueAddClick(Sender: TObject);
    procedure VarValueDeleteClick(Sender: TObject);
    procedure VarListCheckChange(Sender: TObject);
    procedure VarAddClick(Sender: TObject);
    procedure VarSaveClick(Sender: TObject);
    procedure VarDeleteClick(Sender: TObject);
    procedure VarRunValueSaveClick(Sender: TObject);
    procedure ServerListItemClick(Sender: TObject; const AItemIndex: Integer);
    procedure ServerListItemCheckChanged(Sender: TObject;
      AItem: TUniListItem; AChecked: Boolean);
    procedure ShowSelectedCheckChange(Sender: TObject);
    procedure RunHistoryComboChange(Sender: TObject);
    procedure OutcomeFilterComboChange(Sender: TObject);
    procedure ServerSearchEditChangeTracking(Sender: TObject);
    procedure RetryExecute(Sender: TObject);
    procedure RetryActionUpdate(Sender: TObject);
  private
    FRepository: TNTizginScriptsRepository;
    FServerRepository: TLocalServersRepository;
    FRunner: TNTizginScriptRunService;
    FDocument: TnbTextDocument;
    FScripts: TNTizginScriptArray;
    FFiltered: TNTizginScriptArray;
    FServers: TLocalServerArray;
    FSelectedId: Integer;
    FEditingId: Integer;
    FRunStages: TDictionary<Integer, TScriptRunStage>;
    FRunTaskStates: TDictionary<Integer, TScriptTargetTaskState>;
    FRunOutcomes: TDictionary<Integer, TScriptRunOutcome>;
    FRunTexts: TDictionary<Integer, string>;
    FSelectedServerIds: TDictionary<Integer, Boolean>;
    FVariables: TNTizginScriptVariableArray;
    FSelectedVariableId: Integer;
    FSelectedRunServerId: Integer;
    FShowingRunResult: Boolean;
    FRunHistory: TScriptRunSnapshotArray;
    FHistoryTargets: TScriptTargetSnapshotArray;
    FSelectedHistoryRunId: Int64;
    FHistoryMode: Boolean;
    FTransientMode: Boolean;
    FOnResolveServer: TNTizginResolveScriptServerEvent;
    procedure CreateFindPanel;
    procedure ReloadScripts;
    procedure ApplyFilter;
    procedure RefreshScriptList;
    procedure RefreshServerList;
    procedure LoadRunHistory;
    procedure LoadHistoryRun(ARunId: Int64);
    procedure ShowHistoricalTarget(const ATarget: TScriptTargetSnapshot);
    function BuildRetryContexts(const ARun: TScriptRunSnapshot;
      const ATargets: TScriptTargetSnapshotArray): TNTizginScriptRunContextArray;
    function OutcomeVisible(AOutcome: TScriptRunOutcome;
      ATaskState: TScriptTargetTaskState): Boolean;
    procedure SyncVariablesFromScript(const AScript: TNTizginScript);
    procedure LoadVariables;
    procedure RefreshVariableList;
    procedure ClearVariableEditor;
    procedure LoadVariableEditor(const AVariable: TNTizginScriptVariable);
    function CurrentVariable: TNTizginScriptVariable;
    procedure RefreshRunValueEditor;
    function ReadVariableEditor: TNTizginScriptVariable;
    function CurrentListValue: string;
    procedure SelectScript(AId: Integer);
    function ResolveCurrentServer(AServerId: Integer;
      out AServer: TLocalServer): Boolean;
    procedure LoadEditor(const AScript: TNTizginScript);
    procedure CloseEditor;
    procedure SetDockPanelVisible(APanel, AAnchor: TnbDockingPaneContent;
      AVisible: Boolean);
    procedure ShowRunResult(const AFileName: string);
    function FormatRunResultForDisplay(const AJsonText, AFileName: string): string;
    function CurrentScript: TNTizginScript;
    function SelectedServers: TLocalServerArray;
    function BuildRunContexts(const AScript: TNTizginScript; const AServers: TLocalServerArray): TNTizginScriptRunContextArray;
    function SyntaxFor(const AScript: TNTizginScript): string;
    procedure HandleRunProgress(Sender: TObject; AServerId: Integer;
      AStage: TScriptRunStage; ATaskState: TScriptTargetTaskState;
      AOutcome: TScriptRunOutcome; const AText: string);
    procedure HandleBatchState(Sender: TObject; AActive: Boolean;
      const AText: string);
    procedure UpdateActions;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Initialize(ADatabase: TNTizginLocalDatabase;
      AServerRepository: TLocalServersRepository);
    procedure SetServers(const AServers: TLocalServerArray);
    function TryHandleFindShortcut(var Key: Word; var KeyChar: WideChar;
      Shift: TShiftState): Boolean;
    procedure LoadThemeFromFile(const AFileName: string);
    procedure ApplyColors(const ABackground, ASurface, AText,
      AAccent: TAlphaColor);
    property OnResolveServer: TNTizginResolveScriptServerEvent
      read FOnResolveServer write FOnResolveServer;
  end;

implementation

uses
  System.StrUtils, FMX.Dialogs, FMX.DialogService.Sync, Terminal.Theme, GoghThemeLoader,
  NTizgin.Formatter.Registry, NTizgin.UI.DockingChrome;

{$R *.fmx}

(* Смешивает два цвета: AAmount = 0 даёт ABase, 1 — AOver *)
function BlendColor(const ABase, AOver: TAlphaColor; AAmount: Single): TAlphaColor;
var
  Base, Over, Mixed: TAlphaColorRec;
begin
  Base := TAlphaColorRec(ABase);
  Over := TAlphaColorRec(AOver);
  Mixed.A := $FF;
  Mixed.R := Round(Base.R + (Over.R - Base.R) * AAmount);
  Mixed.G := Round(Base.G + (Over.G - Base.G) * AAmount);
  Mixed.B := Round(Base.B + (Over.B - Base.B) * AAmount);
  Result := TAlphaColor(Mixed);
end;

(* Строит семантическую палитру редактора из Gogh-темы терминала.
   Работает и для светлых, и для тёмных тем: служебные цвета
   получаются смешением foreground/background *)
function EditorPaletteFromTheme(ATheme: TTerminalTheme): TnbCodeEditorPalette;
begin
  Result.Background := ATheme.DefaultBG;
  Result.Text := ATheme.DefaultFG;
  Result.MutedText := BlendColor(ATheme.DefaultFG, ATheme.DefaultBG, 0.35);
  Result.Selection := BlendColor(ATheme.DefaultBG, ATheme.AnsiColors[4], 0.35);
  Result.CurrentLine := BlendColor(ATheme.DefaultBG, ATheme.DefaultFG, 0.12);
  Result.GutterBackground := ATheme.DefaultBG;
  Result.GutterBorder := BlendColor(ATheme.DefaultBG, ATheme.DefaultFG, 0.18);
  Result.LineNumber := BlendColor(ATheme.DefaultBG, ATheme.DefaultFG, 0.45);
  Result.ActiveLineNumber := ATheme.AnsiColors[12];
  (* Каретке нужен гарантированный контраст с фоном, поэтому цвет
     текста темы, а не ANSI-цвет: у светлых тем они бледные *)
  Result.Caret := ATheme.DefaultFG;
  Result.Keyword := ATheme.AnsiColors[4];
  Result.KeywordAlt := ATheme.AnsiColors[5];
  Result.KeywordControl := ATheme.AnsiColors[13];
  Result.StringColor := ATheme.AnsiColors[2];
  Result.NumberColor := ATheme.AnsiColors[3];
  Result.CommentColor := BlendColor(ATheme.DefaultFG, ATheme.DefaultBG, 0.4);
  Result.DirectiveColor := ATheme.AnsiColors[3];
  Result.FieldColor := ATheme.AnsiColors[6];
  Result.FunctionColor := ATheme.AnsiColors[14];
  Result.PunctuationColor := ATheme.DefaultFG;
  Result.SelectorColor := ATheme.AnsiColors[4];
  Result.AttributeColor := ATheme.AnsiColors[3];
  Result.ErrorColor := ATheme.AnsiColors[9];
end;

constructor TNTizginScriptsPane.Create(AOwner: TComponent);
begin
  inherited;
  FDocument := TnbTextDocument.Create(Self);
  FDocument.LineEnding := leLF;
  CodeEditor.Document := FDocument;
  FRunStages := TDictionary<Integer, TScriptRunStage>.Create;
  FRunTaskStates := TDictionary<Integer, TScriptTargetTaskState>.Create;
  FRunOutcomes := TDictionary<Integer, TScriptRunOutcome>.Create;
  FRunTexts := TDictionary<Integer, string>.Create;
  FSelectedServerIds := TDictionary<Integer, Boolean>.Create;
  ServerList.OnItemCheckChanged := ServerListItemCheckChanged;
  CodeEditor.WordWrap := True;
  CreateFindPanel;
  ActWrap.Checked := True;
  ActWrap.Text := 'Перенос: вкл';
  ServerList.SearchOptions := [soIgnoreCase, soVisibleColumnsOnly,
    soWrapAround, soRespectFilters];
  ShowSelectedCheck.IsChecked := False;
  OutcomeFilterCombo.ItemIndex := 0;
  SetDockPanelVisible(ScriptServersDockPanel, ScriptListDockPanel, False);
  SetDockPanelVisible(ScriptEditorDockPanel, ScriptListDockPanel, False);
end;

destructor TNTizginScriptsPane.Destroy;
begin
  FSelectedServerIds.Free;
  FRunTexts.Free;
  FRunOutcomes.Free;
  FRunTaskStates.Free;
  FRunStages.Free;
  FRepository.Free;
  inherited;
end;

procedure TNTizginScriptsPane.Initialize(ADatabase: TNTizginLocalDatabase;
  AServerRepository: TLocalServersRepository);
begin
  FRepository.Free;
  FRepository := TNTizginScriptsRepository.Create(ADatabase);
  FServerRepository := AServerRepository;
  FRunner := TNTizginScriptRunService.Create(Self, ADatabase, AServerRepository);
  FRunner.OnProgress := HandleRunProgress;
  FRunner.OnBatchState := HandleBatchState;
  LoadRunHistory;
  ReloadScripts;
end;

procedure TNTizginScriptsPane.SetServers(const AServers: TLocalServerArray);
begin
  FServers := Copy(AServers);
  RefreshServerList;
end;

function TNTizginScriptsPane.TryHandleFindShortcut(var Key: Word;
  var KeyChar: WideChar; Shift: TShiftState): Boolean;
begin
  Result := (FFindBar <> nil) and FFindBar.TryHandleShortcut(Key, KeyChar,
    Shift);
end;
procedure TNTizginScriptsPane.LoadThemeFromFile(const AFileName: string);
var
  Theme: TTerminalTheme;
begin
  if (AFileName = '') or not FileExists(AFileName) then
    Exit;
  ScriptList.LoadThemeFromFile(AFileName);
  VariableList.LoadThemeFromFile(AFileName);
  VariableValuesList.LoadThemeFromFile(AFileName);
  ServerList.LoadThemeFromFile(AFileName);
  ScriptList.Repaint;
  VariableList.Repaint;
  VariableValuesList.Repaint;
  ServerList.Repaint;
  Theme := TTerminalTheme.Create;
  try
    if TGoghThemeLoader.LoadIntoTheme(AFileName, Theme) then
      CodeEditor.ApplyPalette(EditorPaletteFromTheme(Theme));
  finally
    Theme.Free;
  end;
end;

procedure TNTizginScriptsPane.ApplyColors(const ABackground, ASurface, AText,
  AAccent: TAlphaColor);
begin
  ApplyNTizginDockHostChrome(ScriptsDockPane, ABackground, ASurface, AText,
    AAccent);
  ApplyNTizginDockPaneChrome(ScriptListDockPanel, ABackground, ASurface, AText);
  ApplyNTizginDockPaneChrome(ScriptEditorDockPanel, ABackground, ASurface,
    AText);
  ApplyNTizginDockHostChrome(ScriptEditorInnerDockPane, ABackground, ASurface,
    AText, AAccent);
  ApplyNTizginDockPaneColors(ScriptCodeDockPanel, ABackground, ASurface, AText);
  ApplyNTizginDockPaneColors(ScriptVariablesDockPanel, ABackground, ASurface,
    AText);
  ApplyNTizginDockPaneChrome(ScriptServersDockPanel, ABackground, ASurface,
    AText);
end;

procedure TNTizginScriptsPane.CreateFindPanel;
begin
  EditorFindHost := TLayout.Create(Self);
  EditorFindHost.Parent := ScriptCodeDockPanel;
  EditorFindHost.Align := TAlignLayout.Client;
  EditorFindHost.Margins.Left := 8;
  EditorFindHost.Margins.Right := 8;
  CodeEditor.Parent := EditorFindHost;
  CodeEditor.Margins.Left := 0;
  CodeEditor.Margins.Right := 0;
  EditorStatusLabel.Parent := EditorFindHost;
  EditorStatusLabel.Margins.Left := 0;
  EditorStatusLabel.Margins.Right := 0;
  EditorStatusLabel.SendToBack;
  CodeEditor.SendToBack;

  FFindBar := TnbCodeEditorFindBar.Create(Self);
  FFindBar.Parent := EditorFindHost;
  FFindBar.Editor := CodeEditor;
  FFindBar.BringToFront;
end;
procedure TNTizginScriptsPane.ReloadScripts;
begin
  if FRepository = nil then
    Exit;
  FScripts := FRepository.LoadScripts;
  ApplyFilter;
  RefreshScriptList;
end;

procedure TNTizginScriptsPane.ApplyFilter;
var
  Script: TNTizginScript;
  Filter: string;
begin
  Filter := LowerCase(Trim(SearchEdit.Text));
  SetLength(FFiltered, 0);
  for Script in FScripts do
    if (Filter = '') or ContainsText(Script.Name, Filter) or
      ContainsText(Script.Body, Filter) then
    begin
      SetLength(FFiltered, Length(FFiltered) + 1);
      FFiltered[High(FFiltered)] := Script;
    end;
end;

procedure TNTizginScriptsPane.RefreshScriptList;
var
  Script: TNTizginScript;
  Item: TUniListItem;
  SelectedIndex, I: Integer;
begin
  SelectedIndex := -1;
  ScriptList.Items.BeginUpdate;
  try
    ScriptList.Items.Clear;
    I := 0;
    for Script in FFiltered do
    begin
      Item := ScriptList.Items.Add;
      Item.ID := Script.Id.ToString;
      Item.Title := Script.DisplayName;
      if Script.Created > 0 then
        Item.Text := FormatDateTime('dd.mm.yyyy', Script.Created);
      Item.Detail := UpperCase(SyntaxFor(Script));
      Item.IconText := 'Scr';
      if Script.Id = FSelectedId then
        SelectedIndex := I;
      Inc(I);
    end;
    ScriptList.SelectedIndex := SelectedIndex;
  finally
    ScriptList.Items.EndUpdate;
  end;
  UpdateActions;
end;

function TNTizginScriptsPane.OutcomeVisible(AOutcome: TScriptRunOutcome;
  ATaskState: TScriptTargetTaskState): Boolean;
begin
  case OutcomeFilterCombo.ItemIndex of
    1: Result := AOutcome = sroSuccess;
    2: Result := AOutcome = sroConnectionFailed;
    3: Result := AOutcome = sroAuthenticationFailed;
    4: Result := AOutcome = sroExecutionFailed;
    5: Result := ATaskState = sttsInterrupted;
  else
    Result := True;
  end;
end;

procedure TNTizginScriptsPane.RefreshServerList;
var
  Server: TLocalServer;
  Target: TScriptTargetSnapshot;
  Item: TUniListItem;
  Stage: TScriptRunStage;
  TaskState: TScriptTargetTaskState;
  Outcome: TScriptRunOutcome;
  RunText: string;
begin
  ServerList.Items.BeginUpdate;
  try
    ServerList.Items.Clear;
    if FHistoryMode then
    begin
      for Target in FHistoryTargets do
      begin
        if not OutcomeVisible(Target.FinalOutcome, Target.TaskState) then Continue;
        Item := ServerList.Items.Add;
        Item.ID := Target.ServerId.ToString;
        Item.Title := Target.ServerName;
        Item.Text := Format('%s:%d', [Target.Host, Target.Port]);
        Item.IconText := 'Srv';
        Item.SetField('outcome', ScriptRunOutcomeToDb(Target.FinalOutcome));
        Item.Checked := (Target.FinalOutcome in [sroConnectionFailed,
          sroAuthenticationFailed, sroExecutionFailed]) or
          (Target.TaskState = sttsInterrupted);
        case Target.FinalOutcome of
          sroSuccess: Item.Detail := '✓ Успешно';
          sroConnectionFailed: Item.Detail := '⚠ Нет подключения';
          sroAuthenticationFailed: Item.Detail := '🔑 Ошибка авторизации';
          sroExecutionFailed: Item.Detail := '✕ Ошибка выполнения';
        else
          if Target.TaskState = sttsInterrupted then Item.Detail := '■ Прервано'
          else Item.Detail := ScriptRunStageToDb(Target.FinalStage);
        end;
        if Target.ErrorCode <> '' then Item.Detail := Item.Detail + ' · ' + Target.ErrorCode;
      end;
      Exit;
    end;

    for Server in FServers do
    begin
      if ShowSelectedCheck.IsChecked and
        not FSelectedServerIds.ContainsKey(Server.Id) then
        Continue;
      Outcome := sroNone;
      TaskState := sttsPending;
      FRunOutcomes.TryGetValue(Server.Id, Outcome);
      FRunTaskStates.TryGetValue(Server.Id, TaskState);
      if not OutcomeVisible(Outcome, TaskState) then Continue;
      Item := ServerList.Items.Add;
      Item.ID := Server.Id.ToString;
      Item.Title := Server.DisplayName;
      Item.Text := Server.Host;
      Item.Detail := Server.Username + '@' + Server.Host;
      Item.IconText := 'Srv';
      Item.SetField('outcome', ScriptRunOutcomeToDb(Outcome));
      Item.Checked := FSelectedServerIds.ContainsKey(Server.Id);
      if FRunTaskStates.TryGetValue(Server.Id, TaskState) then
        Item.Checked := TaskState in [sttsPending, sttsRunning];
      if FRunOutcomes.TryGetValue(Server.Id, Outcome) and (Outcome <> sroNone) then
        case Outcome of
          sroSuccess: Item.Detail := '✓ Успешно';
          sroConnectionFailed: Item.Detail := '⚠ Нет подключения';
          sroAuthenticationFailed: Item.Detail := '🔑 Ошибка авторизации';
          sroExecutionFailed: Item.Detail := '✕ Ошибка выполнения';
        end
      else if FRunStages.TryGetValue(Server.Id, Stage) then
        case Stage of
          srsQueued: Item.Detail := '… В очереди';
          srsConnecting: Item.Detail := '↔ Подключение';
          srsAuthenticating: Item.Detail := '🔑 Авторизация';
          srsExecuting: Item.Detail := '▶ Выполнение';
        end;
      RunText := '';
      if FRunTexts.TryGetValue(Server.Id, RunText) and (Trim(RunText) <> '') and
        (Outcome <> sroSuccess) then Item.Detail := Item.Detail + ': ' + RunText;
    end;
  finally
    ServerList.Items.EndUpdate;
  end;
end;

procedure TNTizginScriptsPane.LoadRunHistory;
var
  Run: TScriptRunSnapshot;
begin
  if (FRunner = nil) or (FRunner.RunRepository = nil) then Exit;
  FRunHistory := FRunner.RunRepository.LoadRuns;
  RunHistoryCombo.Items.BeginUpdate;
  try
    RunHistoryCombo.Items.Clear;
    RunHistoryCombo.Items.Add('Текущий запуск');
    for Run in FRunHistory do
      RunHistoryCombo.Items.Add(FormatDateTime('dd.mm.yyyy hh:nn', Run.StartedAt) +
        ' · ' + Run.ScriptName + Format(' (%d/%d)', [Run.SuccessCount, Run.TotalCount]));
  finally
    RunHistoryCombo.Items.EndUpdate;
  end;
  if not FHistoryMode then RunHistoryCombo.ItemIndex := 0;
end;

procedure TNTizginScriptsPane.LoadHistoryRun(ARunId: Int64);
begin
  FSelectedHistoryRunId := ARunId;
  FHistoryMode := ARunId <> 0;
  if FHistoryMode then
  begin
    FHistoryTargets := FRunner.RunRepository.LoadTargets(ARunId);
    RunTitleLabel.Text := 'История запуска';
  end
  else
  begin
    SetLength(FHistoryTargets, 0);
    RunTitleLabel.Text := 'Выберите серверы';
  end;
  RefreshServerList;
  UpdateActions;
end;

procedure TNTizginScriptsPane.RunHistoryComboChange(Sender: TObject);
begin
  if RunHistoryCombo.ItemIndex <= 0 then LoadHistoryRun(0)
  else if RunHistoryCombo.ItemIndex - 1 <= High(FRunHistory) then
    LoadHistoryRun(FRunHistory[RunHistoryCombo.ItemIndex - 1].Id);
end;

procedure TNTizginScriptsPane.OutcomeFilterComboChange(Sender: TObject);
begin
  RefreshServerList;
end;

procedure TNTizginScriptsPane.ServerSearchEditChangeTracking(Sender: TObject);
begin
  ServerList.SearchText := Trim(ServerSearchEdit.Text);
end;

procedure TNTizginScriptsPane.ShowHistoricalTarget(
  const ATarget: TScriptTargetSnapshot);
var
  Lines: TStringList;
  Root, Item: TJSONObject;
  Value: TJSONValue;
  Pair: TJSONPair;
  DisplayValue: string;
begin
  Lines := TStringList.Create;
  try
    Lines.Add(ATarget.ServerName + ' (' + ATarget.Host + ':' + ATarget.Port.ToString + ')');
    Lines.Add('Outcome: ' + ScriptRunOutcomeToDb(ATarget.FinalOutcome));
    Lines.Add('Stage: ' + ScriptRunStageToDb(ATarget.FinalStage));
    if ATarget.ErrorCode <> '' then Lines.Add('Error code: ' + ATarget.ErrorCode);
    if ATarget.HasExitCode then Lines.Add('Exit code: ' + ATarget.ExitCode.ToString);
    Value := TJSONObject.ParseJSONValue(ATarget.ResolvedVariablesJson);
    if Value is TJSONObject then
    begin
      Root := TJSONObject(Value);
      Lines.Add('Variables:');
      for Pair in Root do
      begin
        Item := Pair.JsonValue as TJSONObject;
        if Item.GetValue<Boolean>('secret', False) then DisplayValue := '<redacted>'
        else DisplayValue := Item.GetValue<string>('value', '');
        Lines.Add('  ' + Pair.JsonString.Value + ' = ' + DisplayValue);
      end;
      Root.Free;
    end
    else Value.Free;
    if ATarget.Output <> '' then begin Lines.Add(''); Lines.Add('Output:'); Lines.Add(ATarget.Output); end;
    if ATarget.ErrorText <> '' then begin Lines.Add(''); Lines.Add('Error:'); Lines.Add(ATarget.ErrorText); end;
    FShowingRunResult := True;
    NameEdit.Text := ATarget.ServerName;
    FDocument.LoadText(Lines.Text, False, leLF);
    FDocument.LanguageId := 'text';
    FDocument.MarkClean;
    SetDockPanelVisible(ScriptEditorDockPanel, ScriptListDockPanel, True);
  finally
    Lines.Free;
  end;
end;

function TNTizginScriptsPane.BuildRetryContexts(const ARun: TScriptRunSnapshot;
  const ATargets: TScriptTargetSnapshotArray): TNTizginScriptRunContextArray;
var
  I, J: Integer;
  Root, Item: TJSONObject;
  Value: TJSONValue;
  Pair: TJSONPair;
begin
  SetLength(Result, Length(ATargets));
  for I := 0 to High(ATargets) do
  begin
    if not ResolveCurrentServer(ATargets[I].ServerId, Result[I].Server) then
      raise Exception.CreateFmt('Сервер %s (#%d) больше не существует.',
        [ATargets[I].ServerName, ATargets[I].ServerId]);
    Value := TJSONObject.ParseJSONValue(ATargets[I].ResolvedVariablesJson);
    if not (Value is TJSONObject) then begin Value.Free; Continue; end;
    Root := TJSONObject(Value);
    SetLength(Result[I].Values, Root.Count);
    J := 0;
    for Pair in Root do
    begin
      Item := Pair.JsonValue as TJSONObject;
      Result[I].Values[J].VariableDef.Name := Pair.JsonString.Value;
      Result[I].Values[J].VariableDef.IsList :=
        Item.GetValue<Boolean>('list', False);
      Result[I].Values[J].VariableDef.IsSecret :=
        Item.GetValue<Boolean>('secret',
          SameText(Item.GetValue<string>('type', 'string'), 'password'));
      Result[I].Values[J].Value := Item.GetValue<string>('value', '');
      Inc(J);
    end;
    Root.Free;
  end;
end;

procedure TNTizginScriptsPane.RetryExecute(Sender: TObject);
var
  Run: TScriptRunSnapshot;
  Target: TScriptTargetSnapshot;
  Selected: TScriptTargetSnapshotArray;
  Contexts: TNTizginScriptRunContextArray;
  Script: TNTizginScript;
  ResolvedServer: TLocalServer;
  Missing: TStringList;
  I, N, ServerId: Integer;
begin
  if not FHistoryMode then Exit;
  SetLength(Selected, 0); N := 0;
  for I := 0 to ServerList.Items.Count - 1 do
    if ServerList.IsItemChecked(I) and TryStrToInt(ServerList.Items[I].ID, ServerId) then
      for Target in FHistoryTargets do
        if (Target.ServerId = ServerId) and ((Target.FinalOutcome in
          [sroConnectionFailed, sroAuthenticationFailed, sroExecutionFailed]) or
          (Target.TaskState = sttsInterrupted)) then
        begin
          SetLength(Selected, N + 1); Selected[N] := Target; Inc(N); Break;
        end;
  if Length(Selected) = 0 then Exit;

  Missing := TStringList.Create;
  try
    for Target in Selected do
      if not ResolveCurrentServer(Target.ServerId, ResolvedServer) then
        Missing.Add(Target.ServerName + ' (#' + Target.ServerId.ToString + ')');
    if Missing.Count > 0 then
    begin
      ShowMessage('Повторный запуск невозможен. Серверы больше не существуют:' +
        sLineBreak + Missing.Text);
      Exit;
    end;
  finally
    Missing.Free;
  end;

  Run := FRunner.RunRepository.LoadRun(FSelectedHistoryRunId);
  Contexts := BuildRetryContexts(Run, Selected);
  Script := Default(TNTizginScript);
  Script.Id := Run.ScriptId;
  Script.Name := Run.ScriptName;
  Script.Body := Run.ScriptBody;
  FRunStages.Clear;
  FRunTaskStates.Clear;
  FRunOutcomes.Clear;
  FRunTexts.Clear;
  FHistoryMode := False;
  FSelectedHistoryRunId := 0;
  RunHistoryCombo.ItemIndex := 0;
  FRunner.StartWithContexts(Script, Contexts, Run.Id);
  RefreshServerList;
end;
procedure TNTizginScriptsPane.RetryActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := FHistoryMode and (FRunner <> nil) and not FRunner.Active;
end;
procedure TNTizginScriptsPane.SearchEditEnter(Sender: TObject);
begin
  ScriptSearchBorder.Stroke.Thickness := 2;
end;

procedure TNTizginScriptsPane.SearchEditExit(Sender: TObject);
begin
  ScriptSearchBorder.Stroke.Thickness := 1;
end;

procedure TNTizginScriptsPane.SearchEditChangeTracking(Sender: TObject);
begin
  ApplyFilter;
  RefreshScriptList;
end;

procedure TNTizginScriptsPane.ScriptListItemClick(Sender: TObject;
  const AItemIndex: Integer);
begin
  if (AItemIndex < 0) or (AItemIndex > High(FFiltered)) then
    Exit;
  SelectScript(FFiltered[AItemIndex].Id);
end;

function TNTizginScriptsPane.ResolveCurrentServer(AServerId: Integer;
  out AServer: TLocalServer): Boolean;
var
  Item: TLocalServer;
begin
  AServer := Default(TLocalServer);
  if Assigned(FOnResolveServer) and
    FOnResolveServer(Self, AServerId, AServer) then
    Exit(True);
  for Item in FServers do
    if Item.Id = AServerId then
    begin
      AServer := Item;
      Exit(True);
    end;
  Result := False;
end;

procedure TNTizginScriptsPane.SelectScript(AId: Integer);
var
  Script: TNTizginScript;
begin
  if (FDocument.Modified) and (FEditingId <> AId) and
    (TDialogServiceSync.MessageDialog('Отменить несохранённые изменения?', TMsgDlgType.mtConfirmation,
      [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], TMsgDlgBtn.mbNo, 0) <> mrYes) then
    Exit;
  Script := FRepository.LoadScript(AId);
  FTransientMode := False;
  FSelectedId := Script.Id;
  LoadEditor(Script);
  RefreshScriptList;
end;

procedure TNTizginScriptsPane.SyncVariablesFromScript(const AScript: TNTizginScript);
var
  Existing: TNTizginScriptVariableArray;
  Variable: TNTizginScriptVariable;
  Match: TMatch;
  Matches: TMatchCollection;
  I, J: Integer;
  Name: string;
  Found: Boolean;
begin
  if (FRepository = nil) or (AScript.Id = 0) then
    Exit;

  Existing := FRepository.LoadVariables(AScript.Id);
  Matches := TRegEx.Matches(AScript.Body,
    '\{\{var\.([A-Za-z_][A-Za-z0-9_]*)(\[\])?\}\}');
  for I := 0 to Matches.Count - 1 do
  begin
    Match := Matches.Item[I];
    Name := Match.Groups.Item[1].Value;
    Found := False;
    for J := 0 to High(Existing) do
    begin
      Variable := Existing[J];
      if SameText(Variable.Name, Name) then
      begin
        Found := True;
        if EndsText('[]}}', Match.Value) and not Variable.IsList then
        begin
          Variable.IsList := True;
          FRepository.SaveVariable(Variable);
          Existing[J] := Variable;
        end;
        Break;
      end;
    end;
    if Found then
      Continue;

    Variable := Default(TNTizginScriptVariable);
    Variable.ScriptId := AScript.Id;
    Variable.Name := Name;
    Variable.LabelText := Name;
    Variable.IsList := EndsText('[]}}', Match.Value);
    Variable.Scope := svsGlobal;
    Variable.DefaultValue := '';
    Variable.Required := False;
    Variable.SortOrder := Length(Existing) + 1;
    FRepository.SaveVariable(Variable);
    Existing := FRepository.LoadVariables(AScript.Id);
  end;
end;
procedure TNTizginScriptsPane.LoadVariables;
begin
  if (FRepository = nil) or (FEditingId = 0) then
    SetLength(FVariables, 0)
  else
    FVariables := FRepository.LoadVariables(FEditingId);
  RefreshVariableList;
end;

procedure TNTizginScriptsPane.RefreshVariableList;
var
  Variable: TNTizginScriptVariable;
  Item: TUniListItem;
  I, SelectedIndex, ServerId: Integer;
  Value, Source: string;
begin
  SelectedIndex := -1;
  VariableList.Items.BeginUpdate;
  try
    VariableList.Items.Clear;
    I := 0;
    for Variable in FVariables do
    begin
      Item := VariableList.Items.Add;
      Item.ID := Variable.Id.ToString;
      Item.Title := Variable.Name;
      Item.Text := Variable.DisplayLabel;
      Item.SetField('name', Variable.Name);
      if Variable.IsList then
        Item.SetField('kind', 'список')
      else if Variable.IsSecret then
        Item.SetField('kind', 'секрет')
      else
        Item.SetField('kind', 'значение');
      ServerId := FSelectedRunServerId;
      Value := '';
      if (FRepository <> nil) and (FEditingId <> 0) and (ServerId <> 0) then
      begin
        Value := FRepository.LoadValue(FEditingId, Variable.Id, ServerId);
        if Value <> '' then
          Source := 'server';
      end;
      if (Value = '') and (FRepository <> nil) and (FEditingId <> 0) then
      begin
        Value := FRepository.LoadValue(FEditingId, Variable.Id, 0);
        if Value <> '' then
          Source := 'global';
      end;
      if Value = '' then
      begin
        Value := Variable.DefaultValue;
        Source := 'default';
      end;
      if Variable.IsSecret and (Value <> '') then
        Item.SetField('value', '<hidden>')
      else
        Item.SetField('value', Value);
      Item.SetField('source', Source);
      if Variable.Id = FSelectedVariableId then
        SelectedIndex := I;
      Inc(I);
    end;
    VariableList.SelectedIndex := SelectedIndex;
  finally
    VariableList.Items.EndUpdate;
  end;
end;
procedure TNTizginScriptsPane.ClearVariableEditor;
begin
  FSelectedVariableId := 0;
  VarNameEdit.Text := '';
  VarLabelEdit.Text := '';
  VarDefaultEdit.Text := '';
  VarRequiredCheck.IsChecked := False;
  VarListCheck.IsChecked := False;
  VarSecretCheck.IsChecked := False;
  VariableValuesList.Items.Clear;
  VarListCheckChange(VarListCheck);
end;

procedure TNTizginScriptsPane.LoadVariableEditor(
  const AVariable: TNTizginScriptVariable);
begin
  FSelectedVariableId := AVariable.Id;
  VarNameEdit.Text := AVariable.Name;
  VarLabelEdit.Text := AVariable.LabelText;
  VarDefaultEdit.Text := AVariable.DefaultValue;
  VarRequiredCheck.IsChecked := AVariable.Required;
  VarListCheck.IsChecked := AVariable.IsList;
  VarSecretCheck.IsChecked := AVariable.IsSecret;
  VarListCheckChange(VarListCheck);
end;

function TNTizginScriptsPane.CurrentVariable: TNTizginScriptVariable;
var
  Variable: TNTizginScriptVariable;
begin
  Result := Default(TNTizginScriptVariable);
  for Variable in FVariables do
    if Variable.Id = FSelectedVariableId then
      Exit(Variable);
end;

procedure TNTizginScriptsPane.RefreshRunValueEditor;
var
  Variable: TNTizginScriptVariable;
  ServerId: Integer;
  Value, Source, TargetText: string;
begin
  Variable := CurrentVariable;
  VarRunValueEdit.Text := '';
  VarRunValueEdit.Enabled := (Variable.Id <> 0) and
    ((FEditingId <> 0) or FTransientMode);
  VarRunValueSaveButton.Enabled := VarRunValueEdit.Enabled;
  VarRunValueSaveButton.Text := 'Сохранить Value';
  VarRunValueEdit.Password := Variable.IsSecret;
  if Variable.Id = 0 then
  begin
    VarRunValueEdit.TextPrompt := 'Выберите переменную';
    Exit;
  end;

  ServerId := FSelectedRunServerId;
  if ServerId <> 0 then
    TargetText := 'server #' + ServerId.ToString
  else
    TargetText := 'global';

  Value := '';
  Source := '';
  if FTransientMode then
  begin
    Value := Variable.DefaultValue;
    Source := 'одноразовый';
  end
  else if ServerId <> 0 then
  begin
    Value := FRepository.LoadValue(FEditingId, Variable.Id, ServerId);
    if Value <> '' then
      Source := 'server';
  end;
  if (Value = '') and not FTransientMode then
  begin
    Value := FRepository.LoadValue(FEditingId, Variable.Id, 0);
    if Value <> '' then
      Source := 'global';
  end;
  if Value = '' then
  begin
    Value := Variable.DefaultValue;
    Source := 'default';
  end;
  VarRunValueEdit.TextPrompt := TargetText + ' / ' + Source;
  VarRunValueEdit.Text := Value;
  VariableValuesList.Items.BeginUpdate;
  try
    VariableValuesList.Items.Clear;
    if Variable.IsList then
      for var ListValue in DecodeScriptVariableList(Value) do
      begin
        var ListItem := VariableValuesList.Items.Add;
        ListItem.SetField('value', ListValue);
        ListItem.Title := ListValue;
      end;
  finally
    VariableValuesList.Items.EndUpdate;
  end;
  VarRunValueSaveButton.Text := 'Сохранить Value (' + TargetText + ')';
end;
function TNTizginScriptsPane.ReadVariableEditor: TNTizginScriptVariable;
begin
  Result := Default(TNTizginScriptVariable);
  Result.Id := FSelectedVariableId;
  Result.ScriptId := FEditingId;
  Result.Name := Trim(VarNameEdit.Text);
  Result.LabelText := Trim(VarLabelEdit.Text);
  Result.Scope := svsGlobal;
  Result.DefaultValue := VarDefaultEdit.Text;
  Result.Required := VarRequiredCheck.IsChecked;
  Result.IsList := VarListCheck.IsChecked;
  Result.IsSecret := VarSecretCheck.IsChecked;
  if CurrentVariable.Id <> 0 then
    Result.SortOrder := CurrentVariable.SortOrder
  else
    Result.SortOrder := Length(FVariables) + 1;
end;

function TNTizginScriptsPane.CurrentListValue: string;
var
  I: Integer;
  Values: TArray<string>;
begin
  SetLength(Values, VariableValuesList.Items.Count);
  for I := 0 to VariableValuesList.Items.Count - 1 do
    Values[I] := VariableValuesList.Items[I].FieldAsString('value');
  Result := EncodeScriptVariableList(Values);
end;

procedure TNTizginScriptsPane.VariableListValidateEdit(Sender: TObject;
  AItem: TUniListItem; const AFieldName: string; var AValue: TValue;
  var AError: string);
var
  I, VariableId: Integer;
  Name: string;
begin
  if SameText(AFieldName, 'value') then
  begin
    VariableId := StrToIntDef(AItem.ID, 0);
    for I := 0 to High(FVariables) do
      if FVariables[I].Id = VariableId then
      begin
        if FVariables[I].IsList then
          AError := 'Список редактируется по элементам ниже.'
        else if FVariables[I].IsSecret then
          AError := 'Секретное значение редактируется в защищённом поле ниже.';
        Exit;
      end;
    Exit;
  end;
  if not SameText(AFieldName, 'name') then Exit;
  Name := Trim(AValue.ToString);
  if not TRegEx.IsMatch(Name, '^[A-Za-z_][A-Za-z0-9_]*$') then
  begin
    AError := 'Имя: буквы, цифры и подчёркивание; первый символ не цифра.';
    Exit;
  end;
  VariableId := StrToIntDef(AItem.ID, 0);
  for I := 0 to High(FVariables) do
    if (FVariables[I].Id <> VariableId) and SameText(FVariables[I].Name, Name) then
    begin
      AError := 'Переменная с таким именем уже существует.';
      Exit;
    end;
  AValue := Name;
end;

procedure TNTizginScriptsPane.VariableListFieldEdited(Sender: TObject;
  AItem: TUniListItem; const AFieldName: string;
  const AOldValue, ANewValue: TValue);
var
  I, VariableId: Integer;
  Variable: TNTizginScriptVariable;
begin
  VariableId := StrToIntDef(AItem.ID, 0);
  if SameText(AFieldName, 'value') then
  begin
    for I := 0 to High(FVariables) do
      if FVariables[I].Id = VariableId then
      begin
        if FTransientMode then
          FVariables[I].DefaultValue := ANewValue.ToString
        else
          FRepository.SaveValue(FEditingId, VariableId,
            FSelectedRunServerId, ANewValue.ToString);
        Break;
      end;
    RefreshRunValueEditor;
    RefreshVariableList;
    Exit;
  end;
  if not SameText(AFieldName, 'name') then Exit;
  for I := 0 to High(FVariables) do
    if FVariables[I].Id = VariableId then
    begin
      Variable := FVariables[I];
      Variable.Name := ANewValue.ToString;
      if SameText(Variable.LabelText, AOldValue.ToString) then
        Variable.LabelText := Variable.Name;
      if FTransientMode then
        FVariables[I] := Variable
      else
        FRepository.SaveVariable(Variable);
      if FSelectedVariableId = VariableId then
        LoadVariableEditor(Variable);
      Break;
    end;
  RefreshVariableList;
end;

procedure TNTizginScriptsPane.VariableValuesFieldEdited(Sender: TObject;
  AItem: TUniListItem; const AFieldName: string;
  const AOldValue, ANewValue: TValue);
begin
  if SameText(AFieldName, 'value') then
    AItem.Title := ANewValue.ToString;
end;

procedure TNTizginScriptsPane.VarValueAddClick(Sender: TObject);
var
  Item: TUniListItem;
begin
  Item := VariableValuesList.Items.Add;
  Item.SetField('value', '');
  VariableValuesList.SelectedIndex := VariableValuesList.Items.Count - 1;
  VariableValuesList.BeginFieldEdit(VariableValuesList.SelectedIndex, 'value');
end;

procedure TNTizginScriptsPane.VarValueDeleteClick(Sender: TObject);
begin
  if VariableValuesList.SelectedIndex >= 0 then
    VariableValuesList.Items.Delete(VariableValuesList.SelectedIndex);
end;

procedure TNTizginScriptsPane.VarListCheckChange(Sender: TObject);
begin
  VarDefaultEdit.Visible := not VarListCheck.IsChecked;
  VarRunValueEdit.Visible := not VarListCheck.IsChecked;
  VariableValuesList.Visible := VarListCheck.IsChecked;
  VarValueAddButton.Visible := VarListCheck.IsChecked;
  VarValueDeleteButton.Visible := VarListCheck.IsChecked;
end;

procedure TNTizginScriptsPane.VariableListItemClick(Sender: TObject;
  const AItemIndex: Integer);
begin
  if (AItemIndex < 0) or (AItemIndex > High(FVariables)) then
    Exit;
  LoadVariableEditor(FVariables[AItemIndex]);
  RefreshRunValueEditor;
  RefreshVariableList;
end;

procedure TNTizginScriptsPane.VarAddClick(Sender: TObject);
begin
  if (FEditingId = 0) and not FTransientMode then
  begin
    ShowMessage('Сначала сохраните скрипт.');
    Exit;
  end;
  ClearVariableEditor;
  VarNameEdit.SetFocus;
end;

procedure TNTizginScriptsPane.VarSaveClick(Sender: TObject);
var
  Variable: TNTizginScriptVariable;
  I: Integer;
begin
  if (FEditingId = 0) and not FTransientMode then
  begin
    ShowMessage('Сначала сохраните скрипт.');
    Exit;
  end;
  Variable := ReadVariableEditor;
  try
    if Variable.Name = '' then
      raise Exception.Create('Укажите имя переменной.');
    if not TRegEx.IsMatch(Variable.Name, '^[A-Za-z_][A-Za-z0-9_]*$') then
      raise Exception.Create('Имя переменной содержит недопустимые символы.');
    if FTransientMode then
    begin
      for I := 0 to High(FVariables) do
        if SameText(FVariables[I].Name, Variable.Name) and
          (FVariables[I].Id <> Variable.Id) then
          raise Exception.Create('Переменная с таким именем уже существует.');
      if Variable.Id = 0 then
      begin
        Variable.Id := Length(FVariables) + 1;
        SetLength(FVariables, Length(FVariables) + 1);
        FVariables[High(FVariables)] := Variable;
      end
      else
        for I := 0 to High(FVariables) do
          if FVariables[I].Id = Variable.Id then
          begin
            FVariables[I] := Variable;
            Break;
          end;
      FSelectedVariableId := Variable.Id;
      RefreshVariableList;
      RefreshRunValueEditor;
    end
    else
    begin
      FRepository.SaveVariable(Variable);
      FSelectedVariableId := Variable.Id;
      LoadVariables;
      RefreshRunValueEditor;
    end;
  except
    on E: Exception do
      ShowMessage(E.Message);
  end;
end;

procedure TNTizginScriptsPane.VarDeleteClick(Sender: TObject);
begin
  if FSelectedVariableId = 0 then
    Exit;
  if TDialogServiceSync.MessageDialog('Удалить переменную?', TMsgDlgType.mtConfirmation,
    [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], TMsgDlgBtn.mbNo, 0) <> mrYes then
    Exit;
  if FTransientMode then
  begin
    for var I := 0 to High(FVariables) do
      if FVariables[I].Id = FSelectedVariableId then
      begin
        Delete(FVariables, I, 1);
        Break;
      end;
    ClearVariableEditor;
    RefreshVariableList;
  end
  else
  begin
    FRepository.DeleteVariable(FSelectedVariableId);
    ClearVariableEditor;
    LoadVariables;
  end;
end;
procedure TNTizginScriptsPane.VarRunValueSaveClick(Sender: TObject);
var
  Variable: TNTizginScriptVariable;
  ServerId: Integer;
begin
  Variable := CurrentVariable;
  if Variable.Id = 0 then
    Exit;
  ServerId := FSelectedRunServerId;
  if FTransientMode then
  begin
    for var I := 0 to High(FVariables) do
      if FVariables[I].Id = Variable.Id then
      begin
        if Variable.IsList then
          FVariables[I].DefaultValue := CurrentListValue
        else
          FVariables[I].DefaultValue := VarRunValueEdit.Text;
        Break;
      end;
  end
  else
    FRepository.SaveValue(FEditingId, Variable.Id, ServerId,
      IfThen(Variable.IsList, CurrentListValue, VarRunValueEdit.Text));
  RefreshRunValueEditor;
  RefreshVariableList;
end;

procedure TNTizginScriptsPane.ServerListItemCheckChanged(Sender: TObject;
  AItem: TUniListItem; AChecked: Boolean);
var
  ServerId: Integer;
begin
  if FHistoryMode or (AItem = nil) or not TryStrToInt(AItem.ID, ServerId) then
    Exit;
  if AChecked then
    FSelectedServerIds.AddOrSetValue(ServerId, True)
  else
    FSelectedServerIds.Remove(ServerId);
  ActExecute.Update;
end;

procedure TNTizginScriptsPane.ShowSelectedCheckChange(Sender: TObject);
begin
  RefreshServerList;
end;

procedure TNTizginScriptsPane.ServerListItemClick(Sender: TObject;
  const AItemIndex: Integer);
var
  ServerId: Integer;
  Target: TScriptTargetSnapshot;
begin
  if FHistoryMode then
  begin
    if (AItemIndex >= 0) and (AItemIndex < ServerList.Items.Count) and
      TryStrToInt(ServerList.Items[AItemIndex].ID, ServerId) then
      for Target in FHistoryTargets do
        if Target.ServerId = ServerId then
        begin
          ShowHistoricalTarget(Target);
          Break;
        end;
    Exit;
  end;
  if (AItemIndex < 0) or (AItemIndex >= ServerList.Items.Count) or
    not TryStrToInt(ServerList.Items[AItemIndex].ID, FSelectedRunServerId) then
    FSelectedRunServerId := 0;
  RefreshRunValueEditor;
  RefreshVariableList;
end;
procedure TNTizginScriptsPane.SetDockPanelVisible(APanel, AAnchor:
  TnbDockingPaneContent; AVisible: Boolean);
begin
  if (APanel = nil) or (AAnchor = nil) then Exit;
  if AVisible then
  begin
    APanel.Visible := True;
    if APanel.Parent = nil then
    begin
      ScriptsDockPane.ActivateContent(AAnchor);
      if ScriptsDockPane.ActiveLeafContent = AAnchor then
        ScriptsDockPane.SplitActive(sdRight, APanel);
    end;
  end
  else if APanel.Parent <> nil then
  begin
    ScriptsDockPane.ActivateContent(APanel);
    if ScriptsDockPane.ActiveLeafContent = APanel then
      ScriptsDockPane.TakeActiveContent;
    APanel.Visible := False;
  end;
end;

procedure TNTizginScriptsPane.LoadEditor(const AScript: TNTizginScript);
begin
  FShowingRunResult := False;
  FEditingId := AScript.Id;
  NameEdit.Text := AScript.Name;
  FDocument.LoadText(AScript.Body, False, leLF);
  FDocument.Identity := AScript.Id.ToString;
  FDocument.LanguageId := SyntaxFor(AScript);
  SetDockPanelVisible(ScriptEditorDockPanel, ScriptListDockPanel, True);
  SyncVariablesFromScript(AScript);
  LoadVariables;
  UpdateActions;
end;

procedure TNTizginScriptsPane.CloseEditor;
begin
  FTransientMode := False;
  FShowingRunResult := False;
  FEditingId := 0;
  NameEdit.Text := '';
  FDocument.NewDocument;
  SetLength(FVariables, 0);
  ClearVariableEditor;
  RefreshVariableList;
  SetDockPanelVisible(ScriptEditorDockPanel, ScriptListDockPanel, False);
  UpdateActions;
end;

function TNTizginScriptsPane.FormatRunResultForDisplay(const AJsonText,
  AFileName: string): string;
var
  Root, ScriptObj, SummaryObj, ItemObj, VarsObj: TJSONObject;
  Results: TJSONArray;
  Value: TJSONValue;
  Pair: TJSONPair;
  I: Integer;
  Lines: TStringList;

  function ObjStr(AObj: TJSONObject; const AName: string): string;
  var
    V: TJSONValue;
  begin
    Result := '';
    if AObj = nil then Exit;
    V := AObj.GetValue(AName);
    if V <> nil then
      Result := V.Value;
  end;

begin
  Result := AJsonText;
  Value := TJSONObject.ParseJSONValue(AJsonText);
  if not (Value is TJSONObject) then
  begin
    Value.Free;
    Exit;
  end;
  Root := TJSONObject(Value);
  Lines := TStringList.Create;
  try
    ScriptObj := Root.GetValue<TJSONObject>('script');
    SummaryObj := Root.GetValue<TJSONObject>('summary');
    Results := Root.GetValue<TJSONArray>('results');

    Lines.Add('Script run result');
    Lines.Add('File: ' + AFileName);
    Lines.Add('');
    Lines.Add('Script: ' + ObjStr(ScriptObj, 'name'));
    Lines.Add(Format('Summary: total=%s, success=%s, failed=%s',
      [ObjStr(SummaryObj, 'total'), ObjStr(SummaryObj, 'success'),
       ObjStr(SummaryObj, 'failed')]));

    if Results <> nil then
      for I := 0 to Results.Count - 1 do
      begin
        if not (Results.Items[I] is TJSONObject) then
          Continue;
        ItemObj := TJSONObject(Results.Items[I]);
        Lines.Add('');
        Lines.Add('[' + ObjStr(ItemObj, 'finalOutcome') + '] ' +
          ObjStr(ItemObj, 'server'));
        Lines.Add('Exit code: ' + ObjStr(ItemObj, 'exitCode'));
        VarsObj := ItemObj.GetValue<TJSONObject>('variables');
        if VarsObj <> nil then
        begin
          Lines.Add('Variables:');
          for Pair in VarsObj do
            Lines.Add('  ' + Pair.JsonString.Value + ' = ' + Pair.JsonValue.Value);
        end;
        if ObjStr(ItemObj, 'output') <> '' then
        begin
          Lines.Add('Output:');
          Lines.Add(ObjStr(ItemObj, 'output'));
        end;
        if ObjStr(ItemObj, 'error') <> '' then
        begin
          Lines.Add('Error:');
          Lines.Add(ObjStr(ItemObj, 'error'));
        end;
      end;
    Result := Lines.Text;
  finally
    Lines.Free;
    Root.Free;
  end;
end;
procedure TNTizginScriptsPane.ShowRunResult(const AFileName: string);
var
  Text: string;
begin
  if (AFileName = '') or not TFile.Exists(AFileName) then
    Exit;
  Text := TFile.ReadAllText(AFileName, TEncoding.UTF8);
  Text := FormatRunResultForDisplay(Text, AFileName);
  FShowingRunResult := True;
  NameEdit.Text := System.IOUtils.TPath.GetFileName(AFileName);
  FDocument.LoadText(Text, False, leLF);
  FDocument.Identity := AFileName;
  FDocument.LanguageId := 'text';
  FDocument.MarkClean;
  SetDockPanelVisible(ScriptEditorDockPanel, ScriptListDockPanel, True);
  EditorStatusLabel.Text := 'Результат выполнения';
  UpdateActions;
end;
function TNTizginScriptsPane.CurrentScript: TNTizginScript;
begin
  Result := Default(TNTizginScript);
  if FEditingId <> 0 then
    Result := FRepository.LoadScript(FEditingId);
  Result.Name := Trim(NameEdit.Text);
  Result.Body := FDocument.Text;
end;

function TNTizginScriptsPane.SyntaxFor(const AScript: TNTizginScript): string;
var
  Body, FirstLine: string;
  P: Integer;
begin
  Body := Trim(AScript.Body);
  P := Pos(#10, Body);
  if P > 0 then
    FirstLine := LowerCase(Trim(Copy(Body, 1, P - 1)))
  else
    FirstLine := LowerCase(Body);
  if FirstLine.StartsWith('#!/usr/bin/env python') or
    FirstLine.StartsWith('#!/usr/bin/python') or
    FirstLine.StartsWith('import ') or FirstLine.StartsWith('from ') then
    Result := 'python'
  else if (Body.StartsWith('{') and Body.EndsWith('}')) or
    (Body.StartsWith('[') and Body.EndsWith(']')) then
    Result := 'json'
  else if ContainsText(Body, 'select ') or ContainsText(Body, 'insert into ') then
    Result := 'sql'
  else
    Result := 'shell';
end;

procedure TNTizginScriptsPane.AddExecute(Sender: TObject);
begin
  FTransientMode := False;
  FSelectedId := 0;
  FShowingRunResult := False;
  FEditingId := 0;
  NameEdit.Text := 'Новый скрипт';
  FDocument.NewDocument;
  FDocument.LanguageId := 'shell';
  SetLength(FVariables, 0);
  ClearVariableEditor;
  RefreshVariableList;
  SetDockPanelVisible(ScriptEditorDockPanel, ScriptListDockPanel, True);
  NameEdit.SetFocus;
  UpdateActions;
end;

procedure TNTizginScriptsPane.AddTransientExecute(Sender: TObject);
begin
  FTransientMode := True;
  FSelectedId := 0;
  FShowingRunResult := False;
  FEditingId := 0;
  NameEdit.Text := 'Одноразовый - ' + FormatDateTime('dd.mm.yyyy hh:nn', Now);
  FDocument.NewDocument;
  FDocument.LanguageId := 'shell';
  SetLength(FVariables, 0);
  ClearVariableEditor;
  RefreshVariableList;
  SetDockPanelVisible(ScriptEditorDockPanel, ScriptListDockPanel, True);
  NameEdit.SetFocus;
  UpdateActions;
end;

procedure TNTizginScriptsPane.EditExecute(Sender: TObject);
begin
  if FSelectedId <> 0 then
    SelectScript(FSelectedId);
end;

procedure TNTizginScriptsPane.DeleteExecute(Sender: TObject);
begin
  if FSelectedId = 0 then
    Exit;
  if TDialogServiceSync.MessageDialog('Удалить выбранный скрипт?', TMsgDlgType.mtConfirmation,
    [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], TMsgDlgBtn.mbNo, 0) <> mrYes then
    Exit;
  FRepository.DeleteScript(FSelectedId);
  FSelectedId := 0;
  CloseEditor;
  ReloadScripts;
end;

procedure TNTizginScriptsPane.SaveExecute(Sender: TObject);
var
  Script: TNTizginScript;
begin
  if FTransientMode then
    Exit;
  Script := CurrentScript;
  FRepository.SaveScript(Script);
  FSelectedId := Script.Id;
  FEditingId := Script.Id;
  FDocument.Identity := Script.Id.ToString;
  SyncVariablesFromScript(Script);
  LoadVariables;
  FDocument.MarkClean;
  ReloadScripts;
end;

procedure TNTizginScriptsPane.CancelExecute(Sender: TObject);
begin
  if FTransientMode and ((Trim(FDocument.Text) <> '') or FDocument.Modified) and
    (TDialogServiceSync.MessageDialog('Одноразовый скрипт не сохранён. Закрыть?',
      TMsgDlgType.mtConfirmation, [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo],
      TMsgDlgBtn.mbNo, 0) <> mrYes) then
    Exit;
  CloseEditor;
end;

procedure TNTizginScriptsPane.RunModeExecute(Sender: TObject);
begin
  if (FSelectedId = 0) and not FTransientMode then
    Exit;
  if (not FTransientMode) and FDocument.Modified then
  begin
    ShowMessage('Сначала сохраните скрипт.');
    Exit;
  end;
  SetDockPanelVisible(ScriptServersDockPanel, ScriptEditorDockPanel, True);
  FHistoryMode := False;
  FSelectedServerIds.Clear;
  FRunStages.Clear;
  FRunTaskStates.Clear;
  FRunOutcomes.Clear;
  FRunTexts.Clear;
  ShowSelectedCheck.IsChecked := False;
  FSelectedHistoryRunId := 0;
  LoadRunHistory;
  RunHistoryCombo.ItemIndex := 0;
  FSelectedRunServerId := 0;
  RefreshServerList;
  UpdateActions;
end;

procedure TNTizginScriptsPane.BackExecute(Sender: TObject);
begin
  SetDockPanelVisible(ScriptServersDockPanel, ScriptEditorDockPanel, False);
  UpdateActions;
end;

function TNTizginScriptsPane.SelectedServers: TLocalServerArray;
var
  I, Count: Integer;
begin
  SetLength(Result, 0);
  Count := 0;
  for I := 0 to High(FServers) do
    if FSelectedServerIds.ContainsKey(FServers[I].Id) then
    begin
      SetLength(Result, Count + 1);
      Result[Count] := FServers[I];
      Inc(Count);
    end;
end;

function TNTizginScriptsPane.BuildRunContexts(const AScript: TNTizginScript;
  const AServers: TLocalServerArray): TNTizginScriptRunContextArray;
var
  Vars: TNTizginScriptVariableArray;
  I, J: Integer;
  Value: string;
begin
  if FTransientMode then
    Vars := Copy(FVariables)
  else
    Vars := FRepository.LoadVariables(AScript.Id);
  SetLength(Result, Length(AServers));
  for I := 0 to High(AServers) do
  begin
    if not ResolveCurrentServer(AServers[I].Id, Result[I].Server) then
      raise Exception.CreateFmt('Сервер %s (#%d) больше не существует.',
        [AServers[I].DisplayName, AServers[I].Id]);
    SetLength(Result[I].Values, Length(Vars));
    for J := 0 to High(Vars) do
    begin
      Result[I].Values[J].VariableDef := Vars[J];
      if FTransientMode then
        Value := Vars[J].DefaultValue
      else
      begin
        Value := FRepository.LoadValue(AScript.Id, Vars[J].Id, AServers[I].Id);
        if Value = '' then
          Value := FRepository.LoadValue(AScript.Id, Vars[J].Id, 0);
        if Value = '' then
          Value := Vars[J].DefaultValue;
      end;
      Result[I].Values[J].Value := Value;
    end;
  end;
end;
procedure TNTizginScriptsPane.ExecuteScript(Sender: TObject);
var
  Script: TNTizginScript;
  Servers: TLocalServerArray;
  Contexts: TNTizginScriptRunContextArray;
begin
  if FTransientMode then
    Script := CurrentScript
  else
    Script := FRepository.LoadScript(FSelectedId);
  Servers := SelectedServers;
  try
    Contexts := BuildRunContexts(Script, Servers);
    FRunStages.Clear;
    FRunTaskStates.Clear;
    FRunOutcomes.Clear;
    FRunTexts.Clear;
    FRunner.StartWithContexts(Script, Contexts);
  except
    on E: Exception do
      ShowMessage(E.Message);
  end;
  UpdateActions;
end;

procedure TNTizginScriptsPane.HandleRunProgress(Sender: TObject;
  AServerId: Integer; AStage: TScriptRunStage;
  ATaskState: TScriptTargetTaskState; AOutcome: TScriptRunOutcome;
  const AText: string);
begin
  FRunStages.AddOrSetValue(AServerId, AStage);
  FRunTaskStates.AddOrSetValue(AServerId, ATaskState);
  FRunOutcomes.AddOrSetValue(AServerId, AOutcome);
  FRunTexts.AddOrSetValue(AServerId, AText);
  RefreshServerList;
end;

procedure TNTizginScriptsPane.HandleBatchState(Sender: TObject;
  AActive: Boolean; const AText: string);
begin
  RunStatusLabel.Text := AText;
  if (not AActive) and (Sender is TNTizginScriptRunService) then
  begin
    FTransientMode := False;
    LoadRunHistory;
    ShowRunResult(TNTizginScriptRunService(Sender).LastResultFile);
  end;
  UpdateActions;
end;

procedure TNTizginScriptsPane.FormatExecute(Sender: TObject);
var
  Formatted, Error: string;
begin
  if FormatText(FDocument.Text, FDocument.LanguageId, Formatted, Error) then
  begin
    if Formatted <> FDocument.Text then
      FDocument.Text := Formatted;
  end
  else
    ShowMessage(Error);
end;

procedure TNTizginScriptsPane.FindExecute(Sender: TObject);
begin
  if FFindBar <> nil then FFindBar.ShowFind;
end;

procedure TNTizginScriptsPane.ReplaceExecute(Sender: TObject);
begin
  if FFindBar <> nil then FFindBar.ShowReplace;
end;
procedure TNTizginScriptsPane.WrapExecute(Sender: TObject);
begin
  ActWrap.Checked := not ActWrap.Checked;
  CodeEditor.WordWrap := ActWrap.Checked;
  ActWrap.Text := IfThen(ActWrap.Checked, 'Перенос: вкл', 'Перенос: выкл');
end;

procedure TNTizginScriptsPane.SelectionActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := (FSelectedId <> 0) and
    ((FRunner = nil) or not FRunner.Active);
end;

procedure TNTizginScriptsPane.RunModeActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := ((FSelectedId <> 0) or FTransientMode) and
    (Trim(FDocument.Text) <> '') and ((FRunner = nil) or not FRunner.Active);
end;

procedure TNTizginScriptsPane.SaveActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := ScriptEditorDockPanel.Visible and
    ((Sender <> ActSave) or not FTransientMode) and
    ((FRunner = nil) or not FRunner.Active);
end;

procedure TNTizginScriptsPane.FormatActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := ScriptEditorDockPanel.Visible and not FShowingRunResult and
    HasFormatter(FDocument.LanguageId) and
    ((FRunner = nil) or not FRunner.Active);
end;

procedure TNTizginScriptsPane.FindReplaceActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := ScriptEditorDockPanel.Visible and
    ((FRunner = nil) or not FRunner.Active);
end;
procedure TNTizginScriptsPane.ExecuteActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := ScriptServersDockPanel.Visible and
    ((FSelectedId <> 0) or FTransientMode) and
    (FSelectedServerIds.Count > 0) and (FRunner <> nil) and not FRunner.Active;
end;

procedure TNTizginScriptsPane.UpdateActions;
begin
  ActEdit.Update;
  ActDelete.Update;
  ActRunMode.Update;
  ActSave.Update;
  ActCancel.Update;
  ActFormat.Update;
  ActFind.Update;
  ActReplace.Update;
  ActExecute.Update;
  ActRetry.Update;
end;

initialization
  RegisterFmxClasses([TNTizginScriptsPane]);

end.
