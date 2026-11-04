unit NTizgin.App.Update;

interface

uses
  System.SysUtils;

type
  ENTizginUpdateError = class(Exception);

const
  NTIZGIN_APP_VERSION = '1.0.15';

type

  TNTizginUpdateArtifact = record
    Present: Boolean;
    Platform: string;
    Url: string;
    Sha256: string;
    Size: Int64;
  end;

  TNTizginUpdateStatus = (nusIdle, nusChecking, nusUpToDate,
    nusUpdateAvailable, nusDownloading, nusInstalling, nusFailed,
    nusDisabled);

  TNTizginUpdateSnapshot = record
    Status: TNTizginUpdateStatus;
    CurrentVersion: string;
    RemoteVersion: string;
    Platform: string;
    Summary: string;
    ErrorText: string;
    ArtifactPresent: Boolean;
    CheckedAt: TDateTime;
  end;

  TNTizginUpdateManifest = class
  private
    FSchemaVersion: Integer;
    FProduct: string;
    FChannel: string;
    FVersion: string;
    FPublishedAt: string;
    FMinimumVersion: string;
    FNotesUrl: string;
    FSummary: string;
    FWin64: TNTizginUpdateArtifact;
    FLinux64: TNTizginUpdateArtifact;
    FLinux64Rpm: TNTizginUpdateArtifact;
    FLinux64Deb: TNTizginUpdateArtifact;
  public
    class function Parse(const AJson: string): TNTizginUpdateManifest; static;
    function ArtifactForPlatform(const APlatform: string): TNTizginUpdateArtifact;
    property SchemaVersion: Integer read FSchemaVersion;
    property Product: string read FProduct;
    property Channel: string read FChannel;
    property Version: string read FVersion;
    property PublishedAt: string read FPublishedAt;
    property MinimumVersion: string read FMinimumVersion;
    property NotesUrl: string read FNotesUrl;
    property Summary: string read FSummary;
  end;

  TNTizginUpdateClient = class
  public const
    MaximumManifestBytes = 1024 * 1024;
  public
    class function CompareVersions(const ALeft, ARight: string): Integer; static;
    class function CurrentPlatform: string; static;
    class function IsUpdateAvailable(const ACurrentVersion,
      ARemoteVersion: string): Boolean; static;
    class function FetchManifest(const AUrl: string;
      AAllowInsecureHttp: Boolean = False): TNTizginUpdateManifest; static;
  end;

  TNTizginUpdateMonitor = class
  strict private
    class var FInFlight: Integer;
    class var FLock: TObject;
    class var FSnapshot: TNTizginUpdateSnapshot;
    class constructor Create;
    class procedure Log(const AMessage: string); static;
    class procedure SetState(AStatus: TNTizginUpdateStatus;
      const ARemoteVersion, APlatform, ASummary, AErrorText: string;
      AArtifactPresent: Boolean); static;
    class procedure ExecuteCheck(const ATrigger: string); static;
    class procedure ExecuteInstall; static;
  public
    class procedure CheckAsync(const ATrigger: string); static;
    class procedure InstallAsync; static;
    class function Snapshot: TNTizginUpdateSnapshot; static;
  end;

implementation

uses
  System.Classes, System.Hash, System.IOUtils, System.JSON, System.Math,
  System.StrUtils, System.Zip,
  System.Net.HttpClient, System.Net.URLClient, System.SyncObjs,
  FMX.Forms,
{$IFDEF MSWINDOWS}
  Winapi.Windows,
{$ENDIF}
{$IFDEF LINUX}
  Posix.Errno, Posix.Signal, Posix.SysTypes, Posix.SysWait, Posix.Unistd,
{$ENDIF}
  NTizgin.App.Paths, NTizgin.App.Settings;

type
  TIntParts = TArray<Integer>;


function IsPolygonManifestUrl(const AUrl: string): Boolean;
begin
  Result := False;
end;

function IsPolygonArtifactUrl(const AUrl: string): Boolean;
begin
  Result := False;
end;

function JsonValue(const AObject: TJSONObject; const AName: string): TJSONValue;
begin
  Result := AObject.GetValue(AName);
  if Result = nil then
    raise ENTizginUpdateError.CreateFmt('Manifest field "%s" is required.',
      [AName]);
end;

function JsonString(const AObject: TJSONObject; const AName: string;
  AAllowEmpty: Boolean = False): string;
var
  Value: TJSONValue;
begin
  Value := JsonValue(AObject, AName);
  if not (Value is TJSONString) then
    raise ENTizginUpdateError.CreateFmt('Manifest field "%s" must be a string.',
      [AName]);
  Result := TJSONString(Value).Value;
  if (not AAllowEmpty) and (Trim(Result) = '') then
    raise ENTizginUpdateError.CreateFmt('Manifest field "%s" cannot be empty.',
      [AName]);
