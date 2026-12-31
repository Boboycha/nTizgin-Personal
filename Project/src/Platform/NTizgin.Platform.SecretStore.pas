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
{$IF Defined(MACOS) and not Defined(IOS)}
  , Macapi.CoreFoundation, Macapi.Foundation, Macapi.Security, Macapi.Helpers,
    Macapi.ObjectiveC
{$ENDIF}
  ;

const
  KEY_SIZE = 32;
{$IFDEF MSWINDOWS}
  PROTECTED_KEY_FILE = 'database.key';
{$ENDIF}

procedure RequireNewDatabase;
begin
  if (TFile.Exists(NTizginDataFile('ntizgin.db'))
    )
{$IFDEF MSWINDOWS}
    // A concurrent first launch may have published the key before opening the DB.
    and not TFile.Exists(NTizginDataFile(PROTECTED_KEY_FILE))
{$ENDIF}
  then
    raise ENTizginSecretStoreError.Create(
      'Ключ существующей базы не найден. Восстановите ключ из исходного профиля.');
end;

procedure ValidateDatabaseKey(const AKey: string);
var
  Bytes: TBytes;
begin
  if Length(AKey) = 44 then
  begin
    try
      Bytes := TNetEncoding.Base64.DecodeStringToBytes(AKey);
    except
      on E: EConvertError do
        raise ENTizginSecretStoreError.Create('Повреждён ключ локальной базы.');
    end;
    try
      if (Length(Bytes) = KEY_SIZE) and
         (TNetEncoding.Base64.EncodeBytesToString(Bytes) = AKey) then Exit;
    finally
      if Length(Bytes) > 0 then FillChar(Bytes[0], Length(Bytes), 0);
    end;
  end;
  raise ENTizginSecretStoreError.Create('Повреждён ключ локальной базы.');
end;

{$IFDEF MSWINDOWS}
type
  TDataBlob = record
    cbData: DWORD;
    pbData: PByte;
  end;
  PDataBlob = ^TDataBlob;

const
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
    if (Output.cbData <> 44) or (Output.pbData = nil) then
      raise ENTizginSecretStoreError.Create('Повреждён ключ локальной базы.');
    SetLength(Plain, Output.cbData);
    Move(Output.pbData^, Plain[0], Output.cbData);
    try
      Result := TEncoding.UTF8.GetString(Plain);
      ValidateDatabaseKey(Result);
    finally
      FillChar(Plain[0], Length(Plain), 0);
    end;
  finally
    if Output.pbData <> nil then
    begin
      FillChar(Output.pbData^, Output.cbData, 0);
      LocalFree(HLOCAL(Output.pbData));
    end;
  end;
end;

class function TNTizginDatabaseKeyStore.GetOrCreateKey: string;
var
  FileName, TempName: string;
  ProtectedData: TBytes;
  ErrorCode: DWORD;
begin
  FileName := NTizginDataFile(PROTECTED_KEY_FILE);
  if not TFile.Exists(FileName) then
  begin
    RequireNewDatabase;
    if not TFile.Exists(FileName) then
    begin
      TempName := FileName + '.' + TGUID.NewGuid.ToString + '.tmp';
      ProtectedData := ProtectKey(GenerateKey);
      try
        TFile.WriteAllBytes(TempName, ProtectedData);
        // MoveFile never replaces another instance's published key.
        if not Winapi.Windows.MoveFile(PChar(TempName), PChar(FileName)) then
        begin
          ErrorCode := GetLastError;
          if (ErrorCode <> ERROR_ALREADY_EXISTS) and (ErrorCode <> ERROR_FILE_EXISTS) then
            RaiseLastOSError(ErrorCode);
        end;
      finally
        FillChar(ProtectedData[0], Length(ProtectedData), 0);
        System.SysUtils.DeleteFile(TempName);
      end;
    end;
  end;
  Result := UnprotectKey(TFile.ReadAllBytes(FileName));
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
  // GLib types and libgcrypt callbacks outlive a single key lookup. Keep their
  // defining libraries mapped even when releasing our dlopen handles.
  LINUX_RTLD_NODELETE = $1000;

