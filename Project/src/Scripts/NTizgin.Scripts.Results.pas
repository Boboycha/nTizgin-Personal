unit NTizgin.Scripts.Results;

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections,
  UniList.Columns, NTizgin.Scripts.Model, NTizgin.Scripts.RunModel;

type
  TReportMode = (rmText, rmJson, rmJsonLines);
  TReportFormat = (rfText, rfNumber, rfPercent, rfGiB, rfMiB);
  TReportColumn = record
    Path, Caption: string;
    Width: Integer;
    Visible: Boolean;
    Highlight: TUniHighlight;
    Kind: TReportFormat;
  end;

  TReportLayout = record
    Mode: TReportMode;
    ArrayPath, ColorRulesJSON: string;
    Columns: TArray<TReportColumn>;
    procedure Add(const Path, Caption: string; Visible: Boolean; Kind: TReportFormat);
    procedure Defaults;
    procedure Validate;
    function Encode: string;
    class function Decode(const S: string): TReportLayout; static;
  end;

  TReportRow = class(TDictionary<string,string>);
  TScriptReport = class
  private
    FDiscover, FSample: Boolean;
    FFields: TDictionary<string,Boolean>;
    procedure Flatten(Row: TReportRow; Obj: TJSONObject; const Prefix: string; Depth: Integer);
    procedure Parse(const S: string; const Target: TScriptTargetSnapshot;
      const Context: TNTizginScriptRunContext);
  public
    Layout: TReportLayout;
    Rows: TObjectList<TReportRow>;
    Issues: TStringList;
    constructor Create(const Schema: TReportLayout; Discover: Boolean);
    destructor Destroy; override;
    procedure Append(const Target: TScriptTargetSnapshot);
    procedure Sample(const S: string);
  end;

function ReportNumber(const S: string; Kind: TReportFormat; out N: Double): Boolean;

implementation

uses System.Math, NTizgin.Scripts.RunRepository;

function ReportNumber(const S: string; Kind: TReportFormat; out N: Double): Boolean;
begin
  Result := TryStrToFloat(S, N, TFormatSettings.Invariant) and not IsNan(N) and not IsInfinite(N);
  if not Result then Exit;
  case Kind of
    rfGiB: N := N / 1073741824;
    rfMiB: N := N / 1048576;
  end;
end;

procedure TReportLayout.Add(const Path, Caption: string; Visible: Boolean; Kind: TReportFormat);
var C: TReportColumn;
begin
  for C in Columns do if C.Path = Path then Exit;
  if Length(Columns) >= 128 then raise Exception.Create('Более 128 полей. Уточните источник строк.');
  C := Default(TReportColumn);
  C.Path := Path;
  C.Caption := Caption;
  C.Width := 150;
  C.Visible := Visible;
  C.Kind := Kind;
  Columns := Columns + [C];
end;

procedure TReportLayout.Defaults;
begin
  Add('@server', 'Сервер', True, rfText);
  Add('@host', 'Адрес', True, rfText);
  Add('@status', 'Статус', False, rfText);
  Add('@started', 'Начало', False, rfText);
  Add('@duration', 'Длительность, с', False, rfNumber);
  Add('@exit', 'Код выхода', False, rfNumber);
end;

procedure TReportLayout.Validate;
var
  C: TReportColumn;
  Any: Boolean;
begin
  if Mode = rmText then Exit;
  Any := False;
  for C in Columns do
  begin
    if (C.Path = '') or (Trim(C.Caption) = '') or (C.Width < 50) or (C.Width > 800) then
      raise Exception.Create('Задайте заголовок и ширину от 50 до 800.');
    if C.Visible then Any := True;
    C.Highlight.Validate(C.Caption);
  end;
  if not Any then raise Exception.Create('Выберите хотя бы одну колонку.');
end;

