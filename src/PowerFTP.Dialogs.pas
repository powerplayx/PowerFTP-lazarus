unit PowerFTP.Dialogs;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms;

function ConfirmDialog(const ATitle, AMessage, AConfirmText: string; ADanger: Boolean = False): Boolean;
procedure ShowErrorDialog(const ATitle, AMessage: string);
procedure ShowInfoDialog(const ATitle, AMessage: string);
function InputDialog(const ATitle, APrompt, AInitialValue, AConfirmText: string;
  out AValue: string; APassword: Boolean = False): Boolean;
function PermissionDialog(const ATitle, APrompt, AInitialMode: string;
  ACanRecurse: Boolean; out AMode: string; out ARecursive: Boolean): Boolean;
function PropertiesDialog(const ASubtitle: string; ALines: TStrings): Boolean;
function ExportOptionsDialog(out AIncludePasswords: Boolean): Boolean;

implementation

uses
  Types, Graphics, Controls, StdCtrls, LCLType, ExtCtrls, Math, Clipbrd,
  PowerFTP.Theme, PowerFTP.Controls, PowerFTP.Types;

type
  TDialogKind = (dkInfo, dkError, dkConfirm);

  TMessageForm = class(TForm)
  private
    FKind: TDialogKind;
    FTitleLabel, FMessageLabel: TLabel;
    FCancelBtn, FOkBtn: TFlatButton;
    procedure OKClicked(Sender: TObject);
    procedure CancelClicked(Sender: TObject);
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent; AKind: TDialogKind; const ATitle, AMessage, AConfirmText: string; ADanger: Boolean);
  end;

  TMeasureLabel = class(TLabel)
  public
    function RequiredHeight(AMaxWidth: Integer): Integer;
  end;

  TInputForm = class(TForm)
  private
    FTitleLabel, FPromptLabel: TLabel;
    FEdit: TThemedEdit;
    FCancelBtn, FOkBtn: TFlatButton;
    function GetValue: string;
    procedure OKClicked(Sender: TObject);
    procedure CancelClicked(Sender: TObject);
    procedure EditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent; const ATitle, APrompt, AInitialValue, AConfirmText: string; APassword: Boolean);
    property Value: string read GetValue;
  end;

  TPermissionForm = class(TForm)
  private
    FTitleLabel, FPromptLabel, FModeLabel, FHintLabel: TLabel;
    FModeEdit: TThemedEdit;
    FToggle: TToggleSwitch;
    FCancelBtn, FOkBtn: TFlatButton;
    procedure OKClicked(Sender: TObject);
    procedure CancelClicked(Sender: TObject);
    procedure EditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ModeChanged(Sender: TObject);
    procedure FormShown(Sender: TObject);
    procedure ResetHint;
    procedure TryAccept;
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent; const ATitle, APrompt, AInitialMode: string; ACanRecurse: Boolean);
  end;

  TPropertiesForm = class(TForm)
  private
    FTitleLabel, FSubtitleLabel: TLabel;
    FCard: TCard;
    FMemo: TMemo;
    FCloseBtn, FCopyBtn: TFlatButton;
    procedure CloseClicked(Sender: TObject);
    procedure CopyClicked(Sender: TObject);
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent; const ASubtitle: string; ALines: TStrings);
  end;

  TExportOptionsForm = class(TForm)
  private
    FTitleLabel, FWarningLabel: TLabel;
    FToggle: TToggleSwitch;
    FCancelBtn, FExportBtn: TFlatButton;
    procedure OKClicked(Sender: TObject);
    procedure CancelClicked(Sender: TObject);
  public
    constructor Create(AOwner: TComponent);
  end;

function DialogOwner: TComponent;
begin
  if Screen.ActiveCustomForm <> nil then
    Result := Screen.ActiveCustomForm
  else
    Result := Application.MainForm;
end;

procedure StyleLabel(ALabel: TLabel; ASize: Double; ABold: Boolean; AColor: TColor; AWidth: Integer);
begin
  ALabel.ParentFont := False;
  ALabel.Transparent := False;
  ALabel.Color := Palette.Back;
  ALabel.Font.Name := UiFontName;
  ALabel.Font.Size := Round(ASize * GuiScale);
  ALabel.Font.Bold := ABold;
  ALabel.Font.Color := AColor;
  ALabel.AutoSize := False;
  ALabel.Width := AWidth;
