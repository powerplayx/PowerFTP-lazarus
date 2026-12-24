unit PowerFTP.Types;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Classes, DateUtils;

const
  PowerFTPVersion = '1.29';
  PowerFTPAppName = 'PowerFTP';

  PaneLocal = 'local';
  PaneBoth = 'both';
  PaneRemote = 'remote';

  ThemeDark = 'dark';
  ThemeLight = 'light';
  ThemeBlue = 'blue';

  ColumnKeyName = 'name';
  ColumnKeyExtension = 'extension';
  ColumnKeyPermission = 'permission';
  ColumnKeyOwner = 'owner';
  ColumnKeySize = 'size';
  ColumnKeyModified = 'modified';
  DefaultColumnOrder = 'name,extension,permission,owner,size,modified';

  ProtocolFTP = 'ftp';
  ProtocolFTPS = 'ftps';

  ServerDefaultPort = 2121;
  ReceiverLinkPrefix = 'powerftp://receiver?';

type
  TPathItemEvent = procedure(const Path: string) of object;
  TPathCancelEvent = function: Boolean of object;

  TSiteProfile = class(TObject)
  private
    function GetUseTLS: Boolean;
    function GetProtocolLabel: string;
    function GetUserLabel: string;
    function GetEndpointLabel: string;
  public
    Id: string;
    Name: string;
    Host: string;
    Port: Integer;
    Protocol: string;
    Username: string;
    Password: string;
    RemotePath: string;
    LocalPath: string;
    PassiveMode: Boolean;
    TrustInvalidCertificate: Boolean;
    constructor Create;
    function Clone: TSiteProfile;
    property UseTLS: Boolean read GetUseTLS;
    property ProtocolLabel: string read GetProtocolLabel;
    property UserLabel: string read GetUserLabel;
    property EndpointLabel: string read GetEndpointLabel;
  end;

  TAppSettings = class(TObject)
  private
    function GetUseTLS: Boolean;
  public
    Theme: string;
    LastSiteId: string;
    LocalPath: string;
    WindowWidth: Integer;
    WindowHeight: Integer;
    Maximized: Boolean;
    ShowRemotePane: Boolean;
    ShowHiddenFiles: Boolean;
    ZoomPercent: Integer;
    PaneMode: string;
    ColumnOrder: string;
    ServeRoot: string;
    ServeUsername: string;
    ServePassword: string;
    ServePort: Integer;
    ServeUseTls: Boolean;
    constructor Create;
    property ServeTLS: Boolean read GetUseTLS;
  end;

  TFileEntry = class(TObject)
  public
    Name: string;
    IsDirectory: Boolean;
    IsHidden: Boolean;
    Size: Int64;
    Modified: TDateTime;
    Permission: string;
    Owner: string;
    Checked: Boolean;
    constructor Create;
    function FileExtension: string;
    function Clone: TFileEntry;
  end;

  TReceiverInvite = class(TObject)
  public
    Host: string;
    Port: Integer;
    UseTls: Boolean;
    Username: string;
    Password: string;
    RemotePath: string;
    PassiveMode: Boolean;
    TrustInvalidCertificate: Boolean;
    constructor Create;
  end;

  TTransferKind = (tkUploadFile, tkDownloadFile, tkUploadFolder, tkDownloadFolder);
  TTransferStatus = (tsQueued, tsRunning, tsCompleted, tsFailed, tsCancelled);
  TTransferProgressEvent = procedure(BytesDone, BytesTotal: Int64) of object;
  TTransferBytesEvent = procedure(Delta: Int64) of object;

function AppZoomNormalize(Percent: Integer): Integer;
function PaneModeValid(const Mode: string): Boolean;
function PaneModeNormalize(const Mode: string): string;
function PaneModeDisplayName(const Mode: string): string;
function NormalizeColumnOrder(const Value: string): string;
function ColumnDisplayName(const Key: string): string;

function SiteId: string;
function MakeUniqueName(const Desired: string; Existing: TStrings): string;
function MakeDuplicateName(const AName: string; AIsDirectory: Boolean;
  Existing: TStrings): string;
function SanitizeLocalFileName(const RemoteName: string): string;

function ExtractFileExtension(const FileName: string): string;
function IsLocalHidden(const FullPath: string): Boolean;
function IsRemoteHidden(const Name: string): Boolean;

