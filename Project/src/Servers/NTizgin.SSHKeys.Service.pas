unit NTizgin.SSHKeys.Service;

interface

uses
  System.SysUtils;

type
  ENTizginSSHKeyError = class(Exception);

  TSSHKeyType = (sktED25519, sktECDSA, sktRSA);
  TECDSABits = (ecb256, ecb384, ecb521);
  TRSABits = (rb2048, rb3072, rb4096);

  TSSHKeyPair = record
    PrivateKey: string;
    PublicKey: string;
  end;

  TSSHKeyGenerationOptions = record
    KeyType: TSSHKeyType;
    ECDSABits: TECDSABits;
    RSABits: TRSABits;
    Comment: string;
  end;

function DefaultSSHKeyGenerationOptions: TSSHKeyGenerationOptions;
function GenerateSSHKey(const AOptions: TSSHKeyGenerationOptions): TSSHKeyPair;
procedure ValidateAndDescribePrivateKey(const APrivateKey: string;
  out APublicKey, AKeyType: string);
procedure ValidateAndDescribeSSHKey(const APrivateKey, AExistingPublicKey: string;
  out APublicKey, AKeyType: string);
function ReadPrivateKeyFile(const AFileName: string): string;
function ReadSSHKeyPairFile(const AFileName: string): TSSHKeyPair;
function NormalizePublicKey(const AValue: string): string;
function NormalizePrivateKey(const AValue: string): string;

implementation

uses
  System.Classes, System.IOUtils
{$IFDEF MSWINDOWS}
  , Winapi.AccCtrl, Winapi.AclAPI, Winapi.Windows
{$ENDIF}
  , nbSSH.KeyValidation;

const
{$IFDEF MSWINDOWS}
  SSH_KEYGEN_PATH = 'C:\Windows\System32\OpenSSH\ssh-keygen.exe';
  PROTECTED_DACL_SECURITY_INFORMATION = SECURITY_INFORMATION($80000000);
{$ENDIF}
  PPK_MARKER = 'PuTTY-User-Key-File';

function NewTempFileName: string;
var
  G: TGUID;
begin
  CreateGUID(G);
  Result := 'ntizgin_key_' + GUIDToString(G).Replace('{', '').Replace('}', '');
end;

function FindSSHKeygen: string;
begin
{$IFDEF MSWINDOWS}
{$IFNDEF WIN64}
  Result := TPath.Combine(GetEnvironmentVariable('WINDIR'),
    'Sysnative\OpenSSH\ssh-keygen.exe');
  if FileExists(Result) then Exit;
{$ENDIF}
  Result := SSH_KEYGEN_PATH;
  if FileExists(Result) then Exit;
  raise ENTizginSSHKeyError.Create(
    'ssh-keygen.exe не найден. Установите компонент OpenSSH Client.');
{$ELSE}
  Result := '';
{$ENDIF}
end;
function RunSSHKeygen(const AArguments: string; out AOutput: string): Boolean;
{$IFDEF MSWINDOWS}
var
  SA: TSecurityAttributes;
  SI: TStartupInfo;
  PI: TProcessInformation;
  ReadPipe, WritePipe: THandle;
  Buffer: array[0..4095] of AnsiChar;
  BytesRead, ExitCode: DWORD;
  CommandLine, Executable: string;
  Builder: TStringBuilder;
