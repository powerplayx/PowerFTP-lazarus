unit PowerFTP.QueueForm;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Graphics, Forms, StdCtrls, ExtCtrls, PowerFTP.TransferQueue;

type
  TQueueForm = class(TForm)
  private
    FQueue: TTransferQueue;
    FList: TObject;
    FTimer: TTimer;
    FViews: TList;
    FSelectedId: string;
    FTitleLabel, FSubtitleLabel, FLocalDetail, FRemoteDetail, FErrorDetail: TLabel;
    FCancelBtn, FRetryBtn, FClearBtn, FCloseBtn: TObject;
    procedure RefreshView;
    procedure TimerTick(Sender: TObject);
    procedure SelectionChanged(Sender: TObject);
    procedure DrawQueueRow(Sender: TObject; Index: Integer; ACanvas: TCanvas; const ARow: TRect;
      ASelected, AHovered, AFocused: Boolean);
    procedure CancelClicked(Sender: TObject);
    procedure RetryClicked(Sender: TObject);
    procedure ClearClicked(Sender: TObject);
    procedure CloseClicked(Sender: TObject);
    procedure UpdateDetails;
    procedure UpdateButtons;
    function SelectedView: TObject;
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent; AQueue: TTransferQueue);
    destructor Destroy; override;
  end;

implementation

uses
  Types, Controls, LCLType, Math,
  PowerFTP.Theme, PowerFTP.Controls, PowerFTP.RowList, PowerFTP.Types;

type
  TQueueViewItem = class(TObject)
  public
    Id: string;
    DisplayName: string;
    Kind: TTransferKind;
    Status: TTransferStatus;
    Error: string;
    LocalPath: string;
    RemotePath: string;
    CurrentName: string;
    Percent: Integer;
    BytesDone: Int64;
    BytesTotal: Int64;
    FilesDone: Integer;
    FilesTotal: Integer;
  end;

constructor TQueueForm.Create(AOwner: TComponent; AQueue: TTransferQueue);
var
  P: TThemePalette;
  List: TRowList;
  BottomY: Integer;
