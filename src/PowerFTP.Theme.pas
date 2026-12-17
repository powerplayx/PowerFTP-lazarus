unit PowerFTP.Theme;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Types, Math, Graphics, Controls, Forms;

type
  TThemeKind = (thDark, thLight, thBlue);

  TThemePalette = record
    Back: TColor;
    Surface: TColor;
    Surface2: TColor;
    Header: TColor;
    Control: TColor;
    ControlHover: TColor;
    Border: TColor;
    ListBorder: TColor;
    Text: TColor;
    TextMuted: TColor;
    Accent: TColor;
    AccentHover: TColor;
    AccentText: TColor;
    AccentSoft: TColor;
    Selection: TColor;
    Hover: TColor;
    Danger: TColor;
    DangerSoft: TColor;
    Success: TColor;
    Warning: TColor;
    Purple: TColor;
    White: TColor;
    ScrollTrack: TColor;
    ScrollThumb: TColor;
  end;

var
  CurrentTheme: TThemeKind = thDark;
  GuiScale: Double = 1.0;
  UiFontName: string = 'Noto Sans';

function Rgb(R, G, B: Byte): TColor;
function Px(Value: Integer): Integer;
function Palette: TThemePalette;
function ThemeNameOf(Kind: TThemeKind): string;
function ThemeKindOf(const Name: string): TThemeKind;
procedure SetThemeByName(const Name: string);
procedure SetUiScale(Percent: Integer);
function BaseFontSize: Integer;
function CloneFont(ASource: TFont; Size: Double; Bold: Boolean = False): TFont;
procedure FontAssign(ACanvas: TCanvas; const AName: string; Size: Double; Bold: Boolean; Color: TColor);
procedure FillRounded(ACanvas: TCanvas; const R: TRect; Radius: Integer; Fill, Border: TColor; BorderWidth: Integer = 1);
procedure DrawCheckMark(ACanvas: TCanvas; const R: TRect; Color: TColor; Width: Integer = 2);
procedure DrawChevronDown(ACanvas: TCanvas; CX, CY, Size: Integer; Color: TColor);

implementation

function Rgb(R, G, B: Byte): TColor;
begin
  Result := TColor((Integer(R) and $FF) or ((Integer(G) and $FF) shl 8) or
    ((Integer(B) and $FF) shl 16));
end;

function Px(Value: Integer): Integer;
begin
  Result := Round(Value * GuiScale);
  if Result < 1 then
    Result := 1;
end;

function BaseFontSize: Integer;
begin
  Result := Round(10 * GuiScale);
  if Result < 7 then
    Result := 7;
end;

function ThemeNameOf(Kind: TThemeKind): string;
begin
  case Kind of
    thLight: Result := 'light';
    thBlue: Result := 'blue';
  else
    Result := 'dark';
  end;
end;

function ThemeKindOf(const Name: string): TThemeKind;
var
  S: string;
begin
  S := LowerCase(Trim(Name));
  if S = 'light' then
    Result := thLight
  else if S = 'blue' then
    Result := thBlue
  else
    Result := thDark;
end;

procedure SetThemeByName(const Name: string);
begin
  CurrentTheme := ThemeKindOf(Name);
end;

procedure SetUiScale(Percent: Integer);
begin
  GuiScale := Percent / 100.0;
  if GuiScale < 0.5 then
    GuiScale := 0.5;
end;

function Palette: TThemePalette;
begin
  FillChar(Result, SizeOf(Result), 0);
  case CurrentTheme of
    thLight:
      begin
        Result.Back := Rgb($F3, $F6, $FA);
        Result.Header := Rgb($F3, $F6, $FA);
        Result.Surface := Rgb(255, 255, 255);
        Result.Surface2 := Rgb($F7, $FA, $FD);
        Result.Control := Rgb($EF, $F4, $F9);
        Result.ControlHover := Rgb($E3, $EC, $F5);
        Result.Border := Rgb($D6, $E1, $EC);
        Result.ListBorder := Rgb($B9, $D0, $E4);
        Result.Text := Rgb($10, $21, $31);
        Result.TextMuted := Rgb($63, $77, $8B);
        Result.Accent := Rgb($0F, $8F, $82);
        Result.AccentHover := Rgb($0C, $7A, $70);
        Result.AccentText := Rgb(255, 255, 255);
        Result.AccentSoft := Rgb($DD, $F3, $EF);
        Result.Selection := Rgb($E1, $EF, $FA);
        Result.Hover := Rgb($F1, $F6, $FB);
        Result.Danger := Rgb($C7, $4A, $4A);
        Result.DangerSoft := Rgb($FC, $E8, $E8);
        Result.Success := Rgb($12, $7C, $6C);
        Result.Warning := Rgb($A8, $6A, $10);
        Result.Purple := Rgb($7C, $5C, $E0);
        Result.White := Rgb(255, 255, 255);
        Result.ScrollTrack := Rgb($EE, $F3, $F8);
        Result.ScrollThumb := Rgb($B7, $C6, $D6);
      end;
    thBlue:
      begin
        Result.Back := Rgb($06, $18, $34);
        Result.Header := Rgb($06, $18, $34);
        Result.Surface := Rgb($0A, $25, $4B);
        Result.Surface2 := Rgb($0C, $2C, $56);
        Result.Control := Rgb($10, $30, $60);
        Result.ControlHover := Rgb($16, $3C, $72);
        Result.Border := Rgb($20, $49, $78);
        Result.ListBorder := Rgb($27, $5D, $95);
        Result.Text := Rgb($EA, $F3, $FF);
        Result.TextMuted := Rgb($97, $B6, $DD);
        Result.Accent := Rgb($49, $C8, $FF);
        Result.AccentHover := Rgb($2F, $B5, $EF);
        Result.AccentText := Rgb($02, $1B, $33);
        Result.AccentSoft := Rgb($0F, $42, $69);
        Result.Selection := Rgb($15, $43, $72);
        Result.Hover := Rgb($0E, $31, $5C);
        Result.Danger := Rgb($FF, $82, $82);
        Result.DangerSoft := Rgb($4A, $1D, $30);
        Result.Success := Rgb($64, $E7, $CF);
        Result.Warning := Rgb($FF, $C6, $6B);
        Result.Purple := Rgb($C8, $AB, $FF);
        Result.White := Rgb(255, 255, 255);
        Result.ScrollTrack := Rgb($0C, $2A, $52);
        Result.ScrollThumb := Rgb($27, $55, $8A);
      end;
  else
    begin
      Result.Back := Rgb($08, $12, $1E);
      Result.Header := Rgb($08, $12, $1E);
      Result.Surface := Rgb($0E, $1B, $2A);
      Result.Surface2 := Rgb($10, $20, $31);
      Result.Control := Rgb($17, $2A, $3C);
      Result.ControlHover := Rgb($1E, $35, $4B);
      Result.Border := Rgb($2A, $3F, $54);
      Result.ListBorder := Rgb($26, $3D, $52);
      Result.Text := Rgb($E7, $F0, $F8);
      Result.TextMuted := Rgb($83, $98, $AD);
      Result.Accent := Rgb($2F, $E3, $C4);
      Result.AccentHover := Rgb($4C, $EB, $D0);
      Result.AccentText := Rgb($05, $21, $1D);
      Result.AccentSoft := Rgb($12, $3E, $3C);
      Result.Selection := Rgb($15, $3B, $45);
      Result.Hover := Rgb($11, $25, $36);
      Result.Danger := Rgb($F8, $71, $71);
      Result.DangerSoft := Rgb($3D, $22, $2B);
      Result.Success := Rgb($39, $D9, $B8);
      Result.Warning := Rgb($F4, $C1, $6A);
      Result.Purple := Rgb($B2, $96, $FF);
      Result.White := Rgb(255, 255, 255);
      Result.ScrollTrack := Rgb($0B, $19, $27);
      Result.ScrollThumb := Rgb($2A, $45, $5C);
    end;
  end;
