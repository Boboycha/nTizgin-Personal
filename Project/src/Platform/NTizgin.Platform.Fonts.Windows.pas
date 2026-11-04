unit NTizgin.Platform.Fonts.Windows;

interface

uses
  System.Classes;

procedure GetWindowsMonospaceFontFamilies(const AList: TStrings);

implementation

uses
  System.SysUtils,
  Winapi.Windows;

function EnumMonospaceFont(const ALogFont: PLogFontW;
  const ATextMetric: PTextMetricW; AFontType: DWORD;
  AData: LPARAM): Integer; stdcall;
var
  FamilyName: string;
  List: TStrings;
begin
  Result := 1;
  if (ALogFont = nil) or (ATextMetric = nil) then
    Exit;

  // TMPF_FIXED_PITCH is historically inverted: zero means fixed pitch.
  if (ATextMetric^.tmPitchAndFamily and TMPF_FIXED_PITCH) <> 0 then
    Exit;

  FamilyName := Trim(string(ALogFont^.lfFaceName));
  if (FamilyName = '') or FamilyName.StartsWith('@') then
    Exit;

  List := TStrings(Pointer(AData));
  List.Add(FamilyName);
end;

procedure GetWindowsMonospaceFontFamilies(const AList: TStrings);
var
  DC: HDC;
  LogFont: TLogFontW;
begin
  if AList = nil then
    Exit;

  DC := GetDC(0);
  if DC = 0 then
    Exit;
  try
    ZeroMemory(@LogFont, SizeOf(LogFont));
    LogFont.lfCharSet := DEFAULT_CHARSET;
    EnumFontFamiliesExW(DC, LogFont, TFNFontEnumProcW(@EnumMonospaceFont),
      LPARAM(Pointer(AList)), 0);
  finally
    ReleaseDC(0, DC);
  end;
end;

end.
