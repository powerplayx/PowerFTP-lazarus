unit PowerFTP.ServeForm;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Graphics, Forms, StdCtrls, ExtCtrls, PowerFTP.Types;

type
  TServerForm = class(TForm)
  private
    FServer: TObject;
    FStorage: TObject;
    FSettings: TAppSettings;
    FInitialRoot: string;
    FRunning: Boolean;
    FTimer: TTimer;
    FTitleLabel, FSubtitleLabel, FRootLbl, FUserLbl, FPassLbl, FPortLbl, FProtoLbl, FPortHint, FProtoHint: TLabel;
    FRootEdit, FUserEdit, FPassEdit, FPortEdit: TObject;
    FProtocolSeg: TObject;
    FBrowseBtn, FShowPwdBtn, FCloseBtn, FQrBtn, FStartBtn: TObject;
    FStatusCard: TObject;
    FStatusHeading, FClientLabel, FAddressLabel, FHintLabel, FLastLabel, FWarnLabel: TLabel;
    FShowPassword: Boolean;
    FOnServerStopped: TNotifyEvent;
    procedure ProtocolChanged(Sender: TObject);
    procedure ShowPwdClicked(Sender: TObject);
    procedure BrowseClicked(Sender: TObject);
    procedure CloseClicked(Sender: TObject);
    procedure QrClicked(Sender: TObject);
    procedure StartClicked(Sender: TObject);
    procedure TimerTick(Sender: TObject);
    procedure HandleClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure SetRunningVisuals;
    procedure UpdateProtocolHint;
    procedure UpdateStatus;
    procedure SaveServeSettings;
    function CurrentRoot: string;
    function CurrentPort: Integer;
    function CurrentUseTls: Boolean;
    procedure ApplyThemeToLabels;
  public
    constructor Create(AOwner: TComponent; AStorage: TObject; ASettings: TAppSettings;
      const AInitialLocalFolder: string);
    destructor Destroy; override;
    procedure ShowForm;
    procedure StopServer;
    function ServerRunning: Boolean;
    property OnServerStopped: TNotifyEvent read FOnServerStopped write FOnServerStopped;
  end;

implementation

uses
  Types, Controls, LCLType, Dialogs, Math, blcksock,
  PowerFTP.Theme, PowerFTP.Controls, PowerFTP.Dialogs, PowerFTP.Server,
  PowerFTP.Storage, PowerFTP.QrForm;

constructor TServerForm.Create(AOwner: TComponent; AStorage: TObject; ASettings: TAppSettings;
  const AInitialLocalFolder: string);
var
  P: TThemePalette;
