unit NTizgin.UI.PasswordButton;

interface

uses FMX.Edit;

procedure AddPasswordButton(Edit: TEdit);

implementation

uses System.Classes, System.Messaging, System.UITypes, FMX.Types, FMX.Forms;

type
  THoldPasswordButton = class(TPasswordEditButton)
  private
    procedure Mask(Sender: TObject);
    procedure Deactivate(const Sender: TObject; const M: TMessage);
  protected
    procedure DoMouseLeave; override;
    procedure AncestorVisibleChanged(const Visible: Boolean); override;
  public
    destructor Destroy; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Single); override;
  end;

procedure AddPasswordButton(Edit: TEdit);
begin
  if (Edit=nil) or not Edit.Password then Exit;
  for var I := 0 to Edit.ComponentCount-1 do
    if Edit.Components[I] is TPasswordEditButton then Exit;
  var Eye := THoldPasswordButton.Create(Edit);
  Eye.Align := TAlignLayout.Right;
  Eye.AutoCapture := True;
  Eye.Parent := Edit;
  Eye.Hint := 'Удерживайте, чтобы показать пароль';
  Eye.ShowHint := True;
  if not Assigned(Edit.OnExit) then Edit.OnExit := Eye.Mask;
  TMessageManager.DefaultManager.SubscribeToMessage(TFormDeactivateMessage, Eye.Deactivate);
end;

destructor THoldPasswordButton.Destroy;
begin
  TMessageManager.DefaultManager.Unsubscribe(TFormDeactivateMessage, Deactivate);
  inherited;
end;

procedure THoldPasswordButton.Mask(Sender: TObject);
begin
  var Edit := GetEdit;
  if (Edit<>nil) and not (csDestroying in Edit.ComponentState) and not Edit.Password then
    Edit.Password := True;
end;

procedure THoldPasswordButton.Deactivate(const Sender: TObject; const M: TMessage);
begin
  Mask(nil);
end;

procedure THoldPasswordButton.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single);
begin
  if Button<>TMouseButton.mbLeft then Exit;
  var Edit := GetEdit;
  if (Edit=nil) or not Edit.CanFocus or not AbsoluteEnabled then Exit;
  Edit.SetFocus;
  if Edit.IsFocused then inherited;
end;

procedure THoldPasswordButton.MouseMove(Shift: TShiftState; X, Y: Single);
begin
  inherited;
  if not (ssLeft in Shift) or (X<0) or (X>=Width) or (Y<0) or (Y>=Height) then Mask(nil);
end;

procedure THoldPasswordButton.DoMouseLeave;
begin
  Mask(nil);
  inherited;
end;

procedure THoldPasswordButton.AncestorVisibleChanged(const Visible: Boolean);
begin
  if not Visible then Mask(nil);
  inherited;
end;

end.
