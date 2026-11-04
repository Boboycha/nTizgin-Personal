unit NTizgin.Terminal.ScriptsPanel;

interface

uses
  System.Classes, System.UITypes, FMX.Types, FMX.Controls, FMX.Forms,
  FMX.Layouts, FMX.StdCtrls, FMX.Edit, UniList.Control, nbCodeEditor, nbCodeEditorFindBar,
  nbTextDocument, Terminal.Theme, FMX.Memo.Types, FMX.ScrollBox, FMX.Memo, FMX.Controls.Presentation, FMX.Objects;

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
    VariableValueEdit: TEdit;
    VariableValuesList: TUniListView;
    VariableValueAddButton: TButton;
    VariableValueDeleteButton: TButton;
    VariableSaveButton: TButton;
    VariableInfoLabel: TLabel;
    CodeEditor: TnbCodeEditor;
  private
    FDocument: TnbTextDocument;
    FEditorHost: TLayout;
    FFindBar: TnbCodeEditorFindBar;
    FFindButton: TButton;
    FReplaceButton: TButton;
    procedure HandleFind(Sender: TObject);
    procedure HandleReplace(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure ApplyTerminalTheme(const ATheme: TTerminalTheme;
      const AThemeName: string; AText: TAlphaColor);
    function TryHandleFindShortcut(var Key: Word; var KeyChar: WideChar;
      Shift: TShiftState): Boolean;
    property Document: TnbTextDocument read FDocument;
  end;

implementation

{$R *.fmx}

uses
  System.Math, FMX.Graphics;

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
begin
  inherited;
  FDocument := TnbTextDocument.Create(Self);
  FDocument.LineEnding := leLF;
  FDocument.ReadOnly := True;
  CodeEditor.Document := FDocument;
  CodeEditor.WordWrap := False;
  CodeEditor.ReadOnly := True;

  FReplaceButton := TButton.Create(Self);
  FReplaceButton.Parent := ToolbarLayout;
  FReplaceButton.Align := TAlignLayout.Right;
  FReplaceButton.Width := 76;
  FReplaceButton.Text := 'Замена';
  FReplaceButton.OnClick := HandleReplace;
  FReplaceButton.BringToFront;

  FFindButton := TButton.Create(Self);
  FFindButton.Parent := ToolbarLayout;
  FFindButton.Align := TAlignLayout.Right;
  FFindButton.Width := 68;
  FFindButton.Text := 'Поиск';
  FFindButton.OnClick := HandleFind;
  FFindButton.BringToFront;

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
end;

destructor TNTizginTerminalScriptsPanel.Destroy;
begin
  if CodeEditor <> nil then
    CodeEditor.Document := nil;
  inherited;
end;

procedure TNTizginTerminalScriptsPanel.HandleFind(Sender: TObject);
begin
  FFindBar.ShowFind;
end;

procedure TNTizginTerminalScriptsPanel.HandleReplace(Sender: TObject);
begin
  FFindBar.ShowReplace;
end;

function TNTizginTerminalScriptsPanel.TryHandleFindShortcut(var Key: Word;
  var KeyChar: WideChar; Shift: TShiftState): Boolean;
begin
  Result := (FFindBar <> nil) and FFindBar.TryHandleShortcut(Key, KeyChar,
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
  TitleLabel.TextSettings.FontColor := AText;
  StatusLabel.TextSettings.FontColor := AText;
  VariableInfoLabel.TextSettings.FontColor := AText;
  CodeEditor.ApplyPalette(EditorPaletteFromTheme(ATheme));
end;

end.
