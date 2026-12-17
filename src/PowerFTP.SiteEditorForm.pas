unit PowerFTP.SiteEditorForm;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, StdCtrls, PowerFTP.Types;

function SiteEditorDialog(AOwner: TComponent; ASite: TSiteProfile; out AResult: TSiteProfile): Boolean;

implementation

uses
  Types, Graphics, Controls, LCLType, Dialogs, Math,
  PowerFTP.Theme, PowerFTP.Controls, PowerFTP.Dialogs, PowerFTP.FTPClient;

type
  TSiteEditorForm = class(TForm)
  private
    FSite: TSiteProfile;
    FNameEdit, FPortEdit, FHostEdit, FUserEdit, FPasswordEdit,
      FRemoteEdit, FLocalEdit: TThemedEdit;
    FProtocolSeg: TSegmentBar;
    FPassiveToggle, FTrustToggle: TToggleSwitch;
    FShowPassword: Boolean;
    FShowPwdBtn, FBrowseBtn, FCancelBtn, FTestBtn, FSaveBtn: TFlatButton;
    function FieldLabel(const AText: string; AX, AY, AW: Integer): TLabel;
    procedure ShowPasswordClicked(Sender: TObject);
    procedure BrowseClicked(Sender: TObject);
    procedure CancelClicked(Sender: TObject);
    procedure TestClicked(Sender: TObject);
    procedure SaveClicked(Sender: TObject);
    function ApplyFields(ATarget: TSiteProfile; out Error: string): Boolean;
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure DoShow; override;
  public
    constructor Create(AOwner: TComponent; ASite: TSiteProfile);
    destructor Destroy; override;
    property Site: TSiteProfile read FSite;
  end;

function SiteEditorDialog(AOwner: TComponent; ASite: TSiteProfile; out AResult: TSiteProfile): Boolean;
var
  F: TSiteEditorForm;
begin
  AResult := nil;
  F := TSiteEditorForm.Create(AOwner, ASite);
  try
    if F.ShowModal = mrOk then
      AResult := F.Site.Clone;
    Result := AResult <> nil;
  finally
    F.Free;
  end;
end;

constructor TSiteEditorForm.Create(AOwner: TComponent; ASite: TSiteProfile);
var
  P: TThemePalette;
  Subtitle, Note: TLabel;
