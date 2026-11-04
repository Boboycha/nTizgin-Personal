unit NTizgin.Servers.Repository;

interface

uses
  System.SysUtils, FireDAC.Comp.Client, NTizgin.Database.Local,
  NTizgin.Servers.Model;

type
  ENTizginServersError = class(Exception);

  TLocalServersRepository = class
  private
    FDatabase: TNTizginLocalDatabase;
    function Connection: TFDConnection;
    function NewQuery: TFDQuery;
    function LastInsertId: Integer;
    procedure FillGroup(Q: TFDQuery; out AGroup: TLocalServerGroup);
    procedure FillServer(Q: TFDQuery; out AServer: TLocalServer);
    procedure ValidateGroupParent(AGroupId, AParentId: Integer);
    procedure SetNullableIntegerParam(AQuery: TFDQuery;
      const AName: string; AValue: Integer);
  public
    constructor Create(ADatabase: TNTizginLocalDatabase);

    function LoadGroups: TLocalServerGroupArray;
    function LoadGroup(AId: Integer): TLocalServerGroup;
    procedure SaveGroup(var AGroup: TLocalServerGroup);
    procedure DeleteGroup(AId: Integer);
    procedure MoveGroup(AGroupId, ANewParentId: Integer);

    function LoadServers(AGroupId: Integer = -1): TLocalServerArray;
    function LoadServer(AId: Integer): TLocalServer;
    function LoadSSHKey(AId: Integer): TLocalSSHKey;
    procedure SaveServer(var AServer: TLocalServer);
    procedure SaveTerminalSettings(AServerId: Integer;
      const AThemeFile, AFontFamily: string; AFontSize: Single;
      AFontStyle: TTerminalFontStyle);
    procedure DeleteServer(AId: Integer);
    procedure MoveServer(AServerId, AGroupId: Integer);
  end;

implementation

uses
  System.Generics.Collections, Data.DB, FireDAC.Stan.Param;

constructor TLocalServersRepository.Create(ADatabase: TNTizginLocalDatabase);
begin
  inherited Create;
  if ADatabase = nil then
    raise ENTizginServersError.Create('Локальная база не инициализирована.');
  FDatabase := ADatabase;
end;

function TLocalServersRepository.Connection: TFDConnection;
begin
  Result := FDatabase.Connection;
end;

procedure TLocalServersRepository.DeleteGroup(AId: Integer);
var
  ParentId: Integer;
  Q: TFDQuery;
begin
  ParentId := LoadGroup(AId).ParentId;
  Connection.StartTransaction;
  try
    Q := NewQuery;
    try
      Q.SQL.Text := 'UPDATE local_servers SET group_id = :parent_id WHERE group_id = :id';
      SetNullableIntegerParam(Q, 'parent_id', ParentId);
      Q.ParamByName('id').AsInteger := AId;
      Q.ExecSQL;
    finally
      Q.Free;
    end;

    Q := NewQuery;
    try
      Q.SQL.Text := 'UPDATE server_groups SET parent_id = :parent_id WHERE parent_id = :id';
      SetNullableIntegerParam(Q, 'parent_id', ParentId);
      Q.ParamByName('id').AsInteger := AId;
      Q.ExecSQL;
    finally
      Q.Free;
    end;

    Q := NewQuery;
    try
      Q.SQL.Text := 'DELETE FROM server_groups WHERE id = :id';
      Q.ParamByName('id').AsInteger := AId;
      Q.ExecSQL;
    finally
      Q.Free;
    end;
    Connection.Commit;
  except
    Connection.Rollback;
    raise;
  end;
end;

procedure TLocalServersRepository.DeleteServer(AId: Integer);
var Q: TFDQuery;
begin
  Q := NewQuery;
  try
    Q.SQL.Text := 'DELETE FROM local_servers WHERE id = :id';
    Q.ParamByName('id').AsInteger := AId;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TLocalServersRepository.FillGroup(Q: TFDQuery; out AGroup: TLocalServerGroup);
begin
  AGroup.Id := Q.FieldByName('id').AsInteger;
  AGroup.ParentId := 0;
  if not Q.FieldByName('parent_id').IsNull then
    AGroup.ParentId := Q.FieldByName('parent_id').AsInteger;
  AGroup.Name := Q.FieldByName('name').AsString;
  AGroup.SortOrder := Q.FieldByName('sort_order').AsInteger;
end;

