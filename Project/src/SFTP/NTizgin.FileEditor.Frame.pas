unit NTizgin.FileEditor.Frame;

interface

uses
  System.Classes, System.UITypes, FMX.Types, FMX.Controls, FMX.Forms, FMX.Layouts,
  FMX.StdCtrls, nbCodeEditor, nbCodeEditorFindBar;

type
  TNTizginFileEditorFrame = class(TFrame)
    RootLayout: TLayout;
    Toolbar: TLayout;
    FileNameLabel: TLabel;
    EditButton: TButton;
    SaveButton: TButton;
    ExpandButton: TButton;
    CloseButton: TButton;
    CodeEditor: TnbCodeEditor;
    StatusLabel: TLabel;
  private
    FEditorHost: TLayout;
    FFindBar: TnbCodeEditorFindBar;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ShowFind;
    procedure ShowReplace;
    function TryHandleFindShortcut(var Key: Word; var KeyChar: WideChar;
      Shift: TShiftState): Boolean;
  end;

implementation

{$R *.fmx}

constructor TNTizginFileEditorFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);

  FEditorHost := TLayout.Create(Self);
  FEditorHost.Parent := RootLayout;
  FEditorHost.Align := TAlignLayout.Client;
  FEditorHost.Stored := False;

  CodeEditor.Parent := FEditorHost;
  CodeEditor.Align := TAlignLayout.Client;

  StatusLabel.Parent := FEditorHost;
  StatusLabel.Align := TAlignLayout.Bottom;

  FFindBar := TnbCodeEditorFindBar.Create(Self);
  FFindBar.Parent := FEditorHost;
  FFindBar.Editor := CodeEditor;
  FFindBar.BringToFront;
  FFindBar.Visible := False;
end;

procedure TNTizginFileEditorFrame.ShowFind;
begin
  if FFindBar <> nil then
    FFindBar.ShowFind;
end;

procedure TNTizginFileEditorFrame.ShowReplace;
begin
  if FFindBar <> nil then
    FFindBar.ShowReplace;
end;

function TNTizginFileEditorFrame.TryHandleFindShortcut(var Key: Word;
  var KeyChar: WideChar; Shift: TShiftState): Boolean;
begin
  Result := (FFindBar <> nil) and FFindBar.TryHandleShortcut(Key, KeyChar,
    Shift);
end;

end.