type
  TGHashTableNewFull = function(HashFunc, EqualFunc, KeyDestroy,
    ValueDestroy: Pointer): Pointer; cdecl;
  TGHashTableInsert = function(Table, Key, Value: Pointer): LongBool; cdecl;
  TGHashTableUnref = procedure(Table: Pointer); cdecl;
  TGStrDup = function(const Value: MarshaledAString): MarshaledAString; cdecl;
  TSecretSchemaNewV = function(const Name: MarshaledAString; Flags: Integer;
    Attributes: Pointer): Pointer; cdecl;
  TSecretSchemaUnref = procedure(Schema: Pointer); cdecl;
  TSecretPasswordLookupVSync = function(Schema, Attributes, Cancellable: Pointer;
    Error: PPointer): MarshaledAString; cdecl;
  TSecretPasswordStoreVSync = function(Schema, Attributes: Pointer;
    const Collection, LabelText, Password: MarshaledAString;
    Cancellable: Pointer; Error: PPointer): LongBool; cdecl;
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
  GHashTableNewFull: TGHashTableNewFull;
  GHashTableInsert: TGHashTableInsert;
  GHashTableUnref: TGHashTableUnref;
  GStrDup: TGStrDup;
  SecretSchemaNewV: TSecretSchemaNewV;
  SecretSchemaUnref: TSecretSchemaUnref;
  SecretPasswordLookupVSync: TSecretPasswordLookupVSync;
  SecretPasswordStoreVSync: TSecretPasswordStoreVSync;
  SecretPasswordFree: TSecretPasswordFree;
  GErrorFree: TGErrorFree;
  Schema, Error, SchemaAttributes, Attributes: Pointer;
  Stored: MarshaledAString;
  KeyUtf8: UTF8String;