end;

function TMeasureLabel.RequiredHeight(AMaxWidth: Integer): Integer;
var
  NeededWidth: Integer;
begin
  CalculateSize(AMaxWidth, NeededWidth, Result);
end;

function CenterForm(AForm: TForm; AWidth, AHeight: Integer): Boolean;
begin
  AForm.ClientWidth := AWidth;
  AForm.ClientHeight := AHeight;
  AForm.Position := poOwnerFormCenter;
  AForm.ShowInTaskBar := stNever;
  Result := True;
end;

{ TMessageForm }

constructor TMessageForm.Create(AOwner: TComponent; AKind: TDialogKind; const ATitle, AMessage, AConfirmText: string; ADanger: Boolean);
var
  P: TThemePalette;
  ConfirmText: string;
  MessageHeight, MaxMessageHeight, ButtonTop: Integer;
begin
  inherited CreateNew(AOwner);
  P := Palette;
  FKind := AKind;
  BorderStyle := bsDialog;
  BorderIcons := [biSystemMenu];
  Caption := ATitle;
  Color := P.Back;
  Position := poOwnerFormCenter;
  ShowInTaskBar := stNever;
  KeyPreview := True;
  Font.Name := UiFontName;
  Font.Size := Round(10 * GuiScale);
  ClientWidth := Px(480);
  ClientHeight := Px(238);
  FTitleLabel := TLabel.Create(Self);
  FTitleLabel.Parent := Self;
  FTitleLabel.Caption := ATitle;
  StyleLabel(FTitleLabel, 16, True, P.Text, Px(420));
  FTitleLabel.SetBounds(Px(28), Px(22), Px(424), Px(32));
  FMessageLabel := TMeasureLabel.Create(Self);
  FMessageLabel.Parent := Self;
  FMessageLabel.Caption := AMessage;
  StyleLabel(FMessageLabel, 10, False, P.Text, Px(424));
  FMessageLabel.WordWrap := True;
  FMessageLabel.SetBounds(Px(28), Px(62), Px(424), Px(112));
  if AKind = dkError then
    FMessageLabel.Font.Color := P.Text;
  FCancelBtn := TFlatButton.Create(Self);
  FCancelBtn.Parent := Self;
  FCancelBtn.Caption := 'Cancel';
  FCancelBtn.ButtonStyle := fbsSecondary;
  FCancelBtn.Width := Px(104);
  FCancelBtn.Height := Px(38);
  FCancelBtn.OnClick := @CancelClicked;
  FCancelBtn.Visible := AKind = dkConfirm;
  FCancelBtn.SetBounds(Px(238), Px(188), Px(104), Px(38));
  FOkBtn := TFlatButton.Create(Self);
  FOkBtn.Parent := Self;
  ConfirmText := AConfirmText;
  if ConfirmText = '' then
  begin
    if AKind = dkConfirm then
      ConfirmText := 'OK'
    else
      ConfirmText := 'OK';
  end;
  FOkBtn.Caption := ConfirmText;
  if AKind = dkConfirm then
    FOkBtn.ButtonStyle := fbsPrimary
  else
    FOkBtn.ButtonStyle := fbsPrimary;
  if ADanger then
    FOkBtn.ButtonStyle := fbsDanger;
  FOkBtn.Icon := fiNone;
  FOkBtn.Width := Px(104);
  FOkBtn.Height := Px(38);
  FOkBtn.OnClick := @OKClicked;
  FOkBtn.SetBounds(Px(350), Px(188), Px(104), Px(38));
  MessageHeight := Max(Px(112),
    TMeasureLabel(FMessageLabel).RequiredHeight(Px(424)) + Px(6));
  MaxMessageHeight := Max(Px(112), Screen.WorkAreaHeight - Px(200));
  if MessageHeight > MaxMessageHeight then
    MessageHeight := MaxMessageHeight;
  FMessageLabel.SetBounds(Px(28), Px(62), Px(424), MessageHeight);
  ButtonTop := Px(62) + MessageHeight + Px(14);
  FCancelBtn.SetBounds(Px(238), ButtonTop, Px(104), Px(38));
  FOkBtn.SetBounds(Px(350), ButtonTop, Px(104), Px(38));
  CenterForm(Self, Px(480), ButtonTop + Px(38) + Px(12));
