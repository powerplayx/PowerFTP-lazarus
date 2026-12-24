unit PowerFTP.CompareForm;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Controls, Graphics, Forms, StdCtrls, ComCtrls, ExtCtrls,
  PowerFTP.Types, PowerFTP.Theme, PowerFTP.Controls, PowerFTP.Compare;

type
  TCompareForm = class(TForm)
  private
    FWorker: TCompareWorker;
    FTimer: TTimer;
    FResult: TCompareResult;
    FPlan: TComparePlan;
    FLocalPath, FRemotePath: string;
    FSite: TSiteProfile;
    FScanning, FCloseRequested: Boolean;
    FSummaryLbl: TLabel;
    FList: TListView;
    FDeleteToggle: TToggleSwitch;
    FUploadBtn, FDownloadBtn, FRefreshBtn, FCloseBtn: TFlatButton;
    procedure StartScan;
    procedure TimerTick(Sender: TObject);
    procedure RefreshView;
    procedure UpdateButtons;
    procedure RefreshClicked(Sender: TObject);
    procedure CloseClicked(Sender: TObject);
    procedure UploadClicked(Sender: TObject);
    procedure DownloadClicked(Sender: TObject);
    procedure DeleteToggleChanged(Sender: TObject);
    procedure FormShown(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    function SelectDirection(ADirection: TCompareSyncDirection): Boolean;
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent; const ALocalPath, ARemotePath: string;
      ASite: TSiteProfile);
    destructor Destroy; override;
    function TakePlan: TComparePlan;
  end;

function RunFolderCompareDialog(AOwner: TComponent;
  const ALocalPath, ARemotePath: string; ASite: TSiteProfile;
  out APlan: TComparePlan): Boolean;

implementation

uses
  LCLType, PowerFTP.Dialogs;

function RunFolderCompareDialog(AOwner: TComponent;
  const ALocalPath, ARemotePath: string; ASite: TSiteProfile;
  out APlan: TComparePlan): Boolean;
var
  F: TCompareForm;
begin
  APlan := nil;
  F := TCompareForm.Create(AOwner, ALocalPath, ARemotePath, ASite);
  try
    Result := F.ShowModal = mrOk;
    if Result then
      APlan := F.TakePlan;
  finally
    F.Free;
  end;
end;

constructor TCompareForm.Create(AOwner: TComponent;
  const ALocalPath, ARemotePath: string; ASite: TSiteProfile);
var
  P: TThemePalette;
  Title, PathLbl: TLabel;
  Col: TListColumn;