begin
  SecretLibrary := dlopen(LIB_SECRET,
    RTLD_LAZY or RTLD_LOCAL or LINUX_RTLD_NODELETE);
  if SecretLibrary = 0 then
    raise ENTizginSecretStoreError.Create(
      'Secret Service недоступен: libsecret-1.so.0 не загружена.');
  try
    GlibLibrary := dlopen(LIB_GLIB,
      RTLD_LAZY or RTLD_LOCAL or LINUX_RTLD_NODELETE);
    if GlibLibrary = 0 then
      raise ENTizginSecretStoreError.Create(
        'Secret Service недоступен: libglib-2.0.so.0 не загружена.');
    try
      GHashTableNewFull := TGHashTableNewFull(dlsym(GlibLibrary,
        'g_hash_table_new_full'));
      GHashTableInsert := TGHashTableInsert(dlsym(GlibLibrary,
        'g_hash_table_insert'));
      GHashTableUnref := TGHashTableUnref(dlsym(GlibLibrary,
        'g_hash_table_unref'));
      GStrDup := TGStrDup(dlsym(GlibLibrary, 'g_strdup'));
      SecretSchemaNewV := TSecretSchemaNewV(dlsym(SecretLibrary,
        'secret_schema_newv'));
      SecretSchemaUnref := TSecretSchemaUnref(dlsym(SecretLibrary,
        'secret_schema_unref'));
      SecretPasswordLookupVSync := TSecretPasswordLookupVSync(
        dlsym(SecretLibrary, 'secret_password_lookupv_sync'));
      SecretPasswordStoreVSync := TSecretPasswordStoreVSync(
        dlsym(SecretLibrary, 'secret_password_storev_sync'));
      SecretPasswordFree := TSecretPasswordFree(dlsym(SecretLibrary,
        'secret_password_free'));
      GErrorFree := TGErrorFree(dlsym(GlibLibrary, 'g_error_free'));
      if not Assigned(GHashTableNewFull) or not Assigned(GHashTableInsert) or
        not Assigned(GHashTableUnref) or not Assigned(GStrDup) or
        not Assigned(SecretSchemaNewV) or not Assigned(SecretSchemaUnref) or
        not Assigned(SecretPasswordLookupVSync) or
        not Assigned(SecretPasswordStoreVSync) or
        not Assigned(SecretPasswordFree) or not Assigned(GErrorFree) then
        raise ENTizginSecretStoreError.Create(
          'Secret Service недоступен: обязательные функции не найдены.');

      SchemaAttributes := GHashTableNewFull(
        dlsym(GlibLibrary, 'g_str_hash'), dlsym(GlibLibrary, 'g_str_equal'),
        dlsym(GlibLibrary, 'g_free'), nil);
      if SchemaAttributes = nil then
        raise ENTizginSecretStoreError.Create(
          'Secret Service schema attributes не созданы.');
      try
        if not GHashTableInsert(SchemaAttributes,
          GStrDup(SECRET_ATTRIBUTE_NAME),
          Pointer(NativeInt(SECRET_SCHEMA_ATTRIBUTE_STRING))) then
          raise ENTizginSecretStoreError.Create(
            'Secret Service schema attribute не добавлен.');
        Schema := SecretSchemaNewV(SECRET_SERVICE_NAME, 0,
          SchemaAttributes);
      except
        GHashTableUnref(SchemaAttributes);
        raise;
      end;
      if Schema = nil then
      begin
        GHashTableUnref(SchemaAttributes);
        raise ENTizginSecretStoreError.Create(
          'Secret Service schema не создана.');
      end;
      try
        Attributes := GHashTableNewFull(
          dlsym(GlibLibrary, 'g_str_hash'), dlsym(GlibLibrary, 'g_str_equal'),
          dlsym(GlibLibrary, 'g_free'), dlsym(GlibLibrary, 'g_free'));
        if Attributes = nil then
          raise ENTizginSecretStoreError.Create(
            'Secret Service attributes не созданы.');
        try
          if not GHashTableInsert(Attributes,
            GStrDup(SECRET_ATTRIBUTE_NAME), GStrDup(SECRET_ATTRIBUTE_VALUE)) then
            raise ENTizginSecretStoreError.Create(
              'Secret Service attribute не добавлен.');

          Error := nil;
          Stored := SecretPasswordLookupVSync(Schema, Attributes, nil, @Error);
          if Error <> nil then
          begin
            GErrorFree(Error);
            raise ENTizginSecretStoreError.Create(
              'Secret Service не прочитал ключ локальной базы данных.');
          end;
          if Stored <> nil then
          try
            Result := string(UTF8String(Stored));
            ValidateDatabaseKey(Result);
            Exit;
          finally
            SecretPasswordFree(Stored);
          end;

          RequireNewDatabase;
          Result := GenerateKey;
          KeyUtf8 := UTF8String(Result);
          Error := nil;
          if not SecretPasswordStoreVSync(Schema, Attributes,
            SECRET_COLLECTION_DEFAULT, 'nTizgin database key',
            MarshaledAString(KeyUtf8), nil, @Error) then
          begin
            if Error <> nil then
              GErrorFree(Error);
            Result := '';
            raise ENTizginSecretStoreError.Create(
              'Secret Service не сохранил ключ локальной базы данных.');
          end;
        finally
          GHashTableUnref(Attributes);
        end;
      finally
        SecretSchemaUnref(Schema);
        GHashTableUnref(SchemaAttributes);
      end;
    finally
      dlclose(GlibLibrary);
    end;
  finally
    dlclose(SecretLibrary);
  end;
end;{$ENDIF}

{$IF Defined(MACOS) and not Defined(IOS)}
function SecRandomCopyBytes(Random: SecRandomRef; Count: NativeUInt;
  Bytes: PByte): Integer; cdecl;
  external libSecurity name _PU + 'SecRandomCopyBytes';

procedure RaiseMacKeychainError(const AOperation: string; AStatus: OSStatus);
begin
  raise ENTizginSecretStoreError.CreateFmt(
    'macOS Keychain: %s (OSStatus %d).', [AOperation, AStatus]);
end;

function CreateMacKeychainQuery: CFMutableDictionaryRef;
var
  KeyCallbacks: CFDictionaryKeyCallBacks;
  ValueCallbacks: CFDictionaryValueCallBacks;