end;

function JsonInteger(const AObject: TJSONObject; const AName: string): Int64;
var
  Value: TJSONValue;
begin
  Value := JsonValue(AObject, AName);
  if not (Value is TJSONNumber) or not TryStrToInt64(Value.Value, Result) then
    raise ENTizginUpdateError.CreateFmt('Manifest field "%s" must be an integer.',
      [AName]);
end;

function IsHexSha256(const AValue: string): Boolean;
var
  C: Char;
begin
  if Length(AValue) <> 64 then
    Exit(False);
  for C in AValue do
    if not CharInSet(C, ['0'..'9', 'a'..'f', 'A'..'F']) then
      Exit(False);
  Result := True;
end;

function ParseArtifact(const APlatforms: TJSONObject;
  const APlatform: string; ARequired: Boolean = True): TNTizginUpdateArtifact;
var
  Value: TJSONValue;
  Obj: TJSONObject;
  Uri: TURI;
begin
  Result := Default(TNTizginUpdateArtifact);
  Result.Platform := APlatform;
  Value := APlatforms.GetValue(APlatform);
  if Value = nil then
  begin
    if ARequired then
      raise ENTizginUpdateError.CreateFmt(
        'Manifest field "%s" is required.', [APlatform]);
    Exit;
  end;
  if Value is TJSONNull then
    Exit;
  if not (Value is TJSONObject) then
    raise ENTizginUpdateError.CreateFmt('Platform "%s" must be an object or null.',
      [APlatform]);

  Obj := TJSONObject(Value);
  Result.Url := JsonString(Obj, 'url');
  Result.Sha256 := LowerCase(JsonString(Obj, 'sha256'));
  Result.Size := JsonInteger(Obj, 'size');
  if Result.Size <= 0 then
    raise ENTizginUpdateError.CreateFmt('Platform "%s" size must be positive.',
      [APlatform]);
  if not IsHexSha256(Result.Sha256) then
    raise ENTizginUpdateError.CreateFmt('Platform "%s" sha256 is invalid.',
      [APlatform]);
  Uri := TURI.Create(Result.Url);
  if not SameText(Uri.Scheme, 'https') and not SameText(Uri.Scheme, 'http') then
    raise ENTizginUpdateError.CreateFmt('Platform "%s" artifact URL is invalid.',
      [APlatform]);
  Result.Present := True;
end;

procedure ValidateArtifactTransport(const AArtifact: TNTizginUpdateArtifact;
  AAllowPolygonHttp: Boolean);
var
  Uri: TURI;
begin
  if not AArtifact.Present then
    Exit;
  Uri := TURI.Create(AArtifact.Url);
  if SameText(Uri.Scheme, 'https') then
    Exit;
  if AAllowPolygonHttp and
     IsPolygonArtifactUrl(AArtifact.Url) then
    Exit;
  raise ENTizginUpdateError.CreateFmt(
    'Platform "%s" artifact must use HTTPS.', [AArtifact.Platform]);
end;

function SplitVersion(const AVersion: string; out ACore: TIntParts;
  out APreRelease: string): Boolean;
var
  Value, CoreText: string;
  PlusPos, DashPos, I, PartValue: Integer;
  Parts: TArray<string>;
begin
  Result := False;
  Value := Trim(AVersion);
  if (Value = '') then
    Exit;
  if (Length(Value) > 1) and ((Value[1] = 'v') or (Value[1] = 'V')) then
    Delete(Value, 1, 1);
  PlusPos := Pos('+', Value);
  if PlusPos > 0 then
    Delete(Value, PlusPos, MaxInt);
  DashPos := Pos('-', Value);
  if DashPos > 0 then
  begin
    APreRelease := Copy(Value, DashPos + 1, MaxInt);
    CoreText := Copy(Value, 1, DashPos - 1);
    if APreRelease = '' then
      Exit;
  end
  else
  begin
    APreRelease := '';
    CoreText := Value;
  end;
  Parts := CoreText.Split(['.']);
  if (Length(Parts) < 2) or (Length(Parts) > 4) then
    Exit;
  SetLength(ACore, 4);
  for I := 0 to High(Parts) do
  begin
    if (Parts[I] = '') or not TryStrToInt(Parts[I], PartValue) or
       (PartValue < 0) then
      Exit;
    ACore[I] := PartValue;
  end;
  Result := True;
end;

function ComparePreRelease(const ALeft, ARight: string): Integer;
var
  LeftParts, RightParts: TArray<string>;
  I, LeftNumber, RightNumber, Common: Integer;
  LeftNumeric, RightNumeric: Boolean;