begin
  inherited CreateNew(AOwner);
  P := Palette;
  BorderStyle := bsDialog;
  BorderIcons := [biSystemMenu];
  Caption := 'PowerFTP Compare Folders';
  Color := P.Back;
  Position := poMainFormCenter;
  ShowInTaskBar := stNever;
  KeyPreview := True;
  Font.Name := UiFontName;
  Font.Size := Round(10 * GuiScale);
  ClientWidth := Px(900);
  ClientHeight := Px(600);
  FLocalPath := ALocalPath;
  FRemotePath := RemoteNormalizeDirectory(ARemotePath);
  if ASite <> nil then
    FSite := ASite.Clone
  else
    FSite := nil;
  FWorker := nil;
  FResult := nil;
  FPlan := nil;
  FScanning := False;
  FCloseRequested := False;

  Title := TLabel.Create(Self);
  Title.Parent := Self;
  Title.AutoSize := False;
  Title.Transparent := False;
  Title.Color := P.Back;
  Title.Font.Name := UiFontName;
  Title.Font.Size := Round(16 * GuiScale);
  Title.Font.Bold := True;
  Title.Font.Color := P.Text;
  Title.Caption := 'Compare folders';
  Title.SetBounds(Px(20), Px(14), Px(860), Px(30));

  PathLbl := TLabel.Create(Self);
  PathLbl.Parent := Self;
  PathLbl.AutoSize := False;
  PathLbl.Transparent := False;
  PathLbl.Color := P.Back;
  PathLbl.Font.Name := UiFontName;
  PathLbl.Font.Size := Round(8.5 * GuiScale);
  PathLbl.Font.Color := P.TextMuted;
  PathLbl.WordWrap := True;
  PathLbl.Caption := 'Local: ' + FLocalPath + LineEnding +
    'Remote: ' + FRemotePath;
  PathLbl.SetBounds(Px(20), Px(46), Px(860), Px(40));

  FSummaryLbl := TLabel.Create(Self);
  FSummaryLbl.Parent := Self;
  FSummaryLbl.AutoSize := False;
  FSummaryLbl.Transparent := False;
  FSummaryLbl.Color := P.Back;
  FSummaryLbl.Font.Name := UiFontName;
  FSummaryLbl.Font.Size := Round(9.5 * GuiScale);
  FSummaryLbl.Font.Color := P.Text;
  FSummaryLbl.WordWrap := True;
  FSummaryLbl.Caption := 'Scanning folders...';
  FSummaryLbl.SetBounds(Px(20), Px(90), Px(860), Px(44));

  FList := TListView.Create(Self);
  FList.Parent := Self;
  FList.SetBounds(Px(20), Px(138), Px(860), Px(344));
  FList.ViewStyle := vsReport;
  FList.RowSelect := True;
  FList.ReadOnly := True;
  FList.GridLines := False;
  FList.Color := P.Surface2;
  FList.Font.Name := UiFontName;
  FList.Font.Size := Round(9 * GuiScale);
  FList.Font.Color := P.Text;
  Col := FList.Columns.Add;
  Col.Caption := 'Status';
  Col.Width := Px(110);
  Col := FList.Columns.Add;
  Col.Caption := 'Relative path';
  Col.Width := Px(310);
  Col := FList.Columns.Add;
  Col.Caption := 'Local';
  Col.Width := Px(215);
  Col := FList.Columns.Add;
  Col.Caption := 'Remote';
  Col.Width := Px(215);

  FDeleteToggle := TToggleSwitch.Create(Self);
  FDeleteToggle.Parent := Self;
  FDeleteToggle.ShowCaption := True;
  FDeleteToggle.Caption := 'Delete extra items at destination';
  FDeleteToggle.Checked := False;
  FDeleteToggle.OnChange := @DeleteToggleChanged;
  FDeleteToggle.SetBounds(Px(20), Px(492), Px(420), Px(30));

  FUploadBtn := TFlatButton.Create(Self);
  FUploadBtn.Parent := Self;
  FUploadBtn.Caption := 'Upload local → remote';
  FUploadBtn.ButtonStyle := fbsSecondary;
  FUploadBtn.OnClick := @UploadClicked;
  FUploadBtn.SetBounds(Px(228), Px(542), Px(216), Px(38));

  FDownloadBtn := TFlatButton.Create(Self);
  FDownloadBtn.Parent := Self;
  FDownloadBtn.Caption := 'Download remote → local';
  FDownloadBtn.ButtonStyle := fbsSecondary;
  FDownloadBtn.OnClick := @DownloadClicked;
  FDownloadBtn.SetBounds(Px(452), Px(542), Px(216), Px(38));

  FRefreshBtn := TFlatButton.Create(Self);
  FRefreshBtn.Parent := Self;
  FRefreshBtn.Caption := 'Refresh';
  FRefreshBtn.ButtonStyle := fbsSecondary;
  FRefreshBtn.OnClick := @RefreshClicked;
  FRefreshBtn.SetBounds(Px(680), Px(542), Px(96), Px(38));

  FCloseBtn := TFlatButton.Create(Self);
  FCloseBtn.Parent := Self;
  FCloseBtn.Caption := 'Close';
  FCloseBtn.ButtonStyle := fbsPrimary;
  FCloseBtn.OnClick := @CloseClicked;
  FCloseBtn.SetBounds(Px(784), Px(542), Px(96), Px(38));

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.Enabled := False;
  FTimer.OnTimer := @TimerTick;
  OnShow := @FormShown;
  OnCloseQuery := @FormCloseQuery;
  UpdateButtons;
end;

destructor TCompareForm.Destroy;
begin
  FTimer.Enabled := False;
  if FWorker <> nil then
  begin
    FWorker.RequestCancel;
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
  FreeAndNil(FResult);
  FreeAndNil(FPlan);
  FSite.Free;
  inherited Destroy;
end;

