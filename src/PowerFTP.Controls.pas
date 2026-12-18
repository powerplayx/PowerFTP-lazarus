unit PowerFTP.Controls;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Graphics, Controls, Forms, StdCtrls, Math, LCLType,
  PowerFTP.Theme;

type
  TFlatButtonStyle = (fbsPrimary, fbsSecondary, fbsGhost, fbsDanger, fbsAccentSoft);
  TFlatIconPosition = (fipLeft, fipRight);
  TFlatIcon = (fiNone, fiArrowUp, fiArrowDown, fiArrowLeft, fiArrowRight,
    fiRefresh, fiFolder, fiFolderPlus, fiPencil, fiTrash, fiServe, fiQueue,
    fiGear, fiSites, fiExport, fiImport, fiRoot, fiChevronDown, fiClose,
    fiCheck, fiAdd, fiDuplicate, fiUse, fiQr, fiPlay, fiStop, fiBrowse,
    fiSun, fiMoon, fiKey);

  TWordWrap = (wwNone);

  TFlatButton = class(TCustomControl)
  private
    FCaption: string;
    FButtonStyle: TFlatButtonStyle;
    FIcon: TFlatIcon;
    FIconPosition: TFlatIconPosition;
    FMouseInside: Boolean;
    FDown: Boolean;
    procedure SetCaption(const Value: string);
    procedure SetButtonStyle(const Value: TFlatButtonStyle);
    procedure SetIcon(const Value: TFlatIcon);
    procedure SetIconPosition(const Value: TFlatIconPosition);
  protected
    procedure Paint; override;
    procedure MouseEnter; override;
    procedure MouseLeave; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure EnabledChanged; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ApplyTheme;
    property Caption: string read FCaption write SetCaption;
    property ButtonStyle: TFlatButtonStyle read FButtonStyle write SetButtonStyle;
    property Icon: TFlatIcon read FIcon write SetIcon;
    property IconPosition: TFlatIconPosition read FIconPosition write SetIconPosition;
  end;

  TSegmentBar = class(TCustomControl)
  private
    FItems: TStringList;
    FSelectedIndex: Integer;
    FOnChange: TNotifyEvent;
    procedure SetSelectedIndex(const Value: Integer);
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure EnabledChanged; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SelectIndex(Index: Integer; FireEvent: Boolean);
    procedure ApplyTheme;
    property Items: TStringList read FItems;
    property SelectedIndex: Integer read FSelectedIndex write SetSelectedIndex;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

  TToggleSwitch = class(TCustomControl)
  private
    FChecked: Boolean;
    FCaption: string;
    FShowCaption: Boolean;
    FOnChange: TNotifyEvent;
    procedure SetChecked(const Value: Boolean);
    procedure SetCaption(const Value: string);
    procedure SetShowCaption(const Value: Boolean);
    procedure Toggle;
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure EnabledChanged; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ApplyTheme;
    property Checked: Boolean read FChecked write SetChecked;
    property Caption: string read FCaption write SetCaption;
    property ShowCaption: Boolean read FShowCaption write SetShowCaption;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

  TCard = class(TCustomControl)
  private
    FCardColor: TColor;
    FBorderColor: TColor;
    FCornerRadius: Integer;
    FDrawBorder: Boolean;
    procedure SetCardColor(const Value: TColor);
    procedure SetBorderColor(const Value: TColor);
    procedure SetCornerRadius(const Value: Integer);
    procedure SetDrawBorder(const Value: Boolean);
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ApplyTheme;
    property CardColor: TColor read FCardColor write SetCardColor;
    property BorderColor: TColor read FBorderColor write SetBorderColor;
    property CornerRadius: Integer read FCornerRadius write SetCornerRadius;
    property DrawBorder: Boolean read FDrawBorder write SetDrawBorder;
  end;

  TStatusPill = class(TCustomControl)
  private
    FActive: Boolean;
    FText: string;
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure SetActive(AValue: Boolean; const AText: string = '');
    procedure ApplyTheme;
    property Active: Boolean read FActive;
  end;

  TLogo = class(TCustomControl)
  private
    FBadgeSize: Integer;
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ApplyTheme;
    property BadgeSize: Integer read FBadgeSize write FBadgeSize;
  end;

  TMiniProgress = class(TCustomControl)
  private
    FPosition: Integer;
    procedure SetPosition(const Value: Integer);
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ApplyTheme;
    property Position: Integer read FPosition write SetPosition;
  end;

  TThemedEdit = class(TCustomControl)
  private
    FEdit: TEdit;
    FPlaceholder: string;
    FOnChange: TNotifyEvent;
    FUpdating: Boolean;
    FEditFocused: Boolean;
    FPasswordChar: Char;
    procedure SetText(const Value: string);
    function GetText: string;
    procedure SetPlaceholder(const Value: string);
    procedure SetPasswordChar(const Value: Char);
    procedure EditChange(Sender: TObject);
    procedure EditEnter(Sender: TObject);
    procedure EditExit(Sender: TObject);
    procedure UpdateLayout;
  protected
    procedure Paint; override;
    procedure Resize; override;
    procedure SetParent(AParent: TWinControl); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure EnabledChanged; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ApplyTheme;
    procedure FocusEdit;
    property Edit: TEdit read FEdit;
    property Text: string read GetText write SetText;
    property Placeholder: string read FPlaceholder write SetPlaceholder;
    property PasswordChar: Char read FPasswordChar write SetPasswordChar;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

