unit PowerFTP.FileListView;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Graphics, Controls, Forms, ExtCtrls, Math, LCLType,
  PowerFTP.Theme, PowerFTP.Controls, PowerFTP.Types;

type
  TFileColumn = (fcName, fcExtension, fcPermission, fcOwner, fcSize, fcModified);

  TFileViewItemEvent = procedure(Entry: TFileEntry) of object;
  TFileViewColumnEvent = procedure(Column: TFileColumn) of object;
  TFileViewContextEvent = procedure(Entry: TFileEntry; ScreenX, ScreenY: Integer) of object;
  TFileViewNotify = procedure of object;

  TFileListView = class(TCustomControl)
  private
    FItems: TList;
    FShowRemoteColumns: Boolean;
    FColumnOrder: string;
    FSortColumn: TFileColumn;
    FSortAscending: Boolean;
    FSelectedIndex: Integer;
    FSelectionAnchor: Integer;
    FHotIndex: Integer;
    FScrollY: Integer;
    FScrollX: Integer;
    FEmptyTitle: string;
    FEmptyDetail: string;
    FOnItemActivate: TFileViewItemEvent;
    FOnSortRequest: TFileViewColumnEvent;
    FOnContextMenu: TFileViewContextEvent;
    FOnSelectionChanged: TFileViewNotify;
    FOnTreeRequest: TFileViewNotify;
    FOnPropertiesRequest: TFileViewNotify;
    FManualColumns: Boolean;
    FColumnWidths: array[TFileColumn] of Integer;
    FAutoFitWidths: array[TFileColumn] of Integer;
    FColumnAutoFitDone: Boolean;
    FColumns: array[0..5] of TFileColumn;
    FColumnCount: Integer;
    FColumnLefts: array[0..5] of Integer;
    FColumnRights: array[0..5] of Integer;
    FCheckWidth: Integer;
    FHeaderHeight: Integer;
    FRowHeight: Integer;
    FScrollWidth: Integer;
    FHScrollHeight: Integer;
    FContentWidth: Integer;
    FTotalWidth: Integer;
    FHScrollVisible: Boolean;
    FVScrollVisible: Boolean;
    FMaxHScroll: Integer;
    FMaxVScroll: Integer;
    FBodyTop: Integer;
    FBodyBottom: Integer;
    FLongTimer: TTimer;
    FActivityTimer: TTimer;
    FTransferNames: TStringList;
    FActivityPhase: Integer;
    FPressIndex: Integer;
    FPressX: Integer;
    FPressY: Integer;
    FMouseIsDown: Boolean;
    FDragMode: Integer;
    FResizeColumn: TFileColumn;
    FResizeStartX: Integer;
    FResizeStartWidth: Integer;
    FScrollDragStart: Integer;
    FScrollDragOffset: Integer;
    FLastClickTick: QWord;
    FLastClickIndex: Integer;
    procedure LongPressTimer(Sender: TObject);
    procedure ActivityTimerTick(Sender: TObject);
    procedure NotifySelection;
    procedure CheckSelectionRange(AStartIndex, AEndIndex: Integer);
    function EntryHasTransferActivity(const AName: string): Boolean;
    procedure DrawCheckBox(const R: TRect; State: Integer; const P: TThemePalette; ARow: Boolean);
    procedure DrawEntryCell(E: TFileEntry; AColumn: TFileColumn; const R: TRect;
      const P: TThemePalette; AX: Integer; ASelected, ATransferring: Boolean);
    procedure DrawFolderGlyph(AX, AY, ASize: Integer; AColor: TColor);
    procedure DrawFileGlyph(AX, AY, ASize: Integer; AColor: TColor);
    procedure DrawScrollbars(const P: TThemePalette; VTrackTop, VTrackH, VThumbTop, VThumbH: Integer);
    procedure DrawHScrollbar(const P: TThemePalette; HTrackW, HThumbLeft, HThumbW: Integer);
    function ColumnDividerAt(X, Y: Integer): Integer;
    procedure AutoFitColumns;
    procedure BuildVisibleColumns;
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
    destructor Destroy; override;
    procedure ApplyTheme;
    procedure SetShowRemoteColumns(const Value: Boolean);
    procedure SetColumnOrder(const Value: string);
    procedure SetSort(const AColumn: TFileColumn; AAscending: Boolean);
    procedure SetEmptyTitle(const Value: string);
    procedure SetEmptyDetail(const Value: string);
    procedure SetTransferActivity(const ANames: TStrings);
    procedure SetSelectedIndexInternal(Value: Integer; DoNotify: Boolean = True);
    procedure SetItems(AItems: TList);
    procedure SetColumnWidth(AColumn: TFileColumn; AWidth: Integer);
    procedure ResetScroll;
    procedure EnsureSelectedVisible;
    procedure SetSelectedEntry(Entry: TFileEntry);
    function SelectedEntry: TFileEntry;
    procedure GetActionEntries(AOut: TList);
    procedure SelectAllVisible;
    procedure UnselectAllVisible;
    procedure ReverseSelection;
    procedure CheckAllVisible;
    procedure ClearAllChecks;
    function CheckedCount: Integer;
    function AllCheckedState: Integer;
    property Items: TList read FItems;
    property ShowRemoteColumns: Boolean read FShowRemoteColumns write SetShowRemoteColumns;
    property SortColumn: TFileColumn read FSortColumn;
    property SortAscending: Boolean read FSortAscending;
    property SelectedIndex: Integer read FSelectedIndex;
    property EmptyTitle: string read FEmptyTitle write SetEmptyTitle;
    property EmptyDetail: string read FEmptyDetail write SetEmptyDetail;
    property OnItemActivate: TFileViewItemEvent read FOnItemActivate write FOnItemActivate;
    property OnSortRequest: TFileViewColumnEvent read FOnSortRequest write FOnSortRequest;
    property OnContextMenu: TFileViewContextEvent read FOnContextMenu write FOnContextMenu;
    property OnSelectionChanged: TFileViewNotify read FOnSelectionChanged write FOnSelectionChanged;
    property OnTreeRequest: TFileViewNotify read FOnTreeRequest write FOnTreeRequest;
    property OnPropertiesRequest: TFileViewNotify read FOnPropertiesRequest write FOnPropertiesRequest;
  end;

implementation

const
  BaseColumnWidths: array[TFileColumn] of Integer =
    (135, 96, 88, 52, 54, 98);

function FileColumnKey(AColumn: TFileColumn): string;
begin
  case AColumn of
    fcName: Result := ColumnKeyName;
    fcExtension: Result := ColumnKeyExtension;
    fcPermission: Result := ColumnKeyPermission;
    fcOwner: Result := ColumnKeyOwner;
    fcSize: Result := ColumnKeySize;
    fcModified: Result := ColumnKeyModified;
  else
    Result := '';
  end;
end;

function FileColumnCaption(AColumn: TFileColumn): string;
begin
  Result := ColumnDisplayName(FileColumnKey(AColumn));
end;

