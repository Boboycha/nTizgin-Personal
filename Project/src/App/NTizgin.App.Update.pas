unit NTizgin.App.Update;

interface

uses
  System.SysUtils;

type
  ENTizginUpdateError = class(Exception);

const
{$IF Defined(LINUX)}
  NTIZGIN_APP_VERSION = '1.0.44';
{$ELSEIF Defined(MACOS) and not Defined(IOS)}
  NTIZGIN_APP_VERSION = '1.0.44';
{$ELSE}
  NTIZGIN_APP_VERSION = '1.0.44';
{$ENDIF}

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
    DownloadedBytes, TotalBytes: Int64;
    Verifying, WaitingForDialog: Boolean;
    MacPreparationStarted: UInt64;
  end;

  TNTizginUpdateManifest = class
  private
{$IFDEF LINUX}
    FSignedData, FSignature: TBytes;
{$ENDIF}
    FSchemaVersion: Integer;
    FProduct: string;
    FChannel: string;
    FVersion: string;
    FPublishedAt: string;
    FMinimumVersion: string;
    FNotesUrl: string;
    FSummary: string;
    FWin64: TNTizginUpdateArtifact;
    FMacArm64: TNTizginUpdateArtifact;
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
{$IF Defined(MACOS) and Defined(CPUARM64) and not Defined(IOS)}
    class var FRestartTicket: string;
    class var FRestartStarted: UInt64;
    class var FCloseRequested: Boolean;
    class var FNextWake, FLastTimerLog: UInt64;
    class procedure PrepareMacUpdate(const PackagePath, Url, Version: string); static;
{$ENDIF}
    class var FLock: TObject;
    class var FSnapshot: TNTizginUpdateSnapshot;
    class constructor Create;
    class procedure Log(const AMessage: string); static;
    class procedure SetState(AStatus: TNTizginUpdateStatus;
      const ARemoteVersion, APlatform, ASummary, AErrorText: string;
      AArtifactPresent: Boolean); static;
    class procedure ExecuteCheck(const ATrigger: string); static;
    class procedure ReceiveData(const Sender: TObject; AContentLength,
      AReadCount: Int64; var AAbort: Boolean);
    class procedure DownloadArtifact(const AArtifact: TNTizginUpdateArtifact;
      const ADestination: string); static;
    class procedure ExecuteInstall; static;
  public
    class procedure CheckAsync(const ATrigger: string); static;
    class procedure InstallAsync; static;
{$IF Defined(MACOS) and Defined(CPUARM64) and not Defined(IOS)}
    class procedure TraceUpdateTimer; static;
    class procedure TraceConfirmation(const Event: string); static;
    class procedure ProcessPendingRestart; static;
{$ENDIF}
    class function Snapshot: TNTizginUpdateSnapshot; static;
  end;

implementation

uses
  System.Classes, System.Hash, System.IOUtils, System.JSON, System.Math,
  System.StrUtils, System.Zip,
  System.Net.HttpClient, System.Net.URLClient, System.SyncObjs,
  FMX.Forms,
{$IF Defined(MACOS) and Defined(CPUARM64) and not Defined(IOS)}
  Macapi.AppKit, FMX.Platform, System.UITypes,
  Macapi.Foundation, Macapi.Helpers, Macapi.ObjectiveC, Posix.Unistd, Posix.SysStat,
{$ENDIF}
{$IFDEF MSWINDOWS}
  Winapi.Windows, System.NetEncoding,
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
      Result.FMacArm64 := ParseArtifact(Platforms, 'macos-arm64', False);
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
  if SameText(APlatform, 'macos-arm64') then
    Exit(FMacArm64);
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
{$ELSEIF Defined(MACOS) and Defined(CPUARM64) and not Defined(IOS)}
  Result := 'macos-arm64';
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

{$IFDEF MSWINDOWS}
function DecodeKey(Encoding: Cardinal; Kind: Pointer; Data: Pointer; Size, Flags: Cardinal;
  Params, Output: Pointer; var OutputLen: Cardinal): LongBool; stdcall;
  external 'crypt32.dll' name 'CryptDecodeObjectEx';