begin
  KeyCallbacks := kCFTypeDictionaryKeyCallBacks;
  ValueCallbacks := kCFTypeDictionaryValueCallBacks;
  Result := CFDictionaryCreateMutable(nil, 0, @KeyCallbacks, @ValueCallbacks);
  if Result = nil then
    raise ENTizginSecretStoreError.Create('macOS Keychain: query allocation failed.');
  CFDictionarySetValue(Result, NSObjectToID(kSecClass),
    NSObjectToID(kSecClassGenericPassword));
  CFDictionarySetValue(Result, NSObjectToID(kSecAttrService),
    NSObjectToID(StrToNSStr('uz.ntizgin.Database')));
  CFDictionarySetValue(Result, NSObjectToID(kSecAttrAccount),
    NSObjectToID(StrToNSStr('nTizgin')));
end;

function ReadMacDatabaseKey(out AKey: string): Boolean;
var
  Query: CFMutableDictionaryRef;
  Value: CFTypeRef;
  Status: OSStatus;
  Bytes: TBytes;
begin
  Result := False;
  AKey := '';
  Query := CreateMacKeychainQuery;
  try
    CFDictionarySetValue(Query, NSObjectToID(kSecReturnData), kCFBooleanTrue);
    CFDictionarySetValue(Query, NSObjectToID(kSecMatchLimit),
      NSObjectToID(kSecMatchLimitOne));
    Value := nil;
    Status := SecItemCopyMatching(CFDictionaryRef(Query), @Value);
    try
      if Status = errSecItemNotFound then
        Exit;
      if Status <> errSecSuccess then
        RaiseMacKeychainError('read database key', Status);
      if (Value = nil) or (CFGetTypeID(Value) <> CFDataGetTypeID) then
        raise ENTizginSecretStoreError.Create('macOS Keychain: invalid key data.');
      if CFDataGetLength(Value) <> 44 then
        raise ENTizginSecretStoreError.Create('macOS Keychain: invalid key length.');
      SetLength(Bytes, 44);
      try
        CFDataGetBytes(Value, CFRangeMake(0, Length(Bytes)), @Bytes[0]);
        AKey := TEncoding.UTF8.GetString(Bytes);
        ValidateDatabaseKey(AKey);
        Result := True;
      finally
        FillChar(Bytes[0], Length(Bytes), 0);
      end;
    finally
      if Value <> nil then
        CFRelease(Value);
    end;
  finally
    CFRelease(Query);
  end;
end;

class function TNTizginDatabaseKeyStore.GetOrCreateKey: string;
var
  Query: CFMutableDictionaryRef;
  Data: CFDataRef;
  Status: OSStatus;
  Bytes: TBytes;
begin
  if ReadMacDatabaseKey(Result) then
    Exit;
  RequireNewDatabase;
  SetLength(Bytes, KEY_SIZE);
  try
    Status := SecRandomCopyBytes(nil, Length(Bytes), @Bytes[0]);
    if Status <> errSecSuccess then
      RaiseMacKeychainError('generate database key', Status);
    Result := TNetEncoding.Base64.EncodeBytesToString(Bytes);
  finally
    FillChar(Bytes[0], Length(Bytes), 0);
  end;
  Query := CreateMacKeychainQuery;
  try
    Bytes := TEncoding.UTF8.GetBytes(Result);
    try
      Data := CFDataCreate(nil, @Bytes[0], Length(Bytes));
      if Data = nil then
        raise ENTizginSecretStoreError.Create('macOS Keychain: key data allocation failed.');
      try
        CFDictionarySetValue(Query, NSObjectToID(kSecAttrLabel),
          NSObjectToID(StrToNSStr('nTizgin database key')));
        CFDictionarySetValue(Query, NSObjectToID(kSecValueData), Data);
        Status := SecItemAdd(CFDictionaryRef(Query), nil);
        // Another instance may have created the same item. Never overwrite it.
        if (Status <> errSecSuccess) and (Status <> errSecDuplicateItem) then
          RaiseMacKeychainError('store database key', Status);
      finally
        CFRelease(Data);
      end;
    finally
      FillChar(Bytes[0], Length(Bytes), 0);
    end;
  finally
    CFRelease(Query);
  end;
  Result := '';
  if not ReadMacDatabaseKey(Result) then
    raise ENTizginSecretStoreError.Create('macOS Keychain: saved key could not be read.');
end;
{$ENDIF}

end.