function TryFileColumnFromKey(const Key: string; out AColumn: TFileColumn): Boolean;
begin
  Result := True;
  if Key = ColumnKeyName then
    AColumn := fcName
  else if Key = ColumnKeyExtension then
    AColumn := fcExtension
  else if Key = ColumnKeyPermission then
    AColumn := fcPermission
  else if Key = ColumnKeyOwner then
    AColumn := fcOwner
  else if Key = ColumnKeySize then
    AColumn := fcSize
  else if Key = ColumnKeyModified then
    AColumn := fcModified
  else
    Result := False;
end;

function FileColumnCellText(E: TFileEntry; AColumn: TFileColumn): string;
var
  Ext: string;
begin
  case AColumn of
    fcName: Result := E.Name;
    fcExtension:
      begin
        if E.IsDirectory then
          Result := '—'
        else
        begin
          Ext := E.FileExtension;
          if Ext = '' then
            Result := '—'
          else
            Result := Ext;
        end;
      end;
    fcPermission: if E.Permission = '' then Result := '—' else Result := E.Permission;
    fcOwner: if E.Owner = '' then Result := '—' else Result := E.Owner;
    fcSize:
      if E.IsDirectory then
        Result := '—'
      else
        Result := FileSizeText(E.Size);
    fcModified:
      if E.Modified = 0 then
        Result := '—'
      else
        Result := ModTimeText(E.Modified);
  else
    Result := '';
  end;
end;

constructor TFileListView.Create(AOwner: TComponent);
var
  Col: TFileColumn;
begin
  inherited Create(AOwner);
  ParentFont := True;
  TabStop := True;
  DoubleBuffered := True;
  ControlStyle := ControlStyle + [csOpaque];
  FItems := TList.Create;
  FShowRemoteColumns := False;
  FColumnOrder := DefaultColumnOrder;
  FSortColumn := fcName;
  FSortAscending := True;
  FSelectedIndex := -1;
  FSelectionAnchor := -1;
  FHotIndex := -1;
  FScrollY := 0;
  FScrollX := 0;
  FEmptyTitle := '';
  FEmptyDetail := '';
  for Col := Low(TFileColumn) to High(TFileColumn) do
  begin
    FColumnWidths[Col] := Px(BaseColumnWidths[Col]);
    FAutoFitWidths[Col] := FColumnWidths[Col];
  end;
  FManualColumns := False;
  FColumnAutoFitDone := False;
  FCheckWidth := Px(40);
  FHeaderHeight := Px(38);
  FRowHeight := Px(46);
  FScrollWidth := Px(14);
  FHScrollHeight := Px(14);
  FLongTimer := TTimer.Create(Self);
  FLongTimer.Interval := 550;
  FLongTimer.Enabled := False;
  FLongTimer.OnTimer := @LongPressTimer;
  FTransferNames := TStringList.Create;
  FTransferNames.CaseSensitive := False;
  FActivityPhase := 0;
  FActivityTimer := TTimer.Create(Self);
  FActivityTimer.Interval := 80;
  FActivityTimer.Enabled := False;
  FActivityTimer.OnTimer := @ActivityTimerTick;
  FLastClickIndex := -1;
  FPressIndex := -1;
  FDragMode := 0;
end;

destructor TFileListView.Destroy;
begin
  FTransferNames.Free;
  FItems.Free;
  inherited Destroy;
end;

procedure TFileListView.ApplyTheme;
begin
  Invalidate;
end;

procedure TFileListView.SetShowRemoteColumns(const Value: Boolean);
begin
  if FShowRemoteColumns <> Value then
  begin
    FShowRemoteColumns := Value;
    if not FManualColumns then
      FColumnAutoFitDone := False;
    Invalidate;
  end;
end;

procedure TFileListView.SetSort(const AColumn: TFileColumn; AAscending: Boolean);
begin
  FSortColumn := AColumn;
  FSortAscending := AAscending;
  Invalidate;
end;

procedure TFileListView.SetColumnOrder(const Value: string);
var
  Normalized: string;
begin
  Normalized := NormalizeColumnOrder(Value);
  if FColumnOrder <> Normalized then
  begin
    FColumnOrder := Normalized;
    FScrollX := 0;
    Invalidate;
  end;
end;

procedure TFileListView.BuildVisibleColumns;
var
  Rest, Key: string;
  Comma: Integer;
  Col: TFileColumn;
begin
  FColumnCount := 0;
  Rest := FColumnOrder + ',';
  while Rest <> '' do
  begin
    Comma := Pos(',', Rest);
    if Comma = 0 then
      Break;
    Key := Copy(Rest, 1, Comma - 1);
    Delete(Rest, 1, Comma);
    if not TryFileColumnFromKey(Key, Col) then
      Continue;
    if (not FShowRemoteColumns) and (Col in [fcPermission, fcOwner]) then
      Continue;
    if FColumnCount > High(FColumns) then
      Break;
    FColumns[FColumnCount] := Col;
    Inc(FColumnCount);
  end;
end;

procedure TFileListView.SetEmptyTitle(const Value: string);
begin
  if FEmptyTitle <> Value then
  begin
    FEmptyTitle := Value;
    Invalidate;
  end;
end;

procedure TFileListView.SetEmptyDetail(const Value: string);
begin
  if FEmptyDetail <> Value then
  begin
    FEmptyDetail := Value;
    Invalidate;
  end;
end;

procedure TFileListView.SetItems(AItems: TList);
var
  I: Integer;
begin
  FItems.Clear;
  if AItems <> nil then
    for I := 0 to AItems.Count - 1 do
      FItems.Add(AItems[I]);
  if FSelectedIndex >= FItems.Count then
    FSelectedIndex := FItems.Count - 1;
  FSelectionAnchor := FSelectedIndex;
  FHotIndex := -1;
  FScrollY := 0;
  FScrollX := 0;
  FLastClickIndex := -1;
  Invalidate;
end;

procedure TFileListView.SetColumnWidth(AColumn: TFileColumn; AWidth: Integer);
begin
  FManualColumns := True;
  FColumnWidths[AColumn] := Max(Px(44), AWidth);
  Invalidate;
end;

function TFileListView.ColumnDividerAt(X, Y: Integer): Integer;
var
  I: Integer;
begin
  Result := -1;
  if (Y < 0) or (Y >= FHeaderHeight) or (X < FCheckWidth) or (X > FContentWidth) then
    Exit;
  for I := 0 to FColumnCount - 1 do
    if Abs(X - FColumnRights[I]) <= Px(5) then
      Exit(I);
end;

procedure TFileListView.AutoFitColumns;
var
  I, J, W, ArrowW, IconSize, NameOffset: Integer;
  E: TFileEntry;