begin
  AOutput := '';
  Executable := FindSSHKeygen;
  FillChar(SA, SizeOf(SA), 0);
  SA.nLength := SizeOf(SA);
  SA.bInheritHandle := True;
  if not CreatePipe(ReadPipe, WritePipe, @SA, 0) then
    RaiseLastOSError;
  try
    SetHandleInformation(ReadPipe, HANDLE_FLAG_INHERIT, 0);
    FillChar(SI, SizeOf(SI), 0);
    SI.cb := SizeOf(SI);
    SI.dwFlags := STARTF_USESTDHANDLES or STARTF_USESHOWWINDOW;
    SI.wShowWindow := SW_HIDE;
    SI.hStdOutput := WritePipe;
    SI.hStdError := WritePipe;
    CommandLine := '"' + Executable + '" ' + AArguments;
    UniqueString(CommandLine);
    if not CreateProcess(nil, PChar(CommandLine), nil, nil, True,
      CREATE_NO_WINDOW, nil, nil, SI, PI) then
      RaiseLastOSError;
    CloseHandle(WritePipe);
    WritePipe := 0;
    Builder := TStringBuilder.Create;
    try
      while ReadFile(ReadPipe, Buffer, SizeOf(Buffer) - 1, BytesRead, nil)
        and (BytesRead > 0) do
      begin
        Buffer[BytesRead] := #0;
        Builder.Append(string(AnsiString(Buffer)));
      end;
      AOutput := Trim(Builder.ToString);
    finally
      Builder.Free;
    end;
    WaitForSingleObject(PI.hProcess, 30000);
    ExitCode := 1;
    GetExitCodeProcess(PI.hProcess, ExitCode);
    CloseHandle(PI.hProcess);
    CloseHandle(PI.hThread);
    Result := ExitCode = 0;
  finally
    if WritePipe <> 0 then
      CloseHandle(WritePipe);
    CloseHandle(ReadPipe);
  end;
end;
{$ELSE}
begin
  AOutput := '';
  Result := False;
end;
{$ENDIF}

procedure SecurePrivateKeyFile(const AFileName: string);
{$IFDEF MSWINDOWS}
var
  Token: THandle;
  Needed: DWORD;
  Buffer: TBytes;
  User: PTokenUser;
  Access: EXPLICIT_ACCESS;
  NewDacl: PACL;
  Status: DWORD;
  FileName: string;
begin
  if AFileName = '' then
    Exit;

  Token := 0;
  NewDacl := nil;
  if not OpenProcessToken(GetCurrentProcess, TOKEN_QUERY, Token) then
    RaiseLastOSError;
  try
    Needed := 0;
    GetTokenInformation(Token, TokenUser, nil, 0, Needed);
    if GetLastError <> ERROR_INSUFFICIENT_BUFFER then
      RaiseLastOSError;

    SetLength(Buffer, Needed);
    User := PTokenUser(@Buffer[0]);
    if not GetTokenInformation(Token, TokenUser, User, Needed, Needed) then
      RaiseLastOSError;

    FillChar(Access, SizeOf(Access), 0);
    Access.grfAccessPermissions := GENERIC_ALL;
    Access.grfAccessMode := SET_ACCESS;
    Access.grfInheritance := NO_INHERITANCE;
    Access.Trustee.TrusteeForm := TRUSTEE_IS_SID;
    Access.Trustee.TrusteeType := TRUSTEE_IS_USER;
    Access.Trustee.ptstrName := LPWSTR(User.User.Sid);

    Status := SetEntriesInAcl(1, @Access, nil, NewDacl);
    if Status <> ERROR_SUCCESS then
      RaiseLastOSError(Status);
    try
      FileName := AFileName;
      UniqueString(FileName);
      Status := SetNamedSecurityInfo(PChar(FileName), SE_FILE_OBJECT,
        DACL_SECURITY_INFORMATION or PROTECTED_DACL_SECURITY_INFORMATION,
        nil, nil, NewDacl, nil);
      if Status <> ERROR_SUCCESS then
        RaiseLastOSError(Status);
    finally
      if NewDacl <> nil then
        LocalFree(HLOCAL(NewDacl));
    end;
  finally
    CloseHandle(Token);
  end;
end;
{$ELSE}
begin
end;
{$ENDIF}

procedure BestEffortDeletePrivateFile(const AFileName: string;
  ALength: Integer);
var
  Bytes: TBytes;
