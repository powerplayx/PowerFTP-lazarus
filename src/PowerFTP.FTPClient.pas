unit PowerFTP.FTPClient;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, PowerFTP.Types;

type
  TClientCancelEvent = function: Boolean of object;
  TClientTransferBytesEvent = procedure(Delta: Int64) of object;

  TFTPClient = class(TObject)
  private
    FSite: TSiteProfile;
    FSession: TObject;
    FConnected: Boolean;
    FLastError: string;
    FMlsdUnsupported: Boolean;
    FListAUnsupported: Boolean;
    FRmdTreeUnsupported: Boolean;
    FTimeoutMs: Integer;
    FCurrentPath: string;
    function Session: TObject;
    function GetSession: TObject;
    function RemoveTreeViaSite(const Path: string; out Error: string): Boolean;
  public
    constructor Create(const ASite: TSiteProfile);
    destructor Destroy; override;
    property CurrentPath: string read FCurrentPath;
    property Connected: Boolean read FConnected;
    property LastError: string read FLastError;
    property Site: TSiteProfile read FSite;
    property TimeoutMs: Integer read FTimeoutMs write FTimeoutMs;
    function Connect: Boolean;
    procedure Disconnect;
    procedure Abort;
    function ListDirectory(const Path: string; Entries: TList; out Error: string): Boolean;
    function MakeDirectory(const Path: string; out Error: string): Boolean;
    function RemoveFile(const Path: string; out Error: string): Boolean;
    function RemoveDirectory(const Path: string; out Error: string): Boolean;
    function RenameItem(const OldPath, NewPath: string; out Error: string): Boolean;
    function SetPermissions(const Path, Mode: string; out Error: string): Boolean;
    function NoOp: Boolean;
    function UploadFile(const LocalFile, RemoteFile: string;
      OnBytes: TClientTransferBytesEvent; IsCancelled: TClientCancelEvent;
      out Error: string): Boolean;
    function DownloadFile(const RemoteFile, LocalFile: string;
      OnBytes: TClientTransferBytesEvent; IsCancelled: TClientCancelEvent;
      out Error: string): Boolean;
    function DeleteTree(const Path: string; out Error: string;
      OnDeleted: TPathItemEvent = nil; IsCancelled: TPathCancelEvent = nil): Boolean;
    function ClearDirectoryTree(const Path: string; Errors: TStrings;
      OnDeleted: TPathItemEvent = nil; IsCancelled: TPathCancelEvent = nil): Boolean;
  end;

function FTPPathsEqual(const A, B: string): Boolean;
function FTPCommandPathSafe(const Path: string): Boolean;
function FTPUploadPartPath(const LocalFile, RemoteFile: string): string;

implementation

uses
  ftpsend, blcksock, synsock, ssl_openssl3, PowerFTP.Listing;

type
  TPowerFTPSend = class(TFTPSend)
  private
    FWantTLS: Boolean;
    FLastDataError: string;
    function EnsureBinaryMode(out Error: string): Boolean;
    function ConnectPassiveData(out Error: string): Boolean;
    function TryExtendedPassive(out Error: string): Boolean;
    procedure RecordDataSocketError;
    function VerifyPassiveConnection(out Error: string): Boolean;
  protected
    function DataSocket: Boolean; override;
  public
    function LoginSecure(out Error: string): Boolean;
    function FetchRaw(const Command: string; out Raw: string; out Error: string): Boolean;
    function DownloadDirect(const RemoteFile, LocalFile: string;
      OnBytes: TClientTransferBytesEvent; IsCancelled: TClientCancelEvent;
      out Error: string): Boolean;
    function UploadDirect(const LocalFile, RemoteFile: string;
      OnBytes: TClientTransferBytesEvent; IsCancelled: TClientCancelEvent;
      out Error: string; AStartOffset: Int64 = 0): Boolean;
    property WantTLS: Boolean read FWantTLS write FWantTLS;
    property LastDataError: string read FLastDataError;
  end;

function FTPPathsEqual(const A, B: string): Boolean;
begin
  Result := RemoteNormalizeFile(A) = RemoteNormalizeFile(B);
end;

