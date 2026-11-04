unit NTizgin.App.Startup;

interface

type
  TNTizginApplication = class
  public
    class procedure Run; static;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, FMX.Forms, FMX.Dialogs, System.UITypes,
  NTizgin.Auth.Session, NTizgin.App.Paths,
  NTizgin.App.Settings, NTizgin.App.Migration, NTizgin.App.Update,
  NTizgin.Database.Local,
  NTizgin.Platform.SecretStore, NTizgin.UI.MainForm;

const
  LOCAL_DB_FILE_NAME = 'ntizgin.db';

class procedure TNTizginApplication.Run;
var
  MainForm: TNTizginMainForm;
  Auth: TNTizginAuthSession;
  Database: TNTizginLocalDatabase;
  Settings: TNTizginUserSettings;
  DatabaseKey, DatabasePath: string;
begin
  MigrateLegacyApplicationFiles;
  TNTizginUpdateMonitor.CheckAsync('startup');

  Auth := TNTizginAuthSession.CreateOffline('personal', 'Локальный пользователь');

  if Auth = nil then
    raise Exception.Create('Авторизация не завершена.');

  try
    DatabaseKey := TNTizginDatabaseKeyStore.GetOrCreateKey;
    try
      DatabasePath := NTizginDataFile(LOCAL_DB_FILE_NAME);
      Database := TNTizginLocalDatabase.Create;
      try
        Database.MigratePlaintextDatabase(NTizginLegacyFile('markaz.db'),
          DatabasePath, DatabaseKey);
        Database.Open(DatabasePath, DatabaseKey);
        TFile.WriteAllText(NTizginDataFile('migration-v1.complete'),
          'LOCK-028');

        Settings := TNTizginUserSettings.Create;
        try
          Settings.Load;
        finally
          Settings.Free;
        end;

        MainForm := TNTizginMainForm.Create(nil);
        Application.MainForm := MainForm;
        try
          MainForm.Initialize(Auth, Database);
          MainForm.Show;
          Application.Run;
          MainForm := nil; // Application owns and destroys its main form.
        except
          Application.MainForm := nil;
          MainForm.Free;
          raise;
        end;
      finally
        Database.Free;
      end;
    finally
      DatabaseKey := '';
    end;
  finally
    Auth.Free;
  end;
end;

end.