function FitText(ACanvas: TCanvas; const Text: string; MaxWidth: Integer): string;
procedure DrawIconGlyph(ACanvas: TCanvas; Icon: TFlatIcon; const R: TRect; Color: TColor; Thickness: Integer = 2);

implementation

function FitText(ACanvas: TCanvas; const Text: string; MaxWidth: Integer): string;
begin
  Result := Text;
  if (MaxWidth <= 0) or (ACanvas.TextWidth(Result) <= MaxWidth) then
    Exit;
  while (Length(Result) > 0) and (ACanvas.TextWidth(Result + '…') > MaxWidth) do
    Delete(Result, Length(Result), 1);
  if Length(Result) = 0 then
    Result := '…'
  else
    Result := Result + '…';
end;

procedure DrawIconGlyph(ACanvas: TCanvas; Icon: TFlatIcon; const R: TRect; Color: TColor; Thickness: Integer = 2);
var
  CX, CY, S, Half, I: Integer;
  X1, Y1, X2, Y2: Integer;

  procedure Line(AX1, AY1, AX2, AY2: Integer);
  begin
    ACanvas.Line(AX1, AY1, AX2, AY2);
  end;

begin
  if Icon = fiNone then
    Exit;
  CX := (R.Left + R.Right) div 2;
  CY := (R.Top + R.Bottom) div 2;
  S := Min(R.Right - R.Left, R.Bottom - R.Top);
  Half := S div 2;
  ACanvas.AntialiasingMode := amOn;
  ACanvas.Pen.Style := psSolid;
  ACanvas.Pen.Color := Color;
  ACanvas.Pen.Width := Max(1, Thickness);
  ACanvas.Pen.JoinStyle := pjsRound;
  ACanvas.Pen.EndCap := pecRound;
  ACanvas.Brush.Style := bsClear;
  case Icon of
    fiArrowUp:
      begin
        Line(CX, CY + Half - 1, CX, CY - Half + 2);
        Line(CX, CY - Half + 2, CX - Half + 3, CY - Half div 3);
        Line(CX, CY - Half + 2, CX + Half - 3, CY - Half div 3);
      end;
    fiArrowDown:
      begin
        Line(CX, CY - Half + 1, CX, CY + Half - 2);
        Line(CX, CY + Half - 2, CX - Half + 3, CY + Half div 3);
        Line(CX, CY + Half - 2, CX + Half - 3, CY + Half div 3);
      end;
    fiArrowLeft:
      begin
        Line(CX + Half - 1, CY, CX - Half + 2, CY);
        Line(CX - Half + 2, CY, CX - Half div 3, CY - Half + 3);
        Line(CX - Half + 2, CY, CX - Half div 3, CY + Half - 3);
      end;
    fiArrowRight:
      begin
        Line(CX - Half + 1, CY, CX + Half - 2, CY);
        Line(CX + Half - 2, CY, CX + Half div 3, CY - Half + 3);
        Line(CX + Half - 2, CY, CX + Half div 3, CY + Half - 3);
      end;
    fiRefresh:
      begin
        X1 := 0; Y1 := 0;
        for I := 0 to 24 do
        begin
          X2 := CX + Round(Cos(DegToRad(40 + I * 290 / 24.0)) * (Half - 3));
          Y2 := CY + Round(Sin(DegToRad(40 + I * 290 / 24.0)) * (Half - 3));
          if I > 0 then
            Line(X1, Y1, X2, Y2);
          X1 := X2;
          Y1 := Y2;
        end;
        // Arrowhead at the end of the arc.
        Line(X1, Y1, X1 - Round(Cos(DegToRad(330)) * 5) - Half div 3, Y1 - Round(Sin(DegToRad(330)) * 5) + Half div 4);
        Line(X1, Y1, X1 - Round(Cos(DegToRad(330)) * 5) + Half div 4, Y1 - Round(Sin(DegToRad(330)) * 5) - Half div 4);
      end;
    fiFolder, fiFolderPlus, fiBrowse:
      begin
        ACanvas.Pen.JoinStyle := pjsRound;
        ACanvas.Polyline([Point(CX - Half + 1, CY + Half - 4),
          Point(CX - Half + 1, CY - Half + 4),
          Point(CX - 2, CY - Half + 4),
          Point(CX + 1, CY - 2),
          Point(CX + Half - 1, CY - 2),
          Point(CX + Half - 1, CY + Half - 4),
          Point(CX - Half + 1, CY + Half - 4)]);
        if Icon = fiFolderPlus then
        begin
          Line(CX, CY - 3, CX, CY + 4);
          Line(CX - 3, CY + 1, CX + 3, CY + 1);
        end;
      end;
    fiPencil:
      begin
        Line(CX - Half + 3, CY + Half - 3, CX + Half - 2, CY - Half + 2);
        Line(CX - Half + 2, CY + Half - 4, CX - Half + 5, CY + Half - 1);
        Line(CX + Half - 4, CY - Half + 1, CX + Half - 1, CY - Half + 4);
      end;
    fiTrash:
      begin
        Line(CX - Half + 2, CY - Half + 4, CX + Half - 2, CY - Half + 4);
        Line(CX - 2, CY - Half + 2, CX + 2, CY - Half + 2);
        Line(CX - Half + 4, CY - Half + 4, CX - Half + 5, CY + Half - 2);
        Line(CX + Half - 4, CY - Half + 4, CX + Half - 5, CY + Half - 2);
        Line(CX - Half + 5, CY + Half - 2, CX + Half - 5, CY + Half - 2);
        Line(CX - 2, CY - Half + 6, CX - 2, CY + Half - 4);
        Line(CX + 2, CY - Half + 6, CX + 2, CY + Half - 4);
      end;
    fiServe:
      begin
        ACanvas.RoundRect(CX - Half + 2, CY - Half + 1, CX + Half - 2, CY - 2, 2, 2);
        ACanvas.RoundRect(CX - Half + 2, CY + 2, CX + Half - 2, CY + Half - 1, 2, 2);
        ACanvas.Pixels[CX + Half - 5, CY - Half + 4] := Color;
        ACanvas.Pixels[CX + Half - 5, CY + 5] := Color;
      end;
    fiQueue:
      begin
        for I := 0 to 2 do
        begin
          Y1 := CY - Half + 4 + I * 5;
          Line(CX - Half + 4, Y1, CX + Half - 1, Y1);
          ACanvas.Pixels[CX - Half + 1, Y1] := Color;
        end;
      end;
    fiGear:
      begin
        ACanvas.Ellipse(CX - 3, CY - 3, CX + 4, CY + 4);
        for I := 0 to 7 do
        begin
          X1 := CX + Round(Cos(I * Pi / 4) * 4);
          Y1 := CY + Round(Sin(I * Pi / 4) * 4);
          X2 := CX + Round(Cos(I * Pi / 4) * 6);
          Y2 := CY + Round(Sin(I * Pi / 4) * 6);
          Line(X1, Y1, X2, Y2);
        end;
      end;
    fiSites:
      begin
        ACanvas.RoundRect(CX - Half + 2, CY - Half + 2, CX + Half - 2, CY - 2, 2, 2);
        ACanvas.RoundRect(CX - Half + 2, CY + 2, CX + Half - 2, CY + Half - 2, 2, 2);
        Line(CX - Half + 5, CY - Half + 5, CX + Half - 5, CY - Half + 5);
        Line(CX - Half + 5, CY + 5, CX + Half - 5, CY + 5);
      end;
    fiExport:
      begin
        Line(CX - Half + 3, CY, CX, CY - Half + 3);
        Line(CX, CY - Half + 3, CX + Half - 3, CY);
        Line(CX, CY - Half + 3, CX, CY + 4);
        Line(CX - Half + 4, CY + 2, CX - Half + 4, CY + Half - 2);
        Line(CX + Half - 4, CY + 2, CX + Half - 4, CY + Half - 2);
        Line(CX - Half + 4, CY + Half - 2, CX + Half - 4, CY + Half - 2);
      end;
    fiImport:
      begin
        Line(CX - Half + 3, CY, CX, CY + Half - 3);
        Line(CX, CY + Half - 3, CX + Half - 3, CY);
        Line(CX, CY - Half + 2, CX, CY + Half - 3);
        Line(CX - Half + 4, CY - 4, CX - Half + 4, CY + Half - 2);
        Line(CX + Half - 4, CY - 4, CX + Half - 4, CY + Half - 2);
        Line(CX - Half + 4, CY + Half - 2, CX + Half - 4, CY + Half - 2);
      end;
    fiRoot:
      begin
        Line(CX - Half + 2, CY, CX, CY - Half + 2);
        Line(CX, CY - Half + 2, CX + Half - 2, CY);
        Line(CX - Half + 4, CY, CX - Half + 4, CY + Half - 2);
        Line(CX + Half - 4, CY, CX + Half - 4, CY + Half - 2);
        Line(CX - Half + 4, CY + Half - 2, CX + Half - 4, CY + Half - 2);
        ACanvas.Rectangle(CX - 2, CY, CX + 2, CY + Half - 3);
      end;
    fiChevronDown:
      begin
        Line(CX - 4, CY - 2, CX, CY + 2);
        Line(CX, CY + 2, CX + 4, CY - 2);
      end;
    fiClose:
      begin
        Line(CX - Half + 3, CY - Half + 3, CX + Half - 3, CY + Half - 3);
        Line(CX + Half - 3, CY - Half + 3, CX - Half + 3, CY + Half - 3);
      end;
    fiCheck, fiUse:
      begin
        Line(CX - Half + 3, CY, CX - 1, CY + Half - 4);
        Line(CX - 1, CY + Half - 4, CX + Half - 3, CY - Half + 3);
      end;
    fiAdd:
      begin
        Line(CX - Half + 2, CY, CX + Half - 2, CY);
        Line(CX, CY - Half + 2, CX, CY + Half - 2);
      end;
    fiDuplicate:
      begin
        ACanvas.Rectangle(CX - Half + 2, CY - Half + 4, CX + 4, CY + Half - 2);
        ACanvas.Rectangle(CX - 3, CY - Half + 2, CX + Half - 2, CY + Half - 4);
      end;
    fiQr:
      begin
        ACanvas.Rectangle(CX - Half + 2, CY - Half + 2, CX - 2, CY - 2);
        ACanvas.Rectangle(CX + 2, CY - Half + 2, CX + Half - 2, CY - 2);
        ACanvas.Rectangle(CX - Half + 2, CY + 2, CX - 2, CY + Half - 2);
        ACanvas.Pixels[CX + 3, CY + 3] := Color;
        ACanvas.Pixels[CX + 5, CY + 5] := Color;
        ACanvas.Pixels[CX + 3, CY + 5] := Color;
      end;
    fiPlay:
      begin
        ACanvas.Brush.Color := Color;
        ACanvas.Brush.Style := bsSolid;
        ACanvas.Polygon([Point(CX - 3, CY - Half + 3), Point(CX + Half - 2, CY), Point(CX - 3, CY + Half - 3)]);
        ACanvas.Brush.Style := bsClear;
      end;
    fiStop:
      begin
        ACanvas.Brush.Color := Color;
        ACanvas.Brush.Style := bsSolid;
        ACanvas.Rectangle(CX - Half + 3, CY - Half + 3, CX + Half - 3, CY + Half - 3);
        ACanvas.Brush.Style := bsClear;
      end;
    fiSun:
      begin
        ACanvas.Ellipse(CX - 3, CY - 3, CX + 4, CY + 4);
        for I := 0 to 7 do
        begin
          X1 := CX + Round(Cos(I * Pi / 4) * 5);
          Y1 := CY + Round(Sin(I * Pi / 4) * 5);
          X2 := CX + Round(Cos(I * Pi / 4) * 7);
          Y2 := CY + Round(Sin(I * Pi / 4) * 7);
          Line(X1, Y1, X2, Y2);
        end;
      end;
    fiMoon:
      begin
        ACanvas.Arc(CX - Half + 2, CY - Half + 2, CX + Half - 2, CY + Half - 2, 60, 300);
        ACanvas.Arc(CX - 1, CY - Half + 5, CX + Half + 4, CY + Half - 1, 40, 310);
      end;
    fiKey:
      begin
        ACanvas.Ellipse(CX - Half + 1, CY - Half + 1, CX - Half + 9, CY - Half + 9);
        Line(CX - Half + 8, CY - Half + 8, CX + Half - 2, CY + Half - 2);
        Line(CX + Half - 6, CY + Half - 2, CX + Half - 2, CY + Half - 6);
        Line(CX + Half - 4, CY + Half - 7, CX, CY + Half - 3);
      end;
  end;
  ACanvas.Pen.Width := 1;
  ACanvas.Pen.EndCap := pecFlat;
  ACanvas.Pen.JoinStyle := pjsMiter;
