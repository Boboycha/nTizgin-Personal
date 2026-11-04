unit NTizgin.Formatter.Registry;

(* Реестр форматтеров текста по language id.
   Каждый форматтер живёт в своём юните NTizgin.Formatter.* и предоставляет
   публичную процедуру RegisterXxxFormatter, которую этот юнит вызывает
   явно из своей initialization (а не полагается на initialization самих
   языковых юнитов - те нигде не референсятся напрямую, только через
   строковый language id, и cross-platform smart-linker, в частности на
   Linux, может посчитать их неиспользуемыми и выбросить из сборки).
   Потребители (кнопка «Формат» и т.п.) работают только с этим юнитом
   и о конкретных языках не знают.

   Правило для новых форматтеров: регистрируем только те форматы,
   для которых гарантируется неизменность смысла текста. Языки со
   значимыми пробелами (YAML, Python) сюда не добавляются. Новый
   форматтер: добавить его RegisterXxxFormatter в uses и initialization
   ниже. *)

interface

type
  TNTizginFormatFunc = function(const AText: string;
    out AFormatted, AError: string): Boolean;

procedure RegisterFormatter(const ALanguageIds: array of string;
  AFunc: TNTizginFormatFunc);
function HasFormatter(const ALanguageId: string): Boolean;

(* Единая точка вызова: находит форматтер по языку и применяет его.
   False + AError — если форматтера нет, текст пуст или не разобрался *)
function FormatText(const AText, ALanguageId: string;
  out AFormatted, AError: string): Boolean;

implementation

uses
  System.SysUtils, System.Generics.Collections,
  NTizgin.Formatter.SQL, NTizgin.Formatter.JSON, NTizgin.Formatter.Ini;

var
  Formatters: TDictionary<string, TNTizginFormatFunc>;

function Map: TDictionary<string, TNTizginFormatFunc>;
begin
  if Formatters = nil then
    Formatters := TDictionary<string, TNTizginFormatFunc>.Create;
  Result := Formatters;
end;

procedure RegisterFormatter(const ALanguageIds: array of string;
  AFunc: TNTizginFormatFunc);
var
  Id: string;
begin
  for Id in ALanguageIds do
    Map.AddOrSetValue(LowerCase(Trim(Id)), AFunc);
end;

function HasFormatter(const ALanguageId: string): Boolean;
begin
  Result := (Formatters <> nil) and
    Formatters.ContainsKey(LowerCase(Trim(ALanguageId)));
end;

function FormatText(const AText, ALanguageId: string;
  out AFormatted, AError: string): Boolean;
var
  Func: TNTizginFormatFunc;
begin
  AFormatted := '';
  AError := '';
  if Trim(AText) = '' then
  begin
    AError := 'Нет текста для форматирования.';
    Exit(False);
  end;
  if (Formatters = nil) or
    not Formatters.TryGetValue(LowerCase(Trim(ALanguageId)), Func) then
  begin
    AError := Format('Форматирование для «%s» не поддерживается.',
      [ALanguageId]);
    Exit(False);
  end;
  Result := Func(AText, AFormatted, AError);
end;

initialization
  RegisterSqlFormatter;
  RegisterJsonFormatter;
  RegisterIniFormatter;

finalization
  FreeAndNil(Formatters);

end.