begin
  IconSize := Min(Px(20), FRowHeight - Px(16));
  Canvas.Font.Name := UiFontName;
  Canvas.Font.Size := Round(Max(6.5, 7.5 * GuiScale));
  Canvas.Font.Bold := False;
  ArrowW := Max(Px(8), Canvas.TextWidth('▲'));
  Canvas.Font.Size := Round(Max(7.0, 8.0 * GuiScale));
  Canvas.Font.Bold := True;
  for I := 0 to FColumnCount - 1 do
  begin
    W := Px(8) + Canvas.TextWidth(FileColumnCaption(FColumns[I])) + Px(5) + ArrowW + Px(8);
    FAutoFitWidths[FColumns[I]] := Max(Px(44), W);
  end;
  Canvas.Font.Name := UiFontName;
  Canvas.Font.Size := Round(Max(8.0, 10.0 * GuiScale));
  NameOffset := Px(8) + IconSize + Px(8);
  for I := 0 to FItems.Count - 1 do
  begin
    E := TFileEntry(FItems[I]);
    Canvas.Font.Bold := E.IsDirectory;
    W := NameOffset + Canvas.TextWidth(E.Name) + Px(8);
    if W > FAutoFitWidths[fcName] then
      FAutoFitWidths[fcName] := W;
  end;
  Canvas.Font.Size := Round(Max(8.0, 9.5 * GuiScale));
  Canvas.Font.Bold := False;
  for I := 0 to FColumnCount - 1 do
  begin
    if FColumns[I] = fcName then
      Continue;
    for J := 0 to FItems.Count - 1 do
    begin
      E := TFileEntry(FItems[J]);
      W := Px(8) + Canvas.TextWidth(FileColumnCellText(E, FColumns[I])) + Px(8);
      if W > FAutoFitWidths[FColumns[I]] then
        FAutoFitWidths[FColumns[I]] := W;
    end;
  end;
end;

procedure TFileListView.ResetScroll;
begin
  FScrollX := 0;
  FScrollY := 0;
  Invalidate;
end;

procedure TFileListView.SetSelectedIndexInternal(Value: Integer; DoNotify: Boolean);
begin
  if Value < -1 then
    Value := -1;
  if Value >= FItems.Count then
    Value := FItems.Count - 1;
  if FSelectedIndex <> Value then
  begin
    FSelectedIndex := Value;
    FSelectionAnchor := Value;
    Invalidate;
    if DoNotify then
      NotifySelection;
  end;
end;

procedure TFileListView.NotifySelection;
begin
  if Assigned(FOnSelectionChanged) then
    FOnSelectionChanged;
end;

procedure TFileListView.CheckSelectionRange(AStartIndex, AEndIndex: Integer);
var
  I, FirstIndex, LastIndex: Integer;
begin
  if AStartIndex > AEndIndex then
  begin
    FirstIndex := AEndIndex;
    LastIndex := AStartIndex;
  end
  else
  begin
    FirstIndex := AStartIndex;
    LastIndex := AEndIndex;
  end;
  FirstIndex := Max(0, FirstIndex);
  LastIndex := Min(FItems.Count - 1, LastIndex);
  for I := FirstIndex to LastIndex do
    TFileEntry(FItems[I]).Checked := True;
end;

procedure TFileListView.ActivityTimerTick(Sender: TObject);
begin
  FActivityPhase := (FActivityPhase + 1) mod 8;
  Invalidate;
end;

function TFileListView.EntryHasTransferActivity(const AName: string): Boolean;
begin
  Result := (FTransferNames.Count > 0) and (FTransferNames.IndexOf(AName) >= 0);
end;

procedure TFileListView.SetTransferActivity(const ANames: TStrings);
var
  I: Integer;
  ListChanged: Boolean;
begin
  if ANames = nil then
  begin
    if FTransferNames.Count = 0 then
      Exit;
    FTransferNames.Clear;
  end
  else
  begin
    ListChanged := FTransferNames.Count <> ANames.Count;
    if not ListChanged then
      for I := 0 to ANames.Count - 1 do
        if not SameText(FTransferNames[I], ANames[I]) then
        begin
          ListChanged := True;
          Break;
        end;
    if not ListChanged then
      Exit;
    FTransferNames.Assign(ANames);
  end;
  FActivityPhase := 0;
  FActivityTimer.Enabled := FTransferNames.Count > 0;
  Invalidate;
end;

function TFileListView.SelectedEntry: TFileEntry;
begin
  if (FSelectedIndex >= 0) and (FSelectedIndex < FItems.Count) then
    Result := TFileEntry(FItems[FSelectedIndex])
  else
    Result := nil;
end;

procedure TFileListView.SetSelectedEntry(Entry: TFileEntry);
var
  I: Integer;
begin
  for I := 0 to FItems.Count - 1 do
    if TFileEntry(FItems[I]) = Entry then
    begin
      SetSelectedIndexInternal(I);
      Exit;
    end;
  SetSelectedIndexInternal(-1);
end;

procedure TFileListView.EnsureSelectedVisible;
var
  Y: Integer;
Begin
  if FSelectedIndex < 0 then
    Exit;
  Y := FSelectedIndex * FRowHeight;
  if Y < FScrollY then
    FScrollY := Y
  else if Y + FRowHeight > FScrollY + (FBodyBottom - FBodyTop) then
    FScrollY := Y + FRowHeight - (FBodyBottom - FBodyTop);
  if FScrollY < 0 then
    FScrollY := 0;
  if FScrollY > FMaxVScroll then
    FScrollY := FMaxVScroll;
end;

procedure TFileListView.GetActionEntries(AOut: TList);
var
  I: Integer;
  AnyChecked: Boolean;
begin
  if AOut = nil then
    Exit;
  AnyChecked := False;
  for I := 0 to FItems.Count - 1 do
    if TFileEntry(FItems[I]).Checked then
    begin
      AOut.Add(FItems[I]);
      AnyChecked := True;
    end;
  if (not AnyChecked) and (FSelectedIndex >= 0) and (FSelectedIndex < FItems.Count) then
    AOut.Add(FItems[FSelectedIndex]);
end;

procedure TFileListView.SelectAllVisible;
var
  I: Integer;
begin
  for I := 0 to FItems.Count - 1 do
    TFileEntry(FItems[I]).Checked := True;
  FSelectionAnchor := FSelectedIndex;
  Invalidate;
  NotifySelection;
end;

procedure TFileListView.UnselectAllVisible;
var
  I: Integer;
begin
  for I := 0 to FItems.Count - 1 do
    TFileEntry(FItems[I]).Checked := False;
  FSelectedIndex := -1;
  FSelectionAnchor := -1;
  Invalidate;
  NotifySelection;
end;

procedure TFileListView.ReverseSelection;
var
  I: Integer;
  AnyChecked: Boolean;
begin
  AnyChecked := False;
  for I := 0 to FItems.Count - 1 do
    if TFileEntry(FItems[I]).Checked then
    begin
      AnyChecked := True;
      Break;
    end;
  if (not AnyChecked) and (FSelectedIndex >= 0) and (FSelectedIndex < FItems.Count) then
    TFileEntry(FItems[FSelectedIndex]).Checked := True;
  for I := 0 to FItems.Count - 1 do
    TFileEntry(FItems[I]).Checked := not TFileEntry(FItems[I]).Checked;
  FSelectedIndex := -1;
  FSelectionAnchor := -1;
  Invalidate;
  NotifySelection;