begin
  inherited CreateNew(AOwner);
  P := Palette;
  if ASite <> nil then
    FSite := ASite.Clone
  else
    FSite := TSiteProfile.Create;
  if FSite.Id = '' then
    FSite.Id := SiteId;
  BorderStyle := bsDialog;
  BorderIcons := [biSystemMenu];
  Caption := 'New site';
  if ASite <> nil then
    Caption := 'Edit site';
  Color := P.Back;
  Position := poOwnerFormCenter;
  ShowInTaskBar := stNever;
  KeyPreview := True;
  Font.Name := UiFontName;
  Font.Size := Round(10 * GuiScale);
  ClientWidth := Px(660);
  ClientHeight := Px(690);

  with TLabel.Create(Self) do
  begin
    Parent := Self;
    AutoSize := False;
    Transparent := False;
    Color := P.Back;
    Font.Name := UiFontName;
    Font.Size := Round(17 * GuiScale);
    Font.Bold := True;
    Font.Color := P.Text;
    Caption := 'Site details';
    SetBounds(Px(24), Px(18), Px(500), Px(34));
  end;
  Subtitle := TLabel.Create(Self);
  Subtitle.Parent := Self;
  Subtitle.AutoSize := False;
  Subtitle.Transparent := False;
  Subtitle.Color := P.Back;
  Subtitle.Font.Name := UiFontName;
  Subtitle.Font.Size := Round(9.5 * GuiScale);
  Subtitle.Font.Color := P.TextMuted;
  Subtitle.Caption := 'Save these settings and connect with one tap. Passwords are encrypted on this computer.';
  Subtitle.SetBounds(Px(24), Px(52), Px(610), Px(22));

  FieldLabel('Site name', Px(24), Px(86), Px(300));
  FNameEdit := TThemedEdit.Create(Self);
  FNameEdit.Parent := Self;
  FNameEdit.Placeholder := 'My server';
  FNameEdit.SetBounds(Px(24), Px(106), Px(612), Px(38));

  FieldLabel('Protocol', Px(24), Px(154), Px(200));
  FieldLabel('Port', Px(468), Px(154), Px(120));
  FProtocolSeg := TSegmentBar.Create(Self);
  FProtocolSeg.Parent := Self;
  FProtocolSeg.SetBounds(Px(24), Px(174), Px(432), Px(38));
  FProtocolSeg.Items.Add('FTP');
  FProtocolSeg.Items.Add('FTPS (TLS)');
  FProtocolSeg.SelectedIndex := 0;
  if FSite.UseTLS then
    FProtocolSeg.SelectedIndex := 1;
  FPortEdit := TThemedEdit.Create(Self);
  FPortEdit.Parent := Self;
  FPortEdit.Text := IntToStr(FSite.Port);
  FPortEdit.SetBounds(Px(468), Px(174), Px(168), Px(38));

  FieldLabel('Host', Px(24), Px(226), Px(300));
  FHostEdit := TThemedEdit.Create(Self);
  FHostEdit.Parent := Self;
  FHostEdit.Placeholder := 'ftp.example.com';
  FHostEdit.Text := FSite.Host;
  FHostEdit.SetBounds(Px(24), Px(246), Px(612), Px(38));

  FieldLabel('Username', Px(24), Px(298), Px(250));
  FieldLabel('Password', Px(316), Px(298), Px(250));
  FUserEdit := TThemedEdit.Create(Self);
  FUserEdit.Parent := Self;
  FUserEdit.Placeholder := 'deploy';
  FUserEdit.Text := FSite.Username;
  FUserEdit.SetBounds(Px(24), Px(318), Px(272), Px(38));
  FPasswordEdit := TThemedEdit.Create(Self);
  FPasswordEdit.Parent := Self;
  FPasswordEdit.PasswordChar := '*';
  FPasswordEdit.Text := FSite.Password;
  FPasswordEdit.SetBounds(Px(316), Px(318), Px(232), Px(38));
  FShowPassword := False;
  FShowPwdBtn := TFlatButton.Create(Self);
  FShowPwdBtn.Parent := Self;
  FShowPwdBtn.Caption := 'Show';
  FShowPwdBtn.ButtonStyle := fbsSecondary;
  FShowPwdBtn.OnClick := @ShowPasswordClicked;
  FShowPwdBtn.SetBounds(Px(556), Px(318), Px(80), Px(38));

  FieldLabel('Remote folder', Px(24), Px(370), Px(250));
  FRemoteEdit := TThemedEdit.Create(Self);
  FRemoteEdit.Parent := Self;
  FRemoteEdit.Placeholder := '/';
  FRemoteEdit.Text := FSite.RemotePath;
  FRemoteEdit.SetBounds(Px(24), Px(390), Px(612), Px(38));

  FieldLabel('Local folder (optional)', Px(24), Px(442), Px(300));
  FLocalEdit := TThemedEdit.Create(Self);
  FLocalEdit.Parent := Self;
  FLocalEdit.Placeholder := 'Optional: start in this local folder';
  FLocalEdit.Text := FSite.LocalPath;
  FLocalEdit.SetBounds(Px(24), Px(462), Px(514), Px(38));
  FBrowseBtn := TFlatButton.Create(Self);
  FBrowseBtn.Parent := Self;
  FBrowseBtn.Caption := 'Browse';
  FBrowseBtn.ButtonStyle := fbsSecondary;
  FBrowseBtn.Icon := fiFolder;
  FBrowseBtn.OnClick := @BrowseClicked;
  FBrowseBtn.SetBounds(Px(548), Px(462), Px(88), Px(38));

  FPassiveToggle := TToggleSwitch.Create(Self);
  FPassiveToggle.Parent := Self;
  FPassiveToggle.ShowCaption := True;
  FPassiveToggle.Caption := 'Passive mode';
  FPassiveToggle.Checked := FSite.PassiveMode;
  FPassiveToggle.SetBounds(Px(24), Px(520), Px(250), Px(30));
  FTrustToggle := TToggleSwitch.Create(Self);
  FTrustToggle.Parent := Self;
  FTrustToggle.ShowCaption := True;
  FTrustToggle.Caption := 'Trust invalid TLS certificate';
  FTrustToggle.Checked := FSite.TrustInvalidCertificate;
  FTrustToggle.SetBounds(Px(310), Px(520), Px(326), Px(30));

  Note := TLabel.Create(Self);
  Note.Parent := Self;
  Note.AutoSize := False;
  Note.Transparent := False;
  Note.Color := P.Back;
  Note.Font.Name := UiFontName;
  Note.Font.Size := Round(8.5 * GuiScale);
  Note.Font.Color := P.TextMuted;
  Note.WordWrap := True;
  Note.Caption := 'FTPS uses explicit TLS (AUTH TLS) on the selected port; implicit FTPS is not supported. ' +
    'Passive mode is recommended behind firewalls and NAT routers. Only trust invalid certificates for servers you control.';
  Note.SetBounds(Px(24), Px(564), Px(612), Px(52));

  FCancelBtn := TFlatButton.Create(Self);
  FCancelBtn.Parent := Self;
  FCancelBtn.Caption := 'Cancel';
  FCancelBtn.ButtonStyle := fbsSecondary;
  FCancelBtn.OnClick := @CancelClicked;
  FCancelBtn.SetBounds(Px(244), Px(628), Px(100), Px(40));
  FTestBtn := TFlatButton.Create(Self);
  FTestBtn.Parent := Self;
  FTestBtn.Caption := 'Test connection';
  FTestBtn.ButtonStyle := fbsSecondary;
  FTestBtn.OnClick := @TestClicked;
  FTestBtn.SetBounds(Px(356), Px(628), Px(148), Px(40));
  FSaveBtn := TFlatButton.Create(Self);
  FSaveBtn.Parent := Self;
  FSaveBtn.Caption := 'Save site';
  FSaveBtn.ButtonStyle := fbsPrimary;
  FSaveBtn.Icon := fiCheck;
  FSaveBtn.OnClick := @SaveClicked;
  FSaveBtn.SetBounds(Px(516), Px(628), Px(120), Px(40));

  FNameEdit.Text := FSite.Name;
  Caption := 'New site';
  if ASite <> nil then
    Caption := 'Edit site';
  ActiveControl := FNameEdit;
