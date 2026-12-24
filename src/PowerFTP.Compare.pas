unit PowerFTP.Compare;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, SyncObjs, PowerFTP.Types, PowerFTP.FTPClient;

type
  TCompareStatus = (cmpSame, cmpLocalOnly, cmpRemoteOnly, cmpLocalNewer,
    cmpRemoteNewer, cmpTypeMismatch);
  TCompareSyncDirection = (csdNone, csdUpload, csdDownload);
  TComparePlanKind = (cplUploadFile, cplDownloadFile, cplCreateRemoteDir,
    cplCreateLocalDir, cplDeleteRemote, cplDeleteLocal);

  TCompareEntry = class(TObject)
  public
    RelativePath: string;
    Status: TCompareStatus;
    LocalExists: Boolean;
    RemoteExists: Boolean;
    LocalIsDirectory: Boolean;
    RemoteIsDirectory: Boolean;
    LocalSize: Int64;
    RemoteSize: Int64;
    LocalModified: TDateTime;
    RemoteModified: TDateTime;
    function StatusText: string;
  end;

  TCompareResult = class(TObject)
  public
    LocalRoot: string;
    RemoteRoot: string;
    Entries: TList;
    TotalCompared: Integer;
    SameCount: Integer;
    constructor Create;
    destructor Destroy; override;
    function DifferenceCount: Integer;
    function CountStatus(AStatus: TCompareStatus): Integer;
  end;

  TComparePlanItem = class(TObject)
  public
    Kind: TComparePlanKind;
    RelativePath: string;
    LocalPath: string;
    RemotePath: string;
    IsDirectory: Boolean;
    Size: Int64;
  end;

  TComparePlan = class(TObject)
  public
    Items: TList;
    Direction: TCompareSyncDirection;
    DeleteExtras: Boolean;
    ConflictCount: Integer;
    constructor Create;
    destructor Destroy; override;
    function CountKind(AKind: TComparePlanKind): Integer;
    function ActionCount: Integer;
    function DeletionCount: Integer;
  end;

  TCompareScanner = class(TObject)
  private
    FLocalRoot: string;
    FRemoteRoot: string;
    FSite: TSiteProfile;
    FLocalItems: TStringList;
    FRemoteItems: TStringList;
    FLock: TCriticalSection;
    FProcessed: Integer;
    FCancelRequested: Boolean;
    FError: string;
    procedure SetError(const Value: string);
    function IsCancelled: Boolean;
    procedure Tick;
    function ScanLocalDirectory(const FullDir, RelativeDir: string;
      Depth: Integer): Boolean;
    function ScanRemoteDirectory(Client: TFTPClient; const RemoteDir,
      RelativeDir: string; Depth: Integer): Boolean;
  public
    constructor Create(const ALocalRoot, ARemoteRoot: string;
      ASite: TSiteProfile);
    destructor Destroy; override;
    procedure RequestCancel;
    function GetProgress: Integer;
    function Scan(out AResult: TCompareResult; out Error: string): Boolean;
  end;

  TCompareWorker = class(TThread)
  private
    FScanner: TCompareScanner;
    FResult: TCompareResult;
    FError: string;
  protected
    procedure Execute; override;
  public
    constructor Create(const ALocalRoot, ARemoteRoot: string;
      ASite: TSiteProfile);
    destructor Destroy; override;
    procedure RequestCancel;
    function GetProgress: Integer;
    function TakeResult: TCompareResult;
    property ErrorText: string read FError;
  end;

function IsCompareTempName(const Name: string): Boolean;
function BuildComparePlan(AResult: TCompareResult;
  ADirection: TCompareSyncDirection; ADeleteExtras: Boolean): TComparePlan;

implementation

uses
  PowerFTP.FileOps;

type
  TCompareSnapshot = class(TObject)
  public
    RelativePath: string;
    IsDirectory: Boolean;
    Size: Int64;
    Modified: TDateTime;
  end;

const
  MaxCompareDepth = 64;
  TimeTolerance = 2.0 / 86400.0;
  CompareCancelledText = 'The folder comparison was cancelled.';

function IsCompareTempName(const Name: string): Boolean;
var
  L: Integer;