end;

procedure TFileListView.CheckAllVisible;
begin
  SelectAllVisible;
end;

procedure TFileListView.ClearAllChecks;
begin
  UnselectAllVisible;
end;

function TFileListView.CheckedCount: Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to FItems.Count - 1 do
    if TFileEntry(FItems[I]).Checked then
      Inc(Result);
end;

function TFileListView.AllCheckedState: Integer;
var
  I, Count: Integer;
begin
  if FItems.Count = 0 then
    Exit(0);
  Count := CheckedCount;
  if Count = 0 then
    Result := 0
  else if Count = FItems.Count then
    Result := 1
  else
    Result := 2;
end;

procedure TFileListView.Resize;
begin
  inherited Resize;
  Invalidate;
end;

procedure TFileListView.LongPressTimer(Sender: TObject);
var
  P: TPoint;
  E: TFileEntry;
begin
  FLongTimer.Enabled := False;
  if (not FMouseIsDown) or (FPressIndex < 0) or (FPressIndex >= FItems.Count) then
    Exit;
  E := TFileEntry(FItems[FPressIndex]);
  if Assigned(FOnContextMenu) then
  begin
    P := ClientToScreen(Point(FPressX, FPressY));
    FOnContextMenu(E, P.X, P.Y);
  end;
end;

procedure TFileListView.Paint;
var
  P: TThemePalette;
  Bg, ListBg, BorderColor: TColor;
  R, BodyR, HeaderR, RowR, ClipR, TextR: TRect;
  I, J, Y, VisibleRows: Integer;
  E: TFileEntry;
  SortArrow: string;
  ChkState: Integer;
  ColW, X, TxtX: Integer;
  HeaderText: string;
  RowTransferring: Boolean;
  AnyChecked: Boolean;
  VThumbTop, VThumbH, VTrackTop, VTrackH, HThumbLeft, HThumbW, HTrackW: Integer;
  ContentClip: TRect;