begin
  inherited CreateNew(AOwner);
  FStorage := AStorage;
  FSettings := ASettings;
  FInitialRoot := AInitialLocalFolder;
  FServer := TFTPServer.Create;
  FRunning := False;
  FShowPassword := False;
  P := Palette;
  BorderStyle := bsSizeable;
  Caption := 'PowerFTP Serve';
  Color := P.Back;
  Position := poMainFormCenter;
  ShowInTaskBar := stNever;
  Font.Name := UiFontName;
  Font.Size := Round(10 * GuiScale);
  ClientWidth := Px(840);
  ClientHeight := Px(830);
  Constraints.MinWidth := Px(720);
  Constraints.MinHeight := Px(760);

  FTitleLabel := TLabel.Create(Self);
  FTitleLabel.Parent := Self;
  FTitleLabel.AutoSize := False;
  FTitleLabel.Transparent := False;
  FTitleLabel.Color := P.Back;
  FTitleLabel.Font.Name := UiFontName;
  FTitleLabel.Font.Size := Round(18 * GuiScale);
  FTitleLabel.Font.Bold := True;
  FTitleLabel.Font.Color := P.Text;
  FTitleLabel.Caption := 'Receive files from another PC';
  FTitleLabel.SetBounds(Px(28), Px(20), Px(700), Px(36));

  FSubtitleLabel := TLabel.Create(Self);
  FSubtitleLabel.Parent := Self;
  FSubtitleLabel.AutoSize := False;
  FSubtitleLabel.Transparent := False;
  FSubtitleLabel.Color := P.Back;
  FSubtitleLabel.Font.Name := UiFontName;
  FSubtitleLabel.Font.Size := Round(9.5 * GuiScale);
  FSubtitleLabel.Font.Color := P.TextMuted;
  FSubtitleLabel.WordWrap := True;
  FSubtitleLabel.Caption := 'Run a lightweight file server on this PC. Another computer can upload files into the receive folder using the username, password, port, and protocol below.';
  FSubtitleLabel.SetBounds(Px(28), Px(58), Px(784), Px(42));

  FRootLbl := TLabel.Create(Self);
  FRootLbl.Parent := Self;
  FRootLbl.Caption := 'Receive into';
  FRootLbl.AutoSize := False;
  FRootLbl.Transparent := False;
  FRootLbl.Color := P.Back;
  FRootLbl.Font.Name := UiFontName;
  FRootLbl.Font.Size := Round(9.5 * GuiScale);
  FRootLbl.Font.Bold := True;
  FRootLbl.Font.Color := P.TextMuted;
  FRootLbl.SetBounds(Px(28), Px(112), Px(300), Px(20));

  FRootEdit := TThemedEdit.Create(Self);
  TThemedEdit(FRootEdit).Parent := Self;
  TThemedEdit(FRootEdit).SetBounds(Px(28), Px(134), Px(672), Px(40));
  if (FSettings.ServeRoot <> '') and DirectoryExists(FSettings.ServeRoot) then
    TThemedEdit(FRootEdit).Text := FSettings.ServeRoot
  else if AInitialLocalFolder <> '' then
    TThemedEdit(FRootEdit).Text := AInitialLocalFolder;

  FBrowseBtn := TFlatButton.Create(Self);
  TFlatButton(FBrowseBtn).Parent := Self;
  TFlatButton(FBrowseBtn).Caption := 'Browse';
  TFlatButton(FBrowseBtn).ButtonStyle := fbsSecondary;
  TFlatButton(FBrowseBtn).Icon := fiFolder;
  TFlatButton(FBrowseBtn).OnClick := @BrowseClicked;
  TFlatButton(FBrowseBtn).SetBounds(Px(712), Px(134), Px(100), Px(40));

  FUserLbl := TLabel.Create(Self);
  FUserLbl.Parent := Self;
  FUserLbl.Caption := 'Username';
  FUserLbl.AutoSize := False;
  FUserLbl.Transparent := False;
  FUserLbl.Color := P.Back;
  FUserLbl.Font.Name := UiFontName;
  FUserLbl.Font.Size := Round(9.5 * GuiScale);
  FUserLbl.Font.Bold := True;
  FUserLbl.Font.Color := P.TextMuted;
  FUserLbl.SetBounds(Px(28), Px(190), Px(300), Px(20));

  FPassLbl := TLabel.Create(Self);
  FPassLbl.Parent := Self;
  FPassLbl.Caption := 'Password';
  FPassLbl.AutoSize := False;
  FPassLbl.Transparent := False;
  FPassLbl.Color := P.Back;
  FPassLbl.Font.Name := UiFontName;
  FPassLbl.Font.Size := Round(9.5 * GuiScale);
  FPassLbl.Font.Bold := True;
  FPassLbl.Font.Color := P.TextMuted;
  FPassLbl.SetBounds(Px(350), Px(190), Px(300), Px(20));

  FUserEdit := TThemedEdit.Create(Self);
  TThemedEdit(FUserEdit).Parent := Self;
  TThemedEdit(FUserEdit).SetBounds(Px(28), Px(212), Px(310), Px(40));
  if FSettings.ServeUsername <> '' then
    TThemedEdit(FUserEdit).Text := FSettings.ServeUsername
  else
    TThemedEdit(FUserEdit).Text := 'receiver';

  FPassEdit := TThemedEdit.Create(Self);
  TThemedEdit(FPassEdit).Parent := Self;
  TThemedEdit(FPassEdit).PasswordChar := '*';
  TThemedEdit(FPassEdit).Text := FSettings.ServePassword;
  TThemedEdit(FPassEdit).SetBounds(Px(350), Px(212), Px(350), Px(40));

  FShowPwdBtn := TFlatButton.Create(Self);
  TFlatButton(FShowPwdBtn).Parent := Self;
  TFlatButton(FShowPwdBtn).Caption := 'Show';
  TFlatButton(FShowPwdBtn).ButtonStyle := fbsSecondary;
  TFlatButton(FShowPwdBtn).OnClick := @ShowPwdClicked;
  TFlatButton(FShowPwdBtn).SetBounds(Px(708), Px(212), Px(104), Px(40));

  FPortLbl := TLabel.Create(Self);
  FPortLbl.Parent := Self;
  FPortLbl.Caption := 'Port';
  FPortLbl.AutoSize := False;
  FPortLbl.Transparent := False;
  FPortLbl.Color := P.Back;
  FPortLbl.Font.Name := UiFontName;
  FPortLbl.Font.Size := Round(9.5 * GuiScale);
  FPortLbl.Font.Bold := True;
  FPortLbl.Font.Color := P.TextMuted;
  FPortLbl.SetBounds(Px(28), Px(268), Px(200), Px(20));

  FPortEdit := TThemedEdit.Create(Self);
  TThemedEdit(FPortEdit).Parent := Self;
  TThemedEdit(FPortEdit).Text := IntToStr(FSettings.ServePort);
  TThemedEdit(FPortEdit).SetBounds(Px(28), Px(290), Px(132), Px(40));

  FPortHint := TLabel.Create(Self);
  FPortHint.Parent := Self;
  FPortHint.Caption := 'Use passive FTP on the other PC.';
  FPortHint.AutoSize := False;
  FPortHint.Transparent := False;
  FPortHint.Color := P.Back;
  FPortHint.Font.Name := UiFontName;
  FPortHint.Font.Size := Round(9.0 * GuiScale);
  FPortHint.Font.Color := P.TextMuted;
  FPortHint.SetBounds(Px(176), Px(300), Px(420), Px(22));

  FProtoLbl := TLabel.Create(Self);
  FProtoLbl.Parent := Self;
  FProtoLbl.Caption := 'Protocol';
  FProtoLbl.AutoSize := False;
  FProtoLbl.Transparent := False;
  FProtoLbl.Color := P.Back;
  FProtoLbl.Font.Name := UiFontName;
  FProtoLbl.Font.Size := Round(9.5 * GuiScale);
  FProtoLbl.Font.Bold := True;
  FProtoLbl.Font.Color := P.TextMuted;
  FProtoLbl.SetBounds(Px(28), Px(346), Px(200), Px(20));

  FProtocolSeg := TSegmentBar.Create(Self);
  TSegmentBar(FProtocolSeg).Parent := Self;
  TSegmentBar(FProtocolSeg).Items.Add('FTP');
  TSegmentBar(FProtocolSeg).Items.Add('FTPS (TLS)');
  TSegmentBar(FProtocolSeg).SelectedIndex := 1;
  if not FSettings.ServeUseTls then
    TSegmentBar(FProtocolSeg).SelectedIndex := 0;
  TSegmentBar(FProtocolSeg).OnChange := @ProtocolChanged;
  TSegmentBar(FProtocolSeg).SetBounds(Px(28), Px(368), Px(336), Px(40));

  FProtoHint := TLabel.Create(Self);
  FProtoHint.Parent := Self;
  FProtoHint.AutoSize := False;
  FProtoHint.Transparent := False;
  FProtoHint.Color := P.Back;
  FProtoHint.Font.Name := UiFontName;
  FProtoHint.Font.Size := Round(9.0 * GuiScale);
  FProtoHint.Font.Color := P.TextMuted;
  FProtoHint.SetBounds(Px(380), Px(378), Px(430), Px(22));

  FStatusCard := TCard.Create(Self);
  TCard(FStatusCard).Parent := Self;
  TCard(FStatusCard).SetBounds(Px(28), Px(424), Px(784), Px(266));
  TCard(FStatusCard).CardColor := P.Surface2;
  TCard(FStatusCard).BorderColor := P.Border;
  TCard(FStatusCard).CornerRadius := Px(10);

  FStatusHeading := TLabel.Create(Self);
  FStatusHeading.Parent := TCard(FStatusCard);
  FStatusHeading.AutoSize := False;
  FStatusHeading.Transparent := False;
  FStatusHeading.Color := P.Surface2;
  FStatusHeading.Font.Name := UiFontName;
  FStatusHeading.Font.Size := Round(11.5 * GuiScale);
  FStatusHeading.Font.Bold := True;
  FStatusHeading.Font.Color := P.Accent;
  FStatusHeading.Caption := 'Server stopped';
  FStatusHeading.SetBounds(Px(18), Px(16), Px(500), Px(26));

  FClientLabel := TLabel.Create(Self);
  FClientLabel.Parent := TCard(FStatusCard);
  FClientLabel.AutoSize := False;
  FClientLabel.Transparent := False;
  FClientLabel.Color := P.Surface2;
  FClientLabel.Font.Name := UiFontName;
  FClientLabel.Font.Size := Round(9.0 * GuiScale);
  FClientLabel.Font.Color := P.TextMuted;
  FClientLabel.Alignment := taRightJustify;
  FClientLabel.Caption := '';
  FClientLabel.SetBounds(Px(500), Px(20), Px(266), Px(22));

  FAddressLabel := TLabel.Create(Self);
  FAddressLabel.Parent := TCard(FStatusCard);
  FAddressLabel.AutoSize := False;
  FAddressLabel.Transparent := False;
  FAddressLabel.Color := P.Surface2;
  FAddressLabel.Font.Name := UiFontName;
  FAddressLabel.Font.Size := Round(11.0 * GuiScale);
  FAddressLabel.Font.Bold := True;
  FAddressLabel.Font.Color := P.Accent;
  FAddressLabel.Caption := '';
  FAddressLabel.SetBounds(Px(18), Px(50), Px(748), Px(26));

  FHintLabel := TLabel.Create(Self);
  FHintLabel.Parent := TCard(FStatusCard);
  FHintLabel.AutoSize := False;
  FHintLabel.Transparent := False;
  FHintLabel.Color := P.Surface2;
  FHintLabel.Font.Name := UiFontName;
  FHintLabel.Font.Size := Round(9.0 * GuiScale);
  FHintLabel.Font.Color := P.TextMuted;
  FHintLabel.WordWrap := True;
  FHintLabel.SetBounds(Px(18), Px(82), Px(748), Px(44));

  FLastLabel := TLabel.Create(Self);
  FLastLabel.Parent := TCard(FStatusCard);
  FLastLabel.AutoSize := False;
  FLastLabel.Transparent := False;
  FLastLabel.Color := P.Surface2;
  FLastLabel.Font.Name := UiFontName;
  FLastLabel.Font.Size := Round(9.0 * GuiScale);
  FLastLabel.Font.Color := P.TextMuted;
  FLastLabel.SetBounds(Px(18), Px(134), Px(748), Px(22));

  FWarnLabel := TLabel.Create(Self);
  FWarnLabel.Parent := TCard(FStatusCard);
  FWarnLabel.AutoSize := False;
  FWarnLabel.Transparent := False;
  FWarnLabel.Color := P.Surface2;
  FWarnLabel.Font.Name := UiFontName;
  FWarnLabel.Font.Size := Round(8.5 * GuiScale);
  FWarnLabel.Font.Color := P.Warning;
  FWarnLabel.WordWrap := True;
  FWarnLabel.SetBounds(Px(18), Px(178), Px(748), Px(64));

  FCloseBtn := TFlatButton.Create(Self);
  TFlatButton(FCloseBtn).Parent := Self;
  TFlatButton(FCloseBtn).Caption := 'Close';
  TFlatButton(FCloseBtn).ButtonStyle := fbsSecondary;
  TFlatButton(FCloseBtn).OnClick := @CloseClicked;
  TFlatButton(FCloseBtn).SetBounds(Px(402), Px(766), Px(108), Px(42));

  FQrBtn := TFlatButton.Create(Self);
  TFlatButton(FQrBtn).Parent := Self;
  TFlatButton(FQrBtn).Caption := 'Show QR';
  TFlatButton(FQrBtn).ButtonStyle := fbsSecondary;
  TFlatButton(FQrBtn).Icon := fiQr;
  TFlatButton(FQrBtn).OnClick := @QrClicked;
  TFlatButton(FQrBtn).SetBounds(Px(522), Px(766), Px(118), Px(42));

  FStartBtn := TFlatButton.Create(Self);
  TFlatButton(FStartBtn).Parent := Self;
  TFlatButton(FStartBtn).Caption := 'Start server';
  TFlatButton(FStartBtn).ButtonStyle := fbsPrimary;
  TFlatButton(FStartBtn).Icon := fiPlay;
  TFlatButton(FStartBtn).OnClick := @StartClicked;
  TFlatButton(FStartBtn).SetBounds(Px(652), Px(766), Px(160), Px(42));

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 500;
  FTimer.Enabled := False;
  FTimer.OnTimer := @TimerTick;
  OnClose := @HandleClose;

  UpdateProtocolHint;
  SetRunningVisuals;
  UpdateStatus;
