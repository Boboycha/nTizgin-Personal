unit NTizgin.Database.Local;

interface

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Phys.SQLite;

type
  ENTizginDatabaseError = class(Exception);

  TNTizginLocalDatabase = class
  private const
    SUPPORTED_SCHEMA_VERSION = 11;
    BUSY_TIMEOUT_MS = 10000;
  private
    FDriverLink: TFDPhysSQLiteDriverLink;
    FConnection: TFDConnection;
    procedure ExecSQL(const ASQL: string);
    function QueryInteger(const ASQL: string): Integer;
    function QueryString(const ASQL: string): string;
    procedure CopyLegacyTables(const ALegacyConnection: TFDConnection);
    procedure ApplyPragmas;
    procedure EnsureScriptHistoryModes;
    procedure Migrate;
    procedure MigrateToVersion1;
    procedure MigrateToVersion2;
    procedure MigrateToVersion3;
    procedure MigrateToVersion4;
    procedure MigrateToVersion5;
    procedure MigrateToVersion6;
    procedure MigrateToVersion7;
    procedure MigrateToVersion8;
    procedure MigrateToVersion9;
    procedure MigrateToVersion10;
    procedure MigrateToVersion11;
  public
    constructor Create;
    destructor Destroy; override;

    procedure Open(const APath, AKey: string);
    procedure MigratePlaintextDatabase(const ALegacyPath, ATargetPath,
      AKey: string);
    procedure Close;
    function IsOpen: Boolean;

    property Connection: TFDConnection read FConnection;
  end;

implementation

uses
  System.Classes, System.IOUtils, System.Generics.Collections, Data.DB,
  FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Error,
  FireDAC.Stan.Def, FireDAC.Stan.Async, FireDAC.Stan.Pool,
  FireDAC.Phys, FireDAC.Stan.Param, FireDAC.DApt,
  FireDAC.FMXUI.Wait, NTizgin.App.Paths;

constructor TNTizginLocalDatabase.Create;
begin
  inherited Create;
  FDriverLink := TFDPhysSQLiteDriverLink.Create(nil);
  FDriverLink.VendorLib := NTizginSQLiteLibrary;
  FConnection := TFDConnection.Create(nil);
  FConnection.LoginPrompt := False;
end;

destructor TNTizginLocalDatabase.Destroy;
begin
  FConnection.Free;
  FDriverLink.Free;
  inherited;
end;

procedure TNTizginLocalDatabase.ApplyPragmas;
begin
  ExecSQL('PRAGMA foreign_keys = ON');
  ExecSQL('PRAGMA journal_mode = WAL');
  ExecSQL(Format('PRAGMA busy_timeout = %d', [BUSY_TIMEOUT_MS]));
end;

procedure TNTizginLocalDatabase.Close;
begin
  FConnection.Close;
  FConnection.Params.Values['Password'] := '';
end;

procedure TNTizginLocalDatabase.ExecSQL(const ASQL: string);
var
  Query: TFDQuery;
begin
  Query := TFDQuery.Create(nil);
  try
    Query.Connection := FConnection;
    Query.SQL.Text := ASQL;
    Query.ExecSQL;
  finally
    Query.Free;
  end;
end;

function TNTizginLocalDatabase.IsOpen: Boolean;
begin
  Result := FConnection.Connected;
end;

procedure TNTizginLocalDatabase.EnsureScriptHistoryModes;
const
  CreateHistory = 'CREATE TABLE IF NOT EXISTS script_shell_history ('
    + 'script_id INTEGER PRIMARY KEY REFERENCES scripts(id) ON DELETE CASCADE,'
    + 'mode INTEGER NOT NULL CHECK (mode BETWEEN 0 AND 4))';
begin
  ExecSQL(CreateHistory);
  // SQLite cannot widen the existing CHECK constraint in place.
  if QueryInteger('SELECT count(*) FROM sqlite_master WHERE type=''table'' '
    + 'AND name=''script_shell_history'' AND sql LIKE ''%mode BETWEEN 0 AND 3%''') = 0 then Exit;
  FConnection.StartTransaction;
  try
    ExecSQL('ALTER TABLE script_shell_history RENAME TO script_shell_history_old');
    ExecSQL(CreateHistory);
    ExecSQL('INSERT INTO script_shell_history(script_id, mode) '
      + 'SELECT script_id, mode FROM script_shell_history_old');
    ExecSQL('DROP TABLE script_shell_history_old');
    FConnection.Commit;
  except
    FConnection.Rollback;
    raise;
  end;
