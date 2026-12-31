unit NTizgin.App.Http;

interface

uses System.SysUtils, System.Classes, System.Net.HttpClient;

type
  // One operation. Cancel can run on the UI thread, Attach on the worker.
  IHttpCancellation = interface
    procedure Cancel;
    procedure Attach(const Request: IHTTPRequest);
  end;

  // Synchronous, one caller per instance. Cancellation checks can also run
  // on the platform HTTP callback thread and must be thread-safe.
  TBoundedHttpClient = class
  private
    FClient: THTTPClient;
    FCancellation: IHttpCancellation;
    FCheckCancelled: TProc;
  protected
    function Request(const URL: string; Body: TStream; MaxBytes: Integer;
      out Status, Received: Integer; ReadForbiddenHtml: Boolean = False): string;
  public
    constructor Create(const CheckCancelled: TProc; ConnectionMs, ResponseMs: Integer;
      const Cancellation: IHttpCancellation = nil);
    destructor Destroy; override;
    procedure SetHeader(const Name, Value: string);
    function GetText(const URL: string; MaxBytes: Integer; out Status: Integer): string;
  end;

function NewHttpCancellation: IHttpCancellation;

implementation

uses System.Diagnostics, System.Net.URLClient;

type
  THttpCancellation = class(TInterfacedObject, IHttpCancellation)
  private
    FRequest: IHTTPRequest;
    FCancelled: Boolean;
  public
    procedure Cancel;
    procedure Attach(const Request: IHTTPRequest);
  end;

  // RTL writes before reporting progress and skips progress for HTTP errors.
  // Discard excess bytes here without throwing through a native callback.
  TBoundedResponseStream = class(TBytesStream)
  private
    Limit: Integer;
    DeadlineMs: Int64;
    Clock: TStopwatch;
    Overflow, Cancelled: Boolean;
    CheckCancelled: TProc;
    procedure Progress(const Sender: TObject; Length, Received: Int64; var Abort: Boolean);
    procedure CheckLimits;
  public
{$IF SizeOf(LongInt) <> SizeOf(NativeInt)}
    function Write(const Buffer; Count: Longint): Longint; override;
{$ENDIF}
    function Write(const Buffer; Count: TNativeCount): TNativeCount; override;
  end;

function NewHttpCancellation: IHttpCancellation;
begin
  Result := THttpCancellation.Create;
end;

procedure THttpCancellation.Attach(const Request: IHTTPRequest);
begin
  TMonitor.Enter(Self);
  try
    if (Request <> nil) and FCancelled then Abort;
    FRequest := Request;
  finally
    TMonitor.Exit(Self);
  end;
end;

procedure THttpCancellation.Cancel;
begin
  TMonitor.Enter(Self);
  try
    if FCancelled then Exit;
    FCancelled := True;
    // Delphi's curl backend would free an in-use handle from this thread.
    // Linux relies on progress cancellation and the curl request timeout.
{$IF Defined(MSWINDOWS) or Defined(MACOS)}
    if FRequest <> nil then FRequest.Cancel;
{$ENDIF}
  finally
    TMonitor.Exit(Self);
  end;
end;

{$IF SizeOf(LongInt) <> SizeOf(NativeInt)}
function TBoundedResponseStream.Write(const Buffer; Count: Longint): Longint;
begin
  Result := Write(Buffer, TNativeCount(Count));
end;
{$ENDIF}

function TBoundedResponseStream.Write(const Buffer; Count: TNativeCount): TNativeCount;
begin
  if Overflow or (Count > Limit - Position) then
  begin
    Overflow := True;
    Exit(Count);
  end;
  Result := inherited Write(Buffer, Count);
end;

procedure TBoundedResponseStream.Progress(const Sender: TObject; Length, Received: Int64;
  var Abort: Boolean);