end;

destructor TServerForm.Destroy;
begin
  FTimer.Enabled := False;
  if FServer <> nil then
    TFTPServer(FServer).Stop;
  FServer.Free;
  inherited Destroy;
end;

procedure TServerForm.ApplyThemeToLabels;
begin
  // The form is created with the current palette and lives while Serve runs.
end;

function TServerForm.ServerRunning: Boolean;
begin
  Result := FRunning;
end;

function TServerForm.CurrentRoot: string;
begin
  Result := Trim(TThemedEdit(FRootEdit).Text);
end;

function TServerForm.CurrentPort: Integer;
begin
  Result := StrToIntDef(Trim(TThemedEdit(FPortEdit).Text), 0);
end;

function TServerForm.CurrentUseTls: Boolean;
begin
  Result := TSegmentBar(FProtocolSeg).SelectedIndex = 1;
end;

procedure TServerForm.UpdateProtocolHint;
begin
  if CurrentUseTls then
    FProtoHint.Caption := 'Explicit TLS with a self-signed certificate.'
  else
    FProtoHint.Caption := 'Plain FTP; data is not encrypted.';
end;

procedure TServerForm.ProtocolChanged(Sender: TObject);
begin
  UpdateProtocolHint;
end;

procedure TServerForm.ShowPwdClicked(Sender: TObject);
begin
  FShowPassword := not FShowPassword;
  if FShowPassword then
  begin
    TThemedEdit(FPassEdit).PasswordChar := #0;
    TFlatButton(FShowPwdBtn).Caption := 'Hide';
  end
  else
  begin
    TThemedEdit(FPassEdit).PasswordChar := '*';
    TFlatButton(FShowPwdBtn).Caption := 'Show';
  end;
