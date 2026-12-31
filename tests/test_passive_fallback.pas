program test_passive_fallback;
{$mode objfpc}{$H+}

uses
  cthreads, Classes, SysUtils, blcksock, synsock,
  PowerFTP.Types, PowerFTP.FTPClient;

const
  TestPayload = 'fallback-ok';

type
  TPassiveFallbackServer = class(TThread)
  private
    FListener: TTCPBlockSocket;
    FControl: TTCPBlockSocket;
    FData: TTCPBlockSocket;
    FPort: Integer;
    FStop: Boolean;
    FServerError: string;
    procedure SendLine(const Line: string);
    procedure PrepareDataListener;
    procedure SendData(const Content: string);
    procedure HandleCommand(const Line: string; var Done: Boolean);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Execute; override;
    property Port: Integer read FPort;
    property ServerError: string read FServerError;
  end;

constructor TPassiveFallbackServer.Create;
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FPort := 0;
  FStop := False;
  FServerError := '';
  FListener := TTCPBlockSocket.Create;
  FListener.Bind('127.0.0.1', cAnyPort);
  FListener.Listen;
  FPort := FListener.GetLocalSinPort;
end;

destructor TPassiveFallbackServer.Destroy;
begin
  FStop := True;
  if FListener <> nil then
    FListener.CloseSocket;
  WaitFor;
  if FData <> nil then
    FData.Free;
  if FControl <> nil then
    FControl.Free;
  FListener.Free;
  inherited Destroy;
end;

