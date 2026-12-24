unit PowerFTP.Server;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, SyncObjs, blcksock, PowerFTP.Types;

type
  TFTPServer = class;

  TAcceptThread = class(TThread)
  private
    FServer: TFTPServer;
  protected
    procedure Execute; override;
  public
    constructor Create(AServer: TFTPServer);
  end;

  TFTPServeClient = class(TThread)
  private
    FServer: TFTPServer;
    FControl: TTCPBlockSocket;
    FData: TTCPBlockSocket;
    FDataListener: TTCPBlockSocket;
    FUseTls: Boolean;
    FTlsActive: Boolean;
    FProtP: Boolean;
    FAuthenticated: Boolean;
    FPendingUser: string;
    FCwd: string;
    FRenameFrom: string;
    FRestOffset: Int64;
    FStop: Boolean;
    FLastDataError: string;
    function Stopping: Boolean;
    function Reply(Code: Integer; const Text: string): Boolean;
    function ReplyLines(Code: Integer; const Lines: array of string): Boolean;
    function ReadCommand(out Cmd, Arg: string): Boolean;
    function ResolveVirtual(const Arg: string; ForDirectory: Boolean; out Virtual, Local: string): Boolean;
    function ResolveLocalSafe(const Virtual: string; ForDirectory: Boolean; out Local: string): Boolean;
    function IsChainSafe(const LocalPath: string; IncludeFinal: Boolean): Boolean;
    function BuildListing(const Virtual: string; Mlsd: Boolean; out Listing: string; out Error: string): Boolean;
    function PreparePassive: Boolean;
    function OpenDataConnection(DataTimeout: Integer): Boolean;
    procedure CloseDataSockets;
    function RequireDataProtection: Boolean;
    function AuthRequired: Boolean;
    function HandleList(const Arg: string; Mlsd: Boolean): Boolean;
    function HandleMlsd(const Arg: string): Boolean;
    function HandleNlst(const Arg: string): Boolean;
    function HandleRetr(const Arg: string): Boolean;
    function HandleStor(const Arg: string): Boolean;
    function HandleDele(const Arg: string): Boolean;
    function HandleMkd(const Arg: string): Boolean;
    function HandleRmd(const Arg: string): Boolean;
    function HandleCwd(const Arg: string): Boolean;
    function HandleCdup: Boolean;
    function HandleSize(const Arg: string): Boolean;
    function HandleMdtm(const Arg: string): Boolean;
    function HandleRnfr(const Arg: string): Boolean;
    function HandleRnto(const Arg: string): Boolean;
    function HandleAuthTls: Boolean;
    function HandleSite(const Arg: string): Boolean;
    procedure HandleClient;
  protected
    procedure Execute; override;
  public
    constructor Create(AServer: TFTPServer; ASocket: TTCPBlockSocket);
    destructor Destroy; override;
    procedure RequestStop;
  end;

  TFTPServer = class(TObject)
  private
    FRootPath: string;
    FUsername: string;
    FPassword: string;
    FPort: Integer;
    FUseTls: Boolean;
    FRunning: Boolean;
    FStopping: Boolean;
    FListener: TTCPBlockSocket;
    FAcceptThread: TAcceptThread;
    FClients: TList;
    FLock: TCriticalSection;
    FCertificate: AnsiString;
    FPrivateKey: AnsiString;
    FLastFile: string;
    FLastFileTime: TDateTime;
    FLastError: string;
    FLogText: string;
    function GetStopping: Boolean;
    procedure SetStopping(Value: Boolean);
    function BuildCertificate(out Error: string): Boolean;
    procedure AddClient(AClient: TFTPServeClient);
    procedure ReapFinishedClients;
  public
    constructor Create;
    destructor Destroy; override;
    function Start(const ARoot, AUsername, APassword: string; APort: Integer;
      AUseTls: Boolean; out Error: string): Boolean;
    procedure Stop;
    function Running: Boolean;
    function ClientCount: Integer;
    function LastReceivedFile: string;
    function LastReceivedTime: TDateTime;
    function Username: string;
    function Password: string;
    function Port: Integer;
    function UseTLS: Boolean;
    function RootPath: string;
    function Certificate: AnsiString;
    function PrivateKey: AnsiString;
    procedure RecordReceived(const FileName: string);
    procedure AddLog(const Text: string);
    property Stopping: Boolean read GetStopping write SetStopping;
    property LastError: string read FLastError;
  end;

implementation

uses
  {$IFDEF UNIX}BaseUnix,{$ENDIF}
  ssl_openssl3, DateUtils, Math, synsock, PowerFTP.FileOps;

type
  TServerSSL = class(TSSLOpenSSL3)
  public
    function MakeSelfSigned(const Host: string): Boolean;
  end;

function TServerSSL.MakeSelfSigned(const Host: string): Boolean;
begin
  Result := CreateSelfSignedCert(Host);
end;

const
  MonthNames: array[0..11] of string = ('Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec');

function IsSymlinkPath(const Path: string): Boolean;
{$IFDEF UNIX}
var
  St: Stat;
{$ENDIF}
begin
{$IFDEF UNIX}
  Result := (FpLStat(Path, St) = 0) and FpS_ISLNK(St.st_mode);
{$ELSE}
  Result := (FileGetAttr(Path) and faSymLink) <> 0;
{$ENDIF}
end;

function UnixModeText(const LocalPath: string; IsDirectory: Boolean): string;
{$IFDEF UNIX}
var
  St: Stat;
  Mode: LongInt;
  I, Bits: Integer;
{$ENDIF}
begin
{$IFDEF UNIX}
  if FpStat(LocalPath, St) = 0 then
    Mode := St.st_mode
  else if IsDirectory then
    Mode := &755
  else
    Mode := &644;
  Result := '-';
  if IsDirectory then
    Result := 'd';
  for I := 0 to 2 do
  begin
    Bits := (Mode shr (6 - I * 3)) and 7;
    if (Bits and 4) <> 0 then Result := Result + 'r' else Result := Result + '-';
    if (Bits and 2) <> 0 then Result := Result + 'w' else Result := Result + '-';
    if (Bits and 1) <> 0 then Result := Result + 'x' else Result := Result + '-';
  end;
{$ELSE}
  if IsDirectory then
    Result := 'drwxr-xr-x'
  else
    Result := '-rw-r--r--';
{$ENDIF}
end;

function OctalDigits(const Mode: LongInt): string;
begin
  Result := IntToStr((Mode shr 9) and 7) + IntToStr((Mode shr 6) and 7) +
    IntToStr((Mode shr 3) and 7) + IntToStr(Mode and 7);
end;

function ModeOctalText(const LocalPath: string; IsDirectory: Boolean): string;
{$IFDEF UNIX}
var
  St: Stat;
  Mode: LongInt;
{$ENDIF}
begin
{$IFDEF UNIX}
  if FpStat(LocalPath, St) = 0 then
    Mode := St.st_mode
  else if IsDirectory then
    Mode := &755
  else
    Mode := &644;
  Result := OctalDigits(Mode);
{$ELSE}
  if IsDirectory then
    Result := '0755'
  else
    Result := '0644';
{$ENDIF}
end;

