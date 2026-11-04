unit NTizgin.Platform.SecretStore;

interface

uses
  System.SysUtils;

type
  ENTizginSecretStoreError = class(Exception);

  TNTizginDatabaseKeyStore = class
  public
    class function GetOrCreateKey: string; static;
  end;

implementation

uses
  System.Classes, System.IOUtils, System.NetEncoding,
  NTizgin.App.Paths
{$IFDEF MSWINDOWS}
  , Winapi.Windows
{$ENDIF}
{$IFDEF LINUX}
  , Posix.Dlfcn
{$ENDIF}
  ;

const
  KEY_SIZE = 32;

{$IFDEF MSWINDOWS}
type
  TDataBlob = record
    cbData: DWORD;
    pbData: PByte;
  end;
  PDataBlob = ^TDataBlob;

const
  PROTECTED_KEY_FILE = 'database.key';
  CRYPTPROTECT_UI_FORBIDDEN = $1;
  BCRYPT_USE_SYSTEM_PREFERRED_RNG = $00000002;

function BCryptGenRandom(hAlgorithm: Pointer; pbBuffer: PByte;
  cbBuffer, dwFlags: ULONG): LongInt; stdcall; external 'bcrypt.dll';
function CryptProtectData(pDataIn: PDataBlob; szDataDescr: PWideChar;
  pOptionalEntropy: PDataBlob; pvReserved, pPromptStruct: Pointer;
  dwFlags: DWORD; pDataOut: PDataBlob): BOOL; stdcall;
  external 'crypt32.dll';
function CryptUnprotectData(pDataIn: PDataBlob; ppszDataDescr: PPWideChar;
  pOptionalEntropy: PDataBlob; pvReserved, pPromptStruct: Pointer;
  dwFlags: DWORD; pDataOut: PDataBlob): BOOL; stdcall;
  external 'crypt32.dll';

function GenerateKey: string;
var
  Bytes: TBytes;
begin
  SetLength(Bytes, KEY_SIZE);
  try
    if BCryptGenRandom(nil, @Bytes[0], Length(Bytes),
      BCRYPT_USE_SYSTEM_PREFERRED_RNG) <> 0 then
      raise ENTizginSecretStoreError.Create(
        'Не удалось сгенерировать ключ локальной базы данных.');
    Result := TNetEncoding.Base64.EncodeBytesToString(Bytes);
  finally
    FillChar(Bytes[0], Length(Bytes), 0);
  end;
end;

function ProtectKey(const AKey: string): TBytes;
var
  Plain: TBytes;
  Input, Output: TDataBlob;
begin
  Plain := TEncoding.UTF8.GetBytes(AKey);
  try
    Input.cbData := Length(Plain);
    Input.pbData := @Plain[0];
    FillChar(Output, SizeOf(Output), 0);
    if not CryptProtectData(@Input, 'nTizgin database key', nil, nil, nil,
      CRYPTPROTECT_UI_FORBIDDEN, @Output) then
      raise ENTizginSecretStoreError.CreateFmt(
        'DPAPI не сохранил ключ базы данных. Код Windows: %d', [GetLastError]);
    try
      SetLength(Result, Output.cbData);
      Move(Output.pbData^, Result[0], Output.cbData);
    finally
      if Output.pbData <> nil then
        LocalFree(HLOCAL(Output.pbData));
    end;
  finally
    FillChar(Plain[0], Length(Plain), 0);
  end;
end;

function UnprotectKey(const AProtected: TBytes): string;
var
  Input, Output: TDataBlob;
  Plain: TBytes;
begin
  if Length(AProtected) = 0 then
    raise ENTizginSecretStoreError.Create('Файл ключа базы данных пуст.');
  Input.cbData := Length(AProtected);
  Input.pbData := @AProtected[0];
  FillChar(Output, SizeOf(Output), 0);
  if not CryptUnprotectData(@Input, nil, nil, nil, nil,
    CRYPTPROTECT_UI_FORBIDDEN, @Output) then
    raise ENTizginSecretStoreError.CreateFmt(
      'DPAPI не открыл ключ базы данных. Код Windows: %d', [GetLastError]);
  try
    SetLength(Plain, Output.cbData);
    Move(Output.pbData^, Plain[0], Output.cbData);
    try
      Result := TEncoding.UTF8.GetString(Plain);
    finally
      FillChar(Plain[0], Length(Plain), 0);
    end;
  finally
    if Output.pbData <> nil then
      LocalFree(HLOCAL(Output.pbData));
  end;
end;

class function TNTizginDatabaseKeyStore.GetOrCreateKey: string;
var
  FileName: string;
  ProtectedData: TBytes;
begin
  FileName := NTizginDataFile(PROTECTED_KEY_FILE);
  if TFile.Exists(FileName) then
    Exit(UnprotectKey(TFile.ReadAllBytes(FileName)));
  Result := GenerateKey;
  ProtectedData := ProtectKey(Result);
  try
    TFile.WriteAllBytes(FileName, ProtectedData);
  finally
    FillChar(ProtectedData[0], Length(ProtectedData), 0);
  end;
end;
{$ENDIF}

{$IFDEF LINUX}
const
  SECRET_SCHEMA_ATTRIBUTE_STRING = 0;
  SECRET_SERVICE_NAME: MarshaledAString = 'uz.ntizgin.Database';
  SECRET_ATTRIBUTE_NAME: MarshaledAString = 'application';
  SECRET_ATTRIBUTE_VALUE: MarshaledAString = 'nTizgin';
  SECRET_COLLECTION_DEFAULT: MarshaledAString = 'default';
  LIB_SECRET = 'libsecret-1.so.0';
  LIB_GLIB = 'libglib-2.0.so.0';