end;

{ TFlatButton }

constructor TFlatButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ParentFont := True;
  TabStop := True;
  DoubleBuffered := True;
  ControlStyle := ControlStyle + [csOpaque];
  Cursor := crHandPoint;
  FButtonStyle := fbsSecondary;
  FIcon := fiNone;
  FIconPosition := fipLeft;
  FCaption := '';
  FMouseInside := False;
  FDown := False;
end;

procedure TFlatButton.ApplyTheme;
begin
  Invalidate;
end;

procedure TFlatButton.SetCaption(const Value: string);
begin
  if FCaption <> Value then
  begin
    FCaption := Value;
    Invalidate;
  end;
end;

procedure TFlatButton.SetButtonStyle(const Value: TFlatButtonStyle);
begin
  if FButtonStyle <> Value then
  begin
    FButtonStyle := Value;
    Invalidate;
  end;
end;

procedure TFlatButton.SetIcon(const Value: TFlatIcon);
begin
  if FIcon <> Value then
  begin
    FIcon := Value;
    Invalidate;
  end;
end;

procedure TFlatButton.SetIconPosition(const Value: TFlatIconPosition);
begin
  if FIconPosition <> Value then
  begin
    FIconPosition := Value;
    Invalidate;
  end;
end;

procedure TFlatButton.Paint;
var
  P: TThemePalette;
  R: TRect;
  Fill, Border, TextColor, IconColor: TColor;
  Bg: TColor;
  IconR: TRect;
  IconSize, Gap, TextW, ContentW, TextX, IconX, TextY, IconY: Integer;
  FocusColor: TColor;
  Txt: string;