function RemoteNormalizeDirectory(const Path: string): string;
function RemoteNormalizeFile(const Path: string): string;
function RemoteValidName(const Name: string): Boolean;
function CombineRemotePath(const Directory, Name: string): string;
function CombineRemoteDirectory(const Directory, Name: string): string;
function ParentRemoteDirectory(const Directory: string): string;
function TryParseUnixMode(const Value: string; out Mode: LongInt): Boolean;
function UnixPermissionToModeText(const Permission: string; IsDirectory: Boolean): string;
function MatchesNameFilter(const Filter, Name: string): Boolean;

function FileSizeText(Size: Int64): string;
function ModTimeText(Value: TDateTime): string;
function UrlEncodeElement(const Value: string): string;
function ReceiverLinkEncode(Invite: TReceiverInvite): string;

implementation

uses
  strutils;

function UrlEncodeElement(const Value: string): string;
const
  Hex = '0123456789ABCDEF';
var
  i: Integer;
  b: Byte;
begin
  Result := '';
  for i := 1 to Length(Value) do
  begin
    b := Byte(Value[i]);
    if (b in [Ord('A')..Ord('Z'), Ord('a')..Ord('z'), Ord('0')..Ord('9'),
      Ord('-'), Ord('_'), Ord('.'), Ord('~')]) then
      Result := Result + Char(b)
    else
      Result := Result + '%' + Hex[(b shr 4) + 1] + Hex[(b and 15) + 1];
  end;
end;

constructor TSiteProfile.Create;
begin
  inherited Create;
  Id := '';
  Name := '';
  Host := '';
  Port := 21;
  Protocol := ProtocolFTP;
  Username := '';
  Password := '';
  RemotePath := '/';
  LocalPath := '';
  PassiveMode := True;
  TrustInvalidCertificate := False;
end;

function TSiteProfile.GetUseTLS: Boolean;
begin
  Result := SameText(Protocol, ProtocolFTPS);
end;

function TSiteProfile.GetProtocolLabel: string;
begin
  if UseTLS then
    Result := 'FTPS (TLS)'
  else
    Result := 'FTP';
end;

function TSiteProfile.GetUserLabel: string;
begin
  if Trim(Username) = '' then
    Result := 'anonymous'
  else
    Result := Username;
end;

function TSiteProfile.GetEndpointLabel: string;
begin
  Result := UserLabel + '@' + Host + ':' + IntToStr(Port);
end;

function TSiteProfile.Clone: TSiteProfile;
begin
  Result := TSiteProfile.Create;
  Result.Id := Id;
  Result.Name := Name;
  Result.Host := Host;
  Result.Port := Port;
  Result.Protocol := Protocol;
  Result.Username := Username;
  Result.Password := Password;
  Result.RemotePath := RemotePath;
  Result.LocalPath := LocalPath;
  Result.PassiveMode := PassiveMode;
  Result.TrustInvalidCertificate := TrustInvalidCertificate;
end;

constructor TAppSettings.Create;
begin
  inherited Create;
  Theme := ThemeDark;
  LastSiteId := '';
  LocalPath := '';
  WindowWidth := 1400;
  WindowHeight := 840;
  Maximized := False;
  ShowRemotePane := True;
  ShowHiddenFiles := False;
  ZoomPercent := 100;
  PaneMode := PaneBoth;
  ColumnOrder := DefaultColumnOrder;
  ServeRoot := '';
  ServeUsername := '';
  ServePassword := '';
  ServePort := ServerDefaultPort;
  ServeUseTls := True;
end;

function TAppSettings.GetUseTLS: Boolean;
begin
  Result := ServeUseTls;
end;

constructor TFileEntry.Create;
begin
  inherited Create;
  Name := '';
  IsDirectory := False;
  IsHidden := False;
  Size := 0;
  Modified := 0;
  Permission := '';
  Owner := '';
  Checked := False;
end;

function TFileEntry.FileExtension: string;
begin
  if IsDirectory then
    Result := ''
  else
    Result := ExtractFileExtension(Name);
end;

function TFileEntry.Clone: TFileEntry;
begin
  Result := TFileEntry.Create;
  Result.Name := Name;
  Result.IsDirectory := IsDirectory;
  Result.IsHidden := IsHidden;
  Result.Size := Size;
  Result.Modified := Modified;
  Result.Permission := Permission;
  Result.Owner := Owner;
  Result.Checked := Checked;
