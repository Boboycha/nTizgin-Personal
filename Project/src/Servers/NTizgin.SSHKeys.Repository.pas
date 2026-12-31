unit NTizgin.SSHKeys.Repository;

interface

uses
  System.Classes, System.SysUtils, NTizgin.Database.Local, NTizgin.Servers.Model;

type
  ENTizginSSHKeysError = class(Exception);

  TLocalSSHKeysRepository = class
  private
    FDatabase: TNTizginLocalDatabase;
    function LastInsertId: Integer;
    function KeyIdentity(const AKey: TLocalSSHKey): string;
  public
    constructor Create(ADatabase: TNTizginLocalDatabase);
    function LoadInfos: TLocalSSHKeyInfoArray;
    function LoadKey(AId: Integer): TLocalSSHKey;
    procedure SaveKey(var AKey: TLocalSSHKey);
    function ImportKeyFiles(Files, Failed: TStrings; out Duplicates: Integer): Integer;
    function CountKeyReferences(AKeyId: Integer): Integer;
    procedure DeleteKey(AKeyId: Integer);
    function ImportFromFleet(const AFileName: string): TFleetImportSummary;
  end;

implementation

uses
  System.Generics.Collections, Data.DB, FireDAC.Comp.Client,
  FireDAC.Stan.Param, NTizgin.SSHKeys.Service;

const
  // Count stored links, including one link per inherited group profile.
  KEY_REFERENCES_SQL =
    'SELECT key_id FROM local_servers WHERE key_id IS NOT NULL'
    ;

type
  TFleetKeyRow = record
    SourceId: Integer;
    Key: TLocalSSHKey;
  end;

  TFleetServerRow = record
    Name: string;
    Host: string;
    Port: Integer;
    Username: string;
    AuthType: Integer;
    Password: string;
    SourceKeyId: Integer;
    KeyData: string;
    KeyPub: string;
    Notes: string;
    ThemeFile: string;
    FontFamily: string;
    FontSize: Single;
    FontStyle: Integer;
  end;

function NewQuery(AConnection: TFDConnection): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := AConnection;
end;

constructor TLocalSSHKeysRepository.Create(ADatabase: TNTizginLocalDatabase);
begin
  inherited Create;
  if ADatabase = nil then
    raise ENTizginSSHKeysError.Create('Локальная база не инициализирована.');
  FDatabase := ADatabase;
end;

function TLocalSSHKeysRepository.LastInsertId: Integer;
var
  Q: TFDQuery;
begin
  Q := NewQuery(FDatabase.Connection);
  try
    Q.SQL.Text := 'SELECT last_insert_rowid()';
    Q.Open;
    Result := Q.Fields[0].AsInteger;
  finally
    Q.Free;
  end;
end;

function TLocalSSHKeysRepository.KeyIdentity(
  const AKey: TLocalSSHKey): string;
begin
  if Trim(AKey.KeyPub) <> '' then
    Result := 'P:' + NormalizePublicKey(AKey.KeyPub)
  else
    Result := 'K:' + NormalizePrivateKey(AKey.KeyData);
end;

function TLocalSSHKeysRepository.LoadInfos: TLocalSSHKeyInfoArray;
var
  Q: TFDQuery;
  Items: TList<TLocalSSHKeyInfo>;
  Item: TLocalSSHKeyInfo;
begin
  Items := TList<TLocalSSHKeyInfo>.Create;
  try
    Q := NewQuery(FDatabase.Connection);
    try
      Q.SQL.Text :=
        'SELECT k.id, k.name, k.key_type, k.key_pub, COALESCE(r.n, 0) ref_count '
        + 'FROM ssh_keys k LEFT JOIN (SELECT key_id, COUNT(*) n FROM ('
        + KEY_REFERENCES_SQL + ') GROUP BY key_id) r ON r.key_id = k.id '
        + 'ORDER BY k.name COLLATE NOCASE, k.id';
      Q.Open;
      while not Q.Eof do
      begin
        Item.Id := Q.FieldByName('id').AsInteger;
        Item.Name := Q.FieldByName('name').AsString;
        Item.KeyType := Q.FieldByName('key_type').AsString;
        Item.KeyPub := Q.FieldByName('key_pub').AsString;
        Item.ReferenceCount := Q.FieldByName('ref_count').AsInteger;
        Items.Add(Item);
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    Result := Items.ToArray;
  finally
    Items.Free;
  end;
