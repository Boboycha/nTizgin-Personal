unit NTizgin.UI.DeferredAction;

interface

uses
  System.Classes;

type
  INTizginDeferredActionState = interface
    ['{389FC3BB-7481-40B4-A0B0-A77436A99443}']
    procedure Post;
    procedure Invoke;
    procedure Stop;
    function GetPending: Boolean;
  end;

  { Main-thread UI action. The queued closure retains only cancellable state,
    never its component owner. Stop also invalidates callbacks already extracted
    into CheckSynchronize's current batch. A stopped action cannot be restarted. }
  TNTizginDeferredAction = class(TComponent)
  private
    FState: INTizginDeferredActionState;
    function GetPending: Boolean;
  public
    constructor Create(AOwner: TComponent; AAction: TThreadMethod); reintroduce;
    destructor Destroy; override;
    procedure Post;
    procedure Stop;
    property Pending: Boolean read GetPending;
  end;

implementation

type
  TDeferredActionState = class(TInterfacedObject, INTizginDeferredActionState)
  private
    FAction: TThreadMethod;
    FPending, FStopped: Boolean;
  public
    constructor Create(AAction: TThreadMethod);
    procedure Post;
    procedure Invoke;
    procedure Stop;
    function GetPending: Boolean;
  end;

constructor TDeferredActionState.Create(AAction: TThreadMethod);
begin
  inherited Create;
  FAction := AAction;
end;

procedure TDeferredActionState.Post;
var
  State: INTizginDeferredActionState;
begin
  if FStopped or FPending then Exit;
  FPending := True;
  State := Self;
  try
    TThread.ForceQueue(nil,
      procedure
      begin
        State.Invoke;
      end);
  except
    FPending := False;
    raise;
  end;
end;

procedure TDeferredActionState.Invoke;
var
  Action: TThreadMethod;
begin
  if FStopped or not FPending then Exit;
  FPending := False;
  Action := FAction;
  if Assigned(Action) then Action;
end;

procedure TDeferredActionState.Stop;
begin
  FStopped := True;
  FPending := False;
  FAction := nil;
end;

function TDeferredActionState.GetPending: Boolean;
begin
  Result := FPending;
end;

constructor TNTizginDeferredAction.Create(AOwner: TComponent;
  AAction: TThreadMethod);
begin
  inherited Create(AOwner);
  FState := TDeferredActionState.Create(AAction);
end;

destructor TNTizginDeferredAction.Destroy;
begin
  Stop;
  FState := nil;
  inherited;
end;

procedure TNTizginDeferredAction.Post;
begin
  FState.Post;
end;

procedure TNTizginDeferredAction.Stop;
begin
  if FState <> nil then FState.Stop;
end;

function TNTizginDeferredAction.GetPending: Boolean;
begin
  Result := (FState <> nil) and FState.GetPending;
end;

end.
