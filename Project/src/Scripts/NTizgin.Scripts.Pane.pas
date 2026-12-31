unit NTizgin.Scripts.Pane;

interface

uses
  NTizgin.App.Language,
  System.Classes, System.SysUtils, System.Actions, System.UITypes, System.Rtti,
  System.Generics.Collections, System.RegularExpressions, System.IOUtils, System.JSON, FMX.Types, FMX.Controls,
  FMX.Forms, FMX.Menus, FMX.Layouts, FMX.StdCtrls, FMX.Edit, FMX.ListBox, FMX.ActnList, FMX.Objects, FMX.SpinBox,
  UniList.Control, UniList.Items, UniList.Columns, UniList.Search, nbCodeEditor, nbTextDocument, nbCodeEditorFindBar,
  nbDocking.PaneHost, nbDocking.Types,
  NTizgin.Database.Local, NTizgin.Servers.Model, NTizgin.Servers.Repository,
  NTizgin.Scripts.CheckPanel, NTizgin.Scripts.Diagnostics,
  NTizgin.Scripts.ResultsPanel, NTizgin.Scripts.Model, NTizgin.Scripts.Repository, NTizgin.Scripts.Runner,
  NTizgin.Scripts.RunModel, NTizgin.Scripts.RunRepository, FMX.Memo.Types, FMX.ScrollBox, FMX.Memo,
  FMX.Controls.Presentation;

