unit NTizgin.App.Paths;

interface

function NTizginApplicationDir: string;
function NTizginSQLiteLibrary: string;
function NTizginConfigDir: string;
function NTizginDataDir: string;
function NTizginCacheDir: string;
function NTizginMachineConfigDir: string;
function NTizginConfigFile(const AFileName: string): string;
function NTizginDataFile(const AFileName: string): string;
function NTizginCacheFile(const AFileName: string): string;
function NTizginMachineFile(const AFileName: string): string;
function NTizginDataSubdir(const ADirName: string): string;
function NTizginAssetDir(const ASubdir: string): string;
function NTizginLegacyConfigDir: string;
function NTizginLegacyFile(const AFileName: string): string;

// Compatibility aliases for code that has not yet been categorized.
function NTizginExeDir: string;
function NTizginWritableDir: string;
function NTizginWritableFile(const AFileName: string): string;

implementation

uses
  System.SysUtils, System.IOUtils
{$IFDEF LINUX}
  , Posix.SysTypes, Posix.Unistd
{$ENDIF}
  ;

const
  PRODUCT_DIR_NAME = 'nTizgin';

function EnsureDir(const ADir: string): string;
begin
  if ADir = '' then
    raise EArgumentException.Create('Не удалось определить системный каталог nTizgin.');
  Result := TPath.GetFullPath(ADir);
  if not TDirectory.Exists(Result) then
    TDirectory.CreateDirectory(Result);
end;

function EnvDir(const AName, AFallback: string): string;
begin
  Result := GetEnvironmentVariable(AName);
  if Result = '' then
    Result := AFallback;
end;

{$IFDEF LINUX}
function LinuxExecutablePath: string;
const
  BufferSize = 4096;
var
  Buffer: array[0..BufferSize - 1] of AnsiChar;
  LinkName: UTF8String;
  Count: ssize_t;
begin
  Result := '';
  LinkName := UTF8String('/proc/self/exe');
  Count := readlink(PAnsiChar(LinkName), PAnsiChar(@Buffer[0]),
    BufferSize - 1);
  if Count <= 0 then
    Exit;
  Buffer[Integer(Count)] := #0;
  Result := UTF8ToString(PAnsiChar(@Buffer[0]));
end;
{$ENDIF}

function NTizginApplicationDir: string;
var
  ExecutablePath: string;
begin
{$IFDEF LINUX}
  ExecutablePath := LinuxExecutablePath;
  if ExecutablePath <> '' then
  begin
    Result := ExtractFileDir(ExecutablePath);
    if Result <> '' then
      Exit;
  end;
{$ENDIF}
  ExecutablePath := ParamStr(0);
  if ExecutablePath <> '' then
  begin
    if ExtractFileDir(ExecutablePath) = '' then
      ExecutablePath := TPath.GetFullPath(ExecutablePath);
    Result := ExtractFileDir(ExecutablePath);
  end
  else
    Result := '';
  if Result = '' then
    Result := GetCurrentDir;
end;

function NTizginSQLiteLibrary: string;
{$IF Defined(MACOS) and not Defined(IOS)}
var
  FrameworkLibrary: string;
{$ENDIF}
begin
{$IFDEF MSWINDOWS}
  Result := TPath.Combine(NTizginApplicationDir, 'sqlite3.dll');
{$ELSEIF Defined(MACOS) and not Defined(IOS)}
  FrameworkLibrary := TPath.GetFullPath(TPath.Combine(NTizginApplicationDir,
    '../Frameworks/libsqlite3.dylib'));
  if TFile.Exists(FrameworkLibrary) then
    Result := FrameworkLibrary
  else
    Result := TPath.Combine(NTizginApplicationDir, 'libsqlite3.dylib');
{$ELSE}
  Result := TPath.Combine(NTizginApplicationDir, 'libsqlite3.so');
{$ENDIF}
end;

function NTizginConfigDir: string;
begin
{$IFDEF MSWINDOWS}
  Result := EnsureDir(TPath.Combine(GetEnvironmentVariable('APPDATA'),
    PRODUCT_DIR_NAME));
{$ELSE}
  Result := EnsureDir(TPath.Combine(EnvDir('XDG_CONFIG_HOME',
    TPath.Combine(TPath.GetHomePath, '.config')), LowerCase(PRODUCT_DIR_NAME)));
{$ENDIF}
end;

