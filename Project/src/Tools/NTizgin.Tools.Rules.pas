unit NTizgin.Tools.Rules;

interface

uses System.DateUtils, System.SysUtils, System.Classes, System.JSON, System.Generics.Collections;

type
  TToolRule = record
    ID, Warning: string;
    Values: TArray<string>;
    Editable, Comment, Active, InitiallyActive, Modified: Boolean;
    UntilUnix: Int64;
    Minutes: Integer;
    function Activity: string;
    function CanEdit: Boolean;
    function Summary: string;
  end;

  TToolRules = class
  private
    FOriginal: TArray<TToolRule>;
  public
    Rows: TArray<TToolRule>;
    Scope, Revision, Token, MessageText: string;
    Scopes: TArray<string>;
    procedure Load(const Response: string; FieldCount: Integer);
    function Request(const Action, Target: string): string;
    function Diff: string;
    procedure Reset;
    procedure Put(Index: Integer; const Values: TArray<string>);
    procedure SetActive(Index: Integer; Active: Boolean; Minutes: Integer);
    procedure Remove(Index: Integer);
    procedure Move(Index, Dest: Integer);
  end;

implementation

function TToolRule.Activity: string;
begin
  if Active then Exit('Активно');
  if Minutes > 0 then Exit(Format('На %d мин', [Minutes]));
  if UntilUnix > 0 then
    Exit('До ' + FormatDateTime('dd.mm hh:nn', UnixToDateTime(UntilUnix, False)));
  Result := 'Отключено';
end;

function TToolRule.CanEdit: Boolean;
begin
  Result := Editable and Active and InitiallyActive;
end;

function TToolRule.Summary: string;
begin
  Result := string.Join('  ', Values);
  if not Active then Result := '[' + Activity + '] ' + Result;
end;

function Strings(A: TJSONArray): TArray<string>;
begin
  SetLength(Result, A.Count);
  for var I := 0 to A.Count-1 do Result[I] := A.Items[I].Value;
end;

procedure TToolRules.Load(const Response: string; FieldCount: Integer);
var
  Parsed: TArray<TToolRule>;
begin
  var Root := TJSONObject.ParseJSONValue(Response);
  try
    if not (Root is TJSONObject) then raise Exception.Create('Сервер не вернул JSON.');
    var Error := Root.GetValue<string>('error', '');
    if Error <> '' then raise Exception.Create(Error);
    var Items := Root.GetValue<TJSONArray>('rows');
    var NewScope := Root.GetValue<string>('scope');
    var NewRevision := Root.GetValue<string>('revision');
    var NewScopes := Strings(Root.GetValue<TJSONArray>('scopes'));
    if (NewScope = '') or (NewRevision = '') then raise Exception.Create('Нет версии правил.');
    SetLength(Parsed, Items.Count);
    for var I := 0 to High(Parsed) do
    begin
      var Item := Items.Items[I];
      Parsed[I].ID := Item.GetValue<string>('id');
      Parsed[I].Editable := Item.GetValue<Boolean>('editable');
      Parsed[I].Active := Item.GetValue<Boolean>('active', True);
      Parsed[I].InitiallyActive := Parsed[I].Active;
      Parsed[I].UntilUnix := Item.GetValue<Int64>('until', 0);
      Parsed[I].Comment := Item.GetValue<Boolean>('comment', False);
      Parsed[I].Warning := Item.GetValue<string>('warning', '');
      Parsed[I].Values := Strings(Item.GetValue<TJSONArray>('values'));
      if Length(Parsed[I].Values) <> FieldCount then
        raise Exception.Create('Неожиданный формат правила.');
    end;
    Token := Root.GetValue<string>('token', '');
    MessageText := Root.GetValue<string>('message', '');
    Scope := NewScope;
    Revision := NewRevision;
    Scopes := NewScopes;
    FOriginal := Parsed;
    Reset;
  finally
    Root.Free;
  end;
end;