begin
  P := Palette;
  R := Rect(0, 0, ClientWidth, ClientHeight);
  if Parent <> nil then
    Bg := Parent.Color
  else
    Bg := P.Back;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Bg;
  Canvas.FillRect(R);

  Fill := P.Control;
  Border := clNone;
  TextColor := P.Text;
  IconColor := P.Text;
  case FButtonStyle of
    fbsPrimary:
      begin
        Fill := P.Accent;
        TextColor := P.AccentText;
        IconColor := P.AccentText;
        Border := clNone;
      end;
    fbsSecondary:
      begin
        Fill := P.Control;
        Border := P.Border;
        TextColor := P.Text;
        IconColor := P.Text;
      end;
    fbsGhost:
      begin
        Fill := Bg;
        Border := clNone;
        TextColor := P.Text;
        IconColor := P.Text;
      end;
    fbsDanger:
      begin
        Fill := P.DangerSoft;
        Border := clNone;
        TextColor := P.Danger;
        IconColor := P.Danger;
      end;
    fbsAccentSoft:
      begin
        Fill := P.AccentSoft;
        Border := clNone;
        TextColor := P.Accent;
        IconColor := P.Accent;
      end;
  end;
  if not Enabled then
  begin
    if FButtonStyle in [fbsGhost] then
      Fill := Bg
    else
      Fill := P.Surface2;
    Border := clNone;
    TextColor := P.TextMuted;
    IconColor := P.TextMuted;
  end
  else if FDown then
  begin
    if FButtonStyle = fbsPrimary then
      Fill := P.AccentHover
    else if FButtonStyle in [fbsSecondary, fbsGhost] then
      Fill := P.ControlHover
    else if FButtonStyle = fbsDanger then
      Fill := P.Danger
    else if FButtonStyle = fbsAccentSoft then
      Fill := P.ControlHover;
  end
  else if FMouseInside then
  begin
    if FButtonStyle = fbsPrimary then
      Fill := P.AccentHover
    else if FButtonStyle = fbsSecondary then
      Fill := P.ControlHover
    else if FButtonStyle = fbsGhost then
      Fill := P.ControlHover
    else if FButtonStyle = fbsAccentSoft then
      Fill := P.ControlHover;
  end;
  if FButtonStyle = fbsGhost then
    FillRounded(Canvas, R, Px(9), Fill, Border)
  else
    FillRounded(Canvas, R, Px(9), Fill, Border);

  Canvas.Brush.Style := bsClear;
  Canvas.Font.Assign(Font);
  Canvas.Font.Name := UiFontName;
  Canvas.Font.Size := Round(Max(8.0, 10.0 * GuiScale));
  Canvas.Font.Bold := (FButtonStyle = fbsPrimary);
  Canvas.Font.Color := TextColor;

  IconSize := Min(Px(19), ClientHeight - Px(14));
  if IconSize < Px(12) then
    IconSize := Px(12);
  Gap := Px(8);
  TextW := 0;
  Txt := FitText(Canvas, FCaption, ClientWidth - Px(20));
  if Txt <> '' then
    TextW := Canvas.TextWidth(Txt);
  if FIcon <> fiNone then
    ContentW := TextW + Gap + IconSize
  else
    ContentW := TextW;
  TextX := (ClientWidth - ContentW) div 2;
  IconX := TextX;
  if FIcon <> fiNone then
  begin
    if Txt = '' then
      IconX := (ClientWidth - IconSize) div 2
    else if FIconPosition = fipLeft then
    begin
      IconX := TextX;
      TextX := IconX + IconSize + Gap;
    end
    else
      IconX := TextX + TextW + Gap;
  end;
  IconY := (ClientHeight - IconSize) div 2;
  TextY := (ClientHeight - Canvas.TextHeight('Ag')) div 2;
  if FIcon <> fiNone then
  begin
    IconR := Rect(IconX, IconY, IconX + IconSize, IconY + IconSize);
    DrawIconGlyph(Canvas, FIcon, IconR, IconColor, Max(1, Round(1.7 * GuiScale)));
  end;
  if Txt <> '' then
  begin
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Color := TextColor;
    Canvas.TextOut(TextX, TextY, Txt);
  end;
  if Focused then
  begin
    if FButtonStyle = fbsPrimary then
      FocusColor := P.AccentText
    else
      FocusColor := P.Accent;
    Canvas.Pen.Style := psDot;
    Canvas.Pen.Color := FocusColor;
    Canvas.Pen.Width := 1;
    Canvas.Brush.Style := bsClear;
    Canvas.RoundRect(Px(4), Px(4), ClientWidth - Px(4), ClientHeight - Px(4), Px(7), Px(7));
    Canvas.Pen.Style := psSolid;
  end;
  Canvas.Pen.Width := 1;