begin
  Overflow := Overflow or (Length > Limit) or (Received > Limit);
  if Assigned(CheckCancelled) then
    try
      CheckCancelled();
    except
      // The worker signals cancellation with EAbort. Unwind on the caller thread.
      Cancelled := True;
    end;
  Abort := Abort or Cancelled or Overflow or (Clock.ElapsedMilliseconds >= DeadlineMs);
end;

procedure TBoundedResponseStream.CheckLimits;
begin
  if Cancelled then Abort;
  if Overflow then
    raise Exception.Create('HTTP: response size limit exceeded');
  if Clock.ElapsedMilliseconds >= DeadlineMs then
    raise Exception.Create('HTTP: request deadline exceeded');
end;

constructor TBoundedHttpClient.Create(const CheckCancelled: TProc; ConnectionMs, ResponseMs: Integer;
  const Cancellation: IHttpCancellation);
begin
  inherited Create;
  FCancellation := Cancellation;
  FCheckCancelled := CheckCancelled;
  FClient := THTTPClient.Create;
  FClient.HandleRedirects := False;
  FClient.ConnectionTimeout := ConnectionMs;
  FClient.ResponseTimeout := ResponseMs;
end;

destructor TBoundedHttpClient.Destroy;
begin
  FClient.Free;
  inherited;
end;

procedure TBoundedHttpClient.SetHeader(const Name, Value: string);
begin
  FClient.CustomHeaders[Name] := Value;
end;

function TBoundedHttpClient.Request(const URL: string; Body: TStream;
  MaxBytes: Integer; out Status, Received: Integer; ReadForbiddenHtml: Boolean): string;
var
  Response: IHTTPResponse;
begin
  if Assigned(FCheckCancelled) then FCheckCancelled();
  Received := 0;
  var Data := TBoundedResponseStream.Create;
  try
    Data.Limit := MaxBytes;
    Data.DeadlineMs := Int64(FClient.ConnectionTimeout) + FClient.ResponseTimeout;
    Data.CheckCancelled := FCheckCancelled;
    Data.Clock := TStopwatch.StartNew;
    FClient.OnReceiveData := Data.Progress;
    try
      if (Body = nil) and (FCancellation <> nil) then
      begin
        var Req := FClient.GetRequest('GET', URL);
        FCancellation.Attach(Req);
        try
          if Assigned(FCheckCancelled) then FCheckCancelled();
          Response := FClient.Execute(Req, Data);
        finally
          FCancellation.Attach(nil);
        end;
      end
      else if Body = nil then
        Response := FClient.Get(URL, Data)
      else
        Response := FClient.Post(URL, Body, Data,
          [TNameValuePair.Create('Content-Type', 'application/json')]);
    except
      if Assigned(FCheckCancelled) then FCheckCancelled();
      Data.CheckLimits;
      raise;
    end;
    if Assigned(FCheckCancelled) then FCheckCancelled();
    Status := Response.StatusCode;
    if ReadForbiddenHtml and (Status = 403) and not Data.Overflow and
       not Data.Cancelled and (Data.Size > 0) and (Data.Size <= 4096) and
       SameText(Response.MimeType, 'text/html') then
      Exit(TEncoding.UTF8.GetString(Data.Bytes, 0, Data.Size));
    // Preserve authorization failures even when the error body was discarded.
    if Status >= 300 then Exit('');
    Data.CheckLimits;
    if Status <> 200 then Exit('');
    Received := Data.Size;
    var Offset := 0;
    if (Data.Size >= 3) and (Data.Bytes[0] = $EF) and
      (Data.Bytes[1] = $BB) and (Data.Bytes[2] = $BF) then Offset := 3;
    Result := TEncoding.UTF8.GetString(Data.Bytes, Offset, Data.Size - Offset);
  finally
    FClient.OnReceiveData := nil;
    Response := nil;
    Data.Free;
  end;
end;

function TBoundedHttpClient.GetText(const URL: string; MaxBytes: Integer;
  out Status: Integer): string;
var
  Received: Integer;
begin
  Result := Request(URL, nil, MaxBytes, Status, Received);
end;

end.