procedure TLocalServersRepository.FillServer(Q: TFDQuery; out AServer: TLocalServer);
begin
  AServer.Id := Q.FieldByName('id').AsInteger;
  AServer.GroupId := 0;
  if not Q.FieldByName('group_id').IsNull then
    AServer.GroupId := Q.FieldByName('group_id').AsInteger;
  AServer.Name := Q.FieldByName('name').AsString;
  AServer.Host := Q.FieldByName('host').AsString;
  AServer.Port := Q.FieldByName('port').AsInteger;
  AServer.Username := Q.FieldByName('username').AsString;
  AServer.AuthType := TServerAuthType(Q.FieldByName('auth_type').AsInteger);
  AServer.Password := Q.FieldByName('password').AsString;
  AServer.KeyId := 0;
  if not Q.FieldByName('key_id').IsNull then
    AServer.KeyId := Q.FieldByName('key_id').AsInteger;
  AServer.Notes := Q.FieldByName('notes').AsString;
  AServer.LastConnected := 0;
  if not Q.FieldByName('last_connected').IsNull then
    AServer.LastConnected := Q.FieldByName('last_connected').AsFloat;
  AServer.ThemeFile := Q.FieldByName('theme_file').AsString;
  AServer.FontFamily := Q.FieldByName('font_family').AsString;
  AServer.FontSize := Q.FieldByName('font_size').AsFloat;
  AServer.FontStyle := TTerminalFontStyle(Q.FieldByName('font_style').AsInteger);
end;

function TLocalServersRepository.LastInsertId: Integer;
var Q: TFDQuery;
begin
  Q := NewQuery;
  try
    Q.SQL.Text := 'SELECT last_insert_rowid()';
    Q.Open;
    Result := Q.Fields[0].AsInteger;
  finally
    Q.Free;
  end;
end;

function TLocalServersRepository.LoadGroup(AId: Integer): TLocalServerGroup;
var Q: TFDQuery;
begin
  Q := NewQuery;
  try
    Q.SQL.Text := 'SELECT * FROM server_groups WHERE id = :id';
    Q.ParamByName('id').AsInteger := AId;
    Q.Open;
    if Q.Eof then
      raise ENTizginServersError.CreateFmt('Группа #%d не найдена.', [AId]);
    FillGroup(Q, Result);
  finally
    Q.Free;
  end;
end;

function TLocalServersRepository.LoadGroups: TLocalServerGroupArray;
var
  Q: TFDQuery;
  Items: TList<TLocalServerGroup>;
  Group: TLocalServerGroup;
begin
  Items := TList<TLocalServerGroup>.Create;
  try
    Q := NewQuery;
    try
      Q.SQL.Text := 'SELECT * FROM server_groups ORDER BY sort_order, name';
      Q.Open;
      while not Q.Eof do
      begin
        FillGroup(Q, Group);
        Items.Add(Group);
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

function TLocalServersRepository.LoadServer(AId: Integer): TLocalServer;
var Q: TFDQuery;
begin
  Q := NewQuery;
  try
    Q.SQL.Text := 'SELECT * FROM local_servers WHERE id = :id';
    Q.ParamByName('id').AsInteger := AId;
    Q.Open;
    if Q.Eof then
      raise ENTizginServersError.CreateFmt('Сервер #%d не найден.', [AId]);
    FillServer(Q, Result);
  finally
    Q.Free;
  end;
end;

function TLocalServersRepository.LoadSSHKey(AId: Integer): TLocalSSHKey;
var
  Q: TFDQuery;
begin
  Q := NewQuery;
  try
    Q.SQL.Text := 'SELECT id, name, key_type, key_data, key_pub '
      + 'FROM ssh_keys WHERE id = :id';
    Q.ParamByName('id').AsInteger := AId;
    Q.Open;
    if Q.Eof then
      raise ENTizginServersError.CreateFmt('SSH-ключ #%d не найден.', [AId]);
    Result.Id := Q.FieldByName('id').AsInteger;
    Result.Name := Q.FieldByName('name').AsString;
    Result.KeyType := Q.FieldByName('key_type').AsString;
    Result.KeyData := Q.FieldByName('key_data').AsString;
    Result.KeyPub := Q.FieldByName('key_pub').AsString;
  finally
    Q.Free;
  end;
end;

function TLocalServersRepository.LoadServers(AGroupId: Integer): TLocalServerArray;
var
  Q: TFDQuery;
  Items: TList<TLocalServer>;
  Server: TLocalServer;
