unit NTizgin.Tools.Transport;

interface

uses
  System.Classes, NTizgin.Servers.Model, ModernSSHClient;

type
  TServerTool = (stFirewall, stHBA);

  TToolEndpoint = record
    Server: TLocalServer;
    KeyData, Fingerprint: string;
    function Display: string;
  end;

  TToolResult = procedure(const Data, Error: string) of object;

  TToolTransport = class
  private
    FSSH: TnbSSHClient;
    FEndpoint: TToolEndpoint;
    FError: string;
    FDone: TToolResult;
    procedure Verify(Sender: TObject; const Host, Fingerprint: string; var Accept: Boolean);
    procedure Failed(Sender: TObject; const Msg: string);
    procedure Completed(Sender: TObject; ExitStatus: Integer);
  public
    constructor Create(const Endpoint: TToolEndpoint);
    destructor Destroy; override;
    procedure Execute(Tool: TServerTool; const Request: string; Done: TToolResult);
  end;

function ToolCommand(Tool: TServerTool; const Request: string): string;

implementation

uses System.SysUtils, System.NetEncoding;

{$R ServerTools.res}

function TToolEndpoint.Display: string;
begin
  Result := Format('%s@%s:%d', [Server.Username, Server.Host, Server.Port]);
end;

function ToolCommand(Tool: TServerTool; const Request: string): string;
const
  Resources: array[TServerTool] of string = ('NT_FIREWALL', 'NT_HBA');
var
  Stream: TResourceStream;
  Bytes: TBytes;
  Encoder: TBase64Encoding;
begin
  Stream := TResourceStream.Create(HInstance, 'NT_TIMER', PChar(10));
  try
    SetLength(Bytes, Stream.Size);
    Stream.ReadBuffer(Bytes, Length(Bytes));
  finally
    Stream.Free;
  end;
  var Offset := Length(Bytes);
  Stream := TResourceStream.Create(HInstance, Resources[Tool], PChar(10));
  try
    SetLength(Bytes, Offset + Stream.Size);
    Stream.ReadBuffer(Bytes[Offset], Stream.Size);
  finally
    Stream.Free;
  end;
  // The shell sees only fixed syntax and base64. Never paste text into the PTY.
  Encoder := TBase64Encoding.Create(0);
  try
    Result := 'if [ "$(id -u)" = 0 ]; then set --; else set -- sudo -n --; fi; ' +
      'printf %s ' + Encoder.EncodeBytesToString(TEncoding.UTF8.GetBytes(Request)) +
      ' | base64 -d | "$@" /usr/bin/python3 -I -c "import base64;NTIZGIN_SOURCE=base64.b64decode(''' +
      Encoder.EncodeBytesToString(Bytes) + ''');exec(NTIZGIN_SOURCE)"';
    if Length(Result) > 120000 then
      raise Exception.Create('Слишком большой набор правил для одной команды SSH.');
  finally
    Encoder.Free;
  end;
end;

constructor TToolTransport.Create(const Endpoint: TToolEndpoint);
begin
  inherited Create;
  FEndpoint := Endpoint;
  FSSH := TnbSSHClient.Create(nil);
  FSSH.Host := Trim(Endpoint.Server.Host);
  FSSH.User := Trim(Endpoint.Server.Username);
  FSSH.Port := Endpoint.Server.Port.ToString;
  FSSH.WakeOnConnect := False;
  FSSH.ConnectionTimeoutMs := 12000;
  FSSH.CommandTimeoutMs := 105000;
  FSSH.CommandOutputLimitBytes := 4194304;
  FSSH.OnVerifyHostKey := Verify;
  FSSH.OnError := Failed;
  FSSH.OnCommandCompleted := Completed;
  if Endpoint.Server.AuthType = satPassword then
    FSSH.Password := Endpoint.Server.Password
  else
    FSSH.SetPrivateKeyFromString(AnsiString(Endpoint.KeyData));
end;

destructor TToolTransport.Destroy;
begin
  if FSSH <> nil then
  begin
    FSSH.OnError := nil;
    FSSH.OnCommandCompleted := nil;
    FSSH.Disconnect;
    FSSH.Free;
  end;
  inherited;
end;

procedure TToolTransport.Verify(Sender: TObject; const Host, Fingerprint: string; var Accept: Boolean);
begin
  Accept := (Fingerprint <> '') and (Fingerprint = FEndpoint.Fingerprint);
  if not Accept then FError := 'Ключ SSH сервера отличается от ключа терминала.';
end;

procedure TToolTransport.Failed(Sender: TObject; const Msg: string);
begin
  if FError = '' then FError := 'Сбой SSH. Перед повтором проверьте состояние сервера.';
end;

procedure TToolTransport.Completed(Sender: TObject; ExitStatus: Integer);
begin
  var Callback := FDone;
  FDone := nil;
  if (ExitStatus <> 0) and (FError = '') then
    FError := 'Проверьте Python 3 и права root или sudo без запроса пароля.';
  if Assigned(Callback) then Callback(FSSH.CommandOutput.Trim, FError);
end;

procedure TToolTransport.Execute(Tool: TServerTool; const Request: string; Done: TToolResult);
begin
  if Assigned(FDone) then raise Exception.Create('Дождитесь ответа сервера.');
  FError := '';
  FDone := Done;
  try
    FSSH.ExecuteCommand(ToolCommand(Tool, Request));
  except
    FDone := nil;
    raise;
  end;
end;

end.