end;

procedure TNTizginLocalDatabase.Migrate;
var
  Version: Integer;
begin
  Version := QueryInteger('PRAGMA user_version');
  if Version > SUPPORTED_SCHEMA_VERSION then
    raise ENTizginDatabaseError.CreateFmt(
      'Версия локальной базы %d выше поддерживаемой версии %d.',
      [Version, SUPPORTED_SCHEMA_VERSION]);

  if Version = 0 then
  begin
    MigrateToVersion1;
    Version := 1;
  end;
  if Version = 1 then
  begin
    MigrateToVersion2;
    Version := 2;
  end;
  if Version = 2 then
  begin
    MigrateToVersion3;
    Version := 3;
  end;
  if Version = 3 then
  begin
    MigrateToVersion4;
    Version := 4;
  end;
  if Version = 4 then
  begin
    MigrateToVersion5;
    Version := 5;
  end;
  if Version = 5 then
  begin
    MigrateToVersion6;
    Version := 6;
  end;
  if Version = 6 then
  begin
    MigrateToVersion7;
    Version := 7;
  end;
  if Version = 7 then
  begin
    MigrateToVersion8;
    Version := 8;
  end;
  if Version = 8 then
  begin
    MigrateToVersion9;
    Version := 9;
  end;
  if Version = 9 then
  begin
    MigrateToVersion10;
    Version := 10;
  end;
  if Version = 10 then
    MigrateToVersion11;

  // Optional companion data. Older v11 clients can still open this profile.
  ExecSQL('CREATE TABLE IF NOT EXISTS browser_workspace ('
    + 'workspace TEXT NOT NULL, snapshot TEXT NOT NULL, pages TEXT NOT NULL,'
    + 'PRIMARY KEY (workspace, snapshot))');
  EnsureScriptHistoryModes;
  ExecSQL('CREATE TABLE IF NOT EXISTS script_result_formats ('
    + 'script_id INTEGER UNIQUE REFERENCES scripts(id) ON DELETE CASCADE,'
    + 'run_id INTEGER UNIQUE REFERENCES script_runs(id) ON DELETE CASCADE,'
    + 'definition TEXT NOT NULL, CHECK ((script_id IS NULL) <> (run_id IS NULL)))');
end;

procedure TNTizginLocalDatabase.MigrateToVersion1;
begin
  FConnection.StartTransaction;
  try
    ExecSQL('PRAGMA user_version = 1');
    FConnection.Commit;
  except
    FConnection.Rollback;
    raise;
  end;
end;

procedure TNTizginLocalDatabase.MigrateToVersion2;
begin
  FConnection.StartTransaction;
  try
    ExecSQL('CREATE TABLE IF NOT EXISTS server_groups ('
      + 'id INTEGER PRIMARY KEY AUTOINCREMENT,'
      + 'parent_id INTEGER NULL REFERENCES server_groups(id) ON DELETE SET NULL,'
      + 'name TEXT NOT NULL,'
      + 'sort_order INTEGER NOT NULL DEFAULT 0'
      + ')');
    ExecSQL('CREATE TABLE IF NOT EXISTS local_servers ('
      + 'id INTEGER PRIMARY KEY AUTOINCREMENT,'
      + 'group_id INTEGER NULL REFERENCES server_groups(id) ON DELETE SET NULL,'
      + 'name TEXT NULL,'
      + 'host TEXT NOT NULL,'
      + 'port INTEGER NOT NULL DEFAULT 22,'
      + 'username TEXT NOT NULL,'
      + 'auth_type INTEGER NOT NULL DEFAULT 0,'
      + 'password TEXT NULL,'
      + 'key_id INTEGER NULL,'
      + 'notes TEXT NULL,'
      + 'last_connected REAL NULL'
      + ')');
    ExecSQL('CREATE INDEX IF NOT EXISTS idx_local_servers_group_id ON local_servers(group_id)');
    ExecSQL('CREATE INDEX IF NOT EXISTS idx_local_servers_name ON local_servers(name)');
    ExecSQL('CREATE INDEX IF NOT EXISTS idx_local_servers_host ON local_servers(host)');
    ExecSQL('CREATE INDEX IF NOT EXISTS idx_server_groups_parent_id ON server_groups(parent_id)');
    ExecSQL('PRAGMA user_version = 2');
    FConnection.Commit;
  except
    FConnection.Rollback;
    raise;
  end;
end;

