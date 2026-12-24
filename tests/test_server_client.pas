program test_server_client;
{$mode objfpc}{$H+}

uses
  cthreads, Classes, SysUtils, Process,
  PowerFTP.Types, PowerFTP.Server, PowerFTP.FTPClient, PowerFTP.FileOps;

type
  TDeleteCancelProbe = class
  public
    Count: Integer;
    CancelAt: Integer;
    procedure ItemDeleted(const Path: string);
    function ShouldCancel: Boolean;
  end;

  TBytesProbe = class
  public
    Bytes: Int64;
    procedure OnBytes(Delta: Int64);
  end;

var
  Failures: Integer = 0;
  WorkDir: string;

procedure TDeleteCancelProbe.ItemDeleted(const Path: string);
begin
  Inc(Count);
end;

function TDeleteCancelProbe.ShouldCancel: Boolean;
begin
  Result := Count >= CancelAt;
end;

procedure TBytesProbe.OnBytes(Delta: Int64);
begin
  Inc(Bytes, Delta);
end;

procedure Check(ACondition: Boolean; const ALabel: string);
begin
  if not ACondition then
  begin
    Inc(Failures);
    Writeln('FAIL: ', ALabel);
  end;
end;

procedure ClearEntries(AList: TList);
var
  I: Integer;
begin
  for I := 0 to AList.Count - 1 do
    TObject(AList[I]).Free;
  AList.Clear;
end;

procedure WriteFile(const Path, Value: string);
var
  F: TFileStream;
begin
  ForceDirectories(ExtractFileDir(Path));
  F := TFileStream.Create(Path, fmCreate);
  try
    if Value <> '' then
      F.WriteBuffer(Value[1], Length(Value));
  finally
    F.Free;
  end;
end;

function ReadFile(const Path: string): string;
var
  F: TFileStream;
begin
  Result := '';
  F := TFileStream.Create(Path, fmOpenRead or fmShareDenyWrite);
  try
    SetLength(Result, F.Size);
    if Length(Result) > 0 then
      F.ReadBuffer(Result[1], Length(Result));
  finally
    F.Free;
  end;
end;

procedure TestOne(UseTls: Boolean);
const
  Port = 22099;
var
  Server: TFTPServer;
  Client: TFTPClient;
  Site: TSiteProfile;
  Err, Step: string;
  Entries: TList;
  LocalFile, Root, TlsTag, CmdOut, JunctionTarget: string;
  Probe: TDeleteCancelProbe;
