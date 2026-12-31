unit NTizgin.Scripts.ShellLaunch;

interface

uses NTizgin.Scripts.Model;

type
  TScriptShellLaunch = record
  private
    FReady, FPayload, FTail: string;
    FStarted: UInt64;
  public
    function Start(const AName, ABody: string; const ABeginMarker: string = '';
      const AEndMarker: string = ''; AHistory: TScriptHistoryMode = shmTitle;
      const ASource: string = ''): string;
    function Pending: Boolean;
    function TakePayload(const AData: string): string;
    procedure Reset;
  end;

implementation

uses
  System.SysUtils, System.NetEncoding, System.Classes, System.RegularExpressions;

function Quote(const S: string): string;
begin
  Result := '''' + S.Replace('''', '''\''''') + '''';
end;

// Only literal, repeatable commands from the original template are eligible.
// Never turn expanded values, arbitrary terminal output or shell syntax into history.
function HistoryCommand(const Line: string): Boolean;
const
  Pkg = '(?:dnf|yum|apt|apt-get) (?:-y )?(?:install|remove|reinstall|update|upgrade|list|info)(?: (?:-y|[a-zA-Z0-9][a-zA-Z0-9_.+-]*))*';
  Firewall = 'firewall-cmd(?: --(?:permanent|reload|state|list-all|list-all-zones|list-services|list-ports|get-active-zones|zone=[\w-]+|(?:add|remove|query)-(?:service=[\w-]+|port=[0-9-]+/(?:tcp|udp))))+';
  Service = 'systemctl (?:status|start|stop|restart|reload|enable|disable|is-active|is-enabled|daemon-reload)(?: (?:--now|--no-pager|[a-zA-Z0-9][a-zA-Z0-9_.@-]*))*';
  Inspect = '(?:df|du|free|ls|uptime|uname|hostname|whoami|pwd|id|date|lsblk|ip|ss|cat|ps|top|htop|journalctl)(?: [-a-zA-Z0-9_./:]+)*';
begin
  Result := (Length(Line) <= 220) and TRegEx.IsMatch(Line,
    '^(?:sudo )?(?:' + Pkg + '|' + Firewall + '|' + Service + '|' + Inspect + ')$') and
    not TRegEx.IsMatch(Line, '(?i)password|passwd|token|secret|credential|api[_-]?key|private[_-]?key');
end;

// Commands-only accepts standalone literal invocations of system utilities.
// The executable is not limited to the short list used for automatic history.
function ManualCommand(const Line: string): string;
const
  WordArg = '[-a-zA-Z0-9_./:@%+,=]+';
  Argument = '(?:' + WordArg + '|"' + WordArg + '"|''' + WordArg + ''')';
  Sensitive = '(?i)password|passwd|passphrase|token|secret|credential|api[_-]?key|private[_-]?key|authorization|bearer|cookie|://[^/ ]*@';
  Internal = '^(?:sudo|echo|printf|read|set|unset|export|declare|typeset|local|readonly|shift|source|eval|exec|trap|history|builtin|command|alias|unalias|return|exit|break|continue|true|false|then|else|elif|fi|if|do|done|while|until|for|in|case|esac|function|time|select|let|test|shopt|umask|wait|cd|pushd|popd|bash|sh|zsh|dash|sshpass|chpasswd|env)$';
begin
  Result := '';
  var Cmd := TRegEx.Replace(Line, '[ \t]+#.*$', '');
  Cmd := TRegEx.Replace(Cmd, '[ \t]+', ' ');
  if (Length(Cmd) > 512) or not TRegEx.IsMatch(Cmd,
    '^(?:sudo )?/?(?:[a-zA-Z0-9_.-]+/)*[a-zA-Z_][a-zA-Z0-9_.+-]*(?: ' + Argument + ')*$') then Exit;
  var Parts := Cmd.Split([' ']);
  var Tool := Parts[0];
  if Tool = 'sudo' then
  begin
    if Length(Parts) < 2 then Exit;
    Tool := Parts[1];
  end;
  Tool := Tool.Substring(Tool.LastIndexOf('/') + 1);
  if TRegEx.IsMatch(Tool,Internal) or TRegEx.IsMatch(Cmd,Sensitive) then Exit;
  // Short flags for credentials have different meanings in different CLIs.
  var Plain := Cmd.Replace('"','').Replace('''','');
  if TRegEx.IsMatch(Plain,' (?:-[pPaAuU].*|--(?:auth|user|key|header|proxy-user|data|data-raw)(?:=| |$))') and
     not TRegEx.IsMatch(Tool,'^(?:dnf|yum|apt|apt-get|systemctl|firewall-cmd|journalctl|ls|lsblk|mkdir|cp|ip|ss|uname|ps|df|du|free|rpm|dpkg)$') then Exit;
  Result := Cmd;
