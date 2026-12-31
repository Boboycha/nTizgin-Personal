unit NTizgin.Scripts.ShellCheck;

interface

function RunShellCheck(const Body: string): string;

implementation

uses
  System.SysUtils, System.Classes, System.Diagnostics, System.JSON,
{$IFDEF MSWINDOWS}
  Winapi.Windows;
{$ELSE}
  Posix.Base, Posix.Errno, Posix.Unistd, Posix.SysSocket, Posix.SysWait,
  Posix.Signal, Posix.Fcntl;
{$ENDIF}

const
  MaxInput = 1024 * 1024;
  MaxOutput = 4 * 1024 * 1024;
  TimeoutMS = 10000;

type
  EShellCheck = class(Exception);
  TBuffer = array[0..16383] of Byte;

procedure Check(OK: Boolean);
begin
  if not OK then
    raise EShellCheck.Create('Не удалось запустить ShellCheck или получить результат.');
end;

procedure CheckTime(const Watch: TStopwatch);
begin
  if Watch.ElapsedMilliseconds >= TimeoutMS then
    raise EShellCheck.Create('Превышено время ожидания ShellCheck (10 с).');
end;

procedure AppendOutput(Output: TMemoryStream; const Buffer: TBuffer; Count: Integer);
begin
  if Output.Size + Count > MaxOutput then
    raise EShellCheck.Create('Ответ ShellCheck превышает 4 МиБ.');
  Output.WriteBuffer(Buffer, Count);
end;

function FindTool: string;
begin
{$IFDEF MSWINDOWS}
  Result := ExtractFilePath(ParamStr(0)) + 'shellcheck.exe';
  if not FileExists(Result) then
    Result := 'C:\Program Files\ShellCheck\shellcheck.exe';
{$ELSEIF Defined(MACOS)}
  Result := ExtractFilePath(ParamStr(0)) + 'shellcheck';
  if not FileExists(Result) then
    Result := '/opt/homebrew/bin/shellcheck';
  if not FileExists(Result) then
    Result := '/usr/local/bin/shellcheck';
{$ELSE}
  Result := '/opt/ntizgin/shellcheck';
  if not FileExists(Result) then
    Result := '/usr/bin/shellcheck';
  if not FileExists(Result) then
    Result := '/usr/local/bin/shellcheck';
{$ENDIF}
  if not FileExists(Result) then
    raise EShellCheck.Create('ShellCheck не найден. Локальная проверка недоступна.');
end;

{$IFDEF MSWINDOWS}
procedure CloseHandleOnce(var H: THandle);
begin
  if (H <> 0) and (H <> INVALID_HANDLE_VALUE) then
    CloseHandle(H);
  H := 0;
end;

function StartTool(const Path: string; StdIn, StdOut, StdErr: THandle): THandle;
const
  HandleList = $00020002;
  ExtendedStartup = $00080000;
var
  SI: record
    Info: TStartupInfo;
    Attributes: PProcThreadAttributeList;
  end;
  PI: TProcessInformation;
  Handles: array[0..2] of THandle;
  Size: NativeUInt;
  Cmd, Env: string;
  WinDir: array[0..MAX_PATH] of Char;
  N: DWORD;
begin
  N := GetWindowsDirectory(WinDir, Length(WinDir));
  Check((N > 0) and (N < DWORD(Length(WinDir))));
  // Do not inherit SHELLCHECK_OPTS or the application's environment.
  Env := 'SystemRoot=' + string(WinDir) + #0#0;
  Cmd := '"' + Path + '" --norc --format=json1 --shell=bash -';
  UniqueString(Cmd);
  FillChar(SI, SizeOf(SI), 0);
  SI.Info.cb := SizeOf(SI);
  SI.Info.dwFlags := STARTF_USESTDHANDLES;
  SI.Info.hStdInput := StdIn;
  SI.Info.hStdOutput := StdOut;
  SI.Info.hStdError := StdErr;
  Handles[0] := StdIn;
  Handles[1] := StdOut;
  Handles[2] := StdErr;
  Size := 0;
  InitializeProcThreadAttributeList(nil, 1, 0, Size);
  Check(Size > 0);
  GetMem(SI.Attributes, Size);
  try
    Check(InitializeProcThreadAttributeList(SI.Attributes, 1, 0, Size));
    try
      // Win32 requires a null return-size pointer for this input attribute.
      // The Delphi declaration exposes it as a var parameter.
      Check(UpdateProcThreadAttribute(SI.Attributes, 0, HandleList, @Handles,
        SizeOf(Handles), nil, PNativeUInt(nil)^));
      Check(CreateProcessW(PChar(Path), PChar(Cmd), nil, nil, True,
        ExtendedStartup or CREATE_NO_WINDOW or CREATE_UNICODE_ENVIRONMENT,
        PChar(Env), PChar(ExtractFilePath(Path)), SI.Info, PI));
      CloseHandle(PI.hThread);
      Result := PI.hProcess;
    finally
      DeleteProcThreadAttributeList(SI.Attributes);
    end;
  finally
    FreeMem(SI.Attributes);
  end;
