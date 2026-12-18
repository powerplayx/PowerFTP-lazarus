unit PowerFTP.SettingsForm;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, PowerFTP.Types;

type
  TSettingsForm = class(TForm)
  private
    FThemeSeg: TObject;
    FZoomSeg: TObject;
    FHiddenToggle: TObject;
    FDoneBtn: TObject;
    FTheme: string;
    FZoom: Integer;
    FShowHidden: Boolean;
    procedure DoneClicked(Sender: TObject);
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent; Settings: TAppSettings);
    property ThemeChoice: string read FTheme;
    property ZoomChoice: Integer read FZoom;
    property ShowHiddenChoice: Boolean read FShowHidden;
  end;

function RunSettingsDialog(AOwner: TComponent; Settings: TAppSettings): Boolean;

implementation

uses
  Types, Graphics, Controls, StdCtrls, LCLType,
  PowerFTP.Theme, PowerFTP.Controls;

function RunSettingsDialog(AOwner: TComponent; Settings: TAppSettings): Boolean;
var
  F: TSettingsForm;
begin
  F := TSettingsForm.Create(AOwner, Settings);
  try
    Result := F.ShowModal = mrOk;
    if Result then
    begin
      Settings.Theme := F.ThemeChoice;
      Settings.ZoomPercent := F.ZoomChoice;
      Settings.ShowHiddenFiles := F.ShowHiddenChoice;
    end;
  finally
    F.Free;
  end;
end;

constructor TSettingsForm.Create(AOwner: TComponent; Settings: TAppSettings);
var
  P: TThemePalette;
  Card: TCard;
  Title, Subtitle, ThemeLabel, HiddenLabel, ZoomLabel, ZoomNote, VersionLabel: TLabel;
  ThemeSeg: TSegmentBar;
  ZoomSeg: TSegmentBar;
  Toggle: TToggleSwitch;
  Done: TFlatButton;
  HiddenDesc: TLabel;
  I: Integer;
const
  ZoomValues: array[0..3] of Integer = (80, 100, 125, 150);
