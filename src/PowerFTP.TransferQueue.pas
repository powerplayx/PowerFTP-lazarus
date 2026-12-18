unit PowerFTP.TransferQueue;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, SyncObjs, PowerFTP.Types, PowerFTP.FTPClient;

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
    procedure UpdateTotals(AFiles: Integer; ABytes: Int64);
    function UploadFile: Boolean;
    function DownloadFile: Boolean;
    function UploadFolder: Boolean;
    function EnumerateRemoteFolder(Client: TFTPClient; const RemoteDir, LocalDir: string;
      Items: TList; out Error: string): Boolean;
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
    FWake: TEvent;
    FPool: TList;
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
    procedure WakeManager;
    function AcquireClient(const ASite: TSiteProfile; out FromPool: Boolean): TFTPClient;
    procedure ReleaseClient(AClient: TFTPClient; Reusable: Boolean);
  end;

implementation

uses
  Math, PowerFTP.FileOps;

const
  MaxConcurrentTransfers = 2;
  FolderTransferStreams = 2;
  ClientPoolIdleMs = 15000;
  MaxPooledClients = 16;

type
  TPooledClient = class
  public
    Client: TFTPClient;
    Key: string;
    LastUsed: QWord;
  end;

  TFolderFileItem = class
  public
    LocalPath: string;
    RemotePath: string;
    DisplayName: string;
    Size: Int64;
  end;

  TFolderTransferContext = class
  public
    Queue: TTransferQueue;
    Task: TTransferTask;
    Items: TList;
    NextIndex: Integer;
    Upload: Boolean;
    Stopped: Boolean;
    Error: string;
    constructor Create;
    destructor Destroy; override;
  end;

  TFolderTransferThread = class(TThread)
  private
    FContext: TFolderTransferContext;
    FQueue: TTransferQueue;
    FTask: TTransferTask;
    FClient: TFTPClient;
    function IsCancelled: Boolean;
    procedure AddBytes(Delta: Int64);
    function NextItem(out Item: TFolderFileItem): Boolean;
    procedure SetError(const Value: string);
  protected
    procedure Execute; override;
  public
    constructor Create(AContext: TFolderTransferContext);
  end;

function ClientPoolKey(const ASite: TSiteProfile): string;
begin
  Result := LowerCase(Trim(ASite.Host)) + #1 +
    IntToStr(ASite.Port) + #1 +
    IntToStr(Ord(ASite.UseTLS)) + #1 +
    ASite.Username + #1 + ASite.Password + #1 +
    IntToStr(Ord(ASite.PassiveMode)) + #1 +
    IntToStr(Ord(ASite.TrustInvalidCertificate)) + #1 +
    RemoteNormalizeDirectory(ASite.RemotePath);
end;

constructor TFolderTransferContext.Create;
begin
  inherited Create;
  Items := TList.Create;
  NextIndex := 0;
  Upload := True;
  Stopped := False;
  Error := '';
end;

destructor TFolderTransferContext.Destroy;
begin
  Items.Free;
  inherited Destroy;
end;

constructor TFolderTransferThread.Create(AContext: TFolderTransferContext);
begin
  inherited Create(True);
  FContext := AContext;
  FQueue := AContext.Queue;
  FTask := AContext.Task;
  FClient := nil;
  FreeOnTerminate := False;
end;

function TFolderTransferThread.IsCancelled: Boolean;
begin
  FQueue.Lock;
  try
    Result := FContext.Stopped or FTask.CancelRequested or FQueue.Shutdown;
  finally
    FQueue.Unlock;
  end;
end;

procedure TFolderTransferThread.AddBytes(Delta: Int64);
begin
  FQueue.Lock;
  try
    Inc(FTask.BytesDone, Delta);
  finally
    FQueue.Unlock;
  end;
end;

function TFolderTransferThread.NextItem(out Item: TFolderFileItem): Boolean;
begin
  Item := nil;
  FQueue.Lock;
  try
    Result := (not FContext.Stopped) and (not FTask.CancelRequested) and
      (not FQueue.Shutdown) and (FContext.NextIndex < FContext.Items.Count);
    if Result then
    begin
      Item := TFolderFileItem(FContext.Items[FContext.NextIndex]);
      Inc(FContext.NextIndex);
      FTask.CurrentName := Item.DisplayName;
    end;
  finally
    FQueue.Unlock;
  end;
end;

procedure TFolderTransferThread.SetError(const Value: string);
begin
  FQueue.Lock;
  try
    if FContext.Error = '' then
      FContext.Error := Value;
    FContext.Stopped := True;
  finally
    FQueue.Unlock;
  end;
end;

procedure TFolderTransferThread.Execute;
var
  Item: TFolderFileItem;
  Err: string;
  Ok, FromPool: Boolean;