end;

procedure TFlatButton.MouseEnter;
begin
  inherited MouseEnter;
  FMouseInside := True;
  Invalidate;
end;

procedure TFlatButton.MouseLeave;
begin
  inherited MouseLeave;
  FMouseInside := False;
  Invalidate;
end;

procedure TFlatButton.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if (Button = mbLeft) and Enabled then
  begin
    FDown := True;
    SetFocus;
    Invalidate;
  end;
end;

procedure TFlatButton.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  FDown := False;
  inherited MouseUp(Button, Shift, X, Y);
  Invalidate;
end;

procedure TFlatButton.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if Enabled and ((Key = VK_RETURN) or (Key = VK_SPACE)) then
  begin
    Key := 0;
    Click;
  end;
end;

procedure TFlatButton.EnabledChanged;
begin
  inherited EnabledChanged;
  Invalidate;
end;

{ TSegmentBar }

constructor TSegmentBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ParentFont := True;
  TabStop := True;
  DoubleBuffered := True;
  ControlStyle := ControlStyle + [csOpaque];
  Cursor := crHandPoint;
  FItems := TStringList.Create;
  FSelectedIndex := -1;
end;

destructor TSegmentBar.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

procedure TSegmentBar.ApplyTheme;
begin
  Invalidate;
end;

procedure TSegmentBar.SetSelectedIndex(const Value: Integer);
var
  V: Integer;
begin
  if Value < -1 then
    Exit;
  V := Value;
  if V >= FItems.Count then
    V := FItems.Count - 1;
  if FSelectedIndex <> V then
  begin
    FSelectedIndex := V;
    Invalidate;
  end;
end;

procedure TSegmentBar.SelectIndex(Index: Integer; FireEvent: Boolean);
begin
  if (Index < 0) or (Index >= FItems.Count) or (Index = FSelectedIndex) then
    Exit;
  FSelectedIndex := Index;
  Invalidate;
  if FireEvent and Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TSegmentBar.Paint;
var
  P: TThemePalette;
  R, ItemR, SelR: TRect;
  I, N, ItemW: Integer;
  Bg, TextColor: TColor;