procedure TCompareForm.StartScan;
begin
  if FWorker <> nil then
  begin
    FWorker.RequestCancel;
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
  FreeAndNil(FPlan);
  FreeAndNil(FResult);
  FList.Items.Clear;
  FScanning := True;
  FCloseRequested := False;
  FSummaryLbl.Caption := 'Scanning folders...';
  FWorker := TCompareWorker.Create(FLocalPath, FRemotePath, FSite);
  FWorker.Start;
  FTimer.Enabled := True;
  UpdateButtons;
end;

procedure TCompareForm.TimerTick(Sender: TObject);
var
  Worker: TCompareWorker;
  Err: string;
begin
  if FWorker = nil then
    Exit;
  if not FWorker.Finished then
  begin
    FSummaryLbl.Caption := 'Scanning folders... ' + IntToStr(FWorker.GetProgress) + ' entries read.';
    Exit;
  end;
  Worker := FWorker;
  FWorker := nil;
  Worker.WaitFor;
  FScanning := False;
  if FCloseRequested then
  begin
    Worker.Free;
    ModalResult := mrCancel;
    Exit;
  end;
  Err := Worker.ErrorText;
  if Err <> '' then
  begin
    FSummaryLbl.Caption := Err;
    Worker.Free;
    UpdateButtons;
    Exit;
  end;
  FResult := Worker.TakeResult;
  Worker.Free;
  if FResult = nil then
    FSummaryLbl.Caption := 'The folder comparison returned no data.'
  else
    RefreshView;
  UpdateButtons;
end;

procedure TCompareForm.RefreshView;
var
  I: Integer;
  Entry: TCompareEntry;
  Item: TListItem;
  PathText, LocalText, RemoteText: string;
begin
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    if FResult <> nil then
      for I := 0 to FResult.Entries.Count - 1 do
      begin
        Entry := TCompareEntry(FResult.Entries[I]);
        Item := FList.Items.Add;
        Item.Caption := Entry.StatusText;
        PathText := Entry.RelativePath;
        if (Entry.Status <> cmpTypeMismatch) and
          ((Entry.LocalExists and Entry.LocalIsDirectory) or
           (Entry.RemoteExists and Entry.RemoteIsDirectory)) then
          PathText := PathText + '/';
        Item.SubItems.Add(PathText);
        if not Entry.LocalExists then
          LocalText := '—'
        else if Entry.LocalIsDirectory then
          LocalText := 'Folder'
        else
          LocalText := FileSizeText(Entry.LocalSize) + '  ·  ' + ModTimeText(Entry.LocalModified);
        if not Entry.RemoteExists then
          RemoteText := '—'
        else if Entry.RemoteIsDirectory then
          RemoteText := 'Folder'
        else
          RemoteText := FileSizeText(Entry.RemoteSize) + '  ·  ' + ModTimeText(Entry.RemoteModified);
        Item.SubItems.Add(LocalText);
        Item.SubItems.Add(RemoteText);
      end;
  finally
    FList.Items.EndUpdate;
  end;
  if FResult = nil then
    Exit;
  FSummaryLbl.Caption := IntToStr(FResult.DifferenceCount) + ' differences from ' +
    IntToStr(FResult.TotalCompared) + ' entries  ·  ' +
    IntToStr(FResult.SameCount) + ' identical  ·  Local only: ' +
    IntToStr(FResult.CountStatus(cmpLocalOnly)) + '  ·  Remote only: ' +
    IntToStr(FResult.CountStatus(cmpRemoteOnly)) + '  ·  Local newer: ' +
    IntToStr(FResult.CountStatus(cmpLocalNewer)) + '  ·  Remote newer: ' +
    IntToStr(FResult.CountStatus(cmpRemoteNewer)) + '  ·  Type conflicts: ' +
    IntToStr(FResult.CountStatus(cmpTypeMismatch));
end;

procedure TCompareForm.UpdateButtons;
var
  Plan: TComparePlan;
  HasUpload, HasDownload: Boolean;