end;

destructor TSiteEditorForm.Destroy;
begin
  FSite.Free;
  inherited Destroy;
end;

function TSiteEditorForm.FieldLabel(const AText: string; AX, AY, AW: Integer): TLabel;
var
  P: TThemePalette;
begin
  P := Palette;
  Result := TLabel.Create(Self);
  Result.Parent := Self;
  Result.AutoSize := False;
  Result.Transparent := False;
  Result.Color := P.Back;
  Result.Font.Name := UiFontName;
  Result.Font.Size := Round(9.0 * GuiScale);
  Result.Font.Bold := True;
  Result.Font.Color := P.TextMuted;
  Result.Caption := AText;
  Result.SetBounds(AX, AY, AW, Px(18));
end;

procedure TSiteEditorForm.DoShow;
begin
  inherited DoShow;
  FNameEdit.FocusEdit;
end;

procedure TSiteEditorForm.ShowPasswordClicked(Sender: TObject);
begin
  FShowPassword := not FShowPassword;
  if FShowPassword then
  begin
    FPasswordEdit.PasswordChar := #0;
    FShowPwdBtn.Caption := 'Hide';
  end
  else
  begin
    FPasswordEdit.PasswordChar := '*';
    FShowPwdBtn.Caption := 'Show';
  end;
