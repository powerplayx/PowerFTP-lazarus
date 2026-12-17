unit PowerFTP.TransferQueue;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, SyncObjs, PowerFTP.Types;

type
  TTransferTask = class(TObject)
  public
    Id: string;
    Kind: TTransferKind;
    Site: TSiteProfile;
    LocalPath: string;
    RemotePath: string;
    DisplayName: string;
    Status: TTransferStatus;
    Error: string;
    BytesDone: Int64;
    BytesTotal: Int64;
    FilesDone: Integer;
    FilesTotal: Integer;
    CurrentName: string;
    CancelRequested: Boolean;
    CreatedAt: TDateTime;
    StartedAt: TDateTime;
    FinishedAt: TDateTime;
    constructor Create;
    destructor Destroy; override;
    function ProgressPercent: Integer;
    function StatusText: string;
    function IsActive: Boolean;
    function IsFinished: Boolean;
  end;

  TTransferQueue = class;

  TTransferManagerThread = class(TThread)
  private
    FQueue: TTransferQueue;
  protected
    procedure Execute; override;
  public
    constructor Create(AQueue: TTransferQueue);
  end;

  TTransferWorker = class(TThread)
  private
    FQueue: TTransferQueue;
    FTask: TTransferTask;
    function Cancelled: Boolean;
    procedure Bytes(Delta: Int64);
    procedure SetCurrentName(const Value: string);
    procedure UpdateTotals(AFiles: Integer; ABytes: Int64);
    procedure AddFileDone;
    function UploadFile: Boolean;
    function DownloadFile: Boolean;
    function UploadFolder: Boolean;
    function DownloadFolderRecursive(Client: TObject; const RemoteDir, LocalDir: string; out Error: string): Boolean;
    function DownloadFolder: Boolean;
    function RunTask(out Error: string): Boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(AQueue: TTransferQueue; ATask: TTransferTask);
  end;

  TTransferQueue = class(TObject)
  public
    FLock: TCriticalSection;
    Tasks: TList;
    Shutdown: Boolean;
    CompletedSerial: QWord;
    Manager: TTransferManagerThread;
    constructor Create;
    destructor Destroy; override;
    function EnqueueFile(AUpload: Boolean; const ASite: TSiteProfile;
      const ALocalPath, ARemotePath, ADisplayName: string; AInitialSize: Int64): TTransferTask;
    function EnqueueFolder(AUpload: Boolean; const ASite: TSiteProfile;
      const ALocalPath, ARemotePath, ADisplayName: string): TTransferTask;
    procedure Lock;
    procedure Unlock;
    function ActiveCount: Integer;
    function Busy: Boolean;
    function Idle: Boolean;
    function RunningCount: Integer;
    function TaskCount: Integer;
    procedure CancelRunning;
    function RetryFailed: Integer;
    function ClearFinished: Integer;
    function FirstRunning: TTransferTask;
  end;

implementation

uses
  Math, PowerFTP.FTPClient, PowerFTP.FileOps;

const
  MaxConcurrentTransfers = 2;

constructor TTransferTask.Create;
begin
  inherited Create;
  Id := SiteId;
  Kind := tkUploadFile;
  Site := nil;
  LocalPath := '';
  RemotePath := '';
  DisplayName := '';
  Status := tsQueued;
  Error := '';
  BytesDone := 0;
  BytesTotal := 0;
  FilesDone := 0;
  FilesTotal := 0;
  CurrentName := '';
  CancelRequested := False;
  CreatedAt := Now;
  StartedAt := 0;
  FinishedAt := 0;
end;

destructor TTransferTask.Destroy;
begin
  Site.Free;
  inherited Destroy;
end;

function TTransferTask.ProgressPercent: Integer;
begin
  if Status = tsCompleted then
    Exit(100);
  if BytesTotal > 0 then
    Result := EnsureRange(Round(BytesDone * 100 / BytesTotal), 0, 100)
  else if FilesTotal > 0 then
    Result := EnsureRange(Round(FilesDone * 100 / FilesTotal), 0, 100)
  else
    Result := 0;