type
  TSecretSchemaNew = function(const Name: MarshaledAString; Flags: Integer;
    const AttributeName: MarshaledAString; AttributeType: Integer;
    Terminator: Pointer): Pointer; cdecl;
  TSecretSchemaUnref = procedure(Schema: Pointer); cdecl;
  TSecretPasswordLookupSync = function(Schema, Cancellable: Pointer;
    Error: PPointer; const AttributeName, AttributeValue: MarshaledAString;
    Terminator: Pointer): MarshaledAString; cdecl;
  TSecretPasswordStoreSync = function(Schema: Pointer;
    const Collection, LabelText, Password: MarshaledAString;
    Cancellable: Pointer; Error: PPointer;
    const AttributeName, AttributeValue: MarshaledAString;
    Terminator: Pointer): LongBool; cdecl;
  TSecretPasswordFree = procedure(Password: MarshaledAString); cdecl;
  TGErrorFree = procedure(Error: Pointer); cdecl;
function GenerateKey: string;
var
  Bytes: TBytes;
  Stream: TFileStream;
begin
  SetLength(Bytes, KEY_SIZE);
  Stream := TFileStream.Create('/dev/urandom', fmOpenRead or fmShareDenyNone);
  try
    if Stream.Read(Bytes[0], Length(Bytes)) <> Length(Bytes) then
      raise ENTizginSecretStoreError.Create(
        'Не удалось прочитать случайные данные для ключа базы.');
    Result := TNetEncoding.Base64.EncodeBytesToString(Bytes);
  finally
    Stream.Free;
    FillChar(Bytes[0], Length(Bytes), 0);
  end;
end;

class function TNTizginDatabaseKeyStore.GetOrCreateKey: string;
var
  SecretLibrary, GlibLibrary: NativeUInt;
  SecretSchemaNew: TSecretSchemaNew;
  SecretSchemaUnref: TSecretSchemaUnref;
  SecretPasswordLookupSync: TSecretPasswordLookupSync;
  SecretPasswordStoreSync: TSecretPasswordStoreSync;
  SecretPasswordFree: TSecretPasswordFree;
  GErrorFree: TGErrorFree;
  Schema, Error: Pointer;
  Stored: MarshaledAString;
  KeyUtf8: UTF8String;
begin
  SecretLibrary := dlopen(LIB_SECRET, RTLD_LAZY or RTLD_LOCAL);
  if SecretLibrary = 0 then
    raise ENTizginSecretStoreError.Create(
      'Secret Service недоступен: libsecret-1.so.0 не загружена.');
  try
    GlibLibrary := dlopen(LIB_GLIB, RTLD_LAZY or RTLD_LOCAL);
    if GlibLibrary = 0 then
      raise ENTizginSecretStoreError.Create(
        'Secret Service недоступен: libglib-2.0.so.0 не загружена.');
    try
      SecretSchemaNew := TSecretSchemaNew(dlsym(SecretLibrary,
        'secret_schema_new'));
      SecretSchemaUnref := TSecretSchemaUnref(dlsym(SecretLibrary,
        'secret_schema_unref'));
      SecretPasswordLookupSync := TSecretPasswordLookupSync(
        dlsym(SecretLibrary, 'secret_password_lookup_sync'));
      SecretPasswordStoreSync := TSecretPasswordStoreSync(
        dlsym(SecretLibrary, 'secret_password_store_sync'));
      SecretPasswordFree := TSecretPasswordFree(dlsym(SecretLibrary,
        'secret_password_free'));
      GErrorFree := TGErrorFree(dlsym(GlibLibrary, 'g_error_free'));
      if not Assigned(SecretSchemaNew) or not Assigned(SecretSchemaUnref) or
        not Assigned(SecretPasswordLookupSync) or
        not Assigned(SecretPasswordStoreSync) or
        not Assigned(SecretPasswordFree) or not Assigned(GErrorFree) then
        raise ENTizginSecretStoreError.Create(
          'Secret Service недоступен: обязательные функции не найдены.');

      Schema := SecretSchemaNew(SECRET_SERVICE_NAME, 0,
        SECRET_ATTRIBUTE_NAME, SECRET_SCHEMA_ATTRIBUTE_STRING, nil);
      if Schema = nil then
        raise ENTizginSecretStoreError.Create(
          'Secret Service schema не создана.');
      try
        Error := nil;
        Stored := SecretPasswordLookupSync(Schema, nil, @Error,
          SECRET_ATTRIBUTE_NAME, SECRET_ATTRIBUTE_VALUE, nil);
        if Error <> nil then
        begin
          GErrorFree(Error);
          raise ENTizginSecretStoreError.Create(
            'Secret Service не прочитал ключ локальной базы данных.');
        end;
        if Stored <> nil then
        try
          Exit(string(UTF8String(Stored)));
        finally
          SecretPasswordFree(Stored);
        end;

        Result := GenerateKey;
        KeyUtf8 := UTF8String(Result);
        Error := nil;
        if not SecretPasswordStoreSync(Schema, SECRET_COLLECTION_DEFAULT,
          'nTizgin database key', MarshaledAString(KeyUtf8), nil, @Error,
          SECRET_ATTRIBUTE_NAME, SECRET_ATTRIBUTE_VALUE, nil) then
        begin
          if Error <> nil then
            GErrorFree(Error);
          Result := '';
          raise ENTizginSecretStoreError.Create(
            'Secret Service не сохранил ключ локальной базы данных.');
        end;
      finally
        SecretSchemaUnref(Schema);
      end;
    finally
      dlclose(GlibLibrary);
    end;
  finally
    dlclose(SecretLibrary);
  end;
end;{$ENDIF}

end.
