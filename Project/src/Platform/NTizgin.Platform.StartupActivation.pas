unit NTizgin.Platform.StartupActivation;

interface

uses
  FMX.Forms;

type
  // Forms shown before Application.Run still need FMX activation on macOS.
  TNTizginStartupActivation = class
  private
    FPreviousQuery: TApplicationStateEvent;
    FInstalled: Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Restore;
  end;

implementation

uses
  FMX.Platform;

{$IF Defined(MACOS) and not Defined(IOS)}
function MacStartupApplicationState: TApplicationState;
var
  Service: IFMXApplicationService;
begin
  if (Application = nil) or Application.Terminated then
    Exit(TApplicationState.Terminated);
  if TPlatformServices.Current.SupportsPlatformService(IFMXApplicationService,
    Service) and Service.Terminating then
    Exit(TApplicationState.Terminating);
  // Cocoa can make a startup/modal window key before its outer Run loop starts.
  // FMX otherwise refuses Activate and keeps discarding that window's left clicks.
  Result := TApplicationState.Running;
end;
{$ENDIF}

constructor TNTizginStartupActivation.Create;
begin
  inherited Create;
{$IF Defined(MACOS) and not Defined(IOS)}
  FPreviousQuery := Application.ApplicationStateQuery;
  if not Assigned(FPreviousQuery) then
  begin
    Application.ApplicationStateQuery := MacStartupApplicationState;
    FInstalled := True;
  end;
{$ENDIF}
end;

destructor TNTizginStartupActivation.Destroy;
begin
  Restore;
  inherited;
end;

procedure TNTizginStartupActivation.Restore;
begin
  if FInstalled then
  begin
    if Application <> nil then
      Application.ApplicationStateQuery := FPreviousQuery;
    FInstalled := False;
  end;
end;

end.