begin
  try
    try
      FClient := FQueue.AcquireClient(FTask.Site, FromPool);
      if not FClient.Connect then
      begin
        if not IsCancelled then
          SetError(FClient.LastError);
      end
      else
      begin
        while NextItem(Item) do
        begin
          Err := '';
          if FContext.Upload then
            Ok := FClient.UploadFile(Item.LocalPath, Item.RemotePath, @AddBytes, @IsCancelled, Err)
          else
            Ok := FClient.DownloadFile(Item.RemotePath, Item.LocalPath, @AddBytes, @IsCancelled, Err);
          if not Ok then
          begin
            if not IsCancelled then
              SetError(Err);
            Break;
          end;
          FQueue.Lock;
          try
            Inc(FTask.FilesDone);
          finally
            FQueue.Unlock;
          end;
        end;
      end;
    except
      on E: Exception do
        if not IsCancelled then
          SetError(E.Message);
    end;
  finally
    if FClient <> nil then
      FQueue.ReleaseClient(FClient, FClient.Connected and not IsCancelled);
  end;
end;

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
  StartList, Workers: TList;
  I, Active: Integer;
  Task: TTransferTask;
  Worker: TTransferWorker;
begin
  StartList := TList.Create;
  Workers := TList.Create;
  try
    while not FQueue.Shutdown do
    begin
      I := Workers.Count - 1;
      while I >= 0 do
      begin
        Worker := TTransferWorker(Workers[I]);
        if Worker.Finished then
        begin
          Worker.WaitFor;
          Worker.Free;
          Workers.Delete(I);
        end;
        Dec(I);
      end;
      StartList.Clear;
      FQueue.Lock;
      try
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
      finally
        FQueue.Unlock;
      end;
      for I := 0 to StartList.Count - 1 do
      begin
        Worker := TTransferWorker.Create(FQueue, TTransferTask(StartList[I]));
        Workers.Add(Worker);
        Worker.Start;
      end;
      FQueue.FWake.WaitFor(100);
    end;
    // Join every worker before the queue frees its tasks and event.
    for I := 0 to Workers.Count - 1 do
    begin
      TTransferWorker(Workers[I]).WaitFor;
      TTransferWorker(Workers[I]).Free;
    end;
    Workers.Clear;
  finally
    StartList.Free;
    Workers.Free;
  end;
end;

constructor TTransferWorker.Create(AQueue: TTransferQueue; ATask: TTransferTask);
begin
  inherited Create(True);
  FQueue := AQueue;
  FTask := ATask;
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
  FromPool: Boolean;
  Attempt: Integer;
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
  Err := '';
  for Attempt := 1 to 2 do
  begin
    Client := FQueue.AcquireClient(FTask.Site, FromPool);
    try
      if not Client.Connect then
        Result := False
      else
        Result := Client.UploadFile(FTask.LocalPath, FTask.RemotePath, @Bytes, @Cancelled, Err);
      if not Result then
        Err := Client.LastError;
    finally
      FQueue.ReleaseClient(Client, Result and Client.Connected);
    end;
    if Result then
      Exit;
    if Cancelled or (not FromPool) then
      Break;
    FQueue.Lock;
    try
      FTask.BytesDone := 0;
    finally
      FQueue.Unlock;
    end;
  end;
  FQueue.Lock;
  try
    FTask.Error := Err;
  finally
    FQueue.Unlock;
  end;
end;

function TTransferWorker.DownloadFile: Boolean;
var
  Client: TFTPClient;
  Err: string;
  Parent, TempErr: string;
  FromPool: Boolean;
  Attempt: Integer;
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
  Err := '';
  for Attempt := 1 to 2 do
  begin
    Client := FQueue.AcquireClient(FTask.Site, FromPool);
    try
      if not Client.Connect then
        Result := False
      else
        Result := Client.DownloadFile(FTask.RemotePath, FTask.LocalPath, @Bytes, @Cancelled, Err);
      if not Result then
        Err := Client.LastError;
    finally
      FQueue.ReleaseClient(Client, Result and Client.Connected);
    end;
    if Result then
      Exit;
    if Cancelled or (not FromPool) then
      Break;
    FQueue.Lock;
    try
      FTask.BytesDone := 0;
    finally
      FQueue.Unlock;
    end;
  end;
  FQueue.Lock;
  try
    FTask.Error := Err;
  finally
    FQueue.Unlock;
  end;
end;

procedure RunFolderTransferThreads(Context: TFolderTransferContext); forward;

function TTransferWorker.UploadFolder: Boolean;
var
  Client: TFTPClient;
  Tree: TLocalPathList;
  Items: TList;
  Context: TFolderTransferContext;
  Err, TmpErr: string;
  I: Integer;
  Item: TFolderFileItem;
  FromPool, ReuseClient: Boolean;