begin
  P := Palette;
  if Parent <> nil then
    Bg := Parent.Color
  else
    Bg := P.Back;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Bg;
  Canvas.FillRect(Rect(0, 0, ClientWidth, ClientHeight));
  R := Rect(0, 0, ClientWidth, ClientHeight);
  FillRounded(Canvas, R, Px(9), P.Control, P.Border);
  N := FItems.Count;
  if N > 0 then
  begin
    ItemW := ClientWidth div N;
    for I := 0 to N - 1 do
    begin
      ItemR := Rect(I * ItemW, Px(2), I * ItemW + ItemW - 1, ClientHeight - Px(2));
      if I = N - 1 then
        ItemR.Right := ClientWidth - Px(2);
      if I = FSelectedIndex then
      begin
        SelR := Rect(ItemR.Left + Px(1), ItemR.Top + Px(1), ItemR.Right - Px(1), ItemR.Bottom - Px(1));
        FillRounded(Canvas, SelR, Px(7), P.AccentSoft, P.Accent);
        TextColor := P.Accent;
      end
      else
        TextColor := P.TextMuted;
      Canvas.Brush.Style := bsClear;
      Canvas.Font.Assign(Font);
      Canvas.Font.Name := UiFontName;
      Canvas.Font.Size := Round(Max(8.0, 10.0 * GuiScale));
      Canvas.Font.Bold := I = FSelectedIndex;
      Canvas.Font.Color := TextColor;
      Canvas.TextOut(ItemR.Left + (ItemR.Right - ItemR.Left - Canvas.TextWidth(FItems[I])) div 2,
        (ClientHeight - Canvas.TextHeight(FItems[I])) div 2, FItems[I]);
    end;
  end;
  if Focused then
  begin
    Canvas.Pen.Style := psDot;
    Canvas.Pen.Color := P.Accent;
    Canvas.Brush.Style := bsClear;
    Canvas.RoundRect(Px(3), Px(3), ClientWidth - Px(3), ClientHeight - Px(3), Px(6), Px(6));
    Canvas.Pen.Style := psSolid;
  end;
end;

procedure TSegmentBar.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  N, Index: Integer;
begin
  inherited MouseDown(Button, Shift, X, Y);
  if (Button = mbLeft) and Enabled and (FItems.Count > 0) then
  begin
    SetFocus;
    N := FItems.Count;
    Index := (X * N) div Max(1, ClientWidth);
    if Index >= N then
      Index := N - 1;
    SelectIndex(Index, True);
  end;
end;

procedure TSegmentBar.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if not Enabled then
    Exit;
  if (Key = VK_LEFT) and (FSelectedIndex > 0) then
  begin
    SelectIndex(FSelectedIndex - 1, True);
    Key := 0;
  end
  else if (Key = VK_RIGHT) and (FSelectedIndex < FItems.Count - 1) then
  begin
    SelectIndex(FSelectedIndex + 1, True);
    Key := 0;
  end;
end;

procedure TSegmentBar.EnabledChanged;
begin
  inherited EnabledChanged;
  Invalidate;
end;

{ TToggleSwitch }

constructor TToggleSwitch.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ParentFont := True;
  TabStop := True;
  DoubleBuffered := True;
  ControlStyle := ControlStyle + [csOpaque];
  Cursor := crHandPoint;
  FChecked := False;
  FCaption := '';
  FShowCaption := False;
end;

procedure TToggleSwitch.ApplyTheme;
begin
  Invalidate;
end;

procedure TToggleSwitch.SetChecked(const Value: Boolean);
begin
  if FChecked <> Value then
  begin
    FChecked := Value;
    Invalidate;
  end;
end;

procedure TToggleSwitch.SetCaption(const Value: string);
begin
  if FCaption <> Value then
  begin
    FCaption := Value;
    Invalidate;
  end;
end;

procedure TToggleSwitch.SetShowCaption(const Value: Boolean);
begin
  if FShowCaption <> Value then
  begin
    FShowCaption := Value;
    Invalidate;
  end;
end;

procedure TToggleSwitch.Toggle;
begin
  if not Enabled then
    Exit;
  FChecked := not FChecked;
  Invalidate;
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TToggleSwitch.Paint;
var
  P: TThemePalette;
  TrackR: TRect;
  TrackW, TrackH, Knob: Integer;
  X1, Y1: Integer;
  Bg: TColor;
  Txt: string;
begin
  P := Palette;
  if Parent <> nil then
    Bg := Parent.Color
  else
    Bg := P.Back;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Bg;
  Canvas.FillRect(Rect(0, 0, ClientWidth, ClientHeight));
  TrackH := Min(Px(24), ClientHeight - Px(2));
  TrackW := Px(42);
  TrackR := Rect(0, (ClientHeight - TrackH) div 2, TrackW, (ClientHeight - TrackH) div 2 + TrackH);
  if not Enabled then
  begin
    FillRounded(Canvas, TrackR, TrackH div 2, P.Surface2, P.Border);
  end
  else if FChecked then
    FillRounded(Canvas, TrackR, TrackH div 2, P.Accent, clNone)
  else
    FillRounded(Canvas, TrackR, TrackH div 2, P.Control, P.Border);
  Knob := TrackH - Px(6);
  if FChecked then
    X1 := TrackW - Knob - Px(3)
  else
    X1 := Px(3);
  Y1 := TrackR.Top + Px(3);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := P.White;
  if not Enabled then
    Canvas.Brush.Color := P.TextMuted;
  Canvas.Pen.Style := psClear;
  Canvas.Ellipse(X1, Y1, X1 + Knob, Y1 + Knob);
  Canvas.Pen.Style := psSolid;
  if FShowCaption and (FCaption <> '') then
  begin
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Assign(Font);
    Canvas.Font.Name := UiFontName;
    Canvas.Font.Size := Round(Max(8.0, 10.0 * GuiScale));
    Canvas.Font.Color := P.Text;
    Txt := FitText(Canvas, FCaption, ClientWidth - TrackW - Px(10));
    Canvas.TextOut(TrackW + Px(10), (ClientHeight - Canvas.TextHeight(Txt)) div 2, Txt);
  end;
  if Focused then
  begin
    Canvas.Brush.Style := bsClear;
    Canvas.Pen.Style := psDot;
    Canvas.Pen.Color := P.Accent;
    Canvas.Rectangle(0, 0, ClientWidth, ClientHeight);
    Canvas.Pen.Style := psSolid;
  end;
end;

procedure TToggleSwitch.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if (Button = mbLeft) and Enabled then
  begin
    SetFocus;
    Toggle;
  end;
