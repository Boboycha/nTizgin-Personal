unit NTizgin.Terminal.ScriptsPanel;

interface

uses
  System.Classes, System.UITypes, FMX.Types, FMX.Controls, FMX.Forms,
  FMX.Layouts, FMX.StdCtrls, FMX.Edit, UniList.Control, nbCodeEditor, nbCodeEditorFindBar,
  NTizgin.Scripts.CheckPanel, nbTextDocument, Terminal.Theme, FMX.Memo.Types, FMX.ScrollBox, FMX.Memo, FMX.Controls.Presentation, FMX.Objects;

type
  TNTizginTerminalScriptsPanel = class(TFrame)
    RootLayout: TLayout;
    ToolbarLayout: TLayout;
    TitleLabel: TLabel;
    RunButton: TButton;
    CloseButton: TButton;
    StatusLabel: TLabel;
    ScriptList: TUniListView;
    VariablesPanel: TLayout;
    VariableList: TUniListView;
    VariableValuesList: TUniListView;
    VariableValueAddButton: TButton;
    VariableValueDeleteButton: TButton;
    VariableSaveButton: TButton;
    VariableInfoLabel: TLabel;
    CodeEditor: TnbCodeEditor;
  private
    FDocument: TnbTextDocument;
    FEditorHost: TLayout;
    FChecks: TScriptCheckPanel;
    FFindBar: TnbCodeEditorFindBar;
    FFindButton: TButton;
    FScriptId, FVariableCount: Integer;
    FCatalog: TLayout;
    FSearch: TEdit;
    FFavorites: TStringList;
    FScroll: TVertScrollBox;
    FVariableFooter: TLayout;
    FCatalogButton, FCode, FVars, FPin: TButton;
    FAccent, FText: TAlphaColor;
    FShowCatalog, FVariablesOnly, FPinned, FHasScript: Boolean;
    procedure Navigate(Sender: TObject);
    procedure Arrange(Sender: TObject);
    procedure HandleFind(Sender: TObject);

  public
    HistoryButton: TButton;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure ApplyTerminalTheme(const ATheme: TTerminalTheme;
      const AThemeName: string; AText: TAlphaColor);
    function TryHandleScriptEditorKey(var Key: Word; var KeyChar: WideChar;
      Shift: TShiftState): Boolean;
    property Search: TEdit read FSearch;
    property Favorites: TStringList read FFavorites;
    procedure ShowScript(const Caption: string; Count, ScriptId: Integer);
    procedure RefreshVariableLayout;
    procedure UpdateSelection;
    procedure OpenCatalog;
    procedure ShowChecks;
    property Checks: TScriptCheckPanel read FChecks;
    property Document: TnbTextDocument read FDocument;
  end;

implementation

{$R *.fmx}

uses
  NTizgin.Scripts.VariableUI, NTizgin.App.Language, NTizgin.Scripts.Favorites, NTizgin.UI.ListRules,
  System.SysUtils, System.StrUtils, UniList.Columns, UniList.Types, System.Math, FMX.Graphics;

function BlendColor(A, B: TAlphaColor; T: Single): TAlphaColor;
var
  AR, AG, AB, BR, BG, BB: Byte;
begin
  AR := (A shr 16) and $FF; AG := (A shr 8) and $FF; AB := A and $FF;
  BR := (B shr 16) and $FF; BG := (B shr 8) and $FF; BB := B and $FF;
  Result := $FF000000 or
    (TAlphaColor(Round(AR + (BR - AR) * T)) shl 16) or
    (TAlphaColor(Round(AG + (BG - AG) * T)) shl 8) or
    TAlphaColor(Round(AB + (BB - AB) * T));
end;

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

constructor TNTizginTerminalScriptsPanel.Create(AOwner: TComponent);
  function Tab(const Caption, Id: string; W: Single): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Name := Id;
    Result.Width := W;
    Result.Margins.Right := 4;
    Result.Text := Caption;
    Result.OnClick := Navigate;
    Result.Align := TAlignLayout.Left;
    Result.Position.X := 10000;
    Result.Parent := ToolbarLayout;
  end;

  procedure Table(Grid: TUniListView; const Header, Other: string);
  begin
    Grid.ViewMode := uvmList;
    Grid.Actions.Clear;
    Grid.Columns.Clear;
    Grid.ContentPadding := 0;
    Grid.ListHeaderHeight := 26;
    Grid.ListRowHeight := 30;
    var C := Grid.Columns.Add;
    C.FieldName := 'title';
    C.Caption := Header;
    C.WidthMode := ucwmFill;
    C.ReadOnly := True;
    C := Grid.Columns.Add;
    C.FieldName := IfThen(Grid = ScriptList, 'detail', 'text');
    C.Caption := Other;
    C.Width := IfThen(Grid = ScriptList, 74, 154);
    C.ReadOnly := True;
  end;