procedure TNTizginLocalDatabase.MigrateToVersion3;
begin
  FConnection.StartTransaction;
  try
    ExecSQL('CREATE TABLE IF NOT EXISTS ssh_keys ('
      + 'id INTEGER PRIMARY KEY AUTOINCREMENT,'
      + 'name TEXT NOT NULL,'
      + 'key_type TEXT NULL,'
      + 'key_data TEXT NOT NULL,'
      + 'key_pub TEXT NULL'
      + ')');
    ExecSQL('PRAGMA user_version = 3');
    FConnection.Commit;
  except
    FConnection.Rollback;
    raise;
  end;
end;

procedure TNTizginLocalDatabase.MigrateToVersion4;
begin
  FConnection.StartTransaction;
  try
    ExecSQL('ALTER TABLE local_servers ADD COLUMN theme_file TEXT NULL');
    ExecSQL('ALTER TABLE local_servers ADD COLUMN font_family TEXT NOT NULL DEFAULT ''Source Code Pro''');
    ExecSQL('ALTER TABLE local_servers ADD COLUMN font_size REAL NOT NULL DEFAULT 13');
    ExecSQL('ALTER TABLE local_servers ADD COLUMN font_style INTEGER NOT NULL DEFAULT 0');
    ExecSQL('PRAGMA user_version = 4');
    FConnection.Commit;
  except
    FConnection.Rollback;
    raise;
  end;
end;
procedure TNTizginLocalDatabase.MigrateToVersion5;
begin
  FConnection.StartTransaction;
  try
    ExecSQL('CREATE INDEX IF NOT EXISTS idx_local_servers_key_id ' +
      'ON local_servers(key_id)');
    ExecSQL('PRAGMA user_version = 5');
    FConnection.Commit;
  except
    FConnection.Rollback;
    raise;
  end;
end;

procedure TNTizginLocalDatabase.MigrateToVersion6;
begin
  FConnection.StartTransaction;
  try
    ExecSQL('CREATE TABLE IF NOT EXISTS scripts ('
      + 'id INTEGER PRIMARY KEY AUTOINCREMENT,'
      + 'name TEXT NOT NULL,'
      + 'body TEXT NOT NULL,'
      + 'created REAL NULL'
      + ')');
    ExecSQL('CREATE INDEX IF NOT EXISTS idx_scripts_name ON scripts(name)');
    ExecSQL('PRAGMA user_version = 6');
    FConnection.Commit;
  except
    FConnection.Rollback;
    raise;
  end;
end;

procedure TNTizginLocalDatabase.MigrateToVersion7;
begin
  FConnection.StartTransaction;
  try
    ExecSQL('PRAGMA user_version = 7');
    FConnection.Commit;
  except
    FConnection.Rollback;
    raise;
  end;
end;

procedure TNTizginLocalDatabase.MigrateToVersion8;
begin
  FConnection.StartTransaction;
  try
    ExecSQL('CREATE TABLE IF NOT EXISTS script_variables ('
      + 'id INTEGER PRIMARY KEY AUTOINCREMENT,'
      + 'script_id INTEGER NOT NULL REFERENCES scripts(id) ON DELETE CASCADE,'
      + 'name TEXT NOT NULL,'
      + 'label TEXT NULL,'
      + 'var_type TEXT NOT NULL DEFAULT ''string'','
      + 'default_value TEXT NULL,'
      + 'required INTEGER NOT NULL DEFAULT 0,'
      + 'scope TEXT NOT NULL DEFAULT ''global'','
      + 'sort_order INTEGER NOT NULL DEFAULT 0,'
      + 'UNIQUE(script_id, name)'
      + ')');
    ExecSQL('CREATE TABLE IF NOT EXISTS script_variable_values ('
      + 'script_id INTEGER NOT NULL REFERENCES scripts(id) ON DELETE CASCADE,'
      + 'variable_id INTEGER NOT NULL REFERENCES script_variables(id) ON DELETE CASCADE,'
      + 'server_id INTEGER NOT NULL DEFAULT 0,'
      + 'value TEXT NULL,'
      + 'PRIMARY KEY(script_id, variable_id, server_id)'
      + ')');
    ExecSQL('CREATE INDEX IF NOT EXISTS idx_script_variables_script_id ON script_variables(script_id)');
    ExecSQL('CREATE INDEX IF NOT EXISTS idx_script_variable_values_script_server ON script_variable_values(script_id, server_id)');
    ExecSQL('PRAGMA user_version = 8');
    FConnection.Commit;
  except
    FConnection.Rollback;
    raise;
  end;