end;

procedure TToggleSwitch.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if Enabled and (Key = VK_SPACE) then
  begin
    Key := 0;
    Toggle;
  end;
end;

procedure TToggleSwitch.EnabledChanged;
begin
  inherited EnabledChanged;
  Invalidate;
end;

{ TCard }

constructor TCard.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ParentFont := True;
  DoubleBuffered := True;
  ControlStyle := ControlStyle + [csOpaque];
  FCardColor := Palette.Surface;
  FBorderColor := Palette.Border;
  FCornerRadius := Px(10);
  FDrawBorder := True;
  Color := FCardColor;
end;

procedure TCard.ApplyTheme;
begin
  Invalidate;
end;

procedure TCard.SetCardColor(const Value: TColor);
begin
  if FCardColor <> Value then
  begin
    FCardColor := Value;
    Color := Value;
    Invalidate;
  end;
end;

procedure TCard.SetBorderColor(const Value: TColor);
begin
  if FBorderColor <> Value then
  begin
    FBorderColor := Value;
    Invalidate;
  end;
end;

procedure TCard.SetCornerRadius(const Value: Integer);
begin
  if FCornerRadius <> Value then
  begin
    FCornerRadius := Value;
    Invalidate;
  end;
end;

procedure TCard.SetDrawBorder(const Value: Boolean);
begin
  if FDrawBorder <> Value then
  begin
    FDrawBorder := Value;
    Invalidate;
  end;
end;

procedure TCard.Paint;
var
  Bg: TColor;
begin
  if Parent <> nil then
    Bg := Parent.Color
  else
    Bg := Palette.Back;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Bg;
  Canvas.FillRect(Rect(0, 0, ClientWidth, ClientHeight));
  if FDrawBorder then
    FillRounded(Canvas, Rect(0, 0, ClientWidth, ClientHeight), FCornerRadius, FCardColor, FBorderColor)
  else
    FillRounded(Canvas, Rect(0, 0, ClientWidth, ClientHeight), FCornerRadius, FCardColor, clNone);
end;

{ TStatusPill }

constructor TStatusPill.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ParentFont := True;
  DoubleBuffered := True;
  ControlStyle := ControlStyle + [csOpaque];
  FActive := False;
  FText := '';
  Width := Px(92);
  Height := Px(22);
end;

procedure TStatusPill.ApplyTheme;
begin
  Invalidate;
end;

procedure TStatusPill.SetActive(AValue: Boolean; const AText: string);
begin
  FActive := AValue;
  if AText <> '' then
    FText := AText
  else if FActive then
    FText := 'Connected';
  Visible := FActive;
  Invalidate;
end;

procedure TStatusPill.Paint;
var
  P: TThemePalette;
  Bg: TColor;
  DotR: TRect;
begin
  P := Palette;
  if Parent <> nil then
    Bg := Parent.Color
  else
    Bg := P.Back;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Bg;
  Canvas.FillRect(Rect(0, 0, ClientWidth, ClientHeight));
  if not FActive then
    Exit;
  FillRounded(Canvas, Rect(0, 0, ClientWidth, ClientHeight), Height div 2, P.AccentSoft, clNone);
  Canvas.Brush.Color := P.Accent;
  Canvas.Pen.Style := psClear;
  DotR := Rect(Px(10), (Height - Px(6)) div 2, Px(16), (Height + Px(6)) div 2);
  Canvas.Ellipse(DotR);
  Canvas.Pen.Style := psSolid;
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Assign(Font);
  Canvas.Font.Name := UiFontName;
  Canvas.Font.Size := Round(Max(7.0, 8.5 * GuiScale));
  Canvas.Font.Color := P.Accent;
  Canvas.TextOut(Px(21), (Height - Canvas.TextHeight(FText)) div 2, FitText(Canvas, FText, ClientWidth - Px(26)));
end;

{ TLogo }

constructor TLogo.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  DoubleBuffered := True;
  ControlStyle := ControlStyle + [csOpaque];
  FBadgeSize := Px(40);
  Width := FBadgeSize;
  Height := FBadgeSize;
end;

procedure TLogo.ApplyTheme;
begin
  Invalidate;
end;

procedure TLogo.Paint;
var
  P: TThemePalette;
  R: TRect;
  Bg: TColor;
  MidX, MidY, Half: Integer;
begin
  P := Palette;
  if Parent <> nil then
    Bg := Parent.Color
  else
    Bg := P.Back;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Bg;
  Canvas.FillRect(Rect(0, 0, ClientWidth, ClientHeight));
  R := Rect(0, 0, Min(ClientWidth, FBadgeSize), Min(ClientHeight, FBadgeSize));
  FillRounded(Canvas, R, Px(10), P.Accent, clNone);
  MidX := (R.Left + R.Right) div 2;
  MidY := (R.Top + R.Bottom) div 2;
  Half := (R.Bottom - R.Top) div 2;
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Color := P.AccentText;
  Canvas.Pen.Width := Max(2, Px(2));
  Canvas.Pen.JoinStyle := pjsRound;
  Canvas.Pen.EndCap := pecRound;
  Canvas.Line(MidX - Px(7), MidY + Px(10), MidX - Px(7), MidY - Px(10));
  Canvas.Line(MidX - Px(7), MidY - Px(10), MidX - Px(12), MidY - Px(4));
  Canvas.Line(MidX - Px(7), MidY - Px(10), MidX - Px(2), MidY - Px(4));
  Canvas.Line(MidX + Px(7), MidY - Px(10), MidX + Px(7), MidY + Px(10));
  Canvas.Line(MidX + Px(7), MidY + Px(10), MidX + Px(2), MidY + Px(4));
  Canvas.Line(MidX + Px(7), MidY + Px(10), MidX + Px(12), MidY + Px(4));
  Canvas.Pen.Width := 1;
  Canvas.Pen.EndCap := pecFlat;
  Canvas.Pen.JoinStyle := pjsMiter;
