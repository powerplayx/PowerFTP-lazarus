unit PowerFTP.UpdateForm;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, PowerFTP.Updates;

function RunUpdateDialog(AOwner: TComponent; AInitialRelease: TReleaseInfo;
  ACanInstall: Boolean; out AInstallStarted: Boolean): Boolean;

implementation

uses
  Types, Controls, Graphics, StdCtrls, ExtCtrls, LCLType, LCLIntf, Math,
  PowerFTP.Types, PowerFTP.Theme, PowerFTP.Controls, PowerFTP.Dialogs;

type
  TUpdatePhase = (upChecking, upAvailable, upUpToDate, upError,
    upDownloading, upDownloadReady, upDownloadError);

  TReleaseCheckWorker = class(TThread)
  public
    Release: TReleaseInfo;
    Error: string;
    procedure Execute; override;
    destructor Destroy; override;
  end;

  TReleaseDownloadWorker = class(TThread)
  public
    Release: TReleaseInfo;
    Destination: string;
    Error: string;
    procedure Execute; override;
  end;

  TUpdateForm = class(TForm)
  private
    FRelease: TReleaseInfo;
    FWorker: TThread;
    FPhase: TUpdatePhase;
    FCanInstall: Boolean;
    FInstallStarted: Boolean;
    FDownloadPath: string;
    FStatusLabel, FDetailLabel: TLabel;
    FNotes: TMemo;
    FProgress: TMiniProgress;
    FCloseBtn, FActionBtn, FLinkBtn: TFlatButton;
    FTimer: TTimer;
    procedure TimerTick(Sender: TObject);
    procedure ActionClicked(Sender: TObject);
    procedure LinkClicked(Sender: TObject);
    procedure CloseClicked(Sender: TObject);
    procedure FormShowHandler(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure StartCheck;
    procedure StartDownload;
    procedure ShowAvailable;
    procedure ShowUpToDate;
    procedure ShowCheckError(const AMessage: string);
    procedure ShowDownloadError(const AMessage: string);
    procedure ShowDownloaded;
    procedure SetBusyControls;
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent; AInitialRelease: TReleaseInfo;
      ACanInstall: Boolean);
    destructor Destroy; override;
  end;

function InstallerSupported: Boolean;
begin
  {$IFDEF WINDOWS}
  Result := True;
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

function RunUpdateDialog(AOwner: TComponent; AInitialRelease: TReleaseInfo;
  ACanInstall: Boolean; out AInstallStarted: Boolean): Boolean;
var
  Dialog: TUpdateForm;
begin
  AInstallStarted := False;
  Dialog := TUpdateForm.Create(AOwner, AInitialRelease, ACanInstall);
  try
    Result := Dialog.ShowModal = mrOk;
    AInstallStarted := Dialog.FInstallStarted;
  finally
    Dialog.Free;
  end;
end;

{ TReleaseCheckWorker }

procedure TReleaseCheckWorker.Execute;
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

destructor TReleaseCheckWorker.Destroy;
begin
  Release.Free;
  inherited Destroy;
end;

{ TReleaseDownloadWorker }

procedure TReleaseDownloadWorker.Execute;
begin
  try
    DownloadReleaseAsset(Release, Destination, Error);
  except
    on E: Exception do
      Error := E.Message;
  end;
end;

{ TUpdateForm }

constructor TUpdateForm.Create(AOwner: TComponent; AInitialRelease: TReleaseInfo;
  ACanInstall: Boolean);
var
  P: TThemePalette;
  TitleLabel, SubtitleLabel: TLabel;
  Card: TCard;
