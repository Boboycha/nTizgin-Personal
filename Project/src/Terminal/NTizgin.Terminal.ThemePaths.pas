unit NTizgin.Terminal.ThemePaths;

interface

const
  NTIZGIN_DEFAULT_TERMINAL_THEME = 'Termius Dark.yml';

function NTizginTerminalThemesDir: string;
function NTizginResolveTerminalTheme(const AThemeFile: string): string;
function NTizginTerminalThemeStorageName(const AThemeFile: string): string;

implementation

uses
  System.SysUtils, System.IOUtils, NTizgin.App.Paths;

function NTizginTerminalThemesDir: string;
var
  Candidate: string;
begin
  Candidate := TPath.Combine(NTizginExeDir, 'themes');
  if TDirectory.Exists(Candidate) then
    Exit(Candidate);
  Candidate := NTizginAssetDir('termius');
  if TDirectory.Exists(Candidate) then
    Exit(Candidate);
  Result := '';
end;

function NTizginResolveTerminalTheme(const AThemeFile: string): string;
var
  ThemeFile: string;
begin
  Result := '';
  ThemeFile := Trim(AThemeFile);
  if ThemeFile = '' then
    ThemeFile := NTIZGIN_DEFAULT_TERMINAL_THEME;
  if TPath.IsPathRooted(ThemeFile) and TFile.Exists(ThemeFile) then
    Exit(ThemeFile);
  if NTizginTerminalThemesDir <> '' then
    Result := TPath.Combine(NTizginTerminalThemesDir,
      TPath.GetFileName(ThemeFile));
  if not TFile.Exists(Result) then
    Result := '';
end;

function NTizginTerminalThemeStorageName(const AThemeFile: string): string;
begin
  if Trim(AThemeFile) = '' then
    Result := ''
  else
    Result := TPath.GetFileName(AThemeFile);
end;

end.