end;
procedure TNTizginLocalDatabase.MigrateToVersion9;
begin
  FConnection.StartTransaction;
  try
    ExecSQL('CREATE TABLE IF NOT EXISTS search_history ('
      + 'context TEXT NOT NULL,'
      + 'query TEXT NOT NULL,'
      + 'normalized_query TEXT NOT NULL,'
      + 'used_at REAL NOT NULL,'
      + 'PRIMARY KEY(context, normalized_query)'
      + ')');
    ExecSQL('CREATE INDEX IF NOT EXISTS idx_search_history_used_at '
      + 'ON search_history(context, used_at DESC)');
    ExecSQL('CREATE TABLE IF NOT EXISTS server_navigation_state ('
      + 'source TEXT NOT NULL,'
      + 'server_id INTEGER NOT NULL,'
      + 'last_opened REAL NULL,'
      + 'open_count INTEGER NOT NULL DEFAULT 0,'
      + 'favorite INTEGER NOT NULL DEFAULT 0,'
      + 'favorited_at REAL NULL,'
      + 'PRIMARY KEY(source, server_id)'
      + ')');
    ExecSQL('CREATE INDEX IF NOT EXISTS idx_server_navigation_recent '
      + 'ON server_navigation_state(source, last_opened DESC)');
    ExecSQL('CREATE INDEX IF NOT EXISTS idx_server_navigation_favorite '
      + 'ON server_navigation_state(source, favorite, favorited_at DESC)');
    ExecSQL('PRAGMA user_version = 9');
    FConnection.Commit;
  except
    FConnection.Rollback;
    raise;
  end;
end;
procedure TNTizginLocalDatabase.MigrateToVersion10;
begin
  FConnection.StartTransaction;
  try
    ExecSQL('CREATE TABLE IF NOT EXISTS script_runs ('
      + 'id INTEGER PRIMARY KEY AUTOINCREMENT,'
      + 'parent_run_id INTEGER NULL REFERENCES script_runs(id) ON DELETE SET NULL,'
      + 'schema_version INTEGER NOT NULL DEFAULT 3,'
      + 'run_status TEXT NOT NULL,'
      + 'script_id INTEGER NOT NULL,'
      + 'script_name TEXT NOT NULL,'
      + 'script_body TEXT NOT NULL,'
      + 'started_at REAL NOT NULL,'
      + 'finished_at REAL NULL,'
      + 'parallel_limit INTEGER NOT NULL,'
      + 'global_variables_json TEXT NOT NULL DEFAULT ''{}'''
      + ')');
    ExecSQL('CREATE TABLE IF NOT EXISTS script_run_targets ('
      + 'id INTEGER PRIMARY KEY AUTOINCREMENT,'
      + 'run_id INTEGER NOT NULL REFERENCES script_runs(id) ON DELETE CASCADE,'
      + 'server_id INTEGER NOT NULL,'
      + 'server_name TEXT NOT NULL,'
      + 'host TEXT NOT NULL,'
      + 'port INTEGER NOT NULL,'
      + 'username TEXT NOT NULL,'
      + 'resolved_variables_json TEXT NOT NULL DEFAULT ''{}'','
      + 'task_state TEXT NOT NULL,'
      + 'final_outcome TEXT NULL,'
      + 'final_stage TEXT NOT NULL,'
      + 'error_code TEXT NULL,'
      + 'exit_code INTEGER NULL,'
      + 'started_at REAL NULL,'
      + 'finished_at REAL NULL,'
      + 'output TEXT NULL,'
      + 'error_text TEXT NULL,'
      + 'UNIQUE(run_id, server_id)'
      + ')');
    ExecSQL('CREATE INDEX IF NOT EXISTS idx_script_runs_started_at ON script_runs(started_at DESC)');
    ExecSQL('CREATE INDEX IF NOT EXISTS idx_script_runs_parent ON script_runs(parent_run_id)');
    ExecSQL('CREATE INDEX IF NOT EXISTS idx_script_run_targets_run ON script_run_targets(run_id, final_outcome)');
    ExecSQL('PRAGMA user_version = 10');
    FConnection.Commit;
  except
    FConnection.Rollback;
    raise;
  end;
end;
procedure TNTizginLocalDatabase.MigrateToVersion11;
begin
  FConnection.StartTransaction;
  try
    ExecSQL('ALTER TABLE script_variables ADD COLUMN is_list INTEGER NOT NULL DEFAULT 0');
    ExecSQL('ALTER TABLE script_variables ADD COLUMN is_secret INTEGER NOT NULL DEFAULT 0');
    ExecSQL('UPDATE script_variables SET is_secret = 1 WHERE lower(var_type) = ''password''');
    ExecSQL('PRAGMA user_version = 11');
    FConnection.Commit;
  except
    FConnection.Rollback;
    raise;
  end;