end;

function PrepareHistory(const Source, Body: string; Mode: TScriptHistoryMode;
  out Cases: string): string;
var
  Trace: string;
  Mark, HasMarks, Simple: Boolean;
begin
  Result := Body;
  Cases := '';
  if not (Mode in [shmAuto, shmMarked, shmCommands]) or (Source = '') then Exit;
  // Do not inject a trap into scripts that manage their own tracing, file
  // descriptors or line numbering. A line inside a heredoc is never a command.
  // Commands mode checks both the actual Bash command and its source line.
  // Heredoc data produces no DEBUG event. Keep Auto and Marked conservative.
  if (Mode <> shmCommands) and Body.Contains('<<') then Exit;
  // A literal EXIT handler owns a different event from DEBUG. Exempt only
  // its declaration from the conflict check, never alter the script itself.
  var Guard := Body;
  if Mode = shmCommands then
    Guard := TRegEx.Replace(Body,
      '(?m)^[ \t]*trap(?=[ \t]+(?:--[ \t]+)?(?:''[^''\n]*''|[a-zA-Z_][a-zA-Z0-9_]*)[ \t]+(?:EXIT|0)[ \t]*;?[ \t]*$)', '');
  if (Mode <> shmCommands) and Body.Contains('\' + #10) then Exit;
  if TRegEx.IsMatch(Guard, '(?m)\b(?:trap|BASH_COMMAND|LINENO|BASH_LINENO|BASH_XTRACEFD|exec)\b|[<>]&?9\b|\b9[<>]|^\s*set\s+-\w*x') then Exit;
  var Original := Source.Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
  var Lines := Body.Split([#10]);
  if Length(Original) <> Length(Lines) then Exit;
  HasMarks := False;
  for var Line in Original do
    if Line.Trim = '# @history' then HasMarks := True;
  if HasMarks and (Mode = shmAuto) then Mode := shmMarked;
  Mark := False;
  Simple := True;
  Trace := '';
  var Index := 0;
  var Continued := '';
  var FirstLine := 0;
  for var I := 0 to High(Lines) do
  begin
    var Cmd := Original[I].Trim;
    if Mode = shmCommands then
    begin
      if Continued = '' then FirstLine := I;
      if Continued <> '' then Cmd := Continued + ' ' + Cmd;
      Continued := '';
      if (Original[I] = Lines[I]) and Original[I].EndsWith(' \') then
      begin
        Continued := Cmd.Substring(0,Length(Cmd)-1).TrimRight;
        Continue;
      end;
    end;
    if Cmd = '# @history' then
    begin
      Mark := True;
      Continue;
    end;
    if (Cmd = '') or Cmd.StartsWith('#') then Continue;
    var Eligible := Original[I].Trim = Lines[I].Trim;
    if Mode = shmCommands then
    begin
      Cmd := ManualCommand(Cmd);
      Eligible := Eligible and (Cmd <> '');
    end
    else
      Eligible := Eligible and HistoryCommand(Cmd);
    if Eligible then
    begin
      if (Mode <> shmMarked) or Mark then
      begin
        // The child can report only numeric IDs. Map them back to approved
        // literals in the interactive parent, never evaluate the report.
        var N := IntToStr(I + 2);
        var ReportId := N;
        if Mode = shmCommands then
        begin
          // ManualCommand excludes | and newlines. Send the table with the
          // payload so the terminal input limit never drops the whole list.
          if Index > 0 then Cases := Cases + '|';
          Cases := Cases + Cmd;
          ReportId := Index.ToString;
          Inc(Index);
        end
        else
          Cases := Cases + N + ') builtin history -s ' + Quote(Cmd) + ';; ';
        // Bash versions can point at either end of a continued command.
        if (Mode = shmCommands) and (FirstLine <> I) then
          Trace := Trace + Quote(IntToStr(FirstLine + 2) + ':' + Cmd) + '|';
        Trace := Trace + Quote(N + ':' + Cmd) + ') ';
        if Mode = shmCommands then
          Trace := Trace + 'builtin type -P -- ' + Quote(Cmd.Split([' '])[0]) + ' >/dev/null 2>&1 && ';
        Trace := Trace + 'builtin printf "%s\n" ' + ReportId + ' >&9;; ';
      end;
    end
    else if (Mode = shmAuto) and not TRegEx.IsMatch(Cmd,
      '^(?:[a-zA-Z_][a-zA-Z_0-9]*=[a-zA-Z0-9_./:-]*|set -[eu]+(?:o pipefail)?|set -o pipefail|echo(?: [^;&|<>$' + #96 + ']*)?|printf [^;&|<>$' + #96 + ']*|true|false|exit [0-9]+)$') then
      Simple := False;
    Mark := False;
    if (Mode <> shmCommands) and (Length(Cases) > 1400) then Break;
  end;
  if ((Mode = shmAuto) and not Simple) or ((Mode <> shmCommands) and (Length(Cases) > 1400)) then Cases := '';
  if Cases <> '' then
    Result := 'trap ' + Quote('case "$LINENO:$BASH_COMMAND" in ' + Trace + 'esac') +
      ' DEBUG' + #10 + Body;
  // Inherit DEBUG in shell functions. Keep the prefix on one line so that
  // source line numbers still match the original template plus one.
  if (Mode = shmCommands) and (Cases <> '') then Result := 'set -T; ' + Result;
end;

procedure TScriptShellLaunch.Reset;
begin
  FReady := '';
  FPayload := '';
  FTail := '';
end;

function TScriptShellLaunch.Pending: Boolean;
begin
  if (FReady <> '') and (TThread.GetTickCount64 - FStarted >= 20000) then
    Reset;
  Result := FReady <> '';
end;

function TScriptShellLaunch.Start(const AName, ABody, ABeginMarker,
  AEndMarker: string; AHistory: TScriptHistoryMode; const ASource: string): string;
const
  // Shorter than the canonical input line limit on Linux and macOS.
  ChunkSize = 512;
var
  Name, Token, Encoded, Receiver, BeforeRun, AfterRun: string;
  Lines: TStringBuilder;
  Count: Integer;
begin
  Reset;
  Name := Copy(AName, 1, 160);
  for var I := 1 to Length(Name) do
    if (Ord(Name[I]) < 32) or (Ord(Name[I]) = 127) then Name[I] := ' ';
  Token := GUIDToString(TGUID.NewGuid).Replace('{', '').Replace('}', '');
  if ABeginMarker <> '' then AHistory := shmTitle;
  var Cases: string;
  var Script := PrepareHistory(ASource, ABody.Replace(#13#10, #10).Replace(#13, #10), AHistory, Cases);
  var UseTable := (AHistory = shmCommands) and (Cases <> '');
  var Decode := 'base64 -d > "$f"';
  if UseTable then
  begin
    Script := Cases + #10 + Script;
    Decode := 'base64 -d | { IFS= read -r map && builtin printf "%s\n" "$map" >&9 && cat > "$f"; }';
  end;
  Encoded := TNetEncoding.Base64.EncodeBytesToString(TEncoding.UTF8.GetBytes(Script)).Replace(#13, '').Replace(#10, '');
  Count := (Length(Encoded) + ChunkSize - 1) div ChunkSize;
  if Count = 0 then Count := 1;
  Lines := TStringBuilder.Create;
  try
    for var I := 0 to Count - 1 do
      Lines.Append(Copy(Encoded, I * ChunkSize + 1, ChunkSize)).Append(#13);
    FPayload := Lines.ToString;
  finally
    Lines.Free;
  end;

  if ABeginMarker = '' then
  begin
    BeforeRun := 'printf "\n# nTizgin: run script %s\n" "$1"';
    AfterRun := 'printf "\n# nTizgin: script finished: %d\n" "$rc"';
  end
  else
  begin
    BeforeRun := 'printf "\n%s\n" "$2"';
    AfterRun := 'printf "\n%s:%d\n" "$3" "$rc"';
  end;

  // The child receives the full script with echo disabled. The parent only
  // sees the receiver and vetted literal history entries.
  // Split the ready token so a PTY echo cannot trigger the upload.
  Receiver :=
    'set -o pipefail; t=$(stty -g) || exit 1; ' +
    'f=$(mktemp /tmp/ntizgin_script.XXXXXX) || exit 1; ' +
    'cleanup(){ stty "$t"; rm -f "$f"; }; trap cleanup EXIT; ' +
    'stty -echo || exit 1; printf "\n__NTIZGIN_READY_%s__\n" "$0"; ' +
    'if { for ((i=0;i<' + Count.ToString + ';i++)); do ' +
    'IFS= read -r -t 30 line || exit 1; printf "%s" "$line"; done; } ' +
    '| ' + Decode + '; then stty "$t" || exit 1; ' +
    BeforeRun + '; bash "$f"; rc=$?; else rc=125; ' +
    BeforeRun + '; printf "nTizgin: script transfer failed\n"; fi; ' +
    AfterRun;

  // Bash history -s records a non-executable label for this input line.
  // Never change the user's history options, even if execution fails.
  var LabelText := ': ' + Quote('nTizgin: run script ' + Name);
  var HistoryEnabled := '[ -n "$BASH_VERSION" ] && [ -o history ]';
  var LabelCommand := 'builtin history -s ' + Quote(LabelText);
  // Bash 3.2 can report a different HISTCMD. Use the displayed entry number.
  // Only omit this launcher's own entry. HISTIGNORE may already have
  // excluded it, so never assume the most recent entry belongs to us.
  if AHistory in [shmNone, shmMarked, shmCommands] then
    LabelCommand := 'case "$(builtin history 1)" in *' + Token +
      '*) builtin history -d "$(builtin history 1 | { read -r i rest; echo "$i"; })";; esac';
  var Launch := 'bash -c ' + Quote(Receiver) + ' ' + Quote(Token) + ' ' + Quote(Name);
  if not UseTable and (Cases <> '') and (TEncoding.UTF8.GetByteCount(Launch + Cases + LabelCommand) > 3300) then
    Exit(Start(AName, ABody, ABeginMarker, AEndMarker, AHistory, ''));
  if Cases = '' then
    Result := 'if ' + HistoryEnabled + '; then ' + LabelCommand + '; fi; ' + Launch
  else
  begin
    var H := '_nt' + Copy(Token, 1, 8);
    var N := H + 'n';
    var Table := H + 't';
    var ReadTable := '';
    var Cleanup := '';
    if UseTable then
    begin
      ReadTable := 'IFS="|" read -r -a ' + Table + ' <&8; ';
      // Only a decimal index may come from the running script. Never evaluate
      // its output as an array expression or as a command.
      Cases := '*[^0-9]*|??????????*|"") ;; *) if [ "$' + N + '" -lt "${#' +
        Table + '[@]}" ]; then builtin history -s "${' + Table + '[10#$' + N + ']}"; fi;; ';
      Cleanup := ' ' + Table;
    end;
    // Unlink the report after opening it, so interruption leaves no file.
    // Separate read and append descriptors keep independent positions.
    Result := H + '=$(mktemp /tmp/ntizgin_history.XXXXXX) || ' + H + '=/dev/null; ' +
      '{ if [ "$' + H + '" != /dev/null ]; then rm -f -- "$' + H + '"; fi; ' +
      Launch + ' 8<&-; if ' + HistoryEnabled + '; then ' +
      ReadTable + 'if IFS= read -r ' + N + ' <&8; then while :; do case "$' + N +
      '" in ' + Cases + 'esac; IFS= read -r ' + N + ' <&8 || break; done; ' +
      'else ' + LabelCommand + '; fi; fi; } 8<"$' + H + '" 9>>"$' + H +
      '"; unset ' + H + ' ' + N + Cleanup;
  end;
  if ABeginMarker <> '' then
    Result := Result + ' ' + Quote(ABeginMarker) + ' ' + Quote(AEndMarker) + '; exit';
  Result := Result + #13;
  FReady := '__NTIZGIN_READY_' + Token + '__';
  FStarted := TThread.GetTickCount64;
end;

function TScriptShellLaunch.TakePayload(const AData: string): string;
begin
  Result := '';
  if not Pending then Exit;
  FTail := FTail + AData;
  if Pos(FReady, FTail) = 0 then
  begin
    if Length(FTail) > Length(FReady) then
      Delete(FTail, 1, Length(FTail) - Length(FReady));
    Exit;
  end;
  Result := FPayload;
  Reset;
end;

end.