end;

procedure TServerForm.BrowseClicked(Sender: TObject);
var
  Dlg: TSelectDirectoryDialog;
begin
  Dlg := TSelectDirectoryDialog.Create(Self);
  try
    Dlg.Title := 'Choose receive folder';
    if DirectoryExists(CurrentRoot) then
      Dlg.InitialDir := CurrentRoot;
    if Dlg.Execute then
      TThemedEdit(FRootEdit).Text := Dlg.FileName;
  finally
    Dlg.Free;
  end;
end;

procedure TServerForm.SetRunningVisuals;
var
  Editable: Boolean;
begin
  Editable := not FRunning;
  TThemedEdit(FRootEdit).Enabled := Editable;
  TThemedEdit(FUserEdit).Enabled := Editable;
  TThemedEdit(FPassEdit).Enabled := Editable;
  TThemedEdit(FPortEdit).Enabled := Editable;
  TSegmentBar(FProtocolSeg).Enabled := Editable;
  TFlatButton(FBrowseBtn).Enabled := Editable;
  TFlatButton(FShowPwdBtn).Enabled := Editable;
  TFlatButton(FQrBtn).Enabled := FRunning;
  if FRunning then
  begin
    TFlatButton(FStartBtn).Caption := 'Stop server';
    TFlatButton(FStartBtn).Icon := fiStop;
    TFlatButton(FStartBtn).ButtonStyle := fbsSecondary;
  end
  else
  begin
    TFlatButton(FStartBtn).Caption := 'Start server';
    TFlatButton(FStartBtn).Icon := fiPlay;
    TFlatButton(FStartBtn).ButtonStyle := fbsPrimary;
  end;
