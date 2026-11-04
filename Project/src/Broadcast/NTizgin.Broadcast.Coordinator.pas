unit NTizgin.Broadcast.Coordinator;

interface

uses
  System.Classes, System.Generics.Collections,
  NTizgin.Terminal.Pane;

type
  TNTizginBroadcastCoordinator = class(TComponent)
  private
    FMembers: TList<TNTizginTerminalPane>;
    procedure HandleInput(Sender: TNTizginTerminalPane;
      const AData: string);
    procedure HandleToggle(Sender: TNTizginTerminalPane);
    procedure AddMember(APane: TNTizginTerminalPane);
    procedure RemoveMember(APane: TNTizginTerminalPane);
  protected
    procedure Notification(AComponent: TComponent;
      Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure RegisterPane(APane: TNTizginTerminalPane);
    function IsMember(APane: TNTizginTerminalPane): Boolean;
  end;

implementation

constructor TNTizginBroadcastCoordinator.Create(AOwner: TComponent);
begin
  inherited;
  FMembers := TList<TNTizginTerminalPane>.Create;
end;

destructor TNTizginBroadcastCoordinator.Destroy;
var
  Pane: TNTizginTerminalPane;
begin
  for Pane in FMembers do
    if not (csDestroying in Pane.ComponentState) then
    begin
      Pane.SetInBroadcast(False);
      Pane.RemoveFreeNotification(Self);
    end;
  FMembers.Free;
  inherited;
end;

procedure TNTizginBroadcastCoordinator.RegisterPane(
  APane: TNTizginTerminalPane);
begin
  if APane = nil then Exit;
  APane.OnInput := HandleInput;
  APane.OnBroadcastToggle := HandleToggle;
end;

function TNTizginBroadcastCoordinator.IsMember(
  APane: TNTizginTerminalPane): Boolean;
begin
  Result := (APane <> nil) and (FMembers.IndexOf(APane) >= 0);
end;

procedure TNTizginBroadcastCoordinator.AddMember(
  APane: TNTizginTerminalPane);
begin
  if (APane = nil) or IsMember(APane) then Exit;
  FMembers.Add(APane);
  APane.FreeNotification(Self);
  APane.SetInBroadcast(True);
end;

procedure TNTizginBroadcastCoordinator.RemoveMember(
  APane: TNTizginTerminalPane);
begin
  if (APane = nil) or (FMembers.Remove(APane) < 0) then Exit;
  APane.SetInBroadcast(False);
  APane.RemoveFreeNotification(Self);
end;

procedure TNTizginBroadcastCoordinator.HandleToggle(
  Sender: TNTizginTerminalPane);
begin
  if IsMember(Sender) then
    RemoveMember(Sender)
  else
    AddMember(Sender);
end;

procedure TNTizginBroadcastCoordinator.HandleInput(
  Sender: TNTizginTerminalPane; const AData: string);
var
  Pane: TNTizginTerminalPane;
begin
  if (Sender = nil) or (AData = '') or not IsMember(Sender) then Exit;
  for Pane in FMembers do
    if Pane <> Sender then
      Pane.SendRaw(AData);
end;

procedure TNTizginBroadcastCoordinator.Notification(AComponent: TComponent;
  Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (AComponent is TNTizginTerminalPane) then
    FMembers.Remove(TNTizginTerminalPane(AComponent));
end;

end.