begin
  inherited CreateNew(AOwner);
  FQueue := AQueue;
  P := Palette;
  BorderStyle := bsDialog;
  BorderIcons := [biSystemMenu];
  Caption := 'Transfers';
  Color := P.Back;
  Position := poOwnerFormCenter;
  ShowInTaskBar := stNever;
  KeyPreview := True;
  Font.Name := UiFontName;
  Font.Size := Round(10 * GuiScale);
  ClientWidth := Px(920);
  ClientHeight := Px(680);
  FViews := TList.Create;

  FTitleLabel := TLabel.Create(Self);
  FTitleLabel.Parent := Self;
  FTitleLabel.AutoSize := False;
  FTitleLabel.Transparent := False;
  FTitleLabel.Color := P.Back;
  FTitleLabel.Font.Name := UiFontName;
  FTitleLabel.Font.Size := Round(18 * GuiScale);
  FTitleLabel.Font.Bold := True;
  FTitleLabel.Font.Color := P.Text;
  FTitleLabel.Caption := 'Transfers';
  FTitleLabel.SetBounds(Px(26), Px(20), Px(500), Px(36));

  FSubtitleLabel := TLabel.Create(Self);
  FSubtitleLabel.Parent := Self;
  FSubtitleLabel.AutoSize := False;
  FSubtitleLabel.Transparent := False;
  FSubtitleLabel.Color := P.Back;
  FSubtitleLabel.Font.Name := UiFontName;
  FSubtitleLabel.Font.Size := Round(9.5 * GuiScale);
  FSubtitleLabel.Font.Color := P.TextMuted;
  FSubtitleLabel.Caption := 'Up to two files transfer at once. Select a transfer to inspect its paths and any error.';
  FSubtitleLabel.SetBounds(Px(26), Px(56), Px(860), Px(22));

  List := TRowList.Create(Self);
  List.Parent := Self;
  List.SetBounds(Px(24), Px(94), Px(872), Px(430));
  List.RowHeight := Px(74);
  List.EmptyTitle := 'No transfers yet';
  List.EmptyDetail := 'Uploads and downloads appear here while they run.';
  List.OnDrawRow := @DrawQueueRow;
  List.OnSelectionChanged := @SelectionChanged;
  FList := List;

  FLocalDetail := TLabel.Create(Self);
  FLocalDetail.Parent := Self;
  FLocalDetail.AutoSize := False;
  FLocalDetail.Transparent := False;
  FLocalDetail.Color := P.Back;
  FLocalDetail.Font.Name := UiFontName;
  FLocalDetail.Font.Size := Round(8.5 * GuiScale);
  FLocalDetail.Font.Color := P.TextMuted;
  FLocalDetail.Caption := 'Local:';
  FLocalDetail.SetBounds(Px(28), Px(540), Px(860), Px(20));

  FRemoteDetail := TLabel.Create(Self);
  FRemoteDetail.Parent := Self;
  FRemoteDetail.AutoSize := False;
  FRemoteDetail.Transparent := False;
  FRemoteDetail.Color := P.Back;
  FRemoteDetail.Font.Name := UiFontName;
  FRemoteDetail.Font.Size := Round(8.5 * GuiScale);
  FRemoteDetail.Font.Color := P.TextMuted;
  FRemoteDetail.Caption := 'Remote:';
  FRemoteDetail.SetBounds(Px(28), Px(562), Px(860), Px(20));

  FErrorDetail := TLabel.Create(Self);
  FErrorDetail.Parent := Self;
  FErrorDetail.AutoSize := False;
  FErrorDetail.Transparent := False;
  FErrorDetail.Color := P.Back;
  FErrorDetail.Font.Name := UiFontName;
  FErrorDetail.Font.Size := Round(8.5 * GuiScale);
  FErrorDetail.Font.Color := P.Danger;
  FErrorDetail.Caption := '';
  FErrorDetail.SetBounds(Px(28), Px(584), Px(860), Px(20));

  BottomY := ClientHeight - Px(22) - Px(42);
  FCancelBtn := TFlatButton.Create(Self);
  TFlatButton(FCancelBtn).Parent := Self;
  TFlatButton(FCancelBtn).Caption := 'Cancel current';
  TFlatButton(FCancelBtn).ButtonStyle := fbsSecondary;
  TFlatButton(FCancelBtn).Icon := fiClose;
  TFlatButton(FCancelBtn).OnClick := @CancelClicked;
  TFlatButton(FCancelBtn).SetBounds(Px(24), BottomY, Px(150), Px(42));

  FRetryBtn := TFlatButton.Create(Self);
  TFlatButton(FRetryBtn).Parent := Self;
  TFlatButton(FRetryBtn).Caption := 'Retry failed';
  TFlatButton(FRetryBtn).ButtonStyle := fbsSecondary;
  TFlatButton(FRetryBtn).Icon := fiRefresh;
  TFlatButton(FRetryBtn).OnClick := @RetryClicked;
  TFlatButton(FRetryBtn).SetBounds(Px(182), BottomY, Px(132), Px(42));

  FClearBtn := TFlatButton.Create(Self);
  TFlatButton(FClearBtn).Parent := Self;
  TFlatButton(FClearBtn).Caption := 'Clear finished';
  TFlatButton(FClearBtn).ButtonStyle := fbsGhost;
  TFlatButton(FClearBtn).Icon := fiTrash;
  TFlatButton(FClearBtn).OnClick := @ClearClicked;
  TFlatButton(FClearBtn).SetBounds(Px(322), BottomY, Px(142), Px(42));

  FCloseBtn := TFlatButton.Create(Self);
  TFlatButton(FCloseBtn).Parent := Self;
  TFlatButton(FCloseBtn).Caption := 'Close';
  TFlatButton(FCloseBtn).ButtonStyle := fbsPrimary;
  TFlatButton(FCloseBtn).OnClick := @CloseClicked;
  TFlatButton(FCloseBtn).SetBounds(Px(776), BottomY, Px(120), Px(42));

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 180;
  FTimer.Enabled := False;
  FTimer.OnTimer := @TimerTick;
  RefreshView;
  UpdateDetails;
  UpdateButtons;
  FTimer.Enabled := True;
end;

destructor TQueueForm.Destroy;
var
  I: Integer;
begin
  FTimer.Enabled := False;
  for I := 0 to FViews.Count - 1 do
    TObject(FViews[I]).Free;
  FViews.Free;
  inherited Destroy;
end;

function TQueueForm.SelectedView: TObject;
var
  Idx: Integer;
begin
  Result := nil;
  Idx := TRowList(FList).SelectedIndex;
  if (Idx >= 0) and (Idx < FViews.Count) then
    Result := TObject(FViews[Idx]);
end;

procedure TQueueForm.RefreshView;
var
  I: Integer;
  Task: TTransferTask;
  V: TQueueViewItem;
  OldSelId, NewSelId: string;
  NewSel: Integer;
