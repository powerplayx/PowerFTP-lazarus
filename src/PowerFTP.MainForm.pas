unit PowerFTP.MainForm;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  PowerFTP.Types, PowerFTP.Compare, PowerFTP.Storage, PowerFTP.TransferQueue, PowerFTP.FTPClient,
  PowerFTP.FilePane, PowerFTP.Theme, PowerFTP.Controls, PowerFTP.MenuPopup,
  PowerFTP.ServeForm, PowerFTP.Updates;

type
  TStatusTone = (stNormal, stSuccess, stBusy, stError);

  TPowerFTPMainForm = class(TForm)
  private
    FStorage: TStorage;
    FSettings: TAppSettings;
    FSites: TList;
    FQueue: TTransferQueue;
    FCurrentSiteId: string;
    FConnectedSite: TSiteProfile;
    FRemoteClient: TFTPClient;
    FConnected: Boolean;
    FLocalPath, FRemotePath: string;
    FBaseStatusText: string;
    FBaseStatusTone: TStatusTone;
    FNeedRemoteRefresh, FNeedLocalRefresh: Boolean;
    FLastQueueSerial: QWord;
    FLastQueueRefreshTick: QWord;
    FHeaderHeight, FFooterHeight: Integer;
    FCompactHeader, FBodyWide: Boolean;
    FClosing: Boolean;
    FOperationBusy: Boolean;
    FOperationStartedAt: TDateTime;
    FPropertiesThread: TThread;
    FPropertiesReturnText: string;
    FPropertiesReturnTone: TStatusTone;
    FDeleteThread: TThread;
    FPermissionThread: TThread;
    FDuplicateThread: TThread;
    FLocalTransferThread: TThread;
    FZipThread: TThread;
    FServerForm: TServerForm;
    FTimer: TTimer;
    FUpdateCheckThread: TThread;
    FAvailableUpdate: TReleaseInfo;
    FUpdatePromptHandled: Boolean;
    FStartupUpdateChecked: Boolean;
    FSiteMenu, FPanesMenu: TMenuPopup;
    FLogo: TLogo;
    FTitleLbl, FSubtitleLbl: TLabel;
    FSiteBtn, FConnectBtn, FSitesBtn, FExportBtn, FPanesBtn, FSettingsBtn: TFlatButton;
    FHiddenToggle: TToggleSwitch;
    FThemeSeg: TSegmentBar;
    FLocalPane, FRemotePane: TFilePane;
    FUploadBtn, FServeBtn, FDownloadBtn, FCompareBtn: TFlatButton;
    FRailHint: TLabel;
    FStatusLabel: TLabel;
    FProgress: TMiniProgress;
    FQueueBtn, FCancelBtn: TFlatButton;
    FWaitCard: TCard;
    FWaitTitle, FWaitMessage: TLabel;
    FWaitCancelBtn: TFlatButton;
    procedure BuildHeader;
    procedure BuildPanes;
    procedure BuildRail;
    procedure BuildFooter;
    procedure BuildMenus;
    procedure BuildWaitCard;
    procedure ApplyTheme;
    procedure LayoutAll;
    procedure LayoutWaitCard;
    procedure LayoutHeader;
    procedure LayoutBody;
    procedure LayoutFooter;
    procedure UpdateHeader;
    procedure UpdateActionState;
    procedure UpdateServerState;
    procedure UpdateDropHints;
    procedure SetPaneMode(const AMode: string; Persist: Boolean);
    procedure SetStatus(const AText: string; ATone: TStatusTone);
    procedure RefreshStatusLabel;
    procedure BeginOperation(const AMessage: string; ACanCancel: Boolean = False);
    procedure EndOperation;
    procedure SetWaitMessage(const AMessage: string);
    function OperationElapsedText: string;
    procedure UpdatePermissionProgress(AWorker: TThread);
    procedure UpdateDeleteProgress(AWorker: TThread);
    procedure UpdateDuplicateProgress(AWorker: TThread);
    procedure UpdateLocalTransferProgress(AWorker: TThread);
    procedure UpdateZipProgress(AWorker: TThread);
    procedure UpdatePropertiesProgress(AWorker: TThread);
    procedure CancelWaitClicked(Sender: TObject);
    function ReconnectRemoteClient: Boolean;
    procedure RefreshRemoteAfterOperation;
    procedure LockUiForOperation;
    procedure UnlockUiAfterOperation;
    procedure StartDeleteWorker(AWorker: TThread; const AMessage: string);
    procedure CheckDeleteFinished;
    procedure StartDuplicateWorker(AWorker: TThread; const AMessage: string;
      ACanCancel: Boolean);
    procedure CheckDuplicateFinished;
    procedure StartLocalTransferWorker(AWorker: TThread; const AMessage: string);
    procedure CheckLocalTransferFinished;
    procedure StartZipWorker(AWorker: TThread; const AMessage: string);
    procedure CheckZipFinished;
    procedure StartPermissionWorker(AWorker: TThread; const AMessage: string);
    procedure CheckPermissionsFinished;
    procedure StartPropertiesWorker(AWorker: TThread; const AMessage: string);
    procedure CheckPropertiesFinished;
    procedure UpdateQueueDisplay;
    procedure UpdateTransferIndicators;
    procedure StartUpdateCheck;
    procedure CheckUpdateFinished;
    procedure ShowUpdateDialog(AInitialRelease: TReleaseInfo; ACanInstall: Boolean);
    function StatusToneColor(ATone: TStatusTone): TColor;
    function CurrentSite: TSiteProfile;
    function FindSiteById(const AId: string): TSiteProfile;
    function SiteIndexById(const AId: string): Integer;
    procedure SaveSettingsSafe;
    procedure SaveWindowSettings;
    procedure SyncCurrentSiteId;
    procedure SiteClicked(Sender: TObject);
    procedure SiteMenuChosen(Command: Integer);
    procedure ConnectClicked(Sender: TObject);
    procedure ConnectCurrentSite;
    procedure DisconnectCurrent;
    procedure SitesClicked(Sender: TObject);
    procedure ExportClicked(Sender: TObject);
    procedure HiddenChanged(Sender: TObject);
    procedure PanesClicked(Sender: TObject);
    procedure PanesMenuChosen(Command: Integer);
    procedure ThemeChanged(Sender: TObject);
    procedure SettingsClicked(Sender: TObject);
    procedure NewSiteFlow;
    procedure OpenSiteManager(StartNew: Boolean);
    function LoadLocal(const APath: string; Persist, Announce, ClearFilter: Boolean;
      Silent: Boolean = False): Boolean;
    function LoadRemote(const APath: string; ClearFilter, Announce: Boolean;
      Silent: Boolean = False): Boolean;
    procedure PaneNavigate(Sender: TObject; const Path: string);
    procedure PaneUp(Sender: TObject);
    procedure PaneRefresh(Sender: TObject);
    procedure PaneNewFolder(Sender: TObject);
    procedure PaneRename(Sender: TObject);
    procedure PaneDuplicate(Sender: TObject);
    procedure PaneCopyTo(Sender: TObject);
    procedure PaneMoveTo(Sender: TObject);
    procedure PaneZipRequest(Sender: TObject);
    procedure PaneDelete(Sender: TObject);
    procedure PanePermissions(Sender: TObject);
    procedure PaneProperties(Sender: TObject);
    procedure PaneActivate(Sender: TObject; Entry: TFileEntry);
    procedure PaneSelectionChanged(Sender: TObject);
    procedure PaneTreeRequest(Sender: TObject);
    procedure LocalUp;
    procedure RemoteUp;
    procedure LocalNewFolder;
    procedure RemoteNewFolder;
    procedure LocalRename;
    procedure RemoteRename;
    procedure LocalDuplicate;
    procedure RemoteDuplicate;
    procedure LocalCopyTo;
    procedure LocalMoveTo;
    procedure LocalCopyMove(AMove: Boolean);
    procedure LocalZip;
    procedure LocalDelete;
    procedure RemoteDelete;
    procedure LocalProperties;
    procedure RemoteProperties;
    procedure RemotePermissions;
    procedure LocalActivate(Entry: TFileEntry);
    procedure RemoteActivate(Entry: TFileEntry);
    procedure OpenLocalFile(const APath: string);
    function ValidateLocalName(const AName: string; out Error: string): Boolean;
    function ValidateRemoteName(const AName: string; out Error: string): Boolean;
    function FailureText(Errors: TStrings): string;
    function PermissionFailureText(Errors: TStrings): string;
    function PaneAtClientPoint(const P: TPoint): TFilePane;
    procedure StartUpload;
    procedure StartDownload;
    procedure UploadClicked(Sender: TObject);
    procedure DownloadClicked(Sender: TObject);
    procedure CompareClicked(Sender: TObject);
    procedure ExecuteComparePlan(APlan: TComparePlan);
    procedure QueueClicked(Sender: TObject);
    procedure CancelClicked(Sender: TObject);
    procedure UploadPaths(const Paths: array of string);
    procedure CopyPathsToLocal(const Paths: array of string);
    procedure DropFiles(Sender: TObject; const FileNames: array of string);
    procedure OpenQueue;
    procedure CancelCurrent;
    procedure QueueTimerTick(Sender: TObject);
    procedure MainResize(Sender: TObject);
    procedure MainShow(Sender: TObject);
    procedure MainClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure ServeClicked(Sender: TObject);
    procedure ServerStopped(Sender: TObject);
    procedure OpenTree(Pane: TFilePane);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

implementation

uses
  LCLType, LCLIntf, Dialogs, Math, StrUtils, LazFileUtils,
  PowerFTP.FileListView, PowerFTP.FileOps, PowerFTP.RowList,
  PowerFTP.Dialogs, PowerFTP.SiteEditorForm, PowerFTP.SitesForm,
  PowerFTP.SettingsForm, PowerFTP.QueueForm, PowerFTP.TreeForm, PowerFTP.CompareForm,
  PowerFTP.Server, PowerFTP.UpdateForm, SyncObjs, Zipper;

const
  CmdSiteNew = 900;
  CmdSiteManage = 901;
  CmdSiteBase = 1000;
  CmdPaneBoth = 920;
  CmdPaneLocal = 921;
  CmdPaneRemote = 922;
  QueuePaneRefreshIntervalMs = 1000;

type
  TRemoteTarget = class
  public
    Path: string;
    IsDirectory: Boolean;
  end;

  TMainUpdateCheckWorker = class(TThread)
  public
    Release: TReleaseInfo;
    Error: string;
    procedure Execute; override;
    destructor Destroy; override;
  end;

  TDeleteWorker = class(TThread)
  private
    FIsLocal: Boolean;
    FLocalPaths: TStringList;
    FSite: TSiteProfile;
    FRemoteTargets: TList;
    FErrors: TStringList;
    FLock: TCriticalSection;
    FProgressCount: Integer;
    FCancelRequested: Boolean;
    function IsCancelled: Boolean;
    procedure ItemDeleted(const Path: string);
  protected
    procedure Execute; override;
  public
    constructor CreateLocal(APaths: TStrings);
    constructor CreateRemote(const ASite: TSiteProfile; ATargets: TList);
    destructor Destroy; override;
    function TakeErrors: TStringList;
    procedure RequestCancel;
    procedure GetProgress(out AProcessed: Integer; out ACancelled: Boolean);
    property IsLocal: Boolean read FIsLocal;
  end;

  TDuplicateWorker = class(TThread)
  private
    FIsLocal: Boolean;
    FSourcePath, FTargetPath: string;
    FSite: TSiteProfile;
    FErrors: TStringList;
    FLock: TCriticalSection;
    FProgressCount: Integer;
    FCancelRequested: Boolean;
    function IsCancelled: Boolean;
    procedure ItemDone;
    function TempFilePath: string;
    function CopyRemoteFile(Client: TFTPClient; const ASource, ATarget: string): Boolean;
  protected
    procedure Execute; override;
  public
    constructor CreateLocal(const ASource, ATarget: string);
    constructor CreateRemote(const ASite: TSiteProfile; const ASource, ATarget: string);
    destructor Destroy; override;
    function TakeErrors: TStringList;
    procedure RequestCancel;
    procedure GetProgress(out AProcessed: Integer; out ACancelled: Boolean);
    property IsLocal: Boolean read FIsLocal;
    property SourcePath: string read FSourcePath;
    property TargetPath: string read FTargetPath;
  end;

  TLocalTransferWorker = class(TThread)
  private
    FSourcePaths: TStringList;
    FDestination: string;
    FMove: Boolean;
    FSourceCount: Integer;
    FErrors: TStringList;
    FLock: TCriticalSection;
    FProgressCount: Integer;
    procedure ItemDone;
  protected
    procedure Execute; override;
  public
    constructor CreateLocal(const ASources: TStrings; const ADestination: string;
      AMove: Boolean);
    destructor Destroy; override;
    function TakeErrors: TStringList;
    procedure GetProgress(out AProcessed: Integer);
    property MoveMode: Boolean read FMove;
    property SourceCount: Integer read FSourceCount;
  end;

  TZipWorker = class(TThread)
  private
    FSourcePaths: TStringList;
    FTargetPath, FTempPath: string;
    FErrors: TStringList;
    FLock: TCriticalSection;
    FCancelRequested: Boolean;
    FZipper: TZipper;
    FCurrentFile: string;
    FPercent: Double;
    FItemsDone, FItemsTotal: Integer;
    FCompleted: Boolean;
    function IsCancelled: Boolean;
    function AddItems(const DiskPath, ArchivePath: string; Depth: Integer): Boolean;
    function ChooseTempPath: string;
    procedure AddZipFile(const DiskPath, ArchivePath: string);
    procedure AddZipDirectory(const DiskPath, ArchivePath: string);
    procedure ZipStartFile(Sender: TObject; const AFileName: String);
    procedure ZipProgress(Sender: TObject; const Pct: Double);
    procedure ZipEndFile(Sender: TObject; const Ratio: Double);
  protected
    procedure Execute; override;
  public
    constructor CreateZip(const ASources: TStrings; const ATargetZip: string);
    destructor Destroy; override;
    function TakeErrors: TStringList;
    procedure RequestCancel;
    procedure GetProgress(out ACurrentFile: string; out APercent: Double;
      out AItemsDone, AItemsTotal: Integer; out ACancelled: Boolean);
    property TargetPath: string read FTargetPath;
    property Completed: Boolean read FCompleted;
  end;

constructor TDeleteWorker.CreateLocal(APaths: TStrings);
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FIsLocal := True;
  FLocalPaths := TStringList.Create;
  if APaths <> nil then
    FLocalPaths.Assign(APaths);
  FSite := nil;
  FRemoteTargets := nil;
  FErrors := TStringList.Create;
  FLock := TCriticalSection.Create;
  FProgressCount := 0;
  FCancelRequested := False;
end;

constructor TDeleteWorker.CreateRemote(const ASite: TSiteProfile; ATargets: TList);
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FIsLocal := False;
  FLocalPaths := nil;
  FSite := ASite.Clone;
  FRemoteTargets := ATargets;
  FErrors := TStringList.Create;
  FLock := TCriticalSection.Create;
  FProgressCount := 0;
  FCancelRequested := False;
end;

destructor TDeleteWorker.Destroy;
var
  I: Integer;
begin
  FLocalPaths.Free;
  FSite.Free;
  if FRemoteTargets <> nil then
  begin
    for I := 0 to FRemoteTargets.Count - 1 do
      TObject(FRemoteTargets[I]).Free;
    FRemoteTargets.Free;
  end;
  FErrors.Free;
  FLock.Free;
  inherited Destroy;
end;

function TDeleteWorker.TakeErrors: TStringList;
begin
  Result := FErrors;
  FErrors := nil;
end;

function TDeleteWorker.IsCancelled: Boolean;
begin
  FLock.Enter;
  try
    Result := FCancelRequested;
  finally
    FLock.Leave;
  end;
end;

procedure TDeleteWorker.ItemDeleted(const Path: string);
begin
  FLock.Enter;
  try
    Inc(FProgressCount);
  finally
    FLock.Leave;
  end;
end;

procedure TDeleteWorker.RequestCancel;
begin
  FLock.Enter;
  try
    FCancelRequested := True;
  finally
    FLock.Leave;
  end;
end;

procedure TDeleteWorker.GetProgress(out AProcessed: Integer; out ACancelled: Boolean);
begin
  FLock.Enter;
  try
    AProcessed := FProgressCount;
    ACancelled := FCancelRequested;
  finally
    FLock.Leave;
  end;
end;

procedure TDeleteWorker.Execute;
var
  Client: TFTPClient;
  I: Integer;
  Target: TRemoteTarget;
  Err: string;
  Ok: Boolean;
begin
  if FIsLocal then
  begin
    try
      if FLocalPaths <> nil then
        DeleteLocalPaths(FLocalPaths, FErrors, @ItemDeleted, @IsCancelled);
    except
      on E: Exception do
        FErrors.Add(E.Message);
    end;
    Exit;
  end;
  Client := nil;
  try
    try
      Client := TFTPClient.Create(FSite);
      Client.TimeoutMs := 30000;
      if not Client.Connect then
      begin
        if not IsCancelled then
          for I := 0 to FRemoteTargets.Count - 1 do
            FErrors.Add(TRemoteTarget(FRemoteTargets[I]).Path + '  -  ' +
              Trim(Client.LastError));
      end
      else
      begin
        for I := 0 to FRemoteTargets.Count - 1 do
        begin
          if IsCancelled then
            Break;
          Target := TRemoteTarget(FRemoteTargets[I]);
          try
            Err := '';
            if Target.IsDirectory then
              Ok := Client.DeleteTree(Target.Path, Err, @ItemDeleted, @IsCancelled)
            else
            begin
              Ok := Client.RemoveFile(Target.Path, Err);
              if Ok then
                ItemDeleted(Target.Path);
            end;
            if (not Ok) and (not IsCancelled) then
              FErrors.Add(Target.Path + '  -  ' + Trim(Err));
          except
            on E: Exception do
              if not IsCancelled then
                FErrors.Add(Target.Path + '  -  ' + E.Message);
          end;
          if IsCancelled then
            Break;
        end;
      end;
    except
      on E: Exception do
        FErrors.Add(E.Message);
    end;
  finally
    if Client <> nil then
    begin
      Client.Disconnect;
      Client.Free;
    end;
  end;
end;

constructor TDuplicateWorker.CreateLocal(const ASource, ATarget: string);
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FIsLocal := True;
  FSourcePath := ASource;
  FTargetPath := ATarget;
  FSite := nil;
  FErrors := TStringList.Create;
  FLock := TCriticalSection.Create;
  FProgressCount := 0;
  FCancelRequested := False;
end;

constructor TDuplicateWorker.CreateRemote(const ASite: TSiteProfile;
  const ASource, ATarget: string);
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FIsLocal := False;
  FSourcePath := ASource;
  FTargetPath := ATarget;
  FSite := ASite.Clone;
  FErrors := TStringList.Create;
  FLock := TCriticalSection.Create;
  FProgressCount := 0;
  FCancelRequested := False;
end;

destructor TDuplicateWorker.Destroy;
begin
  FSite.Free;
  FErrors.Free;
  FLock.Free;
  inherited Destroy;
end;

function TDuplicateWorker.TakeErrors: TStringList;
begin
  Result := FErrors;
  FErrors := nil;
end;

function TDuplicateWorker.IsCancelled: Boolean;
begin
  FLock.Enter;
  try
    Result := FCancelRequested;
  finally
    FLock.Leave;
  end;
end;

procedure TDuplicateWorker.ItemDone;
begin
  FLock.Enter;
  try
    Inc(FProgressCount);
  finally
    FLock.Leave;
  end;
end;

procedure TDuplicateWorker.RequestCancel;
begin
  FLock.Enter;
  try
    FCancelRequested := True;
  finally
    FLock.Leave;
  end;
end;

procedure TDuplicateWorker.GetProgress(out AProcessed: Integer; out ACancelled: Boolean);
begin
  FLock.Enter;
  try
    AProcessed := FProgressCount;
    ACancelled := FCancelRequested;
  finally
    FLock.Leave;
  end;
end;

function TDuplicateWorker.TempFilePath: string;
var
  Dir: string;
begin
  Dir := GetEnvironmentVariable('TEMP');
  if Dir = '' then
    Dir := GetEnvironmentVariable('TMP');
  if Dir = '' then
    Dir := GetEnvironmentVariable('TMPDIR');
  if Dir = '' then
    Dir := '.';
  Result := IncludeTrailingPathDelimiter(Dir) + 'powerftp-duplicate-' + SiteId + '.tmp';
end;

function TDuplicateWorker.CopyRemoteFile(Client: TFTPClient; const ASource,
  ATarget: string): Boolean;
var
  TempFile, Err: string;
begin
  Result := False;
  TempFile := TempFilePath;
  try
    if not Client.DownloadFile(ASource, TempFile, nil, @IsCancelled, Err) then
    begin
      if not IsCancelled then
        FErrors.Add(ASource + '  -  ' + Trim(Err));
      Exit;
    end;
    if IsCancelled then
      Exit;
    if not Client.UploadFile(TempFile, ATarget, nil, @IsCancelled, Err) then
    begin
      if not IsCancelled then
        FErrors.Add(ATarget + '  -  ' + Trim(Err));
      Exit;
    end;
    if IsCancelled then
      Exit;
    ItemDone;
    Result := True;
  finally
    if FileExists(TempFile) then
      DeleteFile(TempFile);
  end;
end;

procedure TDuplicateWorker.Execute;
var
  Client: TFTPClient;
  Ok: Boolean;
  CleanupErr: string;
begin
  if FIsLocal then
  begin
    Ok := False;
    try
      Ok := CopyLocalPath(FSourcePath, FTargetPath, FErrors);
    except
      on E: Exception do
      begin
        Ok := False;
        FErrors.Add(E.Message);
      end;
    end;
    if not Ok then
    begin
      if FErrors.Count = 0 then
        FErrors.Add('Could not duplicate ' + FSourcePath + '.');
      try
        DeleteLocalPath(FTargetPath, nil);
      except
      end;
    end
    else
      ItemDone;
    Exit;
  end;
  Client := nil;
  try
    try
      if IsCancelled then
        Exit;
      Client := TFTPClient.Create(FSite);
      Client.TimeoutMs := 30000;
      if not Client.Connect then
      begin
        if not IsCancelled then
          FErrors.Add(FSourcePath + '  -  ' + Trim(Client.LastError));
        Exit;
      end;
      Ok := CopyRemoteFile(Client, FSourcePath, FTargetPath);
      if not Ok then
      begin
        try
          Client.RemoveFile(FTargetPath, CleanupErr);
        except
        end;
      end;
    except
      on E: Exception do
        if not IsCancelled then
          FErrors.Add(E.Message);
    end;
  finally
    if Client <> nil then
    begin
      try
        Client.Disconnect;
      except
      end;
      Client.Free;
    end;
  end;
end;

constructor TLocalTransferWorker.CreateLocal(const ASources: TStrings;
  const ADestination: string; AMove: Boolean);
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FSourcePaths := TStringList.Create;
  if ASources <> nil then
    FSourcePaths.Assign(ASources);
  FDestination := ADestination;
  FMove := AMove;
  FSourceCount := FSourcePaths.Count;
  FErrors := TStringList.Create;
  FLock := TCriticalSection.Create;
  FProgressCount := 0;
end;

destructor TLocalTransferWorker.Destroy;
begin
  FSourcePaths.Free;
  FErrors.Free;
  FLock.Free;
  inherited Destroy;
end;

function TLocalTransferWorker.TakeErrors: TStringList;
begin
  Result := FErrors;
  FErrors := nil;
end;

procedure TLocalTransferWorker.GetProgress(out AProcessed: Integer);
begin
  FLock.Enter;
  try
    AProcessed := FProgressCount;
  finally
    FLock.Leave;
  end;
end;

procedure TLocalTransferWorker.ItemDone;
begin
  FLock.Enter;
  try
    Inc(FProgressCount);
  finally
    FLock.Leave;
  end;
end;

procedure TLocalTransferWorker.Execute;
var
  I: Integer;
  SourcePath, TargetName, TargetPath: string;
begin
  for I := 0 to FSourcePaths.Count - 1 do
  begin
    SourcePath := FSourcePaths[I];
    TargetName := ExtractFileName(ExcludeTrailingPathDelimiter(SourcePath));
    TargetPath := IncludeTrailingPathDelimiter(FDestination) + TargetName;
    try
      if FMove then
        MoveLocalPath(SourcePath, TargetPath, FErrors)
      else
        CopyLocalPath(SourcePath, TargetPath, FErrors);
    except
      on E: Exception do
        FErrors.Add(SourcePath + '  -  ' + E.Message);
    end;
    ItemDone;
  end;