function FTPCommandPathSafe(const Path: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to Length(Path) do
    if (Path[I] = #13) or (Path[I] = #10) or (Path[I] = #0) then
      Exit;
  Result := True;
end;

function SafeErrorText(const ServerReply, Fallback: string): string;
begin
  Result := Trim(ServerReply);
  if Result = '' then
    Result := Fallback;
end;

function LocalPathSize(const APath: string): Int64;
var
  F: TFileStream;
begin
  Result := -1;
  if not FileExists(APath) then
    Exit;
  try
    F := TFileStream.Create(APath, fmOpenRead or fmShareDenyWrite);
    try
      Result := F.Size;
    finally
      F.Free;
    end;
  except
    Result := -1;
  end;
end;

function FTPUploadPartPath(const LocalFile, RemoteFile: string): string;
var
  S, Dir, Base, PartName: string;
  P: Integer;
  Size: Int64;
  Age: LongInt;
begin
  S := RemoteNormalizeFile(RemoteFile);
  P := LastDelimiter('/', S);
  if P > 0 then
  begin
    Dir := Copy(S, 1, P);
    Base := Copy(S, P + 1, MaxInt);
  end
  else
  begin
    Dir := '/';
    Base := S;
  end;
  if Base = '' then
    Base := 'upload';
  Size := LocalPathSize(LocalFile);
  if Size < 0 then
    Size := 0;
  Age := FileAge(LocalFile);
  PartName := '.' + Base + '.powerftp-' + IntToHex(QWord(Size), 16) + '-' +
    IntToHex(QWord(Cardinal(Age)), 8) + '.part';
  Result := CombineRemotePath(Dir, PartName);
end;

function TPowerFTPSend.LoginSecure(out Error: string): Boolean;
var
  X: Integer;
  Reply: string;
begin
  Result := False;
  Error := '';
  FCanResume := False;
  FBinaryMode := False;
  FIsTLS := False;
  FIsDataTLS := False;
  try
    FSock.ConnectionTimeout := 15000;
    FSock.SetRecvTimeout(FTimeout);
    FSock.SetSendTimeout(FTimeout);
    FDSock.SetRecvTimeout(FTimeout);
    FDSock.SetSendTimeout(FTimeout);
    FDSock.ConnectionTimeout := 15000;
    if not Connect then
    begin
      Error := 'Could not connect to ' + TargetHost + ':' + TargetPort + '.';
      if FSock.LastError <> 0 then
        Error := Error + ' ' + FSock.LastErrorDesc;
      Exit;
    end;
    X := ReadResult;
    Reply := ResultString;
    if X <> 220 then
    begin
      Error := 'The FTP server refused the connection: ' + SafeErrorText(Reply, 'unexpected greeting.');
      FSock.CloseSocket;
      Exit;
    end;
    if WantTLS then
    begin
      X := FTPCommand('AUTH TLS');
      if (X div 100) <> 2 then
      begin
        Error := 'This server does not support explicit FTPS (AUTH TLS): ' + SafeErrorText(ResultString, 'not available.');
        FSock.CloseSocket;
        Exit;
      end;
      FSock.SSL.SSLType := LT_all;
      FSock.SSLDoConnect;
      if FSock.LastError <> 0 then
      begin
        Error := 'TLS negotiation failed: ' + SafeErrorText(FSock.LastErrorDesc, 'certificate or handshake error.');
        FSock.CloseSocket;
        Exit;
      end;
      FIsTLS := True;
    end;
    if not Auth(0) then
    begin
      Error := 'Login failed: ' + SafeErrorText(ResultString, 'the server rejected the credentials.');
      FSock.CloseSocket;
      Exit;
    end;
    if FIsTLS then
    begin
      FTPCommand('PBSZ 0');
      if FTPCommand('PROT P') div 100 = 2 then
        FIsDataTLS := True
      else
      begin
        Error := 'The server would not protect the data channel with TLS.';
        FSock.CloseSocket;
        Exit;
      end;
    end;
    if FTPCommand('TYPE I') div 100 <> 2 then
    begin
      Error := 'The server rejected binary mode: ' + SafeErrorText(ResultString, 'unexpected reply.');
      FSock.CloseSocket;
      Exit;
    end;
    FBinaryMode := True;
    if FTPCommand('REST 0') = 350 then
      FCanResume := True;
    Result := True;
  except
    on E: Exception do
    begin
      Error := 'FTP login failed: ' + E.Message;
      try
        FSock.CloseSocket;
      except
      end;
    end;
  end;
end;

function TPowerFTPSend.ConnectPassiveData(out Error: string): Boolean;
begin
  Result := False;
  Error := '';
  FDSock.CloseSocket;
  FDSock.Bind(FIPInterface, cAnyPort);
  FDSock.Connect(FDataIP, FDataPort);
  Result := FDSock.LastError = 0;
  if Result then
    Result := VerifyPassiveConnection(Error);
  if not Result then
    if Error = '' then
      Error := SafeErrorText(FDSock.LastErrorDesc, 'the passive data connection failed.') +
        ' (' + FDataIP + ':' + FDataPort + ')';
end;

function TPowerFTPSend.TryExtendedPassive(out Error: string): Boolean;
var
  X: Integer;
  Family: string;
begin
  Result := False;
  Error := '';
  if FForceOldPort then
  begin
    Error := 'Extended passive mode is disabled for this connection.';
    Exit;
  end;
  if FSock.IP6used then
    Family := '2'
  else
    Family := '1';
  X := FTPCommand('EPSV ' + Family);
  if (X div 100) <> 2 then
  begin
    Error := SafeErrorText(ResultString, 'the server rejected EPSV.');
    Exit;
  end;
  ParseRemoteEPSV(ResultString);
  // EPSV deliberately has no address of its own: use the peer that already
  // carries the authenticated control connection.
  if FSock.GetRemoteSinIP <> '' then
    FDataIP := FSock.GetRemoteSinIP;
  Result := ConnectPassiveData(Error);
end;

procedure TPowerFTPSend.RecordDataSocketError;
begin
  if FDSock.LastError <> 0 then
    FLastDataError := SafeErrorText(FDSock.LastErrorDesc,
      'the passive data connection failed.') + ' (' + FDataIP + ':' + FDataPort + ')'
  else
    FLastDataError := SafeErrorText(ResultString, 'the server rejected passive mode.');
end;

function TPowerFTPSend.VerifyPassiveConnection(out Error: string): Boolean;
var
  SockError, Len: Integer;
begin
  Result := True;
  Error := '';
  SockError := 0;
  Len := SizeOf(SockError);
  // Synapse opens the connection with a timeout in non-blocking mode and
  // treats any writable socket as connected. A refused connection is
  // therefore reported as successful unless the pending socket error is
  // collected explicitly; without this check the EPSV fallback never runs.
  if synsock.GetSockOpt(FDSock.Socket, integer(synsock.SOL_SOCKET),
    integer(synsock.SO_ERROR), @SockError, Len) <> 0 then
    SockError := synsock.WSAGetLastError;
  if SockError <> 0 then
  begin
    Result := False;
    Error := Format('the passive data connection failed (socket error %d).',
      [SockError]);
  end;
end;

function TPowerFTPSend.DataSocket: Boolean;
var
  Attempt: Integer;
  Err: string;
begin
  FLastDataError := '';
  if not FPassiveMode and not FIsDataTLS then
    Exit(inherited DataSocket);

  // Keep the long-standing PASV path first. Some servers and firewalls drop
  // only occasional passive handshakes, so retry with a fresh EPSV listener
  // instead of failing an entire folder transfer on one dropped connection.
  Result := inherited DataSocket;
  if Result then
    Result := VerifyPassiveConnection(Err);
  if Result then
    Exit;
  if Err <> '' then
    FLastDataError := Err
  else
    RecordDataSocketError;
  if Err <> '' then
    FDSock.CloseSocket;
  for Attempt := 1 to 2 do
  begin
    FDSock.CloseSocket;
    if TryExtendedPassive(Err) then
      Exit(True);
    FLastDataError := Err;
    FDSock.CloseSocket;
    Result := inherited DataSocket;
    if Result then
      Result := VerifyPassiveConnection(Err);
    if Result then
      Exit;
    if Err <> '' then
      FLastDataError := Err
    else
      RecordDataSocketError;
    if Err <> '' then
      FDSock.CloseSocket;
    Sleep(250 * Attempt);
  end;
  FDSock.CloseSocket;
  Result := False;
end;

function TPowerFTPSend.FetchRaw(const Command: string; out Raw: string; out Error: string): Boolean;
var
  X: Integer;
begin
  Result := False;
  Raw := '';
  Error := '';
  FDataStream.Clear;
  FDataStream.Position := 0;
  if FTPCommand('TYPE A') div 100 <> 2 then
  begin
    Error := 'The server rejected TYPE A: ' + SafeErrorText(ResultString, 'unexpected reply.');
    Exit;
  end;
  FBinaryMode := False;
  if not DataSocket then
  begin
    Error := 'Could not open a passive data connection: ' +
      SafeErrorText(LastDataError, SafeErrorText(ResultString, 'unexpected reply.'));
    Exit;
  end;
  X := FTPCommand(Command);
  if (X div 100) <> 1 then
  begin
    Error := SafeErrorText(ResultString, 'server rejected ' + Command + '.');
    FDSock.CloseSocket;
    Exit;
  end;
  if not DataRead(FDataStream) then
  begin
    Error := 'The directory listing could not be read: ' + SafeErrorText(ResultString, 'data transfer failed.');
    Exit;
  end;
  FDataStream.Position := 0;
  SetLength(Raw, FDataStream.Size);
  if FDataStream.Size > 0 then
    FDataStream.ReadBuffer(Raw[1], FDataStream.Size);
  Result := True;
end;

function TPowerFTPSend.EnsureBinaryMode(out Error: string): Boolean;
begin
  Result := True;
  Error := '';
  if FBinaryMode then
    Exit;
  if FTPCommand('TYPE I') div 100 <> 2 then
  begin
    Error := 'The server rejected binary mode: ' + SafeErrorText(ResultString, 'unexpected reply.');
    Exit(False);
  end;
  FBinaryMode := True;
end;

function TPowerFTPSend.DownloadDirect(const RemoteFile, LocalFile: string;
  OnBytes: TClientTransferBytesEvent; IsCancelled: TClientCancelEvent;
  out Error: string): Boolean;
var
  FS: TFileStream;
  TempFile: string;
  Buffer: array[0..65535] of Byte;
  N: LongInt;
  X: Integer;
  Offset, PartialSize, RemoteSize, Written: Int64;
  Cancelled, Failed: Boolean;
  procedure RemoveEmptyTemp;
  begin
    if (Offset = 0) and (Written = 0) then
      SysUtils.DeleteFile(TempFile);
  end;
begin
  Result := False;
  Error := '';
  FS := nil;
  TempFile := LocalFile + '.pftmp';
  Offset := 0;
  Written := 0;
  RemoteSize := -1;
  try
    if not EnsureBinaryMode(Error) then
      Exit;
    if FileExists(TempFile) then
    begin
      PartialSize := LocalPathSize(TempFile);
      if PartialSize > 0 then
      begin
        if FCanResume then
          RemoteSize := FileSize(RemoteFile);
        if (RemoteSize >= 0) and (PartialSize <= RemoteSize) then
          Offset := PartialSize
        else
        begin
          Offset := 0;
          SysUtils.DeleteFile(TempFile);
        end;
      end
      else
        SysUtils.DeleteFile(TempFile);
    end;
    if (RemoteSize < 0) and FCanResume then
      RemoteSize := FileSize(RemoteFile);
    if not DataSocket then
    begin
      Error := 'Could not open a passive data connection: ' +
        SafeErrorText(LastDataError, SafeErrorText(ResultString, 'unexpected reply.'));
      RemoveEmptyTemp;
      Exit;
    end;
    if Offset > 0 then
    begin
      X := FTPCommand('REST ' + IntToStr(Offset));
      if (X div 100) <> 3 then
      begin
        Offset := 0;
        SysUtils.DeleteFile(TempFile);
      end;
    end;
    X := FTPCommand('RETR ' + RemoteFile);
    if (X div 100) <> 1 then
    begin
      Error := 'Could not download ' + ExtractFileName(RemoteFile) + ': ' +
        SafeErrorText(ResultString, 'server rejected RETR.');
      FDSock.CloseSocket;
      RemoveEmptyTemp;
      Exit;
    end;
    if not AcceptDataSocket then
    begin
      Error := 'Could not accept the data connection: ' + SafeErrorText(ResultString, 'data channel error.');
      RemoveEmptyTemp;
      Exit;
    end;
    if Offset > 0 then
      FS := TFileStream.Create(TempFile, fmOpenReadWrite or fmShareDenyWrite)
    else
      FS := TFileStream.Create(TempFile, fmCreate);
    if Offset > 0 then
    begin
      FS.Position := Offset;
      Written := Offset;
      if Assigned(OnBytes) then
        OnBytes(Offset);
    end;
    Cancelled := False;
    Failed := False;
    repeat
      if Assigned(IsCancelled) and IsCancelled() then
      begin
        Cancelled := True;
        try
          Abort;
        except
        end;
        Break;
      end;
      FillChar(Buffer, SizeOf(Buffer), 0);
      N := FDSock.RecvBuffer(@Buffer, SizeOf(Buffer));
      if N > 0 then
      begin
        FS.WriteBuffer(Buffer, N);
        Inc(Written, N);
        if Assigned(OnBytes) then
          OnBytes(N);
      end
      else if N = 0 then
        Break
      else
      begin
        Failed := True;
        Break;
      end;
      if FDSock.LastError <> 0 then
      begin
        Failed := True;
        Break;
      end;
    until False;
    FS.Free;
    FS := nil;
    if Cancelled then
    begin
      FDSock.CloseSocket;
      Error := 'Transfer cancelled.';
      RemoveEmptyTemp;
      Result := False;
      Exit;
    end;
    if Failed then
    begin
      FDSock.CloseSocket;
      Error := 'Download failed: ' + SafeErrorText(FDSock.LastErrorDesc, 'connection error.');
      RemoveEmptyTemp;
      Result := False;
      Exit;
    end;
    FDSock.CloseSocket;
    X := ReadResult;
    if (X div 100) <> 2 then
    begin
      Error := 'Download failed: ' + SafeErrorText(ResultString, 'the server did not confirm the transfer.');
      RemoveEmptyTemp;
      Result := False;
      Exit;
    end;
    if (RemoteSize >= 0) and (Written <> RemoteSize) then
    begin
      Error := 'Download incomplete: expected ' + IntToStr(RemoteSize) +
        ' bytes but received ' + IntToStr(Written) + ' bytes. Retry to resume.';
      if Written > RemoteSize then
        SysUtils.DeleteFile(TempFile);
      Result := False;
      Exit;
    end;
    if FileExists(LocalFile) then
    begin
      try
        FileSetAttr(LocalFile, FileGetAttr(LocalFile) and not faReadOnly);
      except
      end;
      if not SysUtils.DeleteFile(LocalFile) then
      begin
        Error := 'Could not replace the existing file ' + LocalFile + '.';
        SysUtils.DeleteFile(TempFile);
        Exit;
      end;
    end;
    if not SysUtils.RenameFile(TempFile, LocalFile) then
    begin
      Error := 'Could not move the downloaded file into place: ' + LocalFile + '.';
      SysUtils.DeleteFile(TempFile);
      Exit;
    end;
    Result := True;
  except
    on E: Exception do
    begin
      Error := 'Download failed: ' + E.Message;
      if FS <> nil then
        FS.Free;
      try
        FDSock.CloseSocket;
      except
      end;
      RemoveEmptyTemp;
    end;
  end;
end;

function TPowerFTPSend.UploadDirect(const LocalFile, RemoteFile: string;
  OnBytes: TClientTransferBytesEvent; IsCancelled: TClientCancelEvent;
  out Error: string; AStartOffset: Int64): Boolean;
var
  FS: TFileStream;
  Buffer: array[0..65535] of Byte;
  N: LongInt;
  X: Integer;
  StartOffset: Int64;
  Cancelled, Failed: Boolean;
begin
  Result := False;
  Error := '';
  FS := nil;
  try
    if not FileExists(LocalFile) then
    begin
      Error := 'The local file no longer exists: ' + LocalFile;
      Exit;
    end;
    StartOffset := AStartOffset;
    if StartOffset < 0 then
      StartOffset := 0;
    if StartOffset > LocalPathSize(LocalFile) then
    begin
      Error := 'The local file is shorter than the resume position.';
      Exit;
    end;
    if not EnsureBinaryMode(Error) then
      Exit;
    if not DataSocket then
    begin
      Error := 'Could not open a passive data connection: ' +
        SafeErrorText(LastDataError, SafeErrorText(ResultString, 'unexpected reply.'));
      Exit;
    end;
    if StartOffset > 0 then
    begin
      X := FTPCommand('REST ' + IntToStr(StartOffset));
      if (X div 100) <> 3 then
      begin
        Error := 'The server rejected resuming at byte ' + IntToStr(StartOffset) + ': ' +
          SafeErrorText(ResultString, 'REST failed.');
        FDSock.CloseSocket;
        Exit;
      end;
    end;
    X := FTPCommand('STOR ' + RemoteFile);
    if (X div 100) <> 1 then
    begin
      Error := 'Could not upload ' + ExtractFileName(LocalFile) + ': ' +
        SafeErrorText(ResultString, 'server rejected STOR.');
      FDSock.CloseSocket;
      Exit;
    end;
    if not AcceptDataSocket then
    begin
      Error := 'Could not accept the data connection: ' + SafeErrorText(ResultString, 'data channel error.');
      Exit;
    end;
    FS := TFileStream.Create(LocalFile, fmOpenRead or fmShareDenyWrite);
    if StartOffset > 0 then
    begin
      FS.Position := StartOffset;
      if Assigned(OnBytes) then
        OnBytes(StartOffset);
    end;
    Cancelled := False;
    Failed := False;
    repeat
      if Assigned(IsCancelled) and IsCancelled() then
      begin
        Cancelled := True;
        try
          Abort;
        except
        end;
        Break;
      end;
      N := FS.Read(Buffer, SizeOf(Buffer));
      if N <= 0 then
        Break;
      FDSock.SendBuffer(@Buffer, N);
      if FDSock.LastError <> 0 then
      begin
        Failed := True;
        Break;
      end;
      if Assigned(OnBytes) then
        OnBytes(N);
    until False;
    FS.Free;
    FS := nil;
    if Cancelled then
    begin
      FDSock.CloseSocket;
      Error := 'Transfer cancelled.';
      Exit;
    end;
    if Failed then
    begin
      FDSock.CloseSocket;
      Error := 'Upload failed: ' + SafeErrorText(FDSock.LastErrorDesc, 'connection error.');
      Exit;
    end;
    FDSock.CloseSocket;
    X := ReadResult;
    if (X div 100) <> 2 then
    begin
      Error := 'Upload failed: ' + SafeErrorText(ResultString, 'the server did not confirm the transfer.');
      Exit;
    end;
    Result := True;
  except
    on E: Exception do
    begin
      Error := 'Upload failed: ' + E.Message;
      if FS <> nil then
        FS.Free;
      try
        FDSock.CloseSocket;
      except
      end;
    end;
  end;
end;

constructor TFTPClient.Create(const ASite: TSiteProfile);
begin
  inherited Create;
  FSite := ASite.Clone;
  FSession := nil;
  FConnected := False;
  FLastError := '';
  FMlsdUnsupported := False;
  FListAUnsupported := False;
  FRmdTreeUnsupported := False;
  FTimeoutMs := 120000;
  FCurrentPath := '/';
end;

destructor TFTPClient.Destroy;
begin
  Disconnect;
  FSite.Free;
  inherited Destroy;
end;

function TFTPClient.GetSession: TObject;
begin
  Result := FSession;
end;

function TFTPClient.Session: TObject;
begin
  if FSession = nil then
    FSession := TPowerFTPSend.Create;
  Result := FSession;
end;

function TFTPClient.Connect: Boolean;
var
  S: TPowerFTPSend;
  Err: string;
  StartPath: string;
begin
  Result := False;
  if FConnected then
    Exit(True);
  FLastError := '';
  S := TPowerFTPSend(Session);
  S.TargetHost := FSite.Host;
  S.TargetPort := IntToStr(FSite.Port);
  if Trim(FSite.Username) = '' then
    S.UserName := 'anonymous'
  else
    S.UserName := FSite.Username;
  S.Password := FSite.Password;
  S.PassiveMode := FSite.PassiveMode;
  S.AutoTLS := FSite.UseTLS;
  S.WantTLS := FSite.UseTLS;
  S.TLSonData := True;
  S.FullSSL := False;
  S.Timeout := FTimeoutMs;
  S.Sock.SSL.VerifyCert := not FSite.TrustInvalidCertificate;
  S.Sock.SSL.SSLType := LT_all;
  if not S.LoginSecure(Err) then
  begin
    FLastError := Err;
    Exit;
  end;
  FConnected := True;
  FCurrentPath := RemoteNormalizeDirectory(FSite.RemotePath);
  StartPath := FCurrentPath;
  if StartPath <> '/' then
  begin
    if S.ChangeWorkingDir(StartPath) then
      FCurrentPath := StartPath
    else
    begin
      S.ChangeWorkingDir('/');
      FCurrentPath := '/';
      FLastError := 'The start folder ' + StartPath + ' could not be opened; showing /.';
    end;
  end
  else
    S.ChangeWorkingDir('/');
  Result := True;
end;

procedure TFTPClient.Disconnect;
var
  S: TPowerFTPSend;
begin
  if FSession <> nil then
  begin
    S := TPowerFTPSend(FSession);
    FSession := nil;
    try
      if FConnected then
        S.Logout
      else
        S.Sock.CloseSocket;
    except
    end;
    S.Free;
  end;
  FConnected := False;
end;

procedure TFTPClient.Abort;
var
  S: TPowerFTPSend;
begin
  if FSession <> nil then
  begin
    S := TPowerFTPSend(FSession);
    FSession := nil;
    try
      S.Sock.CloseSocket;
    except
    end;
    S.Free;
  end;
  FConnected := False;
end;

function TFTPClient.ListDirectory(const Path: string; Entries: TList; out Error: string): Boolean;
var
  S: TPowerFTPSend;
  Target, Raw, Err: string;
  Parsed: TList;
  I: Integer;
  X: Integer;
  MlsdOk, ListAOk: Boolean;
begin
  Result := False;
  Error := '';
  if not FConnected then
  begin
    Error := 'Not connected.';
    FLastError := Error;
    Exit;
  end;
  if not FTPCommandPathSafe(Path) then
  begin
    Error := 'The remote path contains an invalid control character.';
    FLastError := Error;
    Exit;
  end;
  S := TPowerFTPSend(FSession);
  Target := RemoteNormalizeDirectory(Path);
  X := S.FTPCommand('CWD ' + Target);
  if (X div 100) <> 2 then
  begin
    // Some servers do not accept CWD with a trailing slash; retry the file form.
    X := S.FTPCommand('CWD ' + RemoteNormalizeFile(Target));
    if (X div 100) <> 2 then
    begin
      Error := 'Could not open ' + Target + ': ' + SafeErrorText(S.ResultString, 'server rejected CWD.');
      FLastError := Error;
      Exit;
    end;
  end;
  FCurrentPath := Target;

  MlsdOk := False;
  if not FMlsdUnsupported then
  begin
    MlsdOk := S.FetchRaw('MLSD', Raw, Err);
    if not MlsdOk then
      FMlsdUnsupported := True;
  end;
  ListAOk := False;
  if not MlsdOk then
  begin
    if not FListAUnsupported then
    begin
      ListAOk := S.FetchRaw('LIST -a', Raw, Err);
      if not ListAOk then
        FListAUnsupported := True;
    end;
    if not ListAOk then
    begin
      if not S.FetchRaw('LIST', Raw, Err) then
      begin
        Error := 'Could not list ' + Target + ': ' + SafeErrorText(Err, 'server rejected LIST.');
        FLastError := Error;
        Exit;
      end;
    end;
  end;
  Parsed := nil;
  try
    if MlsdOk then
      Parsed := ParseListing(Raw, lfMlsd)
    else
      Parsed := ParseListing(Raw, lfUnix);
    if Entries <> nil then
      for I := 0 to Parsed.Count - 1 do
        Entries.Add(Parsed[I]);
  finally
    if Parsed <> nil then
      Parsed.Free;
  end;
  Result := True;
end;

function TFTPClient.MakeDirectory(const Path: string; out Error: string): Boolean;
var
  S: TPowerFTPSend;
  X: Integer;
begin
  Error := '';
  if not FConnected then
  begin
    Error := 'Not connected.';
    Exit(False);
  end;
  S := TPowerFTPSend(FSession);
  X := S.FTPCommand('MKD ' + RemoteNormalizeDirectory(Path));
  Result := (X div 100) = 2;
  if not Result then
    Error := 'Could not create the remote folder: ' + SafeErrorText(S.ResultString, 'server rejected MKD.');
end;

function TFTPClient.RemoveFile(const Path: string; out Error: string): Boolean;
var
  S: TPowerFTPSend;
  X: Integer;
begin
  Error := '';
  if not FConnected then
  begin
    Error := 'Not connected.';
    Exit(False);
  end;
  S := TPowerFTPSend(FSession);
  X := S.FTPCommand('DELE ' + RemoteNormalizeFile(Path));
  Result := (X div 100) = 2;
  if not Result then
    Error := 'Could not delete ' + RemoteNormalizeFile(Path) + ': ' + SafeErrorText(S.ResultString, 'server rejected DELE.');
end;

function TFTPClient.RemoveDirectory(const Path: string; out Error: string): Boolean;
var
  S: TPowerFTPSend;
  X: Integer;
begin
  Error := '';
  if not FConnected then
  begin
    Error := 'Not connected.';
    Exit(False);
  end;
  S := TPowerFTPSend(FSession);
  X := S.FTPCommand('RMD ' + RemoteNormalizeDirectory(Path));
  Result := (X div 100) = 2;
  if not Result then
    Error := 'Could not delete the remote folder ' + RemoteNormalizeDirectory(Path) + ': ' +
      SafeErrorText(S.ResultString, 'server rejected RMD.');
end;

function TFTPClient.RenameItem(const OldPath, NewPath: string; out Error: string): Boolean;
var
  S: TPowerFTPSend;
  X: Integer;
begin
  Error := '';
  if not FConnected then
  begin
    Error := 'Not connected.';
    Exit(False);
  end;
  S := TPowerFTPSend(FSession);
  X := S.FTPCommand('RNFR ' + RemoteNormalizeFile(OldPath));
  if (X div 100) <> 3 then
  begin
    Error := 'Could not rename the remote item: ' + SafeErrorText(S.ResultString, 'server rejected RNFR.');
    Exit(False);
  end;
  X := S.FTPCommand('RNTO ' + RemoteNormalizeFile(NewPath));
  Result := (X div 100) = 2;
  if not Result then
    Error := 'Could not rename the remote item: ' + SafeErrorText(S.ResultString, 'server rejected RNTO.');
end;

function TFTPClient.NoOp: Boolean;
var
  S: TPowerFTPSend;
  OldTimeout: Integer;
begin
  Result := False;
  if (not FConnected) or (FSession = nil) then
    Exit;
  S := TPowerFTPSend(FSession);
  OldTimeout := S.Timeout;
  try
    S.Timeout := 10000;
    try
      Result := (S.FTPCommand('NOOP') div 100) = 2;
    except
      Result := False;
    end;
  finally
    S.Timeout := OldTimeout;
  end;
end;

function TFTPClient.SetPermissions(const Path, Mode: string; out Error: string): Boolean;
var
  S: TPowerFTPSend;
  X: Integer;
  ModeValue: LongInt;
  Target: string;
begin
  Error := '';
  if not FConnected then
  begin
    Error := 'Not connected.';
    FLastError := Error;
    Exit(False);
  end;
  if not FTPCommandPathSafe(Path) then
  begin
    Error := 'The remote path contains an invalid control character.';
    FLastError := Error;
    Exit(False);
  end;
  if not TryParseUnixMode(Mode, ModeValue) then
  begin
    Error := 'Enter a 3- or 4-digit octal permission mode, such as 755.';
    FLastError := Error;
    Exit(False);
  end;
  Target := RemoteNormalizeFile(Path);
  S := TPowerFTPSend(FSession);
  X := S.FTPCommand('SITE CHMOD ' + Trim(Mode) + ' ' + Target);
  Result := (X div 100) = 2;
  if not Result then
  begin
    Error := 'Could not set permissions for ' + Target + ': ' +
      SafeErrorText(S.ResultString, 'server rejected SITE CHMOD.');
    FLastError := Error;
  end;
end;

function TFTPClient.UploadFile(const LocalFile, RemoteFile: string;
  OnBytes: TClientTransferBytesEvent; IsCancelled: TClientCancelEvent;
  out Error: string): Boolean;
var
  S: TPowerFTPSend;
  FinalPath, PartPath: string;
  LocalSize, Offset: Int64;
  PartExists: Boolean;
begin
  Error := '';
  Result := False;
  if not FConnected then
  begin
    Error := 'Not connected.';
    FLastError := Error;
    Exit(False);
  end;
  S := TPowerFTPSend(FSession);
  FinalPath := RemoteNormalizeFile(RemoteFile);
  if not S.CanResume then
  begin
    Result := S.UploadDirect(LocalFile, FinalPath, OnBytes, IsCancelled, Error);
    if Result then
      FLastError := ''
    else
      FLastError := Error;
    Exit;
  end;
  LocalSize := LocalPathSize(LocalFile);
  if LocalSize < 0 then
  begin
    Error := 'The local file no longer exists: ' + LocalFile;
    FLastError := Error;
    Exit;
  end;
  PartPath := FTPUploadPartPath(LocalFile, FinalPath);
  Offset := S.FileSize(PartPath);
  PartExists := Offset >= 0;
  if not PartExists then
    Offset := 0;
  if Offset > LocalSize then
  begin
    S.DeleteFile(PartPath);
    Offset := 0;
    PartExists := False;
  end;
  if (not PartExists) or (Offset < LocalSize) then
  begin
    Result := S.UploadDirect(LocalFile, PartPath, OnBytes, IsCancelled, Error, Offset);
    if not Result then
    begin
      FLastError := Error;
      Exit;
    end;
  end
  else if Assigned(OnBytes) and (Offset > 0) then
    OnBytes(Offset);
  // Only replace the destination once the resumable part is complete.
  S.DeleteFile(FinalPath);
  Result := RenameItem(PartPath, FinalPath, Error);
  if Result then
    FLastError := ''
  else
    FLastError := Error;
end;

function TFTPClient.DownloadFile(const RemoteFile, LocalFile: string;
  OnBytes: TClientTransferBytesEvent; IsCancelled: TClientCancelEvent;
  out Error: string): Boolean;
var
  S: TPowerFTPSend;
begin
  if not FConnected then
  begin
    Error := 'Not connected.';
    Exit(False);
  end;
  S := TPowerFTPSend(FSession);
  Result := S.DownloadDirect(RemoteNormalizeFile(RemoteFile), LocalFile, OnBytes, IsCancelled, Error);
  if Result then
    FLastError := ''
  else
    FLastError := Error;
end;

function DeleteCancelled(IsCancelled: TPathCancelEvent): Boolean;
begin
  Result := Assigned(IsCancelled) and IsCancelled();
end;

function TFTPClient.ClearDirectoryTree(const Path: string; Errors: TStrings;
  OnDeleted: TPathItemEvent; IsCancelled: TPathCancelEvent): Boolean;
var
  Entries: TList;
  I: Integer;
  E: TFileEntry;
  Child, Err: string;
  Ok: Boolean;
begin
  Result := True;
  if DeleteCancelled(IsCancelled) then
    Exit(False);
  Entries := TList.Create;
  try
    if not ListDirectory(Path, Entries, Err) then
    begin
      if Errors <> nil then
        Errors.Add(Err);
      Exit(False);
    end;
    if DeleteCancelled(IsCancelled) then
      Exit(False);
    for I := 0 to Entries.Count - 1 do
    begin
      if DeleteCancelled(IsCancelled) then
      begin
        Result := False;
        Break;
      end;
      E := TFileEntry(Entries[I]);
      if (E.Name = '.') or (E.Name = '..') then
        Continue;
      Child := CombineRemotePath(Path, E.Name);
      Err := '';
      if E.IsDirectory then
      begin
        Ok := ClearDirectoryTree(Child, Errors, OnDeleted, IsCancelled);
        if DeleteCancelled(IsCancelled) then
        begin
          Result := False;
          Break;
        end;
        if Ok then
          Ok := RemoveDirectory(Child, Err)
        else
          Ok := False;
      end
      else
        Ok := RemoveFile(Child, Err);
      if not Ok then
      begin
        Result := False;
        if Err <> '' then
          if Errors <> nil then
            Errors.Add(Err);
      end;
      if Ok and Assigned(OnDeleted) then
        OnDeleted(Child);
    end;
  finally
    for I := 0 to Entries.Count - 1 do
      TObject(Entries[I]).Free;
    Entries.Free;
  end;
end;

function TFTPClient.RemoveTreeViaSite(const Path: string; out Error: string): Boolean;
var
  S: TPowerFTPSend;
  X: Integer;
  Reply: string;
begin
  Error := '';
  if not FConnected then
  begin
    Error := 'Not connected.';
    Exit(False);
  end;
  if FRmdTreeUnsupported then
  begin
    Error := 'The server does not support recursive folder deletion.';
    Exit(False);
  end;
  if not FTPCommandPathSafe(Path) then
  begin
    Error := 'The remote path contains an invalid control character.';
    Exit(False);
  end;
  S := TPowerFTPSend(FSession);
  X := S.FTPCommand('SITE RMDTREE ' + RemoteNormalizeDirectory(Path));
  Result := (X div 100) = 2;
  if not Result then
  begin
    Reply := Trim(S.ResultString);
    if (X = 500) or (X = 501) or (X = 502) or (X = 504) or
      (Pos('NOT SUPPORTED', UpperCase(Reply)) > 0) or
      (Pos('UNKNOWN', UpperCase(Reply)) > 0) then
      FRmdTreeUnsupported := True;
    Error := SafeErrorText(Reply, 'server rejected SITE RMDTREE.');
  end;
end;

function TFTPClient.DeleteTree(const Path: string; out Error: string;
  OnDeleted: TPathItemEvent; IsCancelled: TPathCancelEvent): Boolean;
var
  Errors: TStringList;
  DirPath, SiteErr: string;
begin
  Error := '';
  Errors := TStringList.Create;
  try
    DirPath := RemoteNormalizeDirectory(Path);
    if DeleteCancelled(IsCancelled) then
      Exit(False);
    Result := ClearDirectoryTree(DirPath, Errors, OnDeleted, IsCancelled);
    if DeleteCancelled(IsCancelled) then
      Exit(False);
    if not RemoveDirectory(DirPath, Error) then
    begin
      Result := False;
      Errors.Add(Error);
    end
    else if Assigned(OnDeleted) then
      OnDeleted(DirPath);
    if not Result then
    begin
      if DeleteCancelled(IsCancelled) then
        Exit(False);
      if RemoveTreeViaSite(DirPath, SiteErr) then
      begin
        Result := True;
        Error := '';
        if Assigned(OnDeleted) then
          OnDeleted(DirPath);
        Exit;
      end;
    end;
    if Errors.Count > 0 then
    begin
      Result := False;
      Error := Errors.Text;
    end
    else
      Error := '';
  finally
    Errors.Free;
  end;
end;

end.