begin
  inherited;
  BindListRules(ScriptList, 'Terminal.ScriptsPanel.ScriptList');
  BindListRules(VariableValuesList, 'Terminal.ScriptsPanel.VariableValuesList');
  BindListRules(VariableList, 'Terminal.ScriptsPanel.VariableList');
  FDocument := TnbTextDocument.Create(Self);
  FDocument.LineEnding := leLF;
  FDocument.ReadOnly := True;
  CodeEditor.Document := FDocument;
  CodeEditor.WordWrap := False;
  CodeEditor.ReadOnly := True;

  FFavorites := LoadScriptFavorites;
  FShowCatalog := True;
  FText := $FFFFFFFF;
  FAccent := $FF82BFFF;
  ToolbarLayout.Margins.Bottom := 4;
  CloseButton.Text := '×';
  CloseButton.Width := 32;
  CloseButton.Hint := 'Закрыть панель скриптов';
  CloseButton.ShowHint := True;
  RunButton.Margins.Right := 4;
  RunButton.Enabled := False;
  TitleLabel.Text := '';
  FCatalogButton := Tab('Скрипты','CatalogTab',82);
  FCode := Tab('Код','CodeTab',52);
  FVars := Tab('Переменные','VariablesTab',140);
  FPin := Tab('Закрепить справа','PinVariables',148);
  FFindButton := Tab('Поиск','FindCode',68);
  FFindButton.OnClick := HandleFind;
  HistoryButton := Tab(UiText('История Bash'),'BashHistory',116);
  HistoryButton.Align := TAlignLayout.Right;
  HistoryButton.Position.X := 0;
  HistoryButton.OnClick := nil;
  HistoryButton.Hint := UiText('История Bash в терминале');
  HistoryButton.ShowHint := True;
  FCatalog := TLayout.Create(Self);
  FCatalog.Align := TAlignLayout.Left;
  FCatalog.Parent := RootLayout;
  FSearch := TEdit.Create(Self);
  FSearch.Parent := FCatalog;
  FSearch.Align := TAlignLayout.Top;
  FSearch.Height := 30;
  FSearch.Margins.Bottom := 4;
  FSearch.TextPrompt := 'Поиск по имени и коду';
  ScriptList.Parent := FCatalog;
  ScriptList.Align := TAlignLayout.Client;
  Table(ScriptList, 'Скрипт', 'Язык');
  Table(VariableList, 'Переменная', 'Значение');
  VariableList.Columns[1].ReadOnly := False;
  VariableList.Columns[1].WidthMode := ucwmFill;
  VariableList.Editable := True;
  VariableList.CommitOnMouseWheel := True;
  VariableValuesList.CommitOnMouseWheel := True;
  VariableList.Hint := 'Двойной щелчок по значению или F2 для редактирования';
  VariableList.ShowHint := True;
  FScroll := TVertScrollBox.Create(Self);
  FScroll.Parent := RootLayout;
  FScroll.Visible := False;
  VariablesPanel.Parent := FScroll;
  VariablesPanel.Align := TAlignLayout.Top;
  VariablesPanel.Margins.Left := 0;
  // Keep the input above its save button even when the scroll viewport shrinks.
  VariableList.Align := TAlignLayout.Top;
  VariableList.Position.Y := 0;
  VariableList.Height := 114;
  VariableValuesList.Align := TAlignLayout.Client;
  VariableValuesList.ContentPadding := 0;
  VariableValuesList.ListHeaderHeight := 26;
  var Actions := TLayout.Create(Self);
  FVariableFooter := TLayout.Create(Self);
  FVariableFooter.Parent := VariablesPanel;
  FVariableFooter.Height := 58;
  FVariableFooter.Align := TAlignLayout.Bottom;
  Actions.Align := TAlignLayout.Top;
  Actions.Height := 32;
  Actions.Position.Y := 240;
  Actions.Parent := FVariableFooter;
  VariableValueAddButton.Text := '+';
  VariableValueDeleteButton.Text := '−';
  VariableValueAddButton.Hint := 'Добавить элемент';
  VariableValueDeleteButton.Hint := 'Удалить элемент';
  for var B in TArray<TButton>.Create(VariableValueAddButton, VariableValueDeleteButton) do
  begin
    B.ShowHint := True;
    B.Parent := Actions;
    B.Align := TAlignLayout.Left;
    B.Width := 38;
    B.Margins.Right := 4;
  end;
  VariableSaveButton.Parent := Actions;
  VariableSaveButton.Align := TAlignLayout.Client;
  VariableInfoLabel.Parent := FVariableFooter;
  VariableInfoLabel.WordWrap := False;
  VariableInfoLabel.TextSettings.Trimming := TTextTrimming.Character;
  VariableInfoLabel.Align := TAlignLayout.Client;
  VariableInfoLabel.Position.Y := 300;
  VariableInfoLabel.Height := 26;
  VariableSaveButton.Text := 'Сохранить всё для сервера';

  FEditorHost := TLayout.Create(Self);
  FEditorHost.Parent := RootLayout;
  FEditorHost.Align := TAlignLayout.Client;
  FEditorHost.Margins.Left := 8;
  CodeEditor.Parent := FEditorHost;
  CodeEditor.Margins.Left := 0;
  CodeEditor.Align := TAlignLayout.Client;

  FFindBar := TnbCodeEditorFindBar.Create(Self);
  FFindBar.Parent := FEditorHost;
  FFindBar.Editor := CodeEditor;
  FFindBar.BringToFront;
  FFindBar.Visible := False;
  FChecks := TScriptCheckPanel.Attach(FEditorHost,CodeEditor);
  RootLayout.OnResize := Arrange;
  ShowScript('', 0, 0);