end;

function TTransferTask.StatusText: string;
begin
  case Status of
    tsQueued: Result := 'Queued';
    tsRunning: Result := 'Running';
    tsCompleted: Result := 'Completed';
    tsFailed: Result := 'Failed';
    tsCancelled: Result := 'Cancelled';
  else
    Result := '';
  end;
end;

function TTransferTask.IsActive: Boolean;
begin
  Result := Status = tsRunning;
end;

function TTransferTask.IsFinished: Boolean;
begin
  Result := Status in [tsCompleted, tsFailed, tsCancelled];
end;

constructor TTransferManagerThread.Create(AQueue: TTransferQueue);
begin
  inherited Create(True);
  FQueue := AQueue;
  FreeOnTerminate := False;
end;

procedure TTransferManagerThread.Execute;
var
  StartList: TList;
  I, Active: Integer;
  Task: TTransferTask;
  Worker: TTransferWorker;
begin
  StartList := TList.Create;
  try
    while True do
    begin
      StartList.Clear;
      FQueue.Lock;
      try
        if FQueue.Shutdown then
          Active := MaxInt
        else
        begin
          Active := 0;
          for I := 0 to FQueue.Tasks.Count - 1 do
          begin
            Task := TTransferTask(FQueue.Tasks[I]);
            if Task.Status = tsRunning then
              Inc(Active);
          end;
          for I := 0 to FQueue.Tasks.Count - 1 do
          begin
            if Active >= MaxConcurrentTransfers then
              Break;
            Task := TTransferTask(FQueue.Tasks[I]);
            if Task.Status = tsQueued then
            begin
              Task.Status := tsRunning;
              Task.StartedAt := Now;
              Task.FinishedAt := 0;
              Task.Error := '';
              StartList.Add(Task);
              Inc(Active);
            end;
          end;
        end;
      finally
        FQueue.Unlock;
      end;
      if FQueue.Shutdown then
        Break;
      for I := 0 to StartList.Count - 1 do
      begin
        Worker := TTransferWorker.Create(FQueue, TTransferTask(StartList[I]));
        Worker.FreeOnTerminate := True;
        Worker.Start;
      end;
      Sleep(40);
    end;
    // Wait for cancel-aware workers to leave the task objects before the queue frees them.
    while True do
    begin
      Sleep(40);
      FQueue.Lock;
      try
        Active := 0;
        for I := 0 to FQueue.Tasks.Count - 1 do
          if TTransferTask(FQueue.Tasks[I]).Status = tsRunning then
            Inc(Active);
      finally
        FQueue.Unlock;
      end;
      if Active = 0 then
        Break;
    end;
  finally
    StartList.Free;
  end;
end;

constructor TTransferWorker.Create(AQueue: TTransferQueue; ATask: TTransferTask);
begin
  inherited Create(True);
  FQueue := AQueue;
  FTask := ATask;
  FreeOnTerminate := True;
end;

function TTransferWorker.Cancelled: Boolean;
begin
  FQueue.Lock;
  try
    Result := FTask.CancelRequested or FQueue.Shutdown;
  finally
    FQueue.Unlock;
  end;
end;

procedure TTransferWorker.Bytes(Delta: Int64);
begin
  FQueue.Lock;
  try
    Inc(FTask.BytesDone, Delta);
  finally
    FQueue.Unlock;
  end;
end;

procedure TTransferWorker.SetCurrentName(const Value: string);
begin
  FQueue.Lock;
  try
    FTask.CurrentName := Value;
  finally
    FQueue.Unlock;
  end;
end;

procedure TTransferWorker.UpdateTotals(AFiles: Integer; ABytes: Int64);
begin
  FQueue.Lock;
  try
    FTask.FilesTotal := AFiles;
    FTask.BytesTotal := ABytes;
  finally
    FQueue.Unlock;
  end;
end;

procedure TTransferWorker.AddFileDone;
begin
  FQueue.Lock;
  try
    Inc(FTask.FilesDone);
  finally
    FQueue.Unlock;
  end;
end;