function ImportKey(Encoding: Cardinal; Info: Pointer; Flags: Cardinal; Aux: Pointer;
  out Key: Pointer): LongBool; stdcall;
  external 'crypt32.dll' name 'CryptImportPublicKeyInfoEx2';
function VerifyDigest(Key, Padding, Digest: Pointer; DigestLen: Cardinal;
  Signature: Pointer; SignatureLen, Flags: Cardinal): Integer; stdcall;
  external 'bcrypt.dll' name 'BCryptVerifySignature';
function ReleaseKey(Key: Pointer): Integer; stdcall;
  external 'bcrypt.dll' name 'BCryptDestroyKey';

function VerifyWindowsManifest(const Data, Signature: TBytes): Boolean;
const
  // SubjectPublicKeyInfo from packaging/macos/update-public.pem.
  PublicKey =
    'MIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEAiEqxnuTwvu2eT8d+X3Nj' +
    'qmjWtKYnR9eeul9gh24f3yA81XIoy1z7V/FL2z8+JVP++YJ3+sM6BBvni4qputlG' +
    'GxOJAbpX5/6Ne2+uWu24DBQNumUTCN31ipBpSK6TGpvlBf1MMEAuHER4jenIQ5zR' +
    'mdW96QCcKmjALK4OV/RoHRROQJNOzdFz1/d7FdySOM5u98fzoMHFVHKnrsTCpJO7' +
    'fKh/JZEPY8uIA5YDmakURF+7RhmsgI1/OuTcgYZOIiK6LMr2w1hjdOESLgh628N2' +
    'SM1uONhFhoDUxgUA4w1UH6Vjg2tU/x5SgWZe6L0D8aG6sHYoephk/B4+1++8UHhT' +
    'rfaM72o5B++dclOoIbdneXKVKLafaulTygLazc34J7Qy/nMN075nmM20NmvuCQGt' +
    'WPo62hiuAoIEUQVqWLLU+qK7zmCO1O3t4RnOG29PoeDYlXWTjNZtfa3zRUM8xWAX' +
    'DmPCmWbE8VWoZhtLkO1LfFcQMxlT5c4KRQkr/aLJsHp9AgMBAAE=';
  X509Encoding = 1;
  PublicKeyInfo = 8;
  Pkcs1Padding = 2;
var
  Size: Cardinal;
  Info, Digest: TBytes;
  Key: Pointer;
  Algorithm: PWideChar;
begin
  Result := False;
  if (Length(Data) = 0) or (Length(Signature) <> 384) then Exit;
  var Der := TNetEncoding.Base64.DecodeStringToBytes(PublicKey);
  Size := 0;
  if not DecodeKey(X509Encoding, Pointer(PublicKeyInfo), @Der[0], Length(Der),
    0, nil, nil, Size) or (Size = 0) then Exit;
  SetLength(Info, Size);
  if not DecodeKey(X509Encoding, Pointer(PublicKeyInfo), @Der[0], Length(Der),
    0, nil, @Info[0], Size) then Exit;
  if not ImportKey(X509Encoding, @Info[0], 0, nil, Key) then Exit;
  try
    var Hash := THashSHA2.Create;
    Hash.Update(Data);
    Digest := Hash.HashAsBytes;
    Algorithm := 'SHA256';
    Result := VerifyDigest(Key, @Algorithm, @Digest[0], Length(Digest),
      @Signature[0], Length(Signature), Pkcs1Padding) = 0;
  finally
    ReleaseKey(Key);
  end;
end;
{$ENDIF}

{$IFDEF LINUX}
const
  LinuxUpdateHelper = '/opt/ntizgin/update-verified.py';

function RunLinuxProcess(const AExecutable: string;
  const AArguments: TArray<string>): Integer; forward;

function RunVerifiedUpdate(const Data, Signature: TBytes;
  const Platform, PackagePath: string): Integer;
