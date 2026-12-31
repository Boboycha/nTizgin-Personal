unit NTizgin.FileEditor.Pane;

interface

uses
  System.Classes, System.SysUtils, System.Types, System.UITypes, FMX.Types,
  nbDocking.Types, nbSFTPClient, nbTextDocument,
  NTizgin.FileEditor.Frame, NTizgin.UI.Shortcuts, NTizgin.UI.Appearance;

type
  TNTizginFileEditorLayoutEvent = procedure(Sender: TObject;
    AExpanded: Boolean) of object;
  TNTizginFileEditorCloseEvent = procedure(Sender: TObject) of object;

  TNTizginFileEditorPane = class(TnbDockingPaneContent)
  private type
    TTransferState = (tsIdle, tsDownloading, tsUploading);
  private
    FGlassEnabled: Boolean;
    FFrame: TNTizginFileEditorFrame;
    FDocument: TnbTextDocument;
    FClient: TnbSFTPClient;
    FRemotePath: string;
    FLoaded: Boolean;
    FUploadingText: string;
    FTempFile: string;
    FTransferState: TTransferState;
    FExpanded: Boolean;
    FOnLayoutRequested: TNTizginFileEditorLayoutEvent;
    FOnEditorClose: TNTizginFileEditorCloseEvent;
    FBackground: TAlphaColor;
    FSurface: TAlphaColor;
    FText: TAlphaColor;
    FAccent: TAlphaColor;
    procedure ConfigureClient(const AInfo: TnbSFTPConnectionInfo);
    procedure HandleConnected(Sender: TObject);
    procedure HandleError(Sender: TObject; const AMsg: string);
    procedure HandleTransferDone(Sender: TObject; const APath: string);
    procedure HandleDocumentChanged(Sender: TObject;
      AChanges: TnbTextDocumentChanges);
    procedure HandleFind(Sender: TObject);
    procedure HandleReplace(Sender: TObject);
    procedure HandleEdit(Sender: TObject);
    procedure HandleSave(Sender: TObject);
    procedure HandleExpand(Sender: TObject);
    procedure HandleClose(Sender: TObject);
    procedure HandleHeaderAction(Sender: TnbDockingPaneContent;
      const AActionId: string);
    procedure SetStatus(const AText: string);
    procedure UpdateCommands;
    procedure SetExpanded(AValue: Boolean);
    function GetModified: Boolean;
    class function LanguageForPath(const APath: string): string; static;
  protected
    procedure StartDownload(const ALocalPath: string); virtual;
    procedure StartUpload(const ALocalPath: string); virtual;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure OpenRemoteFile(const AInfo: TnbSFTPConnectionInfo;
      const ARemotePath: string);
    procedure SetGlass(EnabledGlass: Boolean);
    procedure ApplyColors(ABackground, ASurface, AText,
      AAccent: TAlphaColor);
    procedure SetFontSize(AFontSize: Single);
    function TryHandleShortcut(ACommand: TNTizginShortcutCommand;
      AFocused: TFmxObject): Boolean;
    function TryHandleFindShortcut(var Key: Word; var KeyChar: WideChar;
      Shift: TShiftState; AFocused: TFmxObject): Boolean;
    property Expanded: Boolean read FExpanded write SetExpanded;
    property Modified: Boolean read GetModified;
    property OnLayoutRequested: TNTizginFileEditorLayoutEvent
      read FOnLayoutRequested write FOnLayoutRequested;
    property OnEditorClose: TNTizginFileEditorCloseEvent
      read FOnEditorClose write FOnEditorClose;
  end;

implementation

uses
  System.IOUtils, FMX.Graphics, nbCodeEditor, NTizgin.UI.DockingChrome;

