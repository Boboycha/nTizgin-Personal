unit NTizgin.Platform.GtkBackend;

interface

implementation

{$IFDEF LINUX}
uses
  System.SysUtils, Posix.Stdlib, Posix.Dlfcn;

type
  TXInitThreads = function: Integer; cdecl;

var
  X11Library: NativeUInt;

procedure ConfigureXlibThreads;
var
  InitThreads: TXInitThreads;
begin
  X11Library := dlopen(MarshaledAString(UTF8String('libX11.so.6')),
    RTLD_LAZY or RTLD_LOCAL);
  if X11Library = 0 then
    Exit;
  InitThreads := TXInitThreads(dlsym(X11Library,
    MarshaledAString(UTF8String('XInitThreads'))));
  if Assigned(InitThreads) then
    InitThreads;
end;

procedure ConfigureGtkBackend;
var
  Name, Value: UTF8String;
begin
  if GetEnvironmentVariable('GDK_BACKEND') <> '' then
    Exit;
  Name := UTF8String('GDK_BACKEND');
  Value := UTF8String('x11');
  setenv(PAnsiChar(Name), PAnsiChar(Value), 0);
end;

initialization
  ConfigureXlibThreads;
  ConfigureGtkBackend;

finalization
  if X11Library <> 0 then
    dlclose(X11Library);
{$ENDIF}

end.
