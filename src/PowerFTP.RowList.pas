unit PowerFTP.RowList;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Graphics, Controls, Forms, LCLType, Math,
  PowerFTP.Theme, PowerFTP.Controls;

type
  TRowDrawEvent = procedure(Sender: TObject; Index: Integer; ACanvas: TCanvas;
    const ARow: TRect; ASelected, AHovered, AFocused: Boolean) of object;
  TRowActivateEvent = procedure(Sender: TObject; Index: Integer) of object;

  TRowList = class(TCustomControl)
  private
    FRowCount: Integer;
    FRowHeight: Integer;
    FSelectedIndex: Integer;
    FHotIndex: Integer;
    FScrollY: Integer;
    FMaxScroll: Integer;
    FOnDrawRow: TRowDrawEvent;
    FOnRowActivate: TRowActivateEvent;
    FOnSelectionChanged: TNotifyEvent;
    FEmptyTitle: string;
    FEmptyDetail: string;
    FScrollWidth: Integer;
    FThumbTop: Integer;
    FThumbHeight: Integer;
    FBodyHeight: Integer;
    FLastClickTick: QWord;
    FLastClickIndex: Integer;
    FDraggingThumb: Boolean;
    FDragStartY: Integer;
    FDragStartScroll: Integer;
    procedure SetSelectedIndex(const Value: Integer);
    procedure SetRowCount(const Value: Integer);
    procedure SetRowHeight(const Value: Integer);
    procedure SetEmptyTitle(const Value: string);
    procedure SetEmptyDetail(const Value: string);
    procedure UpdateMetrics;
    procedure DoSelectionChanged;
    procedure EnsureVisible;
  protected
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseLeave; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ApplyTheme;
    procedure InvalidateList;
    procedure RefreshRows(KeepSelection: Boolean = True);
    property RowCount: Integer read FRowCount write SetRowCount;
    property RowHeight: Integer read FRowHeight write SetRowHeight;
    property SelectedIndex: Integer read FSelectedIndex write SetSelectedIndex;
    property EmptyTitle: string read FEmptyTitle write SetEmptyTitle;
    property EmptyDetail: string read FEmptyDetail write SetEmptyDetail;
    property OnDrawRow: TRowDrawEvent read FOnDrawRow write FOnDrawRow;
    property OnRowActivate: TRowActivateEvent read FOnRowActivate write FOnRowActivate;
    property OnSelectionChanged: TNotifyEvent read FOnSelectionChanged write FOnSelectionChanged;
  end;

implementation

constructor TRowList.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ParentFont := True;
  TabStop := True;
  DoubleBuffered := True;
  ControlStyle := ControlStyle + [csOpaque];
  FRowCount := 0;
  FRowHeight := Px(64);
  FSelectedIndex := -1;
  FHotIndex := -1;
  FScrollY := 0;
  FMaxScroll := 0;
  FScrollWidth := Px(14);
  FEmptyTitle := '';
  FEmptyDetail := '';
  FLastClickIndex := -1;
  FBodyHeight := 0;
end;

procedure TRowList.ApplyTheme;
begin
  Invalidate;
end;

procedure TRowList.UpdateMetrics;
var
  H: Integer;
begin
  FScrollWidth := Px(14);
  H := ClientHeight;
  FBodyHeight := H;
  FMaxScroll := Max(0, FRowCount * FRowHeight - FBodyHeight);
  if FScrollY > FMaxScroll then
    FScrollY := FMaxScroll;
  if FScrollY < 0 then
    FScrollY := 0;
end;

procedure TRowList.SetSelectedIndex(const Value: Integer);
var
  V: Integer;
begin
  V := Value;
  if V < -1 then
    V := -1;
  if V >= FRowCount then
    V := FRowCount - 1;
  if FSelectedIndex <> V then
  begin
    FSelectedIndex := V;
    EnsureVisible;
    Invalidate;
    DoSelectionChanged;
  end;
end;

procedure TRowList.SetRowCount(const Value: Integer);
begin
  FRowCount := Max(0, Value);
  if FSelectedIndex >= FRowCount then
    FSelectedIndex := FRowCount - 1;
  UpdateMetrics;
  Invalidate;
end;

procedure TRowList.SetRowHeight(const Value: Integer);
begin
  if Value >= Px(24) then
  begin
    FRowHeight := Value;
    UpdateMetrics;
    Invalidate;
  end;
end;

procedure TRowList.SetEmptyTitle(const Value: string);
begin
  if FEmptyTitle <> Value then
  begin
    FEmptyTitle := Value;
    Invalidate;
  end;
end;

procedure TRowList.SetEmptyDetail(const Value: string);
begin
  if FEmptyDetail <> Value then
  begin
    FEmptyDetail := Value;
    Invalidate;
  end;
end;

procedure TRowList.DoSelectionChanged;
begin
  if Assigned(FOnSelectionChanged) then
    FOnSelectionChanged(Self);
end;

procedure TRowList.EnsureVisible;
var
  TopY, BottomY: Integer;
