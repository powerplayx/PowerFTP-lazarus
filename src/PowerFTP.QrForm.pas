unit PowerFTP.QrForm;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Graphics, Forms, Controls, StdCtrls;

function GetLanAddresses: TStringList;
procedure ShowReceiverQr(AOwner: TComponent; APort: Integer; AUseTls: Boolean;
  const AUsername, APassword: string);

implementation

uses
  Types, LCLType, Math, dialogs, blcksock, synamisc, Sockets,
  PowerFTP.Types, PowerFTP.Theme, PowerFTP.Controls, PowerFTP.MenuPopup, FPQRCodeGen;

type
  TQrView = class(TCustomControl)
  private
    FData: string;
    procedure SetData(const Value: string);
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    property Data: string read FData write SetData;
  end;

  TQrForm = class(TForm)
  private
    FAddressBtn: TFlatButton;
    FAddresses: TStringList;
    FHost: string;
    FPort: Integer;
    FUseTls: Boolean;
    FUsername: string;
    FPassword: string;
    FQr: TQrView;
    FMenu: TMenuPopup;
    FCaptionLabel: TLabel;
    procedure AddressClicked(Sender: TObject);
    procedure MenuChosen(Command: Integer);
    procedure UpdateInvite;
    procedure ModalCloseClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent; APort: Integer; AUseTls: Boolean;
      const AUsername, APassword: string);
    destructor Destroy; override;
  end;

function PrimaryIPv4: string;
var
  FD: TSocket;
  SA: TInetSockAddr;
  Len: TSockLen;
begin
  Result := '';
  FD := fpSocket(AF_INET, SOCK_DGRAM, 0);
  if FD < 0 then
    Exit;
  try
    FillChar(SA, SizeOf(SA), 0);
    SA.sin_family := AF_INET;
    SA.sin_port := htons(53);
    SA.sin_addr := StrToNetAddr('8.8.8.8');
    if fpConnect(FD, PSockAddr(@SA), SizeOf(SA)) = 0 then
    begin
      FillChar(SA, SizeOf(SA), 0);
      Len := SizeOf(SA);
      if fpGetSockName(FD, PSockAddr(@SA), @Len) = 0 then
        Result := NetAddrToStr(SA.sin_addr);
    end;
  finally
    CloseSocket(FD);
  end;
end;

function GetLanAddresses: TStringList;
var
  IP: string;
  Raw: string;
  Parts: TStringList;
  I: Integer;
  procedure Add(const Value: string);
  var
    S: string;
  begin
    S := Trim(Value);
    if S = '' then
      Exit;
    if Pos(':', S) > 0 then
      Exit;
    if (Pos('0.0.0.0', S) = 1) or (Pos('255.', S) = 1) then
      Exit;
    if Result.IndexOf(S) >= 0 then
      Exit;
    Result.Add(S);
  end;
begin
  Result := TStringList.Create;
  // The route lookup gives the address other LAN hosts can reach this PC on.
  Add(PrimaryIPv4);
  try
    Raw := GetLocalIPs;
    Parts := TStringList.Create;
    try
      Parts.Delimiter := ',';
      Parts.StrictDelimiter := True;
      Parts.DelimitedText := Raw;
      for I := 0 to Parts.Count - 1 do
      begin
        IP := Trim(Parts[I]);
        if (IP = '') or (Pos(':', IP) > 0) then
          Continue;
        if (Pos('127.', IP) = 1) or (Pos('169.254.', IP) = 1) then
          Continue;
        Add(IP);
      end;
    finally
      Parts.Free;
    end;
  except
  end;
  // Loopback is offered last for same-machine testing.
  Add('127.0.0.1');
end;

{ TQrView }

constructor TQrView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  DoubleBuffered := True;
  ControlStyle := ControlStyle + [csOpaque];
  FData := '';
end;

procedure TQrView.SetData(const Value: string);
begin
  if FData <> Value then
  begin
    FData := Value;
    Invalidate;
  end;
end;