end;

{ TMiniProgress }

constructor TMiniProgress.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  DoubleBuffered := True;
  ControlStyle := ControlStyle + [csOpaque];
  FPosition := 0;
  Height := Px(6);
end;

procedure TMiniProgress.ApplyTheme;
begin
  Invalidate;
end;

procedure TMiniProgress.SetPosition(const Value: Integer);
var
  V: Integer;
begin
  V := EnsureRange(Value, 0, 100);
  if FPosition <> V then
  begin
    FPosition := V;
    Invalidate;
  end;
end;

procedure TMiniProgress.Paint;
var
  P: TThemePalette;
  Bg: TColor;
  R, FillR: TRect;
  W: Integer;
begin
  P := Palette;
  if Parent <> nil then
    Bg := Parent.Color
  else
    Bg := P.Back;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Bg;
  Canvas.FillRect(Rect(0, 0, ClientWidth, ClientHeight));
  R := Rect(0, 0, ClientWidth, ClientHeight);
  FillRounded(Canvas, R, ClientHeight div 2, P.Control, clNone);
  if FPosition > 0 then
  begin
    W := EnsureRange(Round(ClientWidth * FPosition / 100.0), 0, ClientWidth);
    if W > 0 then
    begin
      FillR := Rect(0, 0, W, ClientHeight);
      FillRounded(Canvas, FillR, ClientHeight div 2, P.Accent, clNone);
    end;
  end;
end;

{ TThemedEdit }

constructor TThemedEdit.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ParentFont := True;
  DoubleBuffered := True;
  TabStop := False;
  ControlStyle := ControlStyle + [csOpaque];
  Cursor := crIBeam;
  Height := Px(40);
  FPlaceholder := '';
  FOnChange := nil;
  FUpdating := False;
  FEditFocused := False;
  FPasswordChar := #0;
  FEdit := TEdit.Create(Self);
  FEdit.Parent := Self;
  FEdit.BorderStyle := bsNone;
  FEdit.AutoSize := False;
  FEdit.ParentFont := True;
  FEdit.TabStop := True;
  FEdit.OnChange := @EditChange;
  FEdit.OnEnter := @EditEnter;
  FEdit.OnExit := @EditExit;
  FEdit.Color := Palette.Surface2;
  ApplyTheme;
end;

procedure TThemedEdit.ApplyTheme;
begin
  if FEdit = nil then
    Exit;
  FEdit.Color := Palette.Surface2;
  FEdit.Font.Color := Palette.Text;
  Invalidate;
end;

procedure TThemedEdit.SetParent(AParent: TWinControl);
begin
  inherited SetParent(AParent);
  ApplyTheme;
end;

procedure TThemedEdit.SetText(const Value: string);
begin
  FUpdating := True;
  try
    FEdit.Text := Value;
  finally
    FUpdating := False;
  end;
end;

function TThemedEdit.GetText: string;
begin
  Result := FEdit.Text;
end;

procedure TThemedEdit.SetPlaceholder(const Value: string);
begin
  FPlaceholder := Value;
  FEdit.TextHint := Value;
end;

procedure TThemedEdit.SetPasswordChar(const Value: Char);
begin
  FPasswordChar := Value;
  FEdit.PasswordChar := Value;
end;

procedure TThemedEdit.EditChange(Sender: TObject);
begin
  if (not FUpdating) and Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TThemedEdit.EditEnter(Sender: TObject);
begin
  FEditFocused := True;
  Invalidate;
end;

procedure TThemedEdit.EditExit(Sender: TObject);
begin
  FEditFocused := False;
  Invalidate;
end;

procedure TThemedEdit.UpdateLayout;
var
  PadX, PadY: Integer;
begin
  if FEdit = nil then
    Exit;
  PadX := Px(12);
  PadY := Max(Px(5), (ClientHeight - Px(24)) div 2);
  FEdit.Left := PadX;
  FEdit.Top := PadY;
  FEdit.Width := Max(1, ClientWidth - PadX * 2);
  FEdit.Height := Max(1, ClientHeight - PadY * 2);
end;

procedure TThemedEdit.Paint;
var
  P: TThemePalette;
  Bg, Border: TColor;
begin
  P := Palette;
  if Parent <> nil then
    Bg := Parent.Color
  else
    Bg := P.Back;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Bg;
  Canvas.FillRect(Rect(0, 0, ClientWidth, ClientHeight));
  if not Enabled then
    Border := P.Border
  else if FEditFocused then
    Border := P.Accent
  else
    Border := P.Border;
  FillRounded(Canvas, Rect(0, 0, ClientWidth, ClientHeight), Px(8), P.Surface2, Border, IfThen(FEditFocused, 2, 1));
end;

procedure TThemedEdit.Resize;
begin
  inherited Resize;
  UpdateLayout;
end;

procedure TThemedEdit.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if (Button = mbLeft) and Enabled then
    FEdit.SetFocus;
end;

procedure TThemedEdit.EnabledChanged;
begin
  inherited EnabledChanged;
  if FEdit <> nil then
    FEdit.Enabled := Enabled;
  Invalidate;
end;

procedure TThemedEdit.FocusEdit;
begin
  FEdit.SetFocus;
end;

end.