function TReportLayout.Encode: string;
var Obj, Field: TJSONObject; Arr: TJSONArray; C: TReportColumn;
begin
  if Mode = rmText then Exit('');
  Validate;
  Obj := TJSONObject.Create;
  try
    Obj.AddPair('version', TJSONNumber.Create(1));
    Obj.AddPair('mode', TJSONNumber.Create(Ord(Mode)));
    Obj.AddPair('array', ArrayPath);
    if ColorRulesJSON <> '' then
    begin
      var Rules := TJSONObject.ParseJSONValue(ColorRulesJSON);
      if not (Rules is TJSONArray) then
      begin
        Rules.Free;
        raise EConvertError.Create('Неверный формат цветовых правил.');
      end;
      Obj.AddPair('colorRules',Rules);
    end;
    Arr := TJSONArray.Create;
    Obj.AddPair('columns', Arr);
    for C in Columns do
    begin
      Field := TJSONObject.Create;
      Arr.AddElement(Field);
      Field.AddPair('path', C.Path);
      Field.AddPair('caption', C.Caption);
      Field.AddPair('format', TJSONNumber.Create(Ord(C.Kind)));
      Field.AddPair('width', TJSONNumber.Create(C.Width));
      Field.AddPair('visible', TJSONBool.Create(C.Visible));
      C.Highlight.WriteTo(Field);
    end;
    Result := Obj.ToJSON;
  finally Obj.Free; end;
end;

class function TReportLayout.Decode(const S: string): TReportLayout;
var Value, Field: TJSONValue; Obj: TJSONObject; C: TReportColumn; N: Integer;
begin
  Result := Default(TReportLayout);
  if S = '' then Exit;
  Value := TJSONObject.ParseJSONValue(S);
  try
    Obj := Value as TJSONObject;
    if (Obj = nil) or (Obj.GetValue<Integer>('version',0) <> 1) then
      raise Exception.Create('Неизвестный формат отчёта.');
    N := Obj.GetValue<Integer>('mode');
    if not (N in [1,2]) then raise Exception.Create('Неизвестный режим отчёта.');
    Result.Mode := TReportMode(N);
    Result.ArrayPath := Obj.GetValue<string>('array','');
    if Obj.GetValue('colorRules') <> nil then
      Result.ColorRulesJSON := Obj.GetValue<TJSONArray>('colorRules').ToJSON;
    for Field in Obj.GetValue<TJSONArray>('columns') do
    begin
      C.Path := Field.GetValue<string>('path');
      C.Caption := Field.GetValue<string>('caption');
      C.Width := Field.GetValue<Integer>('width');
      C.Visible := Field.GetValue<Boolean>('visible');
      C.Highlight := TUniHighlight.ReadFrom(Field);
      N := Field.GetValue<Integer>('format');
      if (N < 0) or (N > Ord(High(TReportFormat))) then raise Exception.Create('Неизвестный формат поля.');
      C.Kind := TReportFormat(N);
      Result.Columns := Result.Columns + [C];
    end;
    Result.Validate;
  finally Value.Free; end;
end;

constructor TScriptReport.Create(const Schema: TReportLayout; Discover: Boolean);
begin
  inherited Create;
  Layout := Schema;
  FDiscover := Discover;
  FFields := TDictionary<string,Boolean>.Create;
  if Discover then Layout.Defaults
  else
    for var Column in Schema.Columns do
      if Column.Visible and not Column.Path.StartsWith('@') then
        FFields.AddOrSetValue(Column.Path,True);
  Rows := TObjectList<TReportRow>.Create(True);
  Issues := TStringList.Create;
end;

destructor TScriptReport.Destroy;
begin
  FFields.Free;
  Rows.Free;
  Issues.Free;
  inherited;
end;

procedure TScriptReport.Flatten(Row: TReportRow; Obj: TJSONObject; const Prefix: string; Depth: Integer);
var Pair: TJSONPair; Key, S: string; Kind: TReportFormat;
begin
  if Depth > 24 then raise Exception.Create('Слишком много уровней JSON.');
  for Pair in Obj do
  begin
    Key := Prefix + '/' + Pair.JsonString.Value.Replace('~','~0').Replace('/','~1');
    if Pair.JsonValue is TJSONObject then
      Flatten(Row, TJSONObject(Pair.JsonValue), Key, Depth+1)
    else if not (Pair.JsonValue is TJSONArray) then
    begin
      if not FDiscover and not FFields.ContainsKey(Key) then Continue;
      if Pair.JsonValue is TJSONNull then S := '' else S := Pair.JsonValue.Value;
      Row.AddOrSetValue(Key, S);
      if FDiscover then
      begin
        Kind := rfText;
        if Pair.JsonValue is TJSONNumber then Kind := rfNumber;
        Layout.Add(Key, Pair.JsonString.Value, True, Kind);
      end;
    end;
  end;
end;

procedure TScriptReport.Parse(const S: string; const Target: TScriptTargetSnapshot;
  const Context: TNTizginScriptRunContext);