begin
  if (FSelectedIndex < 0) or (FRowCount = 0) then
    Exit;
  TopY := FSelectedIndex * FRowHeight;
  BottomY := TopY + FRowHeight;
  if TopY < FScrollY then
    FScrollY := TopY
  else if BottomY > FScrollY + FBodyHeight then
    FScrollY := BottomY - FBodyHeight;
  if FScrollY < 0 then
    FScrollY := 0;
  if FScrollY > FMaxScroll then
    FScrollY := FMaxScroll;
end;

procedure TRowList.InvalidateList;
begin
  UpdateMetrics;
  Invalidate;
end;

procedure TRowList.RefreshRows(KeepSelection: Boolean);
begin
  UpdateMetrics;
  if not KeepSelection then
    FSelectedIndex := -1;
  Invalidate;
end;

procedure TRowList.Paint;
var
  P: TThemePalette;
  Bg, Border: TColor;
  R, RowR, ClipR: TRect;
  I, Y: Integer;
  ThumbH, ThumbTop, TrackH: Integer;
begin
  P := Palette;
  if Parent <> nil then
    Bg := Parent.Color
  else
    Bg := P.Back;
  UpdateMetrics;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Bg;
  Canvas.FillRect(Rect(0, 0, ClientWidth, ClientHeight));
  Border := P.ListBorder;
  if Focused then
    Border := P.Accent;
  FillRounded(Canvas, Rect(0, 0, ClientWidth, ClientHeight), Px(10), P.Surface2, Border, IfThen(Focused, 2, 1));
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := P.Surface2;
  Canvas.FillRect(Rect(Px(2), Px(2), ClientWidth - Px(2), ClientHeight - Px(2)));

  if FRowCount = 0 then
  begin
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Name := UiFontName;
    Canvas.Font.Size := Round(Max(9.0, 13.0 * GuiScale));
    Canvas.Font.Bold := True;
    Canvas.Font.Color := P.Text;
    Canvas.TextOut((ClientWidth - Canvas.TextWidth(FEmptyTitle)) div 2,
      (ClientHeight - Px(40)) div 2, FitText(Canvas, FEmptyTitle, ClientWidth - Px(40)));
    if FEmptyDetail <> '' then
    begin
      Canvas.Font.Size := Round(Max(8.0, 9.5 * GuiScale));
      Canvas.Font.Bold := False;
      Canvas.Font.Color := P.TextMuted;
      Canvas.TextOut((ClientWidth - Canvas.TextWidth(FEmptyDetail)) div 2,
        (ClientHeight - Px(40)) div 2 + Px(28), FitText(Canvas, FEmptyDetail, ClientWidth - Px(40)));
    end;
  end
  else
  begin
    ClipR := Rect(Px(2), Px(2), ClientWidth - Px(2), ClientHeight - Px(2));
    Canvas.ClipRect := ClipR;
    for I := 0 to FRowCount - 1 do
    begin
      Y := Px(2) + I * FRowHeight - FScrollY;
      if Y + FRowHeight <= Px(2) then
        Continue;
      if Y >= ClientHeight - Px(2) then
        Break;
      RowR := Rect(Px(5), Y + Px(2), ClientWidth - Px(5), Y + FRowHeight - Px(2));
      if I = FSelectedIndex then
      begin
        Canvas.Brush.Style := bsSolid;
        Canvas.Brush.Color := P.Selection;
        Canvas.Pen.Style := psSolid;
        Canvas.Pen.Color := P.ListBorder;
        Canvas.Pen.Width := 1;
        Canvas.RoundRect(RowR.Left, RowR.Top, RowR.Right, RowR.Bottom, Px(7), Px(7));
      end
      else if I = FHotIndex then
      begin
        Canvas.Brush.Style := bsSolid;
        Canvas.Brush.Color := P.Hover;
        Canvas.Pen.Style := psClear;
        Canvas.RoundRect(RowR.Left, RowR.Top, RowR.Right, RowR.Bottom, Px(7), Px(7));
      end;
      if Assigned(FOnDrawRow) then
      begin
        Canvas.Pen.Style := psSolid;
        Canvas.Pen.Width := 1;
        Canvas.Brush.Style := bsClear;
        FOnDrawRow(Self, I, Canvas, RowR, I = FSelectedIndex, I = FHotIndex, Focused);
      end;
    end;
    Canvas.ClipRect := Rect(0, 0, ClientWidth, ClientHeight);
  end;

  if FMaxScroll > 0 then
  begin
    TrackH := ClientHeight - Px(6);
    ThumbH := Max(Px(28), Round(TrackH * ClientHeight / Max(1, FRowCount * FRowHeight)));
    if ThumbH > TrackH then
      ThumbH := TrackH;
    ThumbTop := Px(3) + Round((TrackH - ThumbH) * FScrollY / Max(1, FMaxScroll));
    FThumbTop := ThumbTop;
    FThumbHeight := ThumbH;
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := P.ScrollTrack;
    Canvas.Pen.Style := psSolid;
    Canvas.Pen.Color := P.ScrollThumb;
    Canvas.Pen.Width := 1;
    Canvas.RoundRect(ClientWidth - FScrollWidth + Px(3), Px(3),
      ClientWidth - Px(3), ClientHeight - Px(3), Px(4), Px(4));
    Canvas.Pen.Style := psClear;
    Canvas.Brush.Color := P.ScrollThumb;
    Canvas.RoundRect(ClientWidth - FScrollWidth + Px(4), FThumbTop,
      ClientWidth - Px(4), FThumbTop + FThumbHeight, Px(4), Px(4));
    Canvas.Pen.Style := psSolid;
  end;
  if Focused then
  begin
    Canvas.Pen.Style := psSolid;
    Canvas.Pen.Color := Border;
    Canvas.Pen.Width := 2;
    Canvas.Brush.Style := bsClear;
    Canvas.RoundRect(1, 1, ClientWidth - 1, ClientHeight - 1, Px(10), Px(10));
    Canvas.Pen.Width := 1;
  end;
  Canvas.Brush.Style := bsClear;