begin
  var Path := NTizginCacheFile('update-' + TGUID.NewGuid.ToString + '.json');
  try
    TFile.WriteAllBytes(Path, Data);
    TFile.WriteAllBytes(Path + '.sig', Signature);
    var Hash := THashSHA2.Create;
    Hash.Update(Data);
    var Digest := LowerCase(Hash.HashAsString);
    if PackagePath = '' then
      Result := RunLinuxProcess(LinuxUpdateHelper, ['verify', Path, Digest])
    else
      Result := RunLinuxProcess('/usr/bin/pkexec', [LinuxUpdateHelper,
        'install', Path, Digest, Platform, PackagePath]);
  finally
    System.SysUtils.DeleteFile(Path + '.sig');
    System.SysUtils.DeleteFile(Path);
  end;
end;
{$ENDIF}

type
  TManifestStream = class(TMemoryStream)
  public
    Limit: Integer;
    procedure SetSize(const NewSize: Int64); override;
    function Write(const Buffer; Count: TNativeCount): TNativeCount; override;
  end;

procedure TManifestStream.SetSize(const NewSize: Int64);
begin
  if (NewSize < 0) or (NewSize > Limit) then
    raise ENTizginUpdateError.Create('Update metadata is too large.');
  inherited SetSize(NewSize);
end;

function TManifestStream.Write(const Buffer; Count: TNativeCount): TNativeCount;
begin
  if (Count < 0) or (Count > Limit - Position) then
    raise ENTizginUpdateError.Create('Update metadata is too large.');
  Result := inherited Write(Buffer, Count);
end;

function FetchMetadata(Client: THTTPClient; const Url: string; MaxBytes: Integer): TBytes;
begin
  var Stream := TManifestStream.Create;
  try
    Stream.Limit := MaxBytes;
    var Response := Client.Get(Url, Stream);
    if Response.StatusCode <> 200 then
      raise ENTizginUpdateError.CreateFmt('Update metadata HTTP %d.', [Response.StatusCode]);
    if Stream.Size = 0 then raise ENTizginUpdateError.Create('Empty update metadata.');
    SetLength(Result, Stream.Size);
    Move(Stream.Memory^, Result[0], Stream.Size);
  finally
    Stream.Free;
  end;
end;

{$IF Defined(MACOS) and Defined(CPUARM64) and not Defined(IOS)}
function UpdateBundle: string;
begin
  Result := TPath.GetFullPath(TPath.Combine(NTizginApplicationDir, '../..'));
end;

function MacTask(const Executable: string; const Arguments: array of string): NSTask;
begin
  var Args := TNSMutableArray.Create;
  for var Arg in Arguments do
    Args.addObject((StrToNSStr(Arg) as ILocalObject).GetObjectID);
  Result := TNSTask.Create;
  Result.setLaunchPath(StrToNSStr(Executable));
  Result.setArguments(Args);
end;

function VerifyMacManifest(const Data, Signature: TBytes): Boolean;
begin
  Result := False;
  if Length(Signature) <> 384 then Exit;
  var Key := TPath.Combine(UpdateBundle, 'Contents/Resources/update-public.pem');
  if not TFile.Exists(Key) then Exit;
  var Dir := TPath.Combine(TPath.GetTempPath, 'ntizgin-' + TGUID.NewGuid.ToString);
  var Path := TPath.Combine(Dir, 'manifest.json');
  var Encoded := UTF8String(Dir);
  if __mkdir(MarshaledAString(Encoded), $1C0) <> 0 then Exit; // 0700
  try
    TFile.WriteAllBytes(Path, Data);
    TFile.WriteAllBytes(Path + '.sig', Signature);
    var Task := MacTask('/usr/bin/openssl', ['dgst', '-sha256', '-verify',
      Key, '-signature', Path + '.sig', Path]);
    Task.launch;
    Task.waitUntilExit;
    Result := Task.terminationStatus = 0;
  finally
    System.SysUtils.DeleteFile(Path + '.sig');
    System.SysUtils.DeleteFile(Path);
    RemoveDir(Dir);
  end;
end;
{$ENDIF}

class function TNTizginUpdateClient.FetchManifest(const AUrl: string;
  AAllowInsecureHttp: Boolean): TNTizginUpdateManifest;