procedure TPassiveFallbackServer.SendLine(const Line: string);
begin
  FControl.SendString(Line + #13#10);
end;

procedure TPassiveFallbackServer.PrepareDataListener;
begin
  if FData <> nil then
  begin
    FData.CloseSocket;
    FreeAndNil(FData);
  end;
  FData := TTCPBlockSocket.Create;
  FData.Bind('127.0.0.1', cAnyPort);
  FData.Listen;
end;

procedure TPassiveFallbackServer.SendData(const Content: string);
var
  DataConnection: TTCPBlockSocket;
  X: TSocket;
begin
  if FData = nil then
  begin
    SendLine('425 Use PASV or EPSV first.');
    Exit;
  end;
  SendLine('150 Opening data connection.');
  if not FData.CanRead(5000) then
  begin
    SendLine('425 Data connection was not opened.');
    Exit;
  end;
  X := FData.Accept;
  if X = INVALID_SOCKET then
  begin
    SendLine('425 Could not accept the data connection.');
    Exit;
  end;
  DataConnection := TTCPBlockSocket.Create;
  try
    DataConnection.Family := SF_IP4;
    DataConnection.Socket := X;
    DataConnection.GetSins;
    if Content <> '' then
      DataConnection.SendString(Content);
  finally
    DataConnection.Free;
  end;
  FData.CloseSocket;
  FreeAndNil(FData);
  SendLine('226 Transfer complete.');
end;

procedure TPassiveFallbackServer.HandleCommand(const Line: string; var Done: Boolean);
var
  Cmd: string;
  Index: Integer;
begin
  Index := Pos(' ', Line);
  if Index > 0 then
    Cmd := UpperCase(Copy(Line, 1, Index - 1))
  else
    Cmd := UpperCase(Trim(Line));

  if Cmd = 'USER' then
    SendLine('331 Password required.')
  else if Cmd = 'PASS' then
    SendLine('230 Logged in.')
  else if Cmd = 'SYST' then
    SendLine('215 UNIX Type: L8')
  else if Cmd = 'FEAT' then
    FControl.SendString('211-Features:'#13#10' PASV'#13#10' EPSV'#13#10' MLSD'#13#10+
      ' SIZE'#13#10' REST STREAM'#13#10' UTF8'#13#10'211 End.'#13#10)
  else if Cmd = 'TYPE' then
    SendLine('200 Type set.')
  else if Cmd = 'REST' then
    SendLine('350 Restart position accepted.')
  else if Cmd = 'PWD' then
    SendLine('257 "/" is the current directory.')
  else if Cmd = 'CWD' then
    SendLine('250 Directory changed.')
  else if Cmd = 'NOOP' then
    SendLine('200 NOOP ok.')
  else if Cmd = 'SIZE' then
    SendLine('213 ' + IntToStr(Length(TestPayload)))
  else if Cmd = 'PASV' then
  begin
    // Deliberately advertise a reachable host with a closed port. The client
    // must fall back to EPSV after this data connection is refused.
    if FData <> nil then
    begin
      FData.CloseSocket;
      FreeAndNil(FData);
    end;
    SendLine('227 Entering Passive Mode (127,0,0,1,0,1).');
  end
  else if Cmd = 'EPSV' then
  begin
    PrepareDataListener;
    SendLine('229 Entering Extended Passive Mode (|||' + IntToStr(FData.GetLocalSinPort) + '|).');
  end
  else if Cmd = 'MLSD' then
    SendData('type=file;size=' + IntToStr(Length(TestPayload)) +
      ';modify=20260101120000; test.txt'#13#10)
  else if Cmd = 'LIST' then
    SendData('-rw-r--r-- 1 owner group ' + IntToStr(Length(TestPayload)) +
      ' Jan 01 12:00 test.txt'#13#10)
  else if Cmd = 'RETR' then
    SendData(TestPayload)
  else if Cmd = 'QUIT' then
  begin
    SendLine('221 Goodbye.');
    Done := True;
  end
  else
    SendLine('502 Command not implemented: ' + Cmd);
end;

procedure TPassiveFallbackServer.Execute;
var
  Line: string;
  Done: Boolean;
  X: TSocket;
begin
  try
    if not FListener.CanRead(10000) then
    begin
      FServerError := 'The test client did not connect.';
      Exit;
    end;
    X := FListener.Accept;
    if X = INVALID_SOCKET then
    begin
      FServerError := 'Could not accept the test client.';
      Exit;
    end;
    FControl := TTCPBlockSocket.Create;
    FControl.Family := SF_IP4;
    FControl.Socket := X;
    FControl.GetSins;
    SendLine('220 Passive fallback test server ready.');
    Done := False;
    while (not Done) and (not FStop) and (not Terminated) do
    begin
      if not FControl.CanRead(1000) then
        Continue;
      Line := TrimRight(FControl.RecvString(1000));
      if Line = '' then
      begin
        Continue;
      end;
      HandleCommand(Line, Done);
    end;
  except
    on E: Exception do
      FServerError := E.Message;
  end;
end;

var
  Server: TPassiveFallbackServer;
  Client: TFTPClient;
  Site: TSiteProfile;
  Entries: TList;
  Err, LocalFile: string;
  Failures: Integer;
  I: Integer;
begin
  Failures := 0;
  LocalFile := IncludeTrailingPathDelimiter(GetTempDir) +
    'powerftp-passive-fallback-' + IntToHex(QWord(GetTickCount64), 16) + '.txt';
  Server := TPassiveFallbackServer.Create;
  Site := nil;
  Client := nil;
  try
    Site := TSiteProfile.Create;
    Site.Name := 'Passive fallback test';
    Site.Host := '127.0.0.1';
    Site.Port := Server.Port;
    Site.Username := 'tester';
    Site.Password := 'secret';
    Site.RemotePath := '/';
    Site.PassiveMode := True;
    Client := TFTPClient.Create(Site);
    Server.Start;
    if not Client.Connect then
    begin
      Writeln('FAIL: connect: ', Client.LastError);
      Inc(Failures);
    end
    else
    begin
      Entries := TList.Create;
      try
        if not Client.ListDirectory('/', Entries, Err) then
        begin
          Writeln('FAIL: list directory after refused PASV: ', Err);
          Inc(Failures);
        end
        else
        begin
          if Entries.Count <> 1 then
          begin
            Writeln('FAIL: expected one listing entry; got ', Entries.Count);
            Inc(Failures);
          end;
          if (Entries.Count = 1) and (TFileEntry(Entries[0]).Name <> 'test.txt') then
          begin
            Writeln('FAIL: unexpected listing name');
            Inc(Failures);
          end;
        end;
      finally
        for I := 0 to Entries.Count - 1 do
          TObject(Entries[I]).Free;
        Entries.Free;
      end;

      if not Client.DownloadFile('/test.txt', LocalFile, nil, nil, Err) then
      begin
        Writeln('FAIL: download after refused PASV: ', Err);
        Inc(Failures);
      end
      else if not FileExists(LocalFile) then
      begin
        Writeln('FAIL: downloaded file was not created');
        Inc(Failures);
      end
      else
      begin
        with TFileStream.Create(LocalFile, fmOpenRead or fmShareDenyWrite) do
        try
          SetLength(Err, Size);
          if Length(Err) > 0 then
            ReadBuffer(Err[1], Length(Err));
        finally
          Free;
        end;
        if Err <> TestPayload then
        begin
          Writeln('FAIL: unexpected downloaded content');
          Inc(Failures);
        end;
      end;
      Client.Disconnect;
    end;
    if Server.ServerError <> '' then
    begin
      Writeln('FAIL: test server: ', Server.ServerError);
      Inc(Failures);
    end;
  finally
    Client.Free;
    Site.Free;
    Server.Free;
    if FileExists(LocalFile) then
      DeleteFile(LocalFile);
  end;
  if Failures = 0 then
    Writeln('passive fallback tests passed')
  else
    Halt(1);
end.