begin
  Items := TList<TLocalServer>.Create;
  try
    Q := NewQuery;
    try
      if AGroupId < 0 then
        Q.SQL.Text := 'SELECT * FROM local_servers ORDER BY COALESCE(NULLIF(name, ''''), host)'
      else
      begin
        Q.SQL.Text := 'SELECT * FROM local_servers WHERE group_id = :gid ORDER BY COALESCE(NULLIF(name, ''''), host)';
        Q.ParamByName('gid').AsInteger := AGroupId;
      end;
      Q.Open;
      while not Q.Eof do
      begin
        FillServer(Q, Server);
        Items.Add(Server);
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

procedure TLocalServersRepository.MoveGroup(AGroupId, ANewParentId: Integer);
var Q: TFDQuery;
begin
  ValidateGroupParent(AGroupId, ANewParentId);
  Q := NewQuery;
  try
    Q.SQL.Text := 'UPDATE server_groups SET parent_id = :parent_id WHERE id = :id';
    SetNullableIntegerParam(Q, 'parent_id', ANewParentId);
    Q.ParamByName('id').AsInteger := AGroupId;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TLocalServersRepository.MoveServer(AServerId, AGroupId: Integer);
var Q: TFDQuery;
begin
  Q := NewQuery;
  try
    Q.SQL.Text := 'UPDATE local_servers SET group_id = :group_id WHERE id = :id';
    SetNullableIntegerParam(Q, 'group_id', AGroupId);
    Q.ParamByName('id').AsInteger := AServerId;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function TLocalServersRepository.NewQuery: TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := Connection;
end;

procedure TLocalServersRepository.SetNullableIntegerParam(AQuery: TFDQuery;
  const AName: string; AValue: Integer);
begin
  AQuery.ParamByName(AName).DataType := ftInteger;
  if AValue = 0 then
    AQuery.ParamByName(AName).Clear
  else
    AQuery.ParamByName(AName).AsInteger := AValue;
end;

procedure TLocalServersRepository.SaveGroup(var AGroup: TLocalServerGroup);
var Q: TFDQuery;
begin
  if Trim(AGroup.Name) = '' then
    raise ENTizginServersError.Create('Имя группы обязательно.');
  ValidateGroupParent(AGroup.Id, AGroup.ParentId);
  Q := NewQuery;
  try
    if AGroup.Id = 0 then
    begin
      Q.SQL.Text := 'INSERT INTO server_groups (parent_id, name, sort_order) VALUES (:parent_id, :name, :sort_order)';
      SetNullableIntegerParam(Q, 'parent_id', AGroup.ParentId);
      Q.ParamByName('name').AsWideString := Trim(AGroup.Name);
      Q.ParamByName('sort_order').AsInteger := AGroup.SortOrder;
      Q.ExecSQL;
      AGroup.Id := LastInsertId;
    end
    else
    begin
      Q.SQL.Text := 'UPDATE server_groups SET parent_id = :parent_id, name = :name, sort_order = :sort_order WHERE id = :id';
      SetNullableIntegerParam(Q, 'parent_id', AGroup.ParentId);
      Q.ParamByName('name').AsWideString := Trim(AGroup.Name);
      Q.ParamByName('sort_order').AsInteger := AGroup.SortOrder;
      Q.ParamByName('id').AsInteger := AGroup.Id;
      Q.ExecSQL;
    end;
  finally
    Q.Free;
  end;
end;

procedure TLocalServersRepository.ValidateGroupParent(AGroupId,
  AParentId: Integer);
var
  Q: TFDQuery;
begin
  if AParentId = 0 then
    Exit;
  if AGroupId = AParentId then
    raise ENTizginServersError.Create(
      'Группа не может быть родителем самой себе.');
  if AGroupId = 0 then
    Exit;

  Q := NewQuery;
  try
    Q.SQL.Text :=
      'WITH RECURSIVE descendants(id) AS ('
      + 'SELECT id FROM server_groups WHERE parent_id = :group_id '
      + 'UNION ALL '
      + 'SELECT g.id FROM server_groups g '
      + 'JOIN descendants d ON g.parent_id = d.id'
      + ') SELECT COUNT(*) FROM descendants WHERE id = :parent_id';
    Q.ParamByName('group_id').AsInteger := AGroupId;
    Q.ParamByName('parent_id').AsInteger := AParentId;
    Q.Open;
    if Q.Fields[0].AsInteger > 0 then
      raise ENTizginServersError.Create(
        'Нельзя переместить группу внутрь её дочерней группы.');
  finally
    Q.Free;
  end;