type
  TNTizginResolveScriptServerEvent = function(Sender: TObject;
    AServerId: Integer; out AServer: TLocalServer): Boolean of object;

  TScriptPage = (spEditor, spLaunch, spResults);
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
    ServerSelectionBar: TLayout;
    SelectAllServersButton: TButton;
    UnselectAllServersButton: TButton;
    ParallelismPanel: TLayout;
    ParallelismLabel: TLabel;
    ParallelismSpinBox: TSpinBox;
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
    ActSelectAllServers: TAction;
    ActUnselectAllServers: TAction;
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
    procedure ValueToolClick(Sender: TObject);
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
    procedure SelectServersExecute(Sender: TObject);
    procedure SelectServersActionUpdate(Sender: TObject);
    procedure RetryExecute(Sender: TObject);
    procedure RetryActionUpdate(Sender: TObject);
  private
    FCatalog, FHeader, FTabs, FControls, FBottom, FHistoryBar: TLayout;
    FWorkspace: TRectangle;
    FPage: TScriptPage;
    FRevealList, FHasEditor, FCollapsed, FPinned, FVariablesOnly, FChangingHistory: Boolean;
    FSourceName, FServerQuery, FHistoryQuery: string;
    FOutcomeIndex: Integer;
    FEditorTab, FLaunchTab, FHistoryTab, FCodeTab, FVarsTab, FPin,
      FRunButton, FSaveButton, FNext, FMore, FToggle, FOutputClose: TButton;
    FCount, FEmpty, FCaption: TLabel;
    FOutput: TMemo;
    FVariableScroll: TVertScrollBox;
    FGroup: TComboBox;
    FGroups: TLocalServerGroupArray;
    FMenu: TPopupMenu;
    FChoiceMenu: TPopupMenu;
    FShellHistoryMenu: TMenuItem;
    FShellHistoryItems: array[TScriptHistoryMode] of TMenuItem;
    FShellHistory, FSavedShellHistory: TScriptHistoryMode;
    FFavorite: TMenuItem;
    FFavorites: TStringList;
    FAccent, FText: TAlphaColor;
    procedure BuildWorkspace;
    procedure Navigate(Sender: TObject);
    procedure SetPage(Page: TScriptPage);
    procedure LayoutWorkspace(Sender: TObject);
    procedure ToggleFavorite(Sender: TObject);
    procedure RefreshWorkspace;
    procedure RefreshCount;
    procedure ShellHistoryClick(Sender: TObject);
    procedure StartEditing;
    function CanDiscard: Boolean;
    procedure OpenHistory(Preferred: Int64);
    procedure DisplayOutput(const Value: string);
    procedure DuplicateScript(Sender: TObject);
    procedure ChoiceClick(Sender: TObject);
    procedure MenuClick(Sender: TObject);
    procedure GroupChanged(Sender: TObject);
    function HiddenSelectionCount: Integer;
    function ConfirmTargets(Count, Hidden: Integer): Boolean;
  private
    FRepository: TNTizginScriptsRepository;
    FServerRepository: TLocalServersRepository;
    FRunner: TNTizginScriptRunService;
    FDocument: TnbTextDocument;
    FChecks: TScriptCheckPanel;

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
    FResultFormat: string;
    FResults: TScriptResultsPanel;
    FFormatButton, FTableButton: TButton;
    FRunHistory: TScriptRunSnapshotArray;
    FHistoryTargets: TScriptTargetSnapshotArray;
    FSelectedHistoryRunId: Int64;
    FHistoryMode: Boolean;
    FTransientMode: Boolean;
    FOnResolveServer: TNTizginResolveScriptServerEvent;
    procedure ConfigureResults(Sender: TObject);
    procedure ApplyResultFormat(const Definition: string);
    procedure OpenResults(Sender: TObject);
    function ShowTable(RunId: Int64): Boolean;
    procedure CreateFindPanel;
    procedure ReloadScripts;
    procedure ApplyFilter;
    procedure RefreshScriptList;
    procedure RefreshServerList;
    procedure LoadRunHistory;
    procedure LoadHistoryRun(ARunId: Int64);
    procedure ShowHistoricalTarget(const ATarget: TScriptTargetSnapshot);
    function BuildRetryContexts(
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
    function VariableEnabled(const V: TNTizginScriptVariable): Boolean;
    function SyncTransient: Boolean;
    function ReadVariableEditor: TNTizginScriptVariable;
    function CurrentListValue: string;
    procedure SelectScript(AId: Integer);
    function ResolveCurrentServer(AServerId: Integer;
      out AServer: TLocalServer): Boolean;
    procedure LoadEditor(const AScript: TNTizginScript);
    procedure CloseEditor;
    procedure ShowRunResult(const AFileName: string);
    function FormatRunResultForDisplay(const AJsonText, AFileName: string): string;
    function CurrentScript: TNTizginScript;
    function SelectedServers: TLocalServerArray;
    function BuildRunContexts(const AScript: TNTizginScript; const AServers: TLocalServerArray): TNTizginScriptRunContextArray;
    function ReadChecks(out Values: TScriptBindings): Boolean;
    function SyntaxFor(const AScript: TNTizginScript): string;
    procedure HandleRunProgress(Sender: TObject; AServerId: Integer;
      AStage: TScriptRunStage; ATaskState: TScriptTargetTaskState;
      AOutcome: TScriptRunOutcome; const AText: string);
    procedure HandleBatchState(Sender: TObject; AActive: Boolean;
      const AText: string);
    procedure UpdateActions;
  public
    procedure ApplyLanguage;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure FocusSearch;
    property Workspace: TRectangle read FWorkspace;
    procedure Initialize(ADatabase: TNTizginLocalDatabase;
      AServerRepository: TLocalServersRepository);
    procedure SetServers(const AServers: TLocalServerArray);
    function TryHandleScriptEditorKey(var Key: Word; var KeyChar: WideChar;
      Shift: TShiftState): Boolean;
    procedure LoadThemeFromFile(const AFileName: string);
    procedure ApplyColors(const ABackground, ASurface, AText,
      AAccent: TAlphaColor);
    property OnResolveServer: TNTizginResolveScriptServerEvent
      read FOnResolveServer write FOnResolveServer;
  end;

implementation

uses
  NTizgin.Scripts.Declarations, NTizgin.Tools.ValueDialog, NTizgin.Scripts.VariableUI, NTizgin.Scripts.CheckTypes, NTizgin.Platform.Confirmation,
  NTizgin.Scripts.Favorites, NTizgin.App.Paths, System.Types, FMX.Graphics, UniList.Types, NTizgin.Platform.ContextMenu, NTizgin.UI.ListRules,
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

procedure TNTizginScriptsPane.ApplyLanguage;
begin
  if Assigned(ScriptListDockPanel) and IsUiText(ScriptListDockPanel.Caption, 'Скрипты') then
    ScriptListDockPanel.Caption := UiText('Скрипты');
  if Assigned(SearchEdit) then SearchEdit.TextPrompt := UiText('Поиск');
  if Assigned(ScriptEditorDockPanel) and IsUiText(ScriptEditorDockPanel.Caption, 'Редактор') then
    ScriptEditorDockPanel.Caption := UiText('Редактор');
  if Assigned(NameEdit) then NameEdit.TextPrompt := UiText('Название скрипта');
  if Assigned(ScriptCodeDockPanel) and IsUiText(ScriptCodeDockPanel.Caption, 'Код') then
    ScriptCodeDockPanel.Caption := UiText('Код');
  if Assigned(ScriptVariablesDockPanel) and IsUiText(ScriptVariablesDockPanel.Caption, 'Переменные') then
    ScriptVariablesDockPanel.Caption := UiText('Переменные');
  if Assigned(VarDefaultEdit) then VarDefaultEdit.TextPrompt := UiText('Значение по умолчанию');
  if Assigned(VarValueAddButton) and IsUiText(VarValueAddButton.Text, 'Добавить элемент') then
    VarValueAddButton.Text := UiText('Добавить элемент');
  if Assigned(VarValueDeleteButton) and IsUiText(VarValueDeleteButton.Text, 'Удалить элемент') then
    VarValueDeleteButton.Text := UiText('Удалить элемент');
  if Assigned(VarRunValueSaveButton) and IsUiText(VarRunValueSaveButton.Text, 'Сохранить Value') then
    VarRunValueSaveButton.Text := UiText('Сохранить Value');
  if Assigned(VarRequiredCheck) and IsUiText(VarRequiredCheck.Text, 'Обязательная') then
    VarRequiredCheck.Text := UiText('Обязательная');
  if Assigned(VarListCheck) and IsUiText(VarListCheck.Text, 'Список') then
    VarListCheck.Text := UiText('Список');
  if Assigned(VarSecretCheck) and IsUiText(VarSecretCheck.Text, 'Секретная') then
    VarSecretCheck.Text := UiText('Секретная');
  if Assigned(VarAddButton) and IsUiText(VarAddButton.Text, 'Новая переменная') then
    VarAddButton.Text := UiText('Новая переменная');
  if Assigned(VarSaveButton) and IsUiText(VarSaveButton.Text, 'Сохранить переменную') then
    VarSaveButton.Text := UiText('Сохранить переменную');
  if Assigned(VarDeleteButton) and IsUiText(VarDeleteButton.Text, 'Удалить переменную') then
    VarDeleteButton.Text := UiText('Удалить переменную');
  if Assigned(ScriptServersDockPanel) and IsUiText(ScriptServersDockPanel.Caption, 'Серверы') then
    ScriptServersDockPanel.Caption := UiText('Серверы');
  if Assigned(RunTitleLabel) and IsUiText(RunTitleLabel.Text, 'Выберите серверы') then
    RunTitleLabel.Text := UiText('Выберите серверы');
  if Assigned(ServerSearchEdit) then ServerSearchEdit.TextPrompt := UiText('Поиск серверов');
  if Assigned(ShowSelectedCheck) and IsUiText(ShowSelectedCheck.Text, 'Только выбранные') then
    ShowSelectedCheck.Text := UiText('Только выбранные');
  if Assigned(SelectAllServersButton) and IsUiText(SelectAllServersButton.Text, 'Выбрать все') then
    SelectAllServersButton.Text := UiText('Выбрать все');
  if Assigned(UnselectAllServersButton) and IsUiText(UnselectAllServersButton.Text, 'Снять выбор') then
    UnselectAllServersButton.Text := UiText('Снять выбор');
  if Assigned(ParallelismLabel) and IsUiText(ParallelismLabel.Text, 'Параллельно (0 — все):') then
    ParallelismLabel.Text := UiText('Параллельно (0 — все):');
  if Assigned(RetryButton) and IsUiText(RetryButton.Text, 'Повторить выбранные') then
    RetryButton.Text := UiText('Повторить выбранные');
  if Assigned(ActSelectAllServers) and IsUiText(ActSelectAllServers.Text, 'Выбрать все') then
    ActSelectAllServers.Text := UiText('Выбрать все');
  if Assigned(ActSelectAllServers) then ActSelectAllServers.Hint := UiText('Выбрать все серверы текущего списка с учётом поиска');
  if Assigned(ActUnselectAllServers) and IsUiText(ActUnselectAllServers.Text, 'Снять выбор') then
    ActUnselectAllServers.Text := UiText('Снять выбор');
  if Assigned(ActUnselectAllServers) then ActUnselectAllServers.Hint := UiText('Снять выбор серверов текущего списка с учётом поиска');
  if Assigned(ActAdd) and IsUiText(ActAdd.Text, 'Добавить') then
    ActAdd.Text := UiText('Добавить');
  if Assigned(ActAddTransient) and IsUiText(ActAddTransient.Text, 'Одноразовый скрипт') then
    ActAddTransient.Text := UiText('Одноразовый скрипт');
  if Assigned(ActEdit) and IsUiText(ActEdit.Text, 'Изменить') then
    ActEdit.Text := UiText('Изменить');
  if Assigned(ActDelete) and IsUiText(ActDelete.Text, 'Удалить') then
    ActDelete.Text := UiText('Удалить');
  if Assigned(ActRunMode) and IsUiText(ActRunMode.Text, 'Запустить') then
    ActRunMode.Text := UiText('Запустить');
  if Assigned(ActSave) and IsUiText(ActSave.Text, 'Сохранить') then
    ActSave.Text := UiText('Сохранить');
  if Assigned(ActCancel) and IsUiText(ActCancel.Text, 'Отмена') then
    ActCancel.Text := UiText('Отмена');
  if Assigned(ActFormat) and IsUiText(ActFormat.Text, 'Формат') then
    ActFormat.Text := UiText('Формат');
  if Assigned(ActFind) and IsUiText(ActFind.Text, 'Поиск') then
    ActFind.Text := UiText('Поиск');
  if Assigned(ActReplace) and IsUiText(ActReplace.Text, 'Замена') then
    ActReplace.Text := UiText('Замена');
  if Assigned(ActWrap) and IsUiText(ActWrap.Text, 'Перенос: вкл') then
    ActWrap.Text := UiText('Перенос: вкл');
  if Assigned(ActRetry) and IsUiText(ActRetry.Text, 'Повторить выбранные') then
    ActRetry.Text := UiText('Повторить выбранные');
  if Assigned(ActRetry) and IsUiText(ActRetry.Text, 'Назад') then
    ActRetry.Text := UiText('Назад');
  if Assigned(ActExecute) and IsUiText(ActExecute.Text, 'Выполнить') then
    ActExecute.Text := UiText('Выполнить');
end;

constructor TNTizginScriptsPane.Create(AOwner: TComponent);
begin
  inherited;
  FFavorites := LoadScriptFavorites;
  BindListRules(ScriptList, 'Scripts.Pane.ScriptList');
  BindListRules(VariableList, 'Scripts.Pane.VariableList');
  BindListRules(VariableValuesList, 'Scripts.Pane.VariableValuesList');
  BindListRules(ServerList, 'Scripts.Pane.ServerList');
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
  FResults := TScriptResultsPanel.Create(Self);
  FResults.Parent := RootLayout;
  FResults.OnSave := ApplyResultFormat;
  FFormatButton := TButton.Create(Self);
  FFormatButton.Parent := EditorStatusLabel;
  FFormatButton.Align := TAlignLayout.Right;
  FFormatButton.Width := 158;
  FFormatButton.Text := 'Формат результата';
  FFormatButton.OnClick := ConfigureResults;
  FTableButton := TButton.Create(Self);
  FTableButton.Parent := RunTitleLabel;
  FTableButton.Align := TAlignLayout.Right;
  FTableButton.Width := 90;
  FTableButton.Text := UiText('Таблица');
  FTableButton.OnClick := OpenResults;
  FTableButton.Visible := False;
  ActWrap.Checked := True;
  ActWrap.Text := UiText('Перенос: вкл');
  ServerList.SearchOptions := [soIgnoreCase, soVisibleColumnsOnly,
    soWrapAround, soRespectFilters];
  ShowSelectedCheck.IsChecked := False;
  OutcomeFilterCombo.ItemIndex := 0;
  BuildWorkspace;
end;

destructor TNTizginScriptsPane.Destroy;
begin
  FreeAndNil(FChecks);
  if FWorkspace <> nil then FWorkspace.OnResize := nil;
  if FRunner <> nil then
  begin
    FRunner.OnProgress := nil;
    FRunner.OnBatchState := nil;
  end;
  FFavorites.Free;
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
  if FServerRepository <> nil then
  begin
    FGroups := FServerRepository.LoadGroups;
    FGroup.Items.Clear;
    FGroup.Items.Add('Все группы');
    for var Group in FGroups do FGroup.Items.Add(Group.Name);
    FGroup.ItemIndex := 0;
  end;
  FRunner := TNTizginScriptRunService.Create(Self, ADatabase, AServerRepository);
  FRunner.OnProgress := HandleRunProgress;
  FRunner.OnBatchState := HandleBatchState;
  LoadRunHistory;
  ReloadScripts;
end;

procedure TNTizginScriptsPane.SetServers(const AServers: TLocalServerArray);
begin
  FServers := Copy(AServers);
  var Valid := TDictionary<Integer, Boolean>.Create;
  try
    for var Server in FServers do
      if FSelectedServerIds.ContainsKey(Server.Id) then Valid.AddOrSetValue(Server.Id,True);
    FSelectedServerIds.Free;
    FSelectedServerIds := Valid;
    Valid := nil;
  finally Valid.Free; end;
  RefreshServerList;
end;

function TNTizginScriptsPane.TryHandleScriptEditorKey(var Key: Word;
  var KeyChar: WideChar; Shift: TShiftState): Boolean;
begin
  if HandleListKey(VariableValuesList, Key, KeyChar, Shift) then Exit(True);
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
  FResults.Colors(ABackground, ASurface, AText, AAccent, ServerList.ThemeName);
  FWorkspace.Fill.Color := ABackground;
  FText := AText;
  FAccent := AAccent;
  for var I := 0 to ComponentCount-1 do
    if Components[I] is TLabel then
    begin
      var L := TLabel(Components[I]);
      L.StyledSettings := L.StyledSettings - [TStyledSetting.FontColor];
      L.TextSettings.FontColor := AText;
    end;
  for var C in [ShowSelectedCheck,VarListCheck,VarSecretCheck,VarRequiredCheck] do
  begin
    C.StyledSettings := C.StyledSettings - [TStyledSetting.FontColor];
    C.TextSettings.FontColor := AText;
  end;
  FOutput.StyledSettings := FOutput.StyledSettings - [TStyledSetting.FontColor];
  FOutput.TextSettings.FontColor := AText;
  RefreshWorkspace;
  ParallelismLabel.TextSettings.FontColor := AText;
  ParallelismSpinBox.TextSettings.FontColor := AText;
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
  for var Pass := 0 to 1 do
    for Script in FScripts do
      if ((FFavorites.IndexOf(Script.Id.ToString) >= 0) = (Pass = 0)) and
        ((Filter = '') or ContainsText(Script.Name, Filter) or
         ContainsText(Script.Body, Filter)) then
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
      if FFavorites.IndexOf(Item.ID) >= 0 then Item.Title := '★ ' + Item.Title;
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

    if (FPage = spResults) and ((FRunner = nil) or not FRunner.Active) then Exit;
    for Server in FServers do
    begin
      if (FPage = spResults) and not FRunTaskStates.ContainsKey(Server.Id) then Continue;
      if (FPage = spLaunch) and (FGroup.ItemIndex > 0) and
        (FGroup.ItemIndex <= Length(FGroups)) and
        (Server.GroupId <> FGroups[FGroup.ItemIndex-1].Id) then Continue;
      if (FPage = spLaunch) and ShowSelectedCheck.IsChecked and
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
      Item.Text := Format('%s:%d',[Server.Host,Server.Port]);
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
    RefreshCount;
  end;
end;

procedure TNTizginScriptsPane.ConfigureResults(Sender: TObject);
var
  Sample: string;
  Context: TNTizginScriptRunContext;
begin
  if (FRunner = nil) or FRunner.Active then Exit;
  Sample := '';
  if FEditingId <> 0 then
    for var Run in FRunHistory do
      if (Run.ScriptId = FEditingId) and (Run.SuccessCount > 0) then
      begin
        for var Target in FRunner.RunRepository.LoadTargets(Run.Id) do
          if (Target.FinalOutcome = sroSuccess) and (Target.Output.Trim <> '') then
          begin
            Context.Values := ReadTargetVariables(Target.ResolvedVariablesJson);
            Sample := MaskScriptSecrets(Target.Output,Context);
            Break;
          end;
        Break;
      end;
  FResults.Configure(FResultFormat, Sample);
end;

procedure TNTizginScriptsPane.ApplyResultFormat(const Definition: string);
begin
  if FEditingId <> 0 then
  begin
    FRepository.SaveResultFormat(FEditingId,Definition);
    for var I := 0 to High(FRunHistory) do
      if FRunHistory[I].ScriptId = FEditingId then
        FRunHistory[I].CurrentResultFormat := Definition;
    UpdateActions;
  end;
  FResultFormat := Definition;
  if Definition = '' then EditorStatusLabel.Text := 'Текст'
  else EditorStatusLabel.Text := 'Таблица JSON';
end;

function TNTizginScriptsPane.ShowTable(RunId: Int64): Boolean;
begin
  Result := False;
  if RunId = 0 then Exit;
  for var Run in FRunHistory do
    if Run.Id = RunId then
    begin
      if (Run.ResultFormat = '') and (Run.CurrentResultFormat = '') then Exit;
      try
        FResults.Display(Run,FRunner.RunRepository.LoadTargets(RunId));
        Result := True;
      except
        on E: Exception do RunStatusLabel.Text := 'Ошибка отчёта: ' + E.Message;
      end;
      Exit;
    end;
end;

procedure TNTizginScriptsPane.OpenResults(Sender: TObject);
begin
  if FHistoryMode then ShowTable(FSelectedHistoryRunId);
end;

procedure TNTizginScriptsPane.LoadRunHistory;
var
  Run: TScriptRunSnapshot;
begin
  if (FRunner = nil) or (FRunner.RunRepository = nil) then Exit;
  FRunHistory := FRunner.RunRepository.LoadRuns;
  FChangingHistory := True;
  RunHistoryCombo.Items.BeginUpdate;
  try
    RunHistoryCombo.Items.Clear;
    RunHistoryCombo.Items.Add('Выберите запуск…');
    for Run in FRunHistory do
      RunHistoryCombo.Items.Add(FormatDateTime('dd.mm.yyyy hh:nn', Run.StartedAt) +
        ' · ' + Run.ScriptName + Format(' (%d/%d)', [Run.SuccessCount, Run.TotalCount]));
  finally
    RunHistoryCombo.Items.EndUpdate;
    FChangingHistory := False;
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
    var Successful := 0;
    for var Target in FHistoryTargets do
      if Target.FinalOutcome = sroSuccess then Inc(Successful);
    RunStatusLabel.Text := Format('Успешно %d из %d',[Successful,Length(FHistoryTargets)]);
    RunTitleLabel.Text := 'История запуска';
  end
  else
  begin
    SetLength(FHistoryTargets, 0);
    RunTitleLabel.Text := UiText('Выберите серверы');
  end;
  RefreshServerList;
  UpdateActions;
end;

procedure TNTizginScriptsPane.RunHistoryComboChange(Sender: TObject);
begin
  if FChangingHistory then Exit;
  FOutput.Visible := False;
  FOutputClose.Visible := False;
  if RunHistoryCombo.ItemIndex <= 0 then LoadHistoryRun(0)
  else if RunHistoryCombo.ItemIndex - 1 <= High(FRunHistory) then
    LoadHistoryRun(FRunHistory[RunHistoryCombo.ItemIndex - 1].Id);
end;

procedure TNTizginScriptsPane.OutcomeFilterComboChange(Sender: TObject);
begin
  if FPage = spResults then FOutcomeIndex := OutcomeFilterCombo.ItemIndex;
  RefreshServerList;
end;

procedure TNTizginScriptsPane.ServerSearchEditChangeTracking(Sender: TObject);
begin
  if FPage = spResults then FHistoryQuery := ServerSearchEdit.Text
  else FServerQuery := ServerSearchEdit.Text;
  ServerList.SearchText := Trim(ServerSearchEdit.Text);
end;

procedure TNTizginScriptsPane.ShowHistoricalTarget(
  const ATarget: TScriptTargetSnapshot);
var
  Lines: TStringList;
  Context: TNTizginScriptRunContext;
  Binding: TNTizginScriptVariableBinding;
  DisplayValue: string;
begin
  Lines := TStringList.Create;
  try
    Lines.Add(ATarget.ServerName + ' (' + ATarget.Host + ':' + ATarget.Port.ToString + ')');
    Lines.Add('Outcome: ' + ScriptRunOutcomeToDb(ATarget.FinalOutcome));
    Lines.Add('Stage: ' + ScriptRunStageToDb(ATarget.FinalStage));
    if ATarget.ErrorCode <> '' then Lines.Add('Error code: ' + ATarget.ErrorCode);
    if ATarget.HasExitCode then Lines.Add('Exit code: ' + ATarget.ExitCode.ToString);
    Context.Values := ReadTargetVariables(ATarget.ResolvedVariablesJson);
    Lines.Add('Variables:');
    for Binding in Context.Values do
    begin
      if Binding.VariableDef.IsSecret then DisplayValue := '<redacted>'
      else DisplayValue := Binding.Value;
      Lines.Add('  ' + Binding.VariableDef.Name + ' = ' + DisplayValue);
    end;
    if ATarget.Output <> '' then
    begin
      Lines.Add('');
      Lines.Add('Output:');
      Lines.Add(MaskScriptSecrets(ATarget.Output, Context));
    end;
    if ATarget.ErrorText <> '' then
    begin
      Lines.Add('');
      Lines.Add('Error:');
      Lines.Add(MaskScriptSecrets(ATarget.ErrorText, Context));
    end;
    DisplayOutput(Lines.Text);
  finally
    Lines.Free;
  end;
end;

function TNTizginScriptsPane.BuildRetryContexts(
  const ATargets: TScriptTargetSnapshotArray): TNTizginScriptRunContextArray;
var
  I: Integer;
begin
  SetLength(Result, Length(ATargets));
  for I := 0 to High(ATargets) do
  begin
    if not ResolveCurrentServer(ATargets[I].ServerId, Result[I].Server) then
      raise Exception.CreateFmt('Сервер %s (#%d) больше не существует.',
        [ATargets[I].ServerName, ATargets[I].ServerId]);
    Result[I].Values := ReadTargetVariables(ATargets[I].ResolvedVariablesJson);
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
  if (FPage <> spResults) or FResults.Visible or not FHistoryMode then Exit;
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
  var VisibleChecked := 0;
  for I := 0 to ServerList.NavigationItemCount-1 do
    if ServerList.IsItemChecked(ServerList.NavigationItemIndex(I)) then Inc(VisibleChecked);
  if not ConfirmTargets(Length(Selected), Length(Selected)-VisibleChecked) then Exit;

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
  Contexts := BuildRetryContexts(Selected);
  for var TargetContext in Contexts do
    for var Binding in TargetContext.Values do
      if Binding.VariableDef.Decl.SessionOnly then
      begin
        ShowMessage('Значение '+Binding.VariableDef.Name+' не сохранено в истории. Запустите скрипт из редактора.');
        Exit;
      end;
  Script := Default(TNTizginScript);
  Script.Id := Run.ScriptId;
  Script.Name := Run.ScriptName;
  Script.Body := Run.ScriptBody;
  Script.ResultFormat := Run.ResultFormat;
  var Validated: TNTizginScriptRunContextArray;
  var Problems: TScriptReport;
  CheckBeforeRun(Script.Body,Contexts,Validated,Problems);
  if Length(Validated) < Length(Contexts) then
  begin
    var Reason := '';
    for var P in Problems do
      if (P.Level = siError) and (Length(Reason) < 360) then
        Reason := Reason + sLineBreak + P.MessageText;
    if Length(Validated) = 0 then
    begin
      ShowMessage('Повторный запуск остановлен.' + Reason);
      Exit;
    end;
    if not ConfirmNTizginAction(Format('Повторить на %d из %d серверов?',
      [Length(Validated), Length(Contexts)]) + Reason) then Exit;
    Contexts := Validated;
  end;
  FRunStages.Clear;
  FRunTaskStates.Clear;
  FRunOutcomes.Clear;
  FRunTexts.Clear;
  FHistoryMode := False;
  FSelectedHistoryRunId := 0;
  FChangingHistory := True;
  try RunHistoryCombo.ItemIndex := 0; finally FChangingHistory := False; end;
  FRunner.ParallelLimit := Round(ParallelismSpinBox.Value);
  SetPage(spLaunch);
  try
    FRunner.StartWithContexts(Script, Contexts, Run.Id);
  except
    on E: Exception do
    begin
      OpenHistory(Run.Id);
      ShowMessage(E.Message);
      Exit;
    end;
  end;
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
  if FHasEditor and (FEditingId = AId) then Exit;
  if not CanDiscard then
  begin
    RefreshScriptList;
    Exit;
  end;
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
    FVariables := FRepository.LoadScriptVariables(FRepository.LoadScript(FEditingId));
  if FSelectedVariableId<>0 then
  begin
    var Selected := CurrentVariable;
    if Selected.Id=0 then ClearVariableEditor
    else
    begin
      LoadVariableEditor(Selected);
      RefreshRunValueEditor;
    end;
  end;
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
  if FChecks <> nil then FChecks.InvalidateCheck;
  if FVarsTab <> nil then FVarsTab.Text := Format('Переменные (%d)',[Length(FVariables)]);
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
      if Variable.Decl.Line>0 then
        Item.SetField('kind',Variable.Decl.Kind+IfThen(Variable.IsList,'[]',''))
      else if Variable.IsList then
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
        Value := Variable.DisplayDefault(Source);
      end;
      if Variable.Decl.SessionOnly then Source := UiText('Сеанс');
      if not VariableEnabled(Variable) then
        Item.SetField('value','—')
      else if Variable.IsSecret and (Value <> '') then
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
  for var C in TArray<TControl>.Create(VarNameEdit,VarLabelEdit,VarDefaultEdit,
    VarRequiredCheck,VarListCheck,VarSecretCheck,VarSaveButton,VarDeleteButton) do C.Enabled := True;
  VarNameEdit.Text := '';
  VarLabelEdit.Text := '';
  VarDefaultEdit.Text := '';
  VarDefaultEdit.Password := False;
  VarRunValueEdit.Text := '';
  VarRunValueSaveButton.Enabled := False;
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
  for var C in TArray<TControl>.Create(VarNameEdit,VarLabelEdit,VarDefaultEdit,
    VarRequiredCheck,VarListCheck,VarSecretCheck,VarSaveButton,VarDeleteButton) do
    C.Enabled := AVariable.Decl.Line=0;
  VarNameEdit.Text := AVariable.Name;
  VarLabelEdit.Text := AVariable.LabelText;
  VarDefaultEdit.Password := AVariable.IsSecret;
  if AVariable.Decl.SessionOnly then VarDefaultEdit.Text := ''
  else VarDefaultEdit.Text := AVariable.DefaultValue;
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

function TNTizginScriptsPane.VariableEnabled(const V: TNTizginScriptVariable): Boolean;
begin
  if V.Decl.Condition='' then Exit(True);
  var Bindings: TScriptBindings;
  ReadChecks(Bindings);
  Result := DeclarationEnabled(V.Decl,Bindings);
end;

function TNTizginScriptsPane.SyncTransient: Boolean;
begin
  Result := True;
  if not FTransientMode then Exit;
  var Schema: TVarDeclarations;
  var Line: Integer;
  var Error: string;
  if not ReadDeclarations(FDocument.Text,Schema,Line,Error) then
  begin
    ShowMessage(Format('@var (%d) %s',[Line,Error]));
    Exit(False);
  end;
  var Updated: TNTizginScriptVariableArray := nil;
  var LastId := 0;
  for var Old in FVariables do
  begin
    if Old.Id>LastId then LastId := Old.Id;
    if Old.Decl.Line=0 then Updated := Updated+[Old];
  end;
  for var D in Schema do
  begin
    var V := Default(TNTizginScriptVariable);
    V.Name := D.Name;
    Inc(LastId);
    V.Id := LastId;
    ApplyDeclaration(V,D);
    for var Old in FVariables do
      if SameText(Old.Name,D.Name) then
      begin
        if Old.Decl.Line=0 then
        begin
          ShowMessage('Уже есть ручная переменная '+D.Name);
          Exit(False);
        end;
        V.Id := Old.Id;
        if (Old.Decl.Kind=D.Kind) and (Old.IsList=D.IsList) and
           (Old.DefaultValue<>Old.Decl.Fallback) then V.DefaultValue := Old.DefaultValue;
      end;
    Updated := Updated+[V];
  end;
  FVariables := Updated;
  ClearVariableEditor;
  RefreshVariableList;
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
    ((FEditingId <> 0) or FTransientMode) and VariableEnabled(Variable);
  VarRunValueSaveButton.Enabled := VarRunValueEdit.Enabled;
  VarRunValueSaveButton.Text := 'Сохранить значение';
  VarRunValueEdit.Password := Variable.IsSecret;
  if Variable.Id = 0 then
  begin
    VarRunValueEdit.TextPrompt := UiText('Выберите переменную');
    Exit;
  end;

  ServerId := FSelectedRunServerId;
  if ServerId <> 0 then
    TargetText := 'сервер №' + ServerId.ToString
  else
    TargetText := 'общее';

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
    Value := Variable.DisplayDefault(Source);
  end;
  if Variable.Decl.SessionOnly then Source := UiText('Сеанс');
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
  if Variable.Decl.SessionOnly then VarRunValueSaveButton.Text := UiText('Применить на сеанс')
  else VarRunValueSaveButton.Text := 'Сохранить значение (' + TargetText + ')';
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
  var Count := 0;
  for I := 0 to VariableValuesList.Items.Count - 1 do
    if VariableValuesList.Items[I].ID <> PendingListItem then
    begin
      Values[Count] := VariableValuesList.Items[I].FieldAsString('value');
      Inc(Count);
    end;
  SetLength(Values, Count);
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
        if not VariableEnabled(FVariables[I]) then AError := 'Условие when не выполнено'
        else if FVariables[I].IsList then
          AError := 'Список редактируется по элементам ниже.'
        else if FVariables[I].IsSecret then
          AError := 'Секретное значение редактируется в защищённом поле ниже.'
        else AError := FVariables[I].Decl.ErrorFor(AValue.ToString);
        Exit;
      end;
    Exit;
  end;
  if not SameText(AFieldName, 'name') then Exit;
  for var V in FVariables do
    if (V.Id.ToString=AItem.ID) and (V.Decl.Line>0) then
    begin
      AError := 'Измените имя в объявлении @var';
      Exit;
    end;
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
    FinishListRow(VariableValuesList, AItem, ANewValue.ToString);
end;

procedure TNTizginScriptsPane.ValueToolClick(Sender: TObject);
var
  Values: TArray<string>;
  Initial: string;
begin
  if not VariableList.CommitEdit or not VariableValuesList.CommitEdit then Exit;
  var V := CurrentVariable;
  var Target := vtCopy;
  if (V.Id<>0) and VarRunValueEdit.Enabled and (V.IsList=VarListCheck.IsChecked) then
  begin
    if V.IsSecret and not V.IsList then Target := vtSecret
    else if not V.IsSecret and V.IsList then Target := vtAddressList
    else if not V.IsSecret then
    begin
      Target := vtAddress;
      Initial := VarRunValueEdit.Text;
    end;
  end;
  if not ChooseValue(Sender,Target,Initial,Values,V.Decl.Generate) or (FSelectedVariableId<>V.Id) then Exit;
  if Target=vtAddressList then
  begin
    VariableValuesList.Items.BeginUpdate;
    try
      for var Value in Values do
      begin
        var Item := VariableValuesList.Items.Add;
        Item.SetField('value',Value);
        Item.Title := Value;
      end;
    finally
      VariableValuesList.Items.EndUpdate;
    end;
    VariableValuesList.ScrollToItem(VariableValuesList.Items.Count-1);
  end
  else VarRunValueEdit.Text := Values[0];
end;

procedure TNTizginScriptsPane.VarValueAddClick(Sender: TObject);
begin
  AddListRow(VariableValuesList);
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
  if VarRunValueEdit.Enabled then
    ShowVariableChoices(FChoiceMenu,VariableList,CurrentVariable,VarRunValueEdit.Text,ChoiceClick);
end;

procedure TNTizginScriptsPane.ChoiceClick(Sender: TObject);
begin
  var Item := TMenuItem(Sender);
  if (Item.Tag<>FSelectedVariableId) or not VarRunValueEdit.Enabled then Exit;
  VarRunValueEdit.Text := Item.Hint;
  VarRunValueSaveClick(Self);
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
  if Variable.IsList and not VariableValuesList.CommitEdit then Exit;
  var Error := DeclaredValueError(Variable.Decl,IfThen(Variable.IsList,CurrentListValue,VarRunValueEdit.Text));
  if Error<>'' then
  begin
    ShowMessage(Variable.DisplayLabel+' — '+Error);
    Exit;
  end;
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
  RefreshCount;
end;

procedure TNTizginScriptsPane.ShowSelectedCheckChange(Sender: TObject);
begin
  RefreshServerList;
end;

procedure TNTizginScriptsPane.SelectServersExecute(Sender: TObject);
var
  I, ServerId: Integer;
begin
  if (FRunner <> nil) and FRunner.Active then Exit;
  if Sender = ActSelectAllServers then
    ServerList.CheckAll(ucsVisibleItems)
  else
    ServerList.UncheckAll(ucsVisibleItems);
  { Bulk checks emit a batch event, not OnItemCheckChanged. Keep selections
    outside the current list/filter while synchronizing the displayed items. }
  if not FHistoryMode then
  begin
    for I := 0 to ServerList.Items.Count - 1 do
      if TryStrToInt(ServerList.Items[I].ID, ServerId) then
        if ServerList.IsItemChecked(I) then
          FSelectedServerIds.AddOrSetValue(ServerId, True)
        else
          FSelectedServerIds.Remove(ServerId);
    if (Sender = ActUnselectAllServers) and ShowSelectedCheck.IsChecked then
      RefreshServerList;
  end;
  UpdateActions;
end;

procedure TNTizginScriptsPane.SelectServersActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := RunPanel.Visible and
    (ServerList.Items.Count > 0) and ((FRunner = nil) or not FRunner.Active);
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
procedure TNTizginScriptsPane.BuildWorkspace;
  procedure Place(C: TControl; Host: TFmxObject; Side: TAlignLayout; Size: Single);
  begin
    C.Align := TAlignLayout.None;
    C.Parent := Host;
    C.Margins.Rect := RectF(0,0,0,0);
    if Side in [TAlignLayout.Left,TAlignLayout.Right] then
    begin
      C.Width := Size;
      C.Margins.Right := 6;
      if Side = TAlignLayout.Left then C.Position.X := 10000
      else C.Position.X := -10000;
    end
    else if Side in [TAlignLayout.Top,TAlignLayout.Bottom] then
    begin
      C.Height := Size;
      C.Position.Y := 10000;
    end;
    C.Align := Side;
  end;
  function Bar(Host: TFmxObject; Side: TAlignLayout; Size: Single): TLayout;
  begin
    Result := TLayout.Create(Self);
    Place(Result,Host,Side,Size);
    Result.Padding.Rect := RectF(8,6,4,6);
  end;
  function Btn(Host: TFmxObject; const Caption: string; W: Single;
    Handler: TNotifyEvent; Side: TAlignLayout = TAlignLayout.Left): TButton;
  begin
    Result := TButton.Create(Self);
    Place(Result,Host,Side,W);
    Result.Text := Caption;
    Result.OnClick := Handler;
  end;
  function LabelIn(Host: TFmxObject; const S: string): TLabel;
  begin
    Result := TLabel.Create(Self);
    Place(Result,Host,TAlignLayout.Client,0);
    Result.StyledSettings := [];
    Result.Text := S;
  end;
  procedure MenuEntry(const Caption: string; Command: TAction);
  begin
    var Entry := TMenuItem.Create(FMenu);
    Entry.Text := Caption;
    Entry.TagObject := Command;
    Entry.OnClick := MenuClick;
    FMenu.AddObject(Entry);
  end;
  procedure Column(Grid: TUniListView; const Field, Title: string; W: Single);
  begin
    var C := Grid.Columns.Add;
    C.FieldName := Field;
    C.Caption := Title;
    C.ReadOnly := True;
    C.Sortable := True;
    if W = 0 then C.WidthMode := ucwmFill else C.Width := W;
  end;
begin
  // Keep the streamed controls and their event bindings alive for the entire
  // frame lifetime. Navigation only changes visibility, never document ownership.
  ScriptsDockPane.Visible := False;
  ScriptEditorInnerDockPane.Visible := False;
  FWorkspace := TRectangle.Create(Self);
  FWorkspace.Parent := RootLayout;
  FWorkspace.Align := TAlignLayout.Client;
  FWorkspace.Stroke.Kind := TBrushKind.None;
  FWorkspace.Fill.Color := ScriptList.BackgroundColor;
  FText := ScriptList.TextColor;
  FAccent := ScriptList.AccentColor;
  FCatalog := Bar(FWorkspace,TAlignLayout.Left,244);
  var CatalogBar := Bar(FCatalog,TAlignLayout.Top,44);
  LabelIn(CatalogBar,'Скрипты').TextSettings.Font.Size := 16;
  var Add := Btn(CatalogBar,'+',34,AddExecute,TAlignLayout.Right);
  Add.Hint := 'Новый скрипт';
  Add.ShowHint := True;
  var Once := Btn(CatalogBar,'</>',44,AddTransientExecute,TAlignLayout.Right);
  Once.Hint := UiText('Одноразовый скрипт');
  Once.ShowHint := True;
  Place(ScriptSearchBorder,FCatalog,TAlignLayout.Top,34);
  ScriptSearchBorder.Margins.Bottom := 8;
  Place(ScriptList,FCatalog,TAlignLayout.Client,0);
  ScriptList.ViewMode := uvmList;
  ScriptList.Actions.Clear;
  ScriptList.Columns.Clear;
  ScriptList.ListRowHeight := 40;
  ScriptList.ContentPadding := 0;
  Column(ScriptList,'title','Скрипт',0);
  Column(ScriptList,'detail','Язык',74);

  var Body := Bar(FWorkspace,TAlignLayout.Client,0);
  FHeader := Bar(Body,TAlignLayout.Top,48);
  FToggle := Btn(FHeader,'☰',36,Navigate);
  FToggle.Hint := 'Показать или скрыть скрипты';
  FToggle.ShowHint := True;
  FEditorTab := Btn(FHeader,'Редактор',96,Navigate);
  FLaunchTab := Btn(FHeader,'Запуск',84,Navigate);
  FHistoryTab := Btn(FHeader,'Результаты',108,Navigate);
  FMore := Btn(FHeader,'•••',42,MenuClick,TAlignLayout.Right);
  FNext := Btn(FHeader,'К запуску',108,RunModeExecute,TAlignLayout.Right);
  FSaveButton := Btn(FHeader,'Сохранить',108,SaveExecute,TAlignLayout.Right);
  FCaption := LabelIn(FHeader,'');
  FMenu := TPopupMenu.Create(Self);
  FFavorite := TMenuItem.Create(FMenu);
  FFavorite.Name := 'WorkspaceFavorite';
  FFavorite.OnClick := ToggleFavorite;
  FMenu.AddObject(FFavorite);
  MenuEntry('Создать копию',nil);
  MenuEntry('Найти',ActFind);
  MenuEntry('Заменить',ActReplace);
  MenuEntry('Форматировать код',ActFormat);
  MenuEntry('Перенос строк',ActWrap);
  FShellHistoryMenu := TMenuItem.Create(FMenu);
  FShellHistoryMenu.Name := 'ShellHistoryMenu';
  FShellHistoryMenu.Text := UiText('История Bash в терминале');
  FMenu.AddObject(FShellHistoryMenu);
  for var Mode := Low(TScriptHistoryMode) to High(TScriptHistoryMode) do
  begin
    var Choice := TMenuItem.Create(FMenu);
    FShellHistoryItems[Mode] := Choice;
    Choice.Text := ScriptHistoryCaption(Mode);
    Choice.Tag := Ord(Mode);
    Choice.OnClick := ShellHistoryClick;
    FShellHistoryMenu.AddObject(Choice);
  end;
  MenuEntry('Закрыть редактор',ActCancel);
  MenuEntry('Удалить скрипт',ActDelete);

  Place(EditorPanel,Body,TAlignLayout.Client,0);
  Place(ScriptNameBorder,EditorPanel,TAlignLayout.Top,36);
  ScriptNameBorder.Margins.Rect := RectF(8,0,10,0);
  FTabs := Bar(EditorPanel,TAlignLayout.Top,44);
  FCodeTab := Btn(FTabs,'Код',64,Navigate);
  FVarsTab := Btn(FTabs,'Переменные',152,Navigate);
  Place(FFormatButton,FTabs,TAlignLayout.Left,150);
  FFormatButton.Text := 'Формат вывода';
  FPin := Btn(FTabs,'Закрепить справа',154,Navigate,TAlignLayout.Right);
  Place(EditorFindHost,EditorPanel,TAlignLayout.Client,0);
  EditorFindHost.Margins.Rect := RectF(8,0,8,0);
  FChecks := TScriptCheckPanel.Attach(EditorFindHost,CodeEditor);
  FChecks.ReadBindings := ReadChecks;
  FVariableScroll := TVertScrollBox.Create(Self);
  Place(FVariableScroll,EditorPanel,TAlignLayout.Right,400);
  Place(VariablePanel,FVariableScroll,TAlignLayout.Top,680);
  VariableList.Height := 182;
  VarNameEdit.TextPrompt := 'Имя переменной';
  VarLabelEdit.TextPrompt := 'Подпись';
  VarLabelEdit.Enabled := True;
  VarAddButton.Text := UiText('Создать');
  VarSaveButton.Text := UiText('Сохранить');
  VarDeleteButton.Text := UiText('Удалить');
  var Flags := Bar(VariablePanel,TAlignLayout.Top,42);
  Flags.Position.Y := 100;
  Place(VarListCheck,Flags,TAlignLayout.Left,88);
  Place(VarSecretCheck,Flags,TAlignLayout.Left,115);
  Place(VarRequiredCheck,Flags,TAlignLayout.Left,137);
  var Buttons := Bar(VariablePanel,TAlignLayout.Top,46);
  Place(VarAddButton,Buttons,TAlignLayout.Left,100);
  Place(VarSaveButton,Buttons,TAlignLayout.Left,114);
  Place(VarDeleteButton,Buttons,TAlignLayout.Left,100);
  AttachTools(Buttons,ValueToolClick);
  FVarsTab.Name := 'WorkspaceVariables';
  FPin.Name := 'WorkspacePin';
  FHistoryTab.Name := 'WorkspaceHistory';
  FEditorTab.Name := 'WorkspaceEditor';
  FLaunchTab.Name := 'WorkspaceLaunch';
  FEmpty := LabelIn(Body,'Выберите скрипт слева или создайте новый кнопкой +');
  FEmpty.TextSettings.HorzAlign := TTextAlign.Center;
  FEmpty.WordWrap := True;

  Place(RunPanel,Body,TAlignLayout.Client,0);
  FHistoryBar := Bar(RunPanel,TAlignLayout.Top,46);
  Place(FTableButton,FHistoryBar,TAlignLayout.Right,110);
  Place(RunHistoryCombo,FHistoryBar,TAlignLayout.Client,0);
  RunTitleLabel.Visible := False;
  FControls := Bar(RunPanel,TAlignLayout.Top,46);
  Place(ServerSelectionBar,FControls,TAlignLayout.Right,244);
  Place(ShowSelectedCheck,FControls,TAlignLayout.Right,166);
  Place(OutcomeFilterCombo,FControls,TAlignLayout.Right,200);
  FGroup := TComboBox.Create(Self);
  Place(FGroup,FControls,TAlignLayout.Right,154);
  FGroup.Items.Add('Все группы');
  FGroup.ItemIndex := 0;
  FGroup.OnChange := GroupChanged;
  Place(ServerSearchEdit,FControls,TAlignLayout.Client,0);
  ServerSearchEdit.TextPrompt := 'Сервер или адрес';
  FBottom := Bar(RunPanel,TAlignLayout.Bottom,50);
  FRunButton := Btn(FBottom,'Запустить',155,ExecuteScript,TAlignLayout.Right);
  Place(RetryButton,FBottom,TAlignLayout.Right,206);
  Place(ParallelismPanel,FBottom,TAlignLayout.Right,268);
  Place(ParallelismLabel,ParallelismPanel,TAlignLayout.Left,158);
  Place(ParallelismSpinBox,ParallelismPanel,TAlignLayout.Client,0);
  Place(RunStatusLabel,FBottom,TAlignLayout.Client,0);
  FCount := LabelIn(FBottom,'');
  FOutput := TMemo.Create(Self);
  FOutput.Name := 'WorkspaceOutput';
  FRunButton.Name := 'WorkspaceRun';
  FOutput.Parent := RunPanel;
  FOutput.Align := TAlignLayout.Bottom;
  FOutput.Height := 180;
  FOutput.ReadOnly := True;
  FOutput.Visible := False;
  FOutputClose := Btn(RunPanel,'Скрыть вывод',30,Navigate,TAlignLayout.Bottom);
  FOutputClose.Visible := False;
  ServerList.ViewMode := uvmList;
  ServerList.Actions.Clear;
  ServerList.Columns.Clear;
  ServerList.ContentPadding := 0;
  ServerList.ListRowHeight := 38;
  Column(ServerList,'title','Сервер',0);
  Column(ServerList,'text','Адрес',190);
  Column(ServerList,'detail','Подключение / результат',0);
  ServerList.ShowCheckBoxes := True;
  FWorkspace.OnResize := LayoutWorkspace;
  SetPage(spEditor);
end;

procedure TNTizginScriptsPane.LayoutWorkspace(Sender: TObject);
begin
  if (FWorkspace = nil) or (csDestroying in ComponentState) then Exit;
  FCatalog.Visible := (FPage = spEditor) and
    (not FHasEditor or (not FCollapsed and ((FWorkspace.Width >= 940) or FRevealList)));
  FToggle.Visible := (FPage = spEditor) and FHasEditor;
  FPin.Visible := FWorkspace.Width >= 920;
  FPin.Text := UiText(IfThen(FPinned,'Открепить','Закрепить справа'));
  var Split := FPinned and FPin.Visible;
  EditorFindHost.Visible := not FVariablesOnly or Split;
  FVariableScroll.Visible := FVariablesOnly or Split;
  if Split then
  begin
    FVariableScroll.Align := TAlignLayout.Right;
    FVariableScroll.Width := 405;
  end
  else FVariableScroll.Align := TAlignLayout.Client;
  FGroup.Visible := (FPage = spLaunch) and (FGroup.Items.Count > 1);
  if FWorkspace.Width < 840 then
  begin
    FControls.Height := 82;
    ServerSearchEdit.Align := TAlignLayout.Top;
    ServerSearchEdit.Height := 32;
    ServerSearchEdit.Margins.Bottom := 4;
    FNext.Visible := False;
  end
  else
  begin
    ServerSearchEdit.Align := TAlignLayout.Client;
    ServerSearchEdit.Margins.Bottom := 0;
    FControls.Height := 46;
    FNext.Visible := FHasEditor and (FPage = spEditor) and
      (not FCatalog.Visible or (FWorkspace.Width >= 970));
  end;
end;

procedure TNTizginScriptsPane.RefreshWorkspace;
  procedure Active(B: TButton; Selected: Boolean);
  begin
    B.StyledSettings := B.StyledSettings - [TStyledSetting.FontColor];
    if Selected then B.TextSettings.FontColor := FAccent
    else B.TextSettings.FontColor := FText;
    if Selected then B.Opacity := 1 else B.Opacity := 0.78;
  end;
begin
  if (FWorkspace = nil) or (csDestroying in ComponentState) then Exit;
  var Idle := (FRunner = nil) or not FRunner.Active;
  Active(FEditorTab,FPage=spEditor);
  Active(FLaunchTab,FPage=spLaunch);
  Active(FHistoryTab,FPage=spResults);
  Active(FCodeTab, EditorFindHost.Visible);
  Active(FVarsTab, FVariableScroll.Visible);
  FEditorTab.Enabled := Idle;
  FLaunchTab.Enabled := Idle and FHasEditor;
  FHistoryTab.Enabled := Idle;
  FSaveButton.Visible := EditorPanel.Visible and not FTransientMode;
  FSaveButton.Enabled := FHasEditor and Idle;
  FMore.Visible := EditorPanel.Visible;
  FRunButton.Visible := (FPage = spLaunch) and Idle;
  FRunButton.Enabled := ActExecute.Enabled;
  FNext.Enabled := FHasEditor and Idle;
  FVarsTab.Text := Format('Переменные (%d)',[Length(FVariables)]);
  FCaption.Text := '';
  if FPage = spLaunch then FCaption.Text := NameEdit.Text;
  if FPage = spResults then FCaption.Text := 'История запусков';
  FCount.Visible := (FPage = spLaunch) and Idle;
  RunStatusLabel.Visible := not FCount.Visible;
  FControls.Enabled := Idle;
  ServerList.Enabled := Idle;
  RunHistoryCombo.Enabled := Idle;
  if FPage = spResults then
  begin
    if not FHistoryMode and Idle then RunStatusLabel.Text := 'Выберите запуск из истории';
  end;
  RefreshCount;
end;

procedure TNTizginScriptsPane.RefreshCount;
begin
  if FCount = nil then Exit;
  FCount.Text := Format('Выбрано %d из %d',[FSelectedServerIds.Count,Length(FServers)]);
  FRunButton.Text := Format('Запустить (%d)',[FSelectedServerIds.Count]);
  FRunButton.Enabled := ActExecute.Enabled;
end;

procedure TNTizginScriptsPane.SetPage(Page: TScriptPage);
begin
  FPage := Page;
  FOutput.Visible := False;
  FOutputClose.Visible := False;
  FOutput.Text := '';
  FEmpty.Visible := (Page = spEditor) and not FHasEditor;
  EditorPanel.Visible := (Page = spEditor) and FHasEditor;
  RunPanel.Visible := Page <> spEditor;
  FHistoryBar.Visible := Page = spResults;
  OutcomeFilterCombo.Visible := Page = spResults;
  ShowSelectedCheck.Visible := Page = spLaunch;
  RetryButton.Visible := Page = spResults;
  if Page = spResults then
  begin
    ServerSearchEdit.Text := FHistoryQuery;
    OutcomeFilterCombo.ItemIndex := FOutcomeIndex;
  end
  else if Page = spLaunch then
  begin
    ServerSearchEdit.Text := FServerQuery;
    OutcomeFilterCombo.ItemIndex := 0;
  end;
  LayoutWorkspace(nil);
  UpdateActions;
end;

procedure TNTizginScriptsPane.StartEditing;
begin
  FHasEditor := True;
  FPinned := LoadVariablePin(FEditingId);
  FVariablesOnly := False;
  FRevealList := False;
  FSelectedRunServerId := 0;
  FSelectedServerIds.Clear;
  FHistoryMode := False;
  FSelectedHistoryRunId := 0;
  FRunStages.Clear;
  FRunTaskStates.Clear;
  FRunOutcomes.Clear;
  FRunTexts.Clear;
  FServerQuery := '';
  FSourceName := NameEdit.Text;
  FSavedShellHistory := FShellHistory;
  SetPage(spEditor);
  ShowSelectedCheck.IsChecked := False;
  FGroup.ItemIndex := 0;
end;

function TNTizginScriptsPane.CanDiscard: Boolean;
begin
  Result := not FHasEditor or (not FDocument.Modified and (FSavedShellHistory = FShellHistory) and (FSourceName = NameEdit.Text));
  if not Result then
    Result := TDialogServiceSync.MessageDialog('Отменить несохранённые изменения?',
      TMsgDlgType.mtConfirmation,[TMsgDlgBtn.mbYes,TMsgDlgBtn.mbNo],TMsgDlgBtn.mbNo,0) = mrYes;
end;

procedure TNTizginScriptsPane.Navigate(Sender: TObject);
begin
  if (Sender=FVarsTab) and not SyncTransient then Exit;
  if Sender = FToggle then
  begin
    FCollapsed := FCatalog.Visible;
    FRevealList := not FCollapsed;
  end
  else if Sender = FOutputClose then
  begin
    FOutput.Visible := False;
    FOutputClose.Visible := False;
    FOutput.Text := '';
  end
  else if Sender = FEditorTab then SetPage(spEditor)
  else if Sender = FLaunchTab then RunModeExecute(Sender)
  else if Sender = FHistoryTab then OpenHistory(FSelectedHistoryRunId)
  else if Sender = FPin then
  begin
    SaveVariablePin(FEditingId, not FPinned);
    FPinned := not FPinned;
    FVariablesOnly := False;
  end
  else if (Sender = FCodeTab) or (Sender = FVarsTab) then
  begin
    FVariablesOnly := Sender = FVarsTab;
  end;
  LayoutWorkspace(nil);
  RefreshWorkspace;
end;

procedure TNTizginScriptsPane.FocusSearch;
begin
  if FResults.Visible then Exit;
  var Field := ServerSearchEdit;
  if FPage = spEditor then
  begin
    FCollapsed := False;
    FRevealList := True;
    LayoutWorkspace(nil);
    Field := SearchEdit;
  end;
  if Field.CanFocus then
  begin
    Field.SetFocus;
    Field.SelectAll;
  end;
end;

procedure TNTizginScriptsPane.ToggleFavorite(Sender: TObject);
begin
  if FTransientMode or (FEditingId <= 0) then Exit;
  var Pending := TStringList.Create;
  try
    Pending.Assign(FFavorites);
    var Index := Pending.IndexOf(FEditingId.ToString);
    if Index < 0 then Pending.Add(FEditingId.ToString) else Pending.Delete(Index);
    var Path := NTizginConfigFile('script-favorites.txt');
    ForceDirectories(ExtractFileDir(Path));
    Pending.SaveToFile(Path, TEncoding.UTF8);
    FFavorites.Assign(Pending);
  finally
    Pending.Free;
  end;
  ApplyFilter;
  RefreshScriptList;
end;

procedure TNTizginScriptsPane.ShellHistoryClick(Sender: TObject);
begin
  FShellHistory := TScriptHistoryMode(TMenuItem(Sender).Tag);
  UpdateActions;
end;

procedure TNTizginScriptsPane.MenuClick(Sender: TObject);
begin
  if Sender = FMore then
  begin
    FShellHistoryMenu.Enabled := not FTransientMode;
    if not FTransientMode and (FEditingId > 0) and (FShellHistory = FSavedShellHistory) then
    begin
      FShellHistory := FRepository.LoadScript(FEditingId).HistoryMode;
      FSavedShellHistory := FShellHistory;
    end;
    for var Mode := Low(TScriptHistoryMode) to High(TScriptHistoryMode) do
      FShellHistoryItems[Mode].IsChecked := Mode = FShellHistory;
    FFavorite.Enabled := (FEditingId > 0) and not FTransientMode;
    if FFavorites.IndexOf(FEditingId.ToString) < 0 then
      FFavorite.Text := UiText('Добавить в избранное')
    else FFavorite.Text := UiText('Убрать из избранного');
    for var I := 0 to FMenu.ItemsCount-1 do
      if FMenu.Items[I].TagObject is TAction then
        FMenu.Items[I].Enabled := TAction(FMenu.Items[I].TagObject).Enabled;
    ShowNTizginContextMenu(FMenu,FMore,FMore.LocalToScreen(PointF(0,FMore.Height)));
  end
  else if Sender is TMenuItem then
  begin
    if TMenuItem(Sender).TagObject is TAction then
      TAction(TMenuItem(Sender).TagObject).Execute
    else DuplicateScript(Sender);
  end;
end;

procedure TNTizginScriptsPane.DuplicateScript(Sender: TObject);
begin
  var CopyOfScript := CurrentScript;
  CopyOfScript.Id := 0;
  CopyOfScript.Name := CopyOfScript.Name + ' (копия)';
  if not CanDiscard then Exit;
  FSelectedId := 0;
  FTransientMode := False;
  LoadEditor(CopyOfScript);
  FSourceName := '';
  NameEdit.SetFocus;
end;

procedure TNTizginScriptsPane.GroupChanged(Sender: TObject);
begin
  if FPage = spLaunch then RefreshServerList;
end;

procedure TNTizginScriptsPane.OpenHistory(Preferred: Int64);
begin
  if (FRunner = nil) or FRunner.Active then Exit;
  SetPage(spResults);
  var Index := 0;
  for var I := 0 to High(FRunHistory) do
    if ((Preferred <> 0) and (FRunHistory[I].Id = Preferred)) or
       ((Preferred = 0) and (FRunHistory[I].ScriptId = FEditingId)) then
    begin
      Index := I+1;
      Break;
    end;
  FChangingHistory := True;
  try RunHistoryCombo.ItemIndex := Index;
  finally FChangingHistory := False; end;
  RunHistoryComboChange(nil);
end;

procedure TNTizginScriptsPane.DisplayOutput(const Value: string);
begin
  FOutput.Text := Value;
  FOutput.Visible := True;
  FOutputClose.Visible := True;
  FOutput.Height := RunPanel.Height * 0.36;
  FOutput.GoToTextBegin;
end;

function TNTizginScriptsPane.HiddenSelectionCount: Integer;
begin
  Result := FSelectedServerIds.Count;
  for var I := 0 to ServerList.NavigationItemCount-1 do
  begin
    var Index := ServerList.NavigationItemIndex(I);
    if (Index >= 0) and ServerList.IsItemChecked(Index) then Dec(Result);
  end;
end;

function TNTizginScriptsPane.ConfirmTargets(Count, Hidden: Integer): Boolean;
begin
  Result := Hidden <= 0;
  if not Result then
    Result := TDialogServiceSync.MessageDialog(Format(
      'Выбрано серверов: %d. Из них скрыто фильтром: %d. Запустить на всех выбранных?',
      [Count,Hidden]),TMsgDlgType.mtConfirmation,[TMsgDlgBtn.mbYes,TMsgDlgBtn.mbNo],
      TMsgDlgBtn.mbNo,0) = mrYes;
end;



procedure TNTizginScriptsPane.LoadEditor(const AScript: TNTizginScript);
begin
  if FEditingId<>AScript.Id then FRepository.ClearSession;
  ClearVariableEditor;
  FEditingId := AScript.Id;
  FShellHistory := AScript.HistoryMode;
  FResultFormat := AScript.ResultFormat;
  if FResultFormat = '' then EditorStatusLabel.Text := 'Текст'
  else EditorStatusLabel.Text := 'Таблица JSON';
  NameEdit.Text := AScript.Name;
  FDocument.LoadText(AScript.Body, False, leLF);
  FDocument.Identity := AScript.Id.ToString;
  FDocument.LanguageId := SyntaxFor(AScript);
  StartEditing;
  SyncVariablesFromScript(AScript);
  LoadVariables;
  UpdateActions;
end;

procedure TNTizginScriptsPane.CloseEditor;
begin
  if FRepository<>nil then FRepository.ClearSession;
  FTransientMode := False;
  FEditingId := 0;
  FShellHistory := shmAuto;
  FResultFormat := '';
  EditorStatusLabel.Text := '';
  NameEdit.Text := '';
  FDocument.NewDocument;
  SetLength(FVariables, 0);
  ClearVariableEditor;
  RefreshVariableList;
  FHasEditor := False;
  FSelectedId := 0;
  FCollapsed := False;
  SetPage(spEditor);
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
begin
  if (AFileName <> '') and TFile.Exists(AFileName) then
    DisplayOutput(FormatRunResultForDisplay(TFile.ReadAllText(AFileName,TEncoding.UTF8),AFileName));
end;
function TNTizginScriptsPane.ReadChecks(out Values: TScriptBindings): Boolean;
begin
  Result := FHasEditor and ((FEditingId > 0) or FTransientMode);
  SetLength(Values,Length(FVariables));
  for var I := 0 to High(FVariables) do
  begin
    var V := FVariables[I];
    Values[I].VariableDef := V;
    if (FRepository <> nil) and (FEditingId > 0) then
    begin
      if FSelectedRunServerId <> 0 then
        Values[I].Value := FRepository.LoadValue(FEditingId,V.Id,FSelectedRunServerId);
      if Values[I].Value = '' then
        Values[I].Value := FRepository.LoadValue(FEditingId,V.Id,0);
    end;
    if Values[I].Value = '' then Values[I].Value := V.DefaultValue;
  end;
end;

function TNTizginScriptsPane.CurrentScript: TNTizginScript;
begin
  Result := Default(TNTizginScript);
  if FEditingId <> 0 then
    Result := FRepository.LoadScript(FEditingId);
  Result.Name := Trim(NameEdit.Text);
  Result.Body := FDocument.Text;
  Result.HistoryMode := FShellHistory;
  Result.ResultFormat := FResultFormat;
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
  if not CanDiscard then Exit;
  FTransientMode := False;
  FSelectedId := 0;
  FEditingId := 0;
  FShellHistory := shmAuto;
  FResultFormat := '';
  EditorStatusLabel.Text := '';
  NameEdit.Text := 'Новый скрипт';
  FDocument.NewDocument;
  FDocument.LanguageId := 'shell';
  SetLength(FVariables, 0);
  ClearVariableEditor;
  RefreshVariableList;
  StartEditing;
  NameEdit.SetFocus;
  UpdateActions;
end;

procedure TNTizginScriptsPane.AddTransientExecute(Sender: TObject);
begin
  if not CanDiscard then Exit;
  FTransientMode := True;
  FSelectedId := 0;
  FEditingId := 0;
  FShellHistory := shmAuto;
  FResultFormat := '';
  EditorStatusLabel.Text := '';
  NameEdit.Text := 'Одноразовый - ' + FormatDateTime('dd.mm.yyyy hh:nn', Now);
  FDocument.NewDocument;
  FDocument.LanguageId := 'shell';
  SetLength(FVariables, 0);
  ClearVariableEditor;
  RefreshVariableList;
  StartEditing;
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
  SaveVariablePin(FSelectedId, False);
  for var I := 0 to High(FRunHistory) do
    if FRunHistory[I].ScriptId = FSelectedId then
      FRunHistory[I].CurrentResultFormat := '';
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
  var Schema: TVarDeclarations;
  var Line: Integer;
  var Error: string;
  if not ReadDeclarations(Script.Body,Schema,Line,Error) then
  begin
    ShowMessage(Format('@var (%d) %s',[Line,Error]));
    Exit;
  end;
  // Another terminal can change the saved choice while this editor is open.
  if (Script.Id > 0) and (FShellHistory = FSavedShellHistory) then
    Script.HistoryMode := FRepository.LoadScript(Script.Id).HistoryMode;
  FRepository.SaveScript(Script);
  FShellHistory := Script.HistoryMode;
  FSelectedId := Script.Id;
  if FEditingId = 0 then SaveVariablePin(Script.Id, FPinned);
  FEditingId := Script.Id;
  FDocument.Identity := Script.Id.ToString;
  SyncVariablesFromScript(Script);
  LoadVariables;
  FDocument.MarkClean;
  FSourceName := NameEdit.Text;
  FSavedShellHistory := FShellHistory;
  ReloadScripts;
end;

procedure TNTizginScriptsPane.CancelExecute(Sender: TObject);
begin
  if CanDiscard then CloseEditor;
end;

procedure TNTizginScriptsPane.RunModeExecute(Sender: TObject);
begin
  if not FHasEditor or ((FRunner <> nil) and FRunner.Active) then Exit;
  if FDocument.Text.Trim = '' then
  begin
    ShowMessage('Введите код скрипта.');
    Exit;
  end;
  if not FTransientMode and ((FSelectedId = 0) or FDocument.Modified or
    (FSavedShellHistory <> FShellHistory) or (FSourceName <> NameEdit.Text)) then
  begin
    if TDialogServiceSync.MessageDialog('Сохранить скрипт перед выбором серверов?',
      TMsgDlgType.mtConfirmation,[TMsgDlgBtn.mbYes,TMsgDlgBtn.mbNo],TMsgDlgBtn.mbYes,0) <> mrYes then Exit;
    SaveExecute(nil);
    if FDocument.Modified or (FSelectedId=0) then Exit;
  end;
  if not SyncTransient then Exit;
  FHistoryMode := False;
  FRunStages.Clear;
  FRunTaskStates.Clear;
  FRunOutcomes.Clear;
  FRunTexts.Clear;
  SetPage(spLaunch);
  RefreshServerList;
end;

procedure TNTizginScriptsPane.BackExecute(Sender: TObject);
begin
  if (FRunner = nil) or not FRunner.Active then SetPage(spEditor);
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
    Vars := FRepository.LoadScriptVariables(AScript);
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
        if Value <> '' then
          Result[I].Values[J].VariableDef.Scope := svsPerServer
        else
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
  if FResults.Visible or (FPage <> spLaunch) or FHistoryMode or (FRunner = nil) or FRunner.Active then Exit;
  if not ActExecute.Enabled then Exit;
  if not ConfirmTargets(FSelectedServerIds.Count,HiddenSelectionCount) then Exit;
  if FTransientMode then
    Script := CurrentScript
  else
    Script := FRepository.LoadScript(FSelectedId);
  Servers := SelectedServers;
  try
    Contexts := BuildRunContexts(Script, Servers);
    if not FChecks.Preflight(Script.Body,Contexts) then
    begin
      FVariablesOnly := False;
      SetPage(spEditor);
      Exit;
    end;
    FRunStages.Clear;
    FRunTaskStates.Clear;
    FRunOutcomes.Clear;
    FRunTexts.Clear;
    FRunner.ParallelLimit := Round(ParallelismSpinBox.Value);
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
    LoadRunHistory;
    OpenHistory(FRunner.RunId);
    RunStatusLabel.Text := AText;
    if not ShowTable(FRunner.RunId) then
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
  TAction(Sender).Enabled := EditorPanel.Visible and
    ((Sender <> ActSave) or (not FTransientMode)) and
    ((FRunner = nil) or not FRunner.Active);
end;

procedure TNTizginScriptsPane.FormatActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := EditorPanel.Visible and
    HasFormatter(FDocument.LanguageId) and
    ((FRunner = nil) or not FRunner.Active);
end;

procedure TNTizginScriptsPane.FindReplaceActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := EditorPanel.Visible and
    ((FRunner = nil) or not FRunner.Active);
end;
procedure TNTizginScriptsPane.ExecuteActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := (FPage = spLaunch) and not FHistoryMode and
    ((FSelectedId <> 0) or FTransientMode) and
    (FSelectedServerIds.Count > 0) and (FRunner <> nil) and not FRunner.Active;
end;

procedure TNTizginScriptsPane.UpdateActions;
begin
  ParallelismSpinBox.Enabled := (FRunner = nil) or not FRunner.Active;
  FFormatButton.Enabled := ParallelismSpinBox.Enabled;
  FTableButton.Visible := False;
  if FHistoryMode and (FRunner <> nil) and not FRunner.Active then
    for var Run in FRunHistory do
      if (FHistoryMode and (Run.Id = FSelectedHistoryRunId)) or
         (not FHistoryMode and (Run.Id = FRunner.RunId)) then
      begin
        FTableButton.Visible := (Run.ResultFormat <> '') or (Run.CurrentResultFormat <> '');
        Break;
      end;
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
  ActSelectAllServers.Update;
  ActUnselectAllServers.Update;
  RefreshWorkspace;
end;

initialization
  RegisterFmxClasses([TNTizginScriptsPane]);

end.