begin
  L := Length(Name);
  Result := (L >= 6) and SameText(Copy(Name, L - 5, 6), '.pftmp');
  if Result then
    Exit;
  Result := (L >= 8) and (Name[1] = '.') and (Pos('.powerftp-', Name) > 0) and
    SameText(Copy(Name, L - 4, 5), '.part');
end;

function TCompareEntry.StatusText: string;
begin
  case Status of
    cmpSame: Result := 'Same';
    cmpLocalOnly: Result := 'Local only';
    cmpRemoteOnly: Result := 'Remote only';
    cmpLocalNewer: Result := 'Local newer';
    cmpRemoteNewer: Result := 'Remote newer';
    cmpTypeMismatch: Result := 'Type conflict';
  else
    Result := '';
  end;
end;

constructor TCompareResult.Create;
begin
  inherited Create;
  Entries := TList.Create;
end;

destructor TCompareResult.Destroy;
var
  I: Integer;
begin
  for I := 0 to Entries.Count - 1 do
    TObject(Entries[I]).Free;
  Entries.Free;
  inherited Destroy;
end;

function TCompareResult.DifferenceCount: Integer;
begin
  Result := Entries.Count;
end;

function TCompareResult.CountStatus(AStatus: TCompareStatus): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to Entries.Count - 1 do
    if TCompareEntry(Entries[I]).Status = AStatus then
      Inc(Result);
end;

constructor TComparePlan.Create;
begin
  inherited Create;
  Items := TList.Create;
  Direction := csdNone;
  DeleteExtras := False;
  ConflictCount := 0;
end;

destructor TComparePlan.Destroy;
var
  I: Integer;
begin
  for I := 0 to Items.Count - 1 do
    TObject(Items[I]).Free;
  Items.Free;
  inherited Destroy;
end;

function TComparePlan.CountKind(AKind: TComparePlanKind): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to Items.Count - 1 do
    if TComparePlanItem(Items[I]).Kind = AKind then
      Inc(Result);
end;

function TComparePlan.ActionCount: Integer;
begin
  Result := CountKind(cplUploadFile) + CountKind(cplDownloadFile) +
    CountKind(cplCreateRemoteDir) + CountKind(cplCreateLocalDir);
end;

function TComparePlan.DeletionCount: Integer;
begin
  Result := CountKind(cplDeleteRemote) + CountKind(cplDeleteLocal);
end;

procedure TCompareScanner.SetError(const Value: string);
begin
  FLock.Enter;
  try
    if FError = '' then
      FError := Value;
  finally
    FLock.Leave;
  end;
end;

function TCompareScanner.IsCancelled: Boolean;
begin
  FLock.Enter;
  try
    Result := FCancelRequested;
  finally
    FLock.Leave;
  end;
end;

procedure TCompareScanner.Tick;
begin
  FLock.Enter;
  try
    Inc(FProcessed);
  finally
    FLock.Leave;
  end;
end;

constructor TCompareScanner.Create(const ALocalRoot, ARemoteRoot: string;
  ASite: TSiteProfile);
begin
  inherited Create;
  FLocalRoot := ExcludeTrailingPathDelimiter(ExpandFileName(ALocalRoot));
  FRemoteRoot := RemoteNormalizeDirectory(ARemoteRoot);
  if ASite <> nil then
    FSite := ASite.Clone
  else
    FSite := nil;
  FLocalItems := TStringList.Create;
  FLocalItems.CaseSensitive := True;
  FLocalItems.Duplicates := dupIgnore;
  FLocalItems.Sorted := True;
  FRemoteItems := TStringList.Create;
  FRemoteItems.CaseSensitive := True;
  FRemoteItems.Duplicates := dupIgnore;
  FRemoteItems.Sorted := True;
  FLock := TCriticalSection.Create;
  FProcessed := 0;
  FCancelRequested := False;
  FError := '';
end;

destructor TCompareScanner.Destroy;
var
  I: Integer;