begin
  P := Palette;
  if Parent <> nil then
    Bg := Parent.Color
  else
    Bg := P.Back;

  // Layout pass: choose displayed columns and widths.
  BuildVisibleColumns;
  FCheckWidth := Px(40);
  FHeaderHeight := Px(38);
  FRowHeight := Px(46);
  FScrollWidth := Px(14);
  FHScrollHeight := Px(14);
  FContentWidth := Max(1, ClientWidth - FScrollWidth);
  if (not FManualColumns) and (not FColumnAutoFitDone) and (FItems.Count > 0) then
  begin
    AutoFitColumns;
    FColumnAutoFitDone := True;
  end;
  if not FManualColumns then
  begin
    for I := 0 to FColumnCount - 1 do
      FColumnWidths[FColumns[I]] := FAutoFitWidths[FColumns[I]];
  end;
  FTotalWidth := FCheckWidth;
  for I := 0 to FColumnCount - 1 do
    Inc(FTotalWidth, FColumnWidths[FColumns[I]]);
  if (not FManualColumns) and (FTotalWidth < FContentWidth) then
    Inc(FColumnWidths[fcName], FContentWidth - FTotalWidth);
  FTotalWidth := FCheckWidth;
  for I := 0 to FColumnCount - 1 do
    Inc(FTotalWidth, FColumnWidths[FColumns[I]]);
  FHScrollVisible := FTotalWidth > FContentWidth;
  if FHScrollVisible then
    FMaxHScroll := FTotalWidth - FContentWidth
  else
    FMaxHScroll := 0;
  if FScrollX > FMaxHScroll then
    FScrollX := FMaxHScroll;
  if FScrollX < 0 then
    FScrollX := 0;

  FBodyTop := FHeaderHeight;
  if FHScrollVisible then
    FBodyBottom := ClientHeight - FHScrollHeight
  else
    FBodyBottom := ClientHeight;
  if FBodyBottom < FBodyTop then
    FBodyBottom := FBodyTop;

  if FItems.Count > 0 then
    FMaxVScroll := Max(0, FItems.Count * FRowHeight - (FBodyBottom - FBodyTop))
  else
    FMaxVScroll := 0;
  if FScrollY > FMaxVScroll then
    FScrollY := FMaxVScroll;
  if FScrollY < 0 then
    FScrollY := 0;
  FVScrollVisible := FMaxVScroll > 0;

  // Draw the rounded list surface and border.
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Bg;
  Canvas.FillRect(Rect(0, 0, ClientWidth, ClientHeight));
  ListBg := P.Surface2;
  BorderColor := P.ListBorder;
  if Focused then
  begin
    ListBg := P.Surface2;
    BorderColor := P.Accent;
  end;
  FillRounded(Canvas, Rect(0, 0, ClientWidth, ClientHeight), Px(9), ListBg, BorderColor, IfThen(Focused, 2, 1));

  // Build column left/right positions.
  X := FCheckWidth - FScrollX;
  for I := 0 to FColumnCount - 1 do
  begin
    FColumnLefts[I] := X;
    FColumnRights[I] := X + FColumnWidths[FColumns[I]];
    Inc(X, FColumnWidths[FColumns[I]]);
  end;

  BodyR := Rect(0, FBodyTop, FContentWidth, FBodyBottom);
  HeaderR := Rect(0, 0, FContentWidth, FHeaderHeight);

  // Header background.
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := P.Surface2;
  Canvas.FillRect(Rect(Px(1), Px(1), FContentWidth - Px(1), FHeaderHeight));
  // Subtle line under the header.
  if FItems.Count > 0 then
  begin
    Canvas.Pen.Style := psSolid;
    Canvas.Pen.Color := P.Border;
    Canvas.Pen.Width := 1;
    Canvas.Line(Px(8), FHeaderHeight - 1, FContentWidth - Px(8), FHeaderHeight - 1);
  end;

  // Header checkbox.
  ChkState := AllCheckedState;
  if FItems.Count = 0 then
    ChkState := 0;
  DrawCheckBox(Rect(Px(10), (FHeaderHeight - Px(22)) div 2, Px(32), (FHeaderHeight + Px(22)) div 2), ChkState, P, False);

  // Header column captions, clipped like row columns.
  ContentClip := Rect(FCheckWidth, 0, FContentWidth, FHeaderHeight);
  Canvas.ClipRect := ContentClip;
  for I := 0 to FColumnCount - 1 do
  begin
    HeaderText := FileColumnCaption(FColumns[I]);
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Name := UiFontName;
    Canvas.Font.Size := Round(Max(7.0, 8.0 * GuiScale));
    Canvas.Font.Bold := True;
    Canvas.Font.Color := P.TextMuted;
    TxtX := FColumnLefts[I] + Px(8);
    TextR := Rect(TxtX, 0, FColumnRights[I] - Px(4), FHeaderHeight);
    Canvas.TextOut(TextR.Left, (FHeaderHeight - Canvas.TextHeight(HeaderText)) div 2,
      FitText(Canvas, HeaderText, Max(Px(10), TextR.Right - TextR.Left)));
    if FColumns[I] = FSortColumn then
    begin
      SortArrow := '▲';
      if not FSortAscending then
        SortArrow := '▼';
      Canvas.Font.Size := Round(Max(6.5, 7.5 * GuiScale));
      Canvas.Font.Color := P.Accent;
      Canvas.TextOut(Min(TextR.Right - Canvas.TextWidth(SortArrow) - Px(2),
        TextR.Left + Canvas.TextWidth(HeaderText) + Px(5)),
        (FHeaderHeight - Canvas.TextHeight(SortArrow)) div 2, SortArrow);
    end;
  end;
  Canvas.ClipRect := Rect(0, 0, ClientWidth, ClientHeight);

  // Body background and rows.
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := P.Surface2;
  Canvas.FillRect(BodyR);
  if FItems.Count = 0 then
  begin
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Name := UiFontName;
    Canvas.Font.Size := Round(Max(9.0, 12.0 * GuiScale));
    Canvas.Font.Bold := True;
    Canvas.Font.Color := P.Text;
    if FEmptyTitle = '' then
      FEmptyTitle := 'This folder is empty';
    Canvas.TextOut((ClientWidth - Canvas.TextWidth(FEmptyTitle)) div 2,
      FBodyTop + Max(Px(30), (FBodyBottom - FBodyTop - Px(36)) div 2), FEmptyTitle);
    Canvas.Font.Size := Round(Max(7.5, 9.0 * GuiScale));
    Canvas.Font.Bold := False;
    Canvas.Font.Color := P.TextMuted;
    if FEmptyDetail <> '' then
      Canvas.TextOut((ClientWidth - Canvas.TextWidth(FEmptyDetail)) div 2,
        FBodyTop + Max(Px(54), (FBodyBottom - FBodyTop - Px(36)) div 2 + Px(24)), FEmptyDetail);
  end
  else
  begin
    Canvas.ClipRect := BodyR;
    // Rows.
    for I := 0 to FItems.Count - 1 do
    begin
      Y := FBodyTop + I * FRowHeight - FScrollY;
      if Y + FRowHeight <= FBodyTop then
        Continue;
      if Y >= FBodyBottom then
        Break;
      E := TFileEntry(FItems[I]);
      RowR := Rect(0, Y, FContentWidth, Y + FRowHeight);
      if I = FSelectedIndex then
      begin
        Canvas.Brush.Style := bsSolid;
        Canvas.Brush.Color := P.Selection;
        Canvas.FillRect(Rect(Px(2), Y + Px(1), FContentWidth - Px(2), Y + FRowHeight - Px(1)));
      end
      else if I = FHotIndex then
      begin
        Canvas.Brush.Style := bsSolid;
        Canvas.Brush.Color := P.Hover;
        Canvas.FillRect(Rect(Px(2), Y + Px(1), FContentWidth - Px(2), Y + FRowHeight - Px(1)));
      end;

      // Column content clipped to the scrolling area.
      Canvas.ClipRect := Rect(FCheckWidth, FBodyTop, FContentWidth, FBodyBottom);
      RowTransferring := EntryHasTransferActivity(E.Name);
      for J := 0 to FColumnCount - 1 do
      begin
        ColW := FColumnRights[J] - FColumnLefts[J];
        TextR := Rect(FColumnLefts[J], Y, FColumnRights[J], Y + FRowHeight);
        DrawEntryCell(E, FColumns[J], TextR, P, FColumnLefts[J] + Px(8),
          I = FSelectedIndex, RowTransferring);
      end;

      // Checkbox remains pinned while the grid scrolls horizontally.
      Canvas.ClipRect := BodyR;
      DrawCheckBox(Rect(Px(10), Y + (FRowHeight - Px(22)) div 2, Px(32), Y + (FRowHeight + Px(22)) div 2),
        IfThen(E.Checked, 1, 0), P, True);
    end;
  end;
  Canvas.ClipRect := Rect(0, 0, ClientWidth, ClientHeight);

  // Vertical scrollbar.
  if FVScrollVisible then
  begin
    VTrackTop := FHeaderHeight;
    VTrackH := Max(1, FBodyBottom - FBodyTop);
    VThumbH := Max(Px(24), Round(VTrackH * VTrackH / Max(1, FItems.Count * FRowHeight)));
    if VThumbH > VTrackH then
      VThumbH := VTrackH;
    VThumbTop := VTrackTop + Round((VTrackH - VThumbH) * FScrollY / Max(1, FMaxVScroll));
    DrawScrollbars(P, VTrackTop, VTrackH, VThumbTop, VThumbH);
  end;
  if FHScrollVisible then
  begin
    HTrackW := ClientWidth;
    HThumbW := Max(Px(30), Round(HTrackW * FContentWidth / Max(1, FTotalWidth)));
    if HThumbW > HTrackW then
      HThumbW := HTrackW;
    HThumbLeft := Round((HTrackW - HThumbW) * FScrollX / Max(1, FMaxHScroll));
    DrawHScrollbar(P, HTrackW, HThumbLeft, HThumbW);
  end;

  // Border redraw ensures scrollbars and rows sit inside the rounded outline.
  if Focused then
  begin
    Canvas.Pen.Style := psSolid;
    Canvas.Pen.Color := BorderColor;
    Canvas.Pen.Width := 2;
    Canvas.Brush.Style := bsClear;
    Canvas.RoundRect(1, 1, ClientWidth - 1, ClientHeight - 1, Px(9), Px(9));
    Canvas.Pen.Width := 1;
  end;
end;

procedure TFileListView.DrawCheckBox(const R: TRect; State: Integer; const P: TThemePalette; ARow: Boolean);
var
  CR: TRect;
  Fill, Border, CheckColor: TColor;
  Mid: Integer;
begin
  CR := Rect(R.Left, R.Top, R.Right, R.Bottom);
  if State = 1 then
  begin
    Fill := P.Accent;
    Border := P.Accent;
    CheckColor := P.AccentText;
  end
  else
  begin
    Fill := P.Surface;
    if ARow and (FItems.Count > 0) then
      Fill := P.Surface;
    Border := P.ListBorder;
    CheckColor := P.Accent;
  end;
  FillRounded(Canvas, CR, Px(4), Fill, Border, IfThen(ARow, 1, 1));
  if State = 1 then
    DrawCheckMark(Canvas, Rect(CR.Left + Px(5), CR.Top + Px(6), CR.Right - Px(5), CR.Bottom - Px(4)), CheckColor, Max(2, Px(2)))
  else if State = 2 then
  begin
    Mid := (CR.Left + CR.Right) div 2;
    Canvas.Pen.Style := psSolid;
    Canvas.Pen.Color := P.Accent;
    Canvas.Pen.Width := Max(2, Px(2));
    Canvas.Line(Mid - Px(4), Mid, Mid + Px(4), Mid);
    Canvas.Pen.Width := 1;
  end;
  Canvas.Brush.Style := bsClear;