begin
  OldSelId := FSelectedId;
  for I := 0 to FViews.Count - 1 do
    TObject(FViews[I]).Free;
  FViews.Clear;
  FQueue.Lock;
  try
    for I := 0 to FQueue.Tasks.Count - 1 do
    begin
      Task := TTransferTask(FQueue.Tasks[I]);
      V := TQueueViewItem.Create;
      V.Id := Task.Id;
      V.DisplayName := Task.DisplayName;
      V.Kind := Task.Kind;
      V.Status := Task.Status;
      V.Error := Task.Error;
      V.LocalPath := Task.LocalPath;
      V.RemotePath := Task.RemotePath;
      V.CurrentName := Task.CurrentName;
      V.Percent := Task.ProgressPercent;
      V.BytesDone := Task.BytesDone;
      V.BytesTotal := Task.BytesTotal;
      V.FilesDone := Task.FilesDone;
      V.FilesTotal := Task.FilesTotal;
      FViews.Add(V);
    end;
  finally
    FQueue.Unlock;
  end;
  TRowList(FList).RowCount := FViews.Count;
  NewSel := TRowList(FList).SelectedIndex;
  if OldSelId <> '' then
  begin
    NewSel := -1;
    for I := 0 to FViews.Count - 1 do
      if TQueueViewItem(FViews[I]).Id = OldSelId then
      begin
        NewSel := I;
        Break;
      end;
    if NewSel < 0 then
      NewSel := Min(TRowList(FList).SelectedIndex, FViews.Count - 1);
  end;
  TRowList(FList).SelectedIndex := NewSel;
  NewSelId := '';
  if (TRowList(FList).SelectedIndex >= 0) and (TRowList(FList).SelectedIndex < FViews.Count) then
    NewSelId := TQueueViewItem(FViews[TRowList(FList).SelectedIndex]).Id;
  FSelectedId := NewSelId;
  TRowList(FList).Invalidate;
  UpdateDetails;
  UpdateButtons;
end;

procedure TQueueForm.TimerTick(Sender: TObject);
begin
  RefreshView;
end;

procedure TQueueForm.SelectionChanged(Sender: TObject);
var
  V: TQueueViewItem;
begin
  V := TQueueViewItem(SelectedView);
  if V <> nil then
    FSelectedId := V.Id
  else
    FSelectedId := '';
  UpdateDetails;
end;

function QueueStatusText(Status: TTransferStatus): string;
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

function KindVerb(Kind: TTransferKind): string;
begin
  case Kind of
    tkUploadFile: Result := 'Uploading';
    tkDownloadFile: Result := 'Downloading';
    tkUploadFolder: Result := 'Uploading folder';
    tkDownloadFolder: Result := 'Downloading folder';
  end;
end;

procedure TQueueForm.DrawQueueRow(Sender: TObject; Index: Integer; ACanvas: TCanvas;
  const ARow: TRect; ASelected, AHovered, AFocused: Boolean);
var
  P: TThemePalette;
  V: TQueueViewItem;
  IconR, BarR, FillR: TRect;
  TextX, MaxW, StatusW, BarW: Integer;
  StatusText, Detail, PctText: string;
  IC: TFlatIcon;
  StatusColor: TColor;
