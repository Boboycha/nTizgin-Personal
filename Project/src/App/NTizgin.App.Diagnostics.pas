unit NTizgin.App.Diagnostics;

interface

uses System.SysUtils;

type
  TDiagnosticEvent = (duStartup, duMain, duDocuments,
    duServers,
    duScripts, duFiles, duSettings, duOtherPane,
    duSuggestions, duPopup, duShutdown,
    duLoginOpen, duLoginBegin, duLoginEnd, duKeyBegin, duKeyEnd,
    duTabFocusBegin, duTabFocusEnd, duRunEnd, duDestroyBegin, duDestroyEnd,
    duDatabaseClose, duAuthClose);

procedure StartDiagnostics;
procedure StopDiagnostics;
procedure TraceUI(Event: TDiagnosticEvent);
procedure ReportFocus(Control: TObject);
procedure ReportStartupError(E: Exception);
function HasPendingDiagnostics: Boolean;
procedure OfferDiagnostics;
procedure ShowDiagnostics;

implementation

uses
  System.Classes, System.IOUtils, System.Types, System.UITypes, System.Generics.Collections,
{$IFDEF MSWINDOWS}
  Winapi.Windows, Winapi.PsAPI,
{$ELSE}
  Posix.Dlfcn,
{$ENDIF}
  FMX.Forms, FMX.Types, FMX.Controls, FMX.Memo, FMX.StdCtrls,
  FMX.DialogService.Sync, NTizgin.App.Paths, NTizgin.App.Update, NTizgin.App.Language;

const
  EventNames: array[TDiagnosticEvent] of string = (
    'Startup', 'Main.Show', 'Workspace',
    'Servers', 'Scripts',
    'SFTP', 'Settings', 'OtherPane',
    'Search.Suggestions', 'Search.Popup', 'Shutdown',
    'Login.Open', 'Login.Begin', 'Login.End', 'Key.Begin', 'Key.End',
    'Tab.Focus.Begin', 'Tab.Focus.End', 'Run.End', 'Destroy.Begin', 'Destroy.End',
    'Database.Close', 'Auth.Close');
  SessionEnd = 'Session=closed';
  MaxEvents = 50;
  MaxReports = 10;
  MaxBytes = 32768;
  Signature = 'nTizgin diagnostic v1';
  InvalidFile = System.SysUtils.INVALID_HANDLE_VALUE;

type
  TFrames = record
    Count: Integer;
    PC: array[0..31] of Pointer;
  end;
  PFrames = ^TFrames;

  TReporter = class
  private
    Folder, Session, Header, LastFocus, Pane: string;
    Handle: THandle;
    History: TStringList;
    SnapshotBytes: Integer;
    Pending, Busy: Boolean;
    Previous: FMX.Forms.TExceptionEvent;
    procedure Recover;
    procedure TrimReports;
    procedure RecordEvent(const Name: string);
    procedure SaveError(E: Exception; const Source: string);
    procedure HandleError(Sender: TObject; E: Exception);
    function Reports: TArray<string>;
  end;

var
  Reporter: TReporter;
  OwnStackHook: Boolean;

{$IFDEF MSWINDOWS}
function CaptureFrames(Skip, Count: Cardinal; Frames, Hash: Pointer): Word; stdcall;
  external 'kernel32.dll' name 'RtlCaptureStackBackTrace';
{$ELSE}
const
{$IFDEF MACOS}
  NativeLib = '/usr/lib/libSystem.B.dylib';
{$ELSE}
  NativeLib = 'libc.so.6';
{$ENDIF}
function Backtrace(Frames: Pointer; Count: Integer): Integer; cdecl;
  external NativeLib name 'backtrace';
function ResourceUsage(Who: Integer; Usage: Pointer): Integer; cdecl;
  external NativeLib name 'getrusage';
{$ENDIF}

function MemorySample: string;
{$IFDEF MSWINDOWS}
var
  M: PROCESS_MEMORY_COUNTERS;
begin
  Result := '';
  if GetProcessMemoryInfo(GetCurrentProcess, @M, SizeOf(M)) then
    Result := 'Peak RSS KiB=' + UIntToStr(M.PeakWorkingSetSize div 1024);
{$ELSE}
var
  // 64-bit rusage starts with two timevals followed by ru_maxrss.
  Usage: array[0..31] of Int64;
begin
  Result := '';
  if ResourceUsage(0, @Usage) = 0 then
  begin
{$IFDEF MACOS}
    Usage[4] := Usage[4] div 1024;
{$ENDIF}
    Result := 'Peak RSS KiB=' + IntToStr(Usage[4]);
  end;
{$ENDIF}
end;