constructor TNTizginFileEditorPane.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  HeaderVisible := True;
  HeaderDragEnabled := False;
  ShowCloseButton := False;
  AddHeaderAction('find', 'search', HandleHeaderAction,
    'Поиск');
  AddHeaderAction('replace', 'replace', HandleHeaderAction,
    'Замена');
  AddHeaderAction('edit', 'edit', HandleHeaderAction,
    'Разрешить редактирование');
  AddHeaderAction('save', 'save', HandleHeaderAction,
    'Сохранить файл');
  AddHeaderAction('expand', 'focus', HandleHeaderAction,
    'Развернуть редактор справа');
  AddHeaderAction('close', 'close', HandleHeaderAction,
    'Закрыть редактор');
  Align := TAlignLayout.Client;
  FBackground := $FF101318;
  FSurface := $FF1B2028;
  FText := $FFE8ECF2;
  FAccent := $FF4FC3F7;

  FFrame := TNTizginFileEditorFrame.Create(Self);
  FFrame.Parent := Self;
  FFrame.Align := TAlignLayout.Client;
  FFrame.Toolbar.Visible := False;
  FDocument := TnbTextDocument.Create(Self);
  FDocument.Subscribe(HandleDocumentChanged);
  FDocument.ReadOnly := True;
  FFrame.CodeEditor.Document := FDocument;
  FFrame.EditButton.Text := 'Изменить';
  FFrame.EditButton.Hint := 'Разрешить редактирование';
  FFrame.SaveButton.Text := 'Сохранить';
  FFrame.SaveButton.Hint := 'Сохранить файл';
  FFrame.ExpandButton.Text := 'Развернуть';
  FFrame.ExpandButton.Hint := 'Развернуть редактор справа';
  FFrame.CloseButton.Text := 'Закрыть';
  FFrame.CloseButton.Hint := 'Закрыть редактор';
  FFrame.EditButton.OnClick := HandleEdit;
  FFrame.SaveButton.OnClick := HandleSave;
  FFrame.ExpandButton.OnClick := HandleExpand;
  FFrame.CloseButton.OnClick := HandleClose;

  FClient := TnbSFTPClient.Create(Self);
  FClient.OnConnected := HandleConnected;
  FClient.OnError := HandleError;
  FClient.OnTransferDone := HandleTransferDone;
  ApplyColors(FBackground, FSurface, FText, FAccent);
  UpdateCommands;
end;

destructor TNTizginFileEditorPane.Destroy;
begin
  if FDocument <> nil then
    FDocument.Unsubscribe(HandleDocumentChanged);
  if FClient <> nil then
  begin
    FClient.OnConnected := nil;
    FClient.OnError := nil;
    FClient.OnTransferDone := nil;
    FClient.Disconnect;
  end;
  if (FTempFile <> '') and TFile.Exists(FTempFile) then
    TFile.Delete(FTempFile);
  inherited;
end;

function TNTizginFileEditorPane.TryHandleShortcut(
  ACommand: TNTizginShortcutCommand; AFocused: TFmxObject): Boolean;
var
  Obj: TFmxObject;
begin
  Result := False;
  Obj := AFocused;
  while (Obj <> nil) and (Obj <> Self) do
    Obj := Obj.Parent;
  if Obj <> Self then Exit;

  if ACommand = mscDocumentSave then
  begin
    UpdateCommands;
    if FFrame.SaveButton.Enabled then
    begin
      HandleSave(nil);
      Result := True;
    end;
  end;
end;
function TNTizginFileEditorPane.TryHandleFindShortcut(var Key: Word;
  var KeyChar: WideChar; Shift: TShiftState; AFocused: TFmxObject): Boolean;
var
  Obj: TFmxObject;
begin
  Result := False;
  Obj := AFocused;
  while (Obj <> nil) and (Obj <> Self) do
    Obj := Obj.Parent;
  if Obj <> Self then
    Exit;
  Result := FFrame.TryHandleFindShortcut(Key, KeyChar, Shift);
end;
procedure TNTizginFileEditorPane.ConfigureClient(
  const AInfo: TnbSFTPConnectionInfo);
begin
  FClient.Disconnect;
  FClient.Host := AInfo.Host;
  FClient.Port := AInfo.Port;
  FClient.User := AInfo.User;
  FClient.Password := AInfo.Password;
  FClient.Passphrase := AInfo.Passphrase;
  FClient.ClearPrivateKeyData;
  if AInfo.KeyData <> '' then
    FClient.SetPrivateKeyFromString(AInfo.KeyData, AInfo.PubKeyData);
end;

procedure TNTizginFileEditorPane.OpenRemoteFile(
  const AInfo: TnbSFTPConnectionInfo; const ARemotePath: string);
var
  Id: TGUID;
begin
  if (FTransferState <> tsIdle) then
    Exit;
  if FDocument.Modified then
  begin
    SetStatus('Сохраните текущий файл перед открытием другого');
    Exit;
  end;

  FLoaded := False;
  FFrame.SaveButton.Visible := False;
  FRemotePath := ARemotePath;
  CreateGUID(Id);
  if (FTempFile <> '') and TFile.Exists(FTempFile) then
    TFile.Delete(FTempFile);
  FTempFile := TPath.Combine(TPath.GetTempPath,
    'ntizgin_editor_' + GUIDToString(Id).Replace('{', '').Replace('}', ''));
  FFrame.FileNameLabel.Text := TPath.GetFileName(ARemotePath.Replace('/',
    TPath.DirectorySeparatorChar));
  Caption := FFrame.FileNameLabel.Text;
  FDocument.NewDocument(ARemotePath);
  FDocument.LanguageId := LanguageForPath(ARemotePath);
  FDocument.ReadOnly := True;
  FFrame.CodeEditor.ReadOnly := True;
  FTransferState := tsDownloading;
  SetStatus('Подключение...');
  UpdateCommands;
  try
    ConfigureClient(AInfo);
    StartDownload(FTempFile);
  except
    on E: Exception do HandleError(Self, E.Message);
  end;