end;

constructor TReceiverInvite.Create;
begin
  inherited Create;
  Host := '';
  Port := ServerDefaultPort;
  UseTls := True;
  Username := '';
  Password := '';
  RemotePath := '/';
  PassiveMode := True;
  TrustInvalidCertificate := False;
end;

function AppZoomNormalize(Percent: Integer): Integer;
const
  Supported: array[0..3] of Integer = (80, 100, 125, 150);
var
  i, best, distance: Integer;
begin
  best := 100;
  for i := Low(Supported) to High(Supported) do
  begin
    distance := Abs(Percent - Supported[i]);
    if Abs(100 - Supported[i]) < Abs(100 - best) then
      best := Supported[i];
    if Percent = Supported[i] then
      Exit(Percent);
    if distance < Abs(Percent - best) then
      best := Supported[i];
  end;
  Result := best;
end;

function PaneModeValid(const Mode: string): Boolean;
var
  S: string;
begin
  S := LowerCase(Trim(Mode));
  Result := (S = PaneLocal) or (S = PaneBoth) or (S = PaneRemote);
end;

function PaneModeNormalize(const Mode: string): string;
var
  S: string;
begin
  S := LowerCase(Trim(Mode));
  if (S = PaneLocal) or (S = PaneRemote) then
    Result := S
  else
    Result := PaneBoth;
end;

function PaneModeDisplayName(const Mode: string): string;
begin
  Result := PaneModeNormalize(Mode);
  if Result = PaneLocal then
    Result := 'Local'
  else if Result = PaneRemote then
    Result := 'Remote'
  else
    Result := 'Both';
end;

function NormalizeColumnOrder(const Value: string): string;
const
  Keys: array[0..5] of string = (
    ColumnKeyName, ColumnKeyExtension, ColumnKeyPermission,
    ColumnKeyOwner, ColumnKeySize, ColumnKeyModified
  );
var
  Rest, Token: string;
  Seen: array[0..5] of Boolean;
  I, Comma: Integer;
  procedure AppendKey(const Key: string);
  begin
    if Result <> '' then
      Result := Result + ',';
    Result := Result + Key;
  end;
begin
  Result := '';
  for I := 0 to High(Seen) do
    Seen[I] := False;
  Rest := Trim(Value);
  while Rest <> '' do
  begin
    Comma := Pos(',', Rest);
    if Comma > 0 then
    begin
      Token := LowerCase(Trim(Copy(Rest, 1, Comma - 1)));
      Delete(Rest, 1, Comma);
    end
    else
    begin
      Token := LowerCase(Trim(Rest));
      Rest := '';
    end;
    for I := 0 to High(Keys) do
      if (Token = Keys[I]) and (not Seen[I]) then
      begin
        AppendKey(Keys[I]);
        Seen[I] := True;
        Break;
      end;
  end;
  for I := 0 to High(Keys) do
    if not Seen[I] then
      AppendKey(Keys[I]);
end;

function ColumnDisplayName(const Key: string): string;
begin
  if Key = ColumnKeyName then
    Result := 'Name'
  else if Key = ColumnKeyExtension then
    Result := 'File Extension'
  else if Key = ColumnKeyPermission then
    Result := 'Permission'
  else if Key = ColumnKeyOwner then
    Result := 'Owner'
  else if Key = ColumnKeySize then
    Result := 'Size'
  else if Key = ColumnKeyModified then
    Result := 'Modified'
  else
    Result := Key;
end;

function SiteId: string;
var
  G: TGUID;
  S: string;
begin
  if CreateGUID(G) <> 0 then
    S := GUIDToString(G)
  else
    S := IntToHex(GetTickCount64, 16) + IntToHex(Random(MaxInt), 8);
  S := StringReplace(S, '{', '', [rfReplaceAll]);
  S := StringReplace(S, '}', '', [rfReplaceAll]);
  S := StringReplace(S, '-', '', [rfReplaceAll]);
  Result := LowerCase(S);
end;