function DescribePC(PC: Pointer): string;
var
  Base: NativeUInt;
  ModuleName: string;
{$IFDEF MSWINDOWS}
  Page: TMemoryBasicInformation;
  Buffer: array[0..511] of Char;
{$ELSE}
  Info: dl_info;
{$ENDIF}
begin
  Result := 'unknown';
  if PC = nil then Exit;
{$IFDEF MSWINDOWS}
  if VirtualQuery(PC, Page, SizeOf(Page)) = 0 then Exit;
  Base := NativeUInt(Page.AllocationBase);
  if GetModuleFileName(HMODULE(Base), Buffer, Length(Buffer)) = 0 then Exit;
  ModuleName := ExtractFileName(Buffer);
{$ELSE}
  if dladdr(NativeUInt(PC), Info) = 0 then Exit;
  Base := NativeUInt(Info.dli_fbase);
  ModuleName := ExtractFileName(UTF8ToString(Info.dli_fname));
{$ENDIF}
  Result := Copy(ModuleName, 1, 100) + '+0x' + IntToHex(NativeUInt(PC) - Base, 8);
end;

threadvar
  Capturing: Boolean;

// The RTL calls this before unwinding. Resolve offsets only for reported errors.
function CollectFrames(P: System.PExceptionRecord): Pointer;
var
  Frames: TFrames;
begin
  Result := nil;
  if Capturing then Exit;
  Capturing := True;
  try
    try
{$IFDEF MSWINDOWS}
      Frames.Count := CaptureFrames(1, Length(Frames.PC), @Frames.PC, nil);
{$ELSE}
      Frames.Count := Backtrace(@Frames.PC, Length(Frames.PC));
{$ENDIF}
      if Frames.Count > 0 then
      begin
        GetMem(Result, SizeOf(Frames));
        PFrames(Result)^ := Frames;
      end;
    except
      Result := nil;
    end;
  finally
    Capturing := False;
  end;
end;

procedure ReleaseFrames(Data: Pointer);
begin
  FreeMem(Data);
end;

function FormatFrames(Data: Pointer): string;
begin
  Result := '';
  if Data <> nil then
    for var I := 0 to PFrames(Data).Count - 1 do
      Result := Result + DescribePC(PFrames(Data).PC[I]) + sLineBreak;
end;

function Stamp: string;
begin
  Result := FormatDateTime('yyyymmdd-hhnnss-zzz', Now);
end;

function FileId: string;
begin
  Result := Stamp + '-' + TGUID.NewGuid.ToString;
end;

function ReadReport(H: THandle): string;
var
  Data: TBytes;
begin
  Result := '';
  SetLength(Data, MaxBytes);
  var N := FileRead(H, Data, 0, Length(Data));
  if N > 0 then
    Result := TEncoding.UTF8.GetString(Data, 0, N).TrimRight;
  if not Result.StartsWith(Signature) then Result := '';
end;

function WriteReport(H: THandle; const Text: string; Minimum: Integer = 0): Integer;
begin
  var Data := TEncoding.UTF8.GetBytes(Text);
  // Erase the tail of a longer previous snapshot, measured in UTF-8 bytes.
  Result := Length(Data);
  if Result < Minimum then
  begin
    SetLength(Data, Minimum);
    FillChar(Data[Result], Minimum - Result, Ord(' '));
    Result := Minimum;
  end;
  if (Length(Data) > MaxBytes) or (FileSeek(H, 0, 0) <> 0) or
    (FileWrite(H, Data, 0, Length(Data)) <> Length(Data)) then
    raise EWriteError.Create('Diagnostics');
end;

procedure SaveFile(const Path, Text: string);
begin
  var H := FileCreate(Path, fmExclusive or fmShareExclusive, $180); // 0600
  if H = InvalidFile then raise EWriteError.Create('Report file');
  try
    WriteReport(H, Text);
  finally
    FileClose(H);
  end;
end;

function TReporter.Reports: TArray<string>;
begin
  Result := TDirectory.GetFiles(Folder, 'report-*.txt');
  TArray.Sort<string>(Result);
end;

procedure TReporter.TrimReports;
begin
  var Files := Reports;
  for var I := 0 to Length(Files) - MaxReports - 1 do
    System.SysUtils.DeleteFile(Files[I]);
end;