end;

// Pipe writes may block when the child is not reading. The monitoring
// thread can terminate the child, releasing the only remaining reader.
type
  TInputWriter = class(TThread)
  protected
    procedure Execute; override;
  public
    Pipe: THandle;
    Data: TBytes;
    Complete: Boolean;
  end;

procedure TInputWriter.Execute;
var
  Written: DWORD;
begin
  try
    if Length(Data) = 0 then
      Complete := True
    else
      Complete := WriteFile(Pipe, Data[0], Length(Data), Written, nil) and
        (Written = DWORD(Length(Data)));
  finally
    CloseHandleOnce(Pipe);
  end;
end;

procedure ExecuteTool(const Path: string; const Input: TBytes; Output: TMemoryStream);
var
  SA: TSecurityAttributes;
  InR, InW, OutR, OutW, NullHandle, Proc: THandle;
  Available, Count, Code, State: DWORD;
  Writer: TInputWriter;
  Buffer: TBuffer;
begin
  InR := 0;
  InW := 0;
  OutR := 0;
  OutW := 0;
  NullHandle := 0;
  Proc := 0;
  Writer := nil;
  SA.nLength := SizeOf(SA);
  SA.bInheritHandle := True;
  SA.lpSecurityDescriptor := nil;
  var Watch := TStopwatch.StartNew;
  try
    Check(CreatePipe(InR, InW, @SA, 65536));
    Check(CreatePipe(OutR, OutW, @SA, 65536));
    NullHandle := CreateFile('NUL', GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE,
      @SA, OPEN_EXISTING, 0, 0);
    Check(NullHandle <> INVALID_HANDLE_VALUE);
    Proc := StartTool(Path, InR, OutW, NullHandle);
    CloseHandleOnce(OutW);
    CloseHandleOnce(InR);
    Writer := TInputWriter.Create(True);
    Writer.Data := Input;
    Writer.Pipe := InW;
    Writer.Start;
    InW := 0;
    repeat
      CheckTime(Watch);
      State := WaitForSingleObject(Proc, 0);
      Check(State <> WAIT_FAILED);
      if not PeekNamedPipe(OutR, nil, 0, nil, @Available, nil) then
      begin
        Check(GetLastError = ERROR_BROKEN_PIPE);
        Available := 0;
      end;
      if Available > 0 then
      begin
        if Available > SizeOf(Buffer) then
          Available := SizeOf(Buffer);
        Check(ReadFile(OutR, Buffer, Available, Count, nil) and (Count > 0));
        AppendOutput(Output, Buffer, Count);
      end
      else if State = WAIT_OBJECT_0 then
        Break
      else
        Sleep(1);
    until False;
    Check(GetExitCodeProcess(Proc, Code) and (Code <= 1));
    Writer.WaitFor;
    Check(Writer.Complete);
  finally
    if (Proc <> 0) and (WaitForSingleObject(Proc, 0) = WAIT_TIMEOUT) then
      TerminateProcess(Proc, 2);
    Writer.Free;
    CloseHandleOnce(Proc);
    CloseHandleOnce(InR);
    CloseHandleOnce(InW);
    CloseHandleOnce(OutR);
    CloseHandleOnce(OutW);
    CloseHandleOnce(NullHandle);
  end;
end;
{$ELSE}
// Darwin uses a pointer and glibc a small inline structure. Only libc
// accesses the opaque file actions, which require pointer alignment.
type
  TFileActions = array[0..31] of NativeUInt;

function ActionsInit(var A: TFileActions): Integer; cdecl;
  external libc name _PU + 'posix_spawn_file_actions_init';
function ActionsDone(var A: TFileActions): Integer; cdecl;
  external libc name _PU + 'posix_spawn_file_actions_destroy';
function AddDup(var A: TFileActions; Source, Dest: Integer): Integer; cdecl;
  external libc name _PU + 'posix_spawn_file_actions_adddup2';
function AddClose(var A: TFileActions; FD: Integer): Integer; cdecl;
  external libc name _PU + 'posix_spawn_file_actions_addclose';
function AddOpen(var A: TFileActions; FD: Integer; Path: PAnsiChar;
  Flags, Mode: Integer): Integer; cdecl;
  external libc name _PU + 'posix_spawn_file_actions_addopen';
function Spawn(var PID: Integer; Path: PAnsiChar; var A: TFileActions;
  Attr, Args, Env: Pointer): Integer; cdecl;
  external libc name _PU + 'posix_spawn';

function StartTool(const Path: string; ParentFD, ChildFD: Integer): Integer;
var
  A: TFileActions;
  Args: array[0..5] of PAnsiChar;
  Env: array[0..1] of PAnsiChar;
  Exe: UTF8String;