function TToolRules.Request(const Action, Target: string): string;
begin
  var Root := TJSONObject.Create;
  try
    Root.AddPair('action', Action);
    Root.AddPair('scope', Target);
    if Action <> 'load' then Root.AddPair('revision', Revision);
    if Token <> '' then Root.AddPair('token', Token);
    if (Action = 'apply') or (Action = 'preview') then
    begin
      var Items := TJSONArray.Create;
      Root.AddPair('rows', Items);
      for var Row in Rows do
      begin
        var Values := TJSONArray.Create;
        var Item := TJSONObject.Create;
        Items.AddElement(Item);
        Item.AddPair('id', Row.ID).AddPair('values', Values);
        if not Row.Active or not Row.InitiallyActive then
        begin
          Item.AddPair('active', TJSONBool.Create(Row.Active));
          Item.AddPair('minutes', TJSONNumber.Create(Row.Minutes));
        end;
        for var S in Row.Values do Values.Add(S);
      end;
    end;
    Result := Root.ToJSON;
  finally
    Root.Free;
  end;
end;

function TToolRules.Diff: string;
begin
  var Original := TDictionary<string,Integer>.Create;
  var Current := TDictionary<string,Integer>.Create;
  var Text := TStringBuilder.Create;
  try
    for var I := 0 to High(FOriginal) do Original.Add(FOriginal[I].ID, I);
    for var I := 0 to High(Rows) do Current.Add(Rows[I].ID, I);
    // Compare the order of surviving rows only. Insertions and deletions
    // should not make every subsequent rule appear to have moved.
    var Cursor := 0;
    for var I := 0 to High(Rows) do
    begin
      var Row := Rows[I];
      var Old: Integer;
      if not Original.TryGetValue(Row.ID, Old) then
      begin
        Text.AppendLine(Format('+ %d   %s', [I+1, Row.Summary]));
        Continue;
      end;
      while (Cursor < Length(FOriginal)) and not Current.ContainsKey(FOriginal[Cursor].ID) do
        Inc(Cursor);
      if (Cursor <> Old) and Row.Editable then
        Text.AppendLine(Format('↕ %d → %d   %s', [Old+1, I+1, Row.Summary]));
      Inc(Cursor);
      if Row.Summary <> FOriginal[Old].Summary then
      begin
        Text.AppendLine(Format('− %d   %s', [Old+1, FOriginal[Old].Summary]));
        Text.AppendLine(Format('+ %d   %s', [I+1, Row.Summary]));
      end;
    end;
    for var I := 0 to High(FOriginal) do
      if not Current.ContainsKey(FOriginal[I].ID) then
        Text.AppendLine(Format('− %d   %s', [I+1, FOriginal[I].Summary]));
    Result := Text.ToString;
  finally
    Text.Free;
    Current.Free;
    Original.Free;
  end;
end;

procedure TToolRules.Reset;
begin
  Rows := Copy(FOriginal);
end;

procedure TToolRules.Put(Index: Integer; const Values: TArray<string>);
begin
  if Index < 0 then
  begin
    Index := Length(Rows);
    SetLength(Rows, Index+1);
    Rows[Index].ID := 'new-' + TGUID.NewGuid.ToString.Substring(1,36);
    Rows[Index].Editable := True;
    Rows[Index].Active := True;
    Rows[Index].InitiallyActive := True;
  end;
  if not Rows[Index].CanEdit then raise Exception.Create('Строка защищена.');
  Rows[Index].Modified := True;
  Rows[Index].Values := Copy(Values);
  Rows[Index].Warning := '';
end;

procedure TToolRules.SetActive(Index: Integer; Active: Boolean; Minutes: Integer);
begin
  if not Rows[Index].Editable or Rows[Index].Modified or not (Minutes in [0,5,30,60]) then
    raise Exception.Create('Недопустимое изменение активности.');
  Rows[Index].Active := Active;
  if Active or not Rows[Index].InitiallyActive then Minutes := 0;
  Rows[Index].Minutes := Minutes;
end;

procedure TToolRules.Remove(Index: Integer);
begin
  if Rows[Index].CanEdit then Delete(Rows, Index, 1);
end;

procedure TToolRules.Move(Index, Dest: Integer);
begin
  var Row := Rows[Index];
  if not Row.CanEdit then Exit;
  Delete(Rows, Index, 1);
  Insert(Row, Rows, Dest);
end;

end.
