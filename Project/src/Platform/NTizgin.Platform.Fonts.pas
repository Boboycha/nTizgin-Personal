unit NTizgin.Platform.Fonts;

interface

uses
  System.Classes;

procedure GetMonospaceFontFamilies(const AList: TStrings);
function ResolveMonospaceFontFamily(const APreferred: string): string;

implementation

uses
  System.SysUtils,
{$IF DEFINED(MSWINDOWS)}
  NTizgin.Platform.Fonts.Windows;
{$ELSEIF DEFINED(LINUX)}
  NTizgin.Platform.Fonts.Linux;
{$ELSEIF DEFINED(MACOS)}
  NTizgin.Platform.Fonts.Mac;
{$ENDIF}

procedure GetMonospaceFontFamilies(const AList: TStrings);
var
  Families: TStringList;
begin
  if AList = nil then
    Exit;

  Families := TStringList.Create;
  try
    Families.Sorted := True;
    Families.Duplicates := dupIgnore;
{$IF DEFINED(MSWINDOWS)}
    GetWindowsMonospaceFontFamilies(Families);
{$ELSEIF DEFINED(LINUX)}
    GetLinuxMonospaceFontFamilies(Families);
{$ELSEIF DEFINED(MACOS)}
    GetMacMonospaceFontFamilies(Families);
{$ENDIF}
    AList.Assign(Families);
  finally
    Families.Free;
  end;
end;

function ResolveMonospaceFontFamily(const APreferred: string): string;
var
  Families: TStringList;
  Candidate: string;
  Index: Integer;
begin
  Result := '';
  Families := TStringList.Create;
  try
    Families.CaseSensitive := False;
    GetMonospaceFontFamilies(Families);

    Candidate := Trim(APreferred);
    Index := Families.IndexOf(Candidate);
    if Index >= 0 then
      Exit(Families[Index]);

{$IF DEFINED(LINUX)}
    Candidate := GetLinuxDefaultMonospaceFontFamily;
    Index := Families.IndexOf(Candidate);
    if Index >= 0 then
      Exit(Families[Index]);
{$ENDIF}

    if Families.Count > 0 then
      Result := Families[0]
    else
      Result := Candidate;
  finally
    Families.Free;
  end;
end;

end.