end;
procedure TNTizginLocalDatabase.Open(const APath, AKey: string);
begin
  if AKey = '' then
    raise ENTizginDatabaseError.Create('Ключ локальной базы данных не задан.');
  FConnection.Close;
  FConnection.Params.Clear;
  FConnection.Params.DriverID := 'SQLite';
  FConnection.Params.Database := APath;
  FConnection.Params.Values['Encrypt'] := 'aes-256';
  FConnection.Params.Values['Password'] := AKey;
  FConnection.Connected := True;
  try
    if QueryString('PRAGMA cipher_version') = '' then
      raise ENTizginDatabaseError.Create(
        'Encryption-capable SQLite library недоступна.');
    try
      QueryInteger('SELECT COUNT(*) FROM sqlite_master');
    except
      on E: Exception do
      begin
        if Pos('locked', LowerCase(E.Message)) > 0 then
          raise ENTizginDatabaseError.Create(
            'Локальная база данных заблокирована другим процессом.');
        raise ENTizginDatabaseError.Create(
          'Ключ локальной базы данных недоступен или отклонён.');
      end;
    end;
    ApplyPragmas;
    Migrate;
  except
    FConnection.Close;
    FConnection.Params.Values['Password'] := '';
    raise;
  end;
end;

procedure TNTizginLocalDatabase.CopyLegacyTables(
  const ALegacyConnection: TFDConnection);
var
  Tables, MainColumns, LegacyColumns: TStringList;
  TableQuery, ExistsQuery, SourceQuery, TargetQuery: TFDQuery;
  TableName, ColumnName, ColumnList, ParameterList: string;
  I: Integer;

  function QuoteIdentifier(const AValue: string): string;
  begin
    Result := '"' + StringReplace(AValue, '"', '""', [rfReplaceAll]) + '"';
  end;

  procedure LoadColumns(const AConnection: TFDConnection;
    const ATable: string; AColumns: TStrings);
  var
    ColumnQuery: TFDQuery;
  begin
    AColumns.Clear;
    ColumnQuery := TFDQuery.Create(nil);
    try
      ColumnQuery.Connection := AConnection;
      ColumnQuery.SQL.Text := 'PRAGMA table_info(' +
        QuoteIdentifier(ATable) + ')';
      ColumnQuery.Open;
      while not ColumnQuery.Eof do
      begin
        AColumns.Add(ColumnQuery.FieldByName('name').AsString);
        ColumnQuery.Next;
      end;
    finally
      ColumnQuery.Free;
    end;
  end;

begin
  Tables := TStringList.Create;
  MainColumns := TStringList.Create;
  LegacyColumns := TStringList.Create;
  TableQuery := TFDQuery.Create(nil);
  ExistsQuery := TFDQuery.Create(nil);
  SourceQuery := TFDQuery.Create(nil);
  TargetQuery := TFDQuery.Create(nil);
  try
    MainColumns.CaseSensitive := False;
    LegacyColumns.CaseSensitive := False;

    TableQuery.Connection := ALegacyConnection;
    TableQuery.SQL.Text := 'SELECT name FROM sqlite_master ' +
      'WHERE type=''table'' AND name NOT LIKE ''sqlite_%'' ORDER BY name';
    TableQuery.Open;
    while not TableQuery.Eof do
    begin
      Tables.Add(TableQuery.Fields[0].AsString);
      TableQuery.Next;
    end;

    ExistsQuery.Connection := FConnection;
    for TableName in Tables do
    begin
      ExistsQuery.Close;
      ExistsQuery.SQL.Text := 'SELECT COUNT(*) FROM sqlite_master ' +
        'WHERE type=''table'' AND name=:name';
      ExistsQuery.ParamByName('name').AsString := TableName;
      ExistsQuery.Open;
      if ExistsQuery.Fields[0].AsInteger = 0 then
        Continue;

      LoadColumns(FConnection, TableName, MainColumns);
      LoadColumns(ALegacyConnection, TableName, LegacyColumns);
      ColumnList := '';
      ParameterList := '';
      for I := 0 to MainColumns.Count - 1 do
      begin
        ColumnName := MainColumns[I];
        if LegacyColumns.IndexOf(ColumnName) < 0 then
          Continue;
        if ColumnList <> '' then
        begin
          ColumnList := ColumnList + ',';
          ParameterList := ParameterList + ',';
        end;
        ColumnList := ColumnList + QuoteIdentifier(ColumnName);
        ParameterList := ParameterList + ':p' + I.ToString;
      end;
      if ColumnList = '' then
        Continue;

      SourceQuery.Close;
      SourceQuery.Connection := ALegacyConnection;
      SourceQuery.SQL.Text := 'SELECT ' + ColumnList + ' FROM ' +
        QuoteIdentifier(TableName);
      SourceQuery.Open;

      TargetQuery.Close;
      TargetQuery.Connection := FConnection;
      TargetQuery.SQL.Text := 'INSERT INTO ' + QuoteIdentifier(TableName) +
        ' (' + ColumnList + ') VALUES (' + ParameterList + ')';
      while not SourceQuery.Eof do
      begin
        for I := 0 to SourceQuery.FieldCount - 1 do
        begin
          TargetQuery.Params[I].DataType := SourceQuery.Fields[I].DataType;
          if SourceQuery.Fields[I].IsNull then
            TargetQuery.Params[I].Clear
          else
            TargetQuery.Params[I].Value := SourceQuery.Fields[I].Value;
        end;
        TargetQuery.ExecSQL;
        SourceQuery.Next;
      end;
    end;
  finally
    TargetQuery.Free;
    SourceQuery.Free;
    ExistsQuery.Free;
    TableQuery.Free;
    LegacyColumns.Free;
    MainColumns.Free;
    Tables.Free;
  end;
