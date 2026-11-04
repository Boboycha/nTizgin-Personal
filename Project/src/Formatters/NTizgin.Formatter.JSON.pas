unit NTizgin.Formatter.JSON;

(* Форматтер JSON: разбор штатным System.JSON и переиздание
   с отступами. Битый JSON не изменяется — возвращается ошибка. *)

interface

(* Регистрация вызывается явно из NTizgin.Formatter.Registry.pas - см.
   комментарий в NTizgin.Formatter.SQL.pas (риск отбрасывания юнита
   smart-linker'ом). *)
procedure RegisterJsonFormatter;

implementation

uses
  System.SysUtils, System.JSON, NTizgin.Formatter.Registry;

function FormatJson(const AText: string;
  out AFormatted, AError: string): Boolean;
var
  Value: TJSONValue;
begin
  Result := False;
  Value := TJSONValue.ParseJSONValue(AText);
  if Value = nil then
  begin
    AError := 'Некорректный JSON: текст не разбирается.';
    Exit;
  end;
  try
    AFormatted := Value.Format(2).Replace(#13#10, #10).Replace(#13, #10);
    Result := True;
  finally
    Value.Free;
  end;
end;

procedure RegisterJsonFormatter;
begin
  RegisterFormatter(['json'], FormatJson);
end;

end.