function NTizginDataDir: string;
begin
{$IFDEF MSWINDOWS}
  Result := EnsureDir(TPath.Combine(GetEnvironmentVariable('LOCALAPPDATA'),
    PRODUCT_DIR_NAME));
{$ELSE}
  Result := EnsureDir(TPath.Combine(EnvDir('XDG_DATA_HOME',
    TPath.Combine(TPath.Combine(TPath.GetHomePath, '.local'), 'share')),
    LowerCase(PRODUCT_DIR_NAME)));
{$ENDIF}
end;

function NTizginCacheDir: string;
begin
{$IFDEF MSWINDOWS}
  Result := EnsureDir(TPath.Combine(NTizginDataDir, 'Cache'));
{$ELSE}
  Result := EnsureDir(TPath.Combine(EnvDir('XDG_CACHE_HOME',
    TPath.Combine(TPath.GetHomePath, '.cache')), LowerCase(PRODUCT_DIR_NAME)));
{$ENDIF}
end;

function NTizginMachineConfigDir: string;
begin
{$IFDEF MSWINDOWS}
  Result := TPath.GetFullPath(TPath.Combine(GetEnvironmentVariable('PROGRAMDATA'),
    PRODUCT_DIR_NAME));
{$ELSE}
  Result := NTizginConfigDir;
{$ENDIF}
end;

function NTizginConfigFile(const AFileName: string): string;
begin
  Result := TPath.Combine(NTizginConfigDir, AFileName);
end;

function NTizginDataFile(const AFileName: string): string;
begin
  Result := TPath.Combine(NTizginDataDir, AFileName);
end;

function NTizginCacheFile(const AFileName: string): string;
begin
  Result := TPath.Combine(NTizginCacheDir, AFileName);
end;

function NTizginMachineFile(const AFileName: string): string;
begin
  Result := TPath.Combine(NTizginMachineConfigDir, AFileName);
end;

function NTizginDataSubdir(const ADirName: string): string;
begin
  Result := EnsureDir(TPath.Combine(NTizginDataDir, ADirName));
end;

function NTizginAssetDir(const ASubdir: string): string;
var
  BaseDir, Candidate: string;
  I: Integer;
begin
  Result := '';
  BaseDir := NTizginApplicationDir;
{$IF Defined(MACOS) and not Defined(IOS)}
  if SameText(ASubdir, 'styles') or SameText(ASubdir, 'termius') then
  begin
    Candidate := TPath.GetFullPath(TPath.Combine(BaseDir, '../Resources/themes'));
    if TDirectory.Exists(Candidate) then
      Exit(Candidate);
  end;
{$ENDIF}
  for I := 0 to 6 do
  begin
    Candidate := TPath.GetFullPath(TPath.Combine(BaseDir,
      TPath.Combine('assets', ASubdir)));
    if TDirectory.Exists(Candidate) then
      Exit(Candidate);
    Candidate := TPath.GetDirectoryName(BaseDir);
    if SameText(Candidate, BaseDir) or (Candidate = '') then
      Break;
    BaseDir := Candidate;
  end;
end;
function NTizginLegacyConfigDir: string;
begin
{$IFDEF MSWINDOWS}
  Result := TPath.Combine(GetEnvironmentVariable('APPDATA'), 'nbMarkaz');
{$ELSE}
  Result := TPath.Combine(TPath.Combine(TPath.GetHomePath, '.config'), 'nbMarkaz');
{$ENDIF}
  Result := TPath.GetFullPath(Result);
end;

function NTizginLegacyFile(const AFileName: string): string;
begin
  Result := TPath.Combine(NTizginLegacyConfigDir, AFileName);
end;
function NTizginExeDir: string;
begin
  Result := NTizginApplicationDir;
end;

function NTizginWritableDir: string;
begin
  Result := NTizginConfigDir;
end;

function NTizginWritableFile(const AFileName: string): string;
begin
  Result := NTizginConfigFile(AFileName);
end;

end.