end;

procedure TMessageForm.OKClicked(Sender: TObject);
begin
  ModalResult := mrOk;
end;

procedure TMessageForm.CancelClicked(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TMessageForm.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end
  else if Key = VK_RETURN then
  begin
    Key := 0;
    ModalResult := mrOk;
  end;
end;

{ TInputForm }

constructor TInputForm.Create(AOwner: TComponent; const ATitle, APrompt, AInitialValue, AConfirmText: string; APassword: Boolean);
var
  P: TThemePalette;
begin
  inherited CreateNew(AOwner);
  P := Palette;
  BorderStyle := bsDialog;
  BorderIcons := [biSystemMenu];
  Caption := ATitle;
  Color := P.Back;
  Position := poOwnerFormCenter;
  ShowInTaskBar := stNever;
  KeyPreview := True;
  Font.Name := UiFontName;
  Font.Size := Round(10 * GuiScale);
  ClientWidth := Px(480);
  ClientHeight := Px(232);
  FTitleLabel := TLabel.Create(Self);
  FTitleLabel.Parent := Self;
  FTitleLabel.Caption := ATitle;
  StyleLabel(FTitleLabel, 16, True, P.Text, Px(424));
  FTitleLabel.SetBounds(Px(28), Px(22), Px(424), Px(32));
  FPromptLabel := TLabel.Create(Self);
  FPromptLabel.Parent := Self;
  FPromptLabel.Caption := APrompt;
  StyleLabel(FPromptLabel, 10, False, P.TextMuted, Px(424));
  FPromptLabel.WordWrap := True;
  FPromptLabel.SetBounds(Px(28), Px(62), Px(424), Px(42));
  FEdit := TThemedEdit.Create(Self);
  FEdit.Parent := Self;
  FEdit.SetBounds(Px(28), Px(110), Px(424), Px(40));
  FEdit.Text := AInitialValue;
  FEdit.Placeholder := '';
  if APassword then
    FEdit.PasswordChar := '*';
  FEdit.Edit.OnKeyDown := @EditKeyDown;
  FCancelBtn := TFlatButton.Create(Self);
  FCancelBtn.Parent := Self;
  FCancelBtn.Caption := 'Cancel';
  FCancelBtn.ButtonStyle := fbsSecondary;
  FCancelBtn.OnClick := @CancelClicked;
  FCancelBtn.SetBounds(Px(250), Px(174), Px(104), Px(38));
  FOkBtn := TFlatButton.Create(Self);
  FOkBtn.Parent := Self;
  FOkBtn.Caption := AConfirmText;
  if FOkBtn.Caption = '' then
    FOkBtn.Caption := 'OK';
  FOkBtn.ButtonStyle := fbsPrimary;
  FOkBtn.OnClick := @OKClicked;
  FOkBtn.SetBounds(Px(362), Px(174), Px(104), Px(38));
  CenterForm(Self, Px(480), Px(232));
end;

function TInputForm.GetValue: string;
begin
  Result := FEdit.Text;
end;

procedure TInputForm.OKClicked(Sender: TObject);
begin
  ModalResult := mrOk;
end;

procedure TInputForm.CancelClicked(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TInputForm.EditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    ModalResult := mrOk;
  end;
end;

procedure TInputForm.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end;
end;

{ TPermissionForm }

procedure TPermissionForm.ResetHint;
begin
  FHintLabel.Caption := 'Examples: 755 (folders), 644 (files). Recursive changes apply this mode to every item.';
  FHintLabel.Font.Color := Palette.TextMuted;
end;

procedure TPermissionForm.ModeChanged(Sender: TObject);
begin
  ResetHint;
end;

procedure TPermissionForm.FormShown(Sender: TObject);
begin
  FModeEdit.Edit.SetFocus;
  FModeEdit.Edit.SelectAll;
end;

procedure TPermissionForm.TryAccept;
var
  ModeValue: LongInt;
begin
  if not TryParseUnixMode(FModeEdit.Text, ModeValue) then
  begin
    FHintLabel.Caption := 'Enter 3 or 4 octal digits, such as 755 or 0644.';
    FHintLabel.Font.Color := Palette.Danger;
    FModeEdit.Edit.SetFocus;
    FModeEdit.Edit.SelectAll;
    Exit;
  end;
  ModalResult := mrOk;
end;

constructor TPermissionForm.Create(AOwner: TComponent; const ATitle, APrompt,
  AInitialMode: string; ACanRecurse: Boolean);
var
  P: TThemePalette;
begin
  inherited CreateNew(AOwner);
  P := Palette;
  BorderStyle := bsDialog;
  BorderIcons := [biSystemMenu];
  Caption := ATitle;
  Color := P.Back;
  Position := poOwnerFormCenter;
  ShowInTaskBar := stNever;
  KeyPreview := True;
  Font.Name := UiFontName;
  Font.Size := Round(10 * GuiScale);
  ClientWidth := Px(480);
  ClientHeight := Px(336);

  FTitleLabel := TLabel.Create(Self);
  FTitleLabel.Parent := Self;
  FTitleLabel.Caption := ATitle;
  StyleLabel(FTitleLabel, 16, True, P.Text, Px(424));
  FTitleLabel.SetBounds(Px(28), Px(22), Px(424), Px(32));

  FPromptLabel := TLabel.Create(Self);
  FPromptLabel.Parent := Self;
  FPromptLabel.Caption := APrompt;
  StyleLabel(FPromptLabel, 10, False, P.TextMuted, Px(424));
  FPromptLabel.WordWrap := True;
  FPromptLabel.SetBounds(Px(28), Px(62), Px(424), Px(42));

  FModeLabel := TLabel.Create(Self);
  FModeLabel.Parent := Self;
  FModeLabel.Caption := 'Octal mode';
  StyleLabel(FModeLabel, 9.5, True, P.Text, Px(424));
  FModeLabel.SetBounds(Px(28), Px(116), Px(424), Px(20));

  FModeEdit := TThemedEdit.Create(Self);
  FModeEdit.Parent := Self;
  FModeEdit.SetBounds(Px(28), Px(142), Px(424), Px(40));
  FModeEdit.Text := AInitialMode;
  FModeEdit.Placeholder := '755';
  FModeEdit.Edit.OnChange := @ModeChanged;
  FModeEdit.Edit.OnKeyDown := @EditKeyDown;

  FHintLabel := TLabel.Create(Self);
  FHintLabel.Parent := Self;
  StyleLabel(FHintLabel, 9, False, P.TextMuted, Px(424));
  FHintLabel.WordWrap := True;
  FHintLabel.SetBounds(Px(28), Px(188), Px(424), Px(40));

  FToggle := TToggleSwitch.Create(Self);
  FToggle.Parent := Self;
  FToggle.ShowCaption := True;
  FToggle.Caption := 'Include files and folders inside selected folders';
  FToggle.Checked := False;
  FToggle.Enabled := ACanRecurse;
  FToggle.Font.Name := UiFontName;
  FToggle.Font.Size := Round(9.5 * GuiScale);
  FToggle.SetBounds(Px(28), Px(238), Px(424), Px(30));

  FCancelBtn := TFlatButton.Create(Self);
  FCancelBtn.Parent := Self;
  FCancelBtn.Caption := 'Cancel';
  FCancelBtn.ButtonStyle := fbsSecondary;
  FCancelBtn.OnClick := @CancelClicked;
  FCancelBtn.SetBounds(Px(238), Px(282), Px(104), Px(38));

  FOkBtn := TFlatButton.Create(Self);
  FOkBtn.Parent := Self;
  FOkBtn.Caption := 'Apply';
  FOkBtn.ButtonStyle := fbsPrimary;
  FOkBtn.OnClick := @OKClicked;
  FOkBtn.SetBounds(Px(350), Px(282), Px(104), Px(38));

  ResetHint;
  OnShow := @FormShown;
  CenterForm(Self, Px(480), Px(336));
end;

procedure TPermissionForm.OKClicked(Sender: TObject);
begin
  TryAccept;
end;

procedure TPermissionForm.CancelClicked(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TPermissionForm.EditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    TryAccept;
  end;
end;

procedure TPermissionForm.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end;
end;

{ TPropertiesForm }

constructor TPropertiesForm.Create(AOwner: TComponent; const ASubtitle: string;
  ALines: TStrings);
var
  P: TThemePalette;
begin
  inherited CreateNew(AOwner);
  P := Palette;
  BorderStyle := bsDialog;
  BorderIcons := [biSystemMenu];
  Caption := 'Properties';
  Color := P.Back;
  Position := poOwnerFormCenter;
  ShowInTaskBar := stNever;
  KeyPreview := True;
  Font.Name := UiFontName;
  Font.Size := Round(10 * GuiScale);
  ClientWidth := Px(560);
  ClientHeight := Px(420);

  FTitleLabel := TLabel.Create(Self);
  FTitleLabel.Parent := Self;
  FTitleLabel.Caption := 'Properties';
  StyleLabel(FTitleLabel, 16, True, P.Text, Px(504));
  FTitleLabel.SetBounds(Px(28), Px(22), Px(504), Px(32));

  FSubtitleLabel := TLabel.Create(Self);
  FSubtitleLabel.Parent := Self;
  FSubtitleLabel.Caption := ASubtitle;
  StyleLabel(FSubtitleLabel, 10, False, P.TextMuted, Px(504));
  FSubtitleLabel.SetBounds(Px(28), Px(56), Px(504), Px(22));

  FCard := TCard.Create(Self);
  FCard.Parent := Self;
  FCard.CardColor := P.Surface;
  FCard.BorderColor := P.Border;
  FCard.CornerRadius := Px(10);
  FCard.SetBounds(Px(22), Px(88), Px(516), Px(260));

  FMemo := TMemo.Create(Self);
  FMemo.Parent := FCard;
  FMemo.BorderStyle := bsNone;
  FMemo.ReadOnly := True;
  FMemo.WordWrap := True;
  FMemo.ScrollBars := ssAutoVertical;
  FMemo.Color := P.Surface;
  FMemo.Font.Name := UiFontName;
  FMemo.Font.Size := Round(10 * GuiScale);
  FMemo.Font.Color := P.Text;
  FMemo.SetBounds(Px(16), Px(14), Px(484), Px(232));
  if ALines <> nil then
    FMemo.Lines.Assign(ALines);
  FMemo.SelStart := 0;

  FCloseBtn := TFlatButton.Create(Self);
  FCloseBtn.Parent := Self;
  FCloseBtn.Caption := 'Close';
  FCloseBtn.ButtonStyle := fbsPrimary;
  FCloseBtn.OnClick := @CloseClicked;
  FCloseBtn.SetBounds(ClientWidth - Px(28) - Px(104),
    ClientHeight - Px(22) - Px(38), Px(104), Px(38));

  FCopyBtn := TFlatButton.Create(Self);
  FCopyBtn.Parent := Self;
  FCopyBtn.Caption := 'Copy';
  FCopyBtn.ButtonStyle := fbsSecondary;
  FCopyBtn.OnClick := @CopyClicked;
  FCopyBtn.SetBounds(FCloseBtn.Left - Px(12) - Px(96),
    ClientHeight - Px(22) - Px(38), Px(96), Px(38));

  ActiveControl := FMemo;
end;

procedure TPropertiesForm.CloseClicked(Sender: TObject);
begin
  ModalResult := mrOk;
end;

procedure TPropertiesForm.CopyClicked(Sender: TObject);
begin
  try
    Clipboard.AsText := FMemo.Lines.Text;
  except
  end;
end;

procedure TPropertiesForm.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end;
end;

{ TExportOptionsForm }

constructor TExportOptionsForm.Create(AOwner: TComponent);
var
  P: TThemePalette;
begin
  inherited CreateNew(AOwner);
  P := Palette;
  BorderStyle := bsDialog;
  BorderIcons := [biSystemMenu];
  Caption := 'Export sites';
  Color := P.Back;
  Position := poOwnerFormCenter;
  ShowInTaskBar := stNever;
  Font.Name := UiFontName;
  Font.Size := Round(10 * GuiScale);
  ClientWidth := Px(500);
  ClientHeight := Px(250);
  FTitleLabel := TLabel.Create(Self);
  FTitleLabel.Parent := Self;
  FTitleLabel.Caption := 'Export sites';
  StyleLabel(FTitleLabel, 16, True, P.Text, Px(444));
  FTitleLabel.SetBounds(Px(28), Px(22), Px(444), Px(32));
  FWarningLabel := TLabel.Create(Self);
  FWarningLabel.Parent := Self;
  FWarningLabel.Caption := 'Passwords are left out by default. Including them writes readable passwords into the exported JSON file.';
  StyleLabel(FWarningLabel, 10, False, P.TextMuted, Px(444));
  FWarningLabel.WordWrap := True;
  FWarningLabel.SetBounds(Px(28), Px(62), Px(444), Px(64));
  FToggle := TToggleSwitch.Create(Self);
  FToggle.Parent := Self;
  FToggle.Caption := 'Include passwords (plain text)';
  FToggle.ShowCaption := True;
  FToggle.Checked := False;
  FToggle.SetBounds(Px(28), Px(132), Px(380), Px(28));
  FCancelBtn := TFlatButton.Create(Self);
  FCancelBtn.Parent := Self;
  FCancelBtn.Caption := 'Cancel';
  FCancelBtn.ButtonStyle := fbsSecondary;
  FCancelBtn.OnClick := @CancelClicked;
  FCancelBtn.SetBounds(Px(266), Px(192), Px(104), Px(38));
  FExportBtn := TFlatButton.Create(Self);
  FExportBtn.Parent := Self;
  FExportBtn.Caption := 'Export';
  FExportBtn.ButtonStyle := fbsPrimary;
  FExportBtn.OnClick := @OKClicked;
  FExportBtn.SetBounds(Px(378), Px(192), Px(104), Px(38));
  CenterForm(Self, Px(500), Px(250));
end;

procedure TExportOptionsForm.OKClicked(Sender: TObject);
begin
  ModalResult := mrOk;
end;

procedure TExportOptionsForm.CancelClicked(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

function ConfirmDialog(const ATitle, AMessage, AConfirmText: string; ADanger: Boolean): Boolean;
var
  F: TMessageForm;
begin
  F := TMessageForm.Create(DialogOwner, dkConfirm, ATitle, AMessage, AConfirmText, ADanger);
  try
    Result := F.ShowModal = mrOk;
  finally
    F.Free;
  end;
end;

procedure ShowErrorDialog(const ATitle, AMessage: string);
var
  F: TMessageForm;
begin
  F := TMessageForm.Create(DialogOwner, dkError, ATitle, AMessage, 'OK', False);
  try
    F.ShowModal;
  finally
    F.Free;
  end;
end;

procedure ShowInfoDialog(const ATitle, AMessage: string);
var
  F: TMessageForm;
begin
  F := TMessageForm.Create(DialogOwner, dkInfo, ATitle, AMessage, 'OK', False);
  try
    F.ShowModal;
  finally
    F.Free;
  end;
end;

function InputDialog(const ATitle, APrompt, AInitialValue, AConfirmText: string;
  out AValue: string; APassword: Boolean): Boolean;
var
  F: TInputForm;
begin
  AValue := '';
  F := TInputForm.Create(DialogOwner, ATitle, APrompt, AInitialValue, AConfirmText, APassword);
  try
    Result := F.ShowModal = mrOk;
    if Result then
      AValue := F.Value;
  finally
    F.Free;
  end;
end;

function PermissionDialog(const ATitle, APrompt, AInitialMode: string;
  ACanRecurse: Boolean; out AMode: string; out ARecursive: Boolean): Boolean;
var
  F: TPermissionForm;
begin
  AMode := '';
  ARecursive := False;
  F := TPermissionForm.Create(DialogOwner, ATitle, APrompt, AInitialMode, ACanRecurse);
  try
    Result := F.ShowModal = mrOk;
    if Result then
    begin
      AMode := Trim(F.FModeEdit.Text);
      ARecursive := F.FToggle.Checked;
    end;
  finally
    F.Free;
  end;
end;

function ExportOptionsDialog(out AIncludePasswords: Boolean): Boolean;
var
  F: TExportOptionsForm;
begin
  AIncludePasswords := False;
  F := TExportOptionsForm.Create(DialogOwner);
  try
    Result := F.ShowModal = mrOk;
    if Result then
      AIncludePasswords := F.FToggle.Checked;
  finally
    F.Free;
  end;
end;

function PropertiesDialog(const ASubtitle: string; ALines: TStrings): Boolean;
var
  F: TPropertiesForm;
begin
  F := TPropertiesForm.Create(DialogOwner, ASubtitle, ALines);
  try
    Result := F.ShowModal = mrOk;
  finally
    F.Free;
  end;
end;

end.
