unit PowerFTP.SettingsForm;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Controls, Forms, PowerFTP.Types;

type
  TColumnOrderList = class(TCustomControl)
  private
    FKeys: TStringList;
    FSelectedIndex: Integer;
    procedure SetSelectedIndex(AValue: Integer);
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SetOrder(const AOrder: string);
    function GetOrder: string;
    function MoveSelected(ADelta: Integer): Boolean;
    property SelectedIndex: Integer read FSelectedIndex write SetSelectedIndex;
  end;

  TColumnOrderForm = class(TForm)
  private
    FList: TColumnOrderList;
    FOrder: string;
    procedure DoneClicked(Sender: TObject);
    procedure CancelClicked(Sender: TObject);
    procedure UpClicked(Sender: TObject);
    procedure DownClicked(Sender: TObject);
    procedure ResetClicked(Sender: TObject);
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent; const AOrder: string);
    property OrderChoice: string read FOrder;
  end;

  TSettingsForm = class(TForm)
  private
    FThemeSeg: TObject;
    FZoomSeg: TObject;
    FHiddenToggle: TObject;
    FDoneBtn: TObject;
    FTheme: string;
    FZoom: Integer;
    FShowHidden: Boolean;
    FColumnOrder: string;
    FCheckUpdates: Boolean;
    procedure DoneClicked(Sender: TObject);
    procedure ColumnsClicked(Sender: TObject);
    procedure CheckClicked(Sender: TObject);
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent; Settings: TAppSettings);
    property ThemeChoice: string read FTheme;
    property ZoomChoice: Integer read FZoom;
    property ShowHiddenChoice: Boolean read FShowHidden;
    property ColumnOrderChoice: string read FColumnOrder;
    property CheckUpdatesRequested: Boolean read FCheckUpdates;
  end;

function RunSettingsDialog(AOwner: TComponent; Settings: TAppSettings;
  out ACheckUpdates: Boolean): Boolean;

implementation

uses
  Math, Types, Graphics, StdCtrls, LCLType,
  PowerFTP.Theme, PowerFTP.Controls;

function RunColumnOrderDialog(AOwner: TComponent; var AOrder: string): Boolean; forward;

function RunSettingsDialog(AOwner: TComponent; Settings: TAppSettings;
  out ACheckUpdates: Boolean): Boolean;
var
  F: TSettingsForm;
begin
  ACheckUpdates := False;
  F := TSettingsForm.Create(AOwner, Settings);
  try
    Result := F.ShowModal = mrOk;
    ACheckUpdates := F.CheckUpdatesRequested;
    if Result then
    begin
      Settings.Theme := F.ThemeChoice;
      Settings.ZoomPercent := F.ZoomChoice;
      Settings.ShowHiddenFiles := F.ShowHiddenChoice;
      Settings.ColumnOrder := NormalizeColumnOrder(F.ColumnOrderChoice);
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
  Done, ColumnsBtn, UpdateBtn: TFlatButton;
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

  ColumnsBtn := TFlatButton.Create(Self);
  ColumnsBtn.Parent := Card;
  ColumnsBtn.Caption := 'Column order…';
  ColumnsBtn.ButtonStyle := fbsSecondary;
  ColumnsBtn.OnClick := @ColumnsClicked;
  ColumnsBtn.SetBounds(Px(348), Px(212), Px(150), Px(32));

  Done := TFlatButton.Create(Self);
  Done.Parent := Self;
  Done.Caption := 'Done';
  Done.ButtonStyle := fbsPrimary;
  Done.OnClick := @DoneClicked;
  Done.SetBounds(ClientWidth - Px(24) - Px(110), ClientHeight - Px(22) - Px(38), Px(110), Px(38));

  UpdateBtn := TFlatButton.Create(Self);
  UpdateBtn.Parent := Self;
  UpdateBtn.Caption := 'Check for updates';
  UpdateBtn.ButtonStyle := fbsSecondary;
  UpdateBtn.OnClick := @CheckClicked;
  UpdateBtn.SetBounds(Px(150), Done.Top, Px(156), Px(38));

  VersionLabel := TLabel.Create(Self);
  VersionLabel.Parent := Self;
  VersionLabel.AutoSize := False;
  VersionLabel.Transparent := False;
  VersionLabel.Color := P.Back;
  VersionLabel.Font.Name := UiFontName;
  VersionLabel.Font.Size := Round(8.5 * GuiScale);
  VersionLabel.Font.Color := P.TextMuted;
  VersionLabel.Caption := 'Version ' + PowerFTPVersion;
  VersionLabel.SetBounds(Px(26), ClientHeight - Px(45), Px(116), Px(22));

  FThemeSeg := ThemeSeg;
  FZoomSeg := ZoomSeg;
  FHiddenToggle := Toggle;
  FDoneBtn := Done;
  FTheme := Settings.Theme;
  FZoom := Settings.ZoomPercent;
  FShowHidden := Settings.ShowHiddenFiles;
  FColumnOrder := NormalizeColumnOrder(Settings.ColumnOrder);
  FCheckUpdates := False;