begin
  if ALeft = ARight then
    Exit(0);
  if ALeft = '' then
    Exit(1);
  if ARight = '' then
    Exit(-1);
  LeftParts := ALeft.Split(['.']);
  RightParts := ARight.Split(['.']);
  Common := Length(LeftParts);
  if Length(RightParts) < Common then
    Common := Length(RightParts);
  for I := 0 to Common - 1 do
  begin
    if LeftParts[I] = RightParts[I] then
      Continue;
    LeftNumeric := TryStrToInt(LeftParts[I], LeftNumber);
    RightNumeric := TryStrToInt(RightParts[I], RightNumber);
    if LeftNumeric and RightNumeric then
      Exit(Sign(LeftNumber - RightNumber));
    if LeftNumeric then
      Exit(-1);
    if RightNumeric then
      Exit(1);
    Exit(Sign(CompareStr(LeftParts[I], RightParts[I])));
  end;
  Result := Sign(Length(LeftParts) - Length(RightParts));
end;

class function TNTizginUpdateManifest.Parse(
  const AJson: string): TNTizginUpdateManifest;
var
  RootValue, PlatformsValue: TJSONValue;
  Root, Platforms: TJSONObject;
begin
  Result := nil;
  RootValue := TJSONObject.ParseJSONValue(AJson);
  try
    try
      if not (RootValue is TJSONObject) then
        raise ENTizginUpdateError.Create('Manifest root must be an object.');
      Root := TJSONObject(RootValue);
      Result := TNTizginUpdateManifest.Create;
      Result.FSchemaVersion := JsonInteger(Root, 'schemaVersion');
      if Result.FSchemaVersion <> 1 then
        raise ENTizginUpdateError.CreateFmt('Unsupported manifest schema %d.',
          [Result.FSchemaVersion]);
      Result.FProduct := JsonString(Root, 'product');
      if not SameText(Result.FProduct, 'ntizgin') then
        raise ENTizginUpdateError.Create('Manifest product is not ntizgin.');
      Result.FChannel := JsonString(Root, 'channel');
      Result.FVersion := JsonString(Root, 'version');
      Result.FPublishedAt := JsonString(Root, 'publishedAt');
      Result.FMinimumVersion := JsonString(Root, 'minimumVersion');
      Result.FNotesUrl := JsonString(Root, 'notesUrl', True);
      if Root.GetValue('summary') <> nil then
        Result.FSummary := JsonString(Root, 'summary', True)
      else
        Result.FSummary := '';
      TNTizginUpdateClient.CompareVersions(Result.FVersion,
        Result.FMinimumVersion);
      PlatformsValue := JsonValue(Root, 'platforms');
      if not (PlatformsValue is TJSONObject) then
        raise ENTizginUpdateError.Create(
          'Manifest platforms must be an object.');
      Platforms := TJSONObject(PlatformsValue);
      Result.FWin64 := ParseArtifact(Platforms, 'win64');
      Result.FLinux64 := ParseArtifact(Platforms, 'linux64');
      Result.FLinux64Rpm := ParseArtifact(Platforms, 'linux64-rpm', False);
      Result.FLinux64Deb := ParseArtifact(Platforms, 'linux64-deb', False);
    except
      FreeAndNil(Result);
      raise;
    end;
  finally
    RootValue.Free;
  end;
end;

function TNTizginUpdateManifest.ArtifactForPlatform(
  const APlatform: string): TNTizginUpdateArtifact;
begin
  if SameText(APlatform, 'win64') then
    Exit(FWin64);
  if SameText(APlatform, 'linux64') then
    Exit(FLinux64);
  if SameText(APlatform, 'linux64-rpm') then
  begin
    if FLinux64Rpm.Present then
      Exit(FLinux64Rpm);
    Exit(FLinux64);
  end;
  if SameText(APlatform, 'linux64-deb') then
    Exit(FLinux64Deb);
  raise ENTizginUpdateError.CreateFmt('Unsupported update platform "%s".',
    [APlatform]);
end;

class function TNTizginUpdateClient.CompareVersions(const ALeft,
  ARight: string): Integer;
var
  LeftCore, RightCore: TIntParts;
  LeftPre, RightPre: string;
  I: Integer;
begin
  if not SplitVersion(ALeft, LeftCore, LeftPre) then
    raise ENTizginUpdateError.CreateFmt('Invalid version "%s".', [ALeft]);
  if not SplitVersion(ARight, RightCore, RightPre) then
    raise ENTizginUpdateError.CreateFmt('Invalid version "%s".', [ARight]);
  for I := 0 to 3 do
    if LeftCore[I] <> RightCore[I] then
      Exit(Sign(LeftCore[I] - RightCore[I]));
  Result := ComparePreRelease(LeftPre, RightPre);
end;