end;

procedure TFileListView.DrawEntryCell(E: TFileEntry; AColumn: TFileColumn; const R: TRect;
  const P: TThemePalette; AX: Integer; ASelected, ATransferring: Boolean);
var
  Txt, Ext: string;
  TxtColor, IconColor: TColor;
  TxtX, TxtW, IconSize, IconX, IconY, Bounce, ArcSize: Integer;
  Y: Integer;
  R2: TRect;
begin
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Name := UiFontName;
  TxtColor := P.TextMuted;
  IconColor := P.Accent;
  if E.IsHidden then
    IconColor := P.Purple;
  if AColumn = fcName then
  begin
    Txt := E.Name;
    TxtColor := P.Text;
    if E.IsHidden then
      TxtColor := P.Purple;
    Canvas.Font.Size := Round(Max(8.0, 10.0 * GuiScale));
    Canvas.Font.Bold := E.IsDirectory;
    Canvas.Font.Color := TxtColor;
    Y := R.Top + (R.Bottom - R.Top - Canvas.TextHeight('Ag')) div 2;
    IconSize := Min(Px(20), FRowHeight - Px(16));
    IconX := R.Left + Px(8);
    IconY := R.Top + (FRowHeight - IconSize) div 2;
    Bounce := 0;
    if ATransferring then
      Bounce := Round(Abs(Sin(FActivityPhase * Pi / 4)) * Px(2));
    IconColor := P.Accent;
    if E.IsHidden then
      IconColor := P.Purple;
    if E.IsDirectory then
      DrawFolderGlyph(IconX, IconY - Bounce, IconSize, IconColor)
    else
    begin
      Ext := LowerCase(E.FileExtension);
      if (Ext = 'pdf') then
        IconColor := P.Danger
      else if (Ext = 'png') or (Ext = 'jpg') or (Ext = 'jpeg') or (Ext = 'gif') or (Ext = 'svg') then
        IconColor := P.Purple
      else if (Ext = 'zip') or (Ext = 'rar') or (Ext = '7z') then
        IconColor := P.Warning;
      DrawFileGlyph(IconX, IconY - Bounce, IconSize, IconColor);
    end;
    if ATransferring then
    begin
      ArcSize := IconSize + Px(6);
      Canvas.Pen.Style := psSolid;
      Canvas.Pen.Color := P.Accent;
      Canvas.Pen.Width := Max(1, Px(2));
      Canvas.Brush.Style := bsClear;
      Canvas.Arc(IconX - Px(3), IconY - Px(3), IconX - Px(3) + ArcSize,
        IconY - Px(3) + ArcSize, (FActivityPhase * 45) * 16, 120 * 16);
      Canvas.Pen.Width := 1;
      Canvas.Brush.Style := bsClear;
    end;
    TxtX := IconX + IconSize + Px(8);
    Canvas.TextOut(TxtX, Y, FitText(Canvas, Txt, Max(Px(10), R.Right - TxtX - Px(6))));
    Exit;
  end;

  Canvas.Font.Size := Round(Max(8.0, 9.5 * GuiScale));
  Canvas.Font.Bold := False;
  Txt := FileColumnCellText(E, AColumn);
  Canvas.Font.Color := P.TextMuted;
  Y := R.Top + (R.Bottom - R.Top - Canvas.TextHeight('Ag')) div 2;
  TxtX := R.Left + Px(8);
  Canvas.TextOut(TxtX, Y, FitText(Canvas, Txt, Max(Px(8), R.Right - TxtX - Px(6))));
end;

procedure TFileListView.DrawFolderGlyph(AX, AY, ASize: Integer; AColor: TColor);
var
  Pt: array[0..6] of TPoint;
begin
  Canvas.AntialiasingMode := amOn;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := AColor;
  Canvas.Pen.Style := psClear;
  Pt[0] := Point(AX + Round(ASize * 0.08), AY + Round(ASize * 0.30));
  Pt[1] := Point(AX + Round(ASize * 0.08), AY + Round(ASize * 0.20));
  Pt[2] := Point(AX + Round(ASize * 0.38), AY + Round(ASize * 0.20));
  Pt[3] := Point(AX + Round(ASize * 0.48), AY + Round(ASize * 0.32));
  Pt[4] := Point(AX + Round(ASize * 0.92), AY + Round(ASize * 0.32));
  Pt[5] := Point(AX + Round(ASize * 0.92), AY + Round(ASize * 0.82));
  Pt[6] := Point(AX + Round(ASize * 0.08), AY + Round(ASize * 0.82));
  Canvas.Polygon(Pt);
  Canvas.Brush.Style := bsClear;
  Canvas.Pen.Style := psSolid;
end;

procedure TFileListView.DrawFileGlyph(AX, AY, ASize: Integer; AColor: TColor);
var
  X1, Y1, X2, Y2, Fold: Integer;
begin
  Canvas.AntialiasingMode := amOn;
  X1 := AX + Round(ASize * 0.22);
  Y1 := AY + Round(ASize * 0.08);
  X2 := AX + Round(ASize * 0.78);
  Y2 := AY + Round(ASize * 0.92);
  Fold := Round(ASize * 0.26);
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Color := AColor;
  Canvas.Pen.Width := Max(1, Round(1.6 * GuiScale));
  Canvas.Pen.JoinStyle := pjsRound;
  Canvas.Brush.Style := bsClear;
  Canvas.Polyline([Point(X1, Y1), Point(X2 - Fold, Y1), Point(X2, Y1 + Fold),
    Point(X2, Y2), Point(X1, Y2), Point(X1, Y1)]);
  Canvas.Polyline([Point(X2 - Fold, Y1), Point(X2 - Fold, Y1 + Fold), Point(X2, Y1 + Fold)]);
  Canvas.Pen.Width := 1;
end;

procedure TFileListView.DrawScrollbars(const P: TThemePalette; VTrackTop, VTrackH, VThumbTop, VThumbH: Integer);
var
  X1, X2, Y1, Y2, MidX: Integer;
  ThumbR: TRect;
begin
  X1 := ClientWidth - FScrollWidth;
  X2 := ClientWidth;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := P.Surface2;
  Canvas.FillRect(Rect(X1, VTrackTop, X2, VTrackTop + VTrackH));
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Color := P.ScrollThumb;
  Canvas.Brush.Color := P.ScrollTrack;
  Canvas.RoundRect(X1 + Px(3), VTrackTop + Px(3), X2 - Px(3), VTrackTop + VTrackH - Px(3), Px(4), Px(4));
  Canvas.Brush.Color := P.ScrollThumb;
  Canvas.Pen.Style := psClear;
  ThumbR := Rect(X1 + Px(3), VThumbTop + Px(2), X2 - Px(3), VThumbTop + VThumbH - Px(2));
  Canvas.RoundRect(ThumbR.Left, ThumbR.Top, ThumbR.Right, ThumbR.Bottom, Px(4), Px(4));
  // Arrow buttons.
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Color := P.TextMuted;
  Canvas.Pen.Width := 1;
  MidX := X1 + FScrollWidth div 2;
  Canvas.Polygon([Point(MidX - Px(4), VTrackTop + Px(6)), Point(MidX + Px(4), VTrackTop + Px(6)), Point(MidX, VTrackTop + Px(2))]);
  Canvas.Polygon([Point(MidX - Px(4), VTrackTop + VTrackH - Px(6)), Point(MidX + Px(4), VTrackTop + VTrackH - Px(6)), Point(MidX, VTrackTop + VTrackH - Px(2))]);
  Canvas.Brush.Style := bsClear;