procedure TReporter.Recover;
begin
  // An exclusive handle stays locked for the life of each running instance.
  for var Path in TDirectory.GetFiles(Folder, 'session-*.running') do
  begin
    if TFileAttribute.faSymLink in TFile.GetAttributes(Path) then Continue;
    var H := FileOpen(Path, fmOpenReadWrite or fmShareExclusive);
    if H = InvalidFile then Continue;
    var Text := '';
    try
      Text := ReadReport(H);
      if (Text <> '') and not Text.EndsWith(sLineBreak + SessionEnd) then
      begin
        SaveFile(TPath.Combine(Folder, 'report-' + FileId + '.txt'), Text +
          sLineBreak + 'Unexpected exit (cause unknown)' + sLineBreak);
        Pending := True;
      end;
    finally
      FileClose(H);
    end;
    if Text <> '' then System.SysUtils.DeleteFile(Path);
  end;
  TrimReports;
end;

procedure TReporter.RecordEvent(const Name: string);
begin
  if (Handle = InvalidFile) or Busy or (TThread.CurrentThread.ThreadID <> MainThreadID) then Exit;
  try
    if History.Count >= MaxEvents then History.Delete(0);
    History.Add(FormatDateTime('hh:nn:ss.zzz', Now) + ' ' + Name);
    var Text := Header + 'Pane=' + Pane + ' Focus=' + LastFocus +
      sLineBreak + MemorySample + sLineBreak + History.Text;
    if Name = EventNames[duShutdown] then Text := Text + SessionEnd;
    SnapshotBytes := WriteReport(Handle, Text, SnapshotBytes);
  except
    // Diagnostics must never interrupt UI interaction.
  end;
end;

procedure TReporter.SaveError(E: Exception; const Source: string);
begin
  if Busy or (E is EAbort) or (E is EOutOfMemory) then Exit;
  Busy := True;
  try
    try
      var Text := Header + Source + ' ' + E.ClassName + ' at ' + DescribePC(ExceptAddr) +
        sLineBreak + 'Time=' + Stamp + sLineBreak + 'Pane=' + Pane + ' Focus=' +
        LastFocus + sLineBreak + MemorySample + sLineBreak;
      if OwnStackHook then Text := Text + E.StackTrace;
      SaveFile(TPath.Combine(Folder, 'report-' + FileId + '.txt'), Text + History.Text);
      TrimReports;
    except
      // Keep the original exception and its normal FMX handling.
    end;
  finally
    Busy := False;
  end;
end;

procedure TReporter.HandleError(Sender: TObject; E: Exception);
begin
  SaveError(E, 'FMX');
  if Assigned(Previous) then Previous(Sender, E)
  else Application.ShowException(E);
end;

procedure TraceUI(Event: TDiagnosticEvent);
begin
  if Reporter = nil then Exit;
  if Event in [duStartup..duOtherPane] then Reporter.Pane := EventNames[Event];
  Reporter.RecordEvent(EventNames[Event]);
end;

procedure ReportFocus(Control: TObject);
begin
  if (Reporter = nil) or (Control = nil) then Exit;
  Reporter.LastFocus := Control.ClassName;
  Reporter.RecordEvent('Focus ' + Reporter.LastFocus);
end;

procedure ReportStartupError(E: Exception);
begin
  if Reporter <> nil then Reporter.SaveError(E, 'Startup');
end;

function HasPendingDiagnostics: Boolean;
begin
  Result := Assigned(Reporter) and Reporter.Pending;
end;

procedure ShowDiagnostics;
begin
  if Reporter = nil then
  begin
    TDialogServiceSync.ShowMessage(UiText('Диагностика недоступна'));
    Exit;
  end;
  var Files := Reporter.Reports;
  if Length(Files) = 0 then
  begin
    TDialogServiceSync.ShowMessage(UiText('Нет отчётов об ошибках'));
    Exit;
  end;
  var View := TForm.CreateNew(nil);
  try
    View.Caption := UiText('Отчёты об ошибках');
    View.Position := TFormPosition.MainFormCenter;
    View.Width := 680;
    View.Height := 480;
    View.Padding.Rect := RectF(12,12,12,12);
    var CloseButton := TButton.Create(View);
    CloseButton.Parent := View;
    CloseButton.Align := TAlignLayout.Bottom;
    CloseButton.Height := 36;
    CloseButton.Text := UiText('Закрыть');
    CloseButton.ModalResult := mrOK;
    var LabelPath := TLabel.Create(View);
    LabelPath.Parent := View;
    LabelPath.Align := TAlignLayout.Top;
    LabelPath.Height := 44;
    LabelPath.WordWrap := True;
    LabelPath.Text := Reporter.Folder;
    var Body := TMemo.Create(View);
    Body.Parent := View;
    Body.Align := TAlignLayout.Client;
    Body.ReadOnly := True;
    for var I := High(Files) downto 0 do
    begin
      if TFileAttribute.faSymLink in TFile.GetAttributes(Files[I]) then Continue;
      var H := FileOpen(Files[I], fmOpenRead or fmShareDenyNone);
      if H = InvalidFile then Continue;
      try
        Body.Lines.Add(ReadReport(H) + sLineBreak);
      finally
        FileClose(H);
      end;
    end;
    Body.SelStart := 0;
    View.ShowModal;
    if Assigned(Reporter) then Reporter.Pending := False;
  finally
    View.Free;
  end;