procedure TQrView.Paint;
var
  Gen: TQRCodeGenerator;
  N, Quiet, Total, Cell, OffsetX, OffsetY, X, Y: Integer;
  R: TRect;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := clWhite;
  Canvas.Pen.Style := psClear;
  Canvas.AntialiasingMode := amOff;
  FillRounded(Canvas, Rect(0, 0, ClientWidth, ClientHeight), Px(20), clWhite, clNone);
  if FData = '' then
    Exit;
  Gen := TQRCodeGenerator.Create;
  try
    try
      Gen.ErrorCorrectionLevel := EccMEDIUM;
      Gen.MinVersion := 1;
      Gen.MaxVersion := 40;
      Gen.Mask := mpAuto;
      Gen.BoostErrorCorrectionLevel := True;
      Gen.Generate(FData);
      N := Gen.Size;
      Quiet := 4;
      Total := N + Quiet * 2;
      Cell := Min((ClientWidth - Px(20)) div Total, (ClientHeight - Px(20)) div Total);
      if Cell < 1 then
        Cell := 1;
      OffsetX := (ClientWidth - Total * Cell) div 2;
      OffsetY := (ClientHeight - Total * Cell) div 2;
      Canvas.Brush.Style := bsSolid;
      Canvas.Brush.Color := clBlack;
      Canvas.Pen.Style := psClear;
      for Y := 0 to N - 1 do
        for X := 0 to N - 1 do
          if Gen.Bits[X, Y] then
          begin
            R := Rect(OffsetX + (X + Quiet) * Cell, OffsetY + (Y + Quiet) * Cell,
              OffsetX + (X + Quiet + 1) * Cell, OffsetY + (Y + Quiet + 1) * Cell);
            Canvas.FillRect(R);
          end;
    except
      Canvas.Brush.Style := bsClear;
      Canvas.Font.Name := UiFontName;
      Canvas.Font.Size := Round(10 * GuiScale);
      Canvas.Font.Color := clBlack;
      Canvas.TextOut(Px(20), Px(20), 'Could not create the QR code.');
    end;
  finally
    Gen.Free;
  end;
end;

{ TQrForm }

constructor TQrForm.Create(AOwner: TComponent; APort: Integer; AUseTls: Boolean;
  const AUsername, APassword: string);
var
  P: TThemePalette;
  TitleLbl, DescLbl, AddrLabel, WarningLbl, DoneBtn: TObject;
  I: Integer;
begin
  inherited CreateNew(AOwner);
  FPort := APort;
  FUseTls := AUseTls;
  FUsername := AUsername;
  FPassword := APassword;
  P := Palette;
  FAddresses := GetLanAddresses;
  if FAddresses.Count > 0 then
    FHost := FAddresses[0]
  else
    FHost := '127.0.0.1';
  BorderStyle := bsDialog;
  BorderIcons := [biSystemMenu];
  Caption := 'PowerFTP Receiver QR';
  Color := P.Back;
  Position := poOwnerFormCenter;
  ShowInTaskBar := stNever;
  Font.Name := UiFontName;
  Font.Size := Round(10 * GuiScale);
  ClientWidth := Px(640);
  ClientHeight := Px(760);

  TitleLbl := TLabel.Create(Self);
  TLabel(TitleLbl).Parent := Self;
  TLabel(TitleLbl).AutoSize := False;
  TLabel(TitleLbl).Transparent := False;
  TLabel(TitleLbl).Color := P.Back;
  TLabel(TitleLbl).Font.Name := UiFontName;
  TLabel(TitleLbl).Font.Size := Round(17 * GuiScale);
  TLabel(TitleLbl).Font.Bold := True;
  TLabel(TitleLbl).Font.Color := P.Text;
  TLabel(TitleLbl).Caption := 'Receiver ready';
  TLabel(TitleLbl).Alignment := taCenter;
  TLabel(TitleLbl).SetBounds(Px(20), Px(18), ClientWidth - Px(40), Px(34));

  DescLbl := TLabel.Create(Self);
  TLabel(DescLbl).Parent := Self;
  TLabel(DescLbl).AutoSize := False;
  TLabel(DescLbl).Transparent := False;
  TLabel(DescLbl).Color := P.Back;
  TLabel(DescLbl).Font.Name := UiFontName;
  TLabel(DescLbl).Font.Size := Round(9.5 * GuiScale);
  TLabel(DescLbl).Font.Color := P.TextMuted;
  TLabel(DescLbl).WordWrap := True;
  TLabel(DescLbl).Alignment := taCenter;
  TLabel(DescLbl).Caption := 'Scan this QR code with PowerFTP mobile. It creates a site named "Receiver #<date and time>" and connects automatically.';
  TLabel(DescLbl).SetBounds(Px(36), Px(58), ClientWidth - Px(72), Px(44));

  AddrLabel := TLabel.Create(Self);
  TLabel(AddrLabel).Parent := Self;
  TLabel(AddrLabel).AutoSize := False;
  TLabel(AddrLabel).Transparent := False;
  TLabel(AddrLabel).Color := P.Back;
  TLabel(AddrLabel).Font.Name := UiFontName;
  TLabel(AddrLabel).Font.Size := Round(9.5 * GuiScale);
  TLabel(AddrLabel).Font.Bold := True;
  TLabel(AddrLabel).Font.Color := P.TextMuted;
  TLabel(AddrLabel).Caption := 'Address';
  TLabel(AddrLabel).SetBounds(Px(34), Px(126), Px(100), Px(26));

  FAddressBtn := TFlatButton.Create(Self);
  FAddressBtn.Parent := Self;
  FAddressBtn.ButtonStyle := fbsSecondary;
  FAddressBtn.Icon := fiChevronDown;
  FAddressBtn.IconPosition := fipRight;
  FAddressBtn.Caption := FHost;
  FAddressBtn.OnClick := @AddressClicked;
  FAddressBtn.SetBounds(Px(126), Px(120), Px(260), Px(38));

  FQr := TQrView.Create(Self);
  FQr.Parent := Self;
  FQr.SetBounds((ClientWidth - Px(344)) div 2, Px(174), Px(344), Px(344));

  FCaptionLabel := TLabel.Create(Self);
  FCaptionLabel.Parent := Self;
  FCaptionLabel.AutoSize := False;
  FCaptionLabel.Transparent := False;
  FCaptionLabel.Color := P.Back;
  FCaptionLabel.Font.Name := UiFontName;
  FCaptionLabel.Font.Size := Round(11 * GuiScale);
  FCaptionLabel.Font.Bold := True;
  FCaptionLabel.Font.Color := P.Text;
  FCaptionLabel.Alignment := taCenter;
  FCaptionLabel.SetBounds(Px(24), Px(532), ClientWidth - Px(48), Px(26));

  WarningLbl := TLabel.Create(Self);
  TLabel(WarningLbl).Parent := Self;
  TLabel(WarningLbl).AutoSize := False;
  TLabel(WarningLbl).Transparent := False;
  TLabel(WarningLbl).Color := P.Back;
  TLabel(WarningLbl).Font.Name := UiFontName;
  TLabel(WarningLbl).Font.Size := Round(8.5 * GuiScale);
  TLabel(WarningLbl).Font.Color := P.TextMuted;
  TLabel(WarningLbl).WordWrap := True;
  TLabel(WarningLbl).Alignment := taCenter;
  TLabel(WarningLbl).Caption := 'This code contains the receiver username and password. Keep it private, and use it only on a trusted local network.';
  TLabel(WarningLbl).SetBounds(Px(48), Px(570), ClientWidth - Px(96), Px(48));

  DoneBtn := TFlatButton.Create(Self);
  TFlatButton(DoneBtn).Parent := Self;
  TFlatButton(DoneBtn).Caption := 'Done';
  TFlatButton(DoneBtn).ButtonStyle := fbsPrimary;
  TFlatButton(DoneBtn).OnClick := @ModalCloseClick;
  TFlatButton(DoneBtn).SetBounds(ClientWidth - Px(28) - Px(118), ClientHeight - Px(26) - Px(40), Px(118), Px(40));

  FMenu := TMenuPopup.Create(nil);
  FMenu.OnChoose := @MenuChosen;
  UpdateInvite;