function LocalJoin(const Root, Relative: string): string;
var
  Parts: TStringList;
  I: Integer;
begin
  Result := Root;
  Parts := TStringList.Create;
  try
    Parts.StrictDelimiter := True;
    Parts.Delimiter := '/';
    Parts.DelimitedText := Relative;
    for I := 0 to Parts.Count - 1 do
      if Parts[I] <> '' then
        Result := IncludeTrailingPathDelimiter(Result) + Parts[I];
  finally
    Parts.Free;
  end;
end;

function RemoteJoinRelative(const Base, Relative: string): string;
begin
  Result := RemoteNormalizeDirectory(Base) + Relative;
  Result := RemoteNormalizeFile(Result);
end;

function TTransferWorker.UploadFile: Boolean;
var
  Client: TFTPClient;
  Err: string;
begin
  Result := False;
  if not FileExists(FTask.LocalPath) then
  begin
    FQueue.Lock;
    try
      FTask.Error := 'The local file no longer exists.';
    finally
      FQueue.Unlock;
    end;
    Exit;
  end;
  Client := TFTPClient.Create(FTask.Site);
  try
    if not Client.Connect then
    begin
      FQueue.Lock;
      try
        FTask.Error := Client.LastError;
      finally
        FQueue.Unlock;
      end;
      Exit;
    end;
    Result := Client.UploadFile(FTask.LocalPath, FTask.RemotePath, @Bytes, @Cancelled, Err);
    if not Result then
    begin
      FQueue.Lock;
      try
        FTask.Error := Err;
      finally
        FQueue.Unlock;
      end;
    end;
  finally
    Client.Disconnect;
    Client.Free;
  end;
end;

function TTransferWorker.DownloadFile: Boolean;
var
  Client: TFTPClient;
  Err: string;
  Parent, TempErr: string;
begin
  Result := False;
  Parent := ExtractFileDir(FTask.LocalPath);
  if not EnsureLocalDirectory(Parent, TempErr) then
  begin
    FQueue.Lock;
    try
      FTask.Error := TempErr;
    finally
      FQueue.Unlock;
    end;
    Exit;
  end;
  Client := TFTPClient.Create(FTask.Site);
  try
    if not Client.Connect then
    begin
      FQueue.Lock;
      try
        FTask.Error := Client.LastError;
      finally
        FQueue.Unlock;
      end;
      Exit;
    end;
    Result := Client.DownloadFile(FTask.RemotePath, FTask.LocalPath, @Bytes, @Cancelled, Err);
    if not Result then
    begin
      FQueue.Lock;
      try
        FTask.Error := Err;
      finally
        FQueue.Unlock;
      end;
    end;
  finally
    Client.Disconnect;
    Client.Free;
  end;
end;

function TTransferWorker.UploadFolder: Boolean;
var
  Client: TFTPClient;
  Tree: TLocalPathList;
  Err, RemoteTarget: string;
  I: Integer;
  FileTarget: string;
  Ok: Boolean;
begin
  Result := False;
  Tree := TLocalPathList.Create;
  try
    Client := TFTPClient.Create(FTask.Site);
    try
      if not Client.Connect then
      begin
        FQueue.Lock;
        try
          FTask.Error := Client.LastError;
        finally
          FQueue.Unlock;
        end;
        Exit;
      end;
      ScanLocalTree(FTask.LocalPath, Tree, Err);
      if Err <> '' then
      begin
        FQueue.Lock;
        try
          FTask.Error := Err;
        finally
          FQueue.Unlock;
        end;
        Exit;
      end;
      UpdateTotals(Tree.Files.Count, LocalTotalBytes(Tree, FTask.LocalPath));
      FQueue.Lock;
      try
        FTask.BytesDone := 0;
        FTask.FilesDone := 0;
      finally
        FQueue.Unlock;
      end;
      if Cancelled then
        Exit;
      // The top folder itself; failure can simply mean it already exists.
      Client.MakeDirectory(FTask.RemotePath, Err);
      for I := 0 to Tree.Dirs.Count - 1 do
      begin
        if Cancelled then
          Exit;
        Client.MakeDirectory(RemoteJoinRelative(FTask.RemotePath, Tree.Dirs[I]), Err);
      end;
      for I := 0 to Tree.Files.Count - 1 do
      begin
        if Cancelled then
          Exit;
        SetCurrentName(Tree.Files[I]);
        FileTarget := RemoteJoinRelative(FTask.RemotePath, Tree.Files[I]);
        Ok := Client.UploadFile(LocalJoin(FTask.LocalPath, Tree.Files[I]), FileTarget,
          @Bytes, @Cancelled, Err);
        if not Ok then
        begin
          FQueue.Lock;
          try
            FTask.Error := Err;
          finally
            FQueue.Unlock;
          end;
          Exit;
        end;
        AddFileDone;
      end;
      Result := True;
    finally
      Client.Disconnect;
      Client.Free;
    end;
  finally
    Tree.Free;
  end;
