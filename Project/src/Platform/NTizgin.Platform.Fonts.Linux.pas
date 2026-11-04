unit NTizgin.Platform.Fonts.Linux;

interface

uses
  System.Classes;

procedure GetLinuxMonospaceFontFamilies(const AList: TStrings);
function GetLinuxDefaultMonospaceFontFamily: string;

implementation

uses
  System.SysUtils,
  Posix.Dlfcn;

const
  FontConfigLib: MarshaledAString = 'libfontconfig.so.1';
  FC_FAMILY: MarshaledAString = 'family';
  FC_SPACING: MarshaledAString = 'spacing';
  FC_SCALABLE: MarshaledAString = 'scalable';
  FC_OUTLINE: MarshaledAString = 'outline';
  FC_COLOR: MarshaledAString = 'color';
  FC_FONTFORMAT: MarshaledAString = 'fontformat';
  FC_DUAL = 90;
  FC_MONO = 100;
  FcResultMatch = 0;
  FcMatchPattern = 0;

{$POINTERMATH ON}

type
  PFcConfig = Pointer;
  PFcPattern = Pointer;
  PFcObjectSet = Pointer;
  PFcChar8 = PByte;
  PPFcPattern = ^PFcPattern;
  PFcFontSet = ^TFcFontSet;
  TFcFontSet = record
    nfont: Integer;
    sfont: Integer;
    fonts: PPFcPattern;
  end;

  TFcInitLoadConfigAndFonts = function: PFcConfig; cdecl;
  TFcConfigDestroy = procedure(AConfig: PFcConfig); cdecl;
  TFcPatternCreate = function: PFcPattern; cdecl;
  TFcPatternDestroy = procedure(APattern: PFcPattern); cdecl;
  TFcObjectSetCreate = function: PFcObjectSet; cdecl;
  TFcObjectSetAdd = function(ASet: PFcObjectSet;
    const AObject: MarshaledAString): Integer; cdecl;
  TFcObjectSetDestroy = procedure(ASet: PFcObjectSet); cdecl;
  TFcFontList = function(AConfig: PFcConfig; APattern: PFcPattern;
    AObjectSet: PFcObjectSet): PFcFontSet; cdecl;
  TFcFontSetDestroy = procedure(ASet: PFcFontSet); cdecl;
  TFcPatternGetInteger = function(APattern: PFcPattern;
    const AObject: MarshaledAString; AIndex: Integer;
    out AValue: Integer): Integer; cdecl;
  TFcPatternGetBool = function(APattern: PFcPattern;
    const AObject: MarshaledAString; AIndex: Integer;
    out AValue: Integer): Integer; cdecl;
  TFcPatternGetString = function(APattern: PFcPattern;
    const AObject: MarshaledAString; AIndex: Integer;
    out AValue: PFcChar8): Integer; cdecl;
  TFcPatternAddString = function(APattern: PFcPattern;
    const AObject: MarshaledAString; AValue: PFcChar8): Integer; cdecl;
  TFcConfigSubstitute = function(AConfig: PFcConfig; APattern: PFcPattern;
    AKind: Integer): Integer; cdecl;
  TFcDefaultSubstitute = procedure(APattern: PFcPattern); cdecl;
  TFcFontMatch = function(AConfig: PFcConfig; APattern: PFcPattern;
    out AResult: Integer): PFcPattern; cdecl;
function LoadFontConfigSymbol(ALibrary: NativeUInt;
  const AName: MarshaledAString): Pointer;
begin
  Result := dlsym(ALibrary, AName);
end;

function GetLinuxDefaultMonospaceFontFamily: string;
const
  GenericMonospace: UTF8String = 'monospace';
var
  LibraryHandle: NativeUInt;
  FcInitLoadConfigAndFonts: TFcInitLoadConfigAndFonts;
  FcConfigDestroy: TFcConfigDestroy;
  FcPatternCreate: TFcPatternCreate;
  FcPatternDestroy: TFcPatternDestroy;
  FcPatternAddString: TFcPatternAddString;
  FcConfigSubstitute: TFcConfigSubstitute;
  FcDefaultSubstitute: TFcDefaultSubstitute;
  FcFontMatch: TFcFontMatch;
  FcPatternGetString: TFcPatternGetString;
  Config: PFcConfig;
  Pattern, Match: PFcPattern;
  Family: PFcChar8;
  MatchResult: Integer;
