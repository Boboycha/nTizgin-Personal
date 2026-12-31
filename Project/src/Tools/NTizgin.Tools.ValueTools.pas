unit NTizgin.Tools.ValueTools;

interface

uses System.SysUtils;

type
  TNetworkRange = record
    First, Last, Count: string;
    Blocks: TArray<string>;
  end;

function NewPassword(Size: Integer; Symbols, ExcludeSimilar: Boolean): string;
function CalculateRange(const Input: string; out R: TNetworkRange): Boolean;

implementation

uses System.Classes, System.Generics.Collections;

{$IFDEF MSWINDOWS}
function BCryptGenRandom(Provider: Pointer; Buffer: PByte; Size, Flags: Cardinal): Integer;
  stdcall; external 'bcrypt.dll';
{$ENDIF}

function NewPassword(Size: Integer; Symbols, ExcludeSimilar: Boolean): string;
const
  Groups: array[0..3] of string = ('abcdefghijklmnopqrstuvwxyz',
    'ABCDEFGHIJKLMNOPQRSTUVWXYZ','0123456789','-_.@%+=');
var
  Buffer: array[0..127] of Byte;
  Cursor: Integer;
{$IFNDEF MSWINDOWS}
  Stream: TFileStream;
{$ENDIF}
  function Pick(N: Integer): Integer;
  begin
    repeat
      if Cursor = Length(Buffer) then
      begin
{$IFDEF MSWINDOWS}
        if BCryptGenRandom(nil,@Buffer[0],Length(Buffer),2) <> 0 then
          raise EInOutError.Create('BCryptGenRandom');
{$ELSE}
        Stream.ReadBuffer(Buffer[0],Length(Buffer));
{$ENDIF}
        Cursor := 0;
      end;
      Result := Buffer[Cursor];
      Inc(Cursor);
    until Result < 256 - (256 mod N);
    Result := Result mod N;
  end;
begin
  if (Size < 12) or (Size > 128) then raise EArgumentOutOfRangeException.Create('12..128');
  Cursor := Length(Buffer);
{$IFNDEF MSWINDOWS}
  Stream := TFileStream.Create('/dev/urandom',fmOpenRead or fmShareDenyNone);
{$ENDIF}
  try
    var Alphabet := '';
    var Last := 2 + Ord(Symbols);
    for var I := 0 to Last do
      for var C in Groups[I] do
        if not ExcludeSimilar or not CharInSet(C,['0','O','o','1','l','I']) then
          Alphabet := Alphabet + C;
    SetLength(Result,Size);
    // Reject the entire sample if any requested character class is missing.
    var Seen: Integer;
    repeat
      Seen := 0;
      for var I := 1 to Size do
      begin
        Result[I] := Alphabet[1+Pick(Length(Alphabet))];
        for var J := 0 to Last do
          if Pos(Result[I],Groups[J]) > 0 then Seen := Seen or (1 shl J);
      end;
    until Seen = (1 shl (Last+1))-1;
  finally
    FillChar(Buffer,SizeOf(Buffer),0);
{$IFNDEF MSWINDOWS}
    Stream.Free;
{$ENDIF}
  end;
end;

// Fixed-width bit strings make the same prefix arithmetic work for both families.
function ParseAddress(const S: string; out Bits: string): Boolean;
begin
  Result := False;
  Bits := '';
  var V6 := S.Contains(':');
  var Text := S;
  if V6 then
  begin
    if S.Contains(':::') then Exit;
    var P := Pos('::',S);
    if P > 0 then
    begin
      var L := Copy(S,1,P-1);
      var R := Copy(S,P+2);
      if R.Contains('::') then Exit;
      var N := 8;
      if L <> '' then Dec(N,Length(L.Split([':'])));
      if R <> '' then Dec(N,Length(R.Split([':'])));
      if N < 1 then Exit;
      Text := L;
      if L <> '' then Text := Text + ':';
      for var I := 1 to N do Text := Text + '0:';
      if R = '' then Delete(Text,Length(Text),1) else Text := Text + R;
    end;
  end;
  var Width := 8;
  var Delimiter: Char := '.';
  if V6 then begin Width := 16; Delimiter := ':'; end;
  var Parts := Text.Split([Delimiter]);
  if Length(Parts) <> Width div 2 then Exit;
  for var Part in Parts do
  begin
    if (Part = '') or (Length(Part) > 3+Ord(V6)) then Exit;
    if not V6 and (Length(Part)>1) and (Part[1]='0') then Exit;
    var Value := 0;
    for var C in Part do
    begin
      var Digit := Pos(UpCase(C),'0123456789ABCDEF')-1;
      if (Digit < 0) or ((Digit > 9) and not V6) then Exit;
      Value := Value * (10 + 6*Ord(V6)) + Digit;
    end;
    if not V6 and (Value > 255) then Exit;
    for var I := Width-1 downto 0 do
      Bits := Bits + Char(48+((Value shr I) and 1));
  end;
  Result := True;