end;

function TTransferWorker.DownloadFolderRecursive(Client: TObject; const RemoteDir, LocalDir: string; out Error: string): Boolean;
var
  C: TFTPClient;
  Entries: TList;
  I: Integer;
  E: TFileEntry;
  ChildRemote, ChildLocal, ChildName, Err: string;
begin
  Error := '';
  Result := False;
  C := TFTPClient(Client);
  Entries := TList.Create;
  try
    if not C.ListDirectory(RemoteDir, Entries, Err) then
    begin
      Error := Err;
      Exit;
    end;
    for I := 0 to Entries.Count - 1 do
    begin
      if Cancelled then
      begin
        Error := 'Transfer cancelled.';
        Exit;
      end;
      E := TFileEntry(Entries[I]);
      ChildName := SanitizeLocalFileName(E.Name);
      if ChildName = '' then
        ChildName := '_';
      ChildRemote := CombineRemotePath(RemoteDir, E.Name);
      ChildLocal := IncludeTrailingPathDelimiter(LocalDir) + ChildName;
      if E.IsDirectory then
      begin
        if not EnsureLocalDirectory(ChildLocal, Err) then
        begin
          Error := Err;
          Exit;
        end;
        if not DownloadFolderRecursive(Client, RemoteNormalizeDirectory(ChildRemote), ChildLocal, Err) then
        begin
          Error := Err;
          Exit;
        end;
      end
      else
      begin
        FQueue.Lock;
        try
          Inc(FTask.FilesTotal);
          Inc(FTask.BytesTotal, E.Size);
        finally
          FQueue.Unlock;
        end;
        SetCurrentName(E.Name);
        if not C.DownloadFile(ChildRemote, ChildLocal, @Bytes, @Cancelled, Err) then
        begin
          Error := Err;
          Exit;
        end;
        AddFileDone;
      end;
    end;
    Result := True;
  finally
    for I := 0 to Entries.Count - 1 do
      TObject(Entries[I]).Free;
    Entries.Free;
  end;
end;

function TTransferWorker.DownloadFolder: Boolean;
var
  Client: TFTPClient;
  Err: string;
begin
  Result := False;
  Client := TFTPClient.Create(FTask.Site);
  try
    if not Client.Connect then
    begin
      FQueue.Lock;
      try
        FTask.Error := Client.LastError;
      finally
        FQueue.Unlock;
      end;
      Exit;
    end;
    UpdateTotals(0, 0);
    FQueue.Lock;
    try
      FTask.BytesDone := 0;
      FTask.FilesDone := 0;
    finally
      FQueue.Unlock;
    end;
    if not EnsureLocalDirectory(FTask.LocalPath, Err) then
    begin
      FQueue.Lock;
      try
        FTask.Error := Err;
      finally
        FQueue.Unlock;
      end;
      Exit;
    end;
    Result := DownloadFolderRecursive(Client, RemoteNormalizeDirectory(FTask.RemotePath), FTask.LocalPath, Err);
    if not Result then
    begin
      FQueue.Lock;
      try
        FTask.Error := Err;
      finally
        FQueue.Unlock;
      end;
    end;
  finally
    Client.Disconnect;
    Client.Free;
  end;
