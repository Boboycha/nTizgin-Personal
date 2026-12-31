unit NTizgin.Servers.Search;

interface

uses
  NTizgin.Servers.Model;

function TryParseSearchIP(const AValue: string; out ASearch: string;
  out APort: Integer): Boolean;
function TryNormalizePastedIPSearch(const AValue: string; out ASearch: string;
  out APort: Integer): Boolean;
function MatchesSearchIP(const Server: TLocalServer; const Host: string; Port: Integer): Boolean;
function ServerHostMatchesExactIP(const AServer: TLocalServer;
  const AExactIP: string): Boolean;

type
  TLocalSelection = (lsAll, lsFavorites, lsRecent);

function FilterLocalServers(const Servers: TLocalServerArray;
  const Query, ExactIP: string; Selection: TLocalSelection;
  const Ids: TArray<Integer>; Descending: Boolean): TLocalServerArray;

implementation

uses
  System.SysUtils, System.StrUtils, System.Generics.Collections, System.Generics.Defaults;

function TryParseSearchIP(const AValue: string; out ASearch: string;
  out APort: Integer): Boolean;
var
  Value, HostPart, PortPart: string;
  Parts: TArray<string>;
  I, N, ColonPos: Integer;
  Ch: Char;
begin
  Result := False;
  ASearch := '';
  APort := 0;
  Value := Trim(AValue);
  if Value = '' then
    Exit;

  ColonPos := Pos(':', Value);
  if ColonPos > 0 then
  begin
    HostPart := Copy(Value, 1, ColonPos - 1);
    PortPart := Copy(Value, ColonPos + 1, MaxInt);
    if (HostPart = '') or (PortPart = '') or (Pos(':', PortPart) > 0) or
      not TryStrToInt(PortPart, APort) or (APort < 1) or (APort > 65535) then
      Exit;
  end
  else
    HostPart := Value;

  if HostPart.StartsWith('.') or HostPart.EndsWith('.') then
    Exit;
  for Ch in HostPart do
    if not CharInSet(Ch, ['0'..'9', '.']) then
      Exit;

  Parts := HostPart.Split(['.']);
  if not (Length(Parts) in [3, 4]) then
    Exit;
  for I := 0 to High(Parts) do
  begin
    if (Parts[I] = '') or not TryStrToInt(Parts[I], N) or
      (N < 0) or (N > 255) then
      Exit;
  end;

  ASearch := HostPart;
  Result := True;
end;

function TryNormalizePastedIPSearch(const AValue: string; out ASearch: string;
  out APort: Integer): Boolean;
begin
  Result := TryParseSearchIP(AValue, ASearch, APort);
  if Result and (APort > 0) then
    ASearch := ASearch + ':' + APort.ToString;
end;

function MatchesSearchIP(const Server: TLocalServer; const Host: string; Port: Integer): Boolean;
begin
  Result := SameText(Trim(Server.Host), Host) and ((Port = 0) or (Server.Port = Port));
end;

function ServerHostMatchesExactIP(const AServer: TLocalServer;
  const AExactIP: string): Boolean;
var
  Host: string;
  Port: Integer;
begin
  if AExactIP = '' then
    Exit(False);
  if not TryParseSearchIP(AExactIP, Host, Port) then
    Exit(False);
  Result := MatchesSearchIP(AServer, Host, Port);
end;

function FilterLocalServers(const Servers: TLocalServerArray;
  const Query, ExactIP: string; Selection: TLocalSelection;
  const Ids: TArray<Integer>; Descending: Boolean): TLocalServerArray;
var
  Rank: TDictionary<Integer, Integer>;
  Items: TList<TLocalServer>;
  Filter, Host: string;
  Port: Integer;
  ValidIP: Boolean;

  function Matches(const Server: TLocalServer): Boolean;
  begin
    if (Rank <> nil) and not Rank.ContainsKey(Server.Id) then Exit(False);
    if Filter = '' then Exit(True);
    if ExactIP <> '' then Exit(ValidIP and MatchesSearchIP(Server, Host, Port));
    Result := ContainsText(Server.DisplayName, Filter) or
      ContainsText(Server.Host, Filter) or ContainsText(Server.Username, Filter) or
      ContainsText(Server.Notes, Filter);
  end;

begin
  Filter := Trim(Query);
  ValidIP := (ExactIP <> '') and TryParseSearchIP(ExactIP, Host, Port);
  Rank := nil;
  Items := TList<TLocalServer>.Create;
  try
    if Selection <> lsAll then
    begin
      Rank := TDictionary<Integer, Integer>.Create;
      for var I := 0 to High(Ids) do Rank.AddOrSetValue(Ids[I], I);
    end;
    for var I := 0 to High(Servers) do
      if Matches(Servers[I]) then Items.Add(Servers[I]);
    Items.Sort(TComparer<TLocalServer>.Construct(
      function(const Left, Right: TLocalServer): Integer
      begin
        if Selection = lsRecent then Exit(Rank[Left.Id] - Rank[Right.Id]);
        Result := CompareText(Left.DisplayName, Right.DisplayName);
        if Descending then Result := -Result;
      end));
    Result := Items.ToArray;
  finally
    Items.Free;
    Rank.Free;
  end;
end;

end.