end;

function Address(const Bits: string): string;
begin
  var Width := 8;
  if Length(Bits)=128 then Width := 16;
  var Parts: TArray<string>;
  SetLength(Parts,Length(Bits) div Width);
  var Run := 0;
  var Best := 1;
  var Start := -1;
  for var I := 0 to High(Parts) do
  begin
    var N := 0;
    for var J := 1 to Width do N := N*2 + Ord(Bits[I*Width+J]='1');
    if Width=8 then Parts[I] := N.ToString
    else
    begin
      Parts[I] := LowerCase(IntToHex(N,1));
      if N=0 then Inc(Run) else Run := 0;
      if Run>Best then begin Best := Run; Start := I-Run+1; end;
    end;
  end;
  if Width=8 then Exit(string.Join('.',Parts));
  if Start<0 then Exit(string.Join(':',Parts));
  Result := string.Join(':',Copy(Parts,0,Start))+'::'+
    string.Join(':',Copy(Parts,Start+Best,Length(Parts)));
end;

function CountAddresses(const A,B: string): string;
begin
  // Decimal long arithmetic for the inclusive count, including IPv6 /0.
  Result := '0';
  for var I := 1 to Length(A)+1 do
  begin
    var Carry := 1;
    var Factor := 1;
    if I<=Length(A) then
    begin
      Carry := Ord(B[I])-Ord(A[I]);
      Factor := 2;
    end;
    for var J := Length(Result) downto 1 do
    begin
      var D := (Ord(Result[J])-48)*Factor+Carry;
      if D<0 then begin D := D+10; Carry := -1; end else Carry := D div 10;
      Result[J] := Char(48+D mod 10);
    end;
    if Carry>0 then Result := '1'+Result;
  end;
end;

function CalculateRange(const Input: string; out R: TNetworkRange): Boolean;
var
  A,B: string;
begin
  R := Default(TNetworkRange);
  Result := False;
  var Text := Input.Trim;
  if (Text='') or (Length(Text)>100) then Exit;
  var Parts := Text.Split(['/','-']);
  if (Length(Parts)>2) or not ParseAddress(Parts[0].Trim,A) then Exit;
  B := A;
  var W := Length(A);
  if Length(Parts)=2 then
  begin
    var Tail := Parts[1].Trim;
    if Text.Contains('/') then
    begin
      if (Tail='') or (Length(Tail)>3) then Exit;
      for var C in Tail do if not CharInSet(C,['0'..'9']) then Exit;
      var Prefix := StrToInt(Tail);
      if Prefix>W then Exit;
      A := Copy(A,1,Prefix)+StringOfChar('0',W-Prefix);
      B := Copy(B,1,Prefix)+StringOfChar('1',W-Prefix);
    end
    else if not ParseAddress(Tail,B) or (Length(B)<>W) or (CompareStr(A,B)>0) then Exit;
  end;
  R.First := Address(A);
  R.Last := Address(B);
  R.Count := CountAddresses(A,B);
  var Blocks := TList<string>.Create;
  try
    repeat
      var P := W;
      while (P>0) and (A[P]='0') and
        (CompareStr(Copy(A,1,P-1)+StringOfChar('1',W-P+1),B)<=0) do Dec(P);
      Blocks.Add(Address(A)+'/'+P.ToString);
      while (P>0) and (A[P]='1') do Dec(P);
      if P=0 then Break;
      A := Copy(A,1,P-1)+'1'+StringOfChar('0',W-P);
    until CompareStr(A,B)>0;
    R.Blocks := Blocks.ToArray;
  finally
    Blocks.Free;
  end;
  Result := True;
end;

end.
