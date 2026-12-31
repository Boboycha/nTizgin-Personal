unit NTizgin.Platform.WebRenderer;

interface

uses Aelita.WebView.Rendering;

function DesktopWebRenderer: TWebRenderer;

implementation

uses System.SysUtils;

var
  Probed: Boolean;
  Renderer: TWebRenderer;

{$IFDEF LINUX}
// Probe the GTK display used by the Linux browser, preserving FMX's context.
function ProbeRenderer: TWebRenderer;
var
  Gdk, GL, Obj: THandle;
  Root, Current: function: Pointer; cdecl;
  CreateContext: function(Window, Error: Pointer): Pointer; cdecl;
  Realize: function(Context, Error: Pointer): Integer; cdecl;
  MakeCurrent, Unref: procedure(P: Pointer); cdecl;
  ClearCurrent: procedure; cdecl;
  GetString: function(Name: Cardinal): PAnsiChar; cdecl;
  Prev, Context, Window: Pointer;
  S: PAnsiChar;
begin
  Result := wgrUnknown;
  Gdk := LoadLibrary('libgdk-3.so.0');
  GL := LoadLibrary('libGL.so.1');
  Obj := LoadLibrary('libgobject-2.0.so.0');
  try
    if (Gdk = 0) or (GL = 0) or (Obj = 0) then Exit;
    Root := GetProcAddress(Gdk, 'gdk_get_default_root_window');
    Current := GetProcAddress(Gdk, 'gdk_gl_context_get_current');
    CreateContext := GetProcAddress(Gdk, 'gdk_window_create_gl_context');
    Realize := GetProcAddress(Gdk, 'gdk_gl_context_realize');
    MakeCurrent := GetProcAddress(Gdk, 'gdk_gl_context_make_current');
    ClearCurrent := GetProcAddress(Gdk, 'gdk_gl_context_clear_current');
    GetString := GetProcAddress(GL, 'glGetString');
    Unref := GetProcAddress(Obj, 'g_object_unref');
    if not (Assigned(Root) and Assigned(Current) and Assigned(CreateContext)
      and Assigned(Realize) and Assigned(MakeCurrent) and Assigned(ClearCurrent)
      and Assigned(GetString) and Assigned(Unref)) then Exit;
    Window := Root();
    if Window = nil then Exit;
    Prev := Current();
    Context := CreateContext(Window, nil);
    if Context = nil then Exit;
    try
      if Realize(Context, nil) = 0 then Exit;
      try
        MakeCurrent(Context);
        if Current() <> Context then Exit;
        S := GetString($1F01); // GL_RENDERER
        if S <> nil then Result := ClassifyWebRenderer(UTF8ToString(S));
      finally
        if Prev <> nil then MakeCurrent(Prev) else ClearCurrent;
      end;
    finally
      Unref(Context);
    end;
  finally
    if Obj <> 0 then FreeLibrary(Obj);
    if GL <> 0 then FreeLibrary(GL);
    if Gdk <> 0 then FreeLibrary(Gdk);
  end;
end;
{$ENDIF}

function DesktopWebRenderer: TWebRenderer;
begin
  if not Probed then
  begin
    Probed := True;
    {$IFDEF LINUX}
    Renderer := ProbeRenderer;
    {$ENDIF}
  end;
  Result := Renderer;
end;

end.