function MakeUniqueName(const Desired: string; Existing: TStrings): string;
var
  Base, Candidate: string;
  i: Integer;
  Used: TStringList;

  function ContainsName(const N: string): Boolean;
  var
    j: Integer;
  begin
    Result := False;
    if Used = nil then
      Exit;
    for j := 0 to Used.Count - 1 do
      if SameText(Used[j], N) then
      begin
        Result := True;
        Exit;
      end;
  end;

begin
  Base := Trim(Desired);
  if Base = '' then
    Base := 'Site';
  Used := TStringList.Create;
  try
    Used.CaseSensitive := False;
    if Existing <> nil then
      Used.Assign(Existing);
    if not ContainsName(Base) then
      Exit(Base);
    i := 2;
    while i < 10000 do
    begin
      Candidate := Base + ' (' + IntToStr(i) + ')';
      if not ContainsName(Candidate) then
        Exit(Candidate);
      Inc(i);
    end;
    Result := Base + ' (' + Copy(SiteId, 1, 6) + ')';
  finally
    Used.Free;
  end;
end;

function MakeDuplicateName(const AName: string; AIsDirectory: Boolean;
  Existing: TStrings): string;
var
  Stem, Ext: string;
  DotPos, I: Integer;
  Used: TStringList;
  Candidate: string;
begin
  Stem := AName;
  Ext := '';
  if not AIsDirectory then
  begin
    DotPos := LastDelimiter('.', AName);
    if DotPos > 1 then
    begin
      Stem := Copy(AName, 1, DotPos - 1);
      Ext := Copy(AName, DotPos, MaxInt);
    end;
  end;
  Used := TStringList.Create;
  try
    Used.CaseSensitive := False;
    if Existing <> nil then
      Used.Assign(Existing);
    Candidate := Stem + ' - Copy' + Ext;
    if Used.IndexOf(Candidate) < 0 then
      Exit(Candidate);
    I := 2;
    while I < 10000 do
    begin
      Candidate := Stem + ' - Copy (' + IntToStr(I) + ')' + Ext;
      if Used.IndexOf(Candidate) < 0 then
        Exit(Candidate);
      Inc(I);
    end;
    Result := Stem + ' - Copy (' + Copy(SiteId, 1, 6) + ')' + Ext;
  finally
    Used.Free;
  end;
end;

function SanitizeLocalFileName(const RemoteName: string): string;
var
  Name: string;
  i: Integer;
  C: Char;
  Stem: string;
  DotPos: Integer;
const
  Reserved: array[0..21] of string = ('CON', 'PRN', 'AUX', 'NUL',
    'COM1', 'COM2', 'COM3', 'COM4', 'COM5', 'COM6', 'COM7', 'COM8', 'COM9',
    'LPT1', 'LPT2', 'LPT3', 'LPT4', 'LPT5', 'LPT6', 'LPT7', 'LPT8', 'LPT9');