end;

function TTransferWorker.RunTask(out Error: string): Boolean;
begin
  Error := '';
  case FTask.Kind of
    tkUploadFile: Result := UploadFile;
    tkDownloadFile: Result := DownloadFile;
    tkUploadFolder: Result := UploadFolder;
    tkDownloadFolder: Result := DownloadFolder;
  else
    Result := False;
  end;
  if not Result then
  begin
    FQueue.Lock;
    try
      Error := FTask.Error;
    finally
      FQueue.Unlock;
    end;
  end;
end;

procedure TTransferWorker.Execute;
var
  Err: string;
  Ok: Boolean;
  WasCancelled: Boolean;
begin
  try
    try
      Ok := RunTask(Err);
    except
      on E: Exception do
      begin
        Ok := False;
        Err := E.Message;
      end;
    end;
    WasCancelled := Cancelled;
    FQueue.Lock;
    try
      if Ok then
      begin
        FTask.Status := tsCompleted;
        FTask.Error := '';
        FTask.CurrentName := '';
      end
      else if WasCancelled then
      begin
        FTask.Status := tsCancelled;
        if Err = '' then
          Err := 'Transfer cancelled.';
        FTask.Error := Err;
      end
      else
      begin
        FTask.Status := tsFailed;
        if Err = '' then
          Err := 'The transfer failed.';
        FTask.Error := Err;
      end;
      FTask.FinishedAt := Now;
      Inc(FQueue.CompletedSerial);
    finally
      FQueue.Unlock;
    end;
    FQueue.Lock;
    try
      // Make the final state visible before the thread disappears.
      if FTask.FilesTotal < FTask.FilesDone then
        FTask.FilesTotal := FTask.FilesDone;
    finally
      FQueue.Unlock;
    end;
  except
    // A final protection against an unexpected failure in worker bookkeeping.
    try
      FQueue.Lock;
      try
        FTask.Status := tsFailed;
        FTask.Error := 'The transfer worker stopped unexpectedly.';
        FTask.FinishedAt := Now;
      finally
        FQueue.Unlock;
      end;
    except
    end;
  end;
end;

constructor TTransferQueue.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  Tasks := TList.Create;
  Shutdown := False;
  CompletedSerial := 0;
  Manager := TTransferManagerThread.Create(Self);
  Manager.Start;
end;

destructor TTransferQueue.Destroy;
var
  I: Integer;
begin
  Lock;
  try
    Shutdown := True;
    for I := 0 to Tasks.Count - 1 do
      TTransferTask(Tasks[I]).CancelRequested := True;
  finally
    Unlock;
  end;
  if Manager <> nil then
  begin
    Manager.WaitFor;
    FreeAndNil(Manager);
  end;
  // Free tasks after every worker has left them.
  while Tasks.Count > 0 do
  begin
    TObject(Tasks[Tasks.Count - 1]).Free;
    Tasks.Delete(Tasks.Count - 1);
  end;
  Tasks.Free;
  FLock.Free;
  inherited Destroy;
end;

function TTransferQueue.EnqueueFile(AUpload: Boolean; const ASite: TSiteProfile;
  const ALocalPath, ARemotePath, ADisplayName: string; AInitialSize: Int64): TTransferTask;
var
  Task: TTransferTask;
begin
  Task := TTransferTask.Create;
  Task.Site := ASite.Clone;
  if AUpload then
  begin
    Task.Kind := tkUploadFile;
    Task.LocalPath := ALocalPath;
    Task.RemotePath := ARemotePath;
  end
  else
  begin
    Task.Kind := tkDownloadFile;
    Task.RemotePath := ARemotePath;
    Task.LocalPath := ALocalPath;
  end;
  Task.DisplayName := ADisplayName;
  Task.BytesTotal := AInitialSize;
  Task.FilesTotal := 1;
  Lock;
  try
    Tasks.Add(Task);
  finally
    Unlock;
  end;
  Result := Task;
end;

function TTransferQueue.EnqueueFolder(AUpload: Boolean; const ASite: TSiteProfile;
  const ALocalPath, ARemotePath, ADisplayName: string): TTransferTask;