end;

procedure TSettingsForm.ColumnsClicked(Sender: TObject);
var
  Order: string;
begin
  Order := FColumnOrder;
  if RunColumnOrderDialog(Self, Order) then
    FColumnOrder := Order;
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

procedure TSettingsForm.CheckClicked(Sender: TObject);
begin
  DoneClicked(Sender);
  FCheckUpdates := True;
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

{ TColumnOrderList }

constructor TColumnOrderList.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  TabStop := True;
  DoubleBuffered := True;
  ControlStyle := ControlStyle + [csOpaque];
  FKeys := TStringList.Create;
  FSelectedIndex := -1;
end;

destructor TColumnOrderList.Destroy;
begin
  FKeys.Free;
  inherited Destroy;
end;

procedure TColumnOrderList.SetSelectedIndex(AValue: Integer);
begin
  if AValue >= FKeys.Count then
    AValue := FKeys.Count - 1;
  if AValue < -1 then
    AValue := -1;
  if FSelectedIndex <> AValue then
  begin
    FSelectedIndex := AValue;
    Invalidate;
  end;
end;

procedure TColumnOrderList.SetOrder(const AOrder: string);
var
  Rest, Key: string;
  Comma: Integer;
begin
  FKeys.Clear;
  Rest := NormalizeColumnOrder(AOrder) + ',';
  while Rest <> '' do
  begin
    Comma := Pos(',', Rest);
    if Comma = 0 then
      Break;
    Key := Copy(Rest, 1, Comma - 1);
    Delete(Rest, 1, Comma);
    if Key <> '' then
      FKeys.Add(Key);
  end;
  if FSelectedIndex >= FKeys.Count then
    FSelectedIndex := FKeys.Count - 1;
  if FSelectedIndex < 0 then
    FSelectedIndex := 0;
  Invalidate;
end;

function TColumnOrderList.GetOrder: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to FKeys.Count - 1 do
  begin
    if Result <> '' then
      Result := Result + ',';
    Result := Result + FKeys[I];
  end;
end;

function TColumnOrderList.MoveSelected(ADelta: Integer): Boolean;
var
  Tmp: string;
begin
  Result := False;
  if (ADelta = 0) or (FSelectedIndex < 0) or (FSelectedIndex >= FKeys.Count) then
    Exit;
  if ADelta < 0 then
  begin
    if FSelectedIndex = 0 then
      Exit;
    Tmp := FKeys[FSelectedIndex];
    FKeys[FSelectedIndex] := FKeys[FSelectedIndex - 1];
    FKeys[FSelectedIndex - 1] := Tmp;
    Dec(FSelectedIndex);
  end
  else
  begin
    if FSelectedIndex >= FKeys.Count - 1 then
      Exit;
    Tmp := FKeys[FSelectedIndex];
    FKeys[FSelectedIndex] := FKeys[FSelectedIndex + 1];
    FKeys[FSelectedIndex + 1] := Tmp;
    Inc(FSelectedIndex);
  end;
  Result := True;
  Invalidate;
end;

procedure TColumnOrderList.Paint;
var
  P: TThemePalette;
  Bg: TColor;
  I, RowH, Y: Integer;
  RowR: TRect;
  Key, CaptionText: string;