end;

constructor TZipWorker.CreateZip(const ASources: TStrings; const ATargetZip: string);
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FSourcePaths := TStringList.Create;
  if ASources <> nil then
    FSourcePaths.Assign(ASources);
  FTargetPath := ATargetZip;
  FTempPath := '';
  FErrors := TStringList.Create;
  FLock := TCriticalSection.Create;
  FCancelRequested := False;
  FZipper := nil;
  FCurrentFile := '';
  FPercent := 0;
  FItemsDone := 0;
  FItemsTotal := 0;
  FCompleted := False;
end;

destructor TZipWorker.Destroy;
begin
  FSourcePaths.Free;
  FErrors.Free;
  FLock.Free;
  inherited Destroy;
end;

function TZipWorker.TakeErrors: TStringList;
begin
  Result := FErrors;
  FErrors := nil;
end;

function TZipWorker.IsCancelled: Boolean;
begin
  FLock.Enter;
  try
    Result := FCancelRequested;
  finally
    FLock.Leave;
  end;
end;

procedure TZipWorker.RequestCancel;
var
  Z: TZipper;
begin
  FLock.Enter;
  try
    FCancelRequested := True;
    Z := FZipper;
    if Z <> nil then
      Z.Terminate;
  finally
    FLock.Leave;
  end;
end;

procedure TZipWorker.GetProgress(out ACurrentFile: string; out APercent: Double;
  out AItemsDone, AItemsTotal: Integer; out ACancelled: Boolean);
begin
  FLock.Enter;
  try
    ACurrentFile := FCurrentFile;
    APercent := FPercent;
    AItemsDone := FItemsDone;
    AItemsTotal := FItemsTotal;
    ACancelled := FCancelRequested;
  finally
    FLock.Leave;
  end;
end;

procedure TZipWorker.AddZipFile(const DiskPath, ArchivePath: string);
begin
  FZipper.Entries.AddFileEntry(DiskPath, ArchivePath);
  FLock.Enter;
  try
    Inc(FItemsTotal);
  finally
    FLock.Leave;
  end;
end;

procedure TZipWorker.AddZipDirectory(const DiskPath, ArchivePath: string);
var
  Entry: TZipFileEntry;
begin
  Entry := FZipper.Entries.AddFileEntry(ExcludeTrailingPathDelimiter(DiskPath),
    ArchivePath + '/');
  Entry.Attributes := faDirectory;
  FLock.Enter;
  try
    Inc(FItemsTotal);
  finally
    FLock.Leave;
  end;
end;

function TZipWorker.AddItems(const DiskPath, ArchivePath: string; Depth: Integer): Boolean;
var
  Info: TSearchRec;
  Res: LongInt;
  FullPath, ChildArchive: string;
begin
  Result := True;
  if IsCancelled then
    Exit(False);
  if IsSymlink(DiskPath) then
    Exit;
  if DirectoryExists(DiskPath) then
  begin
    if Depth > 64 then
    begin
      FErrors.Add('Folder nesting is too deep: ' + DiskPath);
      Exit;
    end;
    AddZipDirectory(DiskPath, ArchivePath);
    Res := FindFirst(IncludeTrailingPathDelimiter(DiskPath) + '*', faAnyFile, Info);
    if Res <> 0 then
    begin
      FErrors.Add('Could not read folder: ' + DiskPath);
      Exit;
    end;
    try
      while Res = 0 do
      begin
        if IsCancelled then
          Exit(False);
        if (Info.Name <> '.') and (Info.Name <> '..') then
        begin
          FullPath := IncludeTrailingPathDelimiter(DiskPath) + Info.Name;
          ChildArchive := ArchivePath + '/' + Info.Name;
          if not IsSymlink(FullPath) then
          begin
            if (Info.Attr and faDirectory) <> 0 then
            begin
              if not AddItems(FullPath, ChildArchive, Depth + 1) then
                Exit(False);
            end
            else
              AddZipFile(FullPath, ChildArchive);
          end;
        end;
        Res := FindNext(Info);
      end;
    finally
      FindClose(Info);
    end;
  end
  else if FileExists(DiskPath) then
    AddZipFile(DiskPath, ArchivePath)
  else
    FErrors.Add('The source no longer exists: ' + DiskPath);
end;

function TZipWorker.ChooseTempPath: string;
var
  Base, Candidate: string;
  N, I: Integer;
  Taken: Boolean;
begin
  Base := FTargetPath + '.pftmp';
  N := 0;
  repeat
    if N = 0 then
      Candidate := Base
    else
      Candidate := Base + IntToStr(N);
    Taken := FileExists(Candidate) or DirectoryExists(Candidate);
    if not Taken then
      for I := 0 to FSourcePaths.Count - 1 do
        if LocalPathsEqual(FSourcePaths[I], Candidate) then
        begin
          Taken := True;
          Break;
        end;
    if not Taken then
      Exit(Candidate);
    Inc(N);
  until N > 10000;
  Result := Base;
end;

procedure TZipWorker.ZipStartFile(Sender: TObject; const AFileName: String);
begin
  FLock.Enter;
  try
    FCurrentFile := AFileName;
    FPercent := 0;
  finally
    FLock.Leave;
  end;
  if IsCancelled and (FZipper <> nil) then
    FZipper.Terminate;
end;

procedure TZipWorker.ZipProgress(Sender: TObject; const Pct: Double);
begin
  FLock.Enter;
  try
    FPercent := Pct;
  finally
    FLock.Leave;
  end;
  if IsCancelled and (FZipper <> nil) then
    FZipper.Terminate;
end;

procedure TZipWorker.ZipEndFile(Sender: TObject; const Ratio: Double);
begin
  FLock.Enter;
  try
    Inc(FItemsDone);
  finally
    FLock.Leave;
  end;
end;

procedure TZipWorker.Execute;
var
  I: Integer;
  SourcePath, ArchiveName: string;
begin
  FLock.Enter;
  try
    FZipper := TZipper.Create;
  finally
    FLock.Leave;
  end;
  try
    FZipper.UseLanguageEncoding := True;
    FZipper.OnStartFile := @ZipStartFile;
    FZipper.OnProgress := @ZipProgress;
    FZipper.OnEndFile := @ZipEndFile;
    try
      for I := 0 to FSourcePaths.Count - 1 do
      begin
        if IsCancelled then
          Exit;
        SourcePath := FSourcePaths[I];
        ArchiveName := ExtractFileName(ExcludeTrailingPathDelimiter(SourcePath));
        if ArchiveName = '' then
          Continue;
        if not AddItems(SourcePath, ArchiveName, 0) then
          Exit;
      end;
      if IsCancelled then
        Exit;
      if FItemsTotal = 0 then
      begin
        FErrors.Add('No files or folders were added to the ZIP.');
        Exit;
      end;
      FTempPath := ChooseTempPath;
      FZipper.FileName := FTempPath;
      FZipper.ZipAllFiles;
      if IsCancelled then
        Exit;
      if not FileExists(FTempPath) then
      begin
        FErrors.Add('The ZIP file could not be created.');
        Exit;
      end;
      if DirectoryExists(FTargetPath) then
      begin
        FErrors.Add('A folder already exists at the ZIP path: ' + FTargetPath);
        Exit;
      end;
      if FileExists(FTargetPath) and not DeleteFile(FTargetPath) then
      begin
        FErrors.Add('Could not replace the existing file: ' + FTargetPath);
        Exit;
      end;
      if not RenameFile(FTempPath, FTargetPath) then
      begin
        FErrors.Add('Could not move the new ZIP file into place: ' + FTargetPath);
        Exit;
      end;
      FTempPath := '';
      FCompleted := True;
    except
      on E: Exception do
        FErrors.Add(E.Message);
    end;
  finally
    FLock.Enter;
    try
      if FZipper <> nil then
      begin
        FZipper.Free;
        FZipper := nil;
      end;
    finally
      FLock.Leave;
    end;
    if (FTempPath <> '') and FileExists(FTempPath) then
      DeleteFile(FTempPath);
  end;
end;

type
  TPropertiesWorker = class(TThread)
  private
    FIsLocal: Boolean;
    FRootPath: string;
    FSite: TSiteProfile;
    FItems: TList;
    FErrors: TStringList;
    FLock: TCriticalSection;
    FProcessedCount: Integer;
    FTotalBytes: Int64;
    FTotalFiles: Integer;
    FTotalFolders: Integer;
    FCancelRequested: Boolean;
    function IsCancelled: Boolean;
    procedure AddItem(AIsFile: Boolean; ASize: Int64);
    function FullPathOf(E: TFileEntry): string;
    procedure ScanLocalFolder(const APath: string; Depth: Integer);
    procedure ScanRemoteFolder(Client: TFTPClient; const APath: string; Depth: Integer);
  protected
    procedure Execute; override;
  public
    constructor CreateForSelection(AIsLocal: Boolean; const ARootPath: string;
      ASite: TSiteProfile; AItems: TList);
    destructor Destroy; override;
    procedure RequestCancel;
    procedure GetProgress(out AProcessed: Integer; out ACancelled: Boolean);
    function BuildProperties: TStringList;
    function SelectionSubtitle: string;
    property IsLocal: Boolean read FIsLocal;
  end;

constructor TPropertiesWorker.CreateForSelection(AIsLocal: Boolean;
  const ARootPath: string; ASite: TSiteProfile; AItems: TList);
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FIsLocal := AIsLocal;
  FRootPath := ARootPath;
  if ASite <> nil then
    FSite := ASite.Clone
  else
    FSite := nil;
  if AItems <> nil then
    FItems := AItems
  else
    FItems := TList.Create;
  FErrors := TStringList.Create;
  FLock := TCriticalSection.Create;
  FProcessedCount := 0;
  FTotalBytes := 0;
  FTotalFiles := 0;
  FTotalFolders := 0;
  FCancelRequested := False;
end;

destructor TPropertiesWorker.Destroy;
var
  I: Integer;
begin
  if FItems <> nil then
  begin
    for I := 0 to FItems.Count - 1 do
      TObject(FItems[I]).Free;
    FItems.Free;
  end;
  FSite.Free;
  FErrors.Free;
  FLock.Free;
  inherited Destroy;
end;

function TPropertiesWorker.IsCancelled: Boolean;
begin
  FLock.Enter;
  try
    Result := FCancelRequested;
  finally
    FLock.Leave;
  end;
end;

procedure TPropertiesWorker.RequestCancel;
begin
  FLock.Enter;
  try
    FCancelRequested := True;
  finally
    FLock.Leave;
  end;
end;

procedure TPropertiesWorker.GetProgress(out AProcessed: Integer;
  out ACancelled: Boolean);
begin
  FLock.Enter;
  try
    AProcessed := FProcessedCount;
    ACancelled := FCancelRequested;
  finally
    FLock.Leave;
  end;
end;

procedure TPropertiesWorker.AddItem(AIsFile: Boolean; ASize: Int64);
begin
  FLock.Enter;
  try
    Inc(FProcessedCount);
    if AIsFile then
    begin
      Inc(FTotalFiles);
      Inc(FTotalBytes, ASize);
    end
    else
      Inc(FTotalFolders);
  finally
    FLock.Leave;
  end;
end;

function TPropertiesWorker.FullPathOf(E: TFileEntry): string;
begin
  if FIsLocal then
    Result := IncludeTrailingPathDelimiter(FRootPath) + E.Name
  else if E.IsDirectory then
    Result := CombineRemoteDirectory(FRootPath, E.Name)
  else
    Result := CombineRemotePath(FRootPath, E.Name);
end;

procedure TPropertiesWorker.ScanLocalFolder(const APath: string; Depth: Integer);
var
  Search: TSearchRec;
  Res: LongInt;
  Full: string;
begin
  if IsCancelled then
    Exit;
  if Depth > 64 then
  begin
    FErrors.Add(APath + '  -  Folder nesting is too deep.');
    Exit;
  end;
  Res := FindFirst(IncludeTrailingPathDelimiter(APath) + '*', faAnyFile, Search);
  if Res <> 0 then
  begin
    FErrors.Add(APath + '  -  Could not read the folder.');
    Exit;
  end;
  try
    while Res = 0 do
    begin
      if IsCancelled then
        Break;
      if (Search.Name <> '.') and (Search.Name <> '..') then
      begin
        Full := IncludeTrailingPathDelimiter(APath) + Search.Name;
        if not IsSymlink(Full) then
        begin
          if (Search.Attr and faDirectory) <> 0 then
          begin
            AddItem(False, 0);
            ScanLocalFolder(Full, Depth + 1);
            if IsCancelled then
              Break;
          end
          else
            AddItem(True, Search.Size);
        end;
      end;
      Res := FindNext(Search);
    end;
  finally
    FindClose(Search);
  end;
end;

procedure TPropertiesWorker.ScanRemoteFolder(Client: TFTPClient;
  const APath: string; Depth: Integer);
var
  Entries: TList;
  I: Integer;
  E: TFileEntry;
  Child, Err: string;
begin
  if IsCancelled then
    Exit;
  if Depth > 64 then
  begin
    FErrors.Add(APath + '  -  Folder nesting is too deep.');
    Exit;
  end;
  Entries := TList.Create;
  try
    if not Client.ListDirectory(APath, Entries, Err) then
    begin
      FErrors.Add(APath + '  -  ' + Trim(Err));
      Exit;
    end;
    for I := 0 to Entries.Count - 1 do
    begin
      if IsCancelled then
        Break;
      E := TFileEntry(Entries[I]);
      if (E.Name = '') or (E.Name = '.') or (E.Name = '..') then
        Continue;
      if E.IsDirectory then
      begin
        Child := CombineRemoteDirectory(APath, E.Name);
        AddItem(False, 0);
        ScanRemoteFolder(Client, Child, Depth + 1);
        if IsCancelled then
          Break;
      end
      else
        AddItem(True, E.Size);
    end;
  finally
    for I := 0 to Entries.Count - 1 do
      TObject(Entries[I]).Free;
    Entries.Free;
  end;
end;

procedure TPropertiesWorker.Execute;
var
  Client: TFTPClient;
  I: Integer;
  E: TFileEntry;
  HasFolders: Boolean;
begin
  try
    for I := 0 to FItems.Count - 1 do
    begin
      E := TFileEntry(FItems[I]);
      if E.IsDirectory then
        AddItem(False, 0)
      else
        AddItem(True, E.Size);
    end;
    if IsCancelled then
      Exit;
    HasFolders := False;
    for I := 0 to FItems.Count - 1 do
      if TFileEntry(FItems[I]).IsDirectory then
      begin
        HasFolders := True;
        Break;
      end;
    if not HasFolders then
      Exit;
    if FIsLocal then
    begin
      for I := 0 to FItems.Count - 1 do
      begin
        if IsCancelled then
          Exit;
        E := TFileEntry(FItems[I]);
        if E.IsDirectory and not IsSymlink(FullPathOf(E)) then
          ScanLocalFolder(FullPathOf(E), 1);
      end;
    end
    else
    begin
      Client := nil;
      try
        Client := TFTPClient.Create(FSite);
        Client.TimeoutMs := 30000;
        try
          if not Client.Connect then
            FErrors.Add('Could not connect to the server: ' + Trim(Client.LastError))
          else
          begin
            for I := 0 to FItems.Count - 1 do
            begin
              if IsCancelled then
                Break;
              E := TFileEntry(FItems[I]);
              if E.IsDirectory then
                ScanRemoteFolder(Client, FullPathOf(E), 1);
            end;
          end;
        finally
          Client.Disconnect;
        end;
      finally
        Client.Free;
      end;
    end;
  except
    on Ex: Exception do
      FErrors.Add(Ex.Message);
  end;
end;

function TPropertiesWorker.SelectionSubtitle: string;
begin
  if FItems.Count = 1 then
  begin
    if TFileEntry(FItems[0]).IsDirectory then
      Result := 'Folder properties'
    else
      Result := 'File properties';
  end
  else if FItems.Count > 1 then
    Result := IntToStr(FItems.Count) + ' selected items'
  else
    Result := 'Properties';
end;

function TPropertiesWorker.BuildProperties: TStringList;
var
  Lines: TStringList;
  I: Integer;
  First, E: TFileEntry;
  SelectedFiles, SelectedFolders: Integer;
  SameModified, SamePermission, SameOwner: Boolean;
  FirstModified: TDateTime;
  FirstPermission, FirstOwner, SiteText, FullDisplay, FilesText, FoldersText: string;