begin
  HasUpload := False;
  HasDownload := False;
  if (not FScanning) and (FResult <> nil) then
  begin
    Plan := BuildComparePlan(FResult, csdUpload, FDeleteToggle.Checked);
    try
      HasUpload := Plan.Items.Count > 0;
    finally
      Plan.Free;
    end;
    Plan := BuildComparePlan(FResult, csdDownload, FDeleteToggle.Checked);
    try
      HasDownload := Plan.Items.Count > 0;
    finally
      Plan.Free;
    end;
  end;
  FUploadBtn.Enabled := HasUpload;
  FDownloadBtn.Enabled := HasDownload;
  FRefreshBtn.Enabled := not FScanning;
  FDeleteToggle.Enabled := (not FScanning) and (FResult <> nil);
  FList.Enabled := not FScanning;
  FCloseBtn.Enabled := not FCloseRequested;
  if FScanning then
    FCloseBtn.Caption := 'Cancel'
  else
    FCloseBtn.Caption := 'Close';
end;

procedure TCompareForm.RefreshClicked(Sender: TObject);
begin
  if not FScanning then
    StartScan;
end;

procedure TCompareForm.CloseClicked(Sender: TObject);
begin
  if FScanning then
  begin
    FCloseRequested := True;
    if FWorker <> nil then
      FWorker.RequestCancel;
    FSummaryLbl.Caption := 'Cancelling...';
    UpdateButtons;
  end
  else
    ModalResult := mrCancel;
end;

procedure TCompareForm.DeleteToggleChanged(Sender: TObject);
begin
  if not FScanning then
    UpdateButtons;
end;

function TCompareForm.SelectDirection(ADirection: TCompareSyncDirection): Boolean;
var
  Plan: TComparePlan;
  Msg, Title: string;
  Transfers, Folders, Deletions: Integer;
begin
  Result := False;
  if FScanning or (FResult = nil) then
    Exit;
  Plan := BuildComparePlan(FResult, ADirection, FDeleteToggle.Checked);
  try
    if Plan.Items.Count = 0 then
    begin
      if Plan.ConflictCount > 0 then
        ShowInfoDialog('Nothing to sync',
          'Only type conflicts remain. Rename or remove them manually, then refresh.')
      else
        ShowInfoDialog('Nothing to sync', 'The folders are already in sync.');
      Exit;
    end;
    if ADirection = csdUpload then
    begin
      Title := 'Sync local to remote';
      Transfers := Plan.CountKind(cplUploadFile);
      Folders := Plan.CountKind(cplCreateRemoteDir);
      Deletions := Plan.CountKind(cplDeleteRemote);
      Msg := 'Make the remote folder match the local folder?';
    end
    else
    begin
      Title := 'Sync remote to local';
      Transfers := Plan.CountKind(cplDownloadFile);
      Folders := Plan.CountKind(cplCreateLocalDir);
      Deletions := Plan.CountKind(cplDeleteLocal);
      Msg := 'Make the local folder match the remote folder?';
    end;
    Msg := Msg + LineEnding + LineEnding + 'Files to transfer: ' + IntToStr(Transfers) +
      LineEnding + 'Folders to create: ' + IntToStr(Folders);
    if Deletions > 0 then
      Msg := Msg + LineEnding + 'Extra items to delete at destination: ' + IntToStr(Deletions);
    if Plan.ConflictCount > 0 then
      Msg := Msg + LineEnding + LineEnding + 'Type conflicts skipped: ' +
        IntToStr(Plan.ConflictCount);
    Msg := Msg + LineEnding + LineEnding + 'Continue?';
    if not ConfirmDialog(Title, Msg, 'Sync', Deletions > 0) then
      Exit;
    FPlan := Plan;
    Plan := nil;
    ModalResult := mrOk;
    Result := True;
  finally
    Plan.Free;
  end;
end;

procedure TCompareForm.UploadClicked(Sender: TObject);
begin
  SelectDirection(csdUpload);
end;

procedure TCompareForm.DownloadClicked(Sender: TObject);
begin
  SelectDirection(csdDownload);
end;

procedure TCompareForm.FormShown(Sender: TObject);
begin
  StartScan;
end;

procedure TCompareForm.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  if FScanning then
  begin
    CanClose := False;
    FCloseRequested := True;
    if FWorker <> nil then
      FWorker.RequestCancel;
    FSummaryLbl.Caption := 'Cancelling...';
    UpdateButtons;
  end
  else
    CanClose := True;
end;

procedure TCompareForm.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    CloseClicked(nil);
  end;
end;

function TCompareForm.TakePlan: TComparePlan;
begin
  Result := FPlan;
  FPlan := nil;
end;

end.