begin
  inherited CreateNew(AOwner);
  P := Palette;
  FRelease := AInitialRelease;
  FCanInstall := ACanInstall and InstallerSupported;
  FInstallStarted := False;
  FWorker := nil;
  FPhase := upChecking;
  FDownloadPath := '';

  BorderStyle := bsDialog;
  BorderIcons := [biSystemMenu];
  Caption := 'PowerFTP updates';
  Color := P.Back;
  Position := poOwnerFormCenter;
  ShowInTaskBar := stNever;
  KeyPreview := True;
  Font.Name := UiFontName;
  Font.Size := Round(10 * GuiScale);
  ClientWidth := Px(600);
  ClientHeight := Px(500);

  TitleLabel := TLabel.Create(Self);
  TitleLabel.Parent := Self;
  TitleLabel.AutoSize := False;
  TitleLabel.Transparent := False;
  TitleLabel.Color := P.Back;
  TitleLabel.Font.Name := UiFontName;
  TitleLabel.Font.Size := Round(16 * GuiScale);
  TitleLabel.Font.Bold := True;
  TitleLabel.Font.Color := P.Text;
  TitleLabel.Caption := 'PowerFTP updates';
  TitleLabel.SetBounds(Px(26), Px(20), Px(548), Px(32));

  SubtitleLabel := TLabel.Create(Self);
  SubtitleLabel.Parent := Self;
  SubtitleLabel.AutoSize := False;
  SubtitleLabel.Transparent := False;
  SubtitleLabel.Color := P.Back;
  SubtitleLabel.Font.Name := UiFontName;
  SubtitleLabel.Font.Size := Round(9.5 * GuiScale);
  SubtitleLabel.Font.Color := P.TextMuted;
  SubtitleLabel.Caption := 'Current version ' + PowerFTPVersion +
    '. Releases are checked on GitHub.';
  SubtitleLabel.SetBounds(Px(26), Px(52), Px(548), Px(22));

  Card := TCard.Create(Self);
  Card.Parent := Self;
  Card.SetBounds(Px(22), Px(86), Px(556), Px(318));
  Card.CardColor := P.Surface;
  Card.BorderColor := P.Border;
  Card.CornerRadius := Px(10);

  FStatusLabel := TLabel.Create(Self);
  FStatusLabel.Parent := Card;
  FStatusLabel.AutoSize := False;
  FStatusLabel.Transparent := False;
  FStatusLabel.Color := P.Surface;
  FStatusLabel.Font.Name := UiFontName;
  FStatusLabel.Font.Size := Round(12 * GuiScale);
  FStatusLabel.Font.Bold := True;
  FStatusLabel.Font.Color := P.Text;
  FStatusLabel.WordWrap := True;
  FStatusLabel.SetBounds(Px(18), Px(16), Px(520), Px(48));

  FDetailLabel := TLabel.Create(Self);
  FDetailLabel.Parent := Card;
  FDetailLabel.AutoSize := False;
  FDetailLabel.Transparent := False;
  FDetailLabel.Color := P.Surface;
  FDetailLabel.Font.Name := UiFontName;
  FDetailLabel.Font.Size := Round(9.5 * GuiScale);
  FDetailLabel.Font.Color := P.TextMuted;
  FDetailLabel.WordWrap := True;
  FDetailLabel.SetBounds(Px(18), Px(66), Px(520), Px(52));

  FNotes := TMemo.Create(Self);
  FNotes.Parent := Card;
  FNotes.BorderStyle := bsNone;
  FNotes.ReadOnly := True;
  FNotes.WordWrap := True;
  FNotes.ScrollBars := ssAutoVertical;
  FNotes.Color := P.Surface;
  FNotes.Font.Name := UiFontName;
  FNotes.Font.Size := Round(9.5 * GuiScale);
  FNotes.Font.Color := P.Text;
  FNotes.SetBounds(Px(18), Px(126), Px(520), Px(154));

  FProgress := TMiniProgress.Create(Self);
  FProgress.Parent := Card;
  FProgress.SetBounds(Px(18), Px(292), Px(520), Px(8));
  FProgress.Position := 0;
  FProgress.Visible := False;

  FCloseBtn := TFlatButton.Create(Self);
  FCloseBtn.Parent := Self;
  FCloseBtn.Caption := 'Close';
  FCloseBtn.ButtonStyle := fbsSecondary;
  FCloseBtn.OnClick := @CloseClicked;
  FCloseBtn.SetBounds(ClientWidth - Px(24) - Px(104),
    ClientHeight - Px(22) - Px(38), Px(104), Px(38));

  FActionBtn := TFlatButton.Create(Self);
  FActionBtn.Parent := Self;
  FActionBtn.Caption := 'Check again';
  FActionBtn.ButtonStyle := fbsPrimary;
  FActionBtn.OnClick := @ActionClicked;
  FActionBtn.SetBounds(FCloseBtn.Left - Px(12) - Px(188),
    FCloseBtn.Top, Px(188), Px(38));

  FLinkBtn := TFlatButton.Create(Self);
  FLinkBtn.Parent := Self;
  FLinkBtn.Caption := 'View on GitHub';
  FLinkBtn.ButtonStyle := fbsSecondary;
  FLinkBtn.OnClick := @LinkClicked;
  FLinkBtn.SetBounds(FActionBtn.Left - Px(12) - Px(146),
    FCloseBtn.Top, Px(146), Px(38));

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 100;
  FTimer.OnTimer := @TimerTick;
  FTimer.Enabled := True;

  OnShow := @FormShowHandler;
  OnCloseQuery := @FormCloseQuery;