end;

procedure TFileListView.DrawHScrollbar(const P: TThemePalette; HTrackW, HThumbLeft, HThumbW: Integer);
var
  Y1, Y2: Integer;
begin
  Y1 := ClientHeight - FHScrollHeight;
  Y2 := ClientHeight;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := P.Surface2;
  Canvas.FillRect(Rect(0, Y1, HTrackW, Y2));
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Color := P.ScrollThumb;
  Canvas.Brush.Color := P.ScrollTrack;
  Canvas.RoundRect(Px(3), Y1 + Px(3), HTrackW - Px(3), Y2 - Px(3), Px(4), Px(4));
  Canvas.Pen.Style := psClear;
  Canvas.Brush.Color := P.ScrollThumb;
  Canvas.RoundRect(HThumbLeft + Px(2), Y1 + Px(3), HThumbLeft + HThumbW - Px(2), Y2 - Px(3), Px(4), Px(4));
  Canvas.Brush.Style := bsClear;
end;

procedure TFileListView.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  I, DividerIndex, RowIndex, AnchorIndex: Integer;
  E: TFileEntry;
  Tick: QWord;
  R: TRect;
  OnCheckbox: Boolean;
begin
  inherited MouseDown(Button, Shift, X, Y);
  if not Enabled then
    Exit;
  SetFocus;
  FPressIndex := -1;
  FPressX := X;
  FPressY := Y;
  FMouseIsDown := True;
  FDragMode := 0;

  // Vertical scrollbar.
  if FVScrollVisible and (X >= ClientWidth - FScrollWidth) and (Y >= FHeaderHeight) and (Y <= FBodyBottom) then
  begin
    if Y < FHeaderHeight + FScrollWidth then
      FScrollY := Max(0, FScrollY - FRowHeight)
    else if Y > FBodyBottom - FScrollWidth then
      FScrollY := Min(FMaxVScroll, FScrollY + FRowHeight)
    else
    begin
      FDragMode := 2;
      FScrollDragStart := Y;
      FScrollDragOffset := FScrollY;
    end;
    Invalidate;
    Exit;
  end;
  // Horizontal scrollbar.
  if FHScrollVisible and (Y >= ClientHeight - FHScrollHeight) then
  begin
    if X < Px(18) then
      FScrollX := Max(0, FScrollX - Px(40))
    else if X > ClientWidth - Px(18) then
      FScrollX := Min(FMaxHScroll, FScrollX + Px(40))
    else
    begin
      FDragMode := 3;
      FScrollDragStart := X;
      FScrollDragOffset := FScrollX;
    end;
    Invalidate;
    Exit;
  end;

  if Y < FHeaderHeight then
  begin
    // Header checkbox.
    if (X >= Px(8)) and (X <= Px(36)) then
    begin
      if AllCheckedState = 1 then
        ClearAllChecks
      else
        CheckAllVisible;
      Exit;
    end;
    // Column divider hit testing.
    DividerIndex := ColumnDividerAt(X, Y);
    if DividerIndex >= 0 then
    begin
      FDragMode := 1;
      FResizeColumn := FColumns[DividerIndex];
      FResizeStartX := X;
      FResizeStartWidth := FColumnWidths[FResizeColumn];
      FLastClickIndex := -1;
      FLongTimer.Enabled := False;
      Cursor := crHSplit;
      MouseCapture := True;
      Exit;
    end;
    for I := 0 to FColumnCount - 1 do
    begin
      if (X >= FColumnLefts[I]) and (X < FColumnRights[I]) then
      begin
        if Assigned(FOnSortRequest) then
          FOnSortRequest(FColumns[I]);
        Exit;
      end;
    end;
    Exit;
  end;

  if (Y < FBodyTop) or (Y > FBodyBottom) then
    Exit;
  RowIndex := (Y - FBodyTop + FScrollY) div FRowHeight;
  if (RowIndex < 0) or (RowIndex >= FItems.Count) then
  begin
    if Button = mbLeft then
      SetSelectedIndexInternal(-1);
    Exit;
  end;
  E := TFileEntry(FItems[RowIndex]);
  FPressIndex := RowIndex;
  OnCheckbox := (X >= Px(8)) and (X <= Px(36));
  Tick := GetTickCount64;
  if Button = mbRight then
  begin
    SetSelectedIndexInternal(RowIndex);
    FSelectionAnchor := RowIndex;
    if Assigned(FOnContextMenu) then
    begin
      R := Rect(X, Y, X + 1, Y + 1);
      R.TopLeft := ClientToScreen(Point(X, Y));
      FOnContextMenu(E, R.Left, R.Top);
    end;
    Exit;
  end;
  if Button <> mbLeft then
    Exit;

  // Shift+click checks every row from the anchor to the clicked row.
  if (ssShift in Shift) and (FSelectionAnchor >= 0) and (FSelectionAnchor < FItems.Count) then
  begin
    AnchorIndex := FSelectionAnchor;
    CheckSelectionRange(FSelectionAnchor, RowIndex);
    SetSelectedIndexInternal(RowIndex);
    FSelectionAnchor := AnchorIndex;
    FLastClickIndex := -1;
    FLongTimer.Enabled := False;
    Invalidate;
    NotifySelection;
    Exit;
  end;

  // Ctrl+click toggles the clicked item's check without activating it.
  if ssCtrl in Shift then
  begin
    E.Checked := not E.Checked;
    SetSelectedIndexInternal(RowIndex);
    FSelectionAnchor := RowIndex;
    FLastClickIndex := -1;
    FLongTimer.Enabled := False;
    Invalidate;
    NotifySelection;
    Exit;
  end;

  if OnCheckbox then
  begin
    E.Checked := not E.Checked;
    SetSelectedIndexInternal(RowIndex);
    FSelectionAnchor := RowIndex;
    Invalidate;
    NotifySelection;
    Exit;
  end;

  // Double-click detection on the same row.
  if (FLastClickIndex = RowIndex) and ((Tick - FLastClickTick) <= 500) then
  begin
    FLastClickIndex := -1;
    FLongTimer.Enabled := False;
    SetSelectedIndexInternal(RowIndex);
    FSelectionAnchor := RowIndex;
    if Assigned(FOnItemActivate) then
      FOnItemActivate(E);
    Exit;
  end;
  FLastClickIndex := RowIndex;
  FLastClickTick := Tick;
  SetSelectedIndexInternal(RowIndex);
  FSelectionAnchor := RowIndex;
  FLongTimer.Enabled := True;