end;

procedure TNTizginLocalDatabase.MigratePlaintextDatabase(const ALegacyPath,
  ATargetPath, AKey: string);
var
  TempPath, Stage: string;
  LegacyConnection: TFDConnection;
begin
  if not TFile.Exists(ALegacyPath) or TFile.Exists(ATargetPath) then
    Exit;

  TempPath := ATargetPath + '.migrating';
  if TFile.Exists(TempPath) then
    TFile.Delete(TempPath);
  Stage := 'создание зашифрованной базы';
  Open(TempPath, AKey);
  LegacyConnection := TFDConnection.Create(nil);
  try
    try
      Stage := 'открытие исходной базы';
      LegacyConnection.LoginPrompt := False;
    LegacyConnection.Params.DriverID := 'SQLite';
    LegacyConnection.Params.Database := ALegacyPath;
    LegacyConnection.Connected := True;

    ExecSQL('PRAGMA foreign_keys = OFF');
    FConnection.StartTransaction;
    try
      Stage := 'копирование таблиц';
      CopyLegacyTables(LegacyConnection);
      FConnection.Commit;
    except
      FConnection.Rollback;
      raise;
    end;
    Stage := 'проверка внешних ключей';
    ExecSQL('PRAGMA foreign_keys = ON');
    if QueryInteger('SELECT COUNT(*) FROM pragma_foreign_key_check') <> 0 then
      raise ENTizginDatabaseError.Create(
        'Миграция базы нарушила ссылочную целостность.');
    if not SameText(QueryString('PRAGMA integrity_check'), 'ok') then
      raise ENTizginDatabaseError.Create(
        'Проверка целостности новой базы завершилась ошибкой.');
    except
      Close;
      if TFile.Exists(TempPath) then
        TFile.Delete(TempPath);
      raise ENTizginDatabaseError.CreateFmt(
        'Миграция локальной базы: %s: %s', [Stage, Exception(ExceptObject).Message]);
    end;
  finally
    LegacyConnection.Free;
  end;
  Close;
  TFile.Move(TempPath, ATargetPath);
end;

function TNTizginLocalDatabase.QueryInteger(const ASQL: string): Integer;
var
  Query: TFDQuery;
begin
  Query := TFDQuery.Create(nil);
  try
    Query.Connection := FConnection;
    Query.SQL.Text := ASQL;
    Query.Open;
    Result := Query.Fields[0].AsInteger;
  finally
    Query.Free;
  end;
end;

function TNTizginLocalDatabase.QueryString(const ASQL: string): string;
var
  Query: TFDQuery;
begin
  Query := TFDQuery.Create(nil);
  try
    Query.Connection := FConnection;
    Query.SQL.Text := ASQL;
    Query.Open;
    if Query.Eof or (Query.FieldCount = 0) then
      Result := ''
    else
      Result := Query.Fields[0].AsString;
  finally
    Query.Free;
  end;
end;

end.