end;

procedure TServerForm.UpdateStatus;
var
  P: TThemePalette;
  Address, LastFile, Host: string;
  I: Integer;
  Addrs: TStringList;
begin
  P := Palette;
  if FRunning then
  begin
    Host := '127.0.0.1';
    Addrs := GetLanAddresses;
    try
      if Addrs.Count > 0 then
        Host := Addrs[0];
    finally
      Addrs.Free;
    end;
    if TFTPServer(FServer).UseTLS then
    begin
      FStatusHeading.Caption := 'FTPS active on port ' + IntToStr(TFTPServer(FServer).Port);
      FWarnLabel.Caption := 'FTPS uses a self-signed certificate. Use only on a trusted local network.';
      FHintLabel.Caption := 'On the other PC, choose FTPS (TLS) and trust the self-signed certificate. Passive mode is required.';
      Address := 'ftps://' + Host + ':' + IntToStr(TFTPServer(FServer).Port);
    end
    else
    begin
      FStatusHeading.Caption := 'FTP active on port ' + IntToStr(TFTPServer(FServer).Port);
      FWarnLabel.Caption := 'Plain FTP is not encrypted. Use only on a trusted local network.';
      FHintLabel.Caption := 'On the other PC, choose FTP and passive mode. Do not expose this server to the internet.';
      Address := 'ftp://' + Host + ':' + IntToStr(TFTPServer(FServer).Port);
    end;
    FAddressLabel.Caption := Address;
  end
  else
  begin
    FStatusHeading.Caption := 'Server stopped';
    FAddressLabel.Caption := '';
    FHintLabel.Caption := 'Enter a receive folder, username, password, port, and protocol, then start the server.';
    FWarnLabel.Caption := '';
  end;
  I := TFTPServer(FServer).ClientCount;
  if I = 1 then
    FClientLabel.Caption := '1 client connected'
  else if I > 1 then
    FClientLabel.Caption := IntToStr(I) + ' clients connected'
  else
    FClientLabel.Caption := '';
  LastFile := TFTPServer(FServer).LastReceivedFile;
  if FRunning and (LastFile <> '') then
    FLastLabel.Caption := 'Last received: ' + ExtractFileName(LastFile) + '  ·  ' +
      FormatDateTime('hh:nn:ss', TFTPServer(FServer).LastReceivedTime)
  else if FRunning then
    FLastLabel.Caption := 'No files received yet.'
  else
    FLastLabel.Caption := '';
  FClientLabel.Visible := FRunning;
  FLastLabel.Visible := FRunning;
  FAddressLabel.Visible := FRunning;
  FHintLabel.Visible := True;
  FWarnLabel.Visible := FRunning;
  if FRunning then
    FHintLabel.Font.Color := P.TextMuted;