end;

function CloneFont(ASource: TFont; Size: Double; Bold: Boolean = False): TFont;
begin
  Result := TFont.Create;
  Result.Name := ASource.Name;
  Result.Size := Round(Size * GuiScale);
  if Result.Size < 6 then
    Result.Size := 6;
  Result.Bold := Bold;
end;

procedure FontAssign(ACanvas: TCanvas; const AName: string; Size: Double; Bold: Boolean; Color: TColor);
begin
  ACanvas.Font.Name := AName;
  ACanvas.Font.Size := Round(Size * GuiScale);
  if ACanvas.Font.Size < 6 then
    ACanvas.Font.Size := 6;
  ACanvas.Font.Bold := Bold;
  ACanvas.Font.Color := Color;
  ACanvas.Brush.Style := bsClear;
end;

procedure FillRounded(ACanvas: TCanvas; const R: TRect; Radius: Integer; Fill, Border: TColor; BorderWidth: Integer = 1);
begin
  ACanvas.AntialiasingMode := amOn;
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := Fill;
  if Border = clNone then
  begin
    ACanvas.Pen.Style := psClear;
    ACanvas.RoundRect(R.Left, R.Top, R.Right, R.Bottom, Radius, Radius);
  end
  else
  begin
    ACanvas.Pen.Style := psSolid;
    ACanvas.Pen.Color := Border;
    ACanvas.Pen.Width := BorderWidth;
    ACanvas.RoundRect(R.Left, R.Top, R.Right, R.Bottom, Radius, Radius);
  end;
  ACanvas.Pen.Style := psSolid;
  ACanvas.Pen.Width := 1;
  ACanvas.Brush.Style := bsClear;
end;

procedure DrawCheckMark(ACanvas: TCanvas; const R: TRect; Color: TColor; Width: Integer = 2);
begin
  ACanvas.AntialiasingMode := amOn;
  ACanvas.Pen.Style := psSolid;
  ACanvas.Pen.Color := Color;
  ACanvas.Pen.Width := Width;
  ACanvas.Pen.EndCap := pecRound;
  ACanvas.Pen.JoinStyle := pjsRound;
  ACanvas.Line(R.Left, R.Top + (R.Bottom - R.Top) div 2,
    R.Left + (R.Right - R.Left) div 3, R.Bottom - 1);
  ACanvas.Line(R.Left + (R.Right - R.Left) div 3, R.Bottom - 1,
    R.Right, R.Top + 1);
  ACanvas.Pen.Width := 1;
  ACanvas.Pen.EndCap := pecFlat;
  ACanvas.Pen.JoinStyle := pjsMiter;
end;

procedure DrawChevronDown(ACanvas: TCanvas; CX, CY, Size: Integer; Color: TColor);
begin
  ACanvas.AntialiasingMode := amOn;
  ACanvas.Pen.Style := psSolid;
  ACanvas.Pen.Color := Color;
  ACanvas.Pen.Width := Max(1, Size div 8);
  ACanvas.Pen.EndCap := pecRound;
  ACanvas.Pen.JoinStyle := pjsRound;
  ACanvas.Line(CX - Size div 2, CY - Size div 4, CX, CY + Size div 4);
  ACanvas.Line(CX, CY + Size div 4, CX + Size div 2, CY - Size div 4);
  ACanvas.Pen.Width := 1;
  ACanvas.Pen.EndCap := pecFlat;
  ACanvas.Pen.JoinStyle := pjsMiter;
end;

end.
