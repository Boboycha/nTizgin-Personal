unit NTizgin.UserNavigation.Repository;

interface

uses
  System.SysUtils,
  NTizgin.Database.Local;

type
  TNTizginUserNavigationRepository = class
  private
    FDatabase: TNTizginLocalDatabase;
  public
    constructor Create(ADatabase: TNTizginLocalDatabase);
    procedure AddSearch(const AContext, AQuery: string);
    function LoadSearchHistory(const AContext: string;
      AMaxCount: Integer = 20): TArray<string>;
    procedure RecordServerOpened(const ASource: string; AServerId: Integer);
    function ToggleFavorite(const ASource: string; AServerId: Integer): Boolean;
    function IsFavorite(const ASource: string; AServerId: Integer): Boolean;
    function LoadFavoriteIds(const ASource: string): TArray<Integer>;
    function LoadRecentIds(const ASource: string;
      AMaxCount: Integer = 20): TArray<Integer>;
  end;

implementation

uses
  System.Generics.Collections,
  FireDAC.Comp.Client,
  FireDAC.Stan.Param;

constructor TNTizginUserNavigationRepository.Create(
  ADatabase: TNTizginLocalDatabase);
begin
  inherited Create;
  if ADatabase = nil then
    raise EArgumentNilException.Create('ADatabase');
  FDatabase := ADatabase;
end;

procedure TNTizginUserNavigationRepository.AddSearch(const AContext,
  AQuery: string);
var
  Query: TFDQuery;
  Text, Normalized: string;
begin
  Text := Trim(AQuery);
  if Text = '' then Exit;
  Normalized := LowerCase(Text);
  Query := TFDQuery.Create(nil);
  try
    Query.Connection := FDatabase.Connection;
    Query.SQL.Text :=
      'INSERT INTO search_history(context, query, normalized_query, used_at) ' +
      'VALUES (:context, :query, :normalized, julianday(''now'')) ' +
      'ON CONFLICT(context, normalized_query) DO UPDATE SET ' +
      'query = excluded.query, used_at = excluded.used_at';
    Query.ParamByName('context').AsString := AContext;
    Query.ParamByName('query').AsString := Text;
    Query.ParamByName('normalized').AsString := Normalized;
    Query.ExecSQL;
    Query.SQL.Text :=
      'DELETE FROM search_history WHERE context = :context AND rowid NOT IN (' +
      'SELECT rowid FROM search_history WHERE context = :context ' +
      'ORDER BY used_at DESC LIMIT 20)';
    Query.ParamByName('context').AsString := AContext;
    Query.ExecSQL;
  finally
    Query.Free;
  end;
end;

function TNTizginUserNavigationRepository.LoadSearchHistory(
  const AContext: string; AMaxCount: Integer): TArray<string>;
var
  Query: TFDQuery;
  Items: TList<string>;
begin
  Items := TList<string>.Create;
  Query := TFDQuery.Create(nil);
  try
    Query.Connection := FDatabase.Connection;
    Query.SQL.Text := 'SELECT query FROM search_history WHERE context = :context ' +
      'ORDER BY used_at DESC LIMIT :limit';
    Query.ParamByName('context').AsString := AContext;
    Query.ParamByName('limit').AsInteger := AMaxCount;
    Query.Open;
    while not Query.Eof do
    begin
      Items.Add(Query.Fields[0].AsString);
      Query.Next;
    end;
    Result := Items.ToArray;
  finally
    Query.Free;
    Items.Free;
  end;
end;

procedure TNTizginUserNavigationRepository.RecordServerOpened(
  const ASource: string; AServerId: Integer);
var
  Query: TFDQuery;