begin
  if not FileExists(AFileName) then
    Exit;
  try
    SetLength(Bytes, ALength);
    if Length(Bytes) > 0 then
      FillChar(Bytes[0], Length(Bytes), 0);
    TFile.WriteAllBytes(AFileName, Bytes);
  finally
    TFile.Delete(AFileName);
  end;
end;

function DerivePublicKey(const APrivateKey: string): string;
var
  TempFile: string;
begin
  Result := '';
  TempFile := TPath.Combine(TPath.GetTempPath, NewTempFileName);
  try
    TFile.WriteAllBytes(TempFile,
      TEncoding.UTF8.GetBytes(Trim(APrivateKey) + sLineBreak));
    SecurePrivateKeyFile(TempFile);
    RunSSHKeygen('-y -f "' + TempFile + '"', Result);
  finally
    BestEffortDeletePrivateFile(TempFile, Length(APrivateKey));
  end;
end;

function DetectKeyType(const APrivateKey: string): string;
begin
  if APrivateKey.Contains('BEGIN OPENSSH PRIVATE KEY') then
    Result := 'OpenSSH private key'
  else if APrivateKey.Contains('BEGIN RSA PRIVATE KEY') then
    Result := 'RSA (PEM)'
  else if APrivateKey.Contains('BEGIN EC PRIVATE KEY') then
    Result := 'ECDSA (PEM)'
  else if APrivateKey.Contains('BEGIN ENCRYPTED PRIVATE KEY') then
    Result := 'Encrypted private key'
  else if APrivateKey.Contains('BEGIN PRIVATE KEY') then
    Result := 'Private key (PKCS#8)'
  else
    Result := 'Private key';
end;

function DefaultSSHKeyGenerationOptions: TSSHKeyGenerationOptions;
begin
  Result.KeyType := sktED25519;
  Result.ECDSABits := ecb256;
  Result.RSABits := rb4096;
  Result.Comment := '';
end;

function GenerateSSHKey(const AOptions: TSSHKeyGenerationOptions): TSSHKeyPair;
var
  KeyFile, PublicFile, Arguments, Output, Comment: string;
  Bits: Integer;
begin
  Result.PrivateKey := '';
  Result.PublicKey := '';
  KeyFile := TPath.Combine(TPath.GetTempPath, NewTempFileName);
  PublicFile := KeyFile + '.pub';
  Comment := AOptions.Comment.Replace('"', '');
  if Comment = '' then
    Comment := 'ntizgin-generated';
  case AOptions.KeyType of
    sktED25519:
      Arguments := Format('-t ed25519 -C "%s" -N "" -f "%s"',
        [Comment, KeyFile]);
    sktECDSA:
      begin
        case AOptions.ECDSABits of
          ecb384: Bits := 384;
          ecb521: Bits := 521;
        else
          Bits := 256;
        end;
        Arguments := Format('-t ecdsa -b %d -C "%s" -N "" -f "%s"',
          [Bits, Comment, KeyFile]);
      end;
    sktRSA:
      begin
        case AOptions.RSABits of
          rb2048: Bits := 2048;
          rb3072: Bits := 3072;
        else
          Bits := 4096;
        end;
        Arguments := Format('-t rsa -b %d -C "%s" -N "" -f "%s"',
          [Bits, Comment, KeyFile]);
      end;
  end;
  try
    if not RunSSHKeygen(Arguments, Output) then
      raise ENTizginSSHKeyError.CreateFmt(
        'ssh-keygen завершился с ошибкой:' + sLineBreak + '%s', [Output]);
    if not FileExists(KeyFile) then
      raise ENTizginSSHKeyError.Create('ssh-keygen не создал приватный ключ.');
    Result.PrivateKey := TFile.ReadAllText(KeyFile, TEncoding.UTF8);
    if FileExists(PublicFile) then
      Result.PublicKey := Trim(TFile.ReadAllText(PublicFile, TEncoding.UTF8));
  finally
    BestEffortDeletePrivateFile(KeyFile, Length(Result.PrivateKey));
    if FileExists(PublicFile) then
      TFile.Delete(PublicFile);
  end;