begin
  Result := False;
  Tree := TLocalPathList.Create;
  Items := TList.Create;
  try
    Client := FQueue.AcquireClient(FTask.Site, FromPool);
    ReuseClient := False;
    try
      if not Client.Connect then
        Err := Client.LastError
      else
      begin
        Err := '';
        ScanLocalTree(FTask.LocalPath, Tree, Err);
        if Err = '' then
        begin
          // The top folder itself; failure can simply mean it already exists.
          Client.MakeDirectory(FTask.RemotePath, TmpErr);
          for I := 0 to Tree.Dirs.Count - 1 do
          begin
            if Cancelled then
              Break;
            Client.MakeDirectory(RemoteJoinRelative(FTask.RemotePath, Tree.Dirs[I]), TmpErr);
          end;
        end;
      end;
      ReuseClient := (Err = '') and Client.Connected and not Cancelled;
    finally
      FQueue.ReleaseClient(Client, ReuseClient);
    end;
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
    if Cancelled then
      Exit;
    UpdateTotals(Tree.Files.Count, LocalTotalBytes(Tree, FTask.LocalPath));
    FQueue.Lock;
    try
      FTask.BytesDone := 0;
      FTask.FilesDone := 0;
    finally
      FQueue.Unlock;
    end;
    if Tree.Files.Count = 0 then
    begin
      Result := not Cancelled;
      Exit;
    end;
    for I := 0 to Tree.Files.Count - 1 do
    begin
      Item := TFolderFileItem.Create;
      Item.LocalPath := LocalJoin(FTask.LocalPath, Tree.Files[I]);
      Item.RemotePath := RemoteJoinRelative(FTask.RemotePath, Tree.Files[I]);
      Item.DisplayName := Tree.Files[I];
      Items.Add(Item);
    end;
    Context := TFolderTransferContext.Create;
    try
      Context.Queue := FQueue;
      Context.Task := FTask;
      Context.Upload := True;
      Context.Items.Free;
      Context.Items := Items;
      Items := nil;
      RunFolderTransferThreads(Context);
      if (Context.Error <> '') and not Cancelled then
      begin
        FQueue.Lock;
        try
          FTask.Error := Context.Error;
        finally
          FQueue.Unlock;
        end;
        Exit;
      end;
    finally
      Context.Free;
    end;
    Result := not Cancelled;
  finally
    Items.Free;
    Tree.Free;
  end;
end;

procedure RunFolderTransferThreads(Context: TFolderTransferContext);
var
  Threads: TList;
  I, Count: Integer;
  Thread: TFolderTransferThread;
begin
  Threads := TList.Create;
  try
    Count := Min(FolderTransferStreams, Context.Items.Count);
    for I := 1 to Count do
    begin
      Thread := TFolderTransferThread.Create(Context);
      Threads.Add(Thread);
      Thread.Start;
    end;
    for I := 0 to Threads.Count - 1 do
      TFolderTransferThread(Threads[I]).WaitFor;
  finally
    for I := 0 to Threads.Count - 1 do
      TFolderTransferThread(Threads[I]).Free;
    Threads.Free;
  end;
end;

function TTransferWorker.EnumerateRemoteFolder(Client: TFTPClient;
  const RemoteDir, LocalDir: string; Items: TList; out Error: string): Boolean;
var
  Entries: TList;
  I: Integer;
  E: TFileEntry;
  ChildRemote, ChildLocal, ChildName, Err: string;
  Item: TFolderFileItem;
begin
  Error := '';
  Result := False;
  Entries := TList.Create;
  try
    if not Client.ListDirectory(RemoteDir, Entries, Err) then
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
        if not EnumerateRemoteFolder(Client, RemoteNormalizeDirectory(ChildRemote),
          ChildLocal, Items, Err) then
        begin
          Error := Err;
          Exit;
        end;
      end
      else
      begin
        Item := TFolderFileItem.Create;
        Item.LocalPath := ChildLocal;
        Item.RemotePath := ChildRemote;
        Item.DisplayName := E.Name;
        Item.Size := E.Size;
        Items.Add(Item);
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
  Items: TList;
  Context: TFolderTransferContext;
  Err: string;
  I: Integer;
  TotalBytes: Int64;
  FromPool, ReuseClient: Boolean;
