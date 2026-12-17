program test_queue;
{$mode objfpc}{$H+}

uses
  cthreads, Classes, SysUtils,
  PowerFTP.Types, PowerFTP.Server, PowerFTP.TransferQueue, PowerFTP.FileOps;

var
  Failures: Integer = 0;
  WorkDir: string;

procedure Check(ACondition: Boolean; const ALabel: string);
begin
  if not ACondition then
  begin
    Inc(Failures);
    Writeln('FAIL: ', ALabel);
  end;
end;

procedure MakeFile(const Path, Value: string);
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

function WaitIdle(AQueue: TTransferQueue; MaxSeconds: Integer): Boolean;
var
  Deadline: QWord;
  Busy: Boolean;
  I: Integer;
begin
  Deadline := GetTickCount64 + QWord(MaxSeconds) * 1000;
  repeat
    AQueue.Lock;
    try
      Busy := False;
      for I := 0 to AQueue.Tasks.Count - 1 do
        if TTransferTask(AQueue.Tasks[I]).Status in [tsQueued, tsRunning] then
          Busy := True;
    finally
      AQueue.Unlock;
    end;
    if not Busy then
      Exit(True);
    Sleep(50);
  until GetTickCount64 > Deadline;
  Result := False;
end;

function AllFinished(AQueue: TTransferQueue): Boolean;
var
  I: Integer;
begin
  Result := True;
  AQueue.Lock;
  try
    for I := 0 to AQueue.Tasks.Count - 1 do
      if TTransferTask(AQueue.Tasks[I]).Status <> tsCompleted then
      begin
        Writeln('Task ', TTransferTask(AQueue.Tasks[I]).DisplayName, ': ',
          TTransferTask(AQueue.Tasks[I]).StatusText);
        Result := False;
      end;
  finally
    AQueue.Unlock;
  end;
end;

var
  Server: TFTPServer;
  Queue: TTransferQueue;
  Site: TSiteProfile;
  Err, Remote: string;
begin
  WorkDir := '/tmp/powerftp-queue-tests-' + IntToStr(GetProcessID);
  if DirectoryExists(WorkDir) then
    DeleteLocalPath(WorkDir, nil);
  ForceDirectories(WorkDir);
  Remote := WorkDir + '/remote';
  ForceDirectories(Remote);
  try
    MakeFile(WorkDir + '/local/a.bin', StringOfChar('A', 100000));
    MakeFile(WorkDir + '/local/b.bin', StringOfChar('B', 50000));
    MakeFile(WorkDir + '/local/folder/f1.txt', 'one');
    MakeFile(WorkDir + '/local/folder/sub/f2.txt', 'two');
    ForceDirectories(WorkDir + '/local/folder/empty');
    Server := TFTPServer.Create;
    try
      Check(Server.Start(Remote, 'queue-user', 'queue-pass', 22098, False, Err), 'start server: ' + Err);
      if not Server.Running then
        Exit;
      Site := TSiteProfile.Create;
      Site.Name := 'Queue test';
      Site.Host := '127.0.0.1';
      Site.Port := 22098;
      Site.Username := 'queue-user';
      Site.Password := 'queue-pass';
      Queue := TTransferQueue.Create;
      try
        Queue.EnqueueFile(True, Site, WorkDir + '/local/a.bin', '/a.bin', 'a.bin', 100000);
        Queue.EnqueueFile(True, Site, WorkDir + '/local/b.bin', '/b.bin', 'b.bin', 50000);
        Queue.EnqueueFolder(True, Site, WorkDir + '/local/folder', '/folder', 'folder');
        Check(WaitIdle(Queue, 45), 'uploads complete');
        Check(AllFinished(Queue), 'upload tasks completed successfully');
        Check(FileExists(Remote + '/a.bin'), 'uploaded a.bin exists');
        Check(FileExists(Remote + '/b.bin'), 'uploaded b.bin exists');
        Check(FileExists(Remote + '/folder/sub/f2.txt'), 'uploaded nested file exists');
        Check(DirectoryExists(Remote + '/folder/empty'), 'uploaded empty folder exists');
        Queue.EnqueueFolder(False, Site, WorkDir + '/downloaded/folder', '/folder', 'folder');
        Check(WaitIdle(Queue, 45), 'download complete');
        Check(AllFinished(Queue), 'download task completed successfully');
        if ReadFile(WorkDir + '/downloaded/folder/sub/f2.txt') <> 'two' then
        begin
          Inc(Failures);
          Writeln('FAIL: downloaded content');
        end;
        Check(DirectoryExists(WorkDir + '/downloaded/folder/empty'), 'downloaded empty folder exists');
      finally
        Queue.Free;
        Site.Free;
      end;
      Server.Stop;
    finally
      Server.Free;
    end;
    if Failures = 0 then
      Writeln('queue tests passed')
    else
    begin
      Writeln(Failures, ' queue test(s) failed');
      Halt(1);
    end;
  finally
    DeleteLocalPath(WorkDir, nil);
  end;
end.