end;

destructor TNTizginTerminalScriptsPanel.Destroy;
begin
  FreeAndNil(FChecks);
  if RootLayout <> nil then RootLayout.OnResize := nil;
  if FSearch <> nil then FSearch.OnChangeTracking := nil;
  FFavorites.Free;
  if CodeEditor <> nil then
    CodeEditor.Document := nil;
  inherited;
end;

procedure TNTizginTerminalScriptsPanel.ShowChecks;
begin
  Navigate(FCode);
end;

procedure TNTizginTerminalScriptsPanel.HandleFind(Sender: TObject);
begin
  FFindBar.ShowFind;
end;

procedure TNTizginTerminalScriptsPanel.RefreshVariableLayout;
begin
  Arrange(nil);
end;

procedure TNTizginTerminalScriptsPanel.OpenCatalog;
begin
  FShowCatalog := True;
  Arrange(nil);
end;

procedure TNTizginTerminalScriptsPanel.UpdateSelection;
begin
  RunButton.Enabled := FHasScript and (ScriptList.SelectedIndex >= 0) and
    not ((RootLayout.Width < 740) and FCatalog.Visible);
  HistoryButton.Enabled := RunButton.Enabled;
end;

procedure TNTizginTerminalScriptsPanel.ShowScript(const Caption: string; Count, ScriptId: Integer);
begin
  if ScriptId <> FScriptId then FVariablesOnly := False;
  FScriptId := ScriptId;
  FPinned := LoadVariablePin(ScriptId);
  FHasScript := Caption <> '';
  TitleLabel.Text := Caption;
  FVariableCount := Count;
  FVars.Enabled := Count > 0;
  FCode.Enabled := FHasScript;
  if Count = 0 then FVariablesOnly := False;
  if RootLayout.Width < 740 then FShowCatalog := False;
  UpdateSelection;
  Arrange(nil);
end;

procedure TNTizginTerminalScriptsPanel.Navigate(Sender: TObject);
begin
  if Sender = FCatalogButton then FShowCatalog := not FShowCatalog
  else
  begin
    if RootLayout.Width < 740 then FShowCatalog := False;
    if Sender = FPin then
    begin
      SaveVariablePin(FScriptId, not FPinned);
      FPinned := not FPinned;
    end;
    FVariablesOnly := Sender = FVars;
  end;
  Arrange(nil);
end;

procedure TNTizginTerminalScriptsPanel.Arrange(Sender: TObject);
  procedure Mark(B: TButton; Active: Boolean);
  begin
    B.StyledSettings := B.StyledSettings - [TStyledSetting.FontColor];
    if Active then B.TextSettings.FontColor := FAccent else B.TextSettings.FontColor := FText;
  end;
