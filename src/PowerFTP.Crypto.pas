unit PowerFTP.Crypto;

{$mode objfpc}{$H+}

interface

uses
  SysUtils;

type
  TCredentialCipher = class(TObject)
  private
    FKeyPath: string;
    FEncKey: AnsiString;
    FMacKey: AnsiString;
    FLoaded: Boolean;
    FLastError: string;
    function LoadOrCreateKey: Boolean;
    function PadBlock(const Data: AnsiString): AnsiString;
    function UnpadBlock(const Data: AnsiString): AnsiString;
  public
    constructor Create(const DataDirectory: string);
    function Protect(const PlainText: string): string;
    function Unprotect(const ProtectedText: string): string;
    property LastError: string read FLastError;
    property KeyPath: string read FKeyPath;
  end;

function ProtectText(const PlainText, DataDirectory: string): string;
function UnprotectText(const ProtectedText, DataDirectory: string): string;

implementation

uses
  Classes,
  synacode, synacrypt
{$IFDEF UNIX}
  , BaseUnix
{$ENDIF}
  ;

const
  CipherPrefix = 'pfa1:';

{$IFDEF WINDOWS}
function SystemFunction036(var Buffer; Length: LongWord): Boolean; stdcall;
  external 'advapi32.dll' name 'SystemFunction036';
{$ENDIF}

function RandomBytes(Count: Integer): AnsiString;
{$IFDEF UNIX}
var
  FS: TFileStream;
  Got: LongInt;
{$ENDIF}
begin
  SetLength(Result, Count);
  if Count <= 0 then
    Exit;
{$IFDEF UNIX}
  FS := TFileStream.Create('/dev/urandom', fmOpenRead or fmShareDenyNone);
  try
    Got := FS.Read(Result[1], Count);
    if Got < Count then
      raise Exception.Create('The operating system did not provide enough random bytes.');
  finally
    FS.Free;
  end;
{$ELSE}
  {$IFDEF WINDOWS}
  if not SystemFunction036(Result[1], Count) then
    raise Exception.Create('Could not obtain secure random bytes.');
  {$ELSE}
  Randomize;
  while Count > 0 do
  begin
    Result[Count] := AnsiChar(Random(256));
    Dec(Count);
  end;
  {$ENDIF}
{$ENDIF}
end;

function TCredentialCipher.LoadOrCreateKey: Boolean;
var
  FS: TFileStream;
  Data: AnsiString;
begin
  Result := False;
  FLastError := '';
  if FileExists(FKeyPath) then
  begin
    try
      FS := TFileStream.Create(FKeyPath, fmOpenRead or fmShareDenyWrite);
      try
        SetLength(Data, FS.Size);
        if Length(Data) > 0 then
          FS.ReadBuffer(Data[1], Length(Data));
      finally
        FS.Free;
      end;
    except
      on E: Exception do
      begin
        FLastError := 'Could not read the credential key: ' + E.Message;
        Exit;
      end;
    end;
    if Length(Data) <> 48 then
    begin
      FLastError := 'The credential key file has an unexpected length.';
      Exit;
    end;
  end
  else
  begin
    Data := RandomBytes(48);
    try
      FS := TFileStream.Create(FKeyPath, fmCreate);
      try
        if Length(Data) > 0 then
          FS.WriteBuffer(Data[1], Length(Data));
      finally
        FS.Free;
      end;
    except
      on E: Exception do
      begin
        FLastError := 'Could not create the credential key: ' + E.Message;
        Exit;
      end;
    end;
{$IFDEF UNIX}
    try
      fpChmod(FKeyPath, &600);
    except
      // Permission hardening is best-effort on unusual filesystems.
    end;
{$ENDIF}
  end;
  FEncKey := Copy(Data, 1, 32);
  FMacKey := Copy(Data, 33, 16);
  FLoaded := True;
  Result := True;
end;

function TCredentialCipher.PadBlock(const Data: AnsiString): AnsiString;
var
  Pad, I: Integer;