begin
  for I := 0 to FLocalItems.Count - 1 do
    FLocalItems.Objects[I].Free;
  FLocalItems.Free;
  for I := 0 to FRemoteItems.Count - 1 do
    FRemoteItems.Objects[I].Free;
  FRemoteItems.Free;
  FLock.Free;
  FSite.Free;
  inherited Destroy;
end;

procedure TCompareScanner.RequestCancel;
begin
  FLock.Enter;
  try
    FCancelRequested := True;
  finally
    FLock.Leave;
  end;
end;

function TCompareScanner.GetProgress: Integer;
begin
  FLock.Enter;
  try
    Result := FProcessed;
  finally
    FLock.Leave;
  end;
end;

function TCompareScanner.ScanLocalDirectory(const FullDir, RelativeDir: string;
  Depth: Integer): Boolean;
var
  Entries: TList;
  I: Integer;
  E: TFileEntry;
  Full, Rel: string;
  Snap: TCompareSnapshot;
begin
  Result := False;
  if Depth > MaxCompareDepth then
  begin
    SetError('The local folder tree is too deep to compare.');
    Exit;
  end;
  if IsCancelled then
  begin
    SetError(CompareCancelledText);
    Exit;
  end;
  Entries := TList.Create;
  try
    if not ListLocalDirectory(FullDir, True, Entries, Rel) then
    begin
      SetError(Rel);
      Exit;
    end;
    for I := 0 to Entries.Count - 1 do
    begin
      if IsCancelled then
      begin
        SetError(CompareCancelledText);
        Exit;
      end;
      E := TFileEntry(Entries[I]);
      if (E.Name = '.') or (E.Name = '..') or IsCompareTempName(E.Name) then
        Continue;
      Full := IncludeTrailingPathDelimiter(FullDir) + E.Name;
      if IsSymlink(Full) then
        Continue;
      Rel := E.Name;
      if RelativeDir <> '' then
        Rel := RelativeDir + '/' + Rel;
      Snap := TCompareSnapshot.Create;
      Snap.RelativePath := Rel;
      Snap.IsDirectory := E.IsDirectory;
      Snap.Size := E.Size;
      Snap.Modified := E.Modified;
      if FLocalItems.IndexOf(Rel) < 0 then
        FLocalItems.AddObject(Rel, Snap)
      else
        Snap.Free;
      Tick;
      if E.IsDirectory then
        if not ScanLocalDirectory(Full, Rel, Depth + 1) then
          Exit;
    end;
    Result := True;
  finally
    for I := 0 to Entries.Count - 1 do
      TObject(Entries[I]).Free;
    Entries.Free;
  end;
end;

function TCompareScanner.ScanRemoteDirectory(Client: TFTPClient;
  const RemoteDir, RelativeDir: string; Depth: Integer): Boolean;
var
  Entries: TList;
  I: Integer;
  E: TFileEntry;
  Rel, ChildRemote, Err: string;
  Snap: TCompareSnapshot;
begin
  Result := False;
  if Depth > MaxCompareDepth then
  begin
    SetError('The remote folder tree is too deep to compare.');
    Exit;
  end;
  if IsCancelled then
  begin
    SetError(CompareCancelledText);
    Exit;
  end;
  Entries := TList.Create;
  try
    if not Client.ListDirectory(RemoteDir, Entries, Err) then
    begin
      SetError(Err);
      Exit;
    end;
    for I := 0 to Entries.Count - 1 do
    begin
      if IsCancelled then
      begin
        SetError(CompareCancelledText);
        Exit;
      end;
      E := TFileEntry(Entries[I]);
      if (E.Name = '.') or (E.Name = '..') or IsCompareTempName(E.Name) then
        Continue;
      Rel := E.Name;
      if RelativeDir <> '' then
        Rel := RelativeDir + '/' + Rel;
      Snap := TCompareSnapshot.Create;
      Snap.RelativePath := Rel;
      Snap.IsDirectory := E.IsDirectory;
      Snap.Size := E.Size;
      Snap.Modified := E.Modified;
      if FRemoteItems.IndexOf(Rel) < 0 then
        FRemoteItems.AddObject(Rel, Snap)
      else
        Snap.Free;
      Tick;
      if E.IsDirectory then
      begin
        ChildRemote := RemoteNormalizeDirectory(CombineRemotePath(RemoteDir, E.Name));
        if not ScanRemoteDirectory(Client, ChildRemote, Rel, Depth + 1) then
          Exit;
      end;
    end;
    Result := True;
  finally
    for I := 0 to Entries.Count - 1 do
      TObject(Entries[I]).Free;
    Entries.Free;
  end;