end;

procedure TSiteEditorForm.BrowseClicked(Sender: TObject);
var
  Dlg: TSelectDirectoryDialog;
begin
  Dlg := TSelectDirectoryDialog.Create(Self);
  try
    Dlg.Title := 'Choose local start folder';
    if FLocalEdit.Text <> '' then
      Dlg.InitialDir := FLocalEdit.Text;
    if Dlg.Execute then
      FLocalEdit.Text := Dlg.FileName;
  finally
    Dlg.Free;
  end;
end;

procedure TSiteEditorForm.CancelClicked(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

function TSiteEditorForm.ApplyFields(ATarget: TSiteProfile; out Error: string): Boolean;
var
  Host, SiteName, PortText, RemotePath, LocalPath: string;
  Port, P: Integer;
begin
  Result := False;
  Error := '';
  Host := Trim(FHostEdit.Text);
  SiteName := Trim(FNameEdit.Text);
  PortText := Trim(FPortEdit.Text);
  RemotePath := Trim(FRemoteEdit.Text);
  LocalPath := Trim(FLocalEdit.Text);
  if Host = '' then
  begin
    Error := 'Enter the server host name or IP address.';
    Exit;
  end;
  P := StrToIntDef(PortText, 0);
  if (P < 1) or (P > 65535) then
  begin
    Error := 'Enter a port between 1 and 65535.';
    Exit;
  end;
  if LocalPath <> '' then
  begin
    if not DirectoryExists(LocalPath) then
    begin
      Error := 'The local start folder does not exist: ' + LocalPath;
      Exit;
    end;
  end;
  if RemotePath = '' then
    RemotePath := '/';
  if FProtocolSeg.SelectedIndex = 1 then
    ATarget.Protocol := ProtocolFTPS
  else
    ATarget.Protocol := ProtocolFTP;
  if SiteName = '' then
    SiteName := Host;
  ATarget.Name := SiteName;
  ATarget.Host := Host;
  ATarget.Port := P;
  ATarget.Username := Trim(FUserEdit.Text);
  ATarget.Password := FPasswordEdit.Text;
  ATarget.RemotePath := RemoteNormalizeDirectory(RemotePath);
  ATarget.LocalPath := LocalPath;
  ATarget.PassiveMode := FPassiveToggle.Checked;
  ATarget.TrustInvalidCertificate := FTrustToggle.Checked;
  Result := True;
end;

procedure TSiteEditorForm.TestClicked(Sender: TObject);
var
  Temp: TSiteProfile;
  Err: string;
  Client: TFTPClient;
  Ok, Warning: Boolean;
begin
  Temp := TSiteProfile.Create;
  Client := nil;
  try
    if not ApplyFields(Temp, Err) then
    begin
      ShowErrorDialog('Site details', Err);
      Exit;
    end;
    FTestBtn.Enabled := False;
    Screen.Cursor := crHourGlass;
    try
      Client := TFTPClient.Create(Temp);
      Ok := Client.Connect;
      Err := Client.LastError;
      Warning := Ok and (Err <> '');
      if Ok then
        Client.Disconnect;
    finally
      Screen.Cursor := crDefault;
      FTestBtn.Enabled := True;
    end;
    if Ok then
    begin
      if Warning then
        ShowInfoDialog('Connection succeeded', 'The login worked, but ' + Err)
      else
        ShowInfoDialog('Connection succeeded', 'The server accepted the connection for ' + Temp.EndpointLabel + '.');
    end
    else
      ShowErrorDialog('Connection failed', Err);
  finally
    Client.Free;
    Temp.Free;
  end;
end;

procedure TSiteEditorForm.SaveClicked(Sender: TObject);
var
  Err: string;
begin
  if not ApplyFields(FSite, Err) then
  begin
    ShowErrorDialog('Site details', Err);
    Exit;
  end;
  ModalResult := mrOk;
end;

procedure TSiteEditorForm.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end;
end;

end.
