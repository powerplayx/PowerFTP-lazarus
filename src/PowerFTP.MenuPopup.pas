unit PowerFTP.MenuPopup;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Math, Graphics, Controls, Forms, LCLType,
  PowerFTP.Theme, PowerFTP.Controls;

type
  TMenuChooseEvent = procedure(Command: Integer) of object;

  TMenuItemEntry = class(TObject)
  public
    Caption: string;
    Shortcut: string;
    Command: Integer;
    Checked: Boolean;
    Enabled: Boolean;
    Separator: Boolean;
  end;

  TMenuPopup = class(TForm)
  private
    FItems: TList;
    FHover: Integer;
    FOnChoose: TMenuChooseEvent;
    FClosingByChoice: Boolean;
    FHiding: Boolean;
    procedure AddEntry(const ACaption, AShortcut: string; Command: Integer;
      AChecked, AEnabled, ASeparator: Boolean);
    function ChooseIndex(Index: Integer): Boolean;
    procedure Dismiss;
    procedure LayoutBounds;
  protected
    procedure Paint; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure Deactivate; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure AddItem(const ACaption: string; Command: Integer; const AShortcut: string = '';
      AChecked: Boolean = False; AEnabled: Boolean = True);
    procedure AddSeparator;
    procedure ClearItems;
    procedure ShowAt(AScreenX, AScreenY: Integer);
    procedure ApplyTheme;
    property OnChoose: TMenuChooseEvent read FOnChoose write FOnChoose;
  end;

implementation

const
  ItemHeightBase = 34;
  SeparatorHeightBase = 10;
  TopPaddingBase = 6;
  BottomPaddingBase = 6;

constructor TMenuPopup.Create(AOwner: TComponent);
begin
  inherited CreateNew(AOwner);
  BorderStyle := bsNone;
  FormStyle := fsStayOnTop;
  Position := poDesigned;
  ShowInTaskBar := stNever;
  BorderIcons := [];
  KeyPreview := True;
  DoubleBuffered := True;
  Color := Palette.Surface;
  FItems := TList.Create;
  FHover := -1;
  FClosingByChoice := False;
  FHiding := False;
end;

destructor TMenuPopup.Destroy;
var
  I: Integer;
begin
  for I := 0 to FItems.Count - 1 do
    TObject(FItems[I]).Free;
  FItems.Free;
  inherited Destroy;
end;

procedure TMenuPopup.ApplyTheme;
begin
  Color := Palette.Surface;
  Invalidate;
end;

procedure TMenuPopup.AddEntry(const ACaption, AShortcut: string; Command: Integer;
  AChecked, AEnabled, ASeparator: Boolean);
var
  E: TMenuItemEntry;
begin
  E := TMenuItemEntry.Create;
  E.Caption := ACaption;
  E.Shortcut := AShortcut;
  E.Command := Command;
  E.Checked := AChecked;
  E.Enabled := AEnabled;
  E.Separator := ASeparator;
  FItems.Add(E);
end;

procedure TMenuPopup.AddItem(const ACaption: string; Command: Integer; const AShortcut: string = '';
  AChecked: Boolean = False; AEnabled: Boolean = True);
begin
  AddEntry(ACaption, AShortcut, Command, AChecked, AEnabled, False);
end;

procedure TMenuPopup.AddSeparator;
begin
  AddEntry('', '', -1, False, True, True);
end;

procedure TMenuPopup.ClearItems;
var
  I: Integer;
begin
  for I := 0 to FItems.Count - 1 do
    TObject(FItems[I]).Free;
  FItems.Clear;
  FHover := -1;
end;

procedure TMenuPopup.LayoutBounds;
var
  I, H, MaxW, W, TW: Integer;
  E: TMenuItemEntry;
  P: TThemePalette;