end;

procedure TServerForm.TimerTick(Sender: TObject);
begin
  if FRunning then
    UpdateStatus;
end;

procedure TServerForm.SaveServeSettings;
begin
  if FSettings = nil then
    Exit;
  FSettings.ServeRoot := CurrentRoot;
  FSettings.ServeUsername := Trim(TThemedEdit(FUserEdit).Text);
  FSettings.ServePassword := TThemedEdit(FPassEdit).Text;
  FSettings.ServePort := CurrentPort;
  if FSettings.ServePort < 1 then
    FSettings.ServePort := ServerDefaultPort;
  FSettings.ServeUseTls := CurrentUseTls;
  try
    TStorage(FStorage).SaveSettings(FSettings);
  except
    // A stale saved setting should not stop an already-running server.
  end;
end;

procedure TServerForm.StartClicked(Sender: TObject);
var
  Err, Root, UserName, Password: string;
  Port: Integer;
  UseTls: Boolean;
begin
  if FRunning then
  begin
    StopServer;
    Exit;
  end;
  Root := CurrentRoot;
  UserName := Trim(TThemedEdit(FUserEdit).Text);
  Password := TThemedEdit(FPassEdit).Text;
  Port := CurrentPort;
  UseTls := CurrentUseTls;
  if Root = '' then
  begin
    ShowErrorDialog('Serve', 'Choose a receive folder.');
    Exit;
  end;
  if UserName = '' then
  begin
    ShowErrorDialog('Serve', 'Enter a username for the receiver.');
    Exit;
  end;
  if Password = '' then
  begin
    ShowErrorDialog('Serve', 'Enter a password for the receiver.');
    Exit;
  end;
  if (Port < 1) or (Port > 65535) then
  begin
    ShowErrorDialog('Serve', 'Enter a port between 1 and 65535.');
    Exit;
  end;
  if TFTPServer(FServer).Start(Root, UserName, Password, Port, UseTls, Err) then
  begin
    FRunning := True;
    SetRunningVisuals;
    UpdateStatus;
    SaveServeSettings;
    FTimer.Enabled := True;
    ShowReceiverQr(Self, Port, UseTls, UserName, Password);
  end
  else
    ShowErrorDialog('Could not start the server', Err);