end;
procedure TLocalServersRepository.SaveServer(var AServer: TLocalServer);
var
  Q: TFDQuery;
  Port: Integer;
begin
  Port := AServer.Port;
  if Port = 0 then Port := 22;
  if Trim(AServer.Host) = '' then raise ENTizginServersError.Create('Host обязателен.');
  if Trim(AServer.Username) = '' then raise ENTizginServersError.Create('Username обязателен.');
  if (Port < 1) or (Port > 65535) then raise ENTizginServersError.Create('Port должен быть в диапазоне 1..65535.');
  if AServer.AuthType = satPassword then
  begin
    if AServer.Password = '' then
      raise ENTizginServersError.Create('Password обязателен для password-auth.');
    AServer.KeyId := 0;
  end
  else
  begin
    AServer.Password := '';
    if AServer.KeyId = 0 then
      raise ENTizginServersError.Create('Выберите SSH-ключ.');
    Q := NewQuery;
    try
      Q.SQL.Text := 'SELECT COUNT(*) FROM ssh_keys WHERE id = :id';
      Q.ParamByName('id').AsInteger := AServer.KeyId;
      Q.Open;
      if Q.Fields[0].AsInteger = 0 then
        raise ENTizginServersError.Create('Выбранный SSH-ключ не найден.');
    finally
      Q.Free;
    end;
  end;

  Q := NewQuery;
  try
    if AServer.Id = 0 then
      Q.SQL.Text := 'INSERT INTO local_servers (group_id, name, host, port, username, auth_type, password, key_id, notes, theme_file, font_family, font_size, font_style) VALUES (:group_id, :name, :host, :port, :username, :auth_type, :password, :key_id, :notes, :theme_file, :font_family, :font_size, :font_style)'
    else
    begin
      Q.SQL.Text := 'UPDATE local_servers SET group_id = :group_id, name = :name, host = :host, port = :port, username = :username, auth_type = :auth_type, password = :password, key_id = :key_id, notes = :notes, theme_file = :theme_file, font_family = :font_family, font_size = :font_size, font_style = :font_style WHERE id = :id';
      Q.ParamByName('id').AsInteger := AServer.Id;
    end;
    SetNullableIntegerParam(Q, 'group_id', AServer.GroupId);
    Q.ParamByName('name').AsWideString := Trim(AServer.Name);
    Q.ParamByName('host').AsWideString := Trim(AServer.Host);
    Q.ParamByName('port').AsInteger := Port;
    Q.ParamByName('username').AsWideString := Trim(AServer.Username);
    Q.ParamByName('auth_type').AsInteger := Ord(AServer.AuthType);
    Q.ParamByName('password').AsWideString := AServer.Password;
    SetNullableIntegerParam(Q, 'key_id', AServer.KeyId);
    Q.ParamByName('notes').AsWideString := AServer.Notes;
    Q.ParamByName('theme_file').AsWideString := AServer.ThemeFile;
    Q.ParamByName('font_family').AsWideString := AServer.FontFamily;
    Q.ParamByName('font_size').AsFloat := AServer.FontSize;
    Q.ParamByName('font_style').AsInteger := Ord(AServer.FontStyle);
    Q.ExecSQL;
    if AServer.Id = 0 then
      AServer.Id := LastInsertId;
    AServer.Port := Port;
  finally
    Q.Free;
  end;
end;

procedure TLocalServersRepository.SaveTerminalSettings(AServerId: Integer;
  const AThemeFile, AFontFamily: string; AFontSize: Single;
  AFontStyle: TTerminalFontStyle);
var
  Q: TFDQuery;
begin
  Q := NewQuery;
  try
    Q.SQL.Text := 'UPDATE local_servers SET theme_file = :theme_file, '
      + 'font_family = :font_family, font_size = :font_size, '
      + 'font_style = :font_style WHERE id = :id';
    Q.ParamByName('theme_file').AsWideString := AThemeFile;
    Q.ParamByName('font_family').AsWideString := AFontFamily;
    Q.ParamByName('font_size').AsFloat := AFontSize;
    Q.ParamByName('font_style').AsInteger := Ord(AFontStyle);
    Q.ParamByName('id').AsInteger := AServerId;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

end.