begin
  P := Palette;
  if Parent <> nil then
    Bg := Parent.Color
  else
    Bg := P.Surface;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Bg;
  Canvas.FillRect(Rect(0, 0, ClientWidth, ClientHeight));
  FillRounded(Canvas, Rect(0, 0, ClientWidth, ClientHeight), Px(8), P.Surface2, P.ListBorder);
  RowH := Px(42);
  for I := 0 to FKeys.Count - 1 do
  begin
    RowR := Rect(Px(4), Px(4) + I * RowH, ClientWidth - Px(4), Px(4) + (I + 1) * RowH - Px(3));
    if I = FSelectedIndex then
      FillRounded(Canvas, RowR, Px(6), P.AccentSoft, clNone);
    Key := FKeys[I];
    CaptionText := ColumnDisplayName(Key);
    if (Key = ColumnKeyPermission) or (Key = ColumnKeyOwner) then
      CaptionText := CaptionText + '  (remote only)';
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Name := UiFontName;
    Canvas.Font.Size := Round(Max(8.0, 9.5 * GuiScale));
    Canvas.Font.Bold := I = FSelectedIndex;
    Y := RowR.Top + (RowR.Bottom - RowR.Top - Canvas.TextHeight('Ag')) div 2;
    Canvas.Font.Color := P.TextMuted;
    Canvas.TextOut(RowR.Left + Px(12), Y, IntToStr(I + 1) + '.');
    Canvas.Font.Color := P.Text;
    Canvas.TextOut(RowR.Left + Px(38), Y, CaptionText);
  end;
  if Focused then
  begin
    Canvas.Brush.Style := bsClear;
    Canvas.Pen.Style := psSolid;
    Canvas.Pen.Color := P.Accent;
    Canvas.Pen.Width := Px(2);
    Canvas.RoundRect(1, 1, ClientWidth - 1, ClientHeight - 1, Px(8), Px(8));
    Canvas.Pen.Width := 1;
  end;
end;

procedure TColumnOrderList.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Index: Integer;
begin
  inherited MouseDown(Button, Shift, X, Y);
  if (Button = mbLeft) and Enabled then
  begin
    SetFocus;
    Index := (Y - Px(4)) div Px(42);
    if (Y >= Px(4)) and (Index >= 0) and (Index < FKeys.Count) then
      SelectedIndex := Index;
  end;
end;

procedure TColumnOrderList.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if not Enabled then
    Exit;
  if (Key = VK_UP) and (ssAlt in Shift) then
  begin
    Key := 0;
    MoveSelected(-1);
    Exit;
  end;
  if (Key = VK_DOWN) and (ssAlt in Shift) then
  begin
    Key := 0;
    MoveSelected(1);
    Exit;
  end;
  case Key of
    VK_UP:
      begin
        Key := 0;
        if FSelectedIndex > 0 then
          SelectedIndex := FSelectedIndex - 1;
      end;
    VK_DOWN:
      begin
        Key := 0;
        if (FSelectedIndex >= 0) and (FSelectedIndex < FKeys.Count - 1) then
          SelectedIndex := FSelectedIndex + 1;
      end;
    VK_HOME:
      begin
        Key := 0;
        SelectedIndex := 0;
      end;
    VK_END:
      begin
        Key := 0;
        SelectedIndex := FKeys.Count - 1;
      end;
  end;
end;

{ TColumnOrderForm }

constructor TColumnOrderForm.Create(AOwner: TComponent; const AOrder: string);
var
  P: TThemePalette;
  Card: TCard;
  Title, Subtitle, HelpLabel: TLabel;
  List: TColumnOrderList;
  UpBtn, DownBtn, ResetBtn, CancelBtn, DoneBtn: TFlatButton;