end;

destructor TUpdateForm.Destroy;
begin
  if FTimer <> nil then
    FTimer.Enabled := False;
  if FWorker <> nil then
  begin
    FWorker.WaitFor;
    FWorker.Free;
    FWorker := nil;
  end;
  FRelease.Free;
  inherited Destroy;
end;

procedure TUpdateForm.FormShowHandler(Sender: TObject);
begin
  if FRelease <> nil then
    ShowAvailable
  else
    StartCheck;
end;

procedure TUpdateForm.SetBusyControls;
begin
  FCloseBtn.Enabled := FWorker = nil;
  FLinkBtn.Enabled := FWorker = nil;
end;

procedure TUpdateForm.StartCheck;
begin
  FPhase := upChecking;
  FProgress.Visible := False;
  FNotes.Visible := False;
  FStatusLabel.Caption := 'Checking GitHub for the latest release';
  FDetailLabel.Caption := 'Current version ' + PowerFTPVersion +
    '. GitHub is checked for a newer stable release.';
  FActionBtn.Caption := 'Checking...';
  FActionBtn.Enabled := False;
  FLinkBtn.Caption := 'View releases';
  FLinkBtn.Enabled := False;
  FWorker := TReleaseCheckWorker.Create(True);
  TReleaseCheckWorker(FWorker).Release := nil;
  TReleaseCheckWorker(FWorker).Error := '';
  TReleaseCheckWorker(FWorker).Start;
  SetBusyControls;
end;

procedure TUpdateForm.ShowAvailable;
begin
  FPhase := upAvailable;
  FProgress.Visible := False;
  FNotes.Visible := True;
  FStatusLabel.Caption := 'PowerFTP ' + FRelease.Version + ' is available';
  if FRelease.AssetUrl <> '' then
  begin
    if FCanInstall then
      FDetailLabel.Caption := 'You have ' + PowerFTPVersion +
        '. Download the Windows installer from GitHub, verify it, and start the update.'
    else
      FDetailLabel.Caption := 'You have ' + PowerFTPVersion +
        '. Download the Windows installer from GitHub. Save your work, then close PowerFTP to install it.';
  end
  else
    FDetailLabel.Caption := 'You have ' + PowerFTPVersion +
      '. This release has no Windows installer asset; open GitHub to see the available downloads.';
  if Trim(FRelease.Notes) <> '' then
    FNotes.Lines.Text := FRelease.Notes
  else
    FNotes.Lines.Text := 'This release has no published notes.';
  FNotes.SelStart := 0;
  FLinkBtn.Caption := 'View release';
  FLinkBtn.Enabled := True;
  if FRelease.AssetUrl <> '' then
  begin
    if FCanInstall then
      FActionBtn.Caption := 'Download and install'
    else
      FActionBtn.Caption := 'Download installer';
    FActionBtn.Enabled := True;
  end
  else
  begin
    FActionBtn.Caption := 'Open release page';
    FActionBtn.Enabled := True;
  end;
  SetBusyControls;
end;

procedure TUpdateForm.ShowUpToDate;
begin
  FPhase := upUpToDate;
  FProgress.Visible := False;
  FNotes.Visible := True;
  FStatusLabel.Caption := 'PowerFTP is up to date';
  FDetailLabel.Caption := 'You have the latest published version (' +
    PowerFTPVersion + ').';
  FNotes.Lines.Text := 'The latest stable GitHub release is ' +
    FRelease.TagName + '.' + LineEnding + LineEnding +
    'PowerFTP checks GitHub when it starts and whenever you choose Check for updates in Settings.';
  FNotes.SelStart := 0;
  FActionBtn.Caption := 'Check again';
  FActionBtn.Enabled := True;
  FLinkBtn.Caption := 'View releases';
  FLinkBtn.Enabled := True;
  SetBusyControls;
end;