begin
  P := Palette;
  H := Px(TopPaddingBase) + Px(BottomPaddingBase);
  MaxW := Px(160);
  Canvas.Font.Assign(Font);
  for I := 0 to FItems.Count - 1 do
  begin
    E := TMenuItemEntry(FItems[I]);
    if E.Separator then
      Inc(H, Px(SeparatorHeightBase))
    else
    begin
      Inc(H, Px(ItemHeightBase));
      TW := Px(48) + Canvas.TextWidth(E.Caption) + Canvas.TextWidth(E.Shortcut) + Px(16);
      if TW > MaxW then
        MaxW := TW;
    end;
  end;
  W := Max(Px(200), MaxW);
  ClientWidth := W;
  ClientHeight := H;
end;

procedure TMenuPopup.ShowAt(AScreenX, AScreenY: Integer);
var
  W, H, X, Y: Integer;
begin
  Color := Palette.Surface;
  Canvas.Font.Name := UiFontName;
  Canvas.Font.Size := Round(Max(8.0, 10.0 * GuiScale));
  LayoutBounds;
  W := Width;
  H := Height;
  X := AScreenX;
  Y := AScreenY;
  if X + W > Screen.DesktopRect.Right then
    X := Screen.DesktopRect.Right - W;
  if Y + H > Screen.DesktopRect.Bottom then
    Y := Screen.DesktopRect.Bottom - H;
  if X < Screen.DesktopRect.Left then
    X := Screen.DesktopRect.Left;
  if Y < Screen.DesktopRect.Top then
    Y := Screen.DesktopRect.Top;
  Left := X;
  Top := Y;
  FHover := -1;
  FClosingByChoice := False;
  Show;
  BringToFront;
  SetFocus;
  MouseCapture := True;
end;

procedure TMenuPopup.Dismiss;
begin
  if FHiding then
    Exit;
  FHiding := True;
  try
    MouseCapture := False;
    Hide;
  finally
    FHiding := False;
  end;
end;

procedure TMenuPopup.Paint;
var
  P: TThemePalette;
  I, Y, ItemH, SepH, TopPad: Integer;
  E: TMenuItemEntry;
  R: TRect;
  TextColor: TColor;
begin
  P := Palette;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := P.Surface;
  Canvas.FillRect(Rect(0, 0, ClientWidth, ClientHeight));
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Color := P.Border;
  Canvas.Pen.Width := 1;
  Canvas.Brush.Style := bsClear;
  Canvas.Rectangle(0, 0, ClientWidth, ClientHeight);
  Canvas.Pen.Style := psSolid;
  TopPad := Px(TopPaddingBase);
  Y := TopPad;
  ItemH := Px(ItemHeightBase);
  SepH := Px(SeparatorHeightBase);
  for I := 0 to FItems.Count - 1 do
  begin
    E := TMenuItemEntry(FItems[I]);
    if E.Separator then
    begin
      Canvas.Pen.Style := psSolid;
      Canvas.Pen.Color := P.Border;
      Canvas.Line(Px(10), Y + SepH div 2, ClientWidth - Px(10), Y + SepH div 2);
      Inc(Y, SepH);
      Continue;
    end;
    R := Rect(Px(4), Y, ClientWidth - Px(4), Y + ItemH);
    if I = FHover then
    begin
      if E.Enabled then
        FillRounded(Canvas, R, Px(6), P.Selection, clNone)
      else
        FillRounded(Canvas, R, Px(6), P.Surface2, clNone);
    end;
    if E.Checked then
    begin
      Canvas.Brush.Color := P.Accent;
      Canvas.Pen.Style := psClear;
      Canvas.Ellipse(Px(12), Y + (ItemH - Px(6)) div 2, Px(18), Y + (ItemH + Px(6)) div 2);
      Canvas.Pen.Style := psSolid;
    end;
    if E.Enabled then
      TextColor := P.Text
    else
      TextColor := P.TextMuted;
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Name := UiFontName;
    Canvas.Font.Size := Round(Max(8.0, 10.0 * GuiScale));
    Canvas.Font.Bold := E.Checked;
    Canvas.Font.Color := TextColor;
    Canvas.TextOut(Px(30), Y + (ItemH - Canvas.TextHeight(E.Caption)) div 2, E.Caption);
    if E.Shortcut <> '' then
    begin
      Canvas.Font.Bold := False;
      Canvas.Font.Color := P.TextMuted;
      Canvas.TextOut(ClientWidth - Px(14) - Canvas.TextWidth(E.Shortcut),
        Y + (ItemH - Canvas.TextHeight(E.Shortcut)) div 2, E.Shortcut);
    end;
    Inc(Y, ItemH);
  end;