end;

procedure TServerForm.StopServer;
begin
  if not FRunning then
    Exit;
  TFTPServer(FServer).Stop;
  FRunning := False;
  FTimer.Enabled := False;
  SetRunningVisuals;
  UpdateStatus;
  SaveServeSettings;
  if Assigned(FOnServerStopped) then
    FOnServerStopped(Self);
end;

procedure TServerForm.CloseClicked(Sender: TObject);
begin
  Close;
end;

procedure TServerForm.QrClicked(Sender: TObject);
var
  Root, UserName, Password: string;
begin
  if not FRunning then
    Exit;
  Root := CurrentRoot;
  UserName := Trim(TThemedEdit(FUserEdit).Text);
  Password := TThemedEdit(FPassEdit).Text;
  ShowReceiverQr(Self, TFTPServer(FServer).Port, TFTPServer(FServer).UseTLS, UserName, Password);
end;

procedure TServerForm.HandleClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  if FRunning then
  begin
    if not ConfirmDialog('PowerFTP Serve', 'The server is still running. Stop it and close the Serve window?', 'Stop server', True) then
    begin
      CloseAction := caNone;
      Exit;
    end;
    StopServer;
  end;
  if CloseAction <> caNone then
    CloseAction := caHide;
  SaveServeSettings;
end;

procedure TServerForm.ShowForm;
begin
  Show;
  BringToFront;
  if WindowState = wsMinimized then
    WindowState := wsNormal;
  UpdateStatus;
end;

end.