end;

destructor TQrForm.Destroy;
begin
  FMenu.Free;
  FAddresses.Free;
  inherited Destroy;
end;

procedure TQrForm.ModalCloseClick(Sender: TObject);
begin
  ModalResult := mrOk;
end;

procedure TQrForm.AddressClicked(Sender: TObject);
var
  I: Integer;
begin
  if FAddresses = nil then
    Exit;
  FMenu.ClearItems;
  for I := 0 to FAddresses.Count - 1 do
    FMenu.AddItem(FAddresses[I], 300 + I, '', FAddresses[I] = FHost);
  FMenu.ShowAt(FAddressBtn.ClientToScreen(Point(0, FAddressBtn.Height)).X,
    FAddressBtn.ClientToScreen(Point(0, FAddressBtn.Height)).Y + Px(2));
end;

procedure TQrForm.MenuChosen(Command: Integer);
var
  I: Integer;
begin
  I := Command - 300;
  if (I >= 0) and (I < FAddresses.Count) then
  begin
    FHost := FAddresses[I];
    FAddressBtn.Caption := FHost;
    UpdateInvite;
  end;
end;

procedure TQrForm.UpdateInvite;
var
  Invite: TReceiverInvite;
  Link, Proto: string;
begin
  Invite := TReceiverInvite.Create;
  try
    Invite.Host := FHost;
    Invite.Port := FPort;
    Invite.UseTls := FUseTls;
    Invite.Username := FUsername;
    Invite.Password := FPassword;
    Invite.RemotePath := '/';
    Invite.PassiveMode := True;
    Invite.TrustInvalidCertificate := FUseTls;
    Link := ReceiverLinkEncode(Invite);
    if FUseTls then
      Proto := 'FTPS'
    else
      Proto := 'FTP';
    FQr.Data := Link;
    FCaptionLabel.Caption := Proto + '  ·  ' + FHost + ':' + IntToStr(FPort) + '  ·  user ' + FUsername;
  finally
    Invite.Free;
  end;
end;

procedure ShowReceiverQr(AOwner: TComponent; APort: Integer; AUseTls: Boolean;
  const AUsername, APassword: string);
var
  F: TQrForm;
begin
  F := TQrForm.Create(AOwner, APort, AUseTls, AUsername, APassword);
  try
    F.ShowModal;
  finally
    F.Free;
  end;
end;

end.
