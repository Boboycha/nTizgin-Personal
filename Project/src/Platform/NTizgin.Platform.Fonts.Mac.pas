unit NTizgin.Platform.Fonts.Mac;

interface

uses
  System.Classes;

procedure GetMacMonospaceFontFamilies(const AList: TStrings);

implementation

uses
  System.SysUtils,
  Macapi.CoreFoundation,
  Macapi.CocoaTypes,
  Macapi.CoreText,
  Macapi.Foundation;

procedure GetMacMonospaceFontFamilies(const AList: TStrings);
var
  Families: CFArrayRef;
  FamilyRef: CFStringRef;
  Font: CTFontRef;
  I: CFIndex;
  FamilyName: string;
begin
  if AList = nil then
    Exit;

  Families := CTFontManagerCopyAvailableFontFamilyNames;
  if Families = nil then
    Exit;
  try
    for I := 0 to CFArrayGetCount(Families) - 1 do
    begin
      FamilyRef := CFStringRef(CFArrayGetValueAtIndex(Families, I));
      Font := CTFontCreateWithName(FamilyRef, 12, nil);
      if Font = nil then
        Continue;
      try
        if (CTFontGetSymbolicTraits(Font) and kCTFontMonoSpaceTrait) = 0 then
          Continue;
        FamilyName := UTF8ToString(TNSString.Wrap(FamilyRef).UTF8String);
        if FamilyName <> '' then
          AList.Add(FamilyName);
      finally
        CFRelease(Font);
      end;
    end;
  finally
    CFRelease(Families);
  end;
end;

end.