end;

function TLocalSSHKeysRepository.LoadKey(AId: Integer): TLocalSSHKey;
var
  Q: TFDQuery;
begin
  Result := Default(TLocalSSHKey);
  Q := NewQuery(FDatabase.Connection);
  try
    Q.SQL.Text := 'SELECT id, name, key_type, key_data, key_pub '
      + 'FROM ssh_keys WHERE id = :id';
    Q.ParamByName('id').AsInteger := AId;
    Q.Open;
    if Q.Eof then
      raise ENTizginSSHKeysError.CreateFmt('SSH-ключ #%d не найден.', [AId]);
    Result.Id := Q.FieldByName('id').AsInteger;
    Result.Name := Q.FieldByName('name').AsString;
    Result.KeyType := Q.FieldByName('key_type').AsString;
    Result.KeyData := Q.FieldByName('key_data').AsString;
    Result.KeyPub := Q.FieldByName('key_pub').AsString;
  finally
    Q.Free;
  end;
end;

procedure TLocalSSHKeysRepository.SaveKey(var AKey: TLocalSSHKey);
var
  Q: TFDQuery;
  PublicKey, KeyType: string;
begin
  if Trim(AKey.Name) = '' then
    raise ENTizginSSHKeysError.Create('Имя SSH-ключа обязательно.');
  ValidateAndDescribeSSHKey(AKey.KeyData, AKey.KeyPub, PublicKey, KeyType);
  AKey.KeyData := NormalizePrivateKey(AKey.KeyData);
  if PublicKey <> '' then
    AKey.KeyPub := PublicKey;
  AKey.KeyType := KeyType;

  Q := NewQuery(FDatabase.Connection);
  try
    if AKey.Id = 0 then
      Q.SQL.Text := 'INSERT INTO ssh_keys (name, key_type, key_data, key_pub) '
        + 'VALUES (:name, :key_type, :key_data, :key_pub)'
    else
    begin
      Q.SQL.Text := 'UPDATE ssh_keys SET name = :name, key_type = :key_type, '
        + 'key_data = :key_data, key_pub = :key_pub WHERE id = :id';
      Q.ParamByName('id').AsInteger := AKey.Id;
    end;
    Q.ParamByName('name').AsWideString := Trim(AKey.Name);
    Q.ParamByName('key_type').AsWideString := AKey.KeyType;
    Q.ParamByName('key_data').AsWideString := AKey.KeyData;
    Q.ParamByName('key_pub').AsWideString := AKey.KeyPub;
    Q.ExecSQL;
    if AKey.Id = 0 then
      AKey.Id := LastInsertId;
  finally
    Q.Free;
  end;
end;

function TLocalSSHKeysRepository.ImportKeyFiles(Files, Failed: TStrings;
  out Duplicates: Integer): Integer;
var
  Known: TDictionary<string, Boolean>;
  Info: TLocalSSHKeyInfo;
  Key: TLocalSSHKey;
  Pair: TSSHKeyPair;
  FileName, Identity: string;
begin
  Result := 0;
  Duplicates := 0;
  Failed.Clear;
  Known := TDictionary<string, Boolean>.Create;
  try
    for Info in LoadInfos do
    begin
      Key := Default(TLocalSSHKey);
      Key.KeyPub := Info.KeyPub;
      if Trim(Key.KeyPub) = '' then
        Key := LoadKey(Info.Id);
      Known.AddOrSetValue(KeyIdentity(Key), True);
    end;
    for FileName in Files do
    begin
      try
        Pair := ReadSSHKeyPairFile(FileName);
        Key := Default(TLocalSSHKey);
        Key.Name := ExtractFileName(FileName);
        if SameText(ExtractFileExt(Key.Name), '.pub') then
          Key.Name := ChangeFileExt(Key.Name, '');
        Key.KeyData := Pair.PrivateKey;
        Key.KeyPub := Pair.PublicKey;
        Identity := KeyIdentity(Key);
        if Known.ContainsKey(Identity) then
        begin
          Inc(Duplicates);
          Continue;
        end;
        SaveKey(Key);
        Known.Add(Identity, True);
        Inc(Result);
      except
        on E: Exception do
          Failed.Add(ExtractFileName(FileName));
      end;
    end;
  finally
    Known.Free;
  end;