end;

function TCompareScanner.Scan(out AResult: TCompareResult;
  out Error: string): Boolean;
var
  Client: TFTPClient;
  I, J, C: Integer;
  LS, RS: TCompareSnapshot;
  Entry: TCompareEntry;
  SameEnough: Boolean;
begin
  AResult := nil;
  Error := '';
  Result := False;
  if not DirectoryExists(FLocalRoot) then
  begin
    Error := 'The local folder does not exist: ' + FLocalRoot;
    Exit;
  end;
  if FSite = nil then
  begin
    Error := 'Not connected.';
    Exit;
  end;
  FError := '';
  if not ScanLocalDirectory(FLocalRoot, '', 0) then
  begin
    Error := FError;
    Exit;
  end;
  Client := TFTPClient.Create(FSite);
  try
    Client.TimeoutMs := 30000;
    if not Client.Connect then
    begin
      Error := Client.LastError;
      Exit;
    end;
    try
      if not ScanRemoteDirectory(Client, FRemoteRoot, '', 0) then
      begin
        Error := FError;
        Exit;
      end;
    finally
      Client.Disconnect;
    end;
  finally
    Client.Free;
  end;
  if IsCancelled then
  begin
    Error := CompareCancelledText;
    Exit;
  end;

  AResult := TCompareResult.Create;
  AResult.LocalRoot := FLocalRoot;
  AResult.RemoteRoot := FRemoteRoot;
  try
    I := 0;
    J := 0;
    while (I < FLocalItems.Count) or (J < FRemoteItems.Count) do
    begin
      Entry := nil;
      LS := nil;
      RS := nil;
      if I >= FLocalItems.Count then
      begin
        RS := TCompareSnapshot(FRemoteItems.Objects[J]);
        Inc(J);
      end
      else if J >= FRemoteItems.Count then
      begin
        LS := TCompareSnapshot(FLocalItems.Objects[I]);
        Inc(I);
      end
      else
      begin
        C := AnsiCompareStr(FLocalItems[I], FRemoteItems[J]);
        if C < 0 then
        begin
          LS := TCompareSnapshot(FLocalItems.Objects[I]);
          Inc(I);
        end
        else if C > 0 then
        begin
          RS := TCompareSnapshot(FRemoteItems.Objects[J]);
          Inc(J);
        end
        else
        begin
          LS := TCompareSnapshot(FLocalItems.Objects[I]);
          RS := TCompareSnapshot(FRemoteItems.Objects[J]);
          Inc(I);
          Inc(J);
        end;
      end;
      Inc(AResult.TotalCompared);
      Entry := TCompareEntry.Create;
      if LS <> nil then
        Entry.RelativePath := LS.RelativePath
      else
        Entry.RelativePath := RS.RelativePath;
      Entry.LocalExists := LS <> nil;
      Entry.RemoteExists := RS <> nil;
      if LS <> nil then
      begin
        Entry.LocalIsDirectory := LS.IsDirectory;
        Entry.LocalSize := LS.Size;
        Entry.LocalModified := LS.Modified;
      end;
      if RS <> nil then
      begin
        Entry.RemoteIsDirectory := RS.IsDirectory;
        Entry.RemoteSize := RS.Size;
        Entry.RemoteModified := RS.Modified;
      end;
      if (LS <> nil) and (RS <> nil) then
      begin
        if LS.IsDirectory and RS.IsDirectory then
          Entry.Status := cmpSame
        else if LS.IsDirectory <> RS.IsDirectory then
          Entry.Status := cmpTypeMismatch
        else
        begin
          SameEnough := (LS.Size = RS.Size) and
            (Abs(LS.Modified - RS.Modified) <= TimeTolerance);
          if SameEnough then
            Entry.Status := cmpSame
          else if Abs(LS.Modified - RS.Modified) <= TimeTolerance then
          begin
            if LS.Size > RS.Size then
              Entry.Status := cmpLocalNewer
            else if LS.Size < RS.Size then
              Entry.Status := cmpRemoteNewer
            else
              Entry.Status := cmpSame;
          end
          else if LS.Modified > RS.Modified then
            Entry.Status := cmpLocalNewer
          else
            Entry.Status := cmpRemoteNewer;
        end;
      end
      else if LS <> nil then
        Entry.Status := cmpLocalOnly
      else
        Entry.Status := cmpRemoteOnly;
      if Entry.Status = cmpSame then
      begin
        Inc(AResult.SameCount);
        Entry.Free;
      end
      else
        AResult.Entries.Add(Entry);
    end;
    Result := True;
  except
    AResult.Free;
    AResult := nil;
    raise;
  end;