var
  Uri: TURI;
  Client: THTTPClient;
  Data: TBytes;
{$IF Defined(MSWINDOWS) or Defined(LINUX) or (Defined(MACOS) and Defined(CPUARM64) and not Defined(IOS))}
  Signature: TBytes;
{$ENDIF}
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
    Client.HandleRedirects := False;
    Data := FetchMetadata(Client, AUrl, MaximumManifestBytes);
{$IF Defined(MSWINDOWS) or Defined(LINUX) or (Defined(MACOS) and Defined(CPUARM64) and not Defined(IOS))}
{$IF Defined(MACOS) and Defined(CPUARM64) and not Defined(IOS)}
    try
      Signature := FetchMetadata(Client, AUrl + '.sig', 384);
    except
      raise ENTizginUpdateError.Create('Не удалось получить подпись манифеста обновления.');
    end;
    if not VerifyMacManifest(Data, Signature) then
      raise ENTizginUpdateError.Create('Подпись манифеста обновления не прошла проверку.');
{$ELSE}
    Signature := FetchMetadata(Client, AUrl + '.sig', 384);
{$IFDEF MSWINDOWS}
    if not VerifyWindowsManifest(Data, Signature) then
{$ELSE}
    if RunVerifiedUpdate(Data, Signature, '', '') <> 0 then
{$ENDIF}
      raise ENTizginUpdateError.Create('Update manifest signature verification failed.');
{$ENDIF}
{$ENDIF}
    Result := TNTizginUpdateManifest.Parse(TEncoding.UTF8.GetString(Data));
    try
{$IF Defined(MSWINDOWS) or Defined(LINUX) or (Defined(MACOS) and Defined(CPUARM64) and not Defined(IOS))}
      if Result.Channel <> 'stable' then
        raise ENTizginUpdateError.Create('Unexpected update channel.');
{$ENDIF}
{$IFDEF LINUX}
      Result.FSignedData := Data;
      Result.FSignature := Signature;
{$ENDIF}
      ValidateArtifactTransport(Result.ArtifactForPlatform('macos-arm64'),
        AAllowInsecureHttp);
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

class procedure TNTizginUpdateMonitor.ReceiveData(const Sender: TObject;
  AContentLength, AReadCount: Int64; var AAbort: Boolean);
begin
  TMonitor.Enter(FLock);
  try
    if AReadCount > FSnapshot.TotalBytes then
      AAbort := True
    else if AReadCount > FSnapshot.DownloadedBytes then
      FSnapshot.DownloadedBytes := AReadCount;
  finally
    TMonitor.Exit(FLock);
  end;
end;