end;

procedure TNTizginFileEditorPane.StartDownload(const ALocalPath: string);
begin
  FClient.Connect;
end;

procedure TNTizginFileEditorPane.StartUpload(const ALocalPath: string);
begin
  FClient.Upload(ALocalPath, FRemotePath);
end;

procedure TNTizginFileEditorPane.HandleConnected(Sender: TObject);
begin
  if FTransferState = tsDownloading then
  begin
    SetStatus('Загрузка файла...');
    FClient.Download(FRemotePath, FTempFile);
  end
  else if FTransferState = tsUploading then
    FClient.Upload(FTempFile, FRemotePath);
end;

procedure TNTizginFileEditorPane.HandleError(Sender: TObject;
  const AMsg: string);
begin
  FUploadingText := '';
  FTransferState := tsIdle;
  SetStatus('Ошибка: ' + AMsg);
  UpdateCommands;
end;

procedure TNTizginFileEditorPane.HandleTransferDone(Sender: TObject;
  const APath: string);
var
  Bytes: TBytes;
begin
  if APath <> FRemotePath then Exit;
  try
    case FTransferState of
      tsDownloading:
        begin
          Bytes := TFile.ReadAllBytes(FTempFile);
          FDocument.LoadBytes(Bytes);
          FDocument.Identity := FRemotePath;
          FDocument.LanguageId := LanguageForPath(FRemotePath);
          FDocument.ReadOnly := True;
          FFrame.CodeEditor.ReadOnly := True;
          FFrame.CodeEditor.RefreshDocument;
          FLoaded := True;
          if FDocument.LineEnding = leCRLF then
            SetStatus('Только чтение (CRLF)')
          else
            SetStatus('Только чтение (LF)');
        end;
      tsUploading:
        begin
          FDocument.MarkClean(FUploadingText);
          if FDocument.Modified then
            SetStatus('Есть новые несохранённые изменения')
          else
            SetStatus('Сохранено');
        end;
    end;
  except
    on E: Exception do
      SetStatus('Ошибка файла: ' + E.Message);
  end;
  FUploadingText := '';
  FTransferState := tsIdle;
  UpdateCommands;
end;

procedure TNTizginFileEditorPane.HandleDocumentChanged(Sender: TObject;
  AChanges: TnbTextDocumentChanges);
begin
  UpdateCommands;
end;

procedure TNTizginFileEditorPane.HandleFind(Sender: TObject);
begin
  FFrame.ShowFind;
end;

procedure TNTizginFileEditorPane.HandleReplace(Sender: TObject);
begin
  FFrame.ShowReplace;
end;
procedure TNTizginFileEditorPane.HandleEdit(Sender: TObject);
begin
  if not FLoaded or (FTransferState <> tsIdle) then Exit;
  FDocument.ReadOnly := False;
  FFrame.CodeEditor.ReadOnly := False;
  FFrame.SaveButton.Visible := True;
  SetStatus('Редактирование');
  FFrame.CodeEditor.SetFocus;
  FFrame.CodeEditor.EnsureCaretVisible;
  UpdateCommands;
end;

procedure TNTizginFileEditorPane.HandleSave(Sender: TObject);
begin
  if not FLoaded or (FTransferState <> tsIdle) or not FDocument.Modified then
    Exit;
  try
    FUploadingText := FDocument.Text;
    TFile.WriteAllBytes(FTempFile, FDocument.Encode);
    FTransferState := tsUploading;
    SetStatus('Сохранение...');
    StartUpload(FTempFile);
  except
    on E: Exception do
    begin
      FUploadingText := '';
      FTransferState := tsIdle;
      SetStatus('Ошибка сохранения: ' + E.Message);
    end;
  end;
  UpdateCommands;
end;

procedure TNTizginFileEditorPane.HandleHeaderAction(
  Sender: TnbDockingPaneContent; const AActionId: string);
begin
  if SameText(AActionId, 'find') then
    HandleFind(Sender)
  else if SameText(AActionId, 'replace') then
    HandleReplace(Sender)
  else if SameText(AActionId, 'edit') then
    HandleEdit(Sender)
  else if SameText(AActionId, 'save') then
    HandleSave(Sender)
  else if SameText(AActionId, 'expand') then
    HandleExpand(Sender)
  else if SameText(AActionId, 'close') then
    HandleClose(Sender);