begin
  if RemoteName = '' then
    Name := '_'
  else
    Name := RemoteName;
  for i := 1 to Length(Name) do
  begin
    C := Name[i];
    if (C in ['<', '>', ':', '"', '/', '\', '|', '?', '*']) or (Ord(C) < 32) then
      Name[i] := '_';
  end;
  while (Length(Name) > 0) and (Name[Length(Name)] in [' ', '.']) do
    Delete(Name, Length(Name), 1);
  if (Name = '') or (Name = '.') or (Name = '..') then
    Name := '_';
  Stem := UpperCase(Name);
  DotPos := Pos('.', Stem);
  if DotPos > 0 then
    Stem := Copy(Stem, 1, DotPos - 1);
  for i := Low(Reserved) to High(Reserved) do
    if Stem = Reserved[i] then
    begin
      Name := '_' + Name;
      Break;
    end;
  if Length(Name) > 200 then
    Name := Copy(Name, 1, 200);
  Result := Name;
end;

function ExtractFileExtension(const FileName: string): string;
var
  Trimmed: string;
  Dot: Integer;
begin
  Result := '';
  if FileName = '' then
    Exit;
  Trimmed := TrimRight(FileName);
  while (Length(Trimmed) > 0) and (Trimmed[Length(Trimmed)] in [' ', '.']) do
    Delete(Trimmed, Length(Trimmed), 1);
  Dot := LastDelimiter('.', Trimmed);
  if (Dot <= 1) or (Dot >= Length(Trimmed)) then
    Exit;
  Result := Trim(Copy(Trimmed, Dot + 1, MaxInt));
end;

function IsLocalHidden(const FullPath: string): Boolean;
var
  Attr: LongInt;
  Name: string;
begin
  Name := ExtractFileName(FullPath);
  Result := (Name <> '') and (Name[1] = '.');
  if not Result then
  begin
    Attr := FileGetAttr(FullPath);
    if Attr <> -1 then
      Result := ((Attr and faHidden) <> 0) or ((Attr and faSysFile) <> 0);
  end;
end;

function IsRemoteHidden(const Name: string): Boolean;
begin
  Result := (Name <> '') and (Name[1] = '.');
end;

function RemoteNormalizeDirectory(const Path: string): string;
begin
  Result := RemoteNormalizeFile(Path);
  if Result <> '/' then
    Result := Result + '/';
end;

function RemoteNormalizeFile(const Path: string): string;
var
  Value, Raw: string;
  Parts: TStringList;
  i: Integer;
  P: string;
begin
  if Trim(Path) = '' then
    Exit('/');
  Value := StringReplace(Trim(Path), '\', '/', [rfReplaceAll]);
  Parts := TStringList.Create;
  try
    P := '';
    for i := 1 to Length(Value) do
    begin
      if Value[i] = '/' then
      begin
        if P <> '' then
          Parts.Add(P);
        P := '';
      end
      else
        P := P + Value[i];
    end;
    if P <> '' then
      Parts.Add(P);
    for i := 0 to Parts.Count - 1 do
    begin
      Raw := Parts[i];
      if (Raw = '') or (Raw = '.') then
        Continue;
      if Raw = '..' then
      begin
        if Parts.Count > 0 then
          Parts.Delete(i);
        Continue;
      end;
    end;
    // A clean second pass to resolve the '..' entries iteratively.
    i := 0;
    while i < Parts.Count do
    begin
      if Parts[i] = '..' then
      begin
        Parts.Delete(i);
        if i > 0 then
          Parts.Delete(i - 1);
        if i > 0 then
          Dec(i);
      end
      else if (Parts[i] = '') or (Parts[i] = '.') then
        Parts.Delete(i)
      else
        Inc(i);
    end;
    Result := '';
    for i := 0 to Parts.Count - 1 do
      if Parts[i] <> '' then
        Result := Result + '/' + Parts[i];
    if Result = '' then
      Result := '/';
  finally
    Parts.Free;
  end;
end;

function RemoteValidName(const Name: string): Boolean;
begin
  Result := (Name <> '') and (Name <> '.') and (Name <> '..') and
    (Pos('/', Name) = 0) and (Pos(#0, Name) = 0);
end;

function CombineRemotePath(const Directory, Name: string): string;
begin
  if not RemoteValidName(Name) then
    raise Exception.Create('The item name is not valid for a remote path.');
  Result := RemoteNormalizeDirectory(Directory) + Name;
end;

function CombineRemoteDirectory(const Directory, Name: string): string;
begin
  Result := CombineRemotePath(Directory, Name) + '/';
end;

function ParentRemoteDirectory(const Directory: string): string;
var
  S: string;
  Slash: Integer;
begin
  S := RemoteNormalizeDirectory(Directory);
  if S = '/' then
    Exit('/');
  // RemoteNormalizeDirectory always appends a slash. Remove it so the
  // delimiter search finds the parent separator rather than the current one.
  while (Length(S) > 1) and (S[Length(S)] = '/') do
    Delete(S, Length(S), 1);
  Slash := LastDelimiter('/', S);
  if Slash <= 0 then
    Result := '/'
  else
    Result := Copy(S, 1, Slash);
end;

function TryParseUnixMode(const Value: string; out Mode: LongInt): Boolean;
var
  S: string;
  I: Integer;
  Digit: LongInt;
begin
  Result := False;
  Mode := 0;
  S := Trim(Value);
  if (Length(S) < 3) or (Length(S) > 4) then
    Exit;
  Digit := 0;
  for I := 1 to Length(S) do
  begin
    if (S[I] < '0') or (S[I] > '7') then
      Exit;
    Digit := Digit * 8 + (Ord(S[I]) - Ord('0'));
  end;
  Mode := Digit;
  Result := True;
end;

function UnixPermissionToModeText(const Permission: string; IsDirectory: Boolean): string;
var
  P: string;
  Group, Digit, Special: Integer;
  XBit: Char;
begin
  P := Trim(Permission);
  if Length(P) < 10 then
  begin
    if IsDirectory then
      Exit('755');
    Exit('644');
  end;
  Special := 0;
  if P[4] in ['s', 'S'] then
    Inc(Special, 4);
  if P[7] in ['s', 'S'] then
    Inc(Special, 2);
  if P[10] in ['t', 'T'] then
    Inc(Special, 1);
  Result := '';
  for Group := 0 to 2 do
  begin
    Digit := 0;
    if P[2 + Group * 3] = 'r' then
      Inc(Digit, 4);
    if P[3 + Group * 3] = 'w' then
      Inc(Digit, 2);
    XBit := P[4 + Group * 3];
    if XBit in ['x', 's', 't'] then
      Inc(Digit, 1);
    Result := Result + IntToStr(Digit);
  end;
  if Special > 0 then
    Result := IntToStr(Special) + Result;
end;

function WildcardMatch(const Pattern, Text: string): Boolean;
var
  P, T, StarP, StarT: Integer;
begin
  P := 1;
  T := 1;
  StarP := 0;
  StarT := 0;
  while T <= Length(Text) do
  begin
    if (P <= Length(Pattern)) and
       ((Pattern[P] = '?') or (Pattern[P] = Text[T])) then
    begin
      Inc(P);
      Inc(T);
    end
    else if (P <= Length(Pattern)) and (Pattern[P] = '*') then
    begin
      StarP := P;
      StarT := T;
      Inc(P);
    end
    else if StarP > 0 then
    begin
      P := StarP + 1;
      Inc(StarT);
      T := StarT;
    end
    else
      Exit(False);
  end;
  while (P <= Length(Pattern)) and (Pattern[P] = '*') do
    Inc(P);
  Result := P > Length(Pattern);
end;

function MatchesNameFilter(const Filter, Name: string): Boolean;
var
  F, N: string;
begin
  F := LowerCase(Trim(Filter));
  if F = '' then
    Exit(True);
  N := LowerCase(Name);
  if (Pos('*', F) = 0) and (Pos('?', F) = 0) then
    Exit(Pos(F, N) > 0);
  if F = '*.*' then
    Exit(True);
  Result := WildcardMatch(F, N);
end;

function FileSizeText(Size: Int64): string;
const
  Units: array[0..4] of string = ('B', 'KB', 'MB', 'GB', 'TB');
var
  Value: Extended;
  U: Integer;
begin
  if Size < 0 then
    Exit('-');
  Value := Size;
  U := 0;
  while (Value >= 1024) and (U < High(Units)) do
  begin
    Value := Value / 1024;
    Inc(U);
  end;
  if U = 0 then
    Result := IntToStr(Size) + ' B'
  else if Value >= 100 then
    Result := FormatFloat('0', Value) + ' ' + Units[U]
  else if Value >= 10 then
    Result := FormatFloat('0.0', Value) + ' ' + Units[U]
  else
    Result := FormatFloat('0.00', Value) + ' ' + Units[U];
end;

function ModTimeText(Value: TDateTime): string;
begin
  if Value = 0 then
    Result := '—'
  else
    Result := FormatDateTime('yyyy"-"mm"-"dd hh":"nn":"ss', Value);
end;

function ReceiverLinkEncode(Invite: TReceiverInvite): string;
  procedure Add(const Key, Value: string);
  begin
    if Result <> ReceiverLinkPrefix then
      Result := Result + '&';
    Result := Result + Key + '=' + UrlEncodeElement(Value);
  end;
begin
  Result := ReceiverLinkPrefix;
  Add('v', '1');
  Add('host', Invite.Host);
  Add('port', IntToStr(Invite.Port));
  if Invite.UseTls then
    Add('tls', '1')
  else
    Add('tls', '0');
  Add('user', Invite.Username);
  Add('pass', Invite.Password);
  if Invite.RemotePath = '' then
    Add('path', '/')
  else
    Add('path', Invite.RemotePath);
  if Invite.PassiveMode then
    Add('passive', '1')
  else
    Add('passive', '0');
  if Invite.TrustInvalidCertificate then
    Add('trust', '1')
  else
    Add('trust', '0');
end;

initialization
  RandSeed := GetTickCount64 and $7FFFFFFF;

end.