end;

function TMenuPopup.ChooseIndex(Index: Integer): Boolean;
var
  E: TMenuItemEntry;
begin
  Result := False;
  if (Index < 0) or (Index >= FItems.Count) then
    Exit;
  E := TMenuItemEntry(FItems[Index]);
  if (not E.Enabled) or E.Separator then
    Exit;
  FClosingByChoice := True;
  Dismiss;
  if Assigned(FOnChoose) then
    FOnChoose(E.Command);
  Result := True;
end;

procedure TMenuPopup.KeyDown(var Key: Word; Shift: TShiftState);
var
  I, Count, Start: Integer;
  E: TMenuItemEntry;
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    Dismiss;
    Exit;
  end;
  if Key = VK_RETURN then
  begin
    Key := 0;
    if FHover >= 0 then
      ChooseIndex(FHover);
    Exit;
  end;
  if (Key = VK_DOWN) or (Key = VK_UP) then
  begin
    Key := 0;
    Count := FItems.Count;
    if Count = 0 then
      Exit;
    Start := FHover;
    if Start < 0 then
    begin
      if Key = VK_DOWN then
        Start := -1
      else
        Start := Count;
    end;
    I := Start;
    repeat
      if Key = VK_DOWN then
        Inc(I)
      else
        Dec(I);
      if (I < 0) or (I >= Count) then
        Break;
      E := TMenuItemEntry(FItems[I]);
      if E.Enabled and not E.Separator then
      begin
        FHover := I;
        Invalidate;
        Break;
      end;
    until False;
  end;
end;

procedure TMenuPopup.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  I, CurY, ItemH, SepH: Integer;
  E: TMenuItemEntry;
  NewHover: Integer;
begin
  NewHover := -1;
  CurY := Px(TopPaddingBase);
  ItemH := Px(ItemHeightBase);
  SepH := Px(SeparatorHeightBase);
  for I := 0 to FItems.Count - 1 do
  begin
    E := TMenuItemEntry(FItems[I]);
    if E.Separator then
      Inc(CurY, SepH)
    else
    begin
      if (Y >= CurY) and (Y < CurY + ItemH) and E.Enabled then
        NewHover := I;
      Inc(CurY, ItemH);
    end;
  end;
  if NewHover <> FHover then
  begin
    FHover := NewHover;
    Invalidate;
  end;
end;

procedure TMenuPopup.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  I, CurY, ItemH, SepH: Integer;
  E: TMenuItemEntry;
begin
  if (X < 0) or (Y < 0) or (X >= ClientWidth) or (Y >= ClientHeight) then
  begin
    Dismiss;
    Exit;
  end;
  if Button <> mbLeft then
    Exit;
  CurY := Px(TopPaddingBase);
  ItemH := Px(ItemHeightBase);
  SepH := Px(SeparatorHeightBase);
  for I := 0 to FItems.Count - 1 do
  begin
    E := TMenuItemEntry(FItems[I]);
    if E.Separator then
      Inc(CurY, SepH)
    else
    begin
      if (Y >= CurY) and (Y < CurY + ItemH) and E.Enabled then
      begin
        ChooseIndex(I);
        Exit;
      end;
      Inc(CurY, ItemH);
    end;
  end;
end;

procedure TMenuPopup.Deactivate;
begin
  inherited Deactivate;
  if not FClosingByChoice then
    Dismiss;
end;

end.