end;
procedure TNTizginFileEditorPane.HandleExpand(Sender: TObject);
begin
  if Assigned(FOnLayoutRequested) then
    FOnLayoutRequested(Self, not FExpanded);
end;

procedure TNTizginFileEditorPane.HandleClose(Sender: TObject);
begin
  if FTransferState <> tsIdle then Exit;
  if FDocument.Modified then
  begin
    SetStatus('Сохраните изменения перед закрытием');
    Exit;
  end;
  if Assigned(FOnEditorClose) then
    FOnEditorClose(Self);
end;

procedure TNTizginFileEditorPane.SetExpanded(AValue: Boolean);
begin
  FExpanded := AValue;
  if FExpanded then
  begin
    FFrame.ExpandButton.Text := 'Вернуть';
    FFrame.ExpandButton.Hint := 'Вернуть редактор под терминал';
    SetHeaderActionVisual('expand', 'restore',
      'Вернуть редактор под терминал');
  end
  else
  begin
    FFrame.ExpandButton.Text := 'Развернуть';
    FFrame.ExpandButton.Hint := 'Развернуть редактор справа';
    SetHeaderActionVisual('expand', 'focus',
      'Развернуть редактор справа');
  end;
end;

function TNTizginFileEditorPane.GetModified: Boolean;
begin
  Result := (FDocument <> nil) and FDocument.Modified;
end;

procedure TNTizginFileEditorPane.SetStatus(const AText: string);
begin
  FFrame.StatusLabel.Text := AText;
end;

procedure TNTizginFileEditorPane.UpdateCommands;
begin
  FFrame.EditButton.Enabled := (FTransferState = tsIdle) and
    FDocument.ReadOnly and FLoaded;
  FFrame.SaveButton.Enabled := FLoaded and (FTransferState = tsIdle) and
    FDocument.Modified;
  FFrame.ExpandButton.Enabled := FTransferState = tsIdle;
  FFrame.CloseButton.Enabled := FTransferState = tsIdle;
end;

class function TNTizginFileEditorPane.LanguageForPath(
  const APath: string): string;
var
  Ext: string;
begin
  Ext := LowerCase(TPath.GetExtension(APath));
  if (Ext = '.sh') or (Ext = '.bash') then Exit('shell');
  if Ext = '.pas' then Exit('pascal');
  if Ext = '.json' then Exit('json');
  if Ext = '.sql' then Exit('sql');
  if Ext = '.py' then Exit('python');
  if (Ext = '.html') or (Ext = '.htm') then Exit('html');
  if Ext = '.css' then Exit('css');
  if (Ext = '.md') or (Ext = '.markdown') then Exit('markdown');
  Result := '';
end;

procedure TNTizginFileEditorPane.SetGlass(EnabledGlass: Boolean);
begin
  FGlassEnabled := EnabledGlass;
  if EnabledGlass then FFrame.CodeEditor.BackgroundAlpha := GlassContentAlpha
  else FFrame.CodeEditor.BackgroundAlpha := 255;
end;

procedure TNTizginFileEditorPane.ApplyColors(ABackground, ASurface, AText,
  AAccent: TAlphaColor);
var
  Palette: TnbCodeEditorPalette;
begin
  FBackground := ABackground;
  FSurface := ASurface;
  FText := AText;
  FAccent := AAccent;
  ApplyNTizginDockPaneChrome(Self, ABackground, ASurface, AText);
  if FGlassEnabled then
  begin
    Fill.Color := 0;
    HeaderBgColor := AText and $FFFFFF;
    Padding.Rect := RectF(5,5,5,5);
  end;
  FFrame.FileNameLabel.TextSettings.FontColor := AText;
  FFrame.StatusLabel.TextSettings.FontColor := AText;
  Palette := TnbCodeEditorPalette.Default;
  Palette.Background := ABackground;
  Palette.Text := AText;
  Palette.Caret := AText;
  Palette.CurrentLine := ASurface;
  Palette.GutterBackground := ASurface;
  Palette.GutterBorder := ASurface;
  Palette.ActiveLineNumber := AAccent;
  Palette.Keyword := AAccent;
  FFrame.CodeEditor.ApplyPalette(Palette);
end;

procedure TNTizginFileEditorPane.SetFontSize(AFontSize: Single);
begin
  if AFontSize <= 0 then Exit;
  FFrame.CodeEditor.TextSettings.Font.Size := AFontSize;
  FFrame.CodeEditor.ApplyPalette(FFrame.CodeEditor.Palette);
  FFrame.CodeEditor.Repaint;
end;

end.