procedure TUpdateForm.ShowCheckError(const AMessage: string);
begin
  FPhase := upError;
  FProgress.Visible := False;
  FNotes.Visible := True;
  FStatusLabel.Caption := 'Could not check for updates';
  FDetailLabel.Caption := 'GitHub could not be reached or returned an unexpected response.';
  FNotes.Lines.Text := AMessage + LineEnding + LineEnding +
    'You can still open the releases page in your browser.';
  FNotes.SelStart := 0;
  FActionBtn.Caption := 'Try again';
  FActionBtn.Enabled := True;
  FLinkBtn.Caption := 'View releases';
  FLinkBtn.Enabled := True;
  SetBusyControls;
end;

procedure TUpdateForm.ShowDownloadError(const AMessage: string);
begin
  FPhase := upDownloadError;
  FProgress.Visible := False;
  FNotes.Visible := True;
  FStatusLabel.Caption := 'The update download failed';
  FDetailLabel.Caption := 'The installer was not started and no update was applied.';
  FNotes.Lines.Text := AMessage + LineEnding + LineEnding +
    'You can try the download again or get the installer from GitHub.';
  FNotes.SelStart := 0;
  FActionBtn.Caption := 'Try again';
  FActionBtn.Enabled := FRelease.AssetUrl <> '';
  FLinkBtn.Caption := 'View release';
  FLinkBtn.Enabled := True;
  SetBusyControls;
end;

procedure TUpdateForm.ShowDownloaded;
begin
  FPhase := upDownloadReady;
  FProgress.Visible := True;
  FProgress.Position := 100;
  FNotes.Visible := True;
  if FCanInstall then
  begin
    if InstallerSupported then
    begin
      if OpenDocument(FDownloadPath) then
      begin
        FInstallStarted := True;
        ModalResult := mrOk;
        Exit;
      end;
      ShowDownloadError('The installer was downloaded and verified, but Windows could not start it.');
      FPhase := upDownloadReady;
      FDetailLabel.Caption := 'The installer was saved to:';
      FNotes.Lines.Text := FDownloadPath + LineEnding + LineEnding +
        'Open that file manually to finish the update.';
      FActionBtn.Caption := 'Open installer';
      FActionBtn.Enabled := True;
      FLinkBtn.Caption := 'View release';
      FLinkBtn.Enabled := True;
      Exit;
    end;
  end;
  FStatusLabel.Caption := 'The installer is ready';
  FDetailLabel.Caption := 'Downloaded and verified. Save your work and close PowerFTP before installing.';
  FNotes.Lines.Text := 'Installer saved to:' + LineEnding + FDownloadPath +
    LineEnding + LineEnding +
    'The installer starts the normal PowerFTP setup. Your saved sites and settings remain in place.';
  FNotes.SelStart := 0;
  FActionBtn.Caption := 'Open installer';
  FActionBtn.Enabled := True;
  FLinkBtn.Caption := 'View release';
  FLinkBtn.Enabled := True;
  SetBusyControls;
end;

procedure TUpdateForm.StartDownload;
var
  ConfirmText, Prompt: string;
  Worker: TReleaseDownloadWorker;
begin
  if (FRelease = nil) or (FRelease.AssetUrl = '') then
  begin
    OpenDocument(FRelease.HtmlUrl);
    Exit;
  end;
  if FCanInstall then
  begin
    Prompt := 'PowerFTP ' + FRelease.Version +
      ' will be downloaded from GitHub and verified. The installer will start and PowerFTP will close. Continue?';
    ConfirmText := 'Download and install';
  end
  else
  begin
    Prompt := 'PowerFTP ' + FRelease.Version +
      ' will be downloaded from GitHub and verified. Save your work and close PowerFTP before running the installer. Continue?';
    ConfirmText := 'Download installer';
  end;
  if not ConfirmDialog('Install update', Prompt, ConfirmText, False) then
    Exit;

  FPhase := upDownloading;
  FProgress.Visible := True;
  FProgress.Position := 0;
  FNotes.Visible := False;
  FStatusLabel.Caption := 'Downloading PowerFTP ' + FRelease.Version;
  FDetailLabel.Caption := 'Downloading and verifying ' + FRelease.AssetName +
    ' from GitHub...';
  FActionBtn.Caption := 'Downloading...';
  FActionBtn.Enabled := False;
  FLinkBtn.Enabled := False;
  FDownloadPath := IncludeTrailingPathDelimiter(GetTempDir) +
    'PowerFTP-Update' + PathDelim + FRelease.AssetName;
  Worker := TReleaseDownloadWorker.Create(True);
  FWorker := Worker;
  Worker.Release := FRelease;
  Worker.Destination := FDownloadPath;
  Worker.Error := '';
  Worker.Start;
  SetBusyControls;