end;

function TLocalSSHKeysRepository.CountKeyReferences(
  AKeyId: Integer): Integer;
var
  Q: TFDQuery;
begin
  Q := NewQuery(FDatabase.Connection);
  try
    Q.SQL.Text := 'SELECT COUNT(*) FROM (' + KEY_REFERENCES_SQL + ') WHERE key_id = :id';
    Q.ParamByName('id').AsInteger := AKeyId;
    Q.Open;
    Result := Q.Fields[0].AsInteger;
  finally
    Q.Free;
  end;
end;

procedure TLocalSSHKeysRepository.DeleteKey(AKeyId: Integer);
var
  Q: TFDQuery;
begin
  FDatabase.Connection.StartTransaction;
  try
    Q := NewQuery(FDatabase.Connection);
    try
      Q.SQL.Text := 'UPDATE local_servers SET key_id = NULL WHERE key_id = :id';
      Q.ParamByName('id').AsInteger := AKeyId;
      Q.ExecSQL;
      Q.SQL.Text := 'DELETE FROM ssh_keys WHERE id = :id';
      Q.ParamByName('id').AsInteger := AKeyId;
      Q.ExecSQL;
      if Q.RowsAffected = 0 then
        raise ENTizginSSHKeysError.CreateFmt('SSH-ключ #%d не найден.', [AKeyId]);
    finally
      Q.Free;
    end;
    FDatabase.Connection.Commit;
  except
    FDatabase.Connection.Rollback;
    raise;
  end;
end;

function ServerIdentity(const AHost: string; APort: Integer;
  const AUsername: string): string;
begin
  if APort = 0 then
    APort := 22;
  Result := LowerCase(Trim(AHost)) + '|' + APort.ToString + '|'
    + LowerCase(Trim(AUsername));
end;

function TLocalSSHKeysRepository.ImportFromFleet(
  const AFileName: string): TFleetImportSummary;