begin
  if UseTls then
    TlsTag := 'FTPS'
  else
    TlsTag := 'FTP';
  Root := WorkDir + '/server-' + TlsTag;
  ForceDirectories(Root);
  LocalFile := WorkDir + '/upload-' + TlsTag + '.bin';
  WriteFile(LocalFile, 'server-client-test-' + TlsTag);
  Server := TFTPServer.Create;
  try
    Step := 'start ' + TlsTag;
    Check(Server.Start(Root, 'receiver', 'secret', Port, UseTls, Err), Step + ': ' + Err);
    if not Server.Running then
      Exit;
    Site := TSiteProfile.Create;
    Site.Name := 'Test ' + TlsTag;
    Site.Host := '127.0.0.1';
    Site.Port := Port;
    Site.Username := 'receiver';
    Site.Password := 'secret';
    if UseTls then
      Site.Protocol := ProtocolFTPS
    else
      Site.Protocol := ProtocolFTP;
    Site.TrustInvalidCertificate := True;
    Client := TFTPClient.Create(Site);
    try
      Check(Client.Connect, TlsTag + ' connect: ' + Client.LastError);
      if Client.Connected then
      begin
        Check(Client.NoOp, TlsTag + ' NOOP keepalive');
        Entries := TList.Create;
        try
          Check(Client.ListDirectory('/', Entries, Err), TlsTag + ' list root: ' + Err);
          Check(Client.MakeDirectory('/incoming', Err), TlsTag + ' make directory: ' + Err);
          Check(Client.UploadFile(LocalFile, '/incoming/upload.bin', nil, nil, Err),
            TlsTag + ' upload: ' + Err);
          ClearEntries(Entries);
          Check(Client.ListDirectory('/incoming', Entries, Err), TlsTag + ' list incoming: ' + Err);
          Check(Entries.Count = 1, TlsTag + ' uploaded file is listed');
          Check(not Client.SetPermissions('/incoming/upload.bin', '789', Err),
            TlsTag + ' reject invalid permission mode');
          {$IFDEF UNIX}
          Check(Client.SetPermissions('/incoming/upload.bin', '640', Err),
            TlsTag + ' set file permissions: ' + Err);
          ClearEntries(Entries);
          Check(Client.ListDirectory('/incoming', Entries, Err), TlsTag + ' list after chmod: ' + Err);
          Check(Entries.Count = 1, TlsTag + ' file is listed after chmod');
          if Entries.Count = 1 then
            Check(TFileEntry(Entries[0]).Permission = '-rw-r-----',
              TlsTag + ' changed file permission is listed');
          {$ELSE}
          Check(not Client.SetPermissions('/incoming/upload.bin', '640', Err),
            TlsTag + ' SITE CHMOD is rejected on Windows');
          Check(Err <> '', TlsTag + ' SITE CHMOD error is reported');
          {$ENDIF}
          Check(Client.DownloadFile('/incoming/upload.bin', WorkDir + '/download-' + TlsTag + '.bin',
            nil, nil, Err), TlsTag + ' download: ' + Err);
          Check(ReadFile(WorkDir + '/download-' + TlsTag + '.bin') = 'server-client-test-' + TlsTag,
            TlsTag + ' download content');
          Check(Client.RenameItem('/incoming/upload.bin', '/incoming/renamed.bin', Err),
            TlsTag + ' rename: ' + Err);
          Check(Client.RemoveFile('/incoming/renamed.bin', Err), TlsTag + ' remove file: ' + Err);
          Check(Client.RemoveDirectory('/incoming', Err), TlsTag + ' remove directory: ' + Err);
          Check(Client.MakeDirectory('/rename-source', Err), TlsTag + ' make rename source: ' + Err);
          Check(Client.UploadFile(LocalFile, '/rename-source/child.txt', nil, nil, Err),
            TlsTag + ' upload rename source child: ' + Err);
          Check(Client.RenameItem('/rename-source', '/rename-target', Err),
            TlsTag + ' rename folder: ' + Err);
          Check(FileExists(Root + '/rename-target/child.txt'),
            TlsTag + ' renamed folder keeps its contents');
          Check(not DirectoryExists(Root + '/rename-source'),
            TlsTag + ' old folder name is gone after rename');
          Check(Client.DeleteTree('/rename-target', Err), TlsTag + ' remove renamed folder: ' + Err);
          Check(Client.MakeDirectory('/tree', Err), TlsTag + ' make nested tree: ' + Err);
          Check(Client.MakeDirectory('/tree/sub', Err), TlsTag + ' make nested subfolder: ' + Err);
          Check(Client.MakeDirectory('/tree/sub/empty', Err), TlsTag + ' make empty nested folder: ' + Err);
          Check(Client.UploadFile(LocalFile, '/tree/root.txt', nil, nil, Err),
            TlsTag + ' upload tree root file: ' + Err);
          Check(Client.UploadFile(LocalFile, '/tree/sub/child.txt', nil, nil, Err),
            TlsTag + ' upload tree child file: ' + Err);
          Probe := TDeleteCancelProbe.Create;
          try
            Probe.Count := 0;
            Probe.CancelAt := 1;
            Check(not Client.DeleteTree('/tree', Err, @Probe.ItemDeleted, @Probe.ShouldCancel),
              TlsTag + ' recursive delete can be cancelled');
            Check(Probe.Count >= 1, TlsTag + ' recursive delete reports progress');
            Check(DirectoryExists(Root + '/tree'),
              TlsTag + ' cancelled recursive delete leaves the tree');
          finally
            Probe.Free;
          end;
          Check(Client.DeleteTree('/tree', Err), TlsTag + ' delete nested tree: ' + Err);
          Check(not DirectoryExists(Root + '/tree'), TlsTag + ' nested tree removed');
          {$IFDEF WINDOWS}
          Check(Client.MakeDirectory('/hidden-tree', Err),
            TlsTag + ' make hidden tree: ' + Err);
          Check(Client.MakeDirectory('/hidden-tree/hidden-child', Err),
            TlsTag + ' make hidden child: ' + Err);
          Check(Client.UploadFile(LocalFile, '/hidden-tree/hidden-file.txt', nil, nil, Err),
            TlsTag + ' upload hidden file: ' + Err);
          Check(Client.UploadFile(LocalFile, '/hidden-tree/hidden-child/child.txt', nil, nil, Err),
            TlsTag + ' upload hidden child file: ' + Err);
          FileSetAttr(Root + '/hidden-tree/hidden-file.txt', faHidden);
          FileSetAttr(Root + '/hidden-tree/hidden-child/child.txt', faHidden);
          FileSetAttr(Root + '/hidden-tree/hidden-child', faDirectory or faHidden);
          FileSetAttr(Root + '/hidden-tree', faDirectory or faHidden);
          Check(Client.DeleteTree('/hidden-tree', Err),
            TlsTag + ' delete hidden tree: ' + Err);
          Check(not DirectoryExists(Root + '/hidden-tree'),
            TlsTag + ' hidden tree removed');

          Check(Client.MakeDirectory('/junction-tree', Err),
            TlsTag + ' make junction tree: ' + Err);
          JunctionTarget := WorkDir + '/junction-target-' + TlsTag;
          ForceDirectories(JunctionTarget);
          WriteFile(JunctionTarget + '/keep.txt', 'junction-target');
          RunCommand('cmd.exe', ['/c', 'mklink', '/J',
            StringReplace(Root, '/', '\', [rfReplaceAll]) + '\junction-tree\link',
            StringReplace(JunctionTarget, '/', '\', [rfReplaceAll])], CmdOut);
          Check(DirectoryExists(Root + '/junction-tree/link'),
            TlsTag + ' junction created');
          Check(Client.DeleteTree('/junction-tree', Err),
            TlsTag + ' delete junction tree: ' + Err);
          Check(not DirectoryExists(Root + '/junction-tree'),
            TlsTag + ' junction tree removed');
          Check(FileExists(JunctionTarget + '/keep.txt'),
            TlsTag + ' junction target preserved');

          Check(Client.MakeDirectory('/readonly-tree', Err),
            TlsTag + ' make read-only tree: ' + Err);
          Check(Client.MakeDirectory('/readonly-tree/child', Err),
            TlsTag + ' make read-only child: ' + Err);
          Check(Client.UploadFile(LocalFile, '/readonly-tree/child/file.txt', nil, nil, Err),
            TlsTag + ' upload read-only file: ' + Err);
          FileSetAttr(Root + '/readonly-tree/child/file.txt', faReadOnly);
          FileSetAttr(Root + '/readonly-tree/child', faDirectory or faReadOnly);
          FileSetAttr(Root + '/readonly-tree', faDirectory or faReadOnly);
          Check(Client.DeleteTree('/readonly-tree', Err),
            TlsTag + ' delete read-only tree: ' + Err);
          Check(not DirectoryExists(Root + '/readonly-tree'),
            TlsTag + ' read-only tree removed');
          {$ENDIF}
          ClearEntries(Entries);
          Check(Client.ListDirectory('/', Entries, Err), TlsTag + ' final list: ' + Err);
          Check(Entries.Count = 0, TlsTag + ' directory is empty after cleanup');
        finally
          ClearEntries(Entries);
          Entries.Free;
        end;
        Client.Disconnect;
      end;
    finally
      Client.Free;
      Site.Free;
    end;
    Server.Stop;
    Check(not Server.Running, TlsTag + ' server stopped');
  finally
    Server.Free;
  end;
end;

procedure TestResume(UseTls: Boolean);
const
  Port = 22099;
var
  Server: TFTPServer;
  Client: TFTPClient;
  Site: TSiteProfile;
  Err, TlsTag, Root, LocalFile, DownloadFile, Data, PartPath: string;
  Probe: TBytesProbe;
begin
  if UseTls then
    TlsTag := 'FTPS'
  else
    TlsTag := 'FTP';
  Root := WorkDir + '/resume-' + TlsTag;
  ForceDirectories(Root);
  TlsTag := TlsTag + ' resume';
  Data := StringOfChar('R', 50000) + StringOfChar('S', 50000);
  LocalFile := WorkDir + '/resume-local-' + TlsTag + '.bin';
  DownloadFile := WorkDir + '/resume-download-' + TlsTag + '.bin';
  WriteFile(LocalFile, Data);
  Server := TFTPServer.Create;
  try
    Check(Server.Start(Root, 'receiver', 'secret', Port, UseTls, Err),
      TlsTag + ': start server: ' + Err);
    if not Server.Running then
      Exit;
    Site := TSiteProfile.Create;
    Site.Name := 'Resume ' + TlsTag;
    Site.Host := '127.0.0.1';
    Site.Port := Port;
    Site.Username := 'receiver';
    Site.Password := 'secret';
    if UseTls then
      Site.Protocol := ProtocolFTPS
    else
      Site.Protocol := ProtocolFTP;
    Site.TrustInvalidCertificate := True;
    Client := TFTPClient.Create(Site);
    try
      Check(Client.Connect, TlsTag + ': connect: ' + Client.LastError);
      if Client.Connected then
      begin
        // Upload resume: an interrupted part from the same local file is resumed.
        PartPath := FTPUploadPartPath(LocalFile, '/resume-upload.bin');
        WriteFile(Root + PartPath, Copy(Data, 1, 40000));
        Probe := TBytesProbe.Create;
        try
          Probe.Bytes := 0;
          Check(Client.UploadFile(LocalFile, '/resume-upload.bin',
            @Probe.OnBytes, nil, Err), TlsTag + ': resumed upload: ' + Err);
          Check(Probe.Bytes = Length(Data), TlsTag + ': resumed upload progress includes existing bytes');
          Check(ReadFile(Root + '/resume-upload.bin') = Data,
            TlsTag + ': resumed upload content');
          Check(not FileExists(Root + PartPath), TlsTag + ': resumed upload removes the part file');
        finally
          Probe.Free;
        end;

        // Download resume: an existing local .pftmp is continued with REST.
        WriteFile(DownloadFile + '.pftmp', Copy(Data, 1, 60000));
        Probe := TBytesProbe.Create;
        try
          Probe.Bytes := 0;
          Check(Client.DownloadFile('/resume-upload.bin', DownloadFile,
            @Probe.OnBytes, nil, Err), TlsTag + ': resumed download: ' + Err);
          Check(Probe.Bytes = Length(Data), TlsTag + ': resumed download progress includes existing bytes');
          Check(ReadFile(DownloadFile) = Data, TlsTag + ': resumed download content');
          Check(not FileExists(DownloadFile + '.pftmp'), TlsTag + ': resumed download removes the temp file');
        finally
          Probe.Free;
        end;
        Client.Disconnect;
      end;
    finally
      Client.Free;
      Site.Free;
    end;
    Server.Stop;
  finally
    Server.Free;
  end;
end;

begin
  WorkDir := '/tmp/powerftp-server-tests-' + IntToStr(GetProcessID);
  if DirectoryExists(WorkDir) then
    DeleteLocalPath(WorkDir, nil);
  ForceDirectories(WorkDir);
  try
    TestOne(False);
    TestOne(True);
    TestResume(False);
    TestResume(True);
    if Failures = 0 then
      Writeln('server/client tests passed')
    else
    begin
      Writeln(Failures, ' server/client test(s) failed');
      Halt(1);
    end;
  finally
    DeleteLocalPath(WorkDir, nil);
  end;
end.