begin
  Lines := TStringList.Create;
  Result := Lines;
  if FItems.Count = 0 then
    Exit;
  SelectedFiles := 0;
  SelectedFolders := 0;
  for I := 0 to FItems.Count - 1 do
    if TFileEntry(FItems[I]).IsDirectory then
      Inc(SelectedFolders)
    else
      Inc(SelectedFiles);
  First := TFileEntry(FItems[0]);
  if FItems.Count = 1 then
  begin
    Lines.Add('Name: ' + First.Name);
    if First.IsDirectory then
      Lines.Add('Type: Folder')
    else
      Lines.Add('Type: File');
    Lines.Add('Location: ' + FRootPath);
    FullDisplay := FullPathOf(First);
    while (Length(FullDisplay) > 1) and
      (FullDisplay[Length(FullDisplay)] in ['/', '\']) do
      SetLength(FullDisplay, Length(FullDisplay) - 1);
    Lines.Add('Full path: ' + FullDisplay);
  end
  else
  begin
    if SelectedFiles = 1 then
      FilesText := '1 file'
    else
      FilesText := IntToStr(SelectedFiles) + ' files';
    if SelectedFolders = 1 then
      FoldersText := '1 folder'
    else
      FoldersText := IntToStr(SelectedFolders) + ' folders';
    Lines.Add('Selected items: ' + IntToStr(FItems.Count) + ' (' +
      FilesText + ', ' + FoldersText + ')');
    Lines.Add('Type: Multiple items');
    Lines.Add('Location: ' + FRootPath);
  end;
  Lines.Add('Total size: ' + FileSizeText(FTotalBytes) + ' (' +
    FormatFloat('#,##0', FTotalBytes) + ' bytes)');
  Lines.Add('Total files: ' + IntToStr(FTotalFiles));
  Lines.Add('Total folders: ' + IntToStr(FTotalFolders));
  SameModified := True;
  FirstModified := First.Modified;
  for I := 1 to FItems.Count - 1 do
    if TFileEntry(FItems[I]).Modified <> FirstModified then
      SameModified := False;
  if (FItems.Count = 1) or SameModified then
    Lines.Add('Modified: ' + ModTimeText(FirstModified))
  else
    Lines.Add('Modified: Varies');
  if not FIsLocal then
  begin
    SamePermission := True;
    SameOwner := True;
    FirstPermission := First.Permission;
    FirstOwner := First.Owner;
    for I := 1 to FItems.Count - 1 do
    begin
      E := TFileEntry(FItems[I]);
      if E.Permission <> FirstPermission then
        SamePermission := False;
      if E.Owner <> FirstOwner then
        SameOwner := False;
    end;
    if SamePermission and (FirstPermission <> '') then
      Lines.Add('Permissions: ' + FirstPermission)
    else if SamePermission then
      Lines.Add('Permissions: Unknown')
    else
      Lines.Add('Permissions: Varies');
    if SameOwner and (FirstOwner <> '') then
      Lines.Add('Owner: ' + FirstOwner)
    else if SameOwner then
      Lines.Add('Owner: Unknown')
    else
      Lines.Add('Owner: Varies');
    if FSite <> nil then
    begin
      SiteText := Trim(FSite.Name);
      if SiteText = '' then
        SiteText := FSite.Host
      else if Trim(FSite.Host) <> '' then
        SiteText := SiteText + ' (' + FSite.EndpointLabel + ')';
      Lines.Add('Site: ' + SiteText);
    end;
  end;
  if FErrors.Count > 0 then
  begin
    Lines.Add('');
    Lines.Add('Note: Some folders could not be read; totals may be incomplete.');
    for I := 0 to FErrors.Count - 1 do
    begin
      if I >= 3 then
        Break;
      Lines.Add('  ' + FErrors[I]);
    end;
    if FErrors.Count > 3 then
      Lines.Add('  ... and ' + IntToStr(FErrors.Count - 3) + ' more.');
  end;
  Lines.Add('');
  Lines.Add('Totals include the selected items and everything inside selected folders.');
  if FIsLocal then
    Lines.Add('Symbolic links and junctions are not included.');
end;

type
  TPremissionWorker = class(TThread)
  private
    FSite: TSiteProfile;
    FTargets: TList;
    FMode: string;
    FRecursive: Boolean;
    FErrors: TStringList;
    FChanged: Integer;
    FLock: TCriticalSection;
    FProgressCount: Integer;
    FCancelRequested: Boolean;
    procedure ApplyOne(Client: TFTPClient; const Path: string);
    procedure ApplyTree(Client: TFTPClient; const Path: string; Depth: Integer);
    function IsCancelled: Boolean;
  protected
    procedure Execute; override;
  public
    constructor CreateRemote(const ASite: TSiteProfile; ATargets: TList;
      const AMode: string; ARecursive: Boolean);
    destructor Destroy; override;
    function TakeErrors: TStringList;
    procedure RequestCancel;
    procedure GetProgress(out AProcessed: Integer; out ACancelled: Boolean);
    property ChangedCount: Integer read FChanged;
    property Recursive: Boolean read FRecursive;
  end;

constructor TPremissionWorker.CreateRemote(const ASite: TSiteProfile; ATargets: TList;
  const AMode: string; ARecursive: Boolean);
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FSite := ASite.Clone;
  FTargets := ATargets;
  FMode := AMode;
  FRecursive := ARecursive;
  FErrors := TStringList.Create;
  FChanged := 0;
  FLock := TCriticalSection.Create;
  FProgressCount := 0;
  FCancelRequested := False;
end;

destructor TPremissionWorker.Destroy;
var
  I: Integer;
begin
  FSite.Free;
  if FTargets <> nil then
  begin
    for I := 0 to FTargets.Count - 1 do
      TObject(FTargets[I]).Free;
    FTargets.Free;
  end;
  FErrors.Free;
  FLock.Free;
  inherited Destroy;
end;

function TPremissionWorker.TakeErrors: TStringList;
begin
  Result := FErrors;
  FErrors := nil;
end;

function TPremissionWorker.IsCancelled: Boolean;
begin
  FLock.Enter;
  try
    Result := FCancelRequested;
  finally
    FLock.Leave;
  end;
end;

procedure TPremissionWorker.RequestCancel;
begin
  FLock.Enter;
  try
    FCancelRequested := True;
  finally
    FLock.Leave;
  end;
end;

procedure TPremissionWorker.GetProgress(out AProcessed: Integer; out ACancelled: Boolean);
begin
  FLock.Enter;
  try
    AProcessed := FProgressCount;
    ACancelled := FCancelRequested;
  finally
    FLock.Leave;
  end;
end;

procedure TPremissionWorker.ApplyOne(Client: TFTPClient; const Path: string);
var
  Err: string;
begin
  if IsCancelled then
    Exit;
  if Client.SetPermissions(Path, FMode, Err) then
    Inc(FChanged)
  else
    FErrors.Add(Path + '  -  ' + Trim(Err));
  FLock.Enter;
  try
    Inc(FProgressCount);
  finally
    FLock.Leave;
  end;
end;

procedure TPremissionWorker.ApplyTree(Client: TFTPClient; const Path: string; Depth: Integer);
var
  Entries: TList;
  I: Integer;
  Entry: TFileEntry;
  Child, Err: string;
begin
  if IsCancelled then
    Exit;
  if Depth > 64 then
  begin
    FErrors.Add(Path + '  -  Folder nesting is too deep.');
    Exit;
  end;
  Entries := TList.Create;
  try
    if Client.ListDirectory(Path, Entries, Err) then
    begin
      for I := 0 to Entries.Count - 1 do
      begin
        if IsCancelled then
          Break;
        Entry := TFileEntry(Entries[I]);
        if (Entry.Name = '') or (Entry.Name = '.') or (Entry.Name = '..') then
          Continue;
        Child := CombineRemotePath(Path, Entry.Name);
        if Entry.IsDirectory then
          ApplyTree(Client, Child, Depth + 1)
        else
          ApplyOne(Client, Child);
      end;
    end
    else
      FErrors.Add(Path + '  -  ' + Trim(Err));
  finally
    for I := 0 to Entries.Count - 1 do
      TObject(Entries[I]).Free;
    Entries.Free;
  end;
  if IsCancelled then
    Exit;
  ApplyOne(Client, Path);
end;

procedure TPremissionWorker.Execute;
var
  Client: TFTPClient;
  I: Integer;
  Target: TRemoteTarget;
begin
  Client := nil;
  try
    try
      Client := TFTPClient.Create(FSite);
      Client.TimeoutMs := 30000;
      if not Client.Connect then
        FErrors.Add('Could not connect to the server: ' + Trim(Client.LastError))
      else if not IsCancelled then
      begin
        for I := 0 to FTargets.Count - 1 do
        begin
          if IsCancelled then
            Break;
          Target := TRemoteTarget(FTargets[I]);
          try
            if Target.IsDirectory and FRecursive then
              ApplyTree(Client, Target.Path, 0)
            else
              ApplyOne(Client, Target.Path);
          except
            on E: Exception do
              FErrors.Add(Target.Path + '  -  ' + E.Message);
          end;
        end;
      end;
    except
      on E: Exception do
        FErrors.Add(E.Message);
    end;
  finally
    if Client <> nil then
    begin
      Client.Disconnect;
      Client.Free;
    end;
  end;
end;

procedure TMainUpdateCheckWorker.Execute;
begin
  try
    if not FetchLatestRelease(Release, Error) then
    begin
      Release.Free;
      Release := nil;
    end;
  except
    on E: Exception do
    begin
      Release.Free;
      Release := nil;
      Error := E.Message;
    end;
  end;
end;

destructor TMainUpdateCheckWorker.Destroy;
begin
  Release.Free;
  inherited Destroy;
end;

constructor TPowerFTPMainForm.Create(AOwner: TComponent);
var
  P: TThemePalette;
  StartLocal: string;
  LastErr: string;
  HadSettings: Boolean;
begin
  inherited CreateNew(AOwner);
  FClosing := False;
  FOperationBusy := False;
  FDeleteThread := nil;
  FPermissionThread := nil;
  FPropertiesThread := nil;
  FDuplicateThread := nil;
  FLocalTransferThread := nil;
  FZipThread := nil;
  FUpdateCheckThread := nil;
  FAvailableUpdate := nil;
  FUpdatePromptHandled := False;
  FStartupUpdateChecked := False;
  FStorage := TStorage.Create;
  LastErr := FStorage.LastError;
  HadSettings := FileExists(FStorage.SettingsFilePath);
  FSettings := FStorage.LoadSettings;
  SetThemeByName(FSettings.Theme);
  SetUiScale(FSettings.ZoomPercent);
  FSites := FStorage.LoadSites;
  FQueue := TTransferQueue.Create;
  FConnected := False;
  FRemoteClient := nil;
  FConnectedSite := nil;
  FCurrentSiteId := FSettings.LastSiteId;
  if (FindSiteById(FCurrentSiteId) = nil) and (FSites.Count > 0) then
    FCurrentSiteId := TSiteProfile(FSites[0]).Id;
  FSettings.LastSiteId := FCurrentSiteId;
  FBaseStatusText := 'Ready';
  FBaseStatusTone := stNormal;
  FNeedRemoteRefresh := False;
  FNeedLocalRefresh := False;
  FLastQueueSerial := 0;
  FLastQueueRefreshTick := 0;
  FCompactHeader := False;
  FBodyWide := True;
  FServerForm := nil;
  P := Palette;
  Font.Name := UiFontName;
  Font.Size := Round(10 * GuiScale);
  Color := P.Back;
  Caption := 'PowerFTP';
  try
    if FileExists(ExtractFilePath(ParamStr(0)) + 'assets/powerftp.ico') then
      Icon.LoadFromFile(ExtractFilePath(ParamStr(0)) + 'assets/powerftp.ico')
    else if FileExists('assets/powerftp.ico') then
      Icon.LoadFromFile('assets/powerftp.ico');
  except
  end;
  DoubleBuffered := True;
  Position := poScreenCenter;
  KeyPreview := False;
  AllowDropFiles := True;
  Constraints.MinWidth := Px(720);
  Constraints.MinHeight := Px(600);
  Width := Max(Px(720), FSettings.WindowWidth);
  Height := Max(Px(600), FSettings.WindowHeight);
  // A fresh installation on a portrait display starts with a portrait window.
  if (not HadSettings) and (Screen.WorkAreaHeight > Screen.WorkAreaWidth) then
  begin
    Width := Max(Px(720), Round(Screen.WorkAreaWidth * 0.66));
    Height := Max(Px(600), Round(Screen.WorkAreaHeight * 0.72));
  end;
  // Never start larger than the available desktop.
  if Width > Screen.WorkAreaWidth - Px(20) then
    Width := Max(Px(720), Screen.WorkAreaWidth - Px(20));
  if Height > Screen.WorkAreaHeight - Px(20) then
    Height := Max(Px(600), Screen.WorkAreaHeight - Px(20));
  FSettings.WindowWidth := Width;
  FSettings.WindowHeight := Height;

  BuildHeader;
  BuildPanes;
  BuildRail;
  BuildFooter;
  BuildMenus;
  BuildWaitCard;
  ApplyTheme;

  FHiddenToggle.Checked := FSettings.ShowHiddenFiles;
  FLocalPane.SetShowHidden(FSettings.ShowHiddenFiles);
  FRemotePane.SetShowHidden(FSettings.ShowHiddenFiles);
  FLocalPane.SetColumnOrder(FSettings.ColumnOrder);
  FRemotePane.SetColumnOrder(FSettings.ColumnOrder);
  FRemotePane.SetDisconnected;
  SetPaneMode(PaneModeNormalize(FSettings.PaneMode), False);

  if DirectoryExists(FSettings.LocalPath) then
    StartLocal := FSettings.LocalPath
  else if (CurrentSite <> nil) and DirectoryExists(CurrentSite.LocalPath) then
    StartLocal := CurrentSite.LocalPath
  else
    StartLocal := LocalDefaultDirectory;
  FLocalPath := StartLocal;
  LoadLocal(StartLocal, False, False, True);

  UpdateHeader;
  LayoutAll;
  SetStatus('Ready', stNormal);
  if LastErr <> '' then
    SetStatus(LastErr, stError);

  OnResize := @MainResize;
  OnShow := @MainShow;
  OnClose := @MainClose;
  AllowDropFiles := True;
  OnDropFiles := @DropFiles;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 250;
  FTimer.OnTimer := @QueueTimerTick;
  FTimer.Enabled := True;
end;

destructor TPowerFTPMainForm.Destroy;
var
  I: Integer;
begin
  FClosing := True;
  if FTimer <> nil then
    FTimer.Enabled := False;
  if FDeleteThread <> nil then
  begin
    FDeleteThread.WaitFor;
    FDeleteThread.Free;
    FDeleteThread := nil;
  end;
  if FPermissionThread <> nil then
  begin
    FPermissionThread.WaitFor;
    FPermissionThread.Free;
    FPermissionThread := nil;
  end;
  if FPropertiesThread <> nil then
  begin
    FPropertiesThread.WaitFor;
    FPropertiesThread.Free;
    FPropertiesThread := nil;
  end;
  if FDuplicateThread <> nil then
  begin
    FDuplicateThread.WaitFor;
    FDuplicateThread.Free;
    FDuplicateThread := nil;
  end;
  if FLocalTransferThread <> nil then
  begin
    FLocalTransferThread.WaitFor;
    FLocalTransferThread.Free;
    FLocalTransferThread := nil;
  end;
  if FZipThread <> nil then
  begin
    FZipThread.WaitFor;
    FZipThread.Free;
    FZipThread := nil;
  end;
  if FUpdateCheckThread <> nil then
  begin
    FUpdateCheckThread.WaitFor;
    FUpdateCheckThread.Free;
    FUpdateCheckThread := nil;
  end;
  FAvailableUpdate.Free;
  FAvailableUpdate := nil;
  if FServerForm <> nil then
    FreeAndNil(FServerForm);
  DisconnectCurrent;
  if FQueue <> nil then
    FreeAndNil(FQueue);
  FConnectedSite.Free;
  FConnectedSite := nil;
  if FSiteMenu <> nil then
    FSiteMenu.Free;
  if FPanesMenu <> nil then
    FPanesMenu.Free;
  if FSites <> nil then
  begin
    for I := 0 to FSites.Count - 1 do
      TObject(FSites[I]).Free;
    FSites.Free;
  end;
  FSettings.Free;
  FStorage.Free;
  inherited Destroy;
end;

procedure TPowerFTPMainForm.BuildHeader;
begin
  FLogo := TLogo.Create(Self);
  FLogo.Parent := Self;

  FTitleLbl := TLabel.Create(Self);
  FTitleLbl.Parent := Self;
  FTitleLbl.AutoSize := False;
  FTitleLbl.Transparent := False;
  FTitleLbl.Caption := 'PowerFTP';
  FTitleLbl.Font.Bold := True;

  FSubtitleLbl := TLabel.Create(Self);
  FSubtitleLbl.Parent := Self;
  FSubtitleLbl.AutoSize := False;
  FSubtitleLbl.Transparent := False;
  FSubtitleLbl.Caption := 'Dual-pane FTP client';

  FSiteBtn := TFlatButton.Create(Self);
  FSiteBtn.Parent := Self;
  FSiteBtn.Caption := 'Add a site';
  FSiteBtn.ButtonStyle := fbsSecondary;
  FSiteBtn.Icon := fiChevronDown;
  FSiteBtn.IconPosition := fipRight;
  FSiteBtn.OnClick := @SiteClicked;
  FSiteBtn.ShowHint := True;
  FSiteBtn.Hint := 'Choose or add a saved site';

  FConnectBtn := TFlatButton.Create(Self);
  FConnectBtn.Parent := Self;
  FConnectBtn.Caption := 'Connect';
  FConnectBtn.ButtonStyle := fbsPrimary;
  FConnectBtn.OnClick := @ConnectClicked;
  FConnectBtn.ShowHint := True;
  FConnectBtn.Hint := 'Connect or disconnect the current site';

  FSitesBtn := TFlatButton.Create(Self);
  FSitesBtn.Parent := Self;
  FSitesBtn.Caption := 'Sites';
  FSitesBtn.ButtonStyle := fbsSecondary;
  FSitesBtn.Icon := fiSites;
  FSitesBtn.OnClick := @SitesClicked;
  FSitesBtn.ShowHint := True;
  FSitesBtn.Hint := 'Manage saved sites';

  FExportBtn := TFlatButton.Create(Self);
  FExportBtn.Parent := Self;
  FExportBtn.Caption := 'Export';
  FExportBtn.ButtonStyle := fbsSecondary;
  FExportBtn.Icon := fiExport;
  FExportBtn.OnClick := @ExportClicked;
  FExportBtn.ShowHint := True;
  FExportBtn.Hint := 'Export saved sites';

  FHiddenToggle := TToggleSwitch.Create(Self);
  FHiddenToggle.Parent := Self;
  FHiddenToggle.ShowCaption := True;
  FHiddenToggle.Caption := 'Show hidden files';
  FHiddenToggle.OnChange := @HiddenChanged;
  FHiddenToggle.ShowHint := True;
  FHiddenToggle.Hint := 'Show dotfiles and hidden items in both panes';

  FPanesBtn := TFlatButton.Create(Self);
  FPanesBtn.Parent := Self;
  FPanesBtn.Caption := 'Both';
  FPanesBtn.ButtonStyle := fbsSecondary;
  FPanesBtn.Icon := fiChevronDown;
  FPanesBtn.IconPosition := fipRight;
  FPanesBtn.OnClick := @PanesClicked;
  FPanesBtn.ShowHint := True;
  FPanesBtn.Hint := 'Choose the pane layout';

  FThemeSeg := TSegmentBar.Create(Self);
  FThemeSeg.Parent := Self;
  FThemeSeg.Items.Add('Light');
  FThemeSeg.Items.Add('Dark');
  FThemeSeg.SelectedIndex := 1;
  FThemeSeg.OnChange := @ThemeChanged;

  FSettingsBtn := TFlatButton.Create(Self);
  FSettingsBtn.Parent := Self;
  FSettingsBtn.Caption := '';
  FSettingsBtn.ButtonStyle := fbsSecondary;
  FSettingsBtn.Icon := fiGear;
  FSettingsBtn.OnClick := @SettingsClicked;
  FSettingsBtn.ShowHint := True;
  FSettingsBtn.Hint := 'Settings';
end;

procedure TPowerFTPMainForm.BuildPanes;
begin
  FLocalPane := TFilePane.Create(Self, True);
  FLocalPane.Parent := Self;
  FLocalPane.OnNavigateRequest := @PaneNavigate;
  FLocalPane.OnUpRequest := @PaneUp;
  FLocalPane.OnRefreshRequest := @PaneRefresh;
  FLocalPane.OnNewFolderRequest := @PaneNewFolder;
  FLocalPane.OnRenameRequest := @PaneRename;
  FLocalPane.OnDuplicateRequest := @PaneDuplicate;
  FLocalPane.OnCopyToRequest := @PaneCopyTo;
  FLocalPane.OnMoveToRequest := @PaneMoveTo;
  FLocalPane.OnZipRequest := @PaneZipRequest;
  FLocalPane.OnDeleteRequest := @PaneDelete;
  FLocalPane.OnPropertiesRequest := @PaneProperties;
  FLocalPane.OnActivateEntry := @PaneActivate;
  FLocalPane.OnSelectionChanged := @PaneSelectionChanged;
  FLocalPane.OnTreeRequest := @PaneTreeRequest;

  FRemotePane := TFilePane.Create(Self, False);
  FRemotePane.Parent := Self;
  FRemotePane.OnNavigateRequest := @PaneNavigate;
  FRemotePane.OnUpRequest := @PaneUp;
  FRemotePane.OnRefreshRequest := @PaneRefresh;
  FRemotePane.OnNewFolderRequest := @PaneNewFolder;
  FRemotePane.OnRenameRequest := @PaneRename;
  FRemotePane.OnDuplicateRequest := @PaneDuplicate;
  FRemotePane.OnDeleteRequest := @PaneDelete;
  FRemotePane.OnPermissionRequest := @PanePermissions;
  FRemotePane.OnPropertiesRequest := @PaneProperties;
  FRemotePane.OnActivateEntry := @PaneActivate;
  FRemotePane.OnSelectionChanged := @PaneSelectionChanged;
  FRemotePane.OnTreeRequest := @PaneTreeRequest;
end;

procedure TPowerFTPMainForm.BuildRail;
begin
  FUploadBtn := TFlatButton.Create(Self);
  FUploadBtn.Parent := Self;
  FUploadBtn.Caption := 'Upload';
  FUploadBtn.ButtonStyle := fbsPrimary;
  FUploadBtn.Icon := fiArrowRight;
  FUploadBtn.IconPosition := fipRight;
  FUploadBtn.OnClick := @UploadClicked;

  FServeBtn := TFlatButton.Create(Self);
  FServeBtn.Parent := Self;
  FServeBtn.Caption := 'Serve';
  FServeBtn.ButtonStyle := fbsSecondary;
  FServeBtn.Icon := fiServe;
  FServeBtn.OnClick := @ServeClicked;
  FServeBtn.ShowHint := True;
  FServeBtn.Hint := 'Run the built-in FTP/FTPS server';

  FDownloadBtn := TFlatButton.Create(Self);
  FDownloadBtn.Parent := Self;
  FDownloadBtn.Caption := 'Download';
  FDownloadBtn.ButtonStyle := fbsSecondary;
  FDownloadBtn.Icon := fiArrowLeft;
  FDownloadBtn.IconPosition := fipLeft;
  FDownloadBtn.OnClick := @DownloadClicked;

  FCompareBtn := TFlatButton.Create(Self);
  FCompareBtn.Parent := Self;
  FCompareBtn.Caption := 'Compare';
  FCompareBtn.ButtonStyle := fbsSecondary;
  FCompareBtn.OnClick := @CompareClicked;
  FCompareBtn.ShowHint := True;
  FCompareBtn.Hint := 'Compare the current local and remote folders';

  FRailHint := TLabel.Create(Self);
  FRailHint.Parent := Self;
  FRailHint.AutoSize := False;
  FRailHint.Transparent := False;
  FRailHint.WordWrap := True;
  FRailHint.Alignment := taCenter;
  FRailHint.Caption := 'Moves checked items, or the highlighted row.';
end;

procedure TPowerFTPMainForm.BuildFooter;
begin
  FStatusLabel := TLabel.Create(Self);
  FStatusLabel.Parent := Self;
  FStatusLabel.AutoSize := False;
  FStatusLabel.Transparent := False;
  FStatusLabel.Caption := 'Ready';

  FProgress := TMiniProgress.Create(Self);
  FProgress.Parent := Self;

  FQueueBtn := TFlatButton.Create(Self);
  FQueueBtn.Parent := Self;
  FQueueBtn.Caption := 'Queue';
  FQueueBtn.ButtonStyle := fbsSecondary;
  FQueueBtn.Icon := fiQueue;
  FQueueBtn.OnClick := @QueueClicked;
  FQueueBtn.ShowHint := True;
  FQueueBtn.Hint := 'Show transfers';

  FCancelBtn := TFlatButton.Create(Self);
  FCancelBtn.Parent := Self;
  FCancelBtn.Caption := '';
  FCancelBtn.ButtonStyle := fbsGhost;
  FCancelBtn.Icon := fiClose;
  FCancelBtn.OnClick := @CancelClicked;
  FCancelBtn.ShowHint := True;
  FCancelBtn.Hint := 'Cancel the current transfers';
  FCancelBtn.Visible := False;
end;

procedure TPowerFTPMainForm.BuildMenus;
begin
  FSiteMenu := TMenuPopup.Create(nil);
  FSiteMenu.OnChoose := @SiteMenuChosen;
  FPanesMenu := TMenuPopup.Create(nil);
  FPanesMenu.OnChoose := @PanesMenuChosen;
end;

procedure TPowerFTPMainForm.BuildWaitCard;
var
  P: TThemePalette;
begin
  P := Palette;
  FWaitCard := TCard.Create(Self);
  FWaitCard.Parent := Self;
  FWaitCard.CardColor := P.Surface2;
  FWaitCard.BorderColor := P.Border;
  FWaitCard.CornerRadius := Px(12);
  FWaitCard.Visible := False;

  FWaitTitle := TLabel.Create(Self);
  FWaitTitle.Parent := FWaitCard;
  FWaitTitle.ParentFont := False;
  FWaitTitle.AutoSize := False;
  FWaitTitle.Transparent := False;
  FWaitTitle.Alignment := taCenter;
  FWaitTitle.Caption := 'Please wait';
  FWaitTitle.Color := P.Surface2;
  FWaitTitle.Font.Name := UiFontName;
  FWaitTitle.Font.Size := Round(13 * GuiScale);
  FWaitTitle.Font.Bold := True;
  FWaitTitle.Font.Color := P.Text;

  FWaitMessage := TLabel.Create(Self);
  FWaitMessage.Parent := FWaitCard;
  FWaitMessage.ParentFont := False;
  FWaitMessage.AutoSize := False;
  FWaitMessage.Transparent := False;
  FWaitMessage.WordWrap := True;
  FWaitMessage.Alignment := taCenter;
  FWaitMessage.Color := P.Surface2;
  FWaitMessage.Font.Name := UiFontName;
  FWaitMessage.Font.Size := Round(10.5 * GuiScale);
  FWaitMessage.Font.Color := P.TextMuted;

  FWaitCancelBtn := TFlatButton.Create(Self);
  FWaitCancelBtn.Parent := FWaitCard;
  FWaitCancelBtn.Caption := 'Cancel';
  FWaitCancelBtn.ButtonStyle := fbsSecondary;
  FWaitCancelBtn.OnClick := @CancelWaitClicked;
  FWaitCancelBtn.Visible := False;
end;

procedure TPowerFTPMainForm.ApplyTheme;
var
  P: TThemePalette;
  ThemeIdx: Integer;
begin
  P := Palette;
  Color := P.Back;
  if FTitleLbl <> nil then
  begin
    FTitleLbl.Color := P.Back;
    FTitleLbl.Font.Name := UiFontName;
    FTitleLbl.Font.Size := Round(18 * GuiScale);
    FTitleLbl.Font.Bold := True;
    FTitleLbl.Font.Color := P.Text;
  end;
  if FSubtitleLbl <> nil then
  begin
    FSubtitleLbl.Color := P.Back;
    FSubtitleLbl.Font.Name := UiFontName;
    FSubtitleLbl.Font.Size := Round(8.5 * GuiScale);
    FSubtitleLbl.Font.Color := P.TextMuted;
  end;
  if FRailHint <> nil then
  begin
    FRailHint.Color := P.Back;
    FRailHint.Font.Name := UiFontName;
    FRailHint.Font.Size := Round(8.5 * GuiScale);
    FRailHint.Font.Color := P.TextMuted;
  end;
  if FStatusLabel <> nil then
  begin
    FStatusLabel.Color := P.Back;
    FStatusLabel.Font.Name := UiFontName;
    FStatusLabel.Font.Size := Round(9.5 * GuiScale);
    FStatusLabel.Font.Color := StatusToneColor(FBaseStatusTone);
  end;
  if FWaitCard <> nil then
  begin
    FWaitCard.CardColor := P.Surface2;
    FWaitCard.BorderColor := P.Border;
    FWaitCard.Invalidate;
  end;
  if FWaitTitle <> nil then
  begin
    FWaitTitle.Color := P.Surface2;
    FWaitTitle.Font.Name := UiFontName;
    FWaitTitle.Font.Size := Round(13 * GuiScale);
    FWaitTitle.Font.Bold := True;
    FWaitTitle.Font.Color := P.Text;
  end;
  if FWaitMessage <> nil then
  begin
    FWaitMessage.Color := P.Surface2;
    FWaitMessage.Font.Name := UiFontName;
    FWaitMessage.Font.Size := Round(10.5 * GuiScale);
    FWaitMessage.Font.Color := P.TextMuted;
  end;
  if FWaitCancelBtn <> nil then
    FWaitCancelBtn.ApplyTheme;
  if FProgress <> nil then FProgress.ApplyTheme;
  if FLogo <> nil then FLogo.ApplyTheme;
  if FThemeSeg <> nil then
  begin
    FThemeSeg.ApplyTheme;
    case ThemeKindOf(FSettings.Theme) of
      thLight: ThemeIdx := 0;
      thDark: ThemeIdx := 1;
    else
      ThemeIdx := -1;
    end;
    if FThemeSeg.SelectedIndex <> ThemeIdx then
      FThemeSeg.SelectedIndex := ThemeIdx;
  end;
  if FHiddenToggle <> nil then
  begin
    FHiddenToggle.ApplyTheme;
    FHiddenToggle.Font.Size := Round(9.5 * GuiScale);
  end;
  if FSiteBtn <> nil then FSiteBtn.ApplyTheme;
  if FConnectBtn <> nil then FConnectBtn.ApplyTheme;
  if FSitesBtn <> nil then FSitesBtn.ApplyTheme;
  if FExportBtn <> nil then FExportBtn.ApplyTheme;
  if FPanesBtn <> nil then FPanesBtn.ApplyTheme;
  if FSettingsBtn <> nil then FSettingsBtn.ApplyTheme;
  if FUploadBtn <> nil then FUploadBtn.ApplyTheme;
  if FServeBtn <> nil then FServeBtn.ApplyTheme;
  if FDownloadBtn <> nil then FDownloadBtn.ApplyTheme;
  if FCompareBtn <> nil then FCompareBtn.ApplyTheme;
  if FQueueBtn <> nil then FQueueBtn.ApplyTheme;
  if FCancelBtn <> nil then FCancelBtn.ApplyTheme;
  if FLocalPane <> nil then FLocalPane.ApplyTheme;
  if FRemotePane <> nil then FRemotePane.ApplyTheme;
  Invalidate;
end;

procedure TPowerFTPMainForm.LayoutHeader;
var
  Gap, SingleY: Integer;
  SettingsX, ThemeX, PanesX, HiddenX: Integer;
  SiteW, ConnectW, SitesW, ExportW: Integer;
begin
  FCompactHeader := ClientWidth < Px(1280);
  Gap := Px(8);
  ConnectW := Px(116);
  SitesW := Px(88);
  ExportW := Px(88);
  if not FCompactHeader then
  begin
    FHeaderHeight := Px(74);
    FLogo.SetBounds(Px(20), Px(12), Px(40), Px(40));
    FTitleLbl.SetBounds(Px(68), Px(7), Px(180), Px(28));
    FSubtitleLbl.SetBounds(Px(68), Px(34), Px(180), Px(18));
    SingleY := Px(14);
    SiteW := Px(190);
    FSiteBtn.SetBounds(Px(264), SingleY, SiteW, Px(42));
    FConnectBtn.SetBounds(Px(264) + SiteW + Gap, SingleY, ConnectW, Px(42));
    FSitesBtn.SetBounds(Px(264) + SiteW + Gap + ConnectW + Gap, SingleY, SitesW, Px(42));
    FExportBtn.SetBounds(Px(264) + SiteW + Gap + ConnectW + Gap + SitesW + Gap, SingleY, ExportW, Px(42));
    SettingsX := ClientWidth - Px(20) - Px(38);
    FSettingsBtn.SetBounds(SettingsX, Px(15), Px(38), Px(38));
    ThemeX := SettingsX - Gap - Px(136);
    FThemeSeg.SetBounds(ThemeX, Px(14), Px(136), Px(40));
    PanesX := ThemeX - Gap - Px(108);
    FPanesBtn.SetBounds(PanesX, Px(14), Px(108), Px(40));
    HiddenX := PanesX - Gap - Px(180);
    FHiddenToggle.SetBounds(HiddenX, Px(20), Px(180), Px(30));
  end
  else
  begin
    FHeaderHeight := Px(116);
    FLogo.SetBounds(Px(20), Px(10), Px(40), Px(40));
    FTitleLbl.SetBounds(Px(68), Px(5), Px(140), Px(28));
    FSubtitleLbl.SetBounds(Px(68), Px(32), Px(140), Px(18));
    SettingsX := ClientWidth - Px(20) - Px(38);
    FSettingsBtn.SetBounds(SettingsX, Px(14), Px(38), Px(38));
    ThemeX := SettingsX - Gap - Px(136);
    FThemeSeg.SetBounds(ThemeX, Px(12), Px(136), Px(40));
    PanesX := ThemeX - Gap - Px(108);
    FPanesBtn.SetBounds(PanesX, Px(12), Px(108), Px(40));
    HiddenX := PanesX - Gap - Px(180);
    FHiddenToggle.SetBounds(HiddenX, Px(18), Px(180), Px(30));
    SiteW := Px(260);
    FSiteBtn.SetBounds(Px(20), Px(64), SiteW, Px(42));
    FConnectBtn.SetBounds(Px(20) + SiteW + Gap, Px(64), ConnectW, Px(42));
    FSitesBtn.SetBounds(Px(20) + SiteW + Gap + ConnectW + Gap, Px(64), SitesW, Px(42));
    FExportBtn.SetBounds(Px(20) + SiteW + Gap + ConnectW + Gap + SitesW + Gap, Px(64), ExportW, Px(42));
  end;
end;

procedure TPowerFTPMainForm.LayoutFooter;
var
  FooterTop, QueueX, CancelX: Integer;
  StatusW, ProgressX, ProgressRight, ProgressW: Integer;
begin
  FFooterHeight := Px(56);
  FooterTop := ClientHeight - FFooterHeight;
  QueueX := ClientWidth - Px(20) - Px(120);
  CancelX := QueueX - Px(8) - Px(32);
  StatusW := Px(380);
  if StatusW > ClientWidth div 2 - Px(20) then
    StatusW := ClientWidth div 2 - Px(20);
  if StatusW < Px(120) then
    StatusW := Px(120);
  ProgressX := Px(20) + StatusW + Px(16);
  ProgressRight := CancelX - Px(16);
  ProgressW := ProgressRight - ProgressX;
  FStatusLabel.SetBounds(Px(20), ClientHeight - Px(38), StatusW, Px(24));
  FProgress.Visible := ProgressW >= Px(80);
  if FProgress.Visible then
    FProgress.SetBounds(ProgressX, ClientHeight - Px(32), ProgressW, Px(6));
  FQueueBtn.SetBounds(QueueX, ClientHeight - Px(43), Px(120), Px(36));
  FCancelBtn.SetBounds(CancelX, ClientHeight - Px(41), Px(32), Px(32));
  FCancelBtn.Visible := FQueue.Busy;
end;

procedure TPowerFTPMainForm.LayoutBody;
var
  BodyTop, BodyBottom, BodyLeft, BodyRight, BodyW, BodyH: Integer;
  Gap, RailW, RailH, PaneW, PaneH, BtnW: Integer;
  Mode: string;
  RailX, RailY, RemoteY, LocalY: Integer;
begin
  Mode := PaneModeNormalize(FSettings.PaneMode);
  BodyLeft := Px(20);
  BodyRight := ClientWidth - Px(20);
  BodyTop := FHeaderHeight + Px(8);
  BodyBottom := ClientHeight - FFooterHeight;
  BodyW := Max(1, BodyRight - BodyLeft);
  BodyH := Max(1, BodyBottom - BodyTop);
  Gap := Px(8);
  FBodyWide := (ClientWidth >= Px(1100)) and (ClientWidth >= ClientHeight);

  if Mode = PaneBoth then
  begin
    FLocalPane.Visible := True;
    FRemotePane.Visible := True;
    if FBodyWide then
    begin
      RailW := Px(112);
      PaneW := (BodyW - RailW - Gap * 2) div 2;
      if PaneW < Px(180) then
        PaneW := Px(180);
      FLocalPane.SetBounds(BodyLeft, BodyTop, PaneW, BodyH);
      RailX := BodyLeft + PaneW + Gap;
      RailY := BodyTop + Px(64);
      FRemotePane.SetBounds(RailX + RailW + Gap, BodyTop, PaneW, BodyH);
      if FRemotePane.Left + FRemotePane.Width > BodyRight then
        FRemotePane.Width := Max(Px(120), BodyRight - FRemotePane.Left);
      FUploadBtn.Visible := True;
      FServeBtn.Visible := True;
      FDownloadBtn.Visible := True;
      FCompareBtn.Visible := True;
      FUploadBtn.SetBounds(RailX, RailY, RailW, Px(56));
      FServeBtn.SetBounds(RailX, RailY + Px(66), RailW, Px(56));
      FDownloadBtn.SetBounds(RailX, RailY + Px(132), RailW, Px(56));
      FCompareBtn.SetBounds(RailX, RailY + Px(198), RailW, Px(56));
      FRailHint.Visible := BodyH >= Px(360);
      if FRailHint.Visible then
        FRailHint.SetBounds(RailX - Px(2), RailY + Px(260), RailW + Px(4), Px(60));
      FUploadBtn.Icon := fiArrowRight;
      FUploadBtn.IconPosition := fipRight;
      FDownloadBtn.Icon := fiArrowLeft;
      FDownloadBtn.IconPosition := fipLeft;
    end
    else
    begin
      RailH := Px(52);
      PaneH := (BodyH - RailH - Gap * 2) div 2;
      if PaneH < Px(110) then
        PaneH := Px(110);
      RemoteY := BodyTop;
      RailY := RemoteY + PaneH + Gap;
      LocalY := RailY + RailH + Gap;
      FRemotePane.SetBounds(BodyLeft, RemoteY, BodyW, PaneH);
      FLocalPane.SetBounds(BodyLeft, LocalY, BodyW, Max(Px(90), BodyBottom - LocalY));
      FUploadBtn.Visible := True;
      FServeBtn.Visible := True;
      FDownloadBtn.Visible := True;
      FCompareBtn.Visible := True;
      BtnW := (BodyW - Gap * 3) div 4;
      FUploadBtn.SetBounds(BodyLeft, RailY, BtnW, RailH);
      FServeBtn.SetBounds(BodyLeft + (BtnW + Gap), RailY, BtnW, RailH);
      FDownloadBtn.SetBounds(BodyLeft + (BtnW + Gap) * 2, RailY, BtnW, RailH);
      FCompareBtn.SetBounds(BodyLeft + (BtnW + Gap) * 3, RailY,
        BodyW - (BtnW + Gap) * 3, RailH);
      FUploadBtn.Icon := fiArrowUp;
      FUploadBtn.IconPosition := fipRight;
      FDownloadBtn.Icon := fiArrowDown;
      FDownloadBtn.IconPosition := fipLeft;
      FRailHint.Visible := False;
    end;
  end
  else
  begin
    FUploadBtn.Visible := False;
    FServeBtn.Visible := False;
    FDownloadBtn.Visible := False;
    FCompareBtn.Visible := False;
    FRailHint.Visible := False;
    if Mode = PaneLocal then
    begin
      FLocalPane.Visible := True;
      FRemotePane.Visible := False;
      FLocalPane.SetBounds(BodyLeft, BodyTop, BodyW, BodyH);
    end
    else
    begin
      FLocalPane.Visible := False;
      FRemotePane.Visible := True;
      FRemotePane.SetBounds(BodyLeft, BodyTop, BodyW, BodyH);
    end;
  end;
  UpdateDropHints;
end;

procedure TPowerFTPMainForm.LayoutAll;
begin
  LayoutHeader;
  LayoutFooter;
  LayoutBody;
  LayoutWaitCard;
  UpdateActionState;
end;

procedure TPowerFTPMainForm.LayoutWaitCard;
var
  Pad, W, H, MsgH: Integer;
  HasCancel: Boolean;
begin
  if FWaitCard = nil then
    Exit;
  Pad := Px(16);
  W := Px(400);
  HasCancel := (FWaitCancelBtn <> nil) and FWaitCancelBtn.Visible;
  if HasCancel then
    H := Px(172)
  else
    H := Px(132);
  if W > ClientWidth - Pad * 2 then
    W := Max(Px(240), ClientWidth - Pad * 2);
  if H > ClientHeight - Pad * 2 then
    H := Max(Px(90), ClientHeight - Pad * 2);
  FWaitCard.SetBounds((ClientWidth - W) div 2, (ClientHeight - H) div 2, W, H);
  if FWaitTitle <> nil then
    FWaitTitle.SetBounds(Px(18), Px(18), W - Px(36), Px(28));
  if HasCancel then
    MsgH := H - Px(108)
  else
    MsgH := H - Px(64);
  if MsgH < Px(28) then
    MsgH := Px(28);
  if FWaitMessage <> nil then
    FWaitMessage.SetBounds(Px(18), Px(54), W - Px(36), MsgH);
  if FWaitCancelBtn <> nil then
    FWaitCancelBtn.SetBounds(W - Px(18) - Px(96), H - Px(18) - Px(32), Px(96), Px(32));
end;

function TPowerFTPMainForm.StatusToneColor(ATone: TStatusTone): TColor;
var
  P: TThemePalette;
begin
  P := Palette;
  case ATone of
    stSuccess: Result := P.Success;
    stBusy: Result := P.Accent;
    stError: Result := P.Danger;
  else
    Result := P.TextMuted;
  end;
end;

function TPowerFTPMainForm.FindSiteById(const AId: string): TSiteProfile;
var
  I: Integer;
begin
  Result := nil;
  if (AId = '') or (FSites = nil) then
    Exit;
  for I := 0 to FSites.Count - 1 do
    if SameText(TSiteProfile(FSites[I]).Id, AId) then
      Exit(TSiteProfile(FSites[I]));
end;

function TPowerFTPMainForm.SiteIndexById(const AId: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  if (AId = '') or (FSites = nil) then
    Exit;
  for I := 0 to FSites.Count - 1 do
    if SameText(TSiteProfile(FSites[I]).Id, AId) then
      Exit(I);
end;

function TPowerFTPMainForm.CurrentSite: TSiteProfile;
begin
  Result := FindSiteById(FCurrentSiteId);
  if (Result = nil) and FConnected and (FConnectedSite <> nil) and
    SameText(FConnectedSite.Id, FCurrentSiteId) then
    Result := FConnectedSite;
end;

procedure TPowerFTPMainForm.SaveSettingsSafe;
begin
  if (FStorage = nil) or (FSettings = nil) then
    Exit;
  try
    FStorage.SaveSettings(FSettings);
  except
    // Persistence errors should not interrupt file operations or connection state.
  end;
end;

procedure TPowerFTPMainForm.SaveWindowSettings;
begin
  if FSettings = nil then
    Exit;
  if WindowState = wsNormal then
  begin
    FSettings.WindowWidth := Width;
    FSettings.WindowHeight := Height;
  end;
  FSettings.Maximized := WindowState = wsMaximized;
end;

procedure TPowerFTPMainForm.SyncCurrentSiteId;
begin
  if FindSiteById(FCurrentSiteId) = nil then
  begin
    if FConnected and (FConnectedSite <> nil) then
      FCurrentSiteId := FConnectedSite.Id
    else if (FSites <> nil) and (FSites.Count > 0) then
      FCurrentSiteId := TSiteProfile(FSites[0]).Id
    else
      FCurrentSiteId := '';
  end;
  FSettings.LastSiteId := FCurrentSiteId;
end;

procedure TPowerFTPMainForm.RefreshStatusLabel;
begin
  if FStatusLabel = nil then
    Exit;
  if FQueue <> nil then
  begin
    if FQueue.Busy then
      Exit;
  end;
  FStatusLabel.Caption := FBaseStatusText;
  FStatusLabel.Font.Color := StatusToneColor(FBaseStatusTone);
end;

procedure TPowerFTPMainForm.SetStatus(const AText: string; ATone: TStatusTone);
begin
  FBaseStatusText := AText;
  FBaseStatusTone := ATone;
  if FStatusLabel <> nil then
    RefreshStatusLabel;
end;

procedure TPowerFTPMainForm.SetWaitMessage(const AMessage: string);
begin
  FBaseStatusText := AMessage;
  FBaseStatusTone := stBusy;
  if FStatusLabel <> nil then
  begin
    FStatusLabel.Caption := AMessage;
    FStatusLabel.Font.Color := StatusToneColor(stBusy);
  end;
  if FWaitMessage <> nil then
    FWaitMessage.Caption := AMessage;
end;

function TPowerFTPMainForm.OperationElapsedText: string;
var
  TotalSeconds: Integer;
begin
  TotalSeconds := Round((Now - FOperationStartedAt) * SecsPerDay);
  if TotalSeconds < 0 then
    TotalSeconds := 0;
  Result := IntToStr(TotalSeconds div 60) + ':' + Format('%.2d', [TotalSeconds mod 60]);
end;

procedure TPowerFTPMainForm.BeginOperation(const AMessage: string; ACanCancel: Boolean);
begin
  if FOperationBusy then
    Exit;
  FOperationBusy := True;
  FOperationStartedAt := Now;
  SetWaitMessage(AMessage);
  if FWaitCancelBtn <> nil then
  begin
    FWaitCancelBtn.Visible := ACanCancel;
    FWaitCancelBtn.Enabled := ACanCancel;
  end;
  if FStatusLabel <> nil then
    FStatusLabel.Repaint;
  if FWaitCard <> nil then
  begin
    LayoutWaitCard;
    FWaitCard.Visible := True;
    FWaitCard.BringToFront;
  end;
  LockUiForOperation;
  Screen.Cursor := crHourGlass;
  Application.ProcessMessages;
end;

procedure TPowerFTPMainForm.EndOperation;
begin
  if not FOperationBusy then
    Exit;
  FOperationBusy := False;
  if FWaitCancelBtn <> nil then
    FWaitCancelBtn.Visible := False;
  if FWaitCard <> nil then
    FWaitCard.Visible := False;
  UnlockUiAfterOperation;
  Screen.Cursor := crDefault;
  if FStatusLabel <> nil then
    FStatusLabel.Repaint;
end;

procedure TPowerFTPMainForm.UpdatePermissionProgress(AWorker: TThread);
var
  Worker: TPremissionWorker;
  Processed: Integer;
  Cancelled: Boolean;
  Msg: string;
begin
  if AWorker = nil then
    Exit;
  Worker := TPremissionWorker(AWorker);
  Worker.GetProgress(Processed, Cancelled);
  if Cancelled then
    Msg := 'Cancelling... waiting for the current server command. Please wait.'
  else if Worker.Recursive then
    Msg := 'Setting permissions (recursive)... ' + IntToStr(Processed) +
      ' processed (' + OperationElapsedText + ').'
  else
    Msg := 'Setting permissions... ' + IntToStr(Processed) +
      ' processed (' + OperationElapsedText + ').';
  SetWaitMessage(Msg);
end;

procedure TPowerFTPMainForm.UpdateDeleteProgress(AWorker: TThread);
var
  Worker: TDeleteWorker;
  Processed: Integer;
  Cancelled: Boolean;
  Msg, Side: string;
begin
  if AWorker = nil then
    Exit;
  Worker := TDeleteWorker(AWorker);
  Worker.GetProgress(Processed, Cancelled);
  if Cancelled then
  begin
    if Worker.IsLocal then
      Msg := 'Cancelling... Please wait.'
    else
      Msg := 'Cancelling... waiting for the current server command. Please wait.';
  end
  else
  begin
    if Worker.IsLocal then
      Side := 'local'
    else
      Side := 'remote';
    Msg := 'Deleting ' + Side + ' items... ' + IntToStr(Processed) +
      ' removed (' + OperationElapsedText + ').';
  end;
  SetWaitMessage(Msg);
end;

procedure TPowerFTPMainForm.UpdateDuplicateProgress(AWorker: TThread);
var
  Worker: TDuplicateWorker;
  Processed: Integer;
  Cancelled: Boolean;
  Msg: string;
begin
  if AWorker = nil then
    Exit;
  Worker := TDuplicateWorker(AWorker);
  Worker.GetProgress(Processed, Cancelled);
  if Cancelled then
  begin
    if Worker.IsLocal then
      Msg := 'Cancelling... Please wait.'
    else
      Msg := 'Cancelling... waiting for the current server command. Please wait.';
  end
  else if Worker.IsLocal then
    Msg := 'Duplicating local item... (' + OperationElapsedText + ').'
  else if Processed = 1 then
    Msg := 'Duplicating remote item... 1 item copied (' + OperationElapsedText + ').'
  else
    Msg := 'Duplicating remote item... ' + IntToStr(Processed) +
      ' items copied (' + OperationElapsedText + ').';
  SetWaitMessage(Msg);
end;

procedure TPowerFTPMainForm.UpdateLocalTransferProgress(AWorker: TThread);
var
  Worker: TLocalTransferWorker;
  Processed: Integer;
  Verb, Msg: string;
begin
  if AWorker = nil then
    Exit;
  Worker := TLocalTransferWorker(AWorker);
  Worker.GetProgress(Processed);
  if Worker.MoveMode then
    Verb := 'Moving'
  else
    Verb := 'Copying';
  Msg := Verb + ' local items... ' + IntToStr(Processed) + ' of ' +
    IntToStr(Worker.SourceCount) + ' processed (' + OperationElapsedText + ').';
  SetWaitMessage(Msg);
end;

procedure TPowerFTPMainForm.UpdateZipProgress(AWorker: TThread);
var
  Worker: TZipWorker;
  CurrentFile, Msg: string;
  Percent: Double;
  Done, Total: Integer;
  Cancelled: Boolean;
begin
  if AWorker = nil then
    Exit;
  Worker := TZipWorker(AWorker);
  Worker.GetProgress(CurrentFile, Percent, Done, Total, Cancelled);
  if Cancelled then
    Msg := 'Cancelling ZIP creation... Please wait.'
  else if Total = 0 then
    Msg := 'Preparing ZIP... (' + OperationElapsedText + ').'
  else if CurrentFile <> '' then
    Msg := 'Creating ZIP... ' + CurrentFile + ' ' + IntToStr(Round(Percent)) +
      '% (' + IntToStr(Done) + ' of ' + IntToStr(Total) + ' items, ' +
      OperationElapsedText + ').'
  else
    Msg := 'Creating ZIP... ' + IntToStr(Done) + ' of ' + IntToStr(Total) +
      ' items (' + OperationElapsedText + ').';
  SetWaitMessage(Msg);
end;

procedure TPowerFTPMainForm.UpdatePropertiesProgress(AWorker: TThread);
var
  Worker: TPropertiesWorker;
  Processed: Integer;
  Cancelled: Boolean;
  CountText, Msg: string;
begin
  if AWorker = nil then
    Exit;
  Worker := TPropertiesWorker(AWorker);
  Worker.GetProgress(Processed, Cancelled);
  if Cancelled then
    Msg := 'Cancelling... waiting for the current server command. Please wait.'
  else
  begin
    if Processed = 1 then
      CountText := '1 item scanned'
    else
      CountText := IntToStr(Processed) + ' items scanned';
    Msg := 'Reading properties... ' + CountText + ' (' + OperationElapsedText + ').';
  end;
  SetWaitMessage(Msg);
end;

procedure TPowerFTPMainForm.CancelWaitClicked(Sender: TObject);
var
  PermissionWorker: TPremissionWorker;
  DeleteWorker: TDeleteWorker;
  DuplicateWorker: TDuplicateWorker;
  ZipWorker: TZipWorker;
  PropertiesWorker: TPropertiesWorker;
begin
  if FPermissionThread <> nil then
  begin
    PermissionWorker := TPremissionWorker(FPermissionThread);
    if PermissionWorker.Finished then
      Exit;
    PermissionWorker.RequestCancel;
    if FWaitCancelBtn <> nil then
      FWaitCancelBtn.Enabled := False;
    SetWaitMessage('Cancelling... waiting for the current server command. Please wait.');
    Exit;
  end;
  if FDeleteThread <> nil then
  begin
    DeleteWorker := TDeleteWorker(FDeleteThread);
    if DeleteWorker.Finished then
      Exit;
    DeleteWorker.RequestCancel;
    if FWaitCancelBtn <> nil then
      FWaitCancelBtn.Enabled := False;
    if DeleteWorker.IsLocal then
      SetWaitMessage('Cancelling... Please wait.')
    else
      SetWaitMessage('Cancelling... waiting for the current server command. Please wait.');
    Exit;
  end;
  if FDuplicateThread <> nil then
  begin
    DuplicateWorker := TDuplicateWorker(FDuplicateThread);
    if DuplicateWorker.Finished then
      Exit;
    DuplicateWorker.RequestCancel;
    if FWaitCancelBtn <> nil then
      FWaitCancelBtn.Enabled := False;
    if DuplicateWorker.IsLocal then
      SetWaitMessage('Cancelling... Please wait.')
    else
      SetWaitMessage('Cancelling... waiting for the current server command. Please wait.');
    Exit;
  end;
  if FZipThread <> nil then
  begin
    ZipWorker := TZipWorker(FZipThread);
    if ZipWorker.Finished then
      Exit;
    ZipWorker.RequestCancel;
    if FWaitCancelBtn <> nil then
      FWaitCancelBtn.Enabled := False;
    SetWaitMessage('Cancelling ZIP creation... waiting for the current file. Please wait.');
    Exit;
  end;
  if FPropertiesThread <> nil then
  begin
    PropertiesWorker := TPropertiesWorker(FPropertiesThread);
    if PropertiesWorker.Finished then
      Exit;
    PropertiesWorker.RequestCancel;
    if FWaitCancelBtn <> nil then
      FWaitCancelBtn.Enabled := False;
    SetWaitMessage('Cancelling... waiting for the current server command. Please wait.');
  end;
end;

function TPowerFTPMainForm.ReconnectRemoteClient: Boolean;
var
  Site: TSiteProfile;
  Client: TFTPClient;
begin
  Result := False;
  if (not FConnected) or (FConnectedSite = nil) then
    Exit;
  Site := FConnectedSite.Clone;
  Client := nil;
  try
    Client := TFTPClient.Create(Site);
    Client.TimeoutMs := 30000;
    try
      Result := Client.Connect;
    except
      Result := False;
    end;
    if not Result then
      Exit;
    if FRemoteClient <> nil then
    begin
      try
        FRemoteClient.Abort;
      except
      end;
      FreeAndNil(FRemoteClient);
    end;
    FRemoteClient := Client;
    Client := nil;
    Result := True;
  finally
    Client.Free;
    Site.Free;
  end;
end;

procedure TPowerFTPMainForm.RefreshRemoteAfterOperation;
begin
  if not FConnected then
    Exit;
  if not ReconnectRemoteClient then
  begin
    ShowErrorDialog('Could not reconnect',
      'The background operation finished, but the remote folder connection could not be restored. Reconnect and try again.');
    Exit;
  end;
  LoadRemote(FRemotePath, False, False);
end;

procedure TPowerFTPMainForm.LockUiForOperation;
begin
  AllowDropFiles := False;
  if FSiteBtn <> nil then FSiteBtn.Enabled := False;
  if FConnectBtn <> nil then FConnectBtn.Enabled := False;
  if FSitesBtn <> nil then FSitesBtn.Enabled := False;
  if FExportBtn <> nil then FExportBtn.Enabled := False;
  if FHiddenToggle <> nil then FHiddenToggle.Enabled := False;
  if FPanesBtn <> nil then FPanesBtn.Enabled := False;
  if FThemeSeg <> nil then FThemeSeg.Enabled := False;
  if FSettingsBtn <> nil then FSettingsBtn.Enabled := False;
  if FUploadBtn <> nil then FUploadBtn.Enabled := False;
  if FServeBtn <> nil then FServeBtn.Enabled := False;
  if FDownloadBtn <> nil then FDownloadBtn.Enabled := False;
  if FCompareBtn <> nil then FCompareBtn.Enabled := False;
  if FQueueBtn <> nil then FQueueBtn.Enabled := False;
  if FCancelBtn <> nil then FCancelBtn.Enabled := False;
  if FLocalPane <> nil then FLocalPane.Enabled := False;
  if FRemotePane <> nil then FRemotePane.Enabled := False;
end;

procedure TPowerFTPMainForm.UnlockUiAfterOperation;
begin
  AllowDropFiles := True;
  if FConnectBtn <> nil then FConnectBtn.Enabled := True;
  if FSitesBtn <> nil then FSitesBtn.Enabled := True;
  if FExportBtn <> nil then FExportBtn.Enabled := True;
  if FHiddenToggle <> nil then FHiddenToggle.Enabled := True;
  if FPanesBtn <> nil then FPanesBtn.Enabled := True;
  if FThemeSeg <> nil then FThemeSeg.Enabled := True;
  if FSettingsBtn <> nil then FSettingsBtn.Enabled := True;
  if FLocalPane <> nil then FLocalPane.Enabled := True;
  if FRemotePane <> nil then FRemotePane.Enabled := True;
  UpdateServerState;
  UpdateHeader;
  UpdateActionState;
end;

procedure TPowerFTPMainForm.StartDeleteWorker(AWorker: TThread; const AMessage: string);
begin
  if AWorker = nil then
    Exit;
  BeginOperation(AMessage, True);
  FDeleteThread := AWorker;
  try
    AWorker.Start;
  except
    FDeleteThread := nil;
    AWorker.Free;
    EndOperation;
    raise;
  end;
end;

procedure TPowerFTPMainForm.CheckDeleteFinished;
var
  Worker: TDeleteWorker;
  Errors: TStringList;
  WasLocal: Boolean;
  Processed: Integer;
  Cancelled: Boolean;
  ErrorTitle, ErrorStatus, SuccessStatus: string;
  Side: string;
begin
  if FDeleteThread = nil then
    Exit;
  Worker := TDeleteWorker(FDeleteThread);
  if not Worker.Finished then
  begin
    UpdateDeleteProgress(FDeleteThread);
    Exit;
  end;
  FDeleteThread := nil;
  Worker.WaitFor;
  WasLocal := Worker.IsLocal;
  Worker.GetProgress(Processed, Cancelled);
  Errors := Worker.TakeErrors;
  Worker.Free;
  EndOperation;
  try
    if WasLocal then
    begin
      LoadLocal(FLocalPath, False, False, False);
      if FLocalPane.Visible then
        FLocalPane.FocusList;
      ErrorTitle := 'Could not delete every local item';
      ErrorStatus := 'Some local items could not be deleted.';
      SuccessStatus := 'Deleted local items.';
    end
    else
    begin
      RefreshRemoteAfterOperation;
      if FRemotePane.Visible then
        FRemotePane.FocusList;
      ErrorTitle := 'Could not delete every remote item';
      ErrorStatus := 'Some remote items could not be deleted.';
      SuccessStatus := 'Deleted remote items.';
    end;
    if WasLocal then
      Side := 'local'
    else
      Side := 'remote';
    if Cancelled then
    begin
      if Processed = 0 then
        SetStatus('Deletion cancelled.', stNormal)
      else if Processed = 1 then
        SetStatus('Deletion cancelled after removing 1 ' + Side + ' item.', stNormal)
      else
        SetStatus('Deletion cancelled after removing ' + IntToStr(Processed) +
          ' ' + Side + ' items.', stNormal);
    end
    else if Errors.Count > 0 then
    begin
      ShowErrorDialog(ErrorTitle, FailureText(Errors));
      SetStatus(ErrorStatus, stError);
    end
    else
      SetStatus(SuccessStatus, stSuccess);
  finally
    Errors.Free;
  end;
end;

procedure TPowerFTPMainForm.StartDuplicateWorker(AWorker: TThread;
  const AMessage: string; ACanCancel: Boolean);
begin
  if AWorker = nil then
    Exit;
  BeginOperation(AMessage, ACanCancel);
  FDuplicateThread := AWorker;
  try
    AWorker.Start;
  except
    FDuplicateThread := nil;
    AWorker.Free;
    EndOperation;
    raise;
  end;
end;

procedure TPowerFTPMainForm.CheckDuplicateFinished;
var
  Worker: TDuplicateWorker;
  Errors: TStringList;
  WasLocal: Boolean;
  Processed: Integer;
  Cancelled: Boolean;
  TargetName: string;
begin
  if FDuplicateThread = nil then
    Exit;
  Worker := TDuplicateWorker(FDuplicateThread);
  if not Worker.Finished then
  begin
    UpdateDuplicateProgress(FDuplicateThread);
    Exit;
  end;
  FDuplicateThread := nil;
  Worker.WaitFor;
  WasLocal := Worker.IsLocal;
  Worker.GetProgress(Processed, Cancelled);
  Errors := Worker.TakeErrors;
  TargetName := ExtractFileName(ExcludeTrailingPathDelimiter(Worker.TargetPath));
  Worker.Free;
  EndOperation;
  try
    if WasLocal then
    begin
      LoadLocal(FLocalPath, False, False, False);
      if FLocalPane.Visible then
        FLocalPane.FocusList;
    end
    else
    begin
      LoadRemote(FRemotePath, False, False);
      if FRemotePane.Visible then
        FRemotePane.FocusList;
    end;
    if Cancelled then
      SetStatus('Duplication cancelled.', stNormal)
    else if Errors.Count > 0 then
    begin
      if Errors.Count = 1 then
        ShowErrorDialog('Could not duplicate item', Errors[0])
      else
        ShowErrorDialog('Could not duplicate item',
          Errors[0] + LineEnding + LineEnding + '... and ' +
          IntToStr(Errors.Count - 1) + ' more error(s).');
      SetStatus('Could not duplicate the item.', stError);
    end
    else
      SetStatus('Duplicated item as "' + TargetName + '".', stSuccess);
  finally
    Errors.Free;
  end;
end;

procedure TPowerFTPMainForm.StartLocalTransferWorker(AWorker: TThread;
  const AMessage: string);
begin
  if AWorker = nil then
    Exit;
  BeginOperation(AMessage, False);
  FLocalTransferThread := AWorker;
  try
    AWorker.Start;
  except
    FLocalTransferThread := nil;
    AWorker.Free;
    EndOperation;
    raise;
  end;
end;

procedure TPowerFTPMainForm.CheckLocalTransferFinished;
var
  Worker: TLocalTransferWorker;
  Errors: TStringList;
  Moved: Boolean;
  Processed: Integer;
  ErrorTitle, ErrorText: string;
begin
  if FLocalTransferThread = nil then
    Exit;
  Worker := TLocalTransferWorker(FLocalTransferThread);
  if not Worker.Finished then
  begin
    UpdateLocalTransferProgress(FLocalTransferThread);
    Exit;
  end;
  FLocalTransferThread := nil;
  Worker.WaitFor;
  Moved := Worker.MoveMode;
  Worker.GetProgress(Processed);
  Errors := Worker.TakeErrors;
  Worker.Free;
  EndOperation;
  try
    LoadLocal(FLocalPath, False, False, False);
    if FLocalPane.Visible then
      FLocalPane.FocusList;
    if Errors.Count > 0 then
    begin
      if Moved then
        ErrorTitle := 'Some local items could not be moved'
      else
        ErrorTitle := 'Some local items could not be copied';
      if Errors.Count = 1 then
        ErrorText := Errors[0]
      else
        ErrorText := Errors[0] + LineEnding + LineEnding + '... and ' +
          IntToStr(Errors.Count - 1) + ' more error(s).';
      ShowErrorDialog(ErrorTitle, ErrorText);
      if Moved then
        SetStatus('Some local items could not be moved.', stError)
      else
        SetStatus('Some local items could not be copied.', stError);
    end
    else if Moved then
    begin
      if Processed = 1 then
        SetStatus('Moved 1 local item.', stSuccess)
      else
        SetStatus('Moved ' + IntToStr(Processed) + ' local items.', stSuccess);
    end
    else
    begin
      if Processed = 1 then
        SetStatus('Copied 1 local item.', stSuccess)
      else
        SetStatus('Copied ' + IntToStr(Processed) + ' local items.', stSuccess);
    end;
  finally
    Errors.Free;
  end;
end;

procedure TPowerFTPMainForm.StartZipWorker(AWorker: TThread; const AMessage: string);
begin
  if AWorker = nil then
    Exit;
  BeginOperation(AMessage, True);
  FZipThread := AWorker;
  try
    AWorker.Start;
  except
    FZipThread := nil;
    AWorker.Free;
    EndOperation;
    raise;
  end;
end;

procedure TPowerFTPMainForm.CheckZipFinished;
var
  Worker: TZipWorker;
  Errors: TStringList;
  CurrentFile, ErrorTitle, ErrorText, TargetName: string;
  Percent: Double;
  Done, Total: Integer;
  Cancelled, Completed: Boolean;
begin
  if FZipThread = nil then
    Exit;
  Worker := TZipWorker(FZipThread);
  if not Worker.Finished then
  begin
    UpdateZipProgress(FZipThread);
    Exit;
  end;
  FZipThread := nil;
  Worker.WaitFor;
  Worker.GetProgress(CurrentFile, Percent, Done, Total, Cancelled);
  Errors := Worker.TakeErrors;
  TargetName := ExtractFileName(Worker.TargetPath);
  Completed := Worker.Completed;
  Worker.Free;
  EndOperation;
  try
    LoadLocal(FLocalPath, False, False, False);
    if FLocalPane.Visible then
      FLocalPane.FocusList;
    if Cancelled then
      SetStatus('ZIP creation cancelled.', stNormal)
    else if Errors.Count > 0 then
    begin
      if Completed then
        ErrorTitle := 'ZIP created with some skipped items'
      else
        ErrorTitle := 'Could not create the ZIP';
      if Errors.Count = 1 then
        ErrorText := Errors[0]
      else
        ErrorText := Errors[0] + LineEnding + LineEnding + '... and ' +
          IntToStr(Errors.Count - 1) + ' more error(s).';
      ShowErrorDialog(ErrorTitle, ErrorText);
      if Completed then
        SetStatus('ZIP created, but some items were skipped.', stError)
      else
        SetStatus('Could not create the ZIP.', stError);
    end
    else if Completed then
      SetStatus('Created "' + TargetName + '".', stSuccess)
    else
      SetStatus('Could not create the ZIP.', stError);
  finally
    Errors.Free;
  end;
end;

procedure TPowerFTPMainForm.StartPropertiesWorker(AWorker: TThread; const AMessage: string);
begin
  if AWorker = nil then
    Exit;
  BeginOperation(AMessage, True);
  FPropertiesThread := AWorker;
  try
    AWorker.Start;
  except
    FPropertiesThread := nil;
    AWorker.Free;
    EndOperation;
    raise;
  end;
end;

procedure TPowerFTPMainForm.CheckPropertiesFinished;
var
  Worker: TPropertiesWorker;
  Lines: TStringList;
  Subtitle: string;
  Processed: Integer;
  Cancelled, WasLocal: Boolean;
begin
  if FPropertiesThread = nil then
    Exit;
  Worker := TPropertiesWorker(FPropertiesThread);
  if not Worker.Finished then
  begin
    UpdatePropertiesProgress(FPropertiesThread);
    Exit;
  end;
  FPropertiesThread := nil;
  Worker.WaitFor;
  WasLocal := Worker.IsLocal;
  Worker.GetProgress(Processed, Cancelled);
  if Cancelled then
  begin
    Worker.Free;
    EndOperation;
    SetStatus('Properties cancelled.', stNormal);
    if (not WasLocal) and FConnected and (FConnectedSite <> nil) then
      ReconnectRemoteClient;
    if WasLocal then
      FLocalPane.FocusList
    else if FRemotePane.Visible then
      FRemotePane.FocusList;
    Exit;
  end;
  Lines := Worker.BuildProperties;
  Subtitle := Worker.SelectionSubtitle;
  Worker.Free;
  EndOperation;
  if FPropertiesReturnText <> '' then
    SetStatus(FPropertiesReturnText, FPropertiesReturnTone)
  else
    SetStatus('Ready.', stNormal);
  try
    PropertiesDialog(Subtitle, Lines);
  finally
    Lines.Free;
  end;
  if (not WasLocal) and FConnected and (FConnectedSite <> nil) then
    ReconnectRemoteClient;
  if WasLocal then
    FLocalPane.FocusList
  else if FRemotePane.Visible then
    FRemotePane.FocusList;
end;

procedure TPowerFTPMainForm.StartPermissionWorker(AWorker: TThread; const AMessage: string);
begin
  if AWorker = nil then
    Exit;
  BeginOperation(AMessage, True);
  FPermissionThread := AWorker;
  try
    AWorker.Start;
  except
    FPermissionThread := nil;
    AWorker.Free;
    EndOperation;
    raise;
  end;
end;

procedure TPowerFTPMainForm.CheckPermissionsFinished;
var
  Worker: TPremissionWorker;
  Errors: TStringList;
  ChangedCount: Integer;
  Processed: Integer;
  Cancelled: Boolean;
begin
  if FPermissionThread = nil then
    Exit;
  Worker := TPremissionWorker(FPermissionThread);
  if not Worker.Finished then
  begin
    UpdatePermissionProgress(FPermissionThread);
    Exit;
  end;
  FPermissionThread := nil;
  Worker.WaitFor;
  ChangedCount := Worker.ChangedCount;
  Worker.GetProgress(Processed, Cancelled);
  Errors := Worker.TakeErrors;
  Worker.Free;
  EndOperation;
  try
    RefreshRemoteAfterOperation;
    if FRemotePane.Visible then
      FRemotePane.FocusList;
    if Cancelled then
    begin
      if Processed = 0 then
        SetStatus('Permission change cancelled.', stNormal)
      else if Processed = 1 then
        SetStatus('Permission change cancelled after processing 1 remote item.', stNormal)
      else
        SetStatus('Permission change cancelled after processing ' + IntToStr(Processed) +
          ' remote items.', stNormal);
    end
    else if Errors.Count > 0 then
    begin
      ShowErrorDialog('Could not change every permission', PermissionFailureText(Errors));
      SetStatus('Some permissions could not be changed.', stError);
    end
    else if ChangedCount = 1 then
      SetStatus('Changed permissions on 1 remote item.', stSuccess)
    else if ChangedCount > 1 then
      SetStatus('Changed permissions on ' + IntToStr(ChangedCount) + ' remote items.', stSuccess)
    else
      SetStatus('No permissions were changed.', stNormal);
  finally
    Errors.Free;
  end;
end;

procedure TPowerFTPMainForm.StartUpdateCheck;
var
  Worker: TMainUpdateCheckWorker;
begin
  if FUpdateCheckThread <> nil then
    Exit;
  Worker := TMainUpdateCheckWorker.Create(True);
  Worker.Release := nil;
  Worker.Error := '';
  try
    Worker.Start;
  except
    Worker.Free;
    raise;
  end;
  FUpdateCheckThread := Worker;
end;

procedure TPowerFTPMainForm.CheckUpdateFinished;
var
  Worker: TMainUpdateCheckWorker;
  NewRelease: TReleaseInfo;
begin
  if FUpdateCheckThread <> nil then
  begin
    if not FUpdateCheckThread.Finished then
      Exit;
    Worker := TMainUpdateCheckWorker(FUpdateCheckThread);
    FUpdateCheckThread := nil;
    Worker.WaitFor;
    NewRelease := Worker.Release;
    Worker.Release := nil;
    Worker.Free;
    if NewRelease <> nil then
    begin
      if CompareVersions(NewRelease.Version, PowerFTPVersion) > 0 then
      begin
        FAvailableUpdate.Free;
        FAvailableUpdate := NewRelease;
        if not FClosing then
          SetStatus('PowerFTP ' + NewRelease.Version +
            ' is available from GitHub.', stSuccess);
      end
      else
        NewRelease.Free;
    end;
  end;

  if (FAvailableUpdate <> nil) and (not FUpdatePromptHandled) and
    (Screen <> nil) and (Screen.ActiveForm = Self) then
  begin
    NewRelease := FAvailableUpdate;
    FAvailableUpdate := nil;
    ShowUpdateDialog(NewRelease,
      (not FOperationBusy) and ((FQueue = nil) or not FQueue.Busy));
  end;
end;

procedure TPowerFTPMainForm.ShowUpdateDialog(AInitialRelease: TReleaseInfo;
  ACanInstall: Boolean);
var
  InstallStarted: Boolean;
begin
  FUpdatePromptHandled := True;
  RunUpdateDialog(Self, AInitialRelease, ACanInstall, InstallStarted);
  if InstallStarted then
    Close;
end;

procedure TPowerFTPMainForm.UpdateHeader;
var
  Site: TSiteProfile;
begin
  if FSiteBtn = nil then
    Exit;
  Site := CurrentSite;
  if Site <> nil then
    FSiteBtn.Caption := Site.Name
  else
    FSiteBtn.Caption := 'Add a site';
  FSiteBtn.Enabled := not FConnected;
  if FConnected then
  begin
    FConnectBtn.Caption := 'Disconnect';
    FConnectBtn.ButtonStyle := fbsSecondary;
    FConnectBtn.Icon := fiClose;
  end
  else
  begin
    FConnectBtn.Caption := 'Connect';
    FConnectBtn.ButtonStyle := fbsPrimary;
    FConnectBtn.Icon := fiNone;
  end;
  FHiddenToggle.Checked := FSettings.ShowHiddenFiles;
  FPanesBtn.Caption := PaneModeDisplayName(FSettings.PaneMode);
  UpdateActionState;
end;

procedure TPowerFTPMainForm.UpdateActionState;
var
  BothMode: Boolean;
begin
  if FUploadBtn = nil then
    Exit;
  BothMode := PaneModeNormalize(FSettings.PaneMode) = PaneBoth;
  FUploadBtn.Enabled := FConnected and BothMode;
  FDownloadBtn.Enabled := FConnected and BothMode;
  FCompareBtn.Enabled := FConnected and BothMode;
  FServeBtn.Enabled := BothMode;
  FSiteBtn.Enabled := not FConnected;
  FQueueBtn.Enabled := FQueue <> nil;
  FCancelBtn.Enabled := FQueue <> nil;
end;

procedure TPowerFTPMainForm.UpdateServerState;
var
  IsRunning: Boolean;
begin
  if FServeBtn = nil then
    Exit;
  IsRunning := (FServerForm <> nil) and FServerForm.ServerRunning;
  if IsRunning then
  begin
    FServeBtn.Caption := 'Serving';
    FServeBtn.ButtonStyle := fbsAccentSoft;
    FServeBtn.Icon := fiServe;
  end
  else
  begin
    FServeBtn.Caption := 'Serve';
    FServeBtn.ButtonStyle := fbsSecondary;
    FServeBtn.Icon := fiServe;
  end;
end;

procedure TPowerFTPMainForm.UpdateDropHints;
begin
  if FLocalPane <> nil then
    FLocalPane.SetDropHintText('Drop files here to copy');
  if FRemotePane <> nil then
    FRemotePane.SetDropHintText('Drop files here to upload');
end;

procedure TPowerFTPMainForm.SetPaneMode(const AMode: string; Persist: Boolean);
var
  NewMode: string;
begin
  NewMode := PaneModeNormalize(AMode);
  if FSettings.PaneMode = NewMode then
    ; // still refresh visibility and layout
  FSettings.PaneMode := NewMode;
  FSettings.ShowRemotePane := NewMode <> PaneLocal;
  if FSiteBtn <> nil then
    FPanesBtn.Caption := PaneModeDisplayName(NewMode);
  if Persist then
    SaveSettingsSafe;
  LayoutAll;
end;


procedure TPowerFTPMainForm.NewSiteFlow;
var
  NewSite: TSiteProfile;
  Names: TStringList;
  I: Integer;
  Err: string;
begin
  if FConnected then
    Exit;
  NewSite := nil;
  if not SiteEditorDialog(Self, nil, NewSite) then
    Exit;
  Names := TStringList.Create;
  try
    Names.CaseSensitive := False;
    for I := 0 to FSites.Count - 1 do
      Names.Add(TSiteProfile(FSites[I]).Name);
    NewSite.Name := MakeUniqueName(NewSite.Name, Names);
  finally
    Names.Free;
  end;
  FSites.Add(NewSite);
  try
    FStorage.SaveSites(FSites);
  except
    on E: Exception do
    begin
      FSites.Delete(FSites.IndexOf(NewSite));
      NewSite.Free;
      ShowErrorDialog('Could not save site', E.Message);
      Exit;
    end;
  end;
  FCurrentSiteId := NewSite.Id;
  FSettings.LastSiteId := FCurrentSiteId;
  SaveSettingsSafe;
  UpdateHeader;
  SetStatus('Selected site: ' + NewSite.Name, stNormal);
end;

procedure TPowerFTPMainForm.SiteClicked(Sender: TObject);
var
  I: Integer;
  P: TPoint;
  Site: TSiteProfile;
begin
  if FConnected then
    Exit;
  FSiteMenu.ClearItems;
  for I := 0 to FSites.Count - 1 do
  begin
    Site := TSiteProfile(FSites[I]);
    FSiteMenu.AddItem(Site.Name, CmdSiteBase + I, '', SameText(Site.Id, FCurrentSiteId), True);
  end;
  if FSites.Count > 0 then
    FSiteMenu.AddSeparator;
  FSiteMenu.AddItem('New site...', CmdSiteNew);
  FSiteMenu.AddItem('Manage saved sites', CmdSiteManage);
  P := FSiteBtn.ClientToScreen(Point(0, FSiteBtn.Height));
  FSiteMenu.ShowAt(P.X, P.Y + Px(2));
end;

procedure TPowerFTPMainForm.SiteMenuChosen(Command: Integer);
var
  I: Integer;
  Site: TSiteProfile;
begin
  if Command = CmdSiteNew then
  begin
    NewSiteFlow;
    Exit;
  end;
  if Command = CmdSiteManage then
  begin
    OpenSiteManager(False);
    Exit;
  end;
  I := Command - CmdSiteBase;
  if (I < 0) or (I >= FSites.Count) or FConnected then
    Exit;
  Site := TSiteProfile(FSites[I]);
  FCurrentSiteId := Site.Id;
  FSettings.LastSiteId := FCurrentSiteId;
  SaveSettingsSafe;
  UpdateHeader;
  SetStatus('Selected site: ' + Site.Name, stNormal);
end;

procedure TPowerFTPMainForm.OpenSiteManager(StartNew: Boolean);
var
  WasConnected: Boolean;
  ActiveId: string;
  DialogOk: Boolean;
  Site: TSiteProfile;
begin
  if StartNew then
  begin
    NewSiteFlow;
    Exit;
  end;
  WasConnected := FConnected;
  if FConnectedSite <> nil then
    ActiveId := FConnectedSite.Id
  else
    ActiveId := '';
  DialogOk := SitesManagerDialog(Self, FSites, FStorage, FCurrentSiteId);
  if WasConnected and (ActiveId <> '') and (not SameText(FCurrentSiteId, ActiveId)) then
  begin
    if DialogOk then
      ShowInfoDialog('Still connected', 'Disconnect from the current site before switching to another saved site.');
    FCurrentSiteId := ActiveId;
    FSettings.LastSiteId := ActiveId;
  end;
  SyncCurrentSiteId;
  SaveSettingsSafe;
  UpdateHeader;
  Site := CurrentSite;
  if (not WasConnected) and DialogOk and (Site <> nil) then
    SetStatus('Selected site: ' + Site.Name, stNormal);
end;

procedure TPowerFTPMainForm.ConnectClicked(Sender: TObject);
begin
  if FConnected then
  begin
    if (FQueue <> nil) and FQueue.Busy then
    begin
      ShowInfoDialog('Transfers are running', 'Wait for the queue to finish, or cancel the current transfer before disconnecting.');
      Exit;
    end;
    DisconnectCurrent;
    SetStatus('Disconnected.', stNormal);
    SaveSettingsSafe;
    Exit;
  end;
  ConnectCurrentSite;
end;

procedure TPowerFTPMainForm.ConnectCurrentSite;
var
  Site, ConnectedSite: TSiteProfile;
  Client: TFTPClient;
  Ok: Boolean;
  Err: string;
begin
  if FConnected then
    Exit;
  if CurrentSite = nil then
  begin
    if FSites.Count = 0 then
      OpenSiteManager(True)
    else
      OpenSiteManager(False);
    if CurrentSite = nil then
      Exit;
  end;
  if PaneModeNormalize(FSettings.PaneMode) = PaneLocal then
    SetPaneMode(PaneBoth, True);
  Site := CurrentSite.Clone;
  Client := nil;
  Ok := False;
  Err := '';
  try
    Client := TFTPClient.Create(Site);
    Client.TimeoutMs := 30000;
    SetStatus('Connecting to ' + Site.Host + '...', stBusy);
    Application.ProcessMessages;
    Screen.Cursor := crHourGlass;
    try
      Ok := Client.Connect;
      Err := Client.LastError;
    finally
      Screen.Cursor := crDefault;
    end;
    if not Ok then
    begin
      Client.Free;
      Client := nil;
      Site.Free;
      Site := nil;
      SetStatus('Connection failed.', stError);
      UpdateHeader;
      ShowErrorDialog('Could not connect', Err);
      Exit;
    end;
    ConnectedSite := Site;
    Site := nil;
    FRemoteClient := Client;
    Client := nil;
    FConnected := True;
    FConnectedSite := ConnectedSite;
    FRemotePath := FRemoteClient.CurrentPath;
    if FRemotePath = '' then
      FRemotePath := RemoteNormalizeDirectory(FConnectedSite.RemotePath);
    FSettings.LastSiteId := FConnectedSite.Id;
    SaveSettingsSafe;
    UpdateHeader;
    LoadRemote(FRemotePath, True, False);
    SetStatus('Connected to ' + FConnectedSite.EndpointLabel + ' over ' + FConnectedSite.ProtocolLabel, stSuccess);
    if DirectoryExists(FConnectedSite.LocalPath) then
      LoadLocal(FConnectedSite.LocalPath, True, False, True);
    if Err <> '' then
      SetStatus(Err, stError);
    if FRemotePane.Visible then
      FRemotePane.FocusList;
  finally
    Client.Free;
    Site.Free;
  end;
end;

procedure TPowerFTPMainForm.DisconnectCurrent;
begin
  if FRemoteClient <> nil then
  begin
    try
      FRemoteClient.Disconnect;
    except
    end;
    FreeAndNil(FRemoteClient);
  end;
  FConnected := False;
  FreeAndNil(FConnectedSite);
  FRemotePath := '/';
  if FRemotePane <> nil then
    FRemotePane.SetDisconnected;
  UpdateHeader;
  if (not FClosing) and (FStatusLabel <> nil) then
    SetStatus('Disconnected.', stNormal);
end;

procedure TPowerFTPMainForm.SitesClicked(Sender: TObject);
begin
  OpenSiteManager(False);
end;

procedure TPowerFTPMainForm.ExportClicked(Sender: TObject);
var
  IncludePasswords: Boolean;
  Dlg: TSaveDialog;
  Json: string;
  FS: TFileStream;
begin
  if (FSites = nil) or (FSites.Count = 0) then
  begin
    ShowInfoDialog('Export sites', 'There are no saved sites to export.');
    Exit;
  end;
  if not ExportOptionsDialog(IncludePasswords) then
    Exit;
  Dlg := TSaveDialog.Create(Self);
  try
    Dlg.Title := 'Export PowerFTP sites';
    Dlg.Filter := 'PowerFTP sites (*.json)|*.json|All files (*.*)|*.*';
    Dlg.DefaultExt := 'json';
    Dlg.FileName := 'PowerFTP-sites.json';
    if not Dlg.Execute then
      Exit;
    try
      Json := FStorage.ExportSitesJson(FSites, IncludePasswords);
      FS := TFileStream.Create(Dlg.FileName, fmCreate);
      try
        if Length(Json) > 0 then
          FS.WriteBuffer(Json[1], Length(Json));
      finally
        FS.Free;
      end;
      SetStatus('Exported saved sites.', stSuccess);
      ShowInfoDialog('Sites exported', 'The sites were exported to:' + LineEnding + Dlg.FileName);
    except
      on E: Exception do
        ShowErrorDialog('Could not export sites', E.Message);
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TPowerFTPMainForm.HiddenChanged(Sender: TObject);
begin
  FSettings.ShowHiddenFiles := FHiddenToggle.Checked;
  FLocalPane.SetShowHidden(FHiddenToggle.Checked);
  FRemotePane.SetShowHidden(FHiddenToggle.Checked);
  SaveSettingsSafe;
end;

procedure TPowerFTPMainForm.PanesClicked(Sender: TObject);
var
  P: TPoint;
  Mode: string;
begin
  Mode := PaneModeNormalize(FSettings.PaneMode);
  FPanesMenu.ClearItems;
  FPanesMenu.AddItem('Both', CmdPaneBoth, '', Mode = PaneBoth);
  FPanesMenu.AddItem('Local', CmdPaneLocal, '', Mode = PaneLocal);
  FPanesMenu.AddItem('Remote', CmdPaneRemote, '', Mode = PaneRemote);
  P := FPanesBtn.ClientToScreen(Point(0, FPanesBtn.Height));
  FPanesMenu.ShowAt(P.X, P.Y + Px(2));
end;

procedure TPowerFTPMainForm.PanesMenuChosen(Command: Integer);
begin
  case Command of
    CmdPaneBoth: SetPaneMode(PaneBoth, True);
    CmdPaneLocal: SetPaneMode(PaneLocal, True);
    CmdPaneRemote: SetPaneMode(PaneRemote, True);
  end;
end;

procedure TPowerFTPMainForm.ThemeChanged(Sender: TObject);
var
  NewTheme: string;
begin
  if FThemeSeg.SelectedIndex = 0 then
    NewTheme := ThemeLight
  else if FThemeSeg.SelectedIndex = 1 then
    NewTheme := ThemeDark
  else
    Exit;
  FSettings.Theme := NewTheme;
  SetThemeByName(NewTheme);
  ApplyTheme;
  SaveSettingsSafe;
end;

procedure TPowerFTPMainForm.SettingsClicked(Sender: TObject);
var
  OldTheme: string;
  OldHidden: Boolean;
  OldZoom: Integer;
  OldColumnOrder: string;
  CheckUpdates: Boolean;
begin
  OldTheme := FSettings.Theme;
  OldHidden := FSettings.ShowHiddenFiles;
  OldZoom := FSettings.ZoomPercent;
  OldColumnOrder := FSettings.ColumnOrder;
  if not RunSettingsDialog(Self, FSettings, CheckUpdates) then
    Exit;
  if not SameText(OldTheme, FSettings.Theme) then
  begin
    SetThemeByName(FSettings.Theme);
    ApplyTheme;
  end;
  if OldHidden <> FSettings.ShowHiddenFiles then
  begin
    FHiddenToggle.Checked := FSettings.ShowHiddenFiles;
    FLocalPane.SetShowHidden(FSettings.ShowHiddenFiles);
    FRemotePane.SetShowHidden(FSettings.ShowHiddenFiles);
  end;
  if OldColumnOrder <> FSettings.ColumnOrder then
  begin
    FLocalPane.SetColumnOrder(FSettings.ColumnOrder);
    FRemotePane.SetColumnOrder(FSettings.ColumnOrder);
  end;
  SaveSettingsSafe;
  UpdateHeader;
  SetStatus('Settings saved.', stSuccess);
  if OldZoom <> FSettings.ZoomPercent then
    ShowInfoDialog('Restart required', 'The new app zoom level will take effect after PowerFTP restarts.');
  if CheckUpdates then
    ShowUpdateDialog(nil, (not FOperationBusy) and
      ((FQueue = nil) or not FQueue.Busy));
end;

function TPowerFTPMainForm.LoadLocal(const APath: string; Persist, Announce, ClearFilter: Boolean;
  Silent: Boolean): Boolean;
var
  Raw, Full, Err: string;
  Entries: TList;
  ItemCount: Integer;
begin
  Result := False;
  Raw := Trim(APath);
  if (Length(Raw) >= 2) and (Raw[1] = '"') and (Raw[Length(Raw)] = '"') then
    Raw := Trim(Copy(Raw, 2, Length(Raw) - 2));
  if Raw = '' then
  begin
    if not Silent then
      ShowErrorDialog('Can''t open local folder', 'Enter a folder path.');
    Exit;
  end;
  if not FilenameIsAbsolute(Raw) then
    Raw := IncludeTrailingPathDelimiter(FLocalPath) + Raw;
  try
    Full := ExpandFileName(Raw);
  except
    Full := Raw;
  end;
  if not DirectoryExists(Full) then
  begin
    Err := 'The folder does not exist: ' + Full;
    if (not FClosing) and (not Silent) then
      ShowErrorDialog('Can''t open local folder', Err);
    if (not FQueue.Busy) and (not Silent) then
      SetStatus(Err, stError);
    Exit;
  end;
  Entries := TList.Create;
  Screen.Cursor := crHourGlass;
  try
    if not ListLocalDirectory(Full, True, Entries, Err) then
    begin
      Entries.Free;
      if (not FClosing) and (not Silent) then
        ShowErrorDialog('Can''t open local folder', Err);
      if (not FQueue.Busy) and (not Silent) then
        SetStatus(Err, stError);
      Exit;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
  ItemCount := Entries.Count;
  FLocalPath := Full;
  FLocalPane.SetEntries(Full, Entries, True, ClearFilter);
  FSettings.LocalPath := Full;
  if Persist then
    SaveSettingsSafe;
  if Announce and not FQueue.Busy then
  begin
    if ItemCount = 1 then
      SetStatus('1 item in local folder.', stNormal)
    else if ItemCount = 0 then
      SetStatus('Local folder is empty.', stNormal)
    else
      SetStatus(IntToStr(ItemCount) + ' items in local folder.', stNormal);
  end;
  Result := True;
end;

function TPowerFTPMainForm.LoadRemote(const APath: string; ClearFilter, Announce, Silent: Boolean): Boolean;
var
  Target, Err, FirstErr: string;
  Entries: TList;
  ItemCount: Integer;
begin
  Result := False;
  if not FConnected then
  begin
    if FRemotePane <> nil then
      FRemotePane.SetDisconnected;
    Exit;
  end;
  Target := Trim(APath);
  if Target = '' then
    Target := '/';
  if (Target = '') or (Target[1] <> '/') then
    Target := RemoteNormalizeDirectory(FRemotePath) + Target;
  Target := RemoteNormalizeDirectory(Target);
  Entries := TList.Create;
  Screen.Cursor := crHourGlass;
  try
    FirstErr := '';
    if FRemoteClient = nil then
      FirstErr := 'Not connected.'
    else if not FRemoteClient.ListDirectory(Target, Entries, Err) then
      FirstErr := Err;
    if FirstErr <> '' then
    begin
      // An idle FTP control connection can be dropped while transfers use
      // separate pooled connections. Reconnect and retry once before failing.
      if ReconnectRemoteClient then
      begin
        Entries.Clear;
        Err := '';
        if FRemoteClient.ListDirectory(Target, Entries, Err) then
          FirstErr := ''
        else
          FirstErr := Err;
      end;
      if FirstErr <> '' then
      begin
        Entries.Free;
        if (not FClosing) and (not Silent) then
          ShowErrorDialog('Can''t open remote folder', FirstErr);
        if (not FQueue.Busy) and (not Silent) then
          SetStatus('Could not open the remote folder.', stError);
        Exit;
      end;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
  ItemCount := Entries.Count;
  FRemotePath := Target;
  FRemotePane.SetEntries(Target, Entries, True, ClearFilter);
  if Announce and not FQueue.Busy then
  begin
    if ItemCount = 1 then
      SetStatus('1 item in remote folder.', stNormal)
    else if ItemCount = 0 then
      SetStatus('Remote folder is empty.', stNormal)
    else
      SetStatus(IntToStr(ItemCount) + ' items in remote folder.', stNormal);
  end;
  Result := True;
end;

procedure TPowerFTPMainForm.PaneNavigate(Sender: TObject; const Path: string);
begin
  if TFilePane(Sender).LocalMode then
    LoadLocal(Path, True, True, True)
  else if FConnected then
    LoadRemote(Path, True, True)
  else
    SetStatus('Not connected.', stError);
end;

procedure TPowerFTPMainForm.PaneUp(Sender: TObject);
begin
  if TFilePane(Sender).LocalMode then
    LocalUp
  else
    RemoteUp;
end;

procedure TPowerFTPMainForm.PaneRefresh(Sender: TObject);
begin
  if TFilePane(Sender).LocalMode then
    LoadLocal(FLocalPath, False, True, False)
  else if FConnected then
    LoadRemote(FRemotePath, False, True)
  else
    SetStatus('Not connected.', stError);
end;

procedure TPowerFTPMainForm.PaneNewFolder(Sender: TObject);
begin
  if TFilePane(Sender).LocalMode then
    LocalNewFolder
  else
    RemoteNewFolder;
end;

procedure TPowerFTPMainForm.PaneRename(Sender: TObject);
begin
  if TFilePane(Sender).LocalMode then
    LocalRename
  else
    RemoteRename;
end;

procedure TPowerFTPMainForm.PaneDuplicate(Sender: TObject);
begin
  if TFilePane(Sender).LocalMode then
    LocalDuplicate
  else
    RemoteDuplicate;
end;

procedure TPowerFTPMainForm.PaneCopyTo(Sender: TObject);
begin
  if TFilePane(Sender).LocalMode then
    LocalCopyTo;
end;

procedure TPowerFTPMainForm.PaneMoveTo(Sender: TObject);
begin
  if TFilePane(Sender).LocalMode then
    LocalMoveTo;
end;

procedure TPowerFTPMainForm.PaneZipRequest(Sender: TObject);
begin
  if TFilePane(Sender).LocalMode then
    LocalZip;
end;

procedure TPowerFTPMainForm.PaneDelete(Sender: TObject);
begin
  if TFilePane(Sender).LocalMode then
    LocalDelete
  else
    RemoteDelete;
end;

procedure TPowerFTPMainForm.PanePermissions(Sender: TObject);
begin
  if not TFilePane(Sender).LocalMode then
    RemotePermissions;
end;

procedure TPowerFTPMainForm.PaneProperties(Sender: TObject);
begin
  if TFilePane(Sender).LocalMode then
    LocalProperties
  else
    RemoteProperties;
end;

procedure TPowerFTPMainForm.PaneActivate(Sender: TObject; Entry: TFileEntry);
begin
  if Entry = nil then
    Exit;
  if TFilePane(Sender).LocalMode then
    LocalActivate(Entry)
  else
    RemoteActivate(Entry);
end;

procedure TPowerFTPMainForm.PaneSelectionChanged(Sender: TObject);
begin
  UpdateActionState;
end;

procedure TPowerFTPMainForm.PaneTreeRequest(Sender: TObject);
begin
  OpenTree(TFilePane(Sender));
end;

procedure TPowerFTPMainForm.LocalUp;
var
  ParentPath: string;
begin
  ParentPath := LocalParentDirectory(FLocalPath);
  if SameText(ExcludeTrailingPathDelimiter(ParentPath), ExcludeTrailingPathDelimiter(FLocalPath)) and
    (Length(FLocalPath) <= 3) then
  begin
    SetStatus('Already at the top of this drive.', stNormal);
    Exit;
  end;
  if ParentPath = '' then
  begin
    SetStatus('Already at the top of this drive.', stNormal);
    Exit;
  end;
  LoadLocal(ParentPath, True, True, True);
end;

procedure TPowerFTPMainForm.RemoteUp;
var
  ParentPath: string;
begin
  if not FConnected then
    Exit;
  ParentPath := ParentRemoteDirectory(FRemotePath);
  if ParentPath = RemoteNormalizeDirectory(FRemotePath) then
    Exit;
  LoadRemote(ParentPath, True, True);
end;

procedure TPowerFTPMainForm.LocalNewFolder;
var
  FolderName, Err, Target: string;
begin
  if not InputDialog('New folder', 'Create a new folder inside:' + LineEnding + FLocalPath,
    'New folder', 'Create', FolderName) then
    Exit;
  FolderName := Trim(FolderName);
  if not ValidateLocalName(FolderName, Err) then
  begin
    ShowErrorDialog('Folder name', Err);
    Exit;
  end;
  Target := IncludeTrailingPathDelimiter(FLocalPath) + FolderName;
  if FileExists(Target) or DirectoryExists(Target) then
  begin
    ShowErrorDialog('Already exists', 'An item named "' + FolderName + '" already exists in this folder.');
    Exit;
  end;
  Screen.Cursor := crHourGlass;
  try
    if not CreateDir(Target) then
    begin
      ShowErrorDialog('Could not create folder', 'Could not create the folder: ' + Target);
      Exit;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
  SetStatus('Created folder "' + FolderName + '".', stSuccess);
  LoadLocal(FLocalPath, False, False, False);
end;

procedure TPowerFTPMainForm.RemoteNewFolder;
var
  FolderName, Err: string;
begin
  if not FConnected or (FRemoteClient = nil) then
  begin
    SetStatus('Not connected.', stError);
    Exit;
  end;
  if not InputDialog('New remote folder', 'Create a new folder inside:' + LineEnding + FRemotePath,
    'New folder', 'Create', FolderName) then
    Exit;
  FolderName := Trim(FolderName);
  if not ValidateRemoteName(FolderName, Err) then
  begin
    ShowErrorDialog('Folder name', Err);
    Exit;
  end;
  if FRemotePane.EntryByName(FolderName) <> nil then
  begin
    ShowErrorDialog('Already exists', 'An item named "' + FolderName + '" already exists in this folder.');
    Exit;
  end;
  Screen.Cursor := crHourGlass;
  try
    if not FRemoteClient.MakeDirectory(CombineRemoteDirectory(FRemotePath, FolderName), Err) then
    begin
      ShowErrorDialog('Could not create remote folder', Err);
      Exit;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
  SetStatus('Created remote folder "' + FolderName + '".', stSuccess);
  LoadRemote(FRemotePath, False, False);
end;

function TPowerFTPMainForm.ValidateLocalName(const AName: string; out Error: string): Boolean;
const
  Reserved: array[0..21] of string = ('CON', 'PRN', 'AUX', 'NUL',
    'COM1', 'COM2', 'COM3', 'COM4', 'COM5', 'COM6', 'COM7', 'COM8', 'COM9',
    'LPT1', 'LPT2', 'LPT3', 'LPT4', 'LPT5', 'LPT6', 'LPT7', 'LPT8', 'LPT9');
var
  I: Integer;
  Stem: string;
  DotPos: Integer;
begin
  Error := '';
  Result := False;
  if AName = '' then
  begin
    Error := 'Enter a name.';
    Exit;
  end;
  if (AName = '.') or (AName = '..') then
  begin
    Error := 'That name is reserved.';
    Exit;
  end;
  for I := 1 to Length(AName) do
  begin
    if (AName[I] in ['\', '/', ':', '*', '?', '"', '<', '>', '|']) or (Ord(AName[I]) < 32) then
    begin
      Error := 'A name cannot contain any of: \ / : * ? " < > |';
      Exit;
    end;
  end;
  if (AName[Length(AName)] = '.') or (AName[Length(AName)] = ' ') then
  begin
    Error := 'A name cannot end with a dot or a space.';
    Exit;
  end;
  Stem := UpperCase(AName);
  DotPos := Pos('.', Stem);
  if DotPos > 0 then
    Stem := Copy(Stem, 1, DotPos - 1);
  for I := Low(Reserved) to High(Reserved) do
    if Stem = Reserved[I] then
    begin
      Error := 'That name is reserved by Windows.';
      Exit;
    end;
  Result := True;
end;

function TPowerFTPMainForm.ValidateRemoteName(const AName: string; out Error: string): Boolean;
begin
  Error := '';
  Result := False;
  if AName = '' then
  begin
    Error := 'Enter a name.';
    Exit;
  end;
  if (AName = '.') or (AName = '..') then
  begin
    Error := 'That name is reserved.';
    Exit;
  end;
  if (Pos('/', AName) > 0) or (Pos('\', AName) > 0) or (Pos(#13, AName) > 0) or (Pos(#10, AName) > 0) then
  begin
    Error := 'A remote name cannot contain / or \.';
    Exit;
  end;
  Result := True;
end;

procedure TPowerFTPMainForm.LocalRename;
var
  Entries: TList;
  Entry: TFileEntry;
  NewName, Err, OldPath, NewPath, Temp: string;
  CaseOnly: Boolean;
begin
  Entries := TList.Create;
  try
    FLocalPane.GetActionEntries(Entries);
    if Entries.Count = 0 then
    begin
      SetStatus('Check or highlight an item to rename.', stNormal);
      Exit;
    end;
    if Entries.Count > 1 then
    begin
      SetStatus('Select a single item to rename.', stNormal);
      Exit;
    end;
    Entry := TFileEntry(Entries[0]);
    if not InputDialog('Rename item', 'Enter a new name for:' + LineEnding + Entry.Name, Entry.Name, 'Rename', NewName) then
      Exit;
    if NewName = Entry.Name then
      Exit;
    if not ValidateLocalName(NewName, Err) then
    begin
      ShowErrorDialog('Name', Err);
      Exit;
    end;
    OldPath := IncludeTrailingPathDelimiter(FLocalPath) + Entry.Name;
    NewPath := IncludeTrailingPathDelimiter(FLocalPath) + NewName;
    CaseOnly := SameText(Entry.Name, NewName) and (Entry.Name <> NewName);
    if (not CaseOnly) and (FileExists(NewPath) or DirectoryExists(NewPath)) then
    begin
      ShowErrorDialog('Already exists', 'An item named "' + NewName + '" already exists in this folder.');
      Exit;
    end;
    Screen.Cursor := crHourGlass;
    try
      if CaseOnly then
      begin
        Temp := NewPath + '.powerftp-rename-' + SiteId;
        if not RenameFile(OldPath, Temp) then
        begin
          ShowErrorDialog('Could not rename item', 'Could not rename "' + Entry.Name + '".');
          Exit;
        end;
        if not RenameFile(Temp, NewPath) then
        begin
          RenameFile(Temp, OldPath);
          ShowErrorDialog('Could not rename item', 'Could not rename "' + Entry.Name + '".');
          Exit;
        end;
      end
      else if not RenameFile(OldPath, NewPath) then
      begin
        ShowErrorDialog('Could not rename item', 'Could not rename "' + Entry.Name + '".');
        Exit;
      end;
    finally
      Screen.Cursor := crDefault;
    end;
    SetStatus('Renamed "' + Entry.Name + '" to "' + NewName + '".', stSuccess);
    LoadLocal(FLocalPath, False, False, False);
  finally
    Entries.Free;
  end;
end;

procedure TPowerFTPMainForm.RemoteRename;
var
  Entries: TList;
  Entry: TFileEntry;
  NewName, Err, OldPath, NewPath: string;
begin
  if not FConnected or (FRemoteClient = nil) then
  begin
    SetStatus('Not connected.', stError);
    Exit;
  end;
  Entries := TList.Create;
  try
    FRemotePane.GetActionEntries(Entries);
    if Entries.Count = 0 then
    begin
      SetStatus('Check or highlight a remote item to rename.', stNormal);
      Exit;
    end;
    if Entries.Count > 1 then
    begin
      SetStatus('Select a single remote item to rename.', stNormal);
      Exit;
    end;
    Entry := TFileEntry(Entries[0]);
    if not InputDialog('Rename remote item', 'Enter a new name for:' + LineEnding + Entry.Name, Entry.Name, 'Rename', NewName) then
      Exit;
    if NewName = Entry.Name then
      Exit;
    if not ValidateRemoteName(NewName, Err) then
    begin
      ShowErrorDialog('Name', Err);
      Exit;
    end;
    if (not SameText(Entry.Name, NewName)) and (FRemotePane.EntryByName(NewName) <> nil) then
    begin
      ShowErrorDialog('Already exists', 'An item named "' + NewName + '" already exists in this folder.');
      Exit;
    end;
    OldPath := CombineRemotePath(FRemotePath, Entry.Name);
    NewPath := CombineRemotePath(FRemotePath, NewName);
    Screen.Cursor := crHourGlass;
    try
      if not FRemoteClient.RenameItem(OldPath, NewPath, Err) then
      begin
        ShowErrorDialog('Could not rename remote item', Err);
        Exit;
      end;
    finally
      Screen.Cursor := crDefault;
    end;
    SetStatus('Renamed remote item to "' + NewName + '".', stSuccess);
    LoadRemote(FRemotePath, False, False);
  finally
    Entries.Free;
  end;
end;

procedure TPowerFTPMainForm.LocalDuplicate;
var
  Entry: TFileEntry;
  Names: TStringList;
  NewName, SourcePath, TargetPath: string;
  Worker: TDuplicateWorker;
begin
  if not FLocalPane.SingleItemTarget(Entry) then
  begin
    SetStatus('Select or highlight a single local file to duplicate.', stNormal);
    Exit;
  end;
  if Entry.IsDirectory then
  begin
    SetStatus('Duplicate this is available only for files.', stNormal);
    Exit;
  end;
  Names := TStringList.Create;
  try
    FLocalPane.GetAllNames(Names);
    NewName := MakeDuplicateName(Entry.Name, False, Names);
    SourcePath := IncludeTrailingPathDelimiter(FLocalPath) + Entry.Name;
    TargetPath := IncludeTrailingPathDelimiter(FLocalPath) + NewName;
    while FileExists(TargetPath) or DirectoryExists(TargetPath) do
    begin
      Names.Add(NewName);
      NewName := MakeDuplicateName(Entry.Name, False, Names);
      TargetPath := IncludeTrailingPathDelimiter(FLocalPath) + NewName;
    end;
    Worker := TDuplicateWorker.CreateLocal(SourcePath, TargetPath);
    StartDuplicateWorker(Worker, 'Duplicating "' + Entry.Name + '"...', False);
  finally
    Names.Free;
  end;
end;

procedure TPowerFTPMainForm.RemoteDuplicate;
var
  Entry: TFileEntry;
  Names: TStringList;
  NewName, SourcePath, TargetPath: string;
  Worker: TDuplicateWorker;
begin
  if not FConnected or (FConnectedSite = nil) then
  begin
    SetStatus('Not connected.', stError);
    Exit;
  end;
  if not FRemotePane.SingleItemTarget(Entry) then
  begin
    SetStatus('Select or highlight a single remote file to duplicate.', stNormal);
    Exit;
  end;
  if Entry.IsDirectory then
  begin
    SetStatus('Duplicate this is available only for files.', stNormal);
    Exit;
  end;
  Names := TStringList.Create;
  try
    FRemotePane.GetAllNames(Names);
    NewName := MakeDuplicateName(Entry.Name, False, Names);
    SourcePath := CombineRemotePath(FRemotePath, Entry.Name);
    TargetPath := CombineRemotePath(FRemotePath, NewName);
    Worker := TDuplicateWorker.CreateRemote(FConnectedSite, SourcePath, TargetPath);
    StartDuplicateWorker(Worker, 'Duplicating remote "' + Entry.Name + '"...', True);
  finally
    Names.Free;
  end;
end;

procedure TPowerFTPMainForm.LocalCopyTo;
begin
  LocalCopyMove(False);
end;

procedure TPowerFTPMainForm.LocalMoveTo;
begin
  LocalCopyMove(True);
end;

procedure TPowerFTPMainForm.LocalCopyMove(AMove: Boolean);
var
  Entries: TList;
  Sources: TStringList;
  I, Conflicts: Integer;
  Entry: TFileEntry;
  SourcePath, TargetName, TargetPath, Destination: string;
  ActionVerb, MessageText: string;
  Worker: TLocalTransferWorker;
begin
  if not DirectoryExists(FLocalPath) then
  begin
    SetStatus('The local folder is not available.', stError);
    Exit;
  end;
  Entries := TList.Create;
  Sources := TStringList.Create;
  try
    FLocalPane.GetActionEntries(Entries);
    for I := 0 to Entries.Count - 1 do
    begin
      Entry := TFileEntry(Entries[I]);
      SourcePath := IncludeTrailingPathDelimiter(FLocalPath) + Entry.Name;
      if FileExists(SourcePath) or DirectoryExists(SourcePath) then
        Sources.Add(SourcePath);
    end;
    if Sources.Count = 0 then
    begin
      if AMove then
        SetStatus('Select or highlight one or more local items to move.', stNormal)
      else
        SetStatus('Select or highlight one or more local items to copy.', stNormal);
      Exit;
    end;
    if AMove then
      ActionVerb := 'move'
    else
      ActionVerb := 'copy';
    if not FolderTreeDialog(Self, True, nil, FLocalPath, Destination,
      'Select the folder to ' + ActionVerb + ' the selected items into.') then
      Exit;
    Destination := ExpandFileName(Destination);
    if not DirectoryExists(Destination) then
    begin
      ShowErrorDialog('Destination folder not available',
        'The selected destination folder no longer exists:' + LineEnding + Destination);
      Exit;
    end;
    if LocalPathsEqual(Destination, FLocalPath) then
    begin
      ShowErrorDialog('Choose another destination folder',
        'Choose a destination folder other than the current local folder.');
      Exit;
    end;
    for I := 0 to Sources.Count - 1 do
      if DirectoryExists(Sources[I]) and LocalSameOrInside(Destination, Sources[I]) then
      begin
        ShowErrorDialog('Cannot ' + ActionVerb + ' into that folder',
          'A folder cannot be copied or moved into itself:' + LineEnding +
          Sources[I]);
        Exit;
      end;
    Conflicts := 0;
    for I := 0 to Sources.Count - 1 do
    begin
      TargetName := ExtractFileName(ExcludeTrailingPathDelimiter(Sources[I]));
      TargetPath := IncludeTrailingPathDelimiter(Destination) + TargetName;
      if FileExists(TargetPath) or DirectoryExists(TargetPath) then
        Inc(Conflicts);
    end;
    if Conflicts > 0 then
    begin
      if Conflicts = 1 then
        MessageText := '1 item already exists in ' + Destination
      else
        MessageText := IntToStr(Conflicts) + ' items already exist in ' +
          Destination;
      if AMove then
        MessageText := MessageText +
          '. Moving will overwrite those files and may merge folders. Continue?'
      else
        MessageText := MessageText +
          '. Copying will overwrite those files and may merge folders. Continue?';
      if not ConfirmDialog('Overwrite local items?', MessageText, 'Overwrite', True) then
        Exit;
    end;
    Worker := TLocalTransferWorker.CreateLocal(Sources, Destination, AMove);
    if AMove then
      StartLocalTransferWorker(Worker, 'Moving local items...')
    else
      StartLocalTransferWorker(Worker, 'Copying local items...');
  finally
    Sources.Free;
    Entries.Free;
  end;
end;

function ZipStemForName(const AName: string; AIsDirectory: Boolean): string;
var
  DotPos: Integer;
begin
  Result := AName;
  if not AIsDirectory then
  begin
    DotPos := LastDelimiter('.', AName);
    if DotPos > 1 then
      Result := Copy(AName, 1, DotPos - 1);
  end;
  if Result = '' then
    Result := AName;
end;

procedure TPowerFTPMainForm.LocalZip;
var
  Entries: TList;
  Sources: TStringList;
  I: Integer;
  Entry: TFileEntry;
  SourcePath, TargetZip, ZipName, DefaultName, Err: string;
  Worker: TZipWorker;
begin
  if not DirectoryExists(FLocalPath) then
  begin
    SetStatus('The local folder is not available.', stError);
    Exit;
  end;
  Entries := TList.Create;
  Sources := TStringList.Create;
  try
    FLocalPane.GetActionEntries(Entries);
    for I := 0 to Entries.Count - 1 do
    begin
      Entry := TFileEntry(Entries[I]);
      SourcePath := IncludeTrailingPathDelimiter(FLocalPath) + Entry.Name;
      if FileExists(SourcePath) or DirectoryExists(SourcePath) then
        Sources.Add(SourcePath);
    end;
    if Sources.Count = 0 then
    begin
      SetStatus('Select or highlight one or more local items to ZIP.', stNormal);
      Exit;
    end;
    Entry := TFileEntry(Entries[0]);
    DefaultName := ZipStemForName(Entry.Name, Entry.IsDirectory) + '.zip';
    if not InputDialog('Zip this',
      'Enter a ZIP file name for the selected items:' + LineEnding + FLocalPath,
      DefaultName, 'Create', ZipName) then
      Exit;
    ZipName := Trim(ZipName);
    if ZipName = '' then
    begin
      ShowErrorDialog('ZIP file name', 'Enter a file name for the ZIP.');
      Exit;
    end;
    if (Length(ZipName) < 4) or
      (not SameText(Copy(ZipName, Length(ZipName) - 3, 4), '.zip')) then
      ZipName := ZipName + '.zip';
    if not ValidateLocalName(ZipName, Err) then
    begin
      ShowErrorDialog('ZIP file name', Err);
      Exit;
    end;
    TargetZip := IncludeTrailingPathDelimiter(FLocalPath) + ZipName;
    for I := 0 to Sources.Count - 1 do
      if LocalPathsEqual(Sources[I], TargetZip) then
      begin
        ShowErrorDialog('Cannot overwrite the source',
          'The ZIP file cannot be one of the items being zipped.');
        Exit;
      end;
    if DirectoryExists(TargetZip) then
    begin
      ShowErrorDialog('Already exists',
        'A folder named "' + ZipName + '" already exists in this folder.');
      Exit;
    end;
    if FileExists(TargetZip) then
      if not ConfirmDialog('Overwrite existing ZIP?',
        'A file named "' + ZipName + '" already exists in this folder. Overwrite it?',
        'Overwrite', True) then
        Exit;
    Worker := TZipWorker.CreateZip(Sources, TargetZip);
    StartZipWorker(Worker, 'Creating "' + ZipName + '"...');
  finally
    Sources.Free;
    Entries.Free;
  end;
end;

function TPowerFTPMainForm.FailureText(Errors: TStrings): string;
var
  I, Shown: Integer;
begin
  if Errors.Count = 1 then
    Result := '1 item could not be deleted:'
  else
    Result := IntToStr(Errors.Count) + ' items could not be deleted:';
  Result := Result + LineEnding + LineEnding;
  Shown := Min(8, Errors.Count);
  for I := 0 to Shown - 1 do
  begin
    if I > 0 then
      Result := Result + LineEnding;
    Result := Result + Errors[I];
  end;
  if Errors.Count > Shown then
    Result := Result + LineEnding + '... and ' + IntToStr(Errors.Count - Shown) + ' more.';
  Result := Result + LineEnding + LineEnding +
    'The rest of the selection was still processed. Close any program using the failed items or check their permissions, then try again.';
end;

function TPowerFTPMainForm.PermissionFailureText(Errors: TStrings): string;
var
  I, Shown: Integer;
begin
  if Errors.Count = 1 then
    Result := '1 item could not be changed:'
  else
    Result := IntToStr(Errors.Count) + ' items could not be changed:';
  Result := Result + LineEnding + LineEnding;
  Shown := Min(8, Errors.Count);
  for I := 0 to Shown - 1 do
  begin
    if I > 0 then
      Result := Result + LineEnding;
    Result := Result + Errors[I];
  end;
  if Errors.Count > Shown then
    Result := Result + LineEnding + '... and ' + IntToStr(Errors.Count - Shown) + ' more.';
  Result := Result + LineEnding + LineEnding +
    'The rest of the selection was still processed. Check your permissions and whether the server supports SITE CHMOD, then try again.';
end;

procedure TPowerFTPMainForm.LocalProperties;
var
  Entries, Snapshots: TList;
  I: Integer;
  Worker: TPropertiesWorker;
begin
  Entries := TList.Create;
  Snapshots := TList.Create;
  try
    FLocalPane.GetActionEntries(Entries);
    if Entries.Count = 0 then
    begin
      SetStatus('Check or highlight items to view properties.', stNormal);
      Exit;
    end;
    for I := 0 to Entries.Count - 1 do
      Snapshots.Add(TFileEntry(Entries[I]).Clone);
    Worker := TPropertiesWorker.CreateForSelection(True, FLocalPath, nil, Snapshots);
    Snapshots := nil;
    FPropertiesReturnText := FBaseStatusText;
    FPropertiesReturnTone := FBaseStatusTone;
    StartPropertiesWorker(Worker, 'Reading properties... Please wait.');
  finally
    if Snapshots <> nil then
    begin
      for I := 0 to Snapshots.Count - 1 do
        TObject(Snapshots[I]).Free;
      Snapshots.Free;
    end;
    Entries.Free;
  end;
end;

procedure TPowerFTPMainForm.RemoteProperties;
var
  Entries, Snapshots: TList;
  I: Integer;
  Worker: TPropertiesWorker;
begin
  if not FConnected or (FRemoteClient = nil) or (FConnectedSite = nil) then
  begin
    SetStatus('Not connected.', stError);
    Exit;
  end;
  Entries := TList.Create;
  Snapshots := TList.Create;
  try
    FRemotePane.GetActionEntries(Entries);
    if Entries.Count = 0 then
    begin
      SetStatus('Check or highlight items to view properties.', stNormal);
      Exit;
    end;
    for I := 0 to Entries.Count - 1 do
      Snapshots.Add(TFileEntry(Entries[I]).Clone);
    Worker := TPropertiesWorker.CreateForSelection(False, FRemotePath, FConnectedSite, Snapshots);
    Snapshots := nil;
    FPropertiesReturnText := FBaseStatusText;
    FPropertiesReturnTone := FBaseStatusTone;
    StartPropertiesWorker(Worker, 'Reading properties... Please wait.');
  finally
    if Snapshots <> nil then
    begin
      for I := 0 to Snapshots.Count - 1 do
        TObject(Snapshots[I]).Free;
      Snapshots.Free;
    end;
    Entries.Free;
  end;
end;

procedure TPowerFTPMainForm.LocalDelete;
var
  Entries: TList;
  Paths: TStringList;
  I: Integer;
  Entry: TFileEntry;
  MessageText: string;
  Worker: TDeleteWorker;
begin
  Entries := TList.Create;
  Paths := TStringList.Create;
  try
    FLocalPane.GetActionEntries(Entries);
    if Entries.Count = 0 then
    begin
      SetStatus('Check or highlight items to delete.', stNormal);
      Exit;
    end;
    if Entries.Count = 1 then
      MessageText := 'Permanently delete 1 item from:' + LineEnding + FLocalPath
    else
      MessageText := 'Permanently delete ' + IntToStr(Entries.Count) + ' items from:' + LineEnding + FLocalPath;
    MessageText := MessageText + LineEnding + LineEnding + 'Folders and their contents will be deleted. This cannot be undone.';
    if not ConfirmDialog('Delete local items', MessageText, 'Delete', True) then
      Exit;
    for I := 0 to Entries.Count - 1 do
    begin
      Entry := TFileEntry(Entries[I]);
      Paths.Add(IncludeTrailingPathDelimiter(FLocalPath) + Entry.Name);
    end;
    if Entries.Count = 1 then
      MessageText := 'Deleting 1 local item... Please wait.'
    else
      MessageText := 'Deleting ' + IntToStr(Entries.Count) + ' local items... Please wait.';
    Worker := TDeleteWorker.CreateLocal(Paths);
    StartDeleteWorker(Worker, MessageText);
  finally
    Paths.Free;
    Entries.Free;
  end;
end;

procedure TPowerFTPMainForm.RemoteDelete;
var
  Entries, Targets: TList;
  I: Integer;
  Entry: TFileEntry;
  Target: TRemoteTarget;
  MessageText: string;
  Worker: TDeleteWorker;
begin
  if not FConnected or (FRemoteClient = nil) or (FConnectedSite = nil) then
  begin
    SetStatus('Not connected.', stError);
    Exit;
  end;
  Entries := TList.Create;
  Targets := TList.Create;
  try
    FRemotePane.GetActionEntries(Entries);
    if Entries.Count = 0 then
    begin
      SetStatus('Check or highlight remote items to delete.', stNormal);
      Exit;
    end;
    if Entries.Count = 1 then
      MessageText := 'Permanently delete 1 item from:' + LineEnding + FRemotePath
    else
      MessageText := 'Permanently delete ' + IntToStr(Entries.Count) + ' items from:' + LineEnding + FRemotePath;
    MessageText := MessageText + LineEnding + LineEnding + 'Folders and their contents will be deleted from the server. This cannot be undone.';
    if not ConfirmDialog('Delete remote items', MessageText, 'Delete', True) then
      Exit;
    for I := 0 to Entries.Count - 1 do
    begin
      Entry := TFileEntry(Entries[I]);
      Target := TRemoteTarget.Create;
      Target.IsDirectory := Entry.IsDirectory;
      if Entry.IsDirectory then
        Target.Path := CombineRemoteDirectory(FRemotePath, Entry.Name)
      else
        Target.Path := CombineRemotePath(FRemotePath, Entry.Name);
      Targets.Add(Target);
    end;
    if Entries.Count = 1 then
      MessageText := 'Deleting 1 remote item... Please wait.'
    else
      MessageText := 'Deleting ' + IntToStr(Entries.Count) + ' remote items... Please wait.';
    Worker := TDeleteWorker.CreateRemote(FConnectedSite, Targets);
    Targets := nil;
    StartDeleteWorker(Worker, MessageText);
  finally
    if Targets <> nil then
    begin
      for I := 0 to Targets.Count - 1 do
        TObject(Targets[I]).Free;
      Targets.Free;
    end;
    Entries.Free;
  end;
end;

procedure TPowerFTPMainForm.RemotePermissions;
var
  Entries, Targets: TList;
  I: Integer;
  Entry: TFileEntry;
  Target: TRemoteTarget;
  Worker: TPremissionWorker;
  ModeText, Prompt, WaitMessage: string;
  ModeValue: LongInt;
  Recursive, HasFolders: Boolean;
begin
  if not FConnected or (FRemoteClient = nil) or (FConnectedSite = nil) then
  begin
    SetStatus('Not connected.', stError);
    Exit;
  end;
  Entries := TList.Create;
  Targets := nil;
  try
    FRemotePane.GetActionEntries(Entries);
    if Entries.Count = 0 then
    begin
      SetStatus('Check or highlight remote items to change permissions.', stNormal);
      Exit;
    end;
    HasFolders := False;
    for I := 0 to Entries.Count - 1 do
      if TFileEntry(Entries[I]).IsDirectory then
      begin
        HasFolders := True;
        Break;
      end;
    if Entries.Count = 1 then
      Prompt := 'Set permissions for 1 selected remote item.'
    else
      Prompt := 'Set permissions for ' + IntToStr(Entries.Count) + ' selected remote items.';
    Entry := TFileEntry(Entries[0]);
    if not PermissionDialog('Remote permissions', Prompt,
      UnixPermissionToModeText(Entry.Permission, Entry.IsDirectory),
      HasFolders, ModeText, Recursive) then
      Exit;
    if not TryParseUnixMode(ModeText, ModeValue) then
    begin
      ShowErrorDialog('Permission mode', 'Enter a 3- or 4-digit octal mode, such as 755.');
      Exit;
    end;
    Targets := TList.Create;
    for I := 0 to Entries.Count - 1 do
    begin
      Entry := TFileEntry(Entries[I]);
      Target := TRemoteTarget.Create;
      Target.IsDirectory := Entry.IsDirectory;
      if Entry.IsDirectory then
        Target.Path := CombineRemoteDirectory(FRemotePath, Entry.Name)
      else
        Target.Path := CombineRemotePath(FRemotePath, Entry.Name);
      Targets.Add(Target);
    end;
    if Recursive then
      WaitMessage := 'Setting permissions (recursive)... Please wait.'
    else if Entries.Count = 1 then
      WaitMessage := 'Setting permissions on 1 remote item... Please wait.'
    else
      WaitMessage := 'Setting permissions on ' + IntToStr(Entries.Count) + ' remote items... Please wait.';
    Worker := TPremissionWorker.CreateRemote(FConnectedSite, Targets, ModeText, Recursive);
    Targets := nil;
    StartPermissionWorker(Worker, WaitMessage);
  finally
    if Targets <> nil then
    begin
      for I := 0 to Targets.Count - 1 do
        TObject(Targets[I]).Free;
      Targets.Free;
    end;
    Entries.Free;
  end;
end;

procedure TPowerFTPMainForm.LocalActivate(Entry: TFileEntry);
begin
  if Entry.IsDirectory then
  begin
    LoadLocal(IncludeTrailingPathDelimiter(FLocalPath) + Entry.Name, True, True, True);
    Exit;
  end;
  OpenLocalFile(IncludeTrailingPathDelimiter(FLocalPath) + Entry.Name);
end;

procedure TPowerFTPMainForm.RemoteActivate(Entry: TFileEntry);
begin
  if Entry.IsDirectory then
  begin
    if FConnected then
      LoadRemote(CombineRemoteDirectory(FRemotePath, Entry.Name), True, True);
  end
  else
    StartDownload;
end;

procedure TPowerFTPMainForm.OpenLocalFile(const APath: string);
begin
  if not FileExists(APath) then
  begin
    ShowErrorDialog('Could not open file', 'The file no longer exists:' + LineEnding + APath);
    Exit;
  end;
  if not OpenDocument(APath) then
    ShowErrorDialog('Could not open file', 'No application is available to open:' + LineEnding + APath);
end;

procedure TPowerFTPMainForm.StartUpload;
var
  Entries: TList;
  I, Conflicts, Count: Integer;
  Entry: TFileEntry;
  MessageText, LocalFull, RemoteTarget: string;
begin
  if not FConnected or (FConnectedSite = nil) then
  begin
    ShowInfoDialog('Not connected', 'Connect to a site before uploading files.');
    Exit;
  end;
  Entries := TList.Create;
  try
    FLocalPane.GetActionEntries(Entries);
    Count := Entries.Count;
    if Count = 0 then
    begin
      SetStatus('Check or highlight local files to upload.', stNormal);
      Exit;
    end;
    Conflicts := 0;
    for I := 0 to Count - 1 do
    begin
      Entry := TFileEntry(Entries[I]);
      if FRemotePane.EntryByName(Entry.Name) <> nil then
        Inc(Conflicts);
    end;
    if Conflicts > 0 then
    begin
      if Conflicts = 1 then
        MessageText := '1 item already exists in ' + FRemotePath
      else
        MessageText := IntToStr(Conflicts) + ' items already exist in ' + FRemotePath;
      MessageText := MessageText + '. Uploading will overwrite those files and may merge folders. Continue?';
      if not ConfirmDialog('Overwrite remote items?', MessageText, 'Overwrite', True) then
        Exit;
    end;
    for I := 0 to Count - 1 do
    begin
      Entry := TFileEntry(Entries[I]);
      LocalFull := IncludeTrailingPathDelimiter(FLocalPath) + Entry.Name;
      if Entry.IsDirectory then
      begin
        RemoteTarget := CombineRemoteDirectory(FRemotePath, Entry.Name);
        FQueue.EnqueueFolder(True, FConnectedSite, LocalFull, RemoteTarget, Entry.Name);
      end
      else
      begin
        RemoteTarget := CombineRemotePath(FRemotePath, Entry.Name);
        FQueue.EnqueueFile(True, FConnectedSite, LocalFull, RemoteTarget, Entry.Name, Entry.Size);
      end;
    end;
    FNeedRemoteRefresh := True;
    FLastQueueRefreshTick := 0;
    FLocalPane.ClearActionSelection;
    if Count = 1 then
      SetStatus('Queued 1 upload.', stBusy)
    else
      SetStatus('Queued ' + IntToStr(Count) + ' uploads.', stBusy);
  finally
    Entries.Free;
  end;
end;

procedure TPowerFTPMainForm.StartDownload;
var
  Entries: TList;
  I, Count, Conflicts: Integer;
  Entry: TFileEntry;
  MessageText, LocalTarget, RemoteTarget, SafeName: string;
begin
  if not FConnected or (FConnectedSite = nil) then
  begin
    ShowInfoDialog('Not connected', 'Connect to a site before downloading files.');
    Exit;
  end;
  Entries := TList.Create;
  try
    FRemotePane.GetActionEntries(Entries);
    Count := Entries.Count;
    if Count = 0 then
    begin
      SetStatus('Check or highlight remote files to download.', stNormal);
      Exit;
    end;
    Conflicts := 0;
    for I := 0 to Count - 1 do
    begin
      Entry := TFileEntry(Entries[I]);
      SafeName := SanitizeLocalFileName(Entry.Name);
      LocalTarget := IncludeTrailingPathDelimiter(FLocalPath) + SafeName;
      if Entry.IsDirectory then
      begin
        if FileExists(LocalTarget) then
        begin
          ShowErrorDialog('Cannot download folder', 'A file already exists at:' + LineEnding + LocalTarget);
          Exit;
        end;
      end
      else if DirectoryExists(LocalTarget) then
      begin
        ShowErrorDialog('Cannot download file', 'A folder already exists at:' + LineEnding + LocalTarget);
        Exit;
      end;
      if FileExists(LocalTarget) or DirectoryExists(LocalTarget) then
        Inc(Conflicts);
    end;
    if Conflicts > 0 then
    begin
      if Conflicts = 1 then
        MessageText := '1 item already exists in ' + FLocalPath
      else
        MessageText := IntToStr(Conflicts) + ' items already exist in ' + FLocalPath;
      MessageText := MessageText + '. Downloading will overwrite those files and may merge folders. Continue?';
      if not ConfirmDialog('Overwrite local items?', MessageText, 'Overwrite', True) then
        Exit;
    end;
    for I := 0 to Count - 1 do
    begin
      Entry := TFileEntry(Entries[I]);
      SafeName := SanitizeLocalFileName(Entry.Name);
      LocalTarget := IncludeTrailingPathDelimiter(FLocalPath) + SafeName;
      if Entry.IsDirectory then
      begin
        RemoteTarget := CombineRemoteDirectory(FRemotePath, Entry.Name);
        FQueue.EnqueueFolder(False, FConnectedSite, LocalTarget, RemoteTarget, Entry.Name);
      end
      else
      begin
        RemoteTarget := CombineRemotePath(FRemotePath, Entry.Name);
        FQueue.EnqueueFile(False, FConnectedSite, LocalTarget, RemoteTarget, Entry.Name, Entry.Size);
      end;
    end;
    FNeedLocalRefresh := True;
    FLastQueueRefreshTick := 0;
    FRemotePane.ClearActionSelection;
    if Count = 1 then
      SetStatus('Queued 1 download.', stBusy)
    else
      SetStatus('Queued ' + IntToStr(Count) + ' downloads.', stBusy);
  finally
    Entries.Free;
  end;
end;

procedure TPowerFTPMainForm.UploadClicked(Sender: TObject);
begin
  StartUpload;
end;

procedure TPowerFTPMainForm.DownloadClicked(Sender: TObject);
begin
  StartDownload;
end;

procedure TPowerFTPMainForm.CompareClicked(Sender: TObject);
var
  Plan: TComparePlan;
begin
  if (not FConnected) or (FConnectedSite = nil) then
  begin
    ShowInfoDialog('Not connected', 'Connect to a site before comparing folders.');
    Exit;
  end;
  if PaneModeNormalize(FSettings.PaneMode) <> PaneBoth then
  begin
    ShowInfoDialog('Compare folders', 'Choose the Both pane layout to compare the local and remote folders.');
    Exit;
  end;
  if not RunFolderCompareDialog(Self, FLocalPath, FRemotePath, FConnectedSite, Plan) then
    Exit;
  try
    ExecuteComparePlan(Plan);
  finally
    Plan.Free;
  end;
end;

procedure TPowerFTPMainForm.ExecuteComparePlan(APlan: TComparePlan);
var
  I, TransferCount, DeleteCount: Integer;
  Item: TComparePlanItem;
  DeleteTargets: TList;
  Target: TRemoteTarget;
  LocalPaths: TStringList;
  Worker: TDeleteWorker;
  RemoteClient: TFTPClient;
  Err, PluralText: string;
  IsUpload: Boolean;
begin
  if (APlan = nil) or (APlan.Items.Count = 0) then
    Exit;
  IsUpload := APlan.Direction = csdUpload;
  if IsUpload then
  begin
    if APlan.CountKind(cplCreateRemoteDir) > 0 then
    begin
      RemoteClient := TFTPClient.Create(FConnectedSite);
      try
        RemoteClient.TimeoutMs := 30000;
        if not RemoteClient.Connect then
        begin
          ShowErrorDialog('Could not create remote folders', RemoteClient.LastError);
          Exit;
        end;
        try
          for I := 0 to APlan.Items.Count - 1 do
          begin
            Item := TComparePlanItem(APlan.Items[I]);
            if Item.Kind = cplCreateRemoteDir then
              RemoteClient.MakeDirectory(Item.RemotePath, Err);
          end;
        finally
          RemoteClient.Disconnect;
        end;
      finally
        RemoteClient.Free;
      end;
    end;
  end
  else
  begin
    for I := 0 to APlan.Items.Count - 1 do
    begin
      Item := TComparePlanItem(APlan.Items[I]);
      if Item.Kind = cplCreateLocalDir then
        ForceDirectories(Item.LocalPath);
    end;
  end;

  TransferCount := 0;
  for I := 0 to APlan.Items.Count - 1 do
  begin
    Item := TComparePlanItem(APlan.Items[I]);
    if IsUpload and (Item.Kind = cplUploadFile) then
    begin
      FQueue.EnqueueFile(True, FConnectedSite, Item.LocalPath, Item.RemotePath,
        Item.RelativePath, Item.Size);
      Inc(TransferCount);
    end
    else if (not IsUpload) and (Item.Kind = cplDownloadFile) then
    begin
      FQueue.EnqueueFile(False, FConnectedSite, Item.LocalPath, Item.RemotePath,
        Item.RelativePath, Item.Size);
      Inc(TransferCount);
    end;
  end;
  if TransferCount > 0 then
  begin
    if IsUpload then
      FNeedRemoteRefresh := True
    else
      FNeedLocalRefresh := True;
    FLastQueueRefreshTick := 0;
  end;

  DeleteCount := 0;
  if IsUpload and (APlan.CountKind(cplDeleteRemote) > 0) then
  begin
    DeleteTargets := TList.Create;
    try
      for I := 0 to APlan.Items.Count - 1 do
      begin
        Item := TComparePlanItem(APlan.Items[I]);
        if Item.Kind = cplDeleteRemote then
        begin
          Target := TRemoteTarget.Create;
          Target.Path := Item.RemotePath;
          Target.IsDirectory := Item.IsDirectory;
          DeleteTargets.Add(Target);
          Inc(DeleteCount);
        end;
      end;
      Worker := TDeleteWorker.CreateRemote(FConnectedSite, DeleteTargets);
      DeleteTargets := nil;
      StartDeleteWorker(Worker, 'Deleting extra remote items... Please wait.');
    finally
      if DeleteTargets <> nil then
      begin
        for I := 0 to DeleteTargets.Count - 1 do
          TObject(DeleteTargets[I]).Free;
        DeleteTargets.Free;
      end;
    end;
  end
  else if (not IsUpload) and (APlan.CountKind(cplDeleteLocal) > 0) then
  begin
    LocalPaths := TStringList.Create;
    try
      for I := 0 to APlan.Items.Count - 1 do
      begin
        Item := TComparePlanItem(APlan.Items[I]);
        if Item.Kind = cplDeleteLocal then
        begin
          LocalPaths.Add(Item.LocalPath);
          Inc(DeleteCount);
        end;
      end;
      Worker := TDeleteWorker.CreateLocal(LocalPaths);
      StartDeleteWorker(Worker, 'Deleting extra local items... Please wait.');
    finally
      LocalPaths.Free;
    end;
  end;

  if TransferCount > 0 then
  begin
    if TransferCount = 1 then
      PluralText := ''
    else
      PluralText := 's';
    if IsUpload then
      SetStatus('Queued ' + IntToStr(TransferCount) + ' folder-sync upload' +
        PluralText + '.', stBusy)
    else
      SetStatus('Queued ' + IntToStr(TransferCount) + ' folder-sync download' +
        PluralText + '.', stBusy);
  end
  else if DeleteCount > 0 then
    SetStatus('Syncing folder deletion...', stBusy);
end;

procedure TPowerFTPMainForm.QueueClicked(Sender: TObject);
begin
  OpenQueue;
end;

procedure TPowerFTPMainForm.CancelClicked(Sender: TObject);
begin
  CancelCurrent;
end;

procedure TPowerFTPMainForm.UploadPaths(const Paths: array of string);
var
  Names, Sources: TStringList;
  I, Conflicts: Integer;
  Source, EntryName, MessageText, LocalFull, RemoteTarget: string;
  IsDir: Boolean;
begin
  if not FConnected or (FConnectedSite = nil) then
  begin
    SetStatus('Connect to a site before uploading files.', stError);
    Exit;
  end;
  Names := TStringList.Create;
  Sources := TStringList.Create;
  try
    Names.CaseSensitive := False;
    for I := Low(Paths) to High(Paths) do
    begin
      Source := Trim(Paths[I]);
      if Source = '' then
        Continue;
      try
        Source := ExcludeTrailingPathDelimiter(ExpandFileName(Source));
      except
        Continue;
      end;
      IsDir := DirectoryExists(Source);
      if (not IsDir) and (not FileExists(Source)) then
        Continue;
      EntryName := ExtractFileName(Source);
      if EntryName = '' then
        Continue;
      if Names.IndexOf(EntryName) >= 0 then
        Continue;
      Names.AddObject(EntryName, TObject(PtrInt(Ord(IsDir))));
      Sources.AddObject(Source, TObject(PtrInt(Ord(IsDir))));
    end;
    if Sources.Count = 0 then
      Exit;
    Conflicts := 0;
    for I := 0 to Sources.Count - 1 do
      if FRemotePane.EntryByName(Names[I]) <> nil then
        Inc(Conflicts);
    if Conflicts > 0 then
    begin
      if Conflicts = 1 then
        MessageText := '1 item already exists in ' + FRemotePath
      else
        MessageText := IntToStr(Conflicts) + ' items already exist in ' + FRemotePath;
      MessageText := MessageText + '. Uploading will overwrite those files and may merge folders. Continue?';
      if not ConfirmDialog('Overwrite remote items?', MessageText, 'Overwrite', True) then
        Exit;
    end;
    for I := 0 to Sources.Count - 1 do
    begin
      EntryName := Names[I];
      Source := Sources[I];
      IsDir := PtrInt(Names.Objects[I]) <> 0;
      if IsDir then
      begin
        RemoteTarget := CombineRemoteDirectory(FRemotePath, EntryName);
        FQueue.EnqueueFolder(True, FConnectedSite, Source, RemoteTarget, EntryName);
      end
      else
      begin
        RemoteTarget := CombineRemotePath(FRemotePath, EntryName);
        FQueue.EnqueueFile(True, FConnectedSite, Source, RemoteTarget, EntryName, 0);
      end;
    end;
    FNeedRemoteRefresh := True;
    FLastQueueRefreshTick := 0;
    SetStatus('Queued ' + IntToStr(Sources.Count) + ' upload(s).', stBusy);
  finally
    Sources.Free;
    Names.Free;
  end;
end;

procedure TPowerFTPMainForm.CopyPathsToLocal(const Paths: array of string);
var
  Names, Sources: TStringList;
  Errors: TStringList;
  I, Conflicts: Integer;
  Source, EntryName, Target, MessageText: string;
  IsDir, CopiedAny: Boolean;
begin
  if not DirectoryExists(FLocalPath) then
  begin
    SetStatus('The local folder is not available.', stError);
    Exit;
  end;
  Names := TStringList.Create;
  Sources := TStringList.Create;
  Errors := TStringList.Create;
  try
    Names.CaseSensitive := False;
    for I := Low(Paths) to High(Paths) do
    begin
      Source := Trim(Paths[I]);
      if Source = '' then
        Continue;
      try
        Source := ExcludeTrailingPathDelimiter(ExpandFileName(Source));
      except
        Continue;
      end;
      IsDir := DirectoryExists(Source);
      if (not IsDir) and (not FileExists(Source)) then
        Continue;
      EntryName := ExtractFileName(Source);
      if EntryName = '' then
        Continue;
      if Names.IndexOf(EntryName) >= 0 then
        Continue;
      Names.AddObject(EntryName, TObject(PtrInt(Ord(IsDir))));
      Sources.AddObject(Source, TObject(PtrInt(Ord(IsDir))));
    end;
    if Sources.Count = 0 then
      Exit;
    Conflicts := 0;
    for I := 0 to Sources.Count - 1 do
    begin
      Target := IncludeTrailingPathDelimiter(FLocalPath) + Names[I];
      if (not LocalPathsEqual(Sources[I], Target)) and
        (FileExists(Target) or DirectoryExists(Target)) then
        Inc(Conflicts);
    end;
    if Conflicts > 0 then
    begin
      if Conflicts = 1 then
        MessageText := '1 item already exists in ' + FLocalPath
      else
        MessageText := IntToStr(Conflicts) + ' items already exist in ' + FLocalPath;
      MessageText := MessageText + '. Copying will overwrite those files and may merge folders. Continue?';
      if not ConfirmDialog('Overwrite local items?', MessageText, 'Overwrite', True) then
        Exit;
    end;
    CopiedAny := False;
    for I := 0 to Sources.Count - 1 do
    begin
      Target := IncludeTrailingPathDelimiter(FLocalPath) + Names[I];
      if LocalPathsEqual(Sources[I], Target) then
        Continue;
      if CopyLocalPath(Sources[I], Target, Errors) then
        CopiedAny := True;
    end;
    if CopiedAny then
      LoadLocal(FLocalPath, False, False, False);
    if Errors.Count > 0 then
    begin
      ShowErrorDialog('Some items could not be copied', FailureText(Errors));
      SetStatus('Some local items could not be copied.', stError);
    end
    else if CopiedAny then
      SetStatus('Copied items into the local folder.', stSuccess);
  finally
    Errors.Free;
    Sources.Free;
    Names.Free;
  end;
end;

function TPowerFTPMainForm.PaneAtClientPoint(const P: TPoint): TFilePane;
begin
  Result := nil;
  if FRemotePane.Visible and FRemotePane.Enabled and PtInRect(FRemotePane.BoundsRect, P) then
    Result := FRemotePane
  else if FLocalPane.Visible and FLocalPane.Enabled and PtInRect(FLocalPane.BoundsRect, P) then
    Result := FLocalPane;
end;

procedure TPowerFTPMainForm.DropFiles(Sender: TObject; const FileNames: array of string);
var
  P: TPoint;
  TargetPane: TFilePane;
begin
  if Length(FileNames) = 0 then
    Exit;
  P := ScreenToClient(Mouse.CursorPos);
  TargetPane := PaneAtClientPoint(P);
  if TargetPane = nil then
  begin
    SetStatus('Drop files onto the local or remote pane.', stNormal);
    Exit;
  end;
  if TargetPane = FRemotePane then
  begin
    if not FConnected then
    begin
      SetStatus('Connect to a site before dropping files onto the remote pane.', stError);
      Exit;
    end;
    UploadPaths(FileNames);
  end
  else
    CopyPathsToLocal(FileNames);
end;

procedure TPowerFTPMainForm.OpenQueue;
var
  QueueDialog: TQueueForm;
begin
  QueueDialog := TQueueForm.Create(Self, FQueue);
  try
    QueueDialog.ShowModal;
  finally
    QueueDialog.Free;
  end;
end;

procedure TPowerFTPMainForm.CancelCurrent;
begin
  FQueue.CancelRunning;
  UpdateQueueDisplay;
end;

procedure TPowerFTPMainForm.UpdateTransferIndicators;
var
  ActiveLocal, ActiveRemote: TStringList;
  I: Integer;
  Task: TTransferTask;
  ActiveFile: string;
begin
  if (FLocalPane = nil) or (FRemotePane = nil) or (FQueue = nil) then
    Exit;
  ActiveLocal := TStringList.Create;
  ActiveRemote := TStringList.Create;
  try
    FQueue.Lock;
    try
      for I := 0 to FQueue.Tasks.Count - 1 do
      begin
        Task := TTransferTask(FQueue.Tasks[I]);
        if Task.Status <> tsRunning then
          Continue;
        case Task.Kind of
          tkUploadFile:
            ActiveRemote.Add(RemoteNormalizeFile(Task.RemotePath));
          tkUploadFolder:
            begin
              ActiveRemote.Add(RemoteNormalizeFile(Task.RemotePath));
              if Trim(Task.CurrentName) <> '' then
                ActiveRemote.Add(RemoteNormalizeFile(
                  RemoteNormalizeDirectory(Task.RemotePath) + Task.CurrentName));
            end;
          tkDownloadFile:
            begin
              ActiveLocal.Add(ExcludeTrailingPathDelimiter(Task.LocalPath));
              ActiveLocal.Add(ExcludeTrailingPathDelimiter(Task.LocalPath) + '.pftmp');
            end;
          tkDownloadFolder:
            begin
              ActiveLocal.Add(ExcludeTrailingPathDelimiter(Task.LocalPath));
              if Trim(Task.CurrentName) <> '' then
              begin
                ActiveFile := IncludeTrailingPathDelimiter(Task.LocalPath) +
                  StringReplace(Task.CurrentName, '/', PathDelim, [rfReplaceAll]);
                ActiveLocal.Add(ActiveFile);
                ActiveLocal.Add(ActiveFile + '.pftmp');
              end;
            end;
        end;
      end;
    finally
      FQueue.Unlock;
    end;
    FLocalPane.SetTransferTargets(ActiveLocal);
    FRemotePane.SetTransferTargets(ActiveRemote);
  finally
    ActiveRemote.Free;
    ActiveLocal.Free;
  end;
end;

procedure TPowerFTPMainForm.UpdateQueueDisplay;
var
  First: TTransferTask;
  RunningCount, I: Integer;
  IdleNow: Boolean;
  Serial, Tick: QWord;
  ShouldRefresh: Boolean;
  StatusText, Verb: string;
begin
  First := nil;
  RunningCount := 0;
  IdleNow := True;
  Serial := 0;
  StatusText := '';
  FQueue.Lock;
  try
    Serial := FQueue.CompletedSerial;
    for I := 0 to FQueue.Tasks.Count - 1 do
    begin
      case TTransferTask(FQueue.Tasks[I]).Status of
        tsQueued:
          IdleNow := False;
        tsRunning:
          begin
            IdleNow := False;
            Inc(RunningCount);
            if First = nil then
              First := TTransferTask(FQueue.Tasks[I]);
          end;
      end;
    end;
    if First <> nil then
    begin
      case First.Kind of
        tkUploadFile: Verb := 'Uploading';
        tkDownloadFile: Verb := 'Downloading';
        tkUploadFolder: Verb := 'Uploading folder';
        tkDownloadFolder: Verb := 'Downloading folder';
      else
        Verb := 'Transferring';
      end;
      if First.Kind in [tkUploadFile, tkDownloadFile] then
      begin
        if First.BytesTotal > 0 then
          StatusText := IntToStr(First.ProgressPercent) + '% · ' + Verb + ' ' + First.DisplayName
        else
          StatusText := Verb + ' ' + First.DisplayName;
      end
      else
      begin
        StatusText := Verb + ' ' + First.DisplayName;
        if First.FilesTotal > 0 then
          StatusText := StatusText + ' (' + IntToStr(First.FilesDone) + '/' + IntToStr(First.FilesTotal) + ')';
        if First.CurrentName <> '' then
          StatusText := StatusText + ' - ' + First.CurrentName;
      end;
    end;
  finally
    FQueue.Unlock;
  end;
  if RunningCount > 0 then
  begin
    FStatusLabel.Caption := StatusText;
    FStatusLabel.Font.Color := Palette.Text;
    FProgress.Position := First.ProgressPercent;
    FCancelBtn.Visible := True;
    FCancelBtn.Enabled := True;
  end
  else
  begin
    FProgress.Position := 0;
    FCancelBtn.Visible := False;
    FCancelBtn.Enabled := False;
    RefreshStatusLabel;
  end;
  Tick := GetTickCount64;
  ShouldRefresh := False;
  if FNeedRemoteRefresh or FNeedLocalRefresh then
  begin
    if IdleNow then
      ShouldRefresh := Serial <> FLastQueueSerial
    else
      ShouldRefresh := Tick - FLastQueueRefreshTick >= QueuePaneRefreshIntervalMs;
  end;
  if ShouldRefresh then
  begin
    FLastQueueSerial := Serial;
    FLastQueueRefreshTick := Tick;
    if FNeedRemoteRefresh and FConnected then
      LoadRemote(FRemotePath, False, False, not IdleNow);
    if FNeedLocalRefresh then
      LoadLocal(FLocalPath, False, False, False, not IdleNow);
    if IdleNow then
    begin
      FNeedRemoteRefresh := False;
      FNeedLocalRefresh := False;
      if FBaseStatusTone = stBusy then
        SetStatus('Transfers finished.', stSuccess);
    end;
  end;
  UpdateTransferIndicators;
end;

procedure TPowerFTPMainForm.QueueTimerTick(Sender: TObject);
begin
  if FClosing then
    Exit;
  if FOperationBusy then
  begin
    if FPermissionThread <> nil then
      CheckPermissionsFinished
    else if FPropertiesThread <> nil then
      CheckPropertiesFinished
    else if FDuplicateThread <> nil then
      CheckDuplicateFinished
    else if FLocalTransferThread <> nil then
      CheckLocalTransferFinished
    else if FZipThread <> nil then
      CheckZipFinished
    else
      CheckDeleteFinished;
    Exit;
  end;
  UpdateQueueDisplay;
  UpdateActionState;
  UpdateServerState;
  CheckUpdateFinished;
end;

procedure TPowerFTPMainForm.MainResize(Sender: TObject);
begin
  if FLogo <> nil then
    LayoutAll;
end;

procedure TPowerFTPMainForm.MainShow(Sender: TObject);
begin
  if FSettings.Maximized then
    WindowState := wsMaximized;
  LayoutAll;
  if (FLocalPane <> nil) and FLocalPane.Visible then
    FLocalPane.FocusList
  else if (FRemotePane <> nil) and FRemotePane.Visible and FConnected then
    FRemotePane.FocusList;
  if not FStartupUpdateChecked then
  begin
    FStartupUpdateChecked := True;
    StartUpdateCheck;
  end;
end;

procedure TPowerFTPMainForm.MainClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  if FOperationBusy then
  begin
    CloseAction := caNone;
    Exit;
  end;
  if (not FClosing) and (FQueue <> nil) and FQueue.Busy then
  begin
    if not ConfirmDialog('Close PowerFTP', 'Transfers are still running. Closing PowerFTP will cancel them. Continue?', 'Close', True) then
    begin
      CloseAction := caNone;
      Exit;
    end;
  end;
  FClosing := True;
  SaveWindowSettings;
  SaveSettingsSafe;
  if FTimer <> nil then
    FTimer.Enabled := False;
end;

procedure TPowerFTPMainForm.ServeClicked(Sender: TObject);
begin
  if FServerForm = nil then
  begin
    FServerForm := TServerForm.Create(Self, FStorage, FSettings, FLocalPath);
    FServerForm.OnServerStopped := @ServerStopped;
  end;
  FServerForm.ShowForm;
end;

procedure TPowerFTPMainForm.ServerStopped(Sender: TObject);
begin
  if not FClosing then
  begin
    if FLocalPane <> nil then
      LoadLocal(FLocalPath, False, False, False);
    SetStatus('Server stopped.', stNormal);
    UpdateServerState;
  end;
end;

procedure TPowerFTPMainForm.OpenTree(Pane: TFilePane);
var
  Selected: string;
begin
  if Pane.LocalMode then
  begin
    if FolderTreeDialog(Self, True, nil, FLocalPath, Selected) then
      LoadLocal(Selected, True, True, True);
    Exit;
  end;
  if not FConnected or (FRemoteClient = nil) then
  begin
    SetStatus('Not connected.', stError);
    Exit;
  end;
  if FolderTreeDialog(Self, False, FRemoteClient, FRemotePath, Selected) then
    LoadRemote(Selected, True, True);
end;

end.