function SafeProtocolName(const Name: string): string;
begin
  Result := StringReplace(Name, #13, '?', [rfReplaceAll]);
  Result := StringReplace(Result, #10, '?', [rfReplaceAll]);
end;

function SafeProtocolNameAllowed(const Name: string): Boolean;
begin
  Result := (Pos(#13, Name) = 0) and (Pos(#10, Name) = 0);
end;

function TFTPServer.GetStopping: Boolean;
begin
  Result := FStopping;
end;

procedure TFTPServer.SetStopping(Value: Boolean);
begin
  FStopping := Value;
end;

procedure TFTPServer.AddLog(const Text: string);
begin
  FLock.Enter;
  try
    FLogText := FormatDateTime('hh:nn:ss', Now) + ' ' + Text;
  finally
    FLock.Leave;
  end;
end;

constructor TFTPServer.Create;
begin
  inherited Create;
  FClients := TList.Create;
  FLock := TCriticalSection.Create;
  FRunning := False;
  FStopping := False;
  FPort := ServerDefaultPort;
  FUseTls := True;
  FCertificate := '';
  FPrivateKey := '';
  FLastFile := '';
  FLastFileTime := 0;
  FLastError := '';
  FRootPath := '';
  FListener := nil;
  FAcceptThread := nil;
end;

destructor TFTPServer.Destroy;
begin
  Stop;
  FClients.Free;
  FLock.Free;
  inherited Destroy;
end;

function TFTPServer.Running: Boolean;
begin
  Result := FRunning;
end;

function TFTPServer.ClientCount: Integer;
begin
  FLock.Enter;
  try
    Result := FClients.Count;
  finally
    FLock.Leave;
  end;
end;

function TFTPServer.LastReceivedFile: string;
begin
  FLock.Enter;
  try
    Result := FLastFile;
  finally
    FLock.Leave;
  end;
end;

function TFTPServer.LastReceivedTime: TDateTime;
begin
  FLock.Enter;
  try
    Result := FLastFileTime;
  finally
    FLock.Leave;
  end;
end;

function TFTPServer.Username: string;
begin
  Result := FUsername;
end;

function TFTPServer.Password: string;
begin
  Result := FPassword;
end;

function TFTPServer.Port: Integer;
begin
  Result := FPort;
end;

function TFTPServer.UseTLS: Boolean;
begin
  Result := FUseTls;
end;

function TFTPServer.RootPath: string;
begin
  Result := FRootPath;
end;

function TFTPServer.Certificate: AnsiString;
begin
  Result := FCertificate;
end;

function TFTPServer.PrivateKey: AnsiString;
begin
  Result := FPrivateKey;
end;

procedure TFTPServer.RecordReceived(const FileName: string);
begin
  FLock.Enter;
  try
    FLastFile := FileName;
    FLastFileTime := Now;
  finally
    FLock.Leave;
  end;
end;

function TFTPServer.BuildCertificate(out Error: string): Boolean;
var
  Dummy: TTCPBlockSocket;
  Helper: TServerSSL;
  HostName: string;
begin
  Result := False;
  Error := '';
  HostName := GetEnvironmentVariable('HOSTNAME');
  if Trim(HostName) = '' then
    HostName := 'PowerFTP';
  Dummy := TTCPBlockSocket.Create;
  Helper := nil;
  try
    try
      Helper := TServerSSL.Create(Dummy);
      if not Helper.MakeSelfSigned(HostName) then
      begin
        Error := 'Could not generate the self-signed FTPS certificate. OpenSSL 3 libraries are required.';
        Exit;
      end;
      FCertificate := Helper.Certificate;
      FPrivateKey := Helper.PrivateKey;
      if (FCertificate = '') or (FPrivateKey = '') then
      begin
        Error := 'The generated FTPS certificate was empty. OpenSSL 3 libraries are required.';
        Exit;
      end;
      Result := True;
    except
      on E: Exception do
      begin
        Error := 'Could not initialise FTPS: ' + E.Message;
        Result := False;
      end;
    end;
  finally
    Helper.Free;
    Dummy.Free;
  end;
end;

function TFTPServer.Start(const ARoot, AUsername, APassword: string; APort: Integer;
  AUseTls: Boolean; out Error: string): Boolean;
var
  Root: string;
begin
  Result := False;
  Error := '';
  Stop;
  Root := Trim(ARoot);
  if Root = '' then
  begin
    Error := 'Choose a receive folder for the server.';
    Exit;
  end;
  Root := ExpandFileName(Root);
  try
    ForceDirectories(Root);
  except
    on E: Exception do
    begin
      Error := 'Could not use the receive folder: ' + E.Message;
      Exit;
    end;
  end;
  if not DirectoryExists(Root) then
  begin
    Error := 'The receive folder does not exist: ' + Root;
    Exit;
  end;
  if Trim(AUsername) = '' then
  begin
    Error := 'Enter a username for the receiver.';
    Exit;
  end;
  if (APort < 1) or (APort > 65535) then
  begin
    Error := 'The port must be between 1 and 65535.';
    Exit;
  end;
  if AUseTls then
  begin
    if not BuildCertificate(Error) then
      Exit;
  end
  else
  begin
    FCertificate := '';
    FPrivateKey := '';
  end;
  FRootPath := IncludeTrailingPathDelimiter(Root);
  FUsername := Trim(AUsername);
  FPassword := APassword;
  FPort := APort;
  FUseTls := AUseTls;
  FStopping := False;
  FLock.Enter;
  try
    FLastFile := '';
    FLastFileTime := 0;
    FLogText := '';
  finally
    FLock.Leave;
  end;
  FListener := TTCPBlockSocket.Create;
  try
    FListener.Family := SF_IP4;
    FListener.Bind('0.0.0.0', IntToStr(APort));
    if FListener.LastError <> 0 then
    begin
      Error := 'Could not listen on port ' + IntToStr(APort) + ': ' + FListener.LastErrorDesc;
      FListener.Free;
      FListener := nil;
      Exit;
    end;
    FListener.Listen;
    if FListener.LastError <> 0 then
    begin
      Error := 'Could not listen on port ' + IntToStr(APort) + ': ' + FListener.LastErrorDesc;
      FListener.Free;
      FListener := nil;
      Exit;
    end;
  except
    on E: Exception do
    begin
      Error := 'Could not start the server: ' + E.Message;
      FListener.Free;
      FListener := nil;
      Exit;
    end;
  end;
  FRunning := True;
  FAcceptThread := TAcceptThread.Create(Self);
  FAcceptThread.Start;
  AddLog('Server started on port ' + IntToStr(APort));
  Result := True;
end;

procedure TFTPServer.AddClient(AClient: TFTPServeClient);
begin
  FLock.Enter;
  try
    FClients.Add(AClient);
  finally
    FLock.Leave;
  end;
end;

procedure TFTPServer.ReapFinishedClients;
var
  I: Integer;
  C: TFTPServeClient;
begin
  FLock.Enter;
  try
    I := FClients.Count - 1;
    while I >= 0 do
    begin
      C := TFTPServeClient(FClients[I]);
      if C.Finished then
      begin
        C.WaitFor;
        FClients.Delete(I);
        C.Free;
      end;
      Dec(I);
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TFTPServer.Stop;
var
  I: Integer;
  C: TFTPServeClient;
begin
  if not FRunning and (FListener = nil) and (FAcceptThread = nil) then
    Exit;
  FStopping := True;
  if FListener <> nil then
  begin
    try
      FListener.CloseSocket;
    except
    end;
  end;
  if FAcceptThread <> nil then
  begin
    FAcceptThread.WaitFor;
    FreeAndNil(FAcceptThread);
  end;
  FLock.Enter;
  try
    for I := 0 to FClients.Count - 1 do
      TFTPServeClient(FClients[I]).RequestStop;
  finally
    FLock.Leave;
  end;
  FLock.Enter;
  try
    for I := 0 to FClients.Count - 1 do
    begin
      C := TFTPServeClient(FClients[I]);
      C.WaitFor;
      C.Free;
    end;
    FClients.Clear;
  finally
    FLock.Leave;
  end;
  FreeAndNil(FListener);
  FRunning := False;
  AddLog('Server stopped');
end;

constructor TAcceptThread.Create(AServer: TFTPServer);
begin
  inherited Create(True);
  FServer := AServer;
  FreeOnTerminate := False;
end;

procedure TAcceptThread.Execute;
var
  X: TSocket;
  ClientSocket: TTCPBlockSocket;
  Client: TFTPServeClient;
begin
  while not FServer.Stopping do
  begin
    try
      FServer.ReapFinishedClients;
      if FServer.FListener.CanRead(200) then
      begin
        X := FServer.FListener.Accept;
        if (X <> INVALID_SOCKET) and not FServer.Stopping then
        begin
          ClientSocket := TTCPBlockSocket.Create;
          try
            ClientSocket.Family := SF_IP4;
            ClientSocket.Socket := X;
            ClientSocket.GetSins;
            Client := TFTPServeClient.Create(FServer, ClientSocket);
            FServer.AddClient(Client);
            Client.Start;
          except
            ClientSocket.Free;
          end;
        end;
      end;
    except
      on E: Exception do
      begin
        if FServer.Stopping then
          Break;
        Sleep(30);
      end;
    end;
  end;
end;

constructor TFTPServeClient.Create(AServer: TFTPServer; ASocket: TTCPBlockSocket);
begin
  inherited Create(True);
  FServer := AServer;
  FControl := ASocket;
  FData := nil;
  FDataListener := nil;
  FUseTls := AServer.UseTLS;
  FTlsActive := False;
  FProtP := False;
  FAuthenticated := False;
  FPendingUser := '';
  FCwd := '/';
  FRenameFrom := '';
  FRestOffset := 0;
  FStop := False;
  FreeOnTerminate := False;
end;

destructor TFTPServeClient.Destroy;
begin
  CloseDataSockets;
  FreeAndNil(FControl);
  inherited Destroy;
end;

procedure TFTPServeClient.RequestStop;
begin
  FStop := True;
  try
    if FDataListener <> nil then
      FDataListener.CloseSocket;
    if FData <> nil then
      FData.CloseSocket;
    if FControl <> nil then
      FControl.CloseSocket;
  except
  end;
end;

function TFTPServeClient.Stopping: Boolean;
begin
  Result := FStop or FServer.Stopping;
end;

function TFTPServeClient.Reply(Code: Integer; const Text: string): Boolean;
begin
  try
    FControl.SendString(IntToStr(Code) + ' ' + Text + CRLF);
    Result := FControl.LastError = 0;
  except
    Result := False;
  end;
end;

function TFTPServeClient.ReplyLines(Code: Integer; const Lines: array of string): Boolean;
var
  I: Integer;
  S: string;
begin
  S := '';
  if Length(Lines) = 0 then
    Exit(Reply(Code, ''));
  S := IntToStr(Code) + '-' + Lines[0] + CRLF;
  for I := 1 to High(Lines) do
    S := S + Lines[I] + CRLF;
  S := S + IntToStr(Code) + ' End' + CRLF;
  try
    FControl.SendString(S);
    Result := FControl.LastError = 0;
  except
    Result := False;
  end;
end;

function TFTPServeClient.ReadCommand(out Cmd, Arg: string): Boolean;
var
  Line: string;
  SpacePos: Integer;
begin
  Result := False;
  Cmd := '';
  Arg := '';
  if Stopping then
    Exit;
  if not FControl.CanRead(500) then
    Exit;
  Line := FControl.RecvString(2000);
  if (Line = '') and (FControl.LastError <> 0) then
    Exit;
  if Line = '' then
    Exit(False);
  SpacePos := Pos(' ', Line);
  if SpacePos > 0 then
  begin
    Cmd := UpperCase(Copy(Line, 1, SpacePos - 1));
    Arg := Copy(Line, SpacePos + 1, MaxInt);
  end
  else
    Cmd := UpperCase(Trim(Line));
  Arg := TrimLeft(Arg);
  Result := Cmd <> '';
end;

function TFTPServeClient.ResolveLocalSafe(const Virtual: string; ForDirectory: Boolean; out Local: string): Boolean;
var
  Normalized, Rel: string;
  I: Integer;
begin
  Local := '';
  if ForDirectory then
    Normalized := RemoteNormalizeDirectory(Virtual)
  else
    Normalized := RemoteNormalizeFile(Virtual);
  Rel := Copy(Normalized, 2, MaxInt);
  Rel := StringReplace(Rel, '/', PathDelim, [rfReplaceAll]);
  Local := FServer.RootPath + Rel;
  if ForDirectory and (Local <> FServer.RootPath) then
    Local := IncludeTrailingPathDelimiter(ExcludeTrailingPathDelimiter(Local));
  if not LocalSameOrInside(Local, FServer.RootPath) then
    Exit(False);
  if not IsChainSafe(Local, True) then
    Exit(False);
  Result := True;
end;

function TFTPServeClient.IsChainSafe(const LocalPath: string; IncludeFinal: Boolean): Boolean;
var
  Rel, Prefix, Part: string;
  Pos, Slash: Integer;
  Full: string;
  Last: Boolean;
begin
  Result := True;
  if LocalPath = '' then
    Exit(False);
  Rel := Copy(ExcludeTrailingPathDelimiter(LocalPath), Length(ExcludeTrailingPathDelimiter(FServer.RootPath)) + 1, MaxInt);
  // RootPath ends with a delimiter; strip it for comparisons.
  if Copy(ExcludeTrailingPathDelimiter(LocalPath), 1, Length(ExcludeTrailingPathDelimiter(FServer.RootPath))) <> ExcludeTrailingPathDelimiter(FServer.RootPath) then
    Exit(False);
  Prefix := ExcludeTrailingPathDelimiter(FServer.RootPath);
  if Rel = '' then
    Exit(True);
  Pos := 1;
  while Pos <= Length(Rel) do
  begin
    Slash := Pos;
    while (Slash <= Length(Rel)) and (Rel[Slash] <> PathDelim) and (Rel[Slash] <> '/') do
      Inc(Slash);
    if Slash > Pos then
    begin
      Part := Copy(Rel, Pos, Slash - Pos);
      Prefix := IncludeTrailingPathDelimiter(Prefix) + Part;
      Last := Slash > Length(Rel);
      if (IncludeFinal or not Last) and (FileExists(Prefix) or DirectoryExists(Prefix)) then
      begin
        if IsSymlinkPath(Prefix) then
          Exit(False);
      end;
      // For a new path, components beyond the existing parent do not exist yet.
    end;
    Pos := Slash + 1;
  end;
end;

function TFTPServeClient.ResolveVirtual(const Arg: string; ForDirectory: Boolean; out Virtual, Local: string): Boolean;
var
  S: string;
begin
  Result := False;
  S := Trim(Arg);
  if S = '' then
    S := FCwd
  else if S[1] <> '/' then
    S := FCwd + S;
  if ForDirectory then
    Virtual := RemoteNormalizeDirectory(S)
  else
    Virtual := RemoteNormalizeFile(S);
  Result := ResolveLocalSafe(Virtual, ForDirectory, Local);
end;

function TFTPServeClient.RequireDataProtection: Boolean;
begin
  Result := True;
  if FUseTls and not FProtP then
  begin
    Reply(534, 'Data channel protection (PROT P) is required.');
    Result := False;
  end;
end;

function TFTPServeClient.AuthRequired: Boolean;
begin
  Result := not FAuthenticated;
end;

function TFTPServeClient.BuildListing(const Virtual: string; Mlsd: Boolean; out Listing: string; out Error: string): Boolean;
var
  LocalDir, EntryName, Full, OwnerName, Perm, DatePart, SizeText, Line: string;
  Search: TSearchRec;
  Res: LongInt;
  Attr: LongInt;
  IsDir: Boolean;
  ModTime: TDateTime;
begin
  Result := False;
  Error := '';
  Listing := '';
  if not ResolveLocalSafe(Virtual, True, LocalDir) then
  begin
    Error := 'The folder is not available.';
    Exit;
  end;
  if not DirectoryExists(LocalDir) then
  begin
    Error := 'The folder does not exist.';
    Exit;
  end;
  OwnerName := GetEnvironmentVariable('USER');
  if OwnerName = '' then
    OwnerName := GetEnvironmentVariable('USERNAME');
  if OwnerName = '' then
    OwnerName := FServer.Username;
  Res := FindFirst(IncludeTrailingPathDelimiter(LocalDir) + '*', faAnyFile, Search);
  try
    while Res = 0 do
    begin
      EntryName := Search.Name;
      if (EntryName <> '.') and (EntryName <> '..') then
      begin
        Full := IncludeTrailingPathDelimiter(LocalDir) + EntryName;
        if not IsSymlinkPath(Full) and SafeProtocolNameAllowed(EntryName) then
        begin
          Attr := Search.Attr;
          IsDir := (Attr and faDirectory) <> 0;
          if not IsDir then
            IsDir := DirectoryExists(Full);
          SizeText := IntToStr(Search.Size);
          ModTime := Search.TimeStamp;
          if Mlsd then
          begin
            if IsDir then
              Line := 'type=dir;'
            else
              Line := 'type=file;size=' + SizeText + ';';
            Line := Line + 'modify=' + FormatDateTime('yyyymmddhhnnss', LocalTimeToUniversal(ModTime)) +
              ';UNIX.mode=' + ModeOctalText(Full, IsDir) + ';UNIX.owner=' + OwnerName + '; ' + EntryName;
          end
          else
          begin
            Perm := UnixModeText(Full, IsDir);
            if (Now - ModTime) <= 365 then
              DatePart := MonthNames[MonthOf(ModTime) - 1] + ' ' +
                Format('%.2d', [DayOf(ModTime)]) + ' ' + FormatDateTime('hh:nn', ModTime)
            else
              DatePart := MonthNames[MonthOf(ModTime) - 1] + ' ' +
                Format('%.2d', [DayOf(ModTime)]) + ' ' + IntToStr(YearOf(ModTime));
            if IsDir then
              SizeText := '0';
            Line := Perm + ' 1 ' + OwnerName + ' ' + OwnerName + ' ' + SizeText + ' ' +
              DatePart + ' ' + EntryName;
          end;
          Listing := Listing + Line + CRLF;
        end;
      end;
      Res := FindNext(Search);
    end;
  finally
    FindClose(Search);
  end;
  Result := True;
end;

function TFTPServeClient.PreparePassive: Boolean;
begin
  Result := False;
  CloseDataSockets;
  FDataListener := TTCPBlockSocket.Create;
  try
    FDataListener.Family := SF_IP4;
    FDataListener.Bind('0.0.0.0', '0');
    if FDataListener.LastError <> 0 then
    begin
      Reply(425, 'Could not open a passive data port.');
      FreeAndNil(FDataListener);
      Exit;
    end;
    FDataListener.Listen;
    if FDataListener.LastError <> 0 then
    begin
      Reply(425, 'Could not open a passive data port.');
      FreeAndNil(FDataListener);
      Exit;
    end;
  except
    Reply(425, 'Could not open a passive data port.');
    FreeAndNil(FDataListener);
    Exit;
  end;
  Result := True;
end;

function TFTPServeClient.OpenDataConnection(DataTimeout: Integer): Boolean;
var
  X: TSocket;
begin
  Result := False;
  if FDataListener = nil then
  begin
    Reply(425, 'Use PASV or EPSV first.');
    Exit;
  end;
  if not FDataListener.CanRead(DataTimeout) then
  begin
    Reply(425, 'The data connection was not opened in time.');
    CloseDataSockets;
    Exit;
  end;
  X := FDataListener.Accept;
  if X = INVALID_SOCKET then
  begin
    Reply(425, 'Could not accept the data connection.');
    CloseDataSockets;
    Exit;
  end;
  FData := TTCPBlockSocket.Create;
  FData.Family := SF_IP4;
  FData.Socket := X;
  FData.GetSins;
  FData.SetRecvTimeout(60000);
  FData.SetSendTimeout(60000);
  if FUseTls and FProtP then
  begin
    FData.SSL.SSLType := LT_all;
    FData.SSL.Certificate := FServer.Certificate;
    FData.SSL.PrivateKey := FServer.PrivateKey;
    if not FData.SSLAcceptConnection then
    begin
      Reply(425, 'Could not establish TLS on the data connection.');
      CloseDataSockets;
      Exit;
    end;
  end;
  Result := True;
end;

procedure TFTPServeClient.CloseDataSockets;
begin
  if FData <> nil then
  begin
    try
      FData.CloseSocket;
    except
    end;
    FreeAndNil(FData);
  end;
  if FDataListener <> nil then
  begin
    try
      FDataListener.CloseSocket;
    except
    end;
    FreeAndNil(FDataListener);
  end;
end;

function StripListOptions(const Arg: string): string;
var
  S: string;
  P: Integer;
begin
  S := Trim(Arg);
  while (S <> '') and (S[1] = '-') do
  begin
    P := Pos(' ', S);
    if P = 0 then
      S := ''
    else
      S := TrimLeft(Copy(S, P + 1, MaxInt));
  end;
  Result := S;
end;

function TFTPServeClient.HandleList(const Arg: string; Mlsd: Boolean): Boolean;
var
  Virtual, Local, Listing, Error: string;
  DataOk: Boolean;
begin
  Result := False;
  if not RequireDataProtection then
    Exit;
  if not ResolveVirtual(StripListOptions(Arg), True, Virtual, Local) then
  begin
    Reply(550, 'Folder not found.');
    Exit;
  end;
  if not BuildListing(Virtual, Mlsd, Listing, Error) then
  begin
    Reply(550, Error);
    Exit;
  end;
  if FDataListener = nil then
  begin
    Reply(425, 'Use PASV or EPSV first.');
    Exit;
  end;
  Reply(150, 'Opening data connection.');
  if not OpenDataConnection(15000) then
    Exit;
  try
    FData.SendString(Listing);
    DataOk := FData.LastError = 0;
    FData.CloseSocket;
    if DataOk then
    begin
      Reply(226, 'Transfer complete.');
      Result := True;
    end
    else
      Reply(426, 'The data connection was interrupted.');
  except
    Reply(426, 'The data connection was interrupted.');
  end;
  CloseDataSockets;
end;

function TFTPServeClient.HandleMlsd(const Arg: string): Boolean;
begin
  Result := HandleList(Arg, True);
end;

function TFTPServeClient.HandleNlst(const Arg: string): Boolean;
var
  Virtual, Local, Listing, Name: string;
  Search: TSearchRec;
  Res: LongInt;
begin
  Result := False;
  if not RequireDataProtection then
    Exit;
  if not ResolveVirtual(StripListOptions(Arg), True, Virtual, Local) then
  begin
    Reply(550, 'Folder not found.');
    Exit;
  end;
  Listing := '';
  Res := FindFirst(IncludeTrailingPathDelimiter(ExcludeTrailingPathDelimiter(Local)) + '*', faAnyFile, Search);
  try
    while Res = 0 do
    begin
      Name := Search.Name;
      if (Name <> '.') and (Name <> '..') and SafeProtocolNameAllowed(Name) then
      begin
        if not IsSymlinkPath(IncludeTrailingPathDelimiter(ExcludeTrailingPathDelimiter(Local)) + Name) then
          Listing := Listing + Name + CRLF;
      end;
      Res := FindNext(Search);
    end;
  finally
    FindClose(Search);
  end;
  if FDataListener = nil then
  begin
    Reply(425, 'Use PASV or EPSV first.');
    Exit;
  end;
  Reply(150, 'Opening data connection.');
  if not OpenDataConnection(15000) then
    Exit;
  try
    FData.SendString(Listing);
    FData.CloseSocket;
    Reply(226, 'Transfer complete.');
    Result := True;
  except
    Reply(426, 'The data connection was interrupted.');
  end;
  CloseDataSockets;
end;

function TFTPServeClient.HandleRetr(const Arg: string): Boolean;
var
  Virtual, Local, Error: string;
  FS: TFileStream;
  Buffer: array[0..65535] of Byte;
  N: LongInt;
  Offset: Int64;
  SentOk: Boolean;
begin
  Result := False;
  Offset := FRestOffset;
  FRestOffset := 0;
  if not RequireDataProtection then
    Exit;
  if not ResolveVirtual(Arg, False, Virtual, Local) then
  begin
    Reply(550, 'File not found.');
    Exit;
  end;
  if not FileExists(Local) then
  begin
    Reply(550, 'File not found.');
    Exit;
  end;
  if FDataListener = nil then
  begin
    Reply(425, 'Use PASV or EPSV first.');
    Exit;
  end;
  FS := nil;
  try
    try
      try
        FS := TFileStream.Create(Local, fmOpenRead or fmShareDenyWrite);
      except
        on E: Exception do
        begin
          Reply(550, 'Could not open the file: ' + E.Message);
          Exit;
        end;
      end;
      if (Offset < 0) or (Offset > FS.Size) then
      begin
        Reply(554, 'The restart position is beyond the end of the file.');
        Exit;
      end;
      Reply(150, 'Opening data connection.');
      if not OpenDataConnection(15000) then
        Exit;
      FS.Position := Offset;
      SentOk := True;
      repeat
        if Stopping then
        begin
          SentOk := False;
          Break;
        end;
        N := FS.Read(Buffer, SizeOf(Buffer));
        if N <= 0 then
          Break;
        FData.SendBuffer(@Buffer, N);
        if FData.LastError <> 0 then
        begin
          SentOk := False;
          Break;
        end;
      until False;
      if Stopping or (FData.LastError <> 0) then
        SentOk := False;
      FData.CloseSocket;
      if SentOk then
      begin
        Reply(226, 'Transfer complete.');
        Result := True;
      end
      else
        Reply(426, 'The data connection was interrupted.');
    except
      on E: Exception do
        Reply(451, 'Could not read the file: ' + E.Message);
    end;
  finally
    FS.Free;
    CloseDataSockets;
  end;
end;

function TFTPServeClient.HandleStor(const Arg: string): Boolean;
var
  Virtual, Local, RelName: string;
  FS: TFileStream;
  Buffer: array[0..65535] of Byte;
  N: LongInt;
  Offset, ExistingSize: Int64;
  Failed: Boolean;
begin
  Result := False;
  Offset := FRestOffset;
  FRestOffset := 0;
  if not RequireDataProtection then
    Exit;
  if not ResolveVirtual(Arg, False, Virtual, Local) then
  begin
    Reply(553, 'The path is not valid.');
    Exit;
  end;
  if DirectoryExists(Local) then
  begin
    Reply(553, 'The target is a folder.');
    Exit;
  end;
  if not DirectoryExists(ExtractFileDir(Local)) then
  begin
    Reply(553, 'The target folder does not exist.');
    Exit;
  end;
  if FDataListener = nil then
  begin
    Reply(425, 'Use PASV or EPSV first.');
    Exit;
  end;
  if Offset > 0 then
  begin
    if not FileExists(Local) then
    begin
      Reply(550, 'The file to resume does not exist.');
      Exit;
    end;
    try
      FS := TFileStream.Create(Local, fmOpenRead or fmShareDenyWrite);
      try
        ExistingSize := FS.Size;
      finally
        FS.Free;
      end;
    except
      on E: Exception do
      begin
        Reply(550, 'Could not open the file: ' + E.Message);
        Exit;
      end;
    end;
    if Offset > ExistingSize then
    begin
      Reply(554, 'The restart position is beyond the end of the file.');
      Exit;
    end;
  end;
  Reply(150, 'Ready to receive.');
  if not OpenDataConnection(15000) then
    Exit;
  FS := nil;
  Failed := False;
  try
    if Offset > 0 then
    begin
      FS := TFileStream.Create(Local, fmOpenReadWrite or fmShareDenyWrite);
      FS.Size := Offset;
      FS.Position := Offset;
    end
    else
      FS := TFileStream.Create(Local, fmCreate);
    repeat
      if Stopping then
      begin
        Failed := True;
        Break;
      end;
      FillChar(Buffer, SizeOf(Buffer), 0);
      N := FData.RecvBuffer(@Buffer, SizeOf(Buffer));
      if N > 0 then
        FS.WriteBuffer(Buffer, N)
      else
      begin
        if N < 0 then
          Failed := True;
        Break;
      end;
      if FData.LastError <> 0 then
      begin
        Failed := True;
        Break;
      end;
    until False;
    FS.Free;
    FS := nil;
    FData.CloseSocket;
    if (not Failed) and not Stopping then
    begin
      RelName := Copy(Virtual, 2, MaxInt);
      FServer.RecordReceived(RelName);
      Reply(226, 'Transfer complete.');
      Result := True;
    end
    else
      Reply(426, 'The upload was interrupted; its partial data was kept for resume.');
  except
    on E: Exception do
    begin
      if FS <> nil then
        FS.Free;
      Reply(426, 'The upload failed: ' + E.Message);
    end;
  end;
  CloseDataSockets;
end;

function TFTPServeClient.HandleDele(const Arg: string): Boolean;
var
  Virtual, Local: string;
  Attr: LongInt;
begin
  Result := False;
  if not ResolveVirtual(Arg, False, Virtual, Local) then
  begin
    Reply(550, 'File not found.');
    Exit;
  end;
  if IsSymlinkPath(Local) or DirectoryExists(Local) then
  begin
    Reply(550, 'The target is not a file.');
    Exit;
  end;
  try
    if FileExists(Local) then
    begin
      Attr := FileGetAttr(Local);
      if Attr <> -1 then
        try
          FileSetAttr(Local, Attr and not (faReadOnly or faHidden or faSysFile));
        except
        end;
      if SysUtils.DeleteFile(Local) then
      begin
        Reply(250, 'File deleted.');
        Result := True;
      end
      else
        Reply(550, 'Could not delete the file.');
    end
    else
      Reply(550, 'File not found.');
  except
    on E: Exception do
      Reply(550, 'Could not delete the file.');
  end;
end;

function TFTPServeClient.HandleMkd(const Arg: string): Boolean;
var
  Virtual, Local: string;
begin
  Result := False;
  if Trim(Arg) = '' then
  begin
    Reply(501, 'A folder name is required.');
    Exit;
  end;
  if not ResolveVirtual(Arg, True, Virtual, Local) then
  begin
    Reply(550, 'The folder cannot be created there.');
    Exit;
  end;
  if DirectoryExists(Local) then
  begin
    Reply(550, 'The folder already exists.');
    Exit;
  end;
  if not DirectoryExists(ExtractFileDir(ExcludeTrailingPathDelimiter(Local))) then
  begin
    Reply(550, 'The parent folder does not exist.');
    Exit;
  end;
  try
    if CreateDir(ExcludeTrailingPathDelimiter(Local)) then
    begin
      Reply(257, '"' + Virtual + '" created.');
      Result := True;
    end
    else
      Reply(550, 'Could not create the folder.');
  except
    Reply(550, 'Could not create the folder.');
  end;
end;

function TFTPServeClient.HandleRmd(const Arg: string): Boolean;
var
  Virtual, Local: string;
  Attr: LongInt;
begin
  Result := False;
  if not ResolveVirtual(Arg, True, Virtual, Local) then
  begin
    Reply(550, 'Folder not found.');
    Exit;
  end;
  if ExcludeTrailingPathDelimiter(Local) = ExcludeTrailingPathDelimiter(FServer.RootPath) then
  begin
    Reply(550, 'The receive folder itself cannot be deleted.');
    Exit;
  end;
  if not DirectoryExists(Local) then
  begin
    Reply(550, 'Folder not found.');
    Exit;
  end;
  try
    Attr := FileGetAttr(ExcludeTrailingPathDelimiter(Local));
    if Attr <> -1 then
      try
        FileSetAttr(ExcludeTrailingPathDelimiter(Local),
          Attr and not (faReadOnly or faHidden or faSysFile));
      except
      end;
    if RemoveDir(ExcludeTrailingPathDelimiter(Local)) then
    begin
      Reply(250, 'Folder deleted.');
      Result := True;
    end
    else
      Reply(550, 'The folder is not empty or could not be removed.');
  except
    Reply(550, 'Could not delete the folder.');
  end;
end;

function TFTPServeClient.HandleCwd(const Arg: string): Boolean;
var
  Virtual, Local: string;
begin
  Result := False;
  if not ResolveVirtual(Arg, True, Virtual, Local) then
  begin
    Reply(550, 'Folder not found.');
    Exit;
  end;
  if not DirectoryExists(Local) then
  begin
    Reply(550, 'Folder not found.');
    Exit;
  end;
  FCwd := Virtual;
  Reply(250, 'Directory changed.');
  Result := True;
end;

function TFTPServeClient.HandleCdup: Boolean;
begin
  Result := HandleCwd(ParentRemoteDirectory(FCwd));
end;

function TFTPServeClient.HandleSite(const Arg: string): Boolean;
var
  Rest, SubCmd, ModeText, PathArg, Virtual, Local: string;
  P: Integer;
  ModeValue: LongInt;
  ErrList: TStringList;
begin
  Result := False;
  Rest := TrimLeft(Arg);
  P := Pos(' ', Rest);
  if P > 0 then
  begin
    SubCmd := UpperCase(Copy(Rest, 1, P - 1));
    Rest := TrimLeft(Copy(Rest, P + 1, MaxInt));
  end
  else
  begin
    SubCmd := UpperCase(Rest);
    Rest := '';
  end;

  if SubCmd = 'RMDTREE' then
  begin
    if Trim(Rest) = '' then
    begin
      Reply(501, 'A folder name is required.');
      Exit;
    end;
    if not ResolveVirtual(Rest, True, Virtual, Local) then
    begin
      Reply(550, 'Folder not found.');
      Exit;
    end;
    if ExcludeTrailingPathDelimiter(Local) =
      ExcludeTrailingPathDelimiter(FServer.RootPath) then
    begin
      Reply(550, 'The receive folder itself cannot be deleted.');
      Exit;
    end;
    if not DirectoryExists(Local) then
    begin
      Reply(550, 'Folder not found.');
      Exit;
    end;
    ErrList := TStringList.Create;
    try
      if DeleteLocalPath(ExcludeTrailingPathDelimiter(Local), ErrList) then
      begin
        Reply(250, 'Folder tree deleted.');
        Result := True;
      end
      else
        Reply(550, 'Could not delete the folder tree.');
    finally
      ErrList.Free;
    end;
    Exit;
  end;

  if SubCmd <> 'CHMOD' then
  begin
    Reply(502, 'SITE command not supported.');
    Exit;
  end;

  P := Pos(' ', Rest);
  if P > 0 then
  begin
    ModeText := Copy(Rest, 1, P - 1);
    PathArg := TrimLeft(Copy(Rest, P + 1, MaxInt));
  end
  else
  begin
    ModeText := Rest;
    PathArg := '';
  end;
  if not TryParseUnixMode(ModeText, ModeValue) then
  begin
    Reply(501, 'Enter an octal mode such as 755.');
    Exit;
  end;
  if PathArg = '' then
  begin
    Reply(501, 'A file or folder name is required.');
    Exit;
  end;
  if not ResolveVirtual(PathArg, False, Virtual, Local) then
  begin
    Reply(550, 'File or folder not found.');
    Exit;
  end;
  if ExcludeTrailingPathDelimiter(Local) = ExcludeTrailingPathDelimiter(FServer.RootPath) then
  begin
    Reply(550, 'The receive folder itself cannot be changed.');
    Exit;
  end;
  if (not FileExists(Local)) and (not DirectoryExists(Local)) then
  begin
    Reply(550, 'File or folder not found.');
    Exit;
  end;
  {$IFDEF UNIX}
  if FpChmod(Local, ModeValue) = 0 then
  begin
    Reply(200, 'Permissions changed.');
    Result := True;
  end
  else
    Reply(550, 'Could not change permissions.');
  {$ELSE}
  Reply(502, 'SITE CHMOD is not supported on this server platform.');
  {$ENDIF}
end;

function TFTPServeClient.HandleSize(const Arg: string): Boolean;
var
  Virtual, Local: string;
  FS: TFileStream;
begin
  Result := False;
  if not ResolveVirtual(Arg, False, Virtual, Local) then
  begin
    Reply(550, 'File not found.');
    Exit;
  end;
  if not FileExists(Local) then
  begin
    Reply(550, 'File not found.');
    Exit;
  end;
  try
    FS := TFileStream.Create(Local, fmOpenRead or fmShareDenyNone);
    try
      Reply(213, IntToStr(FS.Size));
      Result := True;
    finally
      FS.Free;
    end;
  except
    Reply(550, 'Could not read the file size.');
  end;
end;

function TFTPServeClient.HandleMdtm(const Arg: string): Boolean;
var
  Virtual, Local: string;
  Stamp: LongInt;
begin
  Result := False;
  if not ResolveVirtual(Arg, False, Virtual, Local) then
  begin
    Reply(550, 'File not found.');
    Exit;
  end;
  if not FileExists(Local) then
  begin
    Reply(550, 'File not found.');
    Exit;
  end;
  Stamp := FileAge(Local);
  if Stamp <> -1 then
  begin
    Reply(213, FormatDateTime('yyyymmddhhnnss', UniversalTimeToLocal(FileDateToDateTime(Stamp))));
    Result := True;
  end
  else
    Reply(550, 'Could not read the file time.');
end;

function TFTPServeClient.HandleRnfr(const Arg: string): Boolean;
var
  Virtual, Local: string;
begin
  Result := False;
  if not ResolveVirtual(Arg, False, Virtual, Local) then
  begin
    Reply(550, 'File not found.');
    Exit;
  end;
  if not FileExists(Local) and not DirectoryExists(Local) then
  begin
    Reply(550, 'File not found.');
    Exit;
  end;
  FRenameFrom := Virtual;
  Reply(350, 'Ready for RNTO.');
  Result := True;
end;

function TFTPServeClient.HandleRnto(const Arg: string): Boolean;
var
  Virtual, Local, OldLocal: string;
begin
  Result := False;
  if FRenameFrom = '' then
  begin
    Reply(503, 'Send RNFR first.');
    Exit;
  end;
  if not ResolveVirtual(Arg, False, Virtual, Local) then
  begin
    Reply(553, 'The target path is not valid.');
    Exit;
  end;
  if not ResolveLocalSafe(FRenameFrom, False, OldLocal) then
  begin
    Reply(550, 'The source is no longer available.');
    Exit;
  end;
  if DirectoryExists(OldLocal) then
    ResolveLocalSafe(FRenameFrom, True, OldLocal);
  OldLocal := ExcludeTrailingPathDelimiter(OldLocal);
  Local := ExcludeTrailingPathDelimiter(Local);
  if not FileExists(OldLocal) and not DirectoryExists(OldLocal) then
  begin
    Reply(550, 'The source no longer exists.');
    Exit;
  end;
  if DirectoryExists(Local) or FileExists(Local) then
  begin
    Reply(550, 'The target already exists.');
    Exit;
  end;
  try
    if RenameFile(OldLocal, Local) then
    begin
      FRenameFrom := '';
      Reply(250, 'Renamed.');
      Result := True;
    end
    else
      Reply(550, 'Could not rename the item.');
  except
    Reply(550, 'Could not rename the item.');
  end;
end;

function TFTPServeClient.HandleAuthTls: Boolean;
begin
  Result := False;
  if not FUseTls then
  begin
    Reply(502, 'TLS is not enabled on this server.');
    Exit;
  end;
  if FTlsActive then
  begin
    Reply(503, 'TLS is already active.');
    Exit;
  end;
  Reply(234, 'AUTH TLS ok, starting TLS.');
  if FControl.LastError <> 0 then
    Exit;
  FControl.SSL.SSLType := LT_all;
  FControl.SSL.Certificate := FServer.Certificate;
  FControl.SSL.PrivateKey := FServer.PrivateKey;
  if not FControl.SSLAcceptConnection then
  begin
    Exit;
  end;
  FTlsActive := True;
  Result := True;
end;

procedure TFTPServeClient.HandleClient;
var
  Cmd, Arg, Local: string;
  X: Integer;
  RestValue: Int64;
begin
  if not Reply(220, 'PowerFTP receiver ready.') then
    Exit;
  while not Stopping do
  begin
    if not ReadCommand(Cmd, Arg) then
    begin
      if Stopping or (FControl.LastError <> 0) then
        Break;
      Continue;
    end;

    if Cmd = 'AUTH' then
    begin
      if not SameText(Trim(Arg), 'TLS') then
      begin
        Reply(504, 'Only AUTH TLS is supported.');
        Continue;
      end;
      if not HandleAuthTls then
        Break;
      Continue;
    end;
    if Cmd = 'QUIT' then
    begin
      Reply(221, 'Goodbye.');
      Break;
    end;
    if Cmd = 'FEAT' then
    begin
      if FUseTls then
        ReplyLines(211, ['Features:', ' UTF8', ' PASV', ' EPSV', ' MLSD', ' SIZE', ' MDTM',
          ' REST STREAM', ' AUTH TLS', ' PBSZ', ' PROT', ' SITE RMDTREE'
          {$IFDEF UNIX}, ' SITE CHMOD'{$ENDIF}])
      else
        ReplyLines(211, ['Features:', ' UTF8', ' PASV', ' EPSV', ' MLSD', ' SIZE', ' MDTM',
          ' REST STREAM', ' SITE RMDTREE' {$IFDEF UNIX}, ' SITE CHMOD'{$ENDIF}]);
      Continue;
    end;
    if Cmd = 'SYST' then
    begin
      Reply(215, 'UNIX Type: L8');
      Continue;
    end;
    if Cmd = 'NOOP' then
    begin
      Reply(200, 'NOOP ok.');
      Continue;
    end;
    if Cmd = 'OPTS' then
    begin
      Reply(200, 'Options accepted.');
      Continue;
    end;
    if Cmd = 'CLNT' then
    begin
      Reply(200, 'Client noted.');
      Continue;
    end;
    if FUseTls and not FTlsActive then
    begin
      Reply(530, 'TLS is required. Send AUTH TLS first.');
      Continue;
    end;

    if Cmd = 'USER' then
    begin
      FPendingUser := Arg;
      FAuthenticated := False;
      Reply(331, 'Password required.');
      Continue;
    end;
    if Cmd = 'PASS' then
    begin
      if (FPendingUser = FServer.Username) and (Arg = FServer.Password) then
      begin
        FAuthenticated := True;
        Reply(230, 'Login successful.');
      end
      else
        Reply(530, 'Login incorrect.');
      Continue;
    end;
    if Cmd = 'PBSZ' then
    begin
      if FUseTls and FTlsActive then
        Reply(200, 'PBSZ=0')
      else
        Reply(503, 'TLS is not active.');
      Continue;
    end;
    if Cmd = 'PROT' then
    begin
      if FUseTls and FTlsActive then
      begin
        if SameText(Arg, 'P') then
        begin
          FProtP := True;
          Reply(200, 'Protection level set to Private.');
        end
        else
        begin
          FProtP := False;
          Reply(534, 'Clear data connections are not allowed.');
        end;
      end
      else
        Reply(503, 'TLS is not active.');
      Continue;
    end;

    if not FAuthenticated then
    begin
      Reply(530, 'Please login with USER and PASS.');
      Continue;
    end;

    if Cmd = 'PWD' then
    begin
      Reply(257, '"' + FCwd + '" is the current directory.');
      Continue;
    end;
    if Cmd = 'SITE' then
    begin
      HandleSite(Arg);
      Continue;
    end;
    if Cmd = 'CWD' then
    begin
      HandleCwd(Arg);
      Continue;
    end;
    if Cmd = 'CDUP' then
    begin
      HandleCdup;
      Continue;
    end;
    if Cmd = 'TYPE' then
    begin
      Reply(200, 'Type set.');
      Continue;
    end;
    if Cmd = 'MODE' then
    begin
      Reply(200, 'Mode set.');
      Continue;
    end;
    if Cmd = 'STRU' then
    begin
      Reply(200, 'Structure set.');
      Continue;
    end;
    if Cmd = 'ALLO' then
    begin
      Reply(202, 'Allocation not needed.');
      Continue;
    end;
    if Cmd = 'REST' then
    begin
      if TryStrToInt64(Trim(Arg), RestValue) and (RestValue >= 0) then
      begin
        FRestOffset := RestValue;
        Reply(350, 'Restarting at ' + IntToStr(RestValue) + '. Send RETR or STOR.');
      end
      else
        Reply(501, 'A non-negative restart position is required.');
      Continue;
    end;
    if Cmd = 'PASV' then
    begin
      if not PreparePassive then
        Continue;
      X := FDataListener.GetLocalSinPort;
      Local := FControl.GetLocalSinIP;
      if Local = '' then
        Local := '127.0.0.1';
      Local := StringReplace(Local, '.', ',', [rfReplaceAll]);
      Reply(227, 'Entering Passive Mode (' + Local + ',' + IntToStr(X div 256) + ',' + IntToStr(X mod 256) + ').');
      Continue;
    end;
    if Cmd = 'EPSV' then
    begin
      if not PreparePassive then
        Continue;
      X := FDataListener.GetLocalSinPort;
      Reply(229, 'Entering Extended Passive Mode (|||' + IntToStr(X) + '|).');
      Continue;
    end;
    if Cmd = 'PORT' then
    begin
      Reply(502, 'Active mode is not supported; use PASV.');
      Continue;
    end;
    if Cmd = 'EPRT' then
    begin
      Reply(502, 'Active mode is not supported; use EPSV.');
      Continue;
    end;
    if Cmd = 'LIST' then
    begin
      HandleList(Arg, False);
      Continue;
    end;
    if Cmd = 'MLSD' then
    begin
      HandleList(Arg, True);
      Continue;
    end;
    if Cmd = 'NLST' then
    begin
      HandleNlst(Arg);
      Continue;
    end;
    if Cmd = 'RETR' then
    begin
      HandleRetr(Arg);
      Continue;
    end;
    if Cmd = 'STOR' then
    begin
      HandleStor(Arg);
      Continue;
    end;
    if Cmd = 'DELE' then
    begin
      HandleDele(Arg);
      Continue;
    end;
    if Cmd = 'MKD' then
    begin
      HandleMkd(Arg);
      Continue;
    end;
    if Cmd = 'XMKD' then
    begin
      HandleMkd(Arg);
      Continue;
    end;
    if Cmd = 'RMD' then
    begin
      HandleRmd(Arg);
      Continue;
    end;
    if Cmd = 'XRMD' then
    begin
      HandleRmd(Arg);
      Continue;
    end;
    if Cmd = 'SIZE' then
    begin
      HandleSize(Arg);
      Continue;
    end;
    if Cmd = 'MDTM' then
    begin
      HandleMdtm(Arg);
      Continue;
    end;
    if Cmd = 'RNFR' then
    begin
      HandleRnfr(Arg);
      Continue;
    end;
    if Cmd = 'RNTO' then
    begin
      HandleRnto(Arg);
      Continue;
    end;
    if Cmd = 'ABOR' then
    begin
      CloseDataSockets;
      Reply(225, 'No transfer in progress.');
      Continue;
    end;
    if Cmd = 'HELP' then
    begin
      Reply(214, 'Commands: AUTH USER PASS PBSZ PROT SYST FEAT OPTS PWD CWD CDUP TYPE PASV EPSV LIST MLSD RETR STOR SIZE MDTM DELE MKD RMD RNFR RNTO ABOR REST NOOP SITE RMDTREE QUIT');
      Continue;
    end;
    Reply(502, 'Command not implemented.');
  end;
end;

procedure TFTPServeClient.Execute;
begin
  try
    try
      FControl.SetRecvTimeout(2000);
      FControl.SetSendTimeout(60000);
      HandleClient;
    except
      on E: Exception do
      begin
        try
          Reply(421, 'Server error: ' + E.Message);
        except
        end;
      end;
    end;
  finally
    CloseDataSockets;
  end;
end;

end.