begin
  inherited CreateNew(AOwner);
  P := Palette;
  BorderStyle := bsDialog;
  BorderIcons := [biSystemMenu];
  Caption := 'PowerFTP Settings';
  Color := P.Back;
  Position := poMainFormCenter;
  ShowInTaskBar := stNever;
  KeyPreview := True;
  Font.Name := UiFontName;
  Font.Size := Round(10 * GuiScale);
  ClientWidth := Px(560);
  ClientHeight := Px(500);

  Title := TLabel.Create(Self);
  Title.Parent := Self;
  Title.AutoSize := False;
  Title.Transparent := False;
  Title.Color := P.Back;
  Title.Font.Name := UiFontName;
  Title.Font.Size := Round(16 * GuiScale);
  Title.Font.Bold := True;
  Title.Font.Color := P.Text;
  Title.Caption := 'Settings';
  Title.SetBounds(Px(26), Px(20), Px(500), Px(32));

  Subtitle := TLabel.Create(Self);
  Subtitle.Parent := Self;
  Subtitle.AutoSize := False;
  Subtitle.Transparent := False;
  Subtitle.Color := P.Back;
  Subtitle.Font.Name := UiFontName;
  Subtitle.Font.Size := Round(9.5 * GuiScale);
  Subtitle.Font.Color := P.TextMuted;
  Subtitle.Caption := 'Choose the look and behaviour that suits this computer.';
  Subtitle.SetBounds(Px(26), Px(52), Px(500), Px(22));

  Card := TCard.Create(Self);
  Card.Parent := Self;
  Card.SetBounds(Px(22), Px(86), Px(516), Px(330));
  Card.CardColor := P.Surface;
  Card.BorderColor := P.Border;
  Card.CornerRadius := Px(10);

  ThemeLabel := TLabel.Create(Self);
  ThemeLabel.Parent := Card;
  ThemeLabel.AutoSize := False;
  ThemeLabel.Transparent := False;
  ThemeLabel.Color := P.Surface;
  ThemeLabel.Font.Name := UiFontName;
  ThemeLabel.Font.Size := Round(9.5 * GuiScale);
  ThemeLabel.Font.Bold := True;
  ThemeLabel.Font.Color := P.Text;
  ThemeLabel.Caption := 'Theme';
  ThemeLabel.SetBounds(Px(18), Px(18), Px(220), Px(20));

  ThemeSeg := TSegmentBar.Create(Self);
  ThemeSeg.Parent := Card;
  ThemeSeg.SetBounds(Px(18), Px(42), Px(480), Px(40));
  ThemeSeg.Items.Add('Blue');
  ThemeSeg.Items.Add('Dark');
  ThemeSeg.Items.Add('Light');
  ThemeSeg.SelectedIndex := 1;
  if LowerCase(Settings.Theme) = ThemeBlue then
    ThemeSeg.SelectedIndex := 0
  else if LowerCase(Settings.Theme) = ThemeLight then
    ThemeSeg.SelectedIndex := 2;

  HiddenLabel := TLabel.Create(Self);
  HiddenLabel.Parent := Card;
  HiddenLabel.AutoSize := False;
  HiddenLabel.Transparent := False;
  HiddenLabel.Color := P.Surface;
  HiddenLabel.Font.Name := UiFontName;
  HiddenLabel.Font.Size := Round(9.5 * GuiScale);
  HiddenLabel.Font.Bold := True;
  HiddenLabel.Font.Color := P.Text;
  HiddenLabel.Caption := 'Hidden files';
  HiddenLabel.SetBounds(Px(18), Px(106), Px(260), Px(20));

  HiddenDesc := TLabel.Create(Self);
  HiddenDesc.Parent := Card;
  HiddenDesc.AutoSize := False;
  HiddenDesc.Transparent := False;
  HiddenDesc.Color := P.Surface;
  HiddenDesc.Font.Name := UiFontName;
  HiddenDesc.Font.Size := Round(9 * GuiScale);
  HiddenDesc.Font.Color := P.TextMuted;
  HiddenDesc.Caption := 'Show dotfiles and hidden items in both panes.';
  HiddenDesc.SetBounds(Px(18), Px(128), Px(360), Px(38));
  HiddenDesc.WordWrap := True;

  Toggle := TToggleSwitch.Create(Self);
  Toggle.Parent := Card;
  Toggle.ShowCaption := True;
  Toggle.Caption := 'Show hidden files';
  Toggle.Checked := Settings.ShowHiddenFiles;
  Toggle.SetBounds(Px(18), Px(172), Px(300), Px(28));

  ZoomLabel := TLabel.Create(Self);
  ZoomLabel.Parent := Card;
  ZoomLabel.AutoSize := False;
  ZoomLabel.Transparent := False;
  ZoomLabel.Color := P.Surface;
  ZoomLabel.Font.Name := UiFontName;
  ZoomLabel.Font.Size := Round(9.5 * GuiScale);
  ZoomLabel.Font.Bold := True;
  ZoomLabel.Font.Color := P.Text;
  ZoomLabel.Caption := 'App zoom';
  ZoomLabel.SetBounds(Px(18), Px(222), Px(260), Px(20));

  ZoomSeg := TSegmentBar.Create(Self);
  ZoomSeg.Parent := Card;
  ZoomSeg.SetBounds(Px(18), Px(246), Px(480), Px(40));
  for I := 0 to 3 do
    ZoomSeg.Items.Add(IntToStr(ZoomValues[I]) + '%');
  ZoomSeg.SelectedIndex := 1;
  for I := 0 to 3 do
    if Settings.ZoomPercent = ZoomValues[I] then
      ZoomSeg.SelectedIndex := I;

  ZoomNote := TLabel.Create(Self);
  ZoomNote.Parent := Card;
  ZoomNote.AutoSize := False;
  ZoomNote.Transparent := False;
  ZoomNote.Color := P.Surface;
  ZoomNote.Font.Name := UiFontName;
  ZoomNote.Font.Size := Round(8.5 * GuiScale);
  ZoomNote.Font.Color := P.TextMuted;
  ZoomNote.Caption := 'A new zoom level takes effect after PowerFTP restarts.';
  ZoomNote.SetBounds(Px(18), Px(294), Px(480), Px(20));

  Done := TFlatButton.Create(Self);
  Done.Parent := Self;
  Done.Caption := 'Done';
  Done.ButtonStyle := fbsPrimary;
  Done.OnClick := @DoneClicked;
  Done.SetBounds(ClientWidth - Px(24) - Px(110), ClientHeight - Px(22) - Px(38), Px(110), Px(38));

  VersionLabel := TLabel.Create(Self);
  VersionLabel.Parent := Self;
  VersionLabel.AutoSize := False;
  VersionLabel.Transparent := False;
  VersionLabel.Color := P.Back;
  VersionLabel.Font.Name := UiFontName;
  VersionLabel.Font.Size := Round(8.5 * GuiScale);
  VersionLabel.Font.Color := P.TextMuted;
  VersionLabel.Caption := 'App version ' + PowerFTPVersion;
  VersionLabel.SetBounds(Px(26), ClientHeight - Px(51), Px(300), Px(22));

  FThemeSeg := ThemeSeg;
  FZoomSeg := ZoomSeg;
  FHiddenToggle := Toggle;
  FDoneBtn := Done;
  FTheme := Settings.Theme;
  FZoom := Settings.ZoomPercent;
  FShowHidden := Settings.ShowHiddenFiles;
end;

procedure TSettingsForm.DoneClicked(Sender: TObject);
var
  ThemeSeg: TSegmentBar;
  ZoomSeg: TSegmentBar;
  Toggle: TToggleSwitch;
const
  ZoomValues: array[0..3] of Integer = (80, 100, 125, 150);
begin
  ThemeSeg := TSegmentBar(FThemeSeg);
  ZoomSeg := TSegmentBar(FZoomSeg);
  Toggle := TToggleSwitch(FHiddenToggle);
  case ThemeSeg.SelectedIndex of
    0: FTheme := ThemeBlue;
    2: FTheme := ThemeLight;
  else
    FTheme := ThemeDark;
  end;
  if (ZoomSeg.SelectedIndex >= 0) and (ZoomSeg.SelectedIndex <= 3) then
    FZoom := ZoomValues[ZoomSeg.SelectedIndex];
  FShowHidden := Toggle.Checked;
  ModalResult := mrOk;
end;

procedure TSettingsForm.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end;
end;

end.