begin
  Result := '';
  LibraryHandle := dlopen(FontConfigLib, RTLD_LAZY or RTLD_LOCAL);
  if LibraryHandle = 0 then
    Exit;
  try
    FcInitLoadConfigAndFonts := TFcInitLoadConfigAndFonts(
      LoadFontConfigSymbol(LibraryHandle, 'FcInitLoadConfigAndFonts'));
    FcConfigDestroy := TFcConfigDestroy(
      LoadFontConfigSymbol(LibraryHandle, 'FcConfigDestroy'));
    FcPatternCreate := TFcPatternCreate(
      LoadFontConfigSymbol(LibraryHandle, 'FcPatternCreate'));
    FcPatternDestroy := TFcPatternDestroy(
      LoadFontConfigSymbol(LibraryHandle, 'FcPatternDestroy'));
    FcPatternAddString := TFcPatternAddString(
      LoadFontConfigSymbol(LibraryHandle, 'FcPatternAddString'));
    FcConfigSubstitute := TFcConfigSubstitute(
      LoadFontConfigSymbol(LibraryHandle, 'FcConfigSubstitute'));
    FcDefaultSubstitute := TFcDefaultSubstitute(
      LoadFontConfigSymbol(LibraryHandle, 'FcDefaultSubstitute'));
    FcFontMatch := TFcFontMatch(
      LoadFontConfigSymbol(LibraryHandle, 'FcFontMatch'));
    FcPatternGetString := TFcPatternGetString(
      LoadFontConfigSymbol(LibraryHandle, 'FcPatternGetString'));
    if not Assigned(FcInitLoadConfigAndFonts) or
      not Assigned(FcConfigDestroy) or not Assigned(FcPatternCreate) or
      not Assigned(FcPatternDestroy) or not Assigned(FcPatternAddString) or
      not Assigned(FcConfigSubstitute) or not Assigned(FcDefaultSubstitute) or
      not Assigned(FcFontMatch) or not Assigned(FcPatternGetString) then
      Exit;
    Config := FcInitLoadConfigAndFonts();
    if Config = nil then
      Exit;
    try
      Pattern := FcPatternCreate();
      if Pattern = nil then
        Exit;
      try
        if FcPatternAddString(Pattern, FC_FAMILY,
          PFcChar8(PAnsiChar(GenericMonospace))) = 0 then
          Exit;
        FcConfigSubstitute(Config, Pattern, FcMatchPattern);
        FcDefaultSubstitute(Pattern);
        Match := FcFontMatch(Config, Pattern, MatchResult);
        if Match = nil then
          Exit;
        try
          if FcPatternGetString(Match, FC_FAMILY, 0, Family) = FcResultMatch then
            Result := UTF8ToString(MarshaledAString(Family));
        finally
          FcPatternDestroy(Match);
        end;
      finally
        FcPatternDestroy(Pattern);
      end;
    finally
      FcConfigDestroy(Config);
    end;
  finally
    dlclose(LibraryHandle);
  end;
end;procedure GetLinuxMonospaceFontFamilies(const AList: TStrings);
var
  LibraryHandle: NativeUInt;
  FcInitLoadConfigAndFonts: TFcInitLoadConfigAndFonts;
  FcConfigDestroy: TFcConfigDestroy;
  FcPatternCreate: TFcPatternCreate;
  FcPatternDestroy: TFcPatternDestroy;
  FcObjectSetCreate: TFcObjectSetCreate;
  FcObjectSetAdd: TFcObjectSetAdd;
  FcObjectSetDestroy: TFcObjectSetDestroy;
  FcFontList: TFcFontList;
  FcFontSetDestroy: TFcFontSetDestroy;
  FcPatternGetInteger: TFcPatternGetInteger;
  FcPatternGetBool: TFcPatternGetBool;
  FcPatternGetString: TFcPatternGetString;
  Config: PFcConfig;
  Pattern: PFcPattern;
  ObjectSet: PFcObjectSet;
  FontSet: PFcFontSet;
  FontPattern: PFcPattern;
  Family, FontFormat: PFcChar8;
  Spacing, Scalable, OutlineFont, ColorFont: Integer;
  I: Integer;
  FontFormatName: string;