end;

procedure TFileListView.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  NewHot, RowIndex: Integer;
  NewWidth: Integer;
  TotalRowsHeight: Integer;
begin
  inherited MouseMove(Shift, X, Y);
  if FMouseIsDown and ((Abs(X - FPressX) > Px(6)) or (Abs(Y - FPressY) > Px(6))) then
    FLongTimer.Enabled := False;

  if FDragMode = 1 then
  begin
    Cursor := crHSplit;
    if ssLeft in Shift then
    begin
      NewWidth := FResizeStartWidth + (X - FResizeStartX);
      if NewWidth < Px(44) then
        NewWidth := Px(44);
      FManualColumns := True;
      FColumnWidths[FResizeColumn] := NewWidth;
      Invalidate;
    end;
    Exit;
  end;
  if FDragMode = 2 then
  begin
    if ssLeft in Shift then
    begin
      TotalRowsHeight := FItems.Count * FRowHeight;
      if TotalRowsHeight > 0 then
      begin
        FScrollY := EnsureRange(FScrollDragOffset + Round((Y - FScrollDragStart) * FMaxVScroll / Max(1, FBodyBottom - FBodyTop - Px(30))), 0, FMaxVScroll);
        Invalidate;
      end;
    end;
    Exit;
  end;
  if FDragMode = 3 then
  begin
    if ssLeft in Shift then
    begin
      FScrollX := EnsureRange(FScrollDragOffset + Round((X - FScrollDragStart) * FMaxHScroll / Max(1, FContentWidth - Px(40))), 0, FMaxHScroll);
      Invalidate;
    end;
    Exit;
  end;
  if ColumnDividerAt(X, Y) >= 0 then
    Cursor := crHSplit
  else if Cursor <> crDefault then
    Cursor := crDefault;
  NewHot := -1;
  if (Y >= FBodyTop) and (Y <= FBodyBottom) and (X >= 0) and (X <= FContentWidth) then
  begin
    RowIndex := (Y - FBodyTop + FScrollY) div FRowHeight;
    if (RowIndex >= 0) and (RowIndex < FItems.Count) then
      NewHot := RowIndex;
  end;
  if NewHot <> FHotIndex then
  begin
    FHotIndex := NewHot;
    Invalidate;
  end;
end;

procedure TFileListView.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
  FLongTimer.Enabled := False;
  FMouseIsDown := False;
  FDragMode := 0;
  MouseCapture := False;
  Cursor := crDefault;
  if (Button = mbLeft) then
  begin
    FPressIndex := -1;
  end;
end;

procedure TFileListView.MouseLeave;
begin
  inherited MouseLeave;
  if FHotIndex <> -1 then
  begin
    FHotIndex := -1;
    Invalidate;
  end;
  if FDragMode <> 1 then
    Cursor := crDefault;
end;

procedure TFileListView.KeyDown(var Key: Word; Shift: TShiftState);
var
  NewIndex: Integer;
begin
  inherited KeyDown(Key, Shift);
  if not Enabled then
    Exit;
  if (ssCtrl in Shift) and (Key = Ord('A')) then
  begin
    Key := 0;
    SelectAllVisible;
    Exit;
  end;
  if (ssCtrl in Shift) and (Key = Ord('U')) then
  begin
    Key := 0;
    UnselectAllVisible;
    Exit;
  end;
  if (ssCtrl in Shift) and (Key = Ord('T')) then
  begin
    Key := 0;
    if Assigned(FOnTreeRequest) then
      FOnTreeRequest;
    Exit;
  end;
  if (ssAlt in Shift) and (Key = VK_RETURN) then
  begin
    Key := 0;
    if Assigned(FOnPropertiesRequest) then
      FOnPropertiesRequest;
    Exit;
  end;
  case Key of
    VK_UP:
      begin
        Key := 0;
        if FItems.Count > 0 then
        begin
          if FSelectedIndex < 0 then NewIndex := 0 else NewIndex := FSelectedIndex - 1;
          SetSelectedIndexInternal(NewIndex);
          EnsureSelectedVisible;
        end;
      end;
    VK_DOWN:
      begin
        Key := 0;
        if FItems.Count > 0 then
        begin
          if FSelectedIndex < 0 then NewIndex := 0 else NewIndex := FSelectedIndex + 1;
          SetSelectedIndexInternal(NewIndex);
          EnsureSelectedVisible;
        end;
      end;
    VK_PRIOR:
      begin
        Key := 0;
        if FSelectedIndex < 0 then NewIndex := 0 else NewIndex := FSelectedIndex - 10;
        SetSelectedIndexInternal(NewIndex);
        EnsureSelectedVisible;
      end;
    VK_NEXT:
      begin
        Key := 0;
        if FSelectedIndex < 0 then NewIndex := 0 else NewIndex := FSelectedIndex + 10;
        SetSelectedIndexInternal(NewIndex);
        EnsureSelectedVisible;
      end;
    VK_HOME:
      begin
        Key := 0;
        if FItems.Count > 0 then
        begin
          SetSelectedIndexInternal(0);
          EnsureSelectedVisible;
        end;
      end;
    VK_END:
      begin
        Key := 0;
        if FItems.Count > 0 then
        begin
          SetSelectedIndexInternal(FItems.Count - 1);
          EnsureSelectedVisible;
        end;
      end;
    VK_LEFT:
      begin
        Key := 0;
        FScrollX := Max(0, FScrollX - Px(40));
        Invalidate;
      end;
    VK_RIGHT:
      begin
        Key := 0;
        FScrollX := Min(FMaxHScroll, FScrollX + Px(40));
        Invalidate;
      end;
    VK_SPACE:
      begin
        Key := 0;
        if (FSelectedIndex >= 0) and (FSelectedIndex < FItems.Count) then
        begin
          TFileEntry(FItems[FSelectedIndex]).Checked := not TFileEntry(FItems[FSelectedIndex]).Checked;
          Invalidate;
          NotifySelection;
        end;
      end;
    VK_RETURN:
      begin
        Key := 0;
        if (FSelectedIndex >= 0) and (FSelectedIndex < FItems.Count) and Assigned(FOnItemActivate) then
          FOnItemActivate(TFileEntry(FItems[FSelectedIndex]));
      end;
  end;
end;

function TFileListView.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
var
  Steps: Integer;
begin
  if ssShift in Shift then
  begin
    Steps := Px(48);
    if WheelDelta > 0 then
      FScrollX := Max(0, FScrollX - Steps)
    else
      FScrollX := Min(FMaxHScroll, FScrollX + Steps);
  end
  else
  begin
    Steps := FRowHeight * 3;
    if WheelDelta > 0 then
      FScrollY := Max(0, FScrollY - Steps)
    else
      FScrollY := Min(FMaxVScroll, FScrollY + Steps);
  end;
  Invalidate;
  Result := True;
end;

end.