class function TNTizginUpdateClient.CurrentPlatform: string;
{$IF Defined(LINUX) and Defined(CPUX64)}
var
  DistroId, DistroLike: string;

  function OsReleaseValue(const AName: string): string;
  var
    I: Integer;
    Lines: TStringList;
    Prefix, Value: string;
  begin
    Result := '';
    if not TFile.Exists('/etc/os-release') then
      Exit;
    Prefix := AName + '=';
    Lines := TStringList.Create;
    try
      Lines.LoadFromFile('/etc/os-release', TEncoding.UTF8);
      for I := 0 to Lines.Count - 1 do
        if StartsText(Prefix, Lines[I]) then
        begin
          Value := Trim(Copy(Lines[I], Length(Prefix) + 1, MaxInt));
          if (Length(Value) >= 2) and
             (((Value[1] = '"') and (Value[Length(Value)] = '"')) or
              ((Value[1] = '''') and (Value[Length(Value)] = ''''))) then
            Value := Copy(Value, 2, Length(Value) - 2);
          Exit(LowerCase(Value));
        end;
    finally
      Lines.Free;
    end;
  end;

  function HasFamily(const AValues, AFamily: string): Boolean;
  var
    Normalized: string;
  begin
    Normalized := ' ' + LowerCase(StringReplace(AValues, #9, ' ',
      [rfReplaceAll])) + ' ';
    Result := Pos(' ' + LowerCase(AFamily) + ' ', Normalized) > 0;
  end;
{$ENDIF}
begin
{$IF Defined(MSWINDOWS) and Defined(CPUX64)}
  Result := 'win64';
{$ELSEIF Defined(LINUX) and Defined(CPUX64)}
  DistroId := OsReleaseValue('ID');
  DistroLike := OsReleaseValue('ID_LIKE');
  if SameText(DistroId, 'debian') or SameText(DistroId, 'ubuntu') or
     HasFamily(DistroLike, 'debian') then
    Exit('linux64-deb');
  if SameText(DistroId, 'rhel') or SameText(DistroId, 'fedora') or
     SameText(DistroId, 'rocky') or SameText(DistroId, 'almalinux') or
     SameText(DistroId, 'centos') or HasFamily(DistroLike, 'rhel') or
     HasFamily(DistroLike, 'fedora') then
    Exit('linux64-rpm');
  if TFile.Exists('/usr/bin/apt-get') then
    Exit('linux64-deb');
  if TFile.Exists('/usr/bin/dnf') then
    Exit('linux64-rpm');
  raise ENTizginUpdateError.Create(
    'This Linux distribution has no supported package manager.');
{$ELSE}
  raise ENTizginUpdateError.Create('This platform does not support updates.');
{$ENDIF}
end;

class function TNTizginUpdateClient.IsUpdateAvailable(const ACurrentVersion,
  ARemoteVersion: string): Boolean;
begin
  Result := CompareVersions(ARemoteVersion, ACurrentVersion) > 0;
end;

class function TNTizginUpdateClient.FetchManifest(const AUrl: string;
  AAllowInsecureHttp: Boolean): TNTizginUpdateManifest;
var
  Uri: TURI;
  Client: THTTPClient;
  Response: IHTTPResponse;
  Json: string;
begin
  Uri := TURI.Create(AUrl);
  if AAllowInsecureHttp and not IsPolygonManifestUrl(AUrl) then
    raise ENTizginUpdateError.Create(
      'Insecure update discovery is restricted to the polygon.');
  if not SameText(Uri.Scheme, 'https') and
     not (AAllowInsecureHttp and SameText(Uri.Scheme, 'http')) then
    raise ENTizginUpdateError.Create('Update manifest must use HTTPS.');
  Client := THTTPClient.Create;
  try
    Client.ConnectionTimeout := 10000;
    Client.ResponseTimeout := 15000;
    Response := Client.Get(AUrl);
    if Response.StatusCode <> 200 then
      raise ENTizginUpdateError.CreateFmt('Update server returned HTTP %d.',
        [Response.StatusCode]);
    if (Response.ContentLength > MaximumManifestBytes) then
      raise ENTizginUpdateError.Create('Update manifest is too large.');
    Json := Response.ContentAsString(TEncoding.UTF8);
    if Length(TEncoding.UTF8.GetBytes(Json)) > MaximumManifestBytes then
      raise ENTizginUpdateError.Create('Update manifest is too large.');
    Result := TNTizginUpdateManifest.Parse(Json);
    try
      ValidateArtifactTransport(Result.ArtifactForPlatform('win64'),
        AAllowInsecureHttp);
      ValidateArtifactTransport(Result.ArtifactForPlatform('linux64'),
        AAllowInsecureHttp);
      ValidateArtifactTransport(Result.ArtifactForPlatform('linux64-rpm'),
        AAllowInsecureHttp);
      ValidateArtifactTransport(Result.ArtifactForPlatform('linux64-deb'),
        AAllowInsecureHttp);
    except
      Result.Free;
      raise;
    end;
  finally
    Client.Free;
  end;
end;

procedure DownloadArtifact(const AArtifact: TNTizginUpdateArtifact;
  const ADestination: string);
var
  Client: THTTPClient;
  Response: IHTTPResponse;
  Stream: TFileStream;
begin
  if AArtifact.Size > 1024 * 1024 * 1024 then
    raise ENTizginUpdateError.Create('Update package is too large.');
  TDirectory.CreateDirectory(ExtractFileDir(ADestination));
  if TFile.Exists(ADestination) then
    TFile.Delete(ADestination);
  Client := THTTPClient.Create;
  try
    try
      Client.ConnectionTimeout := 15000;
      Client.ResponseTimeout := 120000;
      Stream := TFileStream.Create(ADestination, fmCreate);
      try
        Response := Client.Get(AArtifact.Url, Stream);
      finally
        Stream.Free;
      end;
      if Response.StatusCode <> 200 then
        raise ENTizginUpdateError.CreateFmt(
          'Update server returned HTTP %d for the package.',
          [Response.StatusCode]);
      if TFile.GetSize(ADestination) <> AArtifact.Size then
        raise ENTizginUpdateError.Create(
          'Downloaded package size does not match the manifest.');
    except
      if TFile.Exists(ADestination) then
        TFile.Delete(ADestination);
      raise;
    end;
  finally
    Client.Free;
  end;
end;

procedure VerifyPackageHash(const APackagePath, AExpectedSha256: string);
var
  ActualSha256: string;
begin
  ActualSha256 := LowerCase(THashSHA2.GetHashStringFromFile(APackagePath));
  if not SameText(ActualSha256, AExpectedSha256) then
    raise ENTizginUpdateError.Create(
      'Downloaded package SHA-256 does not match the manifest.');
end;

{$IFDEF MSWINDOWS}
function QuoteCommandArgument(const AValue: string): string;
begin
  Result := '"' + StringReplace(AValue, '"', '\"', [rfReplaceAll]) + '"';
end;

procedure ExtractBootstrapFromPackage(const APackagePath,
  ADestination: string);
const
  BootstrapEntry = 'nTizgin/nTizginUpdater.ps1';
var
  BootstrapBytes: TBytes;
  EntryIndex: Integer;
  Zip: TZipFile;
begin
  Zip := TZipFile.Create;
  try
    Zip.Open(APackagePath, zmRead);
    EntryIndex := Zip.IndexOf(BootstrapEntry);
    if EntryIndex < 0 then
      raise ENTizginUpdateError.Create(
        'Update bootstrap is missing from the update package.');
    Zip.Read(EntryIndex, BootstrapBytes);
  finally
    Zip.Free;
  end;
  if (Length(BootstrapBytes) = 0) or
     (Length(BootstrapBytes) > 1024 * 1024) then
    raise ENTizginUpdateError.Create(
      'Update bootstrap in the package has an invalid size.');
  TFile.WriteAllBytes(ADestination, BootstrapBytes);
end;

procedure LaunchUpdateBootstrap(const APackagePath: string;
  const AArtifact: TNTizginUpdateArtifact; const ATargetVersion: string);
var
  ScriptCopy, PowerShellPath, CommandLine, WorkDir: string;
  StartupInfo: TStartupInfo;
  ProcessInfo: TProcessInformation;
begin
  ScriptCopy := NTizginCacheFile('nTizginUpdater-pending.ps1');
  ExtractBootstrapFromPackage(APackagePath, ScriptCopy);
  PowerShellPath := TPath.Combine(GetEnvironmentVariable('SystemRoot'),
    'System32\WindowsPowerShell\v1.0\powershell.exe');
  if not TFile.Exists(PowerShellPath) then
    raise ENTizginUpdateError.Create('Windows PowerShell is not available.');
  WorkDir := NTizginApplicationDir;
  CommandLine := QuoteCommandArgument(PowerShellPath) +
    ' -NoProfile -NonInteractive -ExecutionPolicy Bypass -File ' +
    QuoteCommandArgument(ScriptCopy) +
    ' -PackagePath ' + QuoteCommandArgument(APackagePath) +
    ' -InstallDirectory ' + QuoteCommandArgument(WorkDir) +
    ' -ExpectedSha256 ' + QuoteCommandArgument(AArtifact.Sha256) +
    ' -ExpectedSize ' + IntToStr(AArtifact.Size) +
    ' -ParentProcessId ' + IntToStr(GetCurrentProcessId) +
    ' -TargetVersion ' + QuoteCommandArgument(ATargetVersion) +
    ' -LogPath ' + QuoteCommandArgument(
      NTizginCacheFile('update-install.log'));
  ZeroMemory(@StartupInfo, SizeOf(StartupInfo));
  StartupInfo.cb := SizeOf(StartupInfo);
  ZeroMemory(@ProcessInfo, SizeOf(ProcessInfo));
  if not CreateProcess(nil, PChar(CommandLine), nil, nil, False,
    CREATE_NO_WINDOW, nil, PChar(WorkDir), StartupInfo, ProcessInfo) then
    RaiseLastOSError;
  CloseHandle(ProcessInfo.hThread);
  CloseHandle(ProcessInfo.hProcess);
end;
{$ENDIF}

{$IFDEF LINUX}
function RunLinuxProcess(const AExecutable: string;
  const AArguments: TArray<string>): Integer;
var
  Args: TArray<UTF8String>;
  ArgPointers: TArray<MarshaledAString>;
  Child, Waited: pid_t;
  I, Status: Integer;
begin
  SetLength(Args, Length(AArguments) + 1);
  Args[0] := UTF8String(AExecutable);
  for I := 0 to High(AArguments) do
    Args[I + 1] := UTF8String(AArguments[I]);
  SetLength(ArgPointers, Length(Args) + 1);
  for I := 0 to High(Args) do
    ArgPointers[I] := MarshaledAString(Args[I]);

  Child := fork;
  if Child < 0 then
    RaiseLastOSError;
  if Child = 0 then
  begin
    execv(ArgPointers[0], @ArgPointers[0]);
    _exit(127);
  end;

  repeat
    Status := 0;
    Waited := waitpid(Child, @Status, 0);
  until (Waited >= 0) or (errno <> EINTR);
  if Waited < 0 then
    RaiseLastOSError;
  if WIFEXITED(Status) then
    Exit(WEXITSTATUS(Status));
  if WIFSIGNALED(Status) then
    Exit(128 + WTERMSIG(Status));
  Result := 125;
end;

procedure InstallLinuxPackage(const APackagePath, APlatform: string);
const
  AptGetPath = '/usr/bin/apt-get';
  DnfPath = '/usr/bin/dnf';
  PkexecPath = '/usr/bin/pkexec';
var
  PackageManager: string;
  ExitCode: Integer;
begin
  if not TFile.Exists(PkexecPath) then
    raise ENTizginUpdateError.Create(
      'pkexec is required to install Linux updates.');
  if SameText(APlatform, 'linux64-deb') then
  begin
    PackageManager := AptGetPath;
    if not TFile.Exists(PackageManager) then
      raise ENTizginUpdateError.Create(
        'apt-get is required to install Debian Linux updates.');
  end
  else
  begin
    PackageManager := DnfPath;
    if not TFile.Exists(PackageManager) then
      raise ENTizginUpdateError.Create(
        'dnf is required to install RPM Linux updates.');
  end;
  ExitCode := RunLinuxProcess(PkexecPath,
    [PackageManager, 'install', '-y', APackagePath]);
  if ExitCode = 126 then
    raise ENTizginUpdateError.Create('Linux update authorization was cancelled.');
  if ExitCode <> 0 then
    raise ENTizginUpdateError.CreateFmt(
      'Linux package installation failed with exit code %d.', [ExitCode]);
end;

procedure LaunchLinuxRestart;
const
  InstalledExecutable = '/opt/ntizgin/ntizgin';
  RestartCommand =
    'while kill -0 "$1" 2>/dev/null; do sleep 0.2; done; exec "$2"';
var
  Args: TArray<UTF8String>;
  ArgPointers: TArray<MarshaledAString>;
  Child: pid_t;
  I: Integer;
begin
  if not TFile.Exists(InstalledExecutable) then
    raise ENTizginUpdateError.Create(
      'The installed Linux executable was not found after the update.');
  Args := [UTF8String('/bin/sh'), UTF8String('-c'),
    UTF8String(RestartCommand), UTF8String('ntizgin-update-restart'),
    UTF8String(IntToStr(getpid)), UTF8String(InstalledExecutable)];
  SetLength(ArgPointers, Length(Args) + 1);
  for I := 0 to High(Args) do
    ArgPointers[I] := MarshaledAString(Args[I]);
  Child := fork;
  if Child < 0 then
    RaiseLastOSError;
  if Child = 0 then
  begin
    setsid;
    execv(ArgPointers[0], @ArgPointers[0]);
    _exit(127);
  end;
end;
{$ENDIF}

class procedure TNTizginUpdateMonitor.Log(const AMessage: string);
begin
  try
    TFile.AppendAllText(NTizginCacheFile('update-check.log'),
      FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now) + ' ' + AMessage +
      sLineBreak, TEncoding.UTF8);
  except
    // Update diagnostics must never affect the application.
  end;
end;

class constructor TNTizginUpdateMonitor.Create;
{$IFDEF MSWINDOWS}
var
  LegacyBootstrap: string;
{$ENDIF}
begin
  FLock := TObject.Create;
  FSnapshot := Default(TNTizginUpdateSnapshot);
  FSnapshot.Status := nusIdle;
  FSnapshot.CurrentVersion := NTIZGIN_APP_VERSION;
{$IFDEF MSWINDOWS}
  LegacyBootstrap := TPath.Combine(NTizginApplicationDir,
    'nTizginUpdater.ps1');
  if TFile.Exists(LegacyBootstrap) then
  begin
    try
      TFile.Delete(LegacyBootstrap);
      Log('[startup] removed legacy installed update bootstrap');
    except
      on E: Exception do
        Log(Format('[startup] failed to remove legacy update bootstrap: %s',
          [E.Message]));
    end;
  end;
{$ENDIF}
end;

class procedure TNTizginUpdateMonitor.SetState(AStatus: TNTizginUpdateStatus;
  const ARemoteVersion, APlatform, ASummary, AErrorText: string;
  AArtifactPresent: Boolean);
begin
  TMonitor.Enter(FLock);
  try
    FSnapshot.Status := AStatus;
    FSnapshot.CurrentVersion := NTIZGIN_APP_VERSION;
    FSnapshot.RemoteVersion := ARemoteVersion;
    FSnapshot.Platform := APlatform;
    FSnapshot.Summary := ASummary;
    FSnapshot.ErrorText := AErrorText;
    FSnapshot.ArtifactPresent := AArtifactPresent;
    FSnapshot.CheckedAt := Now;
  finally
    TMonitor.Exit(FLock);
  end;
end;

class function TNTizginUpdateMonitor.Snapshot: TNTizginUpdateSnapshot;
begin
  TMonitor.Enter(FLock);
  try
    Result := FSnapshot;
  finally
    TMonitor.Exit(FLock);
  end;
end;

class procedure TNTizginUpdateMonitor.ExecuteCheck(const ATrigger: string);
var
  Config: TNTizginMachineConfig;
  Manifest: TNTizginUpdateManifest;
  Artifact: TNTizginUpdateArtifact;
  Url, Status: string;
  AllowInsecureHttp: Boolean;
begin
  Config := TNTizginMachineConfig.Create;
  try
    Config.Load;
    Url := Trim(Config.UpdateManifestUrl);
  finally
    Config.Free;
  end;
  if Url = '' then
  begin
    SetState(nusDisabled, '', '', '', '', False);
    Log(Format('[%s] skipped: updateManifestUrl is empty', [ATrigger]));
    Exit;
  end;

  AllowInsecureHttp := IsPolygonManifestUrl(Url);
  Manifest := TNTizginUpdateClient.FetchManifest(Url, AllowInsecureHttp);
  try
    Artifact := Manifest.ArtifactForPlatform(
      TNTizginUpdateClient.CurrentPlatform);
    if TNTizginUpdateClient.IsUpdateAvailable(NTIZGIN_APP_VERSION,
      Manifest.Version) then
    begin
      if Artifact.Present then
        Status := 'available'
      else
        Status := 'available_without_artifact';
      SetState(nusUpdateAvailable, Manifest.Version, Artifact.Platform,
        Manifest.Summary, '', Artifact.Present);
    end
    else
    begin
      Status := 'up_to_date';
      SetState(nusUpToDate, Manifest.Version, Artifact.Platform,
        Manifest.Summary, '', Artifact.Present);
    end;
    Log(Format('[%s] %s: current=%s remote=%s platform=%s',
      [ATrigger, Status, NTIZGIN_APP_VERSION, Manifest.Version,
       Artifact.Platform]));
  finally
    Manifest.Free;
  end;
end;

class procedure TNTizginUpdateMonitor.ExecuteInstall;
var
  Config: TNTizginMachineConfig;
  Manifest: TNTizginUpdateManifest;
  Artifact: TNTizginUpdateArtifact;
  Url, PackagePath, Platform: string;
  AllowInsecureHttp: Boolean;
begin
{$IF not (defined(MSWINDOWS) or defined(LINUX))}
  raise ENTizginUpdateError.Create(
    'Automatic installation is not available on this platform.');
{$ELSE}
  Config := TNTizginMachineConfig.Create;
  try
    Config.Load;
    Url := Trim(Config.UpdateManifestUrl);
  finally
    Config.Free;
  end;
  if Url = '' then
    raise ENTizginUpdateError.Create('Update checking is disabled.');
  AllowInsecureHttp := IsPolygonManifestUrl(Url);
  Log('[install] fetching manifest');
  Manifest := TNTizginUpdateClient.FetchManifest(Url, AllowInsecureHttp);
  try
    if not TNTizginUpdateClient.IsUpdateAvailable(NTIZGIN_APP_VERSION,
      Manifest.Version) then
      raise ENTizginUpdateError.Create('The current version is already up to date.');
    Platform := TNTizginUpdateClient.CurrentPlatform;
    Artifact := Manifest.ArtifactForPlatform(Platform);
    if not Artifact.Present then
      raise ENTizginUpdateError.CreateFmt(
        'The %s update package is not published.', [Platform]);
    ValidateArtifactTransport(Artifact, AllowInsecureHttp);
    SetState(nusDownloading, Manifest.Version, Artifact.Platform,
      Manifest.Summary, '', True);
{$IFDEF MSWINDOWS}
    PackagePath := NTizginCacheFile('ntizgin-update-pending-win64.zip');
{$ELSE}
    if SameText(Platform, 'linux64-deb') then
      PackagePath := NTizginCacheFile('ntizgin-update-pending-linux64.deb')
    else
      PackagePath := NTizginCacheFile('ntizgin-update-pending-linux64.rpm');
{$ENDIF}
    Log(Format('[install] downloading: target=%s size=%d',
      [Manifest.Version, Artifact.Size]));
    DownloadArtifact(Artifact, PackagePath);
    Log(Format('[install] downloaded: target=%s path=%s',
      [Manifest.Version, PackagePath]));
    VerifyPackageHash(PackagePath, Artifact.Sha256);
    Log(Format('[install] verified: target=%s sha256=%s',
      [Manifest.Version, Artifact.Sha256]));
    SetState(nusInstalling, Manifest.Version, Artifact.Platform,
      Manifest.Summary, '', True);
{$IFDEF MSWINDOWS}
    LaunchUpdateBootstrap(PackagePath, Artifact, Manifest.Version);
    Log(Format('[install] launched: current=%s target=%s size=%d',
      [NTIZGIN_APP_VERSION, Manifest.Version, Artifact.Size]));
{$ELSE}
    InstallLinuxPackage(PackagePath, Platform);
    Log(Format('[install] package manager completed: current=%s target=%s size=%d',
      [NTIZGIN_APP_VERSION, Manifest.Version, Artifact.Size]));
    LaunchLinuxRestart;
{$ENDIF}
  finally
    Manifest.Free;
  end;
  TThread.ForceQueue(nil,
    procedure
    begin
      if Application.MainForm <> nil then
        Application.MainForm.Close
      else
        Application.Terminate;
    end);
{$ENDIF}
end;

class procedure TNTizginUpdateMonitor.CheckAsync(const ATrigger: string);
var
  Trigger: string;
  Worker: TThread;
begin
  try
    if TInterlocked.CompareExchange(FInFlight, 1, 0) <> 0 then
      Exit;
    Trigger := ATrigger;
    SetState(nusChecking, '', TNTizginUpdateClient.CurrentPlatform, '', '',
      False);
    try
      Worker := TThread.CreateAnonymousThread(
        procedure
        begin
          try
            try
              ExecuteCheck(Trigger);
            except
              on E: Exception do
              begin
                SetState(nusFailed, '', '', '', E.Message, False);
                Log(Format('[%s] failed: %s: %s',
                  [Trigger, E.ClassName, E.Message]));
              end;
            end;
          finally
            TInterlocked.Exchange(FInFlight, 0);
          end;
        end);
      Worker.FreeOnTerminate := True;
      Worker.Start;
    except
      TInterlocked.Exchange(FInFlight, 0);
      SetState(nusFailed, '', '', '', 'Failed to start update check.', False);
      raise;
    end;
  except
    // Starting an update check must never affect the application workflow.
  end;
end;

class procedure TNTizginUpdateMonitor.InstallAsync;
var
  State: TNTizginUpdateSnapshot;
  Worker: TThread;
begin
  if TInterlocked.CompareExchange(FInFlight, 1, 0) <> 0 then
  begin
    Log('[install] ignored: another update operation is in progress');
    Exit;
  end;
  State := Snapshot;
  SetState(nusDownloading, State.RemoteVersion, State.Platform,
    State.Summary, '', State.ArtifactPresent);
  Log(Format('[install] requested: current=%s target=%s',
    [NTIZGIN_APP_VERSION, State.RemoteVersion]));
  try
    Worker := TThread.CreateAnonymousThread(
      procedure
      begin
        try
          try
            ExecuteInstall;
          except
            on E: Exception do
            begin
              SetState(nusFailed, State.RemoteVersion, State.Platform,
                State.Summary, E.Message, State.ArtifactPresent);
              Log(Format('[install] failed: %s: %s',
                [E.ClassName, E.Message]));
            end;
          end;
        finally
          TInterlocked.Exchange(FInFlight, 0);
        end;
      end);
    Worker.FreeOnTerminate := True;
    Worker.Start;
  except
    TInterlocked.Exchange(FInFlight, 0);
    SetState(nusFailed, State.RemoteVersion, State.Platform, State.Summary,
      'Failed to start update installation.', State.ArtifactPresent);
    raise;
  end;
end;

end.