class procedure TNTizginUpdateMonitor.DownloadArtifact(const AArtifact: TNTizginUpdateArtifact;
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
      Client.HandleRedirects := False;
      TMonitor.Enter(FLock);
      try
        FSnapshot.TotalBytes := AArtifact.Size;
      finally
        TMonitor.Exit(FLock);
      end;
      Client.OnReceiveData := TNTizginUpdateMonitor.ReceiveData;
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
  ScriptCopy := TPath.ChangeExtension(APackagePath, '.ps1');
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

procedure InstallLinuxPackage(const APackagePath, APlatform: string;
  const Manifest: TNTizginUpdateManifest);
begin
  if not TFile.Exists('/usr/bin/pkexec') then
    raise ENTizginUpdateError.Create('pkexec is required to install Linux updates.');
  var ExitCode := RunVerifiedUpdate(Manifest.FSignedData, Manifest.FSignature,
    APlatform, APackagePath);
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
{$IF Defined(MACOS) and Defined(CPUARM64) and not Defined(IOS)}
  try
    var Bundle := UpdateBundle;
    var Helper := TPath.Combine(Bundle, 'Contents/Resources/update-mac.sh');
    if TFile.Exists(Helper) then
      MacTask('/bin/bash', [Helper, Bundle, '--cleanup', NTIZGIN_APP_VERSION]).launch;
  except
    Log('[startup] update cleanup unavailable');
  end;
{$ENDIF}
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
    FSnapshot.WaitingForDialog := False;
    FSnapshot.MacPreparationStarted := 0;
    FSnapshot.TotalBytes := 0;
    FSnapshot.DownloadedBytes := 0;
    FSnapshot.Verifying := False;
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

{$IF Defined(MACOS) and Defined(CPUARM64) and not Defined(IOS)}
class procedure TNTizginUpdateMonitor.TraceUpdateTimer;
begin
  var Status := Snapshot.Status;
  if not (Status in [nusDownloading, nusInstalling]) then Exit;
  var Tick := TThread.GetTickCount64;
  if (FLastTimerLog <> 0) and (Tick - FLastTimerLog < 5000) then Exit;
  FLastTimerLog := Tick;
  Log('[install] AboutRefreshTimer tick status=' + IntToStr(Ord(Status)));
end;

class procedure TNTizginUpdateMonitor.TraceConfirmation(const Event: string);
begin
  Log('[install] confirmation ' + Event);
end;

class procedure TNTizginUpdateMonitor.PrepareMacUpdate(const PackagePath, Url, Version: string);
begin
  Log('[install] PrepareMacUpdate start');
  var Code: Integer := -1;
  try
    var Bundle := UpdateBundle;
    var Helper := TPath.Combine(Bundle, 'Contents/Resources/update-mac.sh');
    if not TFile.Exists(Helper) then
      raise ENTizginUpdateError.Create('Не найден помощник обновления macOS.');
    var Task := MacTask('/bin/bash', [Helper, Bundle, PackagePath, Url, Version, IntToStr(getpid)]);
    Task.launch;
    Task.waitUntilExit;
    Code := Task.terminationStatus;
  finally
    Log('[install] PrepareMacUpdate end code=' + IntToStr(Code));
  end;
  case Code of
    0: Exit;
    10: raise ENTizginUpdateError.Create('Нет прав на запись в папку приложения.');
    11: raise ENTizginUpdateError.Create('Неверный пакет обновления macOS.');
    12: raise ENTizginUpdateError.Create('Не удалось скачать подпись DMG.');
    13: raise ENTizginUpdateError.Create('Подпись обновления не прошла проверку.');
    14: raise ENTizginUpdateError.Create('Не удалось открыть образ DMG.');
    15: raise ENTizginUpdateError.Create('Приложение в образе не прошло проверку.');
    16: raise ENTizginUpdateError.Create('Не удалось подготовить подтверждение перезапуска.');
    17: raise ENTizginUpdateError.Create('Верните приложению имя nTizgin.app.');
    18: raise ENTizginUpdateError.Create('Приложение запущено из карантинной копии. Переместите его в Программы и откройте оттуда.');
    19: raise ENTizginUpdateError.Create('Не удалось отключить образ DMG. Извлеките его и повторите обновление.');
  else
    raise ENTizginUpdateError.CreateFmt('Ошибка подготовки обновления macOS (%d).',
      [Code]);
  end;
end;
{$ENDIF}

class procedure TNTizginUpdateMonitor.ExecuteInstall;
var
  Config: TNTizginMachineConfig;
  Manifest: TNTizginUpdateManifest;
  Artifact: TNTizginUpdateArtifact;
  Url, PackagePath, Platform: string;
  AllowInsecureHttp: Boolean;
begin
{$IF not (defined(MSWINDOWS) or defined(LINUX) or (Defined(MACOS) and Defined(CPUARM64) and not Defined(IOS)))}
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
    if Manifest.Version <> Snapshot.RemoteVersion then
      raise ENTizginUpdateError.Create('Release changed. Check for updates again.');
    Platform := TNTizginUpdateClient.CurrentPlatform;
    Artifact := Manifest.ArtifactForPlatform(Platform);
    if not Artifact.Present then
      raise ENTizginUpdateError.CreateFmt(
        'The %s update package is not published.', [Platform]);
    ValidateArtifactTransport(Artifact, AllowInsecureHttp);
    SetState(nusDownloading, Manifest.Version, Artifact.Platform,
      Manifest.Summary, '', True);
{$IF Defined(MSWINDOWS)}
    PackagePath := NTizginCacheFile('ntizgin-' + TGUID.NewGuid.ToString + '.zip');
{$ELSEIF Defined(MACOS)}
    PackagePath := NTizginCacheFile('ntizgin-' + TGUID.NewGuid.ToString + '.dmg');
{$ELSE}
    if SameText(Platform, 'linux64-deb') then
      PackagePath := NTizginCacheFile('ntizgin-' + TGUID.NewGuid.ToString + '.deb')
    else
      PackagePath := NTizginCacheFile('ntizgin-' + TGUID.NewGuid.ToString + '.rpm');
{$ENDIF}
    Log(Format('[install] downloading: target=%s size=%d',
      [Manifest.Version, Artifact.Size]));
    DownloadArtifact(Artifact, PackagePath);
    TMonitor.Enter(FLock);
    try
      FSnapshot.DownloadedBytes := Artifact.Size;
      FSnapshot.Verifying := True;
    finally
      TMonitor.Exit(FLock);
    end;
{$IF Defined(MACOS) and Defined(CPUARM64) and not Defined(IOS)}
    Log('[install] downloaded');
{$ELSE}
    Log(Format('[install] downloaded: target=%s path=%s',
      [Manifest.Version, PackagePath]));
{$ENDIF}
{$IFDEF MSWINDOWS}
    // Deny replacement between hashing the ZIP and reading its bootstrap.
    var PackageGuard := TFileStream.Create(PackagePath, fmOpenRead or fmShareDenyWrite);
    try
{$ENDIF}
    VerifyPackageHash(PackagePath, Artifact.Sha256);
    Log(Format('[install] verified: target=%s sha256=%s',
      [Manifest.Version, Artifact.Sha256]));
{$IF Defined(MSWINDOWS)}
      LaunchUpdateBootstrap(PackagePath, Artifact, Manifest.Version);
      PackagePath := ''; // The bootstrap owns the verified ZIP now.
    finally
      PackageGuard.Free;
    end;
    Log(Format('[install] launched: current=%s target=%s size=%d',
      [NTIZGIN_APP_VERSION, Manifest.Version, Artifact.Size]));
{$ELSEIF Defined(MACOS)}
    TMonitor.Enter(FLock);
    try
      FSnapshot.MacPreparationStarted := TThread.GetTickCount64;
    finally
      TMonitor.Exit(FLock);
    end;
    Log('[install] preparing signed macOS bundle');
    PrepareMacUpdate(PackagePath, Artifact.Url, Manifest.Version);
    FRestartTicket := PackagePath + '.restart';
    if not TDirectory.Exists(FRestartTicket) then
      raise ENTizginUpdateError.Create('Помощник обновления не подтвердил готовность.');
    PackagePath := ''; // DMG moved by helper
    FRestartStarted := TThread.GetTickCount64;
    FCloseRequested := False;
    FNextWake := 0;
    Log('[restart] waiting for main window');
{$ELSE}
    InstallLinuxPackage(PackagePath, Platform, Manifest);
    Log(Format('[install] package manager completed: current=%s target=%s size=%d',
      [NTIZGIN_APP_VERSION, Manifest.Version, Artifact.Size]));
    LaunchLinuxRestart;
{$ENDIF}
    SetState(nusInstalling, Manifest.Version, Artifact.Platform,
      Manifest.Summary, '', True);
  finally
{$IF Defined(LINUX) or Defined(MSWINDOWS) or (Defined(MACOS) and Defined(CPUARM64) and not Defined(IOS))}
    if PackagePath <> '' then System.SysUtils.DeleteFile(PackagePath);
{$ENDIF}
    Manifest.Free;
  end;
{$IF Defined(MACOS) and Defined(CPUARM64) and not Defined(IOS)}
  // Wake the UI even if the About timer is throttled while the app is idle.
  Log('[restart] ForceQueue submitted');
  TThread.ForceQueue(nil,
    procedure
    begin
      TNTizginUpdateMonitor.Log('[restart] ForceQueue executing');
      if not Application.Terminated then
        TNTizginUpdateMonitor.ProcessPendingRestart;
    end);
{$ELSEIF not Defined(MACOS)}
  TThread.ForceQueue(nil,
    procedure
    begin
      if Application.MainForm <> nil then
        Application.MainForm.Close
      else
        Application.Terminate;
    end);
{$ENDIF}
{$ENDIF}
end;

{$IF Defined(MACOS) and Defined(CPUARM64) and not Defined(IOS)}
// Dispatched on the main thread. The About timer also retries after modal dialogs.
// Only an accepted FMX close may stop the outer Cocoa event loop.
class procedure TNTizginUpdateMonitor.ProcessPendingRestart;
var
  State: TNTizginUpdateSnapshot;
  Service: IFMXApplicationService;
  App: NSApplication;
  procedure Failed(const Reason: string);
  begin
    if TDirectory.Exists(FRestartTicket) then
      if not RemoveDir(FRestartTicket) then Log('[restart] ticket cleanup failed');
    Log('[restart] ' + Reason);
    SetState(nusFailed, State.RemoteVersion, State.Platform, State.Summary,
      Reason, State.ArtifactPresent);
  end;
begin
  State := Snapshot;
  if State.Status <> nusInstalling then
  begin
    Log('[restart] skipped status=' + IntToStr(Ord(State.Status)));
    Exit;
  end;
  var Missing := not TDirectory.Exists(FRestartTicket);
  if Missing or (TThread.GetTickCount64 - FRestartStarted >= 110000) then
  begin
    if Missing then Log('[restart] missing ticket') else Log('[restart] timeout');
    Failed('Время ожидания выхода истекло. Проверьте обновления ещё раз.');
    Exit;
  end;
  App := TNSApplication.Wrap(TNSApplication.OCClass.sharedApplication);
  if App.modalWindow <> nil then
  begin
    Log('[restart] waiting for modal dialog');
    if not State.WaitingForDialog then
    begin
      TMonitor.Enter(FLock);
      try
        FSnapshot.WaitingForDialog := True;
      finally
        TMonitor.Exit(FLock);
      end;
    end;
    Exit;
  end;
  if FCloseRequested and ((FNextWake = 0) or (TThread.GetTickCount64 < FNextWake)) then
  begin
    Log('[restart] waiting for next wake');
    Exit;
  end;
  try
    if not FCloseRequested then
    begin
      FCloseRequested := True;
      Log('[restart] closing main form');
      if (Application.MainForm = nil) or
         (Application.MainForm.Close = TCloseAction.caNone) then
      begin
        Failed('Закрытие окна отменено. Обновление не установлено.');
        Exit;
      end;
      if not TPlatformServices.Current.SupportsPlatformService(IFMXApplicationService, Service)
         or not Service.Terminating then
      begin
        Failed('Приложение отклонило выход. Проверьте открытые окна.');
        Exit;
      end;
      Log('[restart] exit accepted, stopping Cocoa run loop');
    end
    else
      Log('[restart] Cocoa still running, repeating wake');
    // stop: may be invoked while AppKit is waiting for the next event.
    // FMX posts an application-defined event without generating user input.
    FNextWake := TThread.GetTickCount64 + 1500;
    App.stop(nil);
    if Assigned(System.Classes.WakeMainThread) then
      System.Classes.WakeMainThread(nil);
  except
    on E: Exception do
    begin
      Log('[restart] close failed: ' + E.ClassName);
      Failed('Не удалось завершить nTizgin. Проверьте обновления ещё раз.');
    end;
  end;
end;
{$ENDIF}

class procedure TNTizginUpdateMonitor.CheckAsync(const ATrigger: string);
var
  Trigger: string;
  Worker: TThread;
begin
  if TInterlocked.CompareExchange(FInFlight, 1, 0) <> 0 then
    Exit;
  try
{$IF Defined(MACOS) and Defined(CPUARM64) and not Defined(IOS)}
    if Snapshot.Status = nusInstalling then
    begin
      TInterlocked.Exchange(FInFlight, 0);
      Exit;
    end;
{$ENDIF}
    Trigger := ATrigger;
    SetState(nusChecking, '', TNTizginUpdateClient.CurrentPlatform, '', '',
      False);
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
    on E: Exception do
    begin
      try
        SetState(nusFailed, '', '', '', E.Message, False);
        Log(Format('[%s] check startup failed: %s', [ATrigger, E.Message]));
      finally
        TInterlocked.Exchange(FInFlight, 0);
      end;
    end;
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
{$IF Defined(MACOS) and Defined(CPUARM64) and not Defined(IOS)}
  if State.Status = nusInstalling then
  begin
    TInterlocked.Exchange(FInFlight, 0);
    Exit;
  end;
{$ENDIF}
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