var Root, Source, Element: TJSONValue; Path, Segment: string;
  procedure AddRow(Value: TJSONValue);
  var R: TReportRow; K: string;
  begin
    if not (Value is TJSONObject) then raise Exception.Create('Строка должна быть объектом JSON.');
    if FSample and (Rows.Count >= 100) then Exit;
    if Rows.Count >= 50000 then raise Exception.Create('Достигнут предел в 50 000 строк.');
    R := TReportRow.Create;
    try
      R.Add('@server', Target.ServerName);
      R.Add('@host', Target.Host);
      R.Add('@status', 'Успешно');
      if Target.HasExitCode then R.Add('@exit',Target.ExitCode.ToString);
      if Target.StartedAt > 0 then
      begin
        R.Add('@started',FormatDateTime('yyyy-mm-dd hh:nn:ss',Target.StartedAt));
        if Target.FinishedAt >= Target.StartedAt then
          R.Add('@duration',FloatToStr((Target.FinishedAt-Target.StartedAt)*86400,TFormatSettings.Invariant));
      end;
      if (Source <> Root) and (Root is TJSONObject) then Flatten(R,TJSONObject(Root),'$',0);
      Flatten(R,TJSONObject(Value),'',0);
      for K in R.Keys.ToArray do R[K] := MaskScriptSecrets(R[K],Context);
      Rows.Add(R);
      R := nil;
    finally R.Free; end;
  end;
begin
  Root := TJSONObject.ParseJSONValue(S);
  try
    if Root = nil then raise Exception.Create('Некорректный JSON.');
    Source := Root;
    Path := Layout.ArrayPath.Trim;
    if Path.EndsWith('[]') then Delete(Path,Length(Path)-1,2);
    if Path.StartsWith('/') then Delete(Path,1,1) else Path := Path.Replace('.','/');
    if Path <> '' then
    begin
      for Segment in Path.Split(['/']) do
      begin
        if not (Source is TJSONObject) then raise Exception.Create('Не найден путь к массиву.');
        Source := TJSONObject(Source).GetValue(Segment.Replace('~1','/').Replace('~0','~'));
      end;
      if not (Source is TJSONArray) then raise Exception.Create('По указанному пути нет массива.');
    end;
    if Source is TJSONArray then
    begin
      if TJSONArray(Source).Count = 0 then raise Exception.Create('Пустой массив.');
      for Element in TJSONArray(Source) do AddRow(Element);
    end
    else AddRow(Source);
  finally Root.Free; end;
end;

procedure TScriptReport.Append(const Target: TScriptTargetSnapshot);
var Context: TNTizginScriptRunContext; Before, LineNo: Integer; Line, Msg: string;
begin
  Before := Rows.Count;
  LineNo := 0;
  try
    if Target.FinalOutcome <> sroSuccess then
    begin
      Msg := ScriptRunOutcomeToDb(Target.FinalOutcome);
      if Msg = '' then Msg := ScriptTargetTaskStateToDb(Target.TaskState);
      Issues.Add(Target.ServerName + ' · ' + Msg);
      Exit;
    end;
    if Target.ResolvedVariablesJson <> '' then
      Context.Values := ReadTargetVariables(Target.ResolvedVariablesJson);
    if Trim(Target.Output) = '' then raise Exception.Create('Нет данных.');
    if Layout.Mode = rmJsonLines then
    begin
      for Line in Target.Output.Split([#10]) do
      begin
        Inc(LineNo);
        if Trim(Line) <> '' then Parse(Trim(Line),Target,Context);
      end;
    end
    else Parse(Trim(Target.Output),Target,Context);
    if FFields.Count > 0 then
    begin
      for var I := Before to Rows.Count-1 do
        for var Key in Rows[I].Keys do
          if FFields.ContainsKey(Key) then Exit;
      LineNo := 0;
      raise Exception.Create('Ни одно из выбранных полей не найдено.');
    end;
  except
    on E: Exception do
    begin
      while Rows.Count > Before do Rows.Delete(Rows.Count-1);
      Msg := Target.ServerName;
      if LineNo > 0 then Msg := Msg + ', строка ' + LineNo.ToString;
      Issues.Add(Msg + ' · ' + MaskScriptSecrets(E.Message, Context));
    end;
  end;
end;

procedure TScriptReport.Sample(const S: string);
var Target: TScriptTargetSnapshot;
begin
  Target := Default(TScriptTargetSnapshot);
  Target.ServerName := 'Пример';
  Target.Host := '192.0.2.1';
  Target.FinalOutcome := sroSuccess;
  Target.Output := S;
  FSample := True;
  try Append(Target); finally FSample := False; end;
end;

end.
