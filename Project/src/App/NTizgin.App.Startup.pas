unit NTizgin.App.Startup;

interface

type
  TNTizginApplication = class
  public
    class procedure Run; static;
  end;

implementation

uses
{$IFDEF LINUX}
  Posix.Errno, Posix.Fcntl, Posix.Unistd,
{$ENDIF}
  System.Classes, System.SysUtils, System.IOUtils, FMX.Forms, FMX.Dialogs, System.UITypes,
  NTizgin.App.Diagnostics, NTizgin.Auth.Session, NTizgin.App.Paths,
  NTizgin.App.Settings, NTizgin.App.Migration, NTizgin.App.Update,
  NTizgin.Database.Local,
  NTizgin.Platform.SecretStore, NTizgin.UI.MainForm
{$IF Defined(MACOS) and not Defined(IOS)}
  , NTizgin.Platform.StartupActivation
{$ENDIF}
  ;

const
  LOCAL_DB_FILE_NAME = 'ntizgin.db';

{$IFDEF LINUX}
function LockDirectory(Fd, Operation: Integer): Integer; cdecl;
  external 'libc.so.6' name 'flock';
function LockDatabaseStartup: Integer;
const
  OpenCloseOnExec = $80000;
  LockExclusive = 2;
  LockNonBlocking = 4;
begin
  // Lock the stable directory inode before looking up the key. Do not
  // wait on a second instance while the first is unlocking its keyring.
  var Dir := UTF8String(NTizginDataDir);
  Result := __open(PAnsiChar(Dir), O_RDONLY or OpenCloseOnExec);
  if Result < 0 then RaiseLastOSError;
  if LockDirectory(Result, LockExclusive or LockNonBlocking) <> 0 then
  begin
    var ErrorCode := Posix.Errno.errno;
    __close(Result);
    if ErrorCode = EWOULDBLOCK then
      raise Exception.Create('Другой экземпляр nTizgin открывает базу. Повторите запуск позже.');
    RaiseLastOSError(ErrorCode);
  end;
end;
{$ENDIF}

procedure OpenLocalDatabase(Database: TNTizginLocalDatabase);
begin
{$IFDEF LINUX}
  var LockFd := LockDatabaseStartup;
  try
{$ENDIF}
    TraceUI(duKeyBegin);
    var DatabaseKey := TNTizginDatabaseKeyStore.GetOrCreateKey;
    try
      TraceUI(duKeyEnd);
      var DatabasePath := NTizginDataFile(LOCAL_DB_FILE_NAME);
      Database.MigratePlaintextDatabase(NTizginLegacyFile('markaz.db'),
        DatabasePath, DatabaseKey);
      Database.Open(DatabasePath, DatabaseKey);
      TFile.WriteAllText(NTizginDataFile('migration-v1.complete'), 'LOCK-028');
    finally
      DatabaseKey := '';
    end;
{$IFDEF LINUX}
  finally
    __close(LockFd);
  end;
{$ENDIF}
end;

class procedure TNTizginApplication.Run;
var
  MainForm: TNTizginMainForm;
  Auth: TNTizginAuthSession;
  Database: TNTizginLocalDatabase;
  Settings: TNTizginUserSettings;
{$IF Defined(MACOS) and not Defined(IOS)}
  StartupActivation: TNTizginStartupActivation;
{$ENDIF}
begin
{$IF Defined(MACOS) and not Defined(IOS)}
  StartupActivation := TNTizginStartupActivation.Create;
  try
{$ENDIF}
  MigrateLegacyApplicationFiles;
  TNTizginUpdateMonitor.CheckAsync('startup');

  Auth := TNTizginAuthSession.CreateOffline('personal', 'Локальный пользователь');

  if Auth = nil then
    raise Exception.Create('Авторизация не завершена.');

  try
    Database := TNTizginLocalDatabase.Create;
    try
      OpenLocalDatabase(Database);
      Settings := TNTizginUserSettings.Create;
      try
        Settings.Load;
      finally
        Settings.Free;
      end;

      // FMX can destroy the form during Run. A component owner tracks that
      // removal and releases a surviving form before its database and login.
      var FormOwner := TComponent.Create(nil);
      try
        MainForm := TNTizginMainForm.Create(FormOwner);
        Application.MainForm := MainForm;
        MainForm.Initialize(Auth, Database);
        TraceUI(duMain);
        MainForm.Show;
{$IF Defined(MACOS) and not Defined(IOS)}
        StartupActivation.Restore;
        // A synchronous AppKit alert here can block the first FMX event loop.
        // The About pane indicates recovered reports until they are viewed.
{$ELSE}
        OfferDiagnostics;
{$ENDIF}
        Application.Run;
        TraceUI(duRunEnd);
      finally
        FormOwner.Free;
      end;
    finally
      TraceUI(duDatabaseClose);
      Database.Free;
    end;
  finally
    TraceUI(duAuthClose);
    Auth.Free;
  end;
{$IF Defined(MACOS) and not Defined(IOS)}
  finally
    StartupActivation.Free;
  end;
{$ENDIF}
end;

end.