begin
  Result := False;
  Items := TList.Create;
  try
    Client := FQueue.AcquireClient(FTask.Site, FromPool);
    ReuseClient := False;
    try
      if not Client.Connect then
        Err := Client.LastError
      else
      begin
        Err := '';
        if not EnsureLocalDirectory(FTask.LocalPath, Err) then
        begin
          // Err already contains the failure.
        end
        else if not EnumerateRemoteFolder(Client, RemoteNormalizeDirectory(FTask.RemotePath),
          FTask.LocalPath, Items, Err) then
        begin
          // Err was set by the enumeration.
        end;
      end;
      ReuseClient := (Err = '') and Client.Connected and not Cancelled;
    finally
      FQueue.ReleaseClient(Client, ReuseClient);
    end;
    if (Err <> '') and not Cancelled then
    begin
      FQueue.Lock;
      try
        FTask.Error := Err;
      finally
        FQueue.Unlock;
      end;
      Exit;
    end;
    if Cancelled then
      Exit;
    TotalBytes := 0;
    for I := 0 to Items.Count - 1 do
      Inc(TotalBytes, TFolderFileItem(Items[I]).Size);
    UpdateTotals(Items.Count, TotalBytes);
    FQueue.Lock;
    try
      FTask.BytesDone := 0;
      FTask.FilesDone := 0;
    finally
      FQueue.Unlock;
    end;
    if Items.Count = 0 then
    begin
      Result := not Cancelled;
      Exit;
    end;
    Context := TFolderTransferContext.Create;
    try
      Context.Queue := FQueue;
      Context.Task := FTask;
      Context.Upload := False;
      Context.Items.Free;
      Context.Items := Items;
      Items := nil;
      RunFolderTransferThreads(Context);
      if (Context.Error <> '') and not Cancelled then
      begin
        FQueue.Lock;
        try
          FTask.Error := Context.Error;
        finally
          FQueue.Unlock;
        end;
        Exit;
      end;
    finally
      Context.Free;
    end;
    Result := not Cancelled;
  finally
    Items.Free;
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
      // Make the final count visible before the task leaves the running state.
      if FTask.FilesTotal < FTask.FilesDone then
        FTask.FilesTotal := FTask.FilesDone;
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
  FQueue.WakeManager;
end;

constructor TTransferQueue.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FWake := TEvent.Create(nil, False, False, '');
  FPool := TList.Create;
  Tasks := TList.Create;
  Shutdown := False;
  CompletedSerial := 0;
  Manager := TTransferManagerThread.Create(Self);
  Manager.Start;
end;

destructor TTransferQueue.Destroy;
var
  I: Integer;
  Entry: TPooledClient;
begin
  Lock;
  try
    Shutdown := True;
    for I := 0 to Tasks.Count - 1 do
      TTransferTask(Tasks[I]).CancelRequested := True;
  finally
    Unlock;
  end;
  WakeManager;
  if Manager <> nil then
  begin
    Manager.WaitFor;
    FreeAndNil(Manager);
  end;
  FWake.Free;
  FWake := nil;
  while FPool.Count > 0 do
  begin
    Entry := TPooledClient(FPool[FPool.Count - 1]);
    FPool.Delete(FPool.Count - 1);
    Entry.Client.Abort;
    Entry.Client.Free;
    Entry.Free;
  end;
  FPool.Free;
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
  WakeManager;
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
  WakeManager;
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

procedure TTransferQueue.WakeManager;
begin
  if FWake <> nil then
    FWake.SetEvent;
end;

function TTransferQueue.AcquireClient(const ASite: TSiteProfile;
  out FromPool: Boolean): TFTPClient;
var
  I: Integer;
  Entry: TPooledClient;
  Key: string;
  NowTick: QWord;
begin
  FromPool := False;
  Result := nil;
  Key := ClientPoolKey(ASite);
  NowTick := GetTickCount64;
  Lock;
  try
    for I := FPool.Count - 1 downto 0 do
    begin
      Entry := TPooledClient(FPool[I]);
      if Entry.Key <> Key then
        Continue;
      FPool.Delete(I);
      if Entry.Client.Connected and (NowTick - Entry.LastUsed <= ClientPoolIdleMs) then
      begin
        Result := Entry.Client;
        Entry.Client := nil;
        Entry.Free;
        FromPool := True;
        Exit;
      end;
      Entry.Client.Abort;
      Entry.Client.Free;
      Entry.Free;
    end;
  finally
    Unlock;
  end;
  Result := TFTPClient.Create(ASite);
end;

procedure TTransferQueue.ReleaseClient(AClient: TFTPClient; Reusable: Boolean);
var
  Entry: TPooledClient;
begin
  if AClient = nil then
    Exit;
  if Reusable and AClient.Connected then
  begin
    Entry := TPooledClient.Create;
    Entry.Client := AClient;
    Entry.Key := ClientPoolKey(AClient.Site);
    Entry.LastUsed := GetTickCount64;
    Lock;
    try
      if FPool.Count < MaxPooledClients then
        FPool.Add(Entry)
      else
      begin
        Entry.Client.Abort;
        Entry.Client.Free;
        Entry.Free;
      end;
    finally
      Unlock;
    end;
  end
  else
  begin
    AClient.Abort;
    AClient.Free;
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
  WakeManager;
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
