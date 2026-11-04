unit NTizgin.App.NetworkAvailability;

interface

uses
  System.Classes, System.SysUtils, System.SyncObjs, FMX.Types
  {$IF Defined(MSWINDOWS)}
  , Winapi.Windows
  {$ELSEIF Defined(LINUX)}
  , Posix.SysSocket
  {$ENDIF}
  ;

type
  TNTizginNetworkAvailabilityService = class;

  {$IF Defined(LINUX)}
  TNTizginNetlinkThread = class(TThread)
  private
    FOwner: TNTizginNetworkAvailabilityService;
    FSocket: Integer;
  protected
    procedure Execute; override;
  public
    constructor Create(AOwner: TNTizginNetworkAvailabilityService);
    destructor Destroy; override;
  end;
  {$ENDIF}

  TNTizginNetworkAvailabilityService = class(TComponent)
  private
    FPending: Integer;
    FTimer: TTimer;
    FOnNetworkChanged: TNotifyEvent;
    {$IF Defined(MSWINDOWS)}
    FNotificationHandle: THandle;
    {$ELSEIF Defined(LINUX)}
    FNetlinkThread: TNTizginNetlinkThread;
    {$ENDIF}
    procedure HandleTimer(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SignalChange;
    property OnNetworkChanged: TNotifyEvent read FOnNetworkChanged
      write FOnNetworkChanged;
  end;

implementation

{$IF Defined(MSWINDOWS)}
const
  IP_AF_UNSPEC = 0;

type
  TIpInterfaceChangeCallback = procedure(CallerContext, Row: Pointer;
    NotificationType: Integer); stdcall;

function NotifyIpInterfaceChange(Family: Word;
  Callback: TIpInterfaceChangeCallback; CallerContext: Pointer;
  InitialNotification: Boolean; var NotificationHandle: THandle): Cardinal;
  stdcall; external 'iphlpapi.dll';
function CancelMibChangeNotify2(NotificationHandle: THandle): Cardinal;
  stdcall; external 'iphlpapi.dll';

procedure NetworkInterfaceChanged(CallerContext, Row: Pointer;
  NotificationType: Integer); stdcall;
begin
  if CallerContext <> nil then
    TNTizginNetworkAvailabilityService(CallerContext).SignalChange;
end;
{$ENDIF}

{$IF Defined(LINUX)}
uses
  Posix.Unistd, Posix.Fcntl;

const
  LINUX_AF_NETLINK = 16;
  NETLINK_ROUTE = 0;
  RTMGRP_LINK = $00000001;
  RTMGRP_IPV4_IFADDR = $00000010;
  RTMGRP_IPV4_ROUTE = $00000040;
  RTMGRP_IPV6_IFADDR = $00000100;
  RTMGRP_IPV6_ROUTE = $00000400;

type
  TNetlinkAddress = packed record
    Family: Word;
    Pad: Word;
    Pid: Cardinal;
    Groups: Cardinal;
  end;

constructor TNTizginNetlinkThread.Create(
  AOwner: TNTizginNetworkAvailabilityService);
var
  Address: TNetlinkAddress;
  Flags: Integer;
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FOwner := AOwner;
  FSocket := socket(LINUX_AF_NETLINK, SOCK_RAW, NETLINK_ROUTE);
  if FSocket >= 0 then
  begin
    FillChar(Address, SizeOf(Address), 0);
    Address.Family := LINUX_AF_NETLINK;
    Address.Groups := RTMGRP_LINK or RTMGRP_IPV4_IFADDR or
      RTMGRP_IPV6_IFADDR or RTMGRP_IPV4_ROUTE or RTMGRP_IPV6_ROUTE;
    if bind(FSocket, PSockAddr(@Address)^, SizeOf(Address)) <> 0 then
    begin
      __close(FSocket);
      FSocket := -1;
    end
    else
    begin
      Flags := fcntl(FSocket, F_GETFL, 0);
      if Flags >= 0 then
        fcntl(FSocket, F_SETFL, Flags or O_NONBLOCK);
    end;
  end;
end;

destructor TNTizginNetlinkThread.Destroy;
begin
  if FSocket >= 0 then
  begin
    __close(FSocket);
    FSocket := -1;
  end;
  inherited;
end;

procedure TNTizginNetlinkThread.Execute;
var
  Buffer: array[0..4095] of Byte;
  Count: NativeInt;
begin
  while not Terminated do
  begin
    if FSocket < 0 then
    begin
      Sleep(1000);
      Continue;
    end;
    Count := recv(FSocket, Buffer[0], SizeOf(Buffer), 0);
    if Count > 0 then
      FOwner.SignalChange
    else
      Sleep(100);
  end;
end;
{$ENDIF}

constructor TNTizginNetworkAvailabilityService.Create(AOwner: TComponent);
begin
  inherited;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 200;
  FTimer.Enabled := True;
  FTimer.OnTimer := HandleTimer;
  {$IF Defined(MSWINDOWS)}
  FNotificationHandle := 0;
  NotifyIpInterfaceChange(IP_AF_UNSPEC, NetworkInterfaceChanged, Self, False,
    FNotificationHandle);
  {$ELSEIF Defined(LINUX)}
  FNetlinkThread := TNTizginNetlinkThread.Create(Self);
  FNetlinkThread.Start;
  {$ENDIF}
end;

destructor TNTizginNetworkAvailabilityService.Destroy;
begin
  FTimer.Enabled := False;
  FTimer.OnTimer := nil;
  {$IF Defined(MSWINDOWS)}
  if FNotificationHandle <> 0 then
  begin
    CancelMibChangeNotify2(FNotificationHandle);
    FNotificationHandle := 0;
  end;
  {$ELSEIF Defined(LINUX)}
  if FNetlinkThread <> nil then
  begin
    FNetlinkThread.Terminate;
    FNetlinkThread.WaitFor;
    FreeAndNil(FNetlinkThread);
  end;
  {$ENDIF}
  inherited;
end;

procedure TNTizginNetworkAvailabilityService.SignalChange;
begin
  TInterlocked.Exchange(FPending, 1);
end;

procedure TNTizginNetworkAvailabilityService.HandleTimer(Sender: TObject);
begin
  if TInterlocked.Exchange(FPending, 0) <> 0 then
    if Assigned(FOnNetworkChanged) then
      FOnNetworkChanged(Self);
end;

end.