begin
  Query := TFDQuery.Create(nil);
  try
    Query.Connection := FDatabase.Connection;
    Query.SQL.Text :=
      'INSERT INTO server_navigation_state(source, server_id, last_opened, open_count) ' +
      'VALUES (:source, :server_id, julianday(''now''), 1) ' +
      'ON CONFLICT(source, server_id) DO UPDATE SET ' +
      'last_opened = excluded.last_opened, open_count = open_count + 1';
    Query.ParamByName('source').AsString := ASource;
    Query.ParamByName('server_id').AsInteger := AServerId;
    Query.ExecSQL;
  finally
    Query.Free;
  end;
end;

function TNTizginUserNavigationRepository.ToggleFavorite(const ASource: string;
  AServerId: Integer): Boolean;
var
  Query: TFDQuery;
begin
  Result := not IsFavorite(ASource, AServerId);
  Query := TFDQuery.Create(nil);
  try
    Query.Connection := FDatabase.Connection;
    Query.SQL.Text :=
      'INSERT INTO server_navigation_state(source, server_id, favorite, favorited_at) ' +
      'VALUES (:source, :server_id, :favorite, CASE WHEN :favorite = 1 ' +
      'THEN julianday(''now'') ELSE NULL END) ' +
      'ON CONFLICT(source, server_id) DO UPDATE SET favorite = excluded.favorite, ' +
      'favorited_at = excluded.favorited_at';
    Query.ParamByName('source').AsString := ASource;
    Query.ParamByName('server_id').AsInteger := AServerId;
    Query.ParamByName('favorite').AsInteger := Ord(Result);
    Query.ExecSQL;
  finally
    Query.Free;
  end;
end;

function TNTizginUserNavigationRepository.IsFavorite(const ASource: string;
  AServerId: Integer): Boolean;
var
  Query: TFDQuery;
begin
  Query := TFDQuery.Create(nil);
  try
    Query.Connection := FDatabase.Connection;
    Query.SQL.Text := 'SELECT favorite FROM server_navigation_state ' +
      'WHERE source = :source AND server_id = :server_id';
    Query.ParamByName('source').AsString := ASource;
    Query.ParamByName('server_id').AsInteger := AServerId;
    Query.Open;
    Result := not Query.Eof and (Query.Fields[0].AsInteger <> 0);
  finally
    Query.Free;
  end;
end;

function TNTizginUserNavigationRepository.LoadFavoriteIds(
  const ASource: string): TArray<Integer>;
var
  Query: TFDQuery;
  Items: TList<Integer>;
begin
  Items := TList<Integer>.Create;
  Query := TFDQuery.Create(nil);
  try
    Query.Connection := FDatabase.Connection;
    Query.SQL.Text := 'SELECT server_id FROM server_navigation_state ' +
      'WHERE source = :source AND favorite = 1 ORDER BY favorited_at DESC';
    Query.ParamByName('source').AsString := ASource;
    Query.Open;
    while not Query.Eof do
    begin
      Items.Add(Query.Fields[0].AsInteger);
      Query.Next;
    end;
    Result := Items.ToArray;
  finally
    Query.Free;
    Items.Free;
  end;
end;

function TNTizginUserNavigationRepository.LoadRecentIds(const ASource: string;
  AMaxCount: Integer): TArray<Integer>;
var
  Query: TFDQuery;
  Items: TList<Integer>;
begin
  Items := TList<Integer>.Create;
  Query := TFDQuery.Create(nil);
  try
    Query.Connection := FDatabase.Connection;
    Query.SQL.Text := 'SELECT server_id FROM server_navigation_state ' +
      'WHERE source = :source AND last_opened IS NOT NULL ' +
      'ORDER BY last_opened DESC LIMIT :limit';
    Query.ParamByName('source').AsString := ASource;
    Query.ParamByName('limit').AsInteger := AMaxCount;
    Query.Open;
    while not Query.Eof do
    begin
      Items.Add(Query.Fields[0].AsInteger);
      Query.Next;
    end;
    Result := Items.ToArray;
  finally
    Query.Free;
    Items.Free;
  end;
end;

end.
