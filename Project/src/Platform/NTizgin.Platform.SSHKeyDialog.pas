unit NTizgin.Platform.SSHKeyDialog;

interface

uses System.Classes;

function SelectSSHKeyFiles(Files: TStrings): Boolean;

implementation

uses
  System.SysUtils, NTizgin.App.Language,
{$IF Defined(MACOS) and not Defined(IOS)}
  System.TypInfo, Macapi.AppKit, Macapi.Foundation, Macapi.Helpers,
  Macapi.ObjectiveC, Macapi.ObjCRuntime;
{$ELSE}
  System.UITypes, FMX.Dialogs;
{$ENDIF}

const
  PrivateMasks = '*.pem;*.key;*.openssh;*.priv;*.rsa;*.ecdsa;*.ed25519';

{$IF Defined(MACOS) and not Defined(IOS)}
// Extension-only filters in NSOpenPanel exclude standard extensionless keys.
type
  IKeyPanelDelegate = interface(NSObject)
    ['{C0EA7EAE-7729-46F2-B44C-558845A1398C}']
    [MethodName('panel:shouldEnableURL:')]
    function panelShouldEnableURL(Sender: Pointer; URL: NSURL): Boolean; cdecl;
    procedure toggleFiles(Sender: Pointer); cdecl;
  end;

  TKeyPanelDelegate = class(TOCLocal)
  public
    Panel: NSOpenPanel;
    ShowAll: Boolean;
    function GetObjectiveCClass: PTypeInfo; override;
    function panelShouldEnableURL(Sender: Pointer; URL: NSURL): Boolean; cdecl;
    procedure toggleFiles(Sender: Pointer); cdecl;
  end;

function TKeyPanelDelegate.GetObjectiveCClass: PTypeInfo;
begin
  Result := TypeInfo(IKeyPanelDelegate);
end;

function TKeyPanelDelegate.panelShouldEnableURL(Sender: Pointer; URL: NSURL): Boolean;
var
  Path, Ext: string;
begin
  if ShowAll or (URL = nil) then Exit(True);
  Path := NSStrToStr(URL.path);
  Ext := LowerCase(ExtractFileExt(Path));
  Result := (Ext = '') or (Pos(';*' + Ext + ';', ';' + PrivateMasks + ';') > 0)
    or DirectoryExists(Path);
end;

procedure TKeyPanelDelegate.toggleFiles(Sender: Pointer);
begin
  ShowAll := TNSButton.Wrap(Sender).state <> 0;
  Panel.validateVisibleColumns;
end;

function SelectSSHKeyFiles(Files: TStrings): Boolean;
var
  Panel: NSOpenPanel;
  Handler: TKeyPanelDelegate;
  Box: NSButton;
  I: Integer;
begin
  Files.Clear;
  Panel := TNSOpenPanel.Wrap(TNSOpenPanel.OCClass.openPanel);
  Box := TNSButton.Create;
  Handler := TKeyPanelDelegate.Create;
  try
    Handler.Panel := Panel;
    Box.setButtonType(NSSwitchButton);
    Box.setTitle(StrToNSStr(UiText('Все файлы')));
    Box.sizeToFit;
    Box.setTarget(Handler.GetObjectID);
    Box.setAction(sel_getUid('toggleFiles:'));
    Panel.setAccessoryView(Box);
    Panel.setDelegate(Handler.GetObjectID);
    Panel.setMessage(StrToNSStr(UiText('Приватные SSH-ключи')));
    Panel.setAllowsMultipleSelection(True);
    Panel.setCanChooseDirectories(False);
    Panel.setCanChooseFiles(True);
    Panel.setShowsHiddenFiles(True);
    if Panel.runModal = NSOKButton then
      for I := 0 to Integer(Panel.URLs.count) - 1 do
        Files.Add(NSStrToStr(TNSURL.Wrap(Panel.URLs.objectAtIndex(I)).path));
  finally
    Panel.setDelegate(nil);
    Panel.setAccessoryView(nil);
    Box.setTarget(nil);
    Box.release;
    Handler.Free;
  end;
  Result := Files.Count > 0;
end;
{$ELSE}
function SelectSSHKeyFiles(Files: TStrings): Boolean;
var
  Dialog: TOpenDialog;
begin
  Files.Clear;
  Dialog := TOpenDialog.Create(nil);
  try
    Dialog.Title := UiText('Импорт ключа');
    Dialog.Options := Dialog.Options + [TOpenOption.ofAllowMultiSelect,
      TOpenOption.ofFileMustExist];
    Dialog.Filter := UiText('Приватные SSH-ключи') + ' (*.pem, *.key, id_…)|' +
      PrivateMasks +
{$IFDEF MSWINDOWS}
      ';*.' +
{$ELSE}
      ';id_rsa;id_ecdsa;id_ed25519;id_ecdsa_sk;id_ed25519_sk;id_dsa' +
{$ENDIF}
      '|SSH (*.pub)|*.pub|' + UiText('Все файлы') + ' (*)|*';
    Dialog.FilterIndex := 1;
    if Dialog.Execute then
    begin
      Files.Assign(Dialog.Files);
      if (Files.Count = 0) and (Dialog.FileName <> '') then
        Files.Add(Dialog.FileName);
    end;
  finally
    Dialog.Free;
  end;
  Result := Files.Count > 0;
end;
{$ENDIF}

end.