begin
  Pad := 16 - (Length(Data) mod 16);
  if Pad = 0 then
    Pad := 16;
  Result := Data;
  for I := 1 to Pad do
    Result := Result + AnsiChar(Pad);
end;

function TCredentialCipher.UnpadBlock(const Data: AnsiString): AnsiString;
var
  Pad, I: Integer;
  Valid: Boolean;
begin
  Result := '';
  if (Length(Data) = 0) or ((Length(Data) mod 16) <> 0) then
    Exit;
  Pad := Ord(Data[Length(Data)]);
  if (Pad < 1) or (Pad > 16) then
    Exit;
  Valid := True;
  for I := Length(Data) - Pad + 1 to Length(Data) do
    if Ord(Data[I]) <> Pad then
    begin
      Valid := False;
      Break;
    end;
  if not Valid then
    Exit;
  Result := Copy(Data, 1, Length(Data) - Pad);
end;

constructor TCredentialCipher.Create(const DataDirectory: string);
begin
  inherited Create;
  FKeyPath := IncludeTrailingPathDelimiter(DataDirectory) + 'credentials.key';
  FEncKey := '';
  FMacKey := '';
  FLoaded := False;
  FLastError := '';
end;

function TCredentialCipher.Protect(const PlainText: string): string;
var
  IV, Padded, Encrypted, Mac, Blob: AnsiString;
  Cipher: TSynaAes;
begin
  Result := '';
  if PlainText = '' then
    Exit;
  if not FLoaded and not LoadOrCreateKey then
    Exit;
  IV := RandomBytes(16);
  Padded := PadBlock(AnsiString(PlainText));
  Cipher := TSynaAes.Create(FEncKey);
  try
    Cipher.SetIV(IV);
    Encrypted := Cipher.EncryptCBC(Padded);
  finally
    Cipher.Free;
  end;
  Mac := HMAC_SHA1(IV + Encrypted, FMacKey);
  Blob := IV + Mac + Encrypted;
  Result := CipherPrefix + EncodeBase64(Blob);
end;

function TCredentialCipher.Unprotect(const ProtectedText: string): string;
var
  Blob, IV, Mac, Encrypted, ExpectedMac, Decrypted, Padded: AnsiString;
  Cipher: TSynaAes;
begin
  Result := '';
  if ProtectedText = '' then
    Exit;
  if Copy(ProtectedText, 1, Length(CipherPrefix)) <> CipherPrefix then
    Exit;
  if not FLoaded and not LoadOrCreateKey then
    Exit;
  try
    Blob := DecodeBase64(Copy(ProtectedText, Length(CipherPrefix) + 1, MaxInt));
  except
    Exit;
  end;
  if Length(Blob) < 16 + 20 + 16 then
    Exit;
  IV := Copy(Blob, 1, 16);
  Mac := Copy(Blob, 17, 20);
  Encrypted := Copy(Blob, 37, MaxInt);
  if (Length(Encrypted) mod 16) <> 0 then
    Exit;
  ExpectedMac := HMAC_SHA1(IV + Encrypted, FMacKey);
  if Length(Mac) <> Length(ExpectedMac) then
    Exit;
  if Mac <> ExpectedMac then
    Exit;
  Cipher := TSynaAes.Create(FEncKey);
  try
    Cipher.SetIV(IV);
    Decrypted := Cipher.DecryptCBC(Encrypted);
  finally
    Cipher.Free;
  end;
  Padded := UnpadBlock(Decrypted);
  if Padded = '' then
    Exit;
  Result := Padded;
end;

function ProtectText(const PlainText, DataDirectory: string): string;
var
  Cipher: TCredentialCipher;
begin
  Cipher := TCredentialCipher.Create(DataDirectory);
  try
    Result := Cipher.Protect(PlainText);
  finally
    Cipher.Free;
  end;
end;

function UnprotectText(const ProtectedText, DataDirectory: string): string;
var
  Cipher: TCredentialCipher;
begin
  Cipher := TCredentialCipher.Create(DataDirectory);
  try
    Result := Cipher.Unprotect(ProtectedText);
  finally
    Cipher.Free;
  end;
end;

end.