end;

procedure TUpdateForm.TimerTick(Sender: TObject);
var
  CheckWorker: TReleaseCheckWorker;
  DownloadWorker: TReleaseDownloadWorker;
  NewRelease: TReleaseInfo;
  ErrorText: string;
  PartPath: string;
  Stream: TFileStream;
  BytesSoFar: Int64;
begin
  if (FWorker = nil) or not FWorker.Finished then
  begin
    if (FPhase = upDownloading) and FProgress.Visible then
    begin
      PartPath := FDownloadPath + '.part';
      BytesSoFar := -1;
      try
        if FileExists(PartPath) then
        begin
          Stream := TFileStream.Create(PartPath, fmOpenRead or fmShareDenyNone);
          try
            BytesSoFar := Stream.Size;
          finally
            Stream.Free;
          end;
        end;
      except
        BytesSoFar := -1;
      end;
      if BytesSoFar < 0 then
      begin
        FProgress.Position := (FProgress.Position + 5) mod 100;
      end
      else if FRelease.AssetSize > 0 then
        FProgress.Position := Min(100, (BytesSoFar * 100) div FRelease.AssetSize)
      else
        FProgress.Position := (FProgress.Position + 5) mod 100;
    end;
    Exit;
  end;

  if FWorker is TReleaseCheckWorker then
  begin
    CheckWorker := TReleaseCheckWorker(FWorker);
    FWorker := nil;
    CheckWorker.WaitFor;
    ErrorText := CheckWorker.Error;
    NewRelease := CheckWorker.Release;
    CheckWorker.Release := nil;
    CheckWorker.Free;
    if (ErrorText <> '') or (NewRelease = nil) then
    begin
      NewRelease.Free;
      if ErrorText = '' then
        ErrorText := 'The release information was empty.';
      FRelease.Free;
      FRelease := nil;
      ShowCheckError(ErrorText);
      Exit;
    end;
    FRelease.Free;
    FRelease := NewRelease;
    if CompareVersions(FRelease.Version, PowerFTPVersion) > 0 then
      ShowAvailable
    else
      ShowUpToDate;
  end
  else if FWorker is TReleaseDownloadWorker then
  begin
    DownloadWorker := TReleaseDownloadWorker(FWorker);
    FWorker := nil;
    DownloadWorker.WaitFor;
    ErrorText := DownloadWorker.Error;
    DownloadWorker.Free;
    if ErrorText <> '' then
      ShowDownloadError(ErrorText)
    else
      ShowDownloaded;
  end;
end;

procedure TUpdateForm.ActionClicked(Sender: TObject);
begin
  case FPhase of
    upAvailable, upDownloadError:
      if (FRelease <> nil) and (FRelease.AssetUrl <> '') then
        StartDownload
      else if FRelease <> nil then
        OpenDocument(FRelease.HtmlUrl);
    upError, upUpToDate:
      begin
        FRelease.Free;
        FRelease := nil;
        StartCheck;
      end;
    upDownloadReady:
      if FileExists(FDownloadPath) then
      begin
        if OpenDocument(FDownloadPath) then
        begin
          FStatusLabel.Caption := 'The installer has started';
          FDetailLabel.Caption := 'Finish the update in the installer, then close PowerFTP if it is still open.';
          FActionBtn.Enabled := False;
        end
        else
          ShowErrorDialog('Could not start installer',
            'Open this file manually to install the update:' + LineEnding +
            FDownloadPath);
      end;
  end;
end;

procedure TUpdateForm.LinkClicked(Sender: TObject);
begin
  if (FRelease <> nil) and (FRelease.HtmlUrl <> '') then
    OpenDocument(FRelease.HtmlUrl)
  else
    OpenDocument(PowerFTPReleasesUrl);
end;

procedure TUpdateForm.CloseClicked(Sender: TObject);
begin
  if FWorker = nil then
    ModalResult := mrCancel;
end;

procedure TUpdateForm.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := FWorker = nil;
end;

procedure TUpdateForm.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if (Key = VK_ESCAPE) and (FWorker = nil) then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end;
end;

end.