var
  Q: TFDQuery;
  KeyRows: TList<TFleetKeyRow>;
  ServerRows: TList<TFleetServerRow>;
  ExistingKeys: TDictionary<string, Integer>;
  ExistingServers: TDictionary<string, Byte>;
  SourceKeyMap: TDictionary<Integer, Integer>;
  Info: TLocalSSHKeyInfo;
  ExistingKey, Key: TLocalSSHKey;
  KeyRow: TFleetKeyRow;
  ServerRow: TFleetServerRow;
  Identity, SafePath: string;
  LocalKeyId, EffectivePort, I: Integer;
  Summary: TFleetImportSummary;

  procedure LoadSourceRows;
  begin
    Q := NewQuery(FDatabase.Connection);
    try
      Q.SQL.Text := 'SELECT id, name, key_type, key_data, key_pub FROM fleet.ssh_keys';
      Q.Open;
      while not Q.Eof do
      begin
        KeyRow.SourceId := Q.FieldByName('id').AsInteger;
        KeyRow.Key := Default(TLocalSSHKey);
        KeyRow.Key.Name := Q.FieldByName('name').AsString;
        KeyRow.Key.KeyType := Q.FieldByName('key_type').AsString;
        KeyRow.Key.KeyData := Q.FieldByName('key_data').AsString;
        KeyRow.Key.KeyPub := Q.FieldByName('key_pub').AsString;
        KeyRows.Add(KeyRow);
        Q.Next;
      end;
      Q.Close;
      Q.SQL.Text := 'SELECT name, host, port, username, auth_type, password, '
        + 'key_id, key_data, key_pub, notes, theme_file, font_family, '
        + 'font_size, font_bold, font_italic FROM fleet.servers';
      Q.Open;
      while not Q.Eof do
      begin
        ServerRow.Name := Q.FieldByName('name').AsString;
        ServerRow.Host := Q.FieldByName('host').AsString;
        ServerRow.Port := Q.FieldByName('port').AsInteger;
        ServerRow.Username := Q.FieldByName('username').AsString;
        ServerRow.AuthType := Q.FieldByName('auth_type').AsInteger;
        ServerRow.Password := Q.FieldByName('password').AsString;
        ServerRow.SourceKeyId := 0;
        if not Q.FieldByName('key_id').IsNull then
          ServerRow.SourceKeyId := Q.FieldByName('key_id').AsInteger;
        ServerRow.KeyData := Q.FieldByName('key_data').AsString;
        ServerRow.KeyPub := Q.FieldByName('key_pub').AsString;
        ServerRow.Notes := Q.FieldByName('notes').AsString;
        ServerRow.ThemeFile := Q.FieldByName('theme_file').AsString;
        ServerRow.FontFamily := Q.FieldByName('font_family').AsString;
        ServerRow.FontSize := Q.FieldByName('font_size').AsFloat;
        ServerRow.FontStyle := 0;
        if Q.FieldByName('font_bold').AsInteger <> 0 then
          ServerRow.FontStyle := 1;
        if Q.FieldByName('font_italic').AsInteger <> 0 then
          Inc(ServerRow.FontStyle, 2);
        ServerRows.Add(ServerRow);
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  end;

  function EnsureKey(var AKey: TLocalSSHKey): Integer;
  var
    PublicKey, KeyType: string;
  begin
    ValidateAndDescribeSSHKey(AKey.KeyData, AKey.KeyPub, PublicKey, KeyType);
    if PublicKey <> '' then
      AKey.KeyPub := PublicKey;
    AKey.KeyType := KeyType;
    Identity := KeyIdentity(AKey);
    if ExistingKeys.TryGetValue(Identity, Result) then
    begin
      Inc(Summary.KeysReused);
      Exit;
    end;
    if Trim(AKey.Name) = '' then
      AKey.Name := 'Imported SSH key';
    SaveKey(AKey);
    ExistingKeys.Add(Identity, AKey.Id);
    Inc(Summary.KeysAdded);
    Result := AKey.Id;
  end;