var
  Task: TTransferTask;
begin
  Task := TTransferTask.Create;
  Task.Site := ASite.Clone;
  if AUpload then
  begin
    Task.Kind := tkUploadFolder;
    Task.LocalPath := ALocalPath;
    Task.RemotePath := ARemotePath;
  end
  else
  begin
    Task.Kind := tkDownloadFolder;
    Task.RemotePath := ARemotePath;
    Task.LocalPath := ALocalPath;
  end;
  Task.DisplayName := ADisplayName;
  Task.BytesTotal := 0;
  Task.FilesTotal := 0;
  Lock;
  try
    Tasks.Add(Task);
  finally
    Unlock;
  end;
  Result := Task;
end;

procedure TTransferQueue.Lock;
begin
  FLock.Enter;
end;

procedure TTransferQueue.Unlock;
begin
  FLock.Leave;
end;

function TTransferQueue.ActiveCount: Integer;
var
  I: Integer;
begin
  Result := 0;
  Lock;
  try
    for I := 0 to Tasks.Count - 1 do
      if TTransferTask(Tasks[I]).Status = tsRunning then
        Inc(Result);
  finally
    Unlock;
  end;
end;

function TTransferQueue.Busy: Boolean;
var
  I: Integer;
begin
  Result := False;
  Lock;
  try
    for I := 0 to Tasks.Count - 1 do
      if TTransferTask(Tasks[I]).Status in [tsQueued, tsRunning] then
      begin
        Result := True;
        Break;
      end;
  finally
    Unlock;
  end;
end;

function TTransferQueue.Idle: Boolean;
begin
  Result := not Busy;
end;

function TTransferQueue.RunningCount: Integer;
begin
  Result := ActiveCount;
end;

function TTransferQueue.TaskCount: Integer;
begin
  Lock;
  try
    Result := Tasks.Count;
  finally
    Unlock;
  end;
end;

function TTransferQueue.FirstRunning: TTransferTask;
var
  I: Integer;
begin
  Result := nil;
  Lock;
  try
    for I := 0 to Tasks.Count - 1 do
      if TTransferTask(Tasks[I]).Status = tsRunning then
      begin
        Result := TTransferTask(Tasks[I]);
        Break;
      end;
  finally
    Unlock;
  end;
end;

procedure TTransferQueue.CancelRunning;
var
  I: Integer;
begin
  Lock;
  try
    for I := 0 to Tasks.Count - 1 do
      if TTransferTask(Tasks[I]).Status = tsRunning then
        TTransferTask(Tasks[I]).CancelRequested := True;
  finally
    Unlock;
  end;
end;

function TTransferQueue.RetryFailed: Integer;
var
  I: Integer;
  Task: TTransferTask;
begin
  Result := 0;
  Lock;
  try
    for I := 0 to Tasks.Count - 1 do
    begin
      Task := TTransferTask(Tasks[I]);
      if Task.Status in [tsFailed, tsCancelled] then
      begin
        Task.Status := tsQueued;
        Task.Error := '';
        Task.BytesDone := 0;
        Task.FilesDone := 0;
        Task.CurrentName := '';
        Task.CancelRequested := False;
        Task.StartedAt := 0;
        Task.FinishedAt := 0;
        if Task.Kind in [tkUploadFolder, tkDownloadFolder] then
        begin
          Task.FilesTotal := 0;
          Task.BytesTotal := 0;
        end;
        Inc(Result);
      end;
    end;
  finally
    Unlock;
  end;
end;

function TTransferQueue.ClearFinished: Integer;
var
  I: Integer;
  Task: TTransferTask;
begin
  Result := 0;
  Lock;
  try
    I := Tasks.Count - 1;
    while I >= 0 do
    begin
      Task := TTransferTask(Tasks[I]);
      if Task.IsFinished then
      begin
        Tasks.Delete(I);
        Task.Free;
        Inc(Result);
      end;
      Dec(I);
    end;
  finally
    Unlock;
  end;
end;

end.