begin
  P := Palette;
  if (Index < 0) or (Index >= FViews.Count) then
    Exit;
  V := TQueueViewItem(FViews[Index]);
  IconR := Rect(ARow.Left + Px(16), ARow.Top + Px(15), ARow.Left + Px(50), ARow.Top + Px(49));
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := P.AccentSoft;
  ACanvas.Pen.Style := psClear;
  ACanvas.Ellipse(IconR);
  ACanvas.Pen.Style := psSolid;
  if V.Kind in [tkUploadFile, tkUploadFolder] then
    IC := fiArrowUp
  else
    IC := fiArrowDown;
  DrawIconGlyph(ACanvas, IC, Rect(IconR.Left + Px(8), IconR.Top + Px(8), IconR.Right - Px(8), IconR.Bottom - Px(8)), P.Accent, Max(1, Round(1.7 * GuiScale)));
  TextX := ARow.Left + Px(62);
  StatusColor := P.TextMuted;
  case V.Status of
    tsRunning, tsCompleted: StatusColor := P.Accent;
    tsFailed: StatusColor := P.Danger;
    tsCancelled: StatusColor := P.Warning;
  end;
  if V.Status = tsRunning then
  begin
    if V.BytesTotal > 0 then
      StatusText := IntToStr(V.Percent) + '%'
    else if V.FilesTotal > 0 then
      StatusText := IntToStr(V.FilesDone) + '/' + IntToStr(V.FilesTotal)
    else
      StatusText := 'Running';
  end
  else
    StatusText := QueueStatusText(V.Status);
  ACanvas.Brush.Style := bsClear;
  ACanvas.Font.Name := UiFontName;
  ACanvas.Font.Size := Round(Max(10.0, 12.0 * GuiScale));
  ACanvas.Font.Bold := True;
  ACanvas.Font.Color := P.Text;
  StatusW := ACanvas.TextWidth(StatusText);
  ACanvas.TextOut(TextX, ARow.Top + Px(12), FitText(ACanvas, V.DisplayName, ARow.Right - Px(22) - StatusW - TextX - Px(12)));
  ACanvas.Font.Size := Round(Max(8.0, 9.5 * GuiScale));
  ACanvas.Font.Bold := True;
  ACanvas.Font.Color := StatusColor;
  ACanvas.TextOut(ARow.Right - Px(22) - StatusW, ARow.Top + Px(16), StatusText);
  ACanvas.Font.Size := Round(Max(7.5, 9.0 * GuiScale));
  ACanvas.Font.Bold := False;
  ACanvas.Font.Color := P.TextMuted;
  if V.Status = tsFailed then
    Detail := V.Error
  else if V.Status = tsRunning then
  begin
    if V.Kind in [tkUploadFile, tkDownloadFile] then
      Detail := KindVerb(V.Kind) + ' · ' + FileSizeText(V.BytesDone) + ' of ' + FileSizeText(V.BytesTotal)
    else
    begin
      Detail := KindVerb(V.Kind) + ' · ' + IntToStr(V.FilesDone) + '/' + IntToStr(V.FilesTotal) + ' files';
      if V.CurrentName <> '' then
        Detail := Detail + ' · ' + V.CurrentName;
    end;
  end
  else
    Detail := QueueStatusText(V.Status);
  ACanvas.TextOut(TextX, ARow.Top + Px(35), FitText(ACanvas, Detail, ARow.Right - Px(22) - TextX));
  if V.Status = tsRunning then
  begin
    BarR := Rect(TextX, ARow.Top + Px(53), ARow.Right - Px(22), ARow.Top + Px(59));
    FillRounded(ACanvas, BarR, Px(3), P.Control, clNone);
    if V.Percent > 0 then
    begin
      BarW := Max(Px(4), Round((BarR.Right - BarR.Left) * V.Percent / 100.0));
      FillR := Rect(BarR.Left, BarR.Top, BarR.Left + BarW, BarR.Bottom);
      FillRounded(ACanvas, FillR, Px(3), P.Accent, clNone);
    end;
  end
  else if V.Status = tsFailed then
  begin
    // Error text is already shown in the detail line.
  end;
  ACanvas.Pen.Style := psSolid;
  ACanvas.Brush.Style := bsClear;
end;

procedure TQueueForm.UpdateDetails;
var
  V: TQueueViewItem;
begin
  V := TQueueViewItem(SelectedView);
  if V = nil then
  begin
    FLocalDetail.Caption := 'Local:';
    FRemoteDetail.Caption := 'Remote:';
    FErrorDetail.Caption := '';
    Exit;
  end;
  FLocalDetail.Caption := FitText(FLocalDetail.Canvas, 'Local: ' + V.LocalPath, FLocalDetail.Width);
  FRemoteDetail.Caption := FitText(FRemoteDetail.Canvas, 'Remote: ' + V.RemotePath, FRemoteDetail.Width);
  if V.Error <> '' then
    FErrorDetail.Caption := FitText(FErrorDetail.Canvas, 'Error: ' + V.Error, FErrorDetail.Width)
  else
    FErrorDetail.Caption := '';
end;

procedure TQueueForm.UpdateButtons;
var
  I, ActiveCount, Retryable, Finished: Integer;
begin
  ActiveCount := 0;
  Retryable := 0;
  Finished := 0;
  FQueue.Lock;
  try
    for I := 0 to FQueue.Tasks.Count - 1 do
    begin
      case TTransferTask(FQueue.Tasks[I]).Status of
        tsRunning: Inc(ActiveCount);
        tsFailed, tsCancelled: Inc(Retryable);
        tsCompleted: Inc(Finished);
      end;
    end;
  finally
    FQueue.Unlock;
  end;
  TFlatButton(FCancelBtn).Enabled := ActiveCount > 0;
  TFlatButton(FRetryBtn).Enabled := Retryable > 0;
  TFlatButton(FClearBtn).Enabled := Retryable + Finished > 0;
end;

procedure TQueueForm.CancelClicked(Sender: TObject);
begin
  FQueue.CancelRunning;
  RefreshView;
end;

procedure TQueueForm.RetryClicked(Sender: TObject);
begin
  FQueue.RetryFailed;
  RefreshView;
end;

procedure TQueueForm.ClearClicked(Sender: TObject);
begin
  FQueue.ClearFinished;
  RefreshView;
end;

procedure TQueueForm.CloseClicked(Sender: TObject);
begin
  ModalResult := mrOk;
end;

procedure TQueueForm.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end;
end;

end.