begin
  inherited CreateNew(AOwner);
  P := Palette;
  BorderStyle := bsDialog;
  BorderIcons := [biSystemMenu];
  Caption := 'PowerFTP Column Order';
  Color := P.Back;
  Position := poMainFormCenter;
  ShowInTaskBar := stNever;
  KeyPreview := True;
  Font.Name := UiFontName;
  Font.Size := Round(10 * GuiScale);
  ClientWidth := Px(600);
  ClientHeight := Px(490);

  Title := TLabel.Create(Self);
  Title.Parent := Self;
  Title.AutoSize := False;
  Title.Transparent := False;
  Title.Color := P.Back;
  Title.Font.Name := UiFontName;
  Title.Font.Size := Round(16 * GuiScale);
  Title.Font.Bold := True;
  Title.Font.Color := P.Text;
  Title.Caption := 'Column order';
  Title.SetBounds(Px(26), Px(20), Px(540), Px(32));

  Subtitle := TLabel.Create(Self);
  Subtitle.Parent := Self;
  Subtitle.AutoSize := False;
  Subtitle.Transparent := False;
  Subtitle.Color := P.Back;
  Subtitle.Font.Name := UiFontName;
  Subtitle.Font.Size := Round(9.5 * GuiScale);
  Subtitle.Font.Color := P.TextMuted;
  Subtitle.Caption := 'Select a column, then move it up or down. Both grids share this order.';
  Subtitle.SetBounds(Px(26), Px(52), Px(548), Px(22));

  Card := TCard.Create(Self);
  Card.Parent := Self;
  Card.SetBounds(Px(22), Px(86), Px(556), Px(340));
  Card.CardColor := P.Surface;
  Card.BorderColor := P.Border;
  Card.CornerRadius := Px(10);

  List := TColumnOrderList.Create(Self);
  List.Parent := Card;
  List.SetBounds(Px(16), Px(16), Px(370), Px(300));

  UpBtn := TFlatButton.Create(Self);
  UpBtn.Parent := Card;
  UpBtn.Caption := 'Move up';
  UpBtn.ButtonStyle := fbsSecondary;
  UpBtn.OnClick := @UpClicked;
  UpBtn.SetBounds(Px(396), Px(16), Px(144), Px(36));

  DownBtn := TFlatButton.Create(Self);
  DownBtn.Parent := Card;
  DownBtn.Caption := 'Move down';
  DownBtn.ButtonStyle := fbsSecondary;
  DownBtn.OnClick := @DownClicked;
  DownBtn.SetBounds(Px(396), Px(60), Px(144), Px(36));

  ResetBtn := TFlatButton.Create(Self);
  ResetBtn.Parent := Card;
  ResetBtn.Caption := 'Reset order';
  ResetBtn.ButtonStyle := fbsSecondary;
  ResetBtn.OnClick := @ResetClicked;
  ResetBtn.SetBounds(Px(396), Px(104), Px(144), Px(36));

  HelpLabel := TLabel.Create(Self);
  HelpLabel.Parent := Card;
  HelpLabel.AutoSize := False;
  HelpLabel.Transparent := False;
  HelpLabel.Color := P.Surface;
  HelpLabel.Font.Name := UiFontName;
  HelpLabel.Font.Size := Round(8.5 * GuiScale);
  HelpLabel.Font.Color := P.TextMuted;
  HelpLabel.WordWrap := True;
  HelpLabel.Caption := 'Permission and Owner are remote-only columns. The local grid shows the remaining columns in the same order.';
  HelpLabel.SetBounds(Px(396), Px(154), Px(144), Px(160));

  CancelBtn := TFlatButton.Create(Self);
  CancelBtn.Parent := Self;
  CancelBtn.Caption := 'Cancel';
  CancelBtn.ButtonStyle := fbsSecondary;
  CancelBtn.OnClick := @CancelClicked;
  CancelBtn.SetBounds(ClientWidth - Px(24) - Px(96) - Px(10) - Px(96),
    ClientHeight - Px(20) - Px(38), Px(96), Px(38));

  DoneBtn := TFlatButton.Create(Self);
  DoneBtn.Parent := Self;
  DoneBtn.Caption := 'Done';
  DoneBtn.ButtonStyle := fbsPrimary;
  DoneBtn.OnClick := @DoneClicked;
  DoneBtn.SetBounds(ClientWidth - Px(24) - Px(96),
    ClientHeight - Px(20) - Px(38), Px(96), Px(38));

  FList := List;
  FList.SetOrder(AOrder);
  FOrder := FList.GetOrder;
  ActiveControl := FList;
end;

procedure TColumnOrderForm.UpClicked(Sender: TObject);
begin
  FList.MoveSelected(-1);
end;

procedure TColumnOrderForm.DownClicked(Sender: TObject);
begin
  FList.MoveSelected(1);
end;

procedure TColumnOrderForm.ResetClicked(Sender: TObject);
begin
  FList.SetOrder(DefaultColumnOrder);
  FList.SetFocus;
end;

procedure TColumnOrderForm.DoneClicked(Sender: TObject);
begin
  FOrder := FList.GetOrder;
  ModalResult := mrOk;
end;

procedure TColumnOrderForm.CancelClicked(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TColumnOrderForm.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end;
end;

function RunColumnOrderDialog(AOwner: TComponent; var AOrder: string): Boolean;
var
  F: TColumnOrderForm;
begin
  F := TColumnOrderForm.Create(AOwner, AOrder);
  try
    Result := F.ShowModal = mrOk;
    if Result then
      AOrder := F.OrderChoice;
  finally
    F.Free;
  end;
end;

end.
