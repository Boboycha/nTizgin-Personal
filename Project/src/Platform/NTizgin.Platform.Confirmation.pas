unit NTizgin.Platform.Confirmation;

interface

function PromptNTizginName(const ATitle, ALabel: string; var AValue: string): Boolean;

function ConfirmNTizginAction(const AMessage: string): Boolean;

implementation

uses
  System.Classes, System.SysUtils, System.UITypes
{$IF Defined(MACOS) and not Defined(IOS)}
  , System.TypInfo, Macapi.CocoaTypes, Macapi.AppKit, Macapi.Foundation, Macapi.Helpers,
    Macapi.ObjectiveC, Macapi.ObjCRuntime
{$ELSE}
  , FMX.DialogService.Sync
{$ENDIF}
  ;

{$IF Defined(MACOS) and not Defined(IOS)}
type
  INTizginConfirmationTarget = interface(NSObject)
    ['{51BD16AD-9732-4D39-B985-706939766543}']
    procedure chooseButton(Sender: Pointer); cdecl;
  end;

  TNativeConfirmationTarget = class(TOCLocal)
  private
    FConfirmed: Boolean;
    FAccept: Pointer;
  public
    function GetObjectiveCClass: PTypeInfo; override;
    procedure chooseButton(Sender: Pointer); cdecl;
    property Confirmed: Boolean read FConfirmed;
  end;

function TNativeConfirmationTarget.GetObjectiveCClass: PTypeInfo;
begin
  Result := TypeInfo(INTizginConfirmationTarget);
end;

procedure TNativeConfirmationTarget.chooseButton(Sender: Pointer);
begin
  FConfirmed := Sender = FAccept;
  TNSApplication.Wrap(TNSApplication.OCClass.sharedApplication).stopModalWithCode(0);
end;

// A sheet plus an FMX modal session can leave the parent blocked after the
// sheet disappears. Finish the same AppKit loop from both button actions.
function ShowNativePrompt(const Title, MessageText: string; Input: NSTextField): Boolean;
var
  Alert: NSAlert;
  Accept, Cancel: NSButton;
  Window: NSWindow;
  Target: TNativeConfirmationTarget;
begin
  if TThread.CurrentThread.ThreadID <> MainThreadID then
    raise EInvalidOperation.Create('Dialog requires the main thread');
  Target := TNativeConfirmationTarget.Create;
  try
    Alert := TNSAlert.Create;
    try
      Alert.setMessageText(StrToNSStr(Title));
      Alert.setInformativeText(StrToNSStr(MessageText));
      Alert.setAlertStyle(NSInformationalAlertStyle);
      if Input <> nil then
      begin
        Alert.setAccessoryView(Input);
        Accept := Alert.addButtonWithTitle(StrToNSStr('OK'));
        Cancel := Alert.addButtonWithTitle(StrToNSStr('Отмена'));
      end
      else
      begin
        Accept := Alert.addButtonWithTitle(StrToNSStr('Да'));
        Cancel := Alert.addButtonWithTitle(StrToNSStr('Нет'));
      end;
      Alert.layout;
      Window := TNSWindow.Wrap(Alert.window);
      Target.FAccept := (Accept as ILocalObject).GetObjectID;
      Accept.setTarget(Target.GetObjectID);
      Accept.setAction(sel_getUid('chooseButton:'));
      Cancel.setTarget(Target.GetObjectID);
      Cancel.setAction(sel_getUid('chooseButton:'));
      if Input <> nil then
      begin
        Window.setDefaultButtonCell(TNSButtonCell.Wrap(Accept.cell));
        Accept.setKeyEquivalent(StrToNSStr(#13));
      end
      else
      begin
        Accept.setKeyEquivalent(StrToNSStr(''));
        Window.setDefaultButtonCell(TNSButtonCell.Wrap(Cancel.cell));
      end;
      Cancel.setKeyEquivalent(StrToNSStr(#27));
      Window.center;
      Window.makeKeyAndOrderFront(nil);
      if Input <> nil then
      begin
        Window.makeFirstResponder(Input);
        Input.selectText(nil);
      end;
      TNSApplication.Wrap(TNSApplication.OCClass.sharedApplication).runModalForWindow(Window);
      Result := Target.Confirmed;
    finally
      TNSWindow.Wrap(Alert.window).orderOut(nil);
      Alert.release;
    end;
  finally
    Target.Free;
  end;
end;
{$ENDIF}

function PromptNTizginName(const ATitle, ALabel: string; var AValue: string): Boolean;
var
{$IF Defined(MACOS) and not Defined(IOS)}
  Pool: NSAutoreleasePool;
  Field: NSTextField;
{$ELSE}
  Values: array[0..0] of string;
{$ENDIF}
begin
{$IF Defined(MACOS) and not Defined(IOS)}
  if TThread.CurrentThread.ThreadID <> MainThreadID then
    raise EInvalidOperation.Create('Name prompt requires the main thread');
  Pool := TNSAutoreleasePool.Create;
  try
    Field := TNSTextField.Wrap(TNSTextField.Alloc.initWithFrame(MakeNSRect(0, 0, 360, 26)));
    try
      Field.setStringValue(StrToNSStr(AValue));
      Result := ShowNativePrompt(ATitle, ALabel, Field);
      if Result then AValue := NSStrToStr(Field.stringValue);
    finally
      Field.release;
    end;
  finally
    Pool.release;
  end;
{$ELSE}
  Values[0] := AValue;
  Result := TDialogServiceSync.InputQuery(ATitle, [ALabel], Values);
  if Result then AValue := Values[0];
{$ENDIF}
end;

function ConfirmNTizginAction(const AMessage: string): Boolean;
{$IF Defined(MACOS) and not Defined(IOS)}
var
  Pool: NSAutoreleasePool;
{$ENDIF}
begin
{$IF Defined(MACOS) and not Defined(IOS)}
  Pool := TNSAutoreleasePool.Create;
  try
    Result := ShowNativePrompt('Подтверждение', AMessage, nil);
  finally
    Pool.release;
  end;
{$ELSE}
  Result := TDialogServiceSync.MessageDialog(AMessage, TMsgDlgType.mtConfirmation,
    [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], TMsgDlgBtn.mbNo, 0) = mrYes;
{$ENDIF}
end;

end.
