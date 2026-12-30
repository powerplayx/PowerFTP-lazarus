unit PowerFTP.Hash;

{$mode objfpc}{$H+}

interface

uses
  SysUtils;

function SHA256String(const Value: string): string;
function SHA256FileHex(const FileName: string; out Hash: string): Boolean;

implementation

uses
  Classes;

type
  TSHA256 = class(TObject)
  private
    FState: array[0..7] of LongWord;
    FBuffer: array[0..63] of Byte;
    FBufferLen: Integer;
    FTotalBytes: QWord;
    procedure Transform;
  public
    constructor Create;
    procedure UpdateBuffer(const Data; Len: Integer);
    function FinalHex: string;
  end;

const
  SHA256K: array[0..63] of LongWord = (
    $428A2F98, $71374491, $B5C0FBCF, $E9B5DBA5, $3956C25B, $59F111F1, $923F82A4, $AB1C5ED5,
    $D807AA98, $12835B01, $243185BE, $550C7DC3, $72BE5D74, $80DEB1FE, $9BDC06A7, $C19BF174,
    $E49B69C1, $EFBE4786, $0FC19DC6, $240CA1CC, $2DE92C6F, $4A7484AA, $5CB0A9DC, $76F988DA,
    $983E5152, $A831C66D, $B00327C8, $BF597FC7, $C6E00BF3, $D5A79147, $06CA6351, $14292967,
    $27B70A85, $2E1B2138, $4D2C6DFC, $53380D13, $650A7354, $766A0ABB, $81C2C92E, $92722C85,
    $A2BFE8A1, $A81A664B, $C24B8B70, $C76C51A3, $D192E819, $D6990624, $F40E3585, $106AA070,
    $19A4C116, $1E376C08, $2748774C, $34B0BCB5, $391C0CB3, $4ED8AA4A, $5B9CCA4F, $682E6FF3,
    $748F82EE, $78A5636F, $84C87814, $8CC70208, $90BEFFFA, $A4506CEB, $BEF9A3F7, $C67178F2);

function RotRight(Value: LongWord; Count: Byte): LongWord; inline;
begin
  Result := (Value shr Count) or (Value shl (32 - Count));
end;

constructor TSHA256.Create;
begin
  inherited Create;
  FState[0] := $6A09E667;
  FState[1] := $BB67AE85;
  FState[2] := $3C6EF372;
  FState[3] := $A54FF53A;
  FState[4] := $510E527F;
  FState[5] := $9B05688C;
  FState[6] := $1F83D9AB;
  FState[7] := $5BE0CD19;
  FBufferLen := 0;
  FTotalBytes := 0;
end;

procedure TSHA256.Transform;
var
  W: array[0..63] of LongWord;
  A, B, C, D, E, F, G, H: LongWord;
  I: Integer;
  S0, S1, Ch, Maj, Temp1, Temp2: LongWord;
begin
  for I := 0 to 15 do
    W[I] := (LongWord(FBuffer[I * 4]) shl 24) or
      (LongWord(FBuffer[I * 4 + 1]) shl 16) or
      (LongWord(FBuffer[I * 4 + 2]) shl 8) or
      LongWord(FBuffer[I * 4 + 3]);
  for I := 16 to 63 do
  begin
    S0 := RotRight(W[I - 15], 7) xor RotRight(W[I - 15], 18) xor (W[I - 15] shr 3);
    S1 := RotRight(W[I - 2], 17) xor RotRight(W[I - 2], 19) xor (W[I - 2] shr 10);
    W[I] := W[I - 16] + S0 + W[I - 7] + S1;
  end;

  A := FState[0];
  B := FState[1];
  C := FState[2];
  D := FState[3];
  E := FState[4];
  F := FState[5];
  G := FState[6];
  H := FState[7];
  for I := 0 to 63 do
  begin
    S1 := RotRight(E, 6) xor RotRight(E, 11) xor RotRight(E, 25);
    Ch := (E and F) xor ((not E) and G);
    Temp1 := H + S1 + Ch + SHA256K[I] + W[I];
    S0 := RotRight(A, 2) xor RotRight(A, 13) xor RotRight(A, 22);
    Maj := (A and B) xor (A and C) xor (B and C);
    Temp2 := S0 + Maj;
    H := G;
    G := F;
    F := E;
    E := D + Temp1;
    D := C;
    C := B;
    B := A;
    A := Temp1 + Temp2;
  end;

  Inc(FState[0], A);
  Inc(FState[1], B);
  Inc(FState[2], C);
  Inc(FState[3], D);
  Inc(FState[4], E);
  Inc(FState[5], F);
  Inc(FState[6], G);
  Inc(FState[7], H);
end;

procedure TSHA256.UpdateBuffer(const Data; Len: Integer);
var
  P: PByte;
  Take: Integer;
begin
  if Len <= 0 then
    Exit;
  Inc(FTotalBytes, QWord(Len));
  P := @Data;
  while Len > 0 do
  begin
    if (FBufferLen = 0) and (Len >= 64) then
    begin
      Move(P^, FBuffer[0], 64);
      Transform;
      Inc(P, 64);
      Dec(Len, 64);
      Continue;
    end;
    Take := 64 - FBufferLen;
    if Take > Len then
      Take := Len;
    Move(P^, FBuffer[FBufferLen], Take);
    Inc(FBufferLen, Take);
    Inc(P, Take);
    Dec(Len, Take);
    if FBufferLen = 64 then
    begin
      Transform;
      FBufferLen := 0;
    end;
  end;
end;

function TSHA256.FinalHex: string;
var
  Bits: QWord;
  I: Integer;
begin
  Bits := FTotalBytes * 8;
  FBuffer[FBufferLen] := $80;
  Inc(FBufferLen);
  if FBufferLen > 56 then
  begin
    if FBufferLen < 64 then
      FillChar(FBuffer[FBufferLen], 64 - FBufferLen, 0);
    Transform;
    FBufferLen := 0;
  end;
  FillChar(FBuffer[FBufferLen], 56 - FBufferLen, 0);
  for I := 0 to 7 do
    FBuffer[56 + I] := Byte((Bits shr (56 - I * 8)) and $FF);
  Transform;

  Result := '';
  for I := 0 to 7 do
    Result := Result + LowerCase(IntToHex(FState[I], 8));
end;

function SHA256String(const Value: string): string;
var
  Hash: TSHA256;
begin
  Hash := TSHA256.Create;
  try
    if Length(Value) > 0 then
      Hash.UpdateBuffer(Value[1], Length(Value));
    Result := Hash.FinalHex;
  finally
    Hash.Free;
  end;
end;

function SHA256FileHex(const FileName: string; out Hash: string): Boolean;
var
  Stream: TFileStream;
  Context: TSHA256;
  Buffer: array[0..65535] of Byte;
  ReadCount: Integer;
begin
  Result := False;
  Hash := '';
  try
    Stream := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
    try
      Context := TSHA256.Create;
      try
        repeat
          ReadCount := Stream.Read(Buffer, SizeOf(Buffer));
          if ReadCount > 0 then
            Context.UpdateBuffer(Buffer, ReadCount);
        until ReadCount = 0;
        Hash := Context.FinalHex;
        Result := True;
      finally
        Context.Free;
      end;
    finally
      Stream.Free;
    end;
  except
    Result := False;
    Hash := '';
  end;
end;

end.
