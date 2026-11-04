unit NTizgin.Formatter.Ini;

(* Форматтер INI/conf-файлов. Только безопасные операции:
   - убираются пробелы в конце строк и отступы у секций/ключей;
   - `key=value` нормализуется к `key = value` (по первому «=»,
     значение не изменяется);
   - перед секцией — ровно одна пустая строка, подряд идущие
     пустые строки схлопываются;
   - комментарии (; и #) и строки без «=» не изменяются.
   Порядок строк, регистр и значения остаются как были. *)

interface

(* Регистрация вызывается явно из NTizgin.Formatter.Registry.pas - см.
   комментарий в NTizgin.Formatter.SQL.pas (риск отбрасывания юнита
   smart-linker'ом). *)
procedure RegisterIniFormatter;

implementation

uses
  System.SysUtils, System.Classes, NTizgin.Formatter.Registry;

function FormatIni(const AText: string;
  out AFormatted, AError: string): Boolean;
var
  Lines: TStringList;
  Builder: TStringBuilder;
  I, EqPos: Integer;
  Line, Key, Value: string;
  PrevBlank, AnyOutput: Boolean;

  procedure Append(const S: string);
  begin
    if AnyOutput then
      Builder.Append(#10);
    Builder.Append(S);
    AnyOutput := True;
    PrevBlank := S = '';
  end;

begin
  Lines := TStringList.Create;
  Builder := TStringBuilder.Create;
  try
    Lines.Text := AText;
    AnyOutput := False;
    PrevBlank := False;
    for I := 0 to Lines.Count - 1 do
    begin
      Line := TrimRight(Lines[I]);
      if Trim(Line) = '' then
      begin
        if AnyOutput and not PrevBlank then
          Append('');
        Continue;
      end;
      Line := Trim(Line);
      if Line.StartsWith(';') or Line.StartsWith('#') then
        Append(Line)
      else if Line.StartsWith('[') then
      begin
        if AnyOutput and not PrevBlank then
          Append('');
        Append(Line);
      end
      else
      begin
        EqPos := Pos('=', Line);
        if EqPos > 1 then
        begin
          Key := TrimRight(Copy(Line, 1, EqPos - 1));
          Value := TrimLeft(Copy(Line, EqPos + 1, MaxInt));
          Append(Key + ' = ' + Value);
        end
        else
          Append(Line);
      end;
    end;
    AFormatted := Builder.ToString;
    Result := True;
  finally
    Builder.Free;
    Lines.Free;
  end;
end;

procedure RegisterIniFormatter;
begin
  RegisterFormatter(['ini', 'conf', 'cfg'], FormatIni);
end;

end.
