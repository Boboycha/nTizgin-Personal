unit NTizgin.Formatter.CSV;

interface

// Text cells for spreadsheet export, not a lossless machine-to-machine codec.
// Prefixes that spreadsheet applications may interpret as formulas are quoted
// as text before applying standard CSV quote/newline escaping.
function CsvTextCell(const S: string): string;
function CsvTextRow(const Values: array of string): string;

implementation

uses System.SysUtils;

function CsvTextCell(const S: string): string;
var Text, Trimmed: string;
begin
  Text := S;
  Trimmed := TrimLeft(Text);
  if (Text <> '') and
    (CharInSet(Text[1], ['=', '+', '-', '@', #9, #10, #13]) or
     ((Trimmed <> '') and CharInSet(Trimmed[1], ['=', '+', '-', '@']))) then
    Text := '''' + Text;
  Result := '"' + Text.Replace('"', '""') + '"';
end;

function CsvTextRow(const Values: array of string): string;
var I: Integer;
begin
  Result := '';
  for I := Low(Values) to High(Values) do
  begin
    if I > Low(Values) then Result := Result + ',';
    Result := Result + CsvTextCell(Values[I]);
  end;
end;

end.