end;

procedure TRowList.Resize;
begin
  inherited Resize;
  UpdateMetrics;
  Invalidate;
end;

procedure TRowList.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Index: Integer;
  Tick: QWord;
begin
  inherited MouseDown(Button, Shift, X, Y);
  if not Enabled then
    Exit;
  SetFocus;
  if FMaxScroll > 0 then
  begin
    if X >= ClientWidth - FScrollWidth then
    begin
      if (Y >= FThumbTop) and (Y <= FThumbTop + FThumbHeight) then
      begin
        FDraggingThumb := True;
        FDragStartY := Y;
        FDragStartScroll := FScrollY;
      end
      else if Y < FThumbTop then
        FScrollY := Max(0, FScrollY - FRowHeight)
      else
        FScrollY := Min(FMaxScroll, FScrollY + FRowHeight);
      Invalidate;
      Exit;
    end;
  end;
  if Button <> mbLeft then
    Exit;
  Index := (Y - Px(2) + FScrollY) div Max(1, FRowHeight);
  if (Index >= 0) and (Index < FRowCount) then
  begin
    Tick := GetTickCount64;
    SetSelectedIndex(Index);
    if (FLastClickIndex = Index) and ((Tick - FLastClickTick) <= 500) then
    begin
      FLastClickIndex := -1;
      if Assigned(FOnRowActivate) then
        FOnRowActivate(Self, Index);
    end
    else
    begin
      FLastClickIndex := Index;
      FLastClickTick := Tick;
    end;
  end
  else
    SetSelectedIndex(-1);
end;

procedure TRowList.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  Index, NewHot: Integer;
begin
  inherited MouseMove(Shift, X, Y);
  if FDraggingThumb then
  begin
    if ssLeft in Shift then
    begin
      FScrollY := EnsureRange(FDragStartScroll + Round((Y - FDragStartY) * FMaxScroll / Max(1, ClientHeight - FThumbHeight - Px(6))), 0, FMaxScroll);
      Invalidate;
    end;
    Exit;
  end;
  NewHot := -1;
  if (X >= 0) and (X < ClientWidth - FScrollWidth) and (Y >= Px(2)) and (Y < ClientHeight - Px(2)) then
  begin
    Index := (Y - Px(2) + FScrollY) div Max(1, FRowHeight);
    if (Index >= 0) and (Index < FRowCount) then
      NewHot := Index;
  end;
  if NewHot <> FHotIndex then
  begin
    FHotIndex := NewHot;
    Invalidate;
  end;
end;

procedure TRowList.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
  FDraggingThumb := False;
end;

procedure TRowList.MouseLeave;
begin
  inherited MouseLeave;
  if FHotIndex <> -1 then
  begin
    FHotIndex := -1;
    Invalidate;
  end;
end;

procedure TRowList.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if not Enabled then
    Exit;
  case Key of
    VK_UP:
      begin
        Key := 0;
        if FSelectedIndex > 0 then
          SetSelectedIndex(FSelectedIndex - 1)
        else if FSelectedIndex < 0 then
          SetSelectedIndex(0);
      end;
    VK_DOWN:
      begin
        Key := 0;
        if FSelectedIndex < FRowCount - 1 then
          SetSelectedIndex(FSelectedIndex + 1)
        else if FSelectedIndex < 0 then
          SetSelectedIndex(0);
      end;
    VK_HOME:
      begin
        Key := 0;
        SetSelectedIndex(0);
      end;
    VK_END:
      begin
        Key := 0;
        SetSelectedIndex(FRowCount - 1);
      end;
    VK_PRIOR:
      begin
        Key := 0;
        SetSelectedIndex(Max(0, FSelectedIndex - 5));
      end;
    VK_NEXT:
      begin
        Key := 0;
        SetSelectedIndex(Min(FRowCount - 1, FSelectedIndex + 5));
      end;
    VK_RETURN:
      begin
        Key := 0;
        if (FSelectedIndex >= 0) and Assigned(FOnRowActivate) then
          FOnRowActivate(Self, FSelectedIndex);
      end;
  end;
end;

function TRowList.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  if WheelDelta > 0 then
    FScrollY := Max(0, FScrollY - FRowHeight * 2)
  else
    FScrollY := Min(FMaxScroll, FScrollY + FRowHeight * 2);
  Invalidate;
  Result := True;
end;

end.