end;
procedure ValidateAndDescribePrivateKey(const APrivateKey: string;
  out APublicKey, AKeyType: string);
begin
  ValidateAndDescribeSSHKey(APrivateKey, '', APublicKey, AKeyType);
end;

procedure ValidateAndDescribeSSHKey(const APrivateKey, AExistingPublicKey: string;
  out APublicKey, AKeyType: string);
var
  ErrorMessage: string;
  PrivateKey, PublicKey: string;
begin
  PrivateKey := Trim(APrivateKey);
  if PrivateKey = '' then
    raise ENTizginSSHKeyError.Create('Приватный SSH-ключ обязателен.');
  PublicKey := NormalizePublicKey(AExistingPublicKey);
  if PrivateKey.Contains(PPK_MARKER) then
    raise ENTizginSSHKeyError.Create(
      'Формат PuTTY PPK не поддерживается. Нужен OpenSSH/PEM ключ.');
  if not SSHValidatePrivateKeyContent(PrivateKey, PublicKey, ErrorMessage) then
    raise ENTizginSSHKeyError.Create(ErrorMessage);
  if PublicKey <> '' then
    APublicKey := PublicKey
  else
    APublicKey := DerivePublicKey(PrivateKey);
  AKeyType := DetectKeyType(PrivateKey);
end;

function ReadPrivateKeyFile(const AFileName: string): string;
begin
  if not FileExists(AFileName) then
    raise ENTizginSSHKeyError.CreateFmt('Файл не найден: %s', [AFileName]);
  Result := TFile.ReadAllText(AFileName, TEncoding.UTF8);
end;
function ReadSSHKeyPairFile(const AFileName: string): TSSHKeyPair;
var
  PrivateFile, PublicFile, DerivedPublicKey, KeyType: string;
begin
  if not FileExists(AFileName) then
    raise ENTizginSSHKeyError.CreateFmt('Файл не найден: %s', [AFileName]);

  if SameText(TPath.GetExtension(AFileName), '.pub') then
  begin
    PublicFile := AFileName;
    PrivateFile := Copy(AFileName, 1, Length(AFileName) - Length('.pub'));
  end
  else
  begin
    PrivateFile := AFileName;
    PublicFile := AFileName + '.pub';
  end;

  if not FileExists(PrivateFile) then
    raise ENTizginSSHKeyError.CreateFmt(
      'Для публичного ключа не найден приватный ключ рядом: %s', [PrivateFile]);

  Result.PrivateKey := ReadPrivateKeyFile(PrivateFile);
  Result.PublicKey := '';
  if FileExists(PublicFile) then
    Result.PublicKey := Trim(TFile.ReadAllText(PublicFile, TEncoding.UTF8));

  ValidateAndDescribeSSHKey(Result.PrivateKey, Result.PublicKey,
    DerivedPublicKey, KeyType);
  if Result.PublicKey = '' then
    Result.PublicKey := DerivedPublicKey
  else
    Result.PublicKey := NormalizePublicKey(Result.PublicKey);
end;
function NormalizePublicKey(const AValue: string): string;
var
  Parts: TArray<string>;
  Value: string;
begin
  Value := Trim(AValue).Replace(#13, ' ').Replace(#10, ' ').Replace(#9, ' ');
  Parts := Value.Split([' '], TStringSplitOptions.ExcludeEmpty);
  if Length(Parts) >= 2 then
    Result := LowerCase(Parts[0]) + ' ' + Parts[1]
  else
    Result := Value;
end;

function NormalizePrivateKey(const AValue: string): string;
begin
  Result := Trim(AValue).Replace(#13#10, #10).Replace(#13, #10);
end;

end.