end;

procedure OfferDiagnostics;
begin
  if not HasPendingDiagnostics then Exit;
  Reporter.Pending := False;
  try
    if TDialogServiceSync.MessageDialog(UiText('Прошлый сеанс завершился неожиданно. Открыть локальный отчёт?'),
      TMsgDlgType.mtConfirmation, [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo],
      TMsgDlgBtn.mbNo, 0) = mrYes then ShowDiagnostics;
  except
    // A report viewer error must not interrupt startup.
  end;
end;

procedure StopDiagnostics;
begin
  if Reporter = nil then Exit;
  TraceUI(duShutdown);
  Application.OnException := Reporter.Previous;
  if Reporter.Handle <> InvalidFile then
  begin
    try
      if System.SysUtils.GetEnvironmentVariable('NTIZGIN_TRACE_SHUTDOWN') = '1' then
      begin
        SaveFile(TPath.Combine(Reporter.Folder, 'shutdown-' + FileId + '.txt'),
          Reporter.Header + Reporter.History.Text);
        var Files := TDirectory.GetFiles(Reporter.Folder, 'shutdown-*.txt');
        TArray.Sort<string>(Files);
        for var I := 0 to Length(Files) - 4 do
          System.SysUtils.DeleteFile(Files[I]);
      end;
    except
      // Optional tracing must never block closing the session.
    end;
    FileClose(Reporter.Handle);
    System.SysUtils.DeleteFile(Reporter.Session);
  end;
  Reporter.History.Free;
  FreeAndNil(Reporter);
end;

procedure StartDiagnostics;
begin
  if Reporter <> nil then Exit;
  try
    Reporter := TReporter.Create;
    Reporter.Handle := InvalidFile;
    Reporter.Previous := Application.OnException;
    Reporter.Folder := NTizginDataSubdir('diagnostics');
    Reporter.History := TStringList.Create;
    try
      Reporter.Recover;
    except
      // Unreadable reports must not prevent a fresh session.
    end;
    Reporter.Session := TPath.Combine(Reporter.Folder, 'session-' + FileId + '.running');
    Reporter.Handle := FileCreate(Reporter.Session, fmExclusive or fmShareExclusive, $180);
    if Reporter.Handle = InvalidFile then
    begin
      StopDiagnostics;
      Exit;
    end;
    var Platform := TOSVersion.ToString;
{$IFDEF CPUARM64}
    Platform := Platform + ' arm64';
{$ELSE}
    Platform := Platform + ' x86_64';
{$ENDIF}
{$IFDEF LINUX}
    if GetEnvironmentVariable('WAYLAND_DISPLAY') <> '' then
      Platform := Platform + ' Wayland session'
    else if GetEnvironmentVariable('DISPLAY') <> '' then
      Platform := Platform + ' X11 session';
    if GetEnvironmentVariable('GDK_BACKEND') = 'x11' then Platform := Platform + ' GTK=X11'
    else if GetEnvironmentVariable('GDK_BACKEND') = 'wayland' then Platform := Platform + ' GTK=Wayland';
{$ENDIF}
    Reporter.Header := Signature + sLineBreak + 'nTizgin ' + NTIZGIN_APP_VERSION +
      ' ' + Platform + sLineBreak + 'Started=' + Stamp + sLineBreak;
    if not Assigned(Exception.GetExceptionStackInfoProc) and
       not Assigned(Exception.GetStackInfoStringProc) and
       not Assigned(Exception.CleanUpStackInfoProc) then
    begin
      Exception.CleanUpStackInfoProc := ReleaseFrames;
      Exception.GetStackInfoStringProc := FormatFrames;
      Exception.GetExceptionStackInfoProc := CollectFrames;
      OwnStackHook := True;
    end;
    Application.OnException := Reporter.HandleError;
    TraceUI(duStartup);
  except
    StopDiagnostics;
  end;
end;

end.