begin
  if AList = nil then
    Exit;

  LibraryHandle := dlopen(FontConfigLib, RTLD_LAZY or RTLD_LOCAL);
  if LibraryHandle = 0 then
    Exit;
  try
    FcInitLoadConfigAndFonts := TFcInitLoadConfigAndFonts(
      LoadFontConfigSymbol(LibraryHandle, 'FcInitLoadConfigAndFonts'));
    FcConfigDestroy := TFcConfigDestroy(
      LoadFontConfigSymbol(LibraryHandle, 'FcConfigDestroy'));
    FcPatternCreate := TFcPatternCreate(
      LoadFontConfigSymbol(LibraryHandle, 'FcPatternCreate'));
    FcPatternDestroy := TFcPatternDestroy(
      LoadFontConfigSymbol(LibraryHandle, 'FcPatternDestroy'));
    FcObjectSetCreate := TFcObjectSetCreate(
      LoadFontConfigSymbol(LibraryHandle, 'FcObjectSetCreate'));
    FcObjectSetAdd := TFcObjectSetAdd(
      LoadFontConfigSymbol(LibraryHandle, 'FcObjectSetAdd'));
    FcObjectSetDestroy := TFcObjectSetDestroy(
      LoadFontConfigSymbol(LibraryHandle, 'FcObjectSetDestroy'));
    FcFontList := TFcFontList(
      LoadFontConfigSymbol(LibraryHandle, 'FcFontList'));
    FcFontSetDestroy := TFcFontSetDestroy(
      LoadFontConfigSymbol(LibraryHandle, 'FcFontSetDestroy'));
    FcPatternGetInteger := TFcPatternGetInteger(
      LoadFontConfigSymbol(LibraryHandle, 'FcPatternGetInteger'));
    FcPatternGetBool := TFcPatternGetBool(
      LoadFontConfigSymbol(LibraryHandle, 'FcPatternGetBool'));
    FcPatternGetString := TFcPatternGetString(
      LoadFontConfigSymbol(LibraryHandle, 'FcPatternGetString'));

    if not Assigned(FcInitLoadConfigAndFonts) or
      not Assigned(FcConfigDestroy) or
      not Assigned(FcPatternCreate) or
      not Assigned(FcPatternDestroy) or
      not Assigned(FcObjectSetCreate) or
      not Assigned(FcObjectSetAdd) or
      not Assigned(FcObjectSetDestroy) or
      not Assigned(FcFontList) or
      not Assigned(FcFontSetDestroy) or
      not Assigned(FcPatternGetInteger) or
      not Assigned(FcPatternGetBool) or
      not Assigned(FcPatternGetString) then
      Exit;

    Config := FcInitLoadConfigAndFonts();
    if Config = nil then
      Exit;
    try
      Pattern := FcPatternCreate();
      ObjectSet := FcObjectSetCreate();
      try
        if (Pattern = nil) or (ObjectSet = nil) then
          Exit;

        FcObjectSetAdd(ObjectSet, FC_FAMILY);
        FcObjectSetAdd(ObjectSet, FC_SPACING);
        FcObjectSetAdd(ObjectSet, FC_SCALABLE);
        FcObjectSetAdd(ObjectSet, FC_OUTLINE);
        FcObjectSetAdd(ObjectSet, FC_COLOR);
        FcObjectSetAdd(ObjectSet, FC_FONTFORMAT);
        FontSet := FcFontList(Config, Pattern, ObjectSet);
        if FontSet = nil then
          Exit;
        try
          for I := 0 to FontSet^.nfont - 1 do
          begin
            FontPattern := FontSet^.fonts[I];
            if FcPatternGetInteger(FontPattern, FC_SPACING, 0, Spacing) <>
              FcResultMatch then
              Continue;
            if (Spacing <> FC_MONO) and (Spacing <> FC_DUAL) then
              Continue;
            if (FcPatternGetBool(FontPattern, FC_SCALABLE, 0, Scalable) <>
              FcResultMatch) or (Scalable = 0) then
              Continue;
            if (FcPatternGetBool(FontPattern, FC_OUTLINE, 0, OutlineFont) <>
              FcResultMatch) or (OutlineFont = 0) then
              Continue;
            ColorFont := 0;
            if (FcPatternGetBool(FontPattern, FC_COLOR, 0, ColorFont) =
              FcResultMatch) and (ColorFont <> 0) then
              Continue;
            if FcPatternGetString(FontPattern, FC_FONTFORMAT, 0, FontFormat) <>
              FcResultMatch then
              Continue;
            FontFormatName := UTF8ToString(MarshaledAString(FontFormat));
            if not SameText(FontFormatName, 'TrueType') and
              not SameText(FontFormatName, 'CFF') and
              not SameText(FontFormatName, 'CFF2') then
              Continue;
            if FcPatternGetString(FontPattern, FC_FAMILY, 0, Family) =
              FcResultMatch then
              AList.Add(UTF8ToString(MarshaledAString(Family)));
          end;
        finally
          FcFontSetDestroy(FontSet);
        end;
      finally
        if ObjectSet <> nil then
          FcObjectSetDestroy(ObjectSet);
        if Pattern <> nil then
          FcPatternDestroy(Pattern);
      end;
    finally
      FcConfigDestroy(Config);
    end;
  finally
    dlclose(LibraryHandle);
  end;
end;

end.