begin
  Summary := Default(TFleetImportSummary);
  if not FileExists(AFileName) then
    raise ENTizginSSHKeysError.CreateFmt('Файл nbFleet не найден: %s', [AFileName]);
  KeyRows := TList<TFleetKeyRow>.Create;
  ServerRows := TList<TFleetServerRow>.Create;
  ExistingKeys := TDictionary<string, Integer>.Create;
  ExistingServers := TDictionary<string, Byte>.Create;
  SourceKeyMap := TDictionary<Integer, Integer>.Create;
  SafePath := StringReplace(AFileName, '''', '''''', [rfReplaceAll]);
  try
    Q := NewQuery(FDatabase.Connection);
    try
      Q.SQL.Text := 'ATTACH DATABASE ''' + SafePath + ''' AS fleet KEY ''''';
      Q.ExecSQL;
    finally
      Q.Free;
    end;
    try
      LoadSourceRows;
      for Info in LoadInfos do
      begin
        ExistingKey := LoadKey(Info.Id);
        ExistingKeys.AddOrSetValue(KeyIdentity(ExistingKey), ExistingKey.Id);
        ExistingKey.KeyData := '';
      end;
      Q := NewQuery(FDatabase.Connection);
      try
        Q.SQL.Text := 'SELECT host, port, username FROM local_servers';
        Q.Open;
        while not Q.Eof do
        begin
          ExistingServers.AddOrSetValue(ServerIdentity(
            Q.FieldByName('host').AsString, Q.FieldByName('port').AsInteger,
            Q.FieldByName('username').AsString), 0);
          Q.Next;
        end;
      finally
        Q.Free;
      end;

      FDatabase.Connection.StartTransaction;
      try
        for KeyRow in KeyRows do
        begin
          Key := KeyRow.Key;
          LocalKeyId := EnsureKey(Key);
          SourceKeyMap.AddOrSetValue(KeyRow.SourceId, LocalKeyId);
          Key.KeyData := '';
        end;
        for ServerRow in ServerRows do
        begin
          Identity := ServerIdentity(ServerRow.Host, ServerRow.Port,
            ServerRow.Username);
          if ExistingServers.ContainsKey(Identity) then
          begin
            Inc(Summary.ServersSkipped);
            Continue;
          end;
          LocalKeyId := 0;
          if (ServerRow.SourceKeyId > 0) then
            SourceKeyMap.TryGetValue(ServerRow.SourceKeyId, LocalKeyId);
          if (ServerRow.AuthType = Ord(satPublicKey)) and (LocalKeyId = 0)
            and (Trim(ServerRow.KeyData) <> '') then
          begin
            Key := Default(TLocalSSHKey);
            Key.Name := Trim(ServerRow.Name) + ' key';
            Key.KeyData := ServerRow.KeyData;
            Key.KeyPub := ServerRow.KeyPub;
            LocalKeyId := EnsureKey(Key);
            Key.KeyData := '';
          end;
          if (ServerRow.AuthType = Ord(satPublicKey)) and (LocalKeyId = 0) then
          begin
            Inc(Summary.ServersSkipped);
            Continue;
          end;
          Q := NewQuery(FDatabase.Connection);
          try
            Q.SQL.Text := 'INSERT INTO local_servers (group_id, name, host, port, '
              + 'username, auth_type, password, key_id, notes, theme_file, '
              + 'font_family, font_size, font_style) VALUES (NULL, :name, :host, '
              + ':port, :username, :auth_type, :password, :key_id, :notes, '
              + ':theme_file, :font_family, :font_size, :font_style)';
            Q.ParamByName('name').AsWideString := ServerRow.Name;
            Q.ParamByName('host').AsWideString := Trim(ServerRow.Host);
            EffectivePort := ServerRow.Port;
            if EffectivePort = 0 then EffectivePort := 22;
            Q.ParamByName('port').AsInteger := EffectivePort;
            Q.ParamByName('username').AsWideString := Trim(ServerRow.Username);
            Q.ParamByName('auth_type').AsInteger := ServerRow.AuthType;
            Q.ParamByName('password').AsWideString := ServerRow.Password;
            Q.ParamByName('key_id').DataType := ftInteger;
            if LocalKeyId = 0 then Q.ParamByName('key_id').Clear
            else Q.ParamByName('key_id').AsInteger := LocalKeyId;
            Q.ParamByName('notes').AsWideString := ServerRow.Notes;
            Q.ParamByName('theme_file').AsWideString := ServerRow.ThemeFile;
            Q.ParamByName('font_family').AsWideString := ServerRow.FontFamily;
            Q.ParamByName('font_size').AsFloat := ServerRow.FontSize;
            Q.ParamByName('font_style').AsInteger := ServerRow.FontStyle;
            Q.ExecSQL;
          finally
            Q.Free;
          end;
          ExistingServers.Add(Identity, 0);
          Inc(Summary.ServersAdded);
        end;
        FDatabase.Connection.Commit;
      except
        FDatabase.Connection.Rollback;
        raise;
      end;
    finally
      Q := NewQuery(FDatabase.Connection);
      try
        Q.SQL.Text := 'DETACH DATABASE fleet';
        Q.ExecSQL;
      finally
        Q.Free;
      end;
    end;
  finally
    for I := 0 to KeyRows.Count - 1 do
    begin
      KeyRow := KeyRows[I];
      KeyRow.Key.KeyData := '';
      KeyRow.Key.KeyPub := '';
      KeyRows[I] := KeyRow;
    end;
    for I := 0 to ServerRows.Count - 1 do
    begin
      ServerRow := ServerRows[I];
      ServerRow.KeyData := '';
      ServerRow.KeyPub := '';
      ServerRow.Password := '';
      ServerRows[I] := ServerRow;
    end;
    SourceKeyMap.Free;
    ExistingServers.Free;
    ExistingKeys.Free;
    ServerRows.Free;
    KeyRows.Free;
  end;
  Result := Summary;
end;

end.