begin
  if (FEditorHost = nil) or (csDestroying in ComponentState) then Exit;
  var W := RootLayout.Width;
  var Narrow := W < 740;
  FCatalog.Visible := FShowCatalog or not FHasScript;
  if Narrow or not FHasScript then FCatalog.Align := TAlignLayout.Client
  else
  begin
    FCatalog.Align := TAlignLayout.Left;
    FCatalog.Width := 258;
  end;
  var Display := FHasScript and not (Narrow and FCatalog.Visible);
  FPin.Visible := FVars.Enabled and (W >= 820) and
    (not FCatalog.Visible or (W >= 1010));
  var Split := FPinned and FPin.Visible;
  FPin.Text := UiText(IfThen(Split, 'Открепить', 'Закрепить справа'));
  FScroll.Visible := Display and (Split or FVariablesOnly);
  if W < 340 then FVars.Width := 108 else FVars.Width := 140;
  FScroll.Margins.Left := IfThen(Split or FCatalog.Visible, 6, 0);
  if Split then
  begin
    FScroll.Align := TAlignLayout.Right;
    FScroll.Width := 352;
  end
  else FScroll.Align := TAlignLayout.Client;
  // Keep complete variable rows above the array; the value grid fills the rest.
  var Available := RootLayout.Height - ToolbarLayout.Height -
    ToolbarLayout.Margins.Bottom - FVariableFooter.Height;
  var Header := VariableList.ListHeaderHeight;
  var RowHeight := VariableList.ListRowHeight;
  if VariableValuesList.Visible then
  begin
    var ValuesHeader := VariableValuesList.ListHeaderHeight + VariableValuesList.Margins.Bottom;
    Available := Max(Available, Header + RowHeight + ValuesHeader + VariableValuesList.ListRowHeight);
    var Rows := Max(1, Trunc((Available * 0.42 - Header) / RowHeight));
    VariableList.Height := Header + Rows * RowHeight;
  end
  else
  begin
    Available := Max(Available, Header + RowHeight);
    VariableList.Height := Available;
  end;
  VariablesPanel.Height := Available + FVariableFooter.Height;
  StatusLabel.Width := Max(0, (W - 100) * 0.45);
  FEditorHost.Visible := Display and (Split or not FVariablesOnly);
  FEditorHost.Margins.Left := IfThen(FCatalog.Visible, 6, 0);
  FFindButton.Visible := FEditorHost.Visible and (W >= 590);
  HistoryButton.Visible := FHasScript;
  if W < 700 then
  begin
    HistoryButton.Width := 38;
    HistoryButton.Text := '◷';
  end
  else
  begin
    HistoryButton.Width := 116;
    HistoryButton.Text := UiText('История Bash');
  end;
  if W < 405 then
  begin
    FVars.Width := 56;
    FVars.Text := 'Var';
  end
  else
    FVars.Text := Format('Переменные (%d)', [FVariableCount]);
  TitleLabel.Visible := W >= 850;
  FCatalogButton.Enabled := FHasScript;
  FCatalogButton.Hint := 'Показать или скрыть скрипты';
  FCatalogButton.ShowHint := True;
  FCatalogButton.Text := IfThen(W < 480, '☰', 'Скрипты');
  FCatalogButton.Width := IfThen(W < 480, 36, 82);
  RunButton.Text := IfThen(W < 480, '▶', 'Запустить');
  RunButton.Width := IfThen(W < 480, 38, 100);
  RunButton.Hint := 'Запустить в текущем терминале';
  RunButton.ShowHint := True;
  UpdateSelection;
  Mark(FCatalogButton, FCatalog.Visible);
  Mark(FCode, FEditorHost.Visible);
  Mark(FVars, FScroll.Visible);
  Mark(FPin, Split);
end;

function TNTizginTerminalScriptsPanel.TryHandleScriptEditorKey(var Key: Word;
  var KeyChar: WideChar; Shift: TShiftState): Boolean;
begin
  if HandleListKey(VariableValuesList, Key, KeyChar, Shift) then Exit(True);
  Result := FEditorHost.Visible and (FFindBar <> nil) and FFindBar.TryHandleShortcut(Key, KeyChar,
    Shift);
end;
procedure TNTizginTerminalScriptsPanel.ApplyTerminalTheme(
  const ATheme: TTerminalTheme; const AThemeName: string; AText: TAlphaColor);
begin
  if AThemeName <> '' then
  begin
    ScriptList.ThemeName := AThemeName;
    VariableList.ThemeName := AThemeName;
    VariableValuesList.ThemeName := AThemeName;
  end;
  FText := AText;
  FAccent := ATheme.AnsiColors[12];
  Arrange(nil);
  TitleLabel.TextSettings.FontColor := AText;
  StatusLabel.TextSettings.FontColor := AText;
  VariableInfoLabel.TextSettings.FontColor := AText;
  CodeEditor.ApplyPalette(EditorPaletteFromTheme(ATheme));
end;

end.