end;

constructor TCompareWorker.Create(const ALocalRoot, ARemoteRoot: string;
  ASite: TSiteProfile);
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FScanner := TCompareScanner.Create(ALocalRoot, ARemoteRoot, ASite);
  FResult := nil;
  FError := '';
end;

destructor TCompareWorker.Destroy;
begin
  FResult.Free;
  FScanner.Free;
  inherited Destroy;
end;

procedure TCompareWorker.Execute;
var
  Res: TCompareResult;
  Err: string;
begin
  try
    try
      if FScanner.Scan(Res, Err) then
        FResult := Res
      else
      begin
        if Err = '' then
          Err := 'The folder comparison failed.';
        FError := Err;
      end;
    except
      on E: Exception do
        FError := E.Message;
    end;
  finally
    // The form polls Finished and then takes the result.
  end;
end;

procedure TCompareWorker.RequestCancel;
begin
  FScanner.RequestCancel;
end;

function TCompareWorker.GetProgress: Integer;
begin
  Result := FScanner.GetProgress;
end;

function TCompareWorker.TakeResult: TCompareResult;
begin
  Result := FResult;
  FResult := nil;
end;

function JoinRemotePath(const Root, Relative: string): string;
begin
  Result := RemoteNormalizeFile(Root + '/' + Relative);
end;

function JoinLocalRaw(const Root, Relative: string): string;
begin
  Result := IncludeTrailingPathDelimiter(Root) +
    StringReplace(Relative, '/', PathDelim, [rfReplaceAll]);
end;

function JoinLocalSafe(const Root, Relative: string): string;
var
  Rest, Part, Safe: string;
  P: Integer;
begin
  Result := ExcludeTrailingPathDelimiter(Root);
  Rest := Relative;
  while Rest <> '' do
  begin
    P := Pos('/', Rest);
    if P > 0 then
    begin
      Part := Copy(Rest, 1, P - 1);
      Delete(Rest, 1, P);
    end
    else
    begin
      Part := Rest;
      Rest := '';
    end;
    Safe := SanitizeLocalFileName(Part);
    if Safe = '' then
      Safe := '_';
    Result := IncludeTrailingPathDelimiter(Result) + Safe;
  end;
end;

function BuildComparePlan(AResult: TCompareResult;
  ADirection: TCompareSyncDirection; ADeleteExtras: Boolean): TComparePlan;