begin
  Exe := UTF8String(Path);
  Args[0] := PAnsiChar(Exe);
  Args[1] := '--norc';
  Args[2] := '--format=json1';
  Args[3] := '--shell=bash';
  Args[4] := '-';
  Args[5] := nil;
{$IFDEF MACOS}
  Env[0] := 'LC_ALL=en_US.UTF-8';
{$ELSE}
  Env[0] := 'LC_ALL=C.UTF-8';
{$ENDIF}
  Env[1] := nil;
  Check(ActionsInit(A) = 0);
  try
    Check(AddClose(A, ParentFD) = 0);
    Check(AddDup(A, ChildFD, 0) = 0);
    Check(AddDup(A, ChildFD, 1) = 0);
    Check(AddClose(A, ChildFD) = 0);
    Check(AddOpen(A, 2, '/dev/null', O_WRONLY, 0) = 0);
    Check(Spawn(Result, Args[0], A, nil, @Args, @Env) = 0);
  finally
    ActionsDone(A);
  end;
end;

function RetryIO: Boolean;
begin
  var E := errno;
  Result := (E = EAGAIN) or (E = EINTR) or (E = EWOULDBLOCK);
end;

procedure ExecuteTool(const Path: string; const Input: TBytes; Output: TMemoryStream);
const
{$IFDEF MACOS}
  SendFlags = MSG_DONTWAIT;
  SocketType = SOCK_STREAM;
{$ELSE}
  SendFlags = MSG_DONTWAIT or MSG_NOSIGNAL;
  SocketType = SOCK_STREAM or SOCK_CLOEXEC;
{$ENDIF}
var
  FD: array[0..1] of Integer;
  PID, Status, Sent, N: Integer;
  Buffer: TBuffer;
  Closed, Progress: Boolean;
begin
  var Watch := TStopwatch.StartNew;
  Check(socketpair(AF_UNIX, SocketType, 0, @FD[0]) = 0);
  PID := 0;
  try
    Check((FD[0] > 2) and (FD[1] > 2));
{$IFDEF MACOS}
    var One: Integer := 1;
    Check(setsockopt(FD[0], SOL_SOCKET, SO_NOSIGPIPE, One, SizeOf(One)) = 0);
    Check(fcntl(FD[0], F_SETFD, FD_CLOEXEC) = 0);
    Check(fcntl(FD[1], F_SETFD, FD_CLOEXEC) = 0);
{$ENDIF}
    PID := StartTool(Path, FD[0], FD[1]);
    Posix.Unistd.__close(FD[1]);
    FD[1] := -1;
    Sent := 0;
    Closed := False;
    // A local full-duplex socket allows concurrent stdin and stdout without
    // fork, a shell, temporary files or a blocking writer thread.
    repeat
      CheckTime(Watch);
      Progress := False;
      if Sent < Length(Input) then
      begin
        N := send(FD[0], Input[Sent], Length(Input) - Sent, SendFlags);
        if N > 0 then
        begin
          Inc(Sent, N);
          Progress := True;
        end
        else
          Check((N < 0) and RetryIO);
      end;
      if not Closed and (Sent = Length(Input)) then
      begin
        Check(shutdown(FD[0], SHUT_WR) = 0);
        Closed := True;
      end;
      N := recv(FD[0], Buffer, SizeOf(Buffer), MSG_DONTWAIT);
      if N > 0 then
      begin
        AppendOutput(Output, Buffer, N);
        Progress := True;
      end
      else if N < 0 then
        Check(RetryIO)
      else
      begin
        N := waitpid(PID, @Status, WNOHANG);
        if N = PID then
        begin
          PID := 0;
          Check(Closed and ((Status = 0) or (Status = 256)));
          Break;
        end;
        if (N < 0) and (errno <> EINTR) then
        begin
          PID := 0;
          Check(False);
        end;
      end;
      if not Progress then
        Sleep(2);
    until False;
  finally
    Posix.Unistd.__close(FD[0]);
    if FD[1] >= 0 then
      Posix.Unistd.__close(FD[1]);
    if PID > 0 then
    begin
      kill(PID, SIGKILL);
      while (waitpid(PID, @Status, 0) < 0) and (errno = EINTR) do
        Continue;
    end;
  end;
end;
{$ENDIF}

function RunShellCheck(const Body: string): string;
var
  Input: TBytes;
  Output: TBytesStream;
  Json: TJSONValue;
begin
  try
    if Length(Body) > MaxInput then
      raise EShellCheck.Create('Скрипт превышает 1 МиБ.');
    Input := TEncoding.UTF8.GetBytes(Body);
    if Length(Input) > MaxInput then
      raise EShellCheck.Create('Скрипт превышает 1 МиБ.');
    Output := TBytesStream.Create;
    try
      ExecuteTool(FindTool, Input, Output);
      Check(Output.Size > 0);
      Result := TEncoding.UTF8.GetString(Output.Bytes, 0, Output.Size);
    finally
      Output.Free;
    end;
    Json := TJSONObject.ParseJSONValue(Result);
    try
      if not ((Json is TJSONObject) and
        (TJSONObject(Json).GetValue('comments') is TJSONArray)) then
        raise EShellCheck.Create('ShellCheck вернул некорректный ответ json1.');
    finally
      Json.Free;
    end;
  except
    on EShellCheck do
      raise;
    else
      raise EShellCheck.Create('Ошибка локальной проверки ShellCheck.');
  end;
end;

end.