var
  I: Integer;
  Entry: TCompareEntry;
  Plan: TComparePlan;
  function HasDeletedAncestor(const ARelative: string;
    AKind: TComparePlanKind): Boolean;
  var
    K: Integer;
    Prior: TComparePlanItem;
    Prefix: string;
  begin
    Result := False;
    for K := 0 to Plan.Items.Count - 1 do
    begin
      Prior := TComparePlanItem(Plan.Items[K]);
      if (Prior.Kind = AKind) and Prior.IsDirectory then
      begin
        Prefix := Prior.RelativePath + '/';
        if (Length(ARelative) >= Length(Prefix)) and
          (Copy(ARelative, 1, Length(Prefix)) = Prefix) then
          Exit(True);
      end;
    end;
  end;
  procedure AddItem(AKind: TComparePlanKind; AEntry: TCompareEntry);
  var
    NewItem: TComparePlanItem;
  begin
    NewItem := TComparePlanItem.Create;
    NewItem.Kind := AKind;
    NewItem.RelativePath := AEntry.RelativePath;
    NewItem.IsDirectory := AKind in [cplCreateRemoteDir, cplCreateLocalDir];
    case AKind of
      cplUploadFile:
        begin
          NewItem.LocalPath := JoinLocalRaw(AResult.LocalRoot, AEntry.RelativePath);
          NewItem.RemotePath := JoinRemotePath(AResult.RemoteRoot, AEntry.RelativePath);
          NewItem.Size := AEntry.LocalSize;
        end;
      cplDownloadFile:
        begin
          if AEntry.LocalExists then
            NewItem.LocalPath := JoinLocalRaw(AResult.LocalRoot, AEntry.RelativePath)
          else
            NewItem.LocalPath := JoinLocalSafe(AResult.LocalRoot, AEntry.RelativePath);
          NewItem.RemotePath := JoinRemotePath(AResult.RemoteRoot, AEntry.RelativePath);
          NewItem.Size := AEntry.RemoteSize;
        end;
      cplCreateRemoteDir:
        begin
          NewItem.LocalPath := JoinLocalRaw(AResult.LocalRoot, AEntry.RelativePath);
          NewItem.RemotePath := JoinRemotePath(AResult.RemoteRoot, AEntry.RelativePath);
          NewItem.IsDirectory := True;
        end;
      cplCreateLocalDir:
        begin
          NewItem.LocalPath := JoinLocalSafe(AResult.LocalRoot, AEntry.RelativePath);
          NewItem.RemotePath := JoinRemotePath(AResult.RemoteRoot, AEntry.RelativePath);
          NewItem.IsDirectory := True;
        end;
      cplDeleteRemote:
        begin
          NewItem.RemotePath := JoinRemotePath(AResult.RemoteRoot, AEntry.RelativePath);
          NewItem.IsDirectory := AEntry.RemoteIsDirectory;
        end;
      cplDeleteLocal:
        begin
          NewItem.LocalPath := JoinLocalRaw(AResult.LocalRoot, AEntry.RelativePath);
          NewItem.IsDirectory := AEntry.LocalIsDirectory;
        end;
    end;
    Plan.Items.Add(NewItem);
  end;
begin
  Plan := TComparePlan.Create;
  Plan.Direction := ADirection;
  Plan.DeleteExtras := ADeleteExtras;
  Result := Plan;
  if (AResult = nil) or (ADirection = csdNone) then
    Exit;
  for I := 0 to AResult.Entries.Count - 1 do
  begin
    Entry := TCompareEntry(AResult.Entries[I]);
    if Entry.Status = cmpTypeMismatch then
    begin
      Inc(Plan.ConflictCount);
      Continue;
    end;
    if ADirection = csdUpload then
    begin
      case Entry.Status of
        cmpLocalOnly:
          if Entry.LocalIsDirectory then
            AddItem(cplCreateRemoteDir, Entry)
          else
            AddItem(cplUploadFile, Entry);
        cmpRemoteOnly:
          if ADeleteExtras and not HasDeletedAncestor(Entry.RelativePath, cplDeleteRemote) then
            AddItem(cplDeleteRemote, Entry);
        cmpLocalNewer, cmpRemoteNewer:
          if (not Entry.LocalIsDirectory) and (not Entry.RemoteIsDirectory) then
            AddItem(cplUploadFile, Entry);
      end;
    end
    else if ADirection = csdDownload then
    begin
      case Entry.Status of
        cmpRemoteOnly:
          if Entry.RemoteIsDirectory then
            AddItem(cplCreateLocalDir, Entry)
          else
            AddItem(cplDownloadFile, Entry);
        cmpLocalOnly:
          if ADeleteExtras and not HasDeletedAncestor(Entry.RelativePath, cplDeleteLocal) then
            AddItem(cplDeleteLocal, Entry);
        cmpLocalNewer, cmpRemoteNewer:
          if (not Entry.LocalIsDirectory) and (not Entry.RemoteIsDirectory) then
            AddItem(cplDownloadFile, Entry);
      end;
    end;
  end;
end;

end.
