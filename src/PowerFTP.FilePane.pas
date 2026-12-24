unit PowerFTP.FilePane;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Graphics, Controls, Forms, StdCtrls, LCLType, Math,
  PowerFTP.Theme, PowerFTP.Controls, PowerFTP.FileListView, PowerFTP.Types,
  PowerFTP.FileOps,
  PowerFTP.MenuPopup;

type
  TFilePanePathEvent = procedure(Sender: TObject; const Path: string) of object;
  TFilePaneNotifyEvent = procedure(Sender: TObject) of object;
  TFilePaneEntryEvent = procedure(Sender: TObject; Entry: TFileEntry) of object;

  TFilePane = class(TCard)
  private
    FLocal: Boolean;
    FEntries: TList;
    FVisible: TList;
    FPath: string;
    FFilterText: string;
    FShowHidden: Boolean;
    FConnected: Boolean;
    FSortColumn: TFileColumn;
    FSortAscending: Boolean;
    FFilterGuard: Boolean;
    FBaseEmptyTitle: string;
    FBaseEmptyDetail: string;
    FSectionLabel, FTitleLabel, FCountLabel, FDropHint: TLabel;
    FPill: TStatusPill;
    FPathEdit, FFilterEdit: TThemedEdit;
    FUpBtn, FQuickBtn, FRefreshBtn, FNewBtn, FRenameBtn, FDeleteBtn: TFlatButton;
    FPermissionBtn: TFlatButton;
    FList: TFileListView;
    FMenu: TMenuPopup;
    FMenuMode: Integer;
    FTransferTargets: TStringList;
    FOnNavigateRequest: TFilePanePathEvent;
    FOnUpRequest: TFilePaneNotifyEvent;
    FOnRefreshRequest: TFilePaneNotifyEvent;
    FOnNewFolderRequest: TFilePaneNotifyEvent;
    FOnRenameRequest: TFilePaneNotifyEvent;
    FOnDuplicateRequest: TFilePaneNotifyEvent;
    FOnCopyToRequest: TFilePaneNotifyEvent;
    FOnMoveToRequest: TFilePaneNotifyEvent;
    FOnZipRequest: TFilePaneNotifyEvent;
    FOnDeleteRequest: TFilePaneNotifyEvent;
    FOnPermissionRequest: TFilePaneNotifyEvent;
    FOnActivateEntry: TFilePaneEntryEvent;
    FOnSelectionChanged: TFilePaneNotifyEvent;
    FOnTreeRequest: TFilePaneNotifyEvent;
    FOnPropertiesRequest: TFilePaneNotifyEvent;
    procedure CreateControls;
    procedure MakeLabel(ALabel: TLabel);
    function NewButton(const ACaption: string; AStyle: TFlatButtonStyle; AIcon: TFlatIcon): TFlatButton;
    procedure PathKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FilterChanged(Sender: TObject);
    procedure UpClicked(Sender: TObject);
    procedure QuickClicked(Sender: TObject);
    procedure RefreshClicked(Sender: TObject);
    procedure NewClicked(Sender: TObject);
    procedure RenameClicked(Sender: TObject);
    procedure DuplicateClicked(Sender: TObject);
    procedure CopyToClicked(Sender: TObject);
    procedure MoveToClicked(Sender: TObject);
    procedure ZipClicked(Sender: TObject);
    procedure DeleteClicked(Sender: TObject);
    procedure PermissionClicked(Sender: TObject);
    procedure ListItemActivate(Entry: TFileEntry);
    procedure ListSelectionChanged;
    procedure ListSortRequest(Column: TFileColumn);
    procedure ListContextMenu(Entry: TFileEntry; ScreenX, ScreenY: Integer);
    procedure ListTreeRequest;
    procedure ListPropertiesRequest;
    procedure MenuChosen(Command: Integer);
    procedure ShowPlacesMenu;
    procedure ShowSelectionMenu(Entry: TFileEntry; ScreenX, ScreenY: Integer);
    function CompareEntries(A, B: TFileEntry): Integer;
    function EntryMatches(E: TFileEntry): Boolean;
    function BaseEntryCount: Integer;
    procedure ApplyVisible(KeepSelection: Boolean = True);
    procedure UpdateTransferIndicators;
    procedure UpdateCountLabel;
    procedure UpdateEnabledState;
    procedure SetConnectedInternal(AValue: Boolean);
    procedure ApplyThemeToLabels;
  protected
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent; ALocal: Boolean);
    destructor Destroy; override;
    procedure ApplyTheme;
    procedure SetEntries(const APath: string; AEntries: TList; AConnected: Boolean; AClearFilter: Boolean);
    procedure SetDisconnected;
    procedure SetShowHidden(AValue: Boolean);
    procedure SetColumnOrder(const AOrder: string);
    procedure SetDropHintText(const AValue: string);
    procedure SetEmptyState(const ATitle, ADetail: string);
    procedure RefreshFilter;
    procedure ClearFilter;
    procedure FocusList;
    function GetActionEntries(AOut: TList): Integer;
    function EntryByName(const AName: string): TFileEntry;
    procedure ClearActionSelection;
    function HasActionSelection: Boolean;
    function SelectedEntry: TFileEntry;
    function SingleItemTarget(out Entry: TFileEntry): Boolean;
    procedure GetAllNames(ANames: TStrings);
    procedure SetTransferTargets(const ATargets: TStrings);
    property CurrentPath: string read FPath;
    property LocalMode: Boolean read FLocal;
    property Connected: Boolean read FConnected;
    property ShowHidden: Boolean read FShowHidden;
    property List: TFileListView read FList;
    property OnNavigateRequest: TFilePanePathEvent read FOnNavigateRequest write FOnNavigateRequest;
    property OnUpRequest: TFilePaneNotifyEvent read FOnUpRequest write FOnUpRequest;
    property OnRefreshRequest: TFilePaneNotifyEvent read FOnRefreshRequest write FOnRefreshRequest;
    property OnNewFolderRequest: TFilePaneNotifyEvent read FOnNewFolderRequest write FOnNewFolderRequest;
    property OnRenameRequest: TFilePaneNotifyEvent read FOnRenameRequest write FOnRenameRequest;
    property OnDuplicateRequest: TFilePaneNotifyEvent read FOnDuplicateRequest write FOnDuplicateRequest;
    property OnCopyToRequest: TFilePaneNotifyEvent read FOnCopyToRequest write FOnCopyToRequest;
    property OnMoveToRequest: TFilePaneNotifyEvent read FOnMoveToRequest write FOnMoveToRequest;
    property OnZipRequest: TFilePaneNotifyEvent read FOnZipRequest write FOnZipRequest;
    property OnDeleteRequest: TFilePaneNotifyEvent read FOnDeleteRequest write FOnDeleteRequest;
    property OnPermissionRequest: TFilePaneNotifyEvent read FOnPermissionRequest write FOnPermissionRequest;
    property OnActivateEntry: TFilePaneEntryEvent read FOnActivateEntry write FOnActivateEntry;
    property OnSelectionChanged: TFilePaneNotifyEvent read FOnSelectionChanged write FOnSelectionChanged;
    property OnTreeRequest: TFilePaneNotifyEvent read FOnTreeRequest write FOnTreeRequest;
    property OnPropertiesRequest: TFilePaneNotifyEvent read FOnPropertiesRequest write FOnPropertiesRequest;
  end;

implementation

var
  GSortPane: TFilePane;

function RemotePathEqual(const A, B: string): Boolean;
begin
  Result := RemoteNormalizeFile(A) = RemoteNormalizeFile(B);
end;

function RemotePathSameOrInside(const Child, Parent: string): Boolean;
var
  C, P: string;
begin
  C := RemoteNormalizeFile(Child);
  P := RemoteNormalizeFile(Parent);
  if C = P then
    Exit(True);
  if P = '/' then
    Exit(True);
  Result := (Length(C) > Length(P)) and (Copy(C, 1, Length(P) + 1) = P + '/');
end;

function FilePaneCompare(A, B: Pointer): Integer;
begin
  Result := GSortPane.CompareEntries(TFileEntry(A), TFileEntry(B));
end;

constructor TFilePane.Create(AOwner: TComponent; ALocal: Boolean);
begin
  inherited Create(AOwner);
  FLocal := ALocal;
  FEntries := TList.Create;
  FVisible := TList.Create;
  FPath := '';
  FFilterText := '';
  FShowHidden := False;
  FConnected := not FLocal;
  FSortColumn := fcName;
  FSortAscending := True;
  FFilterGuard := False;
  FBaseEmptyTitle := 'This folder is empty';
  FBaseEmptyDetail := '';
  FMenuMode := 0;
  FTransferTargets := TStringList.Create;
  FTransferTargets.CaseSensitive := False;
  Color := Palette.Surface;
  BorderColor := Palette.Border;
  DrawBorder := True;
  CreateControls;
  FMenu := TMenuPopup.Create(nil);
  FMenu.OnChoose := @MenuChosen;
  ApplyTheme;
  Resize;
end;

destructor TFilePane.Destroy;
var
  I: Integer;
begin
  if FMenu <> nil then
    FMenu.Free;
  FTransferTargets.Free;
  FVisible.Free;
  if FEntries <> nil then
  begin
    for I := 0 to FEntries.Count - 1 do
      TObject(FEntries[I]).Free;
    FEntries.Free;
  end;
  inherited Destroy;
end;

procedure TFilePane.MakeLabel(ALabel: TLabel);
begin
  ALabel.AutoSize := False;
  ALabel.ParentFont := False;
  ALabel.Transparent := False;
  ALabel.ShowHint := False;
end;

function TFilePane.NewButton(const ACaption: string; AStyle: TFlatButtonStyle; AIcon: TFlatIcon): TFlatButton;
begin
  Result := TFlatButton.Create(Self);
  Result.Parent := Self;
  Result.Caption := ACaption;
  Result.ButtonStyle := AStyle;
  Result.Icon := AIcon;
  Result.TabStop := True;
  Result.Height := Px(36);
end;

procedure TFilePane.CreateControls;
begin
  FSectionLabel := TLabel.Create(Self);
  FSectionLabel.Parent := Self;
  MakeLabel(FSectionLabel);
  FSectionLabel.Caption := 'LOCAL';
  if not FLocal then
    FSectionLabel.Caption := 'REMOTE';

  FTitleLabel := TLabel.Create(Self);
  FTitleLabel.Parent := Self;
  MakeLabel(FTitleLabel);
  FTitleLabel.Caption := 'Local files';
  if not FLocal then
    FTitleLabel.Caption := 'Remote files';

  FPill := TStatusPill.Create(Self);
  FPill.Parent := Self;
  FPill.Visible := False;

  FCountLabel := TLabel.Create(Self);
  FCountLabel.Parent := Self;
  MakeLabel(FCountLabel);
  FCountLabel.Alignment := taRightJustify;
  FCountLabel.Caption := '';

  FUpBtn := NewButton('', fbsSecondary, fiArrowUp);
  FUpBtn.Hint := 'Go to the parent folder';
  FUpBtn.ShowHint := True;
  FUpBtn.Width := Px(36);
  FUpBtn.OnClick := @UpClicked;

  FQuickBtn := NewButton('Places', fbsSecondary, fiChevronDown);
  FQuickBtn.IconPosition := fipRight;
  if not FLocal then
  begin
    FQuickBtn.Caption := 'Root';
    FQuickBtn.Icon := fiRoot;
    FQuickBtn.IconPosition := fipLeft;
  end;
  FQuickBtn.OnClick := @QuickClicked;

  FPathEdit := TThemedEdit.Create(Self);
  FPathEdit.Parent := Self;
  FPathEdit.Height := Px(36);
  FPathEdit.Edit.OnKeyDown := @PathKeyDown;

  FRefreshBtn := NewButton('', fbsSecondary, fiRefresh);
  FRefreshBtn.Hint := 'Refresh';
  FRefreshBtn.ShowHint := True;
  FRefreshBtn.Width := Px(36);
  FRefreshBtn.OnClick := @RefreshClicked;

  FFilterEdit := TThemedEdit.Create(Self);
  FFilterEdit.Parent := Self;
  FFilterEdit.Height := Px(34);
  FFilterEdit.Placeholder := 'Filter by name or wildcard';
  FFilterEdit.OnChange := @FilterChanged;

  FNewBtn := NewButton('New folder', fbsGhost, fiFolderPlus);
  FNewBtn.OnClick := @NewClicked;
  FNewBtn.Height := Px(30);

  FRenameBtn := NewButton('Rename', fbsGhost, fiPencil);
  FRenameBtn.OnClick := @RenameClicked;
  FRenameBtn.Height := Px(30);

  FDeleteBtn := NewButton('Delete', fbsGhost, fiTrash);
  FDeleteBtn.OnClick := @DeleteClicked;
  FDeleteBtn.Height := Px(30);

  if not FLocal then
  begin
    FPermissionBtn := NewButton('Permissions', fbsGhost, fiKey);
    FPermissionBtn.OnClick := @PermissionClicked;
    FPermissionBtn.Height := Px(30);
  end;

  FDropHint := TLabel.Create(Self);
  FDropHint.Parent := Self;
  MakeLabel(FDropHint);
  FDropHint.Alignment := taRightJustify;
  FDropHint.Caption := 'Drop files here to copy';
  if not FLocal then
    FDropHint.Caption := 'Drop files here to upload';

  FList := TFileListView.Create(Self);
  FList.Parent := Self;
  FList.ShowRemoteColumns := not FLocal;
  FList.OnItemActivate := @ListItemActivate;
  FList.OnSelectionChanged := @ListSelectionChanged;
  FList.OnSortRequest := @ListSortRequest;
  FList.OnContextMenu := @ListContextMenu;
  FList.OnTreeRequest := @ListTreeRequest;
  FList.OnPropertiesRequest := @ListPropertiesRequest;
  FList.EmptyTitle := 'This folder is empty';
  FList.EmptyDetail := '';
end;

procedure TFilePane.ApplyThemeToLabels;
var
  P: TThemePalette;
  FontSize: Double;
begin
  P := Palette;
  CardColor := P.Surface;
  BorderColor := P.Border;
  Color := P.Surface;
  if FPill <> nil then
    FPill.ApplyTheme;
  if FSectionLabel <> nil then
  begin
    FSectionLabel.Color := P.Surface;
    FSectionLabel.Font.Name := UiFontName;
    FontSize := 8.0;
    if FLocal then
      FSectionLabel.Font.Color := P.Accent
    else
      FSectionLabel.Font.Color := P.Accent;
    FSectionLabel.Font.Size := Round(Max(7.0, FontSize * GuiScale));
    FSectionLabel.Font.Bold := True;
  end;
  if FTitleLabel <> nil then
  begin
    FTitleLabel.Color := P.Surface;
    FTitleLabel.Font.Name := UiFontName;
    FTitleLabel.Font.Size := Round(Max(10.0, 13.0 * GuiScale));
    FTitleLabel.Font.Bold := True;
    FTitleLabel.Font.Color := P.Text;
  end;
  if FCountLabel <> nil then
  begin
    FCountLabel.Color := P.Surface;
    FCountLabel.Font.Name := UiFontName;
    FCountLabel.Font.Size := Round(Max(7.0, 8.5 * GuiScale));
    FCountLabel.Font.Bold := False;
    FCountLabel.Font.Color := P.TextMuted;
  end;
  if FDropHint <> nil then
  begin
    FDropHint.Color := P.Surface;
    FDropHint.Font.Name := UiFontName;
    FDropHint.Font.Size := Round(Max(7.0, 8.0 * GuiScale));
    FDropHint.Font.Bold := False;
    FDropHint.Font.Color := P.TextMuted;
  end;
  if FPathEdit <> nil then
    FPathEdit.ApplyTheme;
  if FFilterEdit <> nil then
    FFilterEdit.ApplyTheme;
  if FUpBtn <> nil then FUpBtn.ApplyTheme;
  if FQuickBtn <> nil then FQuickBtn.ApplyTheme;
  if FRefreshBtn <> nil then FRefreshBtn.ApplyTheme;
  if FNewBtn <> nil then FNewBtn.ApplyTheme;
  if FRenameBtn <> nil then FRenameBtn.ApplyTheme;
  if FDeleteBtn <> nil then FDeleteBtn.ApplyTheme;
  if FPermissionBtn <> nil then FPermissionBtn.ApplyTheme;
  if FList <> nil then FList.ApplyTheme;
end;

procedure TFilePane.ApplyTheme;
begin
  ApplyThemeToLabels;
  Invalidate;
end;

procedure TFilePane.UpdateCountLabel;
var
  Total, Shown: Integer;
  CountText: string;
begin
  if (not FConnected) and (not FLocal) then
  begin
    FCountLabel.Caption := '';
    Exit;
  end;
  Total := BaseEntryCount;
  Shown := FVisible.Count;
  if Trim(FFilterText) <> '' then
    CountText := IntToStr(Shown) + ' / ' + IntToStr(Total)
  else
    CountText := IntToStr(Total);
  if (Total = 1) and (Trim(FFilterText) = '') then
    CountText := CountText + ' item'
  else
    CountText := CountText + ' items';
  FCountLabel.Caption := CountText;
end;

function TFilePane.BaseEntryCount: Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to FEntries.Count - 1 do
    if FShowHidden or not TFileEntry(FEntries[I]).IsHidden then
      Inc(Result);
end;

function TFilePane.EntryMatches(E: TFileEntry): Boolean;
begin
  if (not FShowHidden) and E.IsHidden then
    Exit(False);
  Result := MatchesNameFilter(FFilterText, E.Name);
end;

function TFilePane.CompareEntries(A, B: TFileEntry): Integer;
var
  C: Integer;
begin
  if A.IsDirectory <> B.IsDirectory then
  begin
    if A.IsDirectory then
      Exit(-1)
    else
      Exit(1);
  end;
  C := 0;
  case FSortColumn of
    fcExtension: C := AnsiCompareText(A.FileExtension, B.FileExtension);
    fcPermission: C := AnsiCompareText(A.Permission, B.Permission);
    fcOwner: C := AnsiCompareText(A.Owner, B.Owner);
    fcSize:
      begin
        if A.Size < B.Size then C := -1
        else if A.Size > B.Size then C := 1;
      end;
    fcModified:
      begin
        if A.Modified < B.Modified then C := -1
        else if A.Modified > B.Modified then C := 1;
      end;
  else
    C := AnsiCompareText(A.Name, B.Name);
  end;
  if C = 0 then
    C := AnsiCompareText(A.Name, B.Name);
  if not FSortAscending then
    C := -C;
  Result := C;
end;

procedure TFilePane.ApplyVisible(KeepSelection: Boolean);
var
  I: Integer;
  E, Sel: TFileEntry;
  FilterActive: Boolean;
begin
  Sel := nil;
  if KeepSelection then
    Sel := FList.SelectedEntry;
  FVisible.Clear;
  for I := 0 to FEntries.Count - 1 do
  begin
    E := TFileEntry(FEntries[I]);
    if EntryMatches(E) then
      FVisible.Add(E);
  end;
  if FVisible.Count > 1 then
  begin
    GSortPane := Self;
    FVisible.Sort(@FilePaneCompare);
  end;
  FList.SetSort(FSortColumn, FSortAscending);
  FList.SetItems(FVisible);
  if KeepSelection and (Sel <> nil) then
    FList.SetSelectedEntry(Sel)
  else
    FList.SetSelectedIndexInternal(-1, False);
  UpdateTransferIndicators;
  FilterActive := Trim(FFilterText) <> '';
  if (not FConnected) and (not FLocal) then
  begin
    FList.EmptyTitle := 'Not connected';
    FList.EmptyDetail := 'Choose a site and click Connect to browse the server.';
  end
  else if FilterActive and (FVisible.Count = 0) then
  begin
    FList.EmptyTitle := 'No matching items';
    FList.EmptyDetail := 'Try a different filter.';
  end
  else
  begin
    FList.EmptyTitle := FBaseEmptyTitle;
    FList.EmptyDetail := FBaseEmptyDetail;
  end;
  UpdateCountLabel;
  if Assigned(FOnSelectionChanged) then
    FOnSelectionChanged(Self);
end;

procedure TFilePane.UpdateTransferIndicators;
var
  RowNames: TStringList;
  I, J: Integer;
  Entry: TFileEntry;
  RowPath, ActivePath: string;
  Match: Boolean;
begin
  if FList = nil then
    Exit;
  RowNames := TStringList.Create;
  try
    for I := 0 to FList.Items.Count - 1 do
    begin
      Entry := TFileEntry(FList.Items[I]);
      if FLocal then
        RowPath := IncludeTrailingPathDelimiter(FPath) + Entry.Name
      else
        RowPath := RemoteNormalizeDirectory(FPath) + Entry.Name;
      Match := False;
      for J := 0 to FTransferTargets.Count - 1 do
      begin
        ActivePath := FTransferTargets[J];
        if FLocal then
        begin
          if Entry.IsDirectory then
            Match := LocalSameOrInside(ActivePath, RowPath)
          else
            Match := LocalPathsEqual(ActivePath, RowPath);
        end
        else
        begin
          if Entry.IsDirectory then
            Match := RemotePathSameOrInside(ActivePath, RowPath)
          else
            Match := RemotePathEqual(ActivePath, RowPath);
        end;
        if Match then
          Break;
      end;
      if Match then
        RowNames.Add(Entry.Name);
    end;
    FList.SetTransferActivity(RowNames);
  finally
    RowNames.Free;
  end;
end;

procedure TFilePane.SetTransferTargets(const ATargets: TStrings);
begin
  if ATargets = nil then
    FTransferTargets.Clear
  else
    FTransferTargets.Assign(ATargets);
  UpdateTransferIndicators;
end;

procedure TFilePane.SetEntries(const APath: string; AEntries: TList; AConnected: Boolean; AClearFilter: Boolean);
var
  I: Integer;
  Old: TList;
begin
  Old := FEntries;
  if AEntries <> nil then
    FEntries := AEntries
  else
    FEntries := TList.Create;
  if Old <> nil then
  begin
    for I := 0 to Old.Count - 1 do
      TObject(Old[I]).Free;
    Old.Free;
  end;
  FPath := APath;
  FPathEdit.Text := APath;
  if AClearFilter then
  begin
    FFilterGuard := True;
    try
      FFilterText := '';
      FFilterEdit.Text := '';
    finally
      FFilterGuard := False;
    end;
  end;
  SetConnectedInternal(AConnected);
  if FLocal or AConnected then
  begin
    FBaseEmptyTitle := 'This folder is empty';
    if FLocal then
      FBaseEmptyDetail := 'Use New folder to create something here.'
    else
      FBaseEmptyDetail := 'Upload files or create a folder to get started.';
  end;
  FList.SetEmptyTitle(FBaseEmptyTitle);
  FList.SetEmptyDetail(FBaseEmptyDetail);
  ApplyVisible(False);
end;

procedure TFilePane.SetDisconnected;
var
  Empty: TList;
begin
  Empty := TList.Create;
  FPath := '/';
  FPathEdit.Text := '/';
  SetConnectedInternal(False);
  FBaseEmptyTitle := 'Not connected';
  FBaseEmptyDetail := 'Choose a site and click Connect to browse the server.';
  FList.SetEmptyTitle(FBaseEmptyTitle);
  FList.SetEmptyDetail(FBaseEmptyDetail);
  SetEntries('/', Empty, False, True);
end;

procedure TFilePane.SetConnectedInternal(AValue: Boolean);
begin
  FConnected := AValue;
  if not FLocal then
  begin
    FPill.SetActive(AValue, 'Connected');
    FPill.Visible := AValue;
  end
  else
    FPill.Visible := False;
  UpdateEnabledState;
end;

procedure TFilePane.UpdateEnabledState;
var
  EnabledNow: Boolean;
begin
  EnabledNow := FLocal or FConnected;
  FUpBtn.Enabled := EnabledNow;
  FQuickBtn.Enabled := EnabledNow;
  FRefreshBtn.Enabled := EnabledNow;
  FNewBtn.Enabled := EnabledNow;
  FRenameBtn.Enabled := EnabledNow;
  FDeleteBtn.Enabled := EnabledNow;
  if FPermissionBtn <> nil then
    FPermissionBtn.Enabled := EnabledNow;
  FFilterEdit.Enabled := EnabledNow;
  FPathEdit.Enabled := EnabledNow;
  FList.Enabled := EnabledNow;
end;

procedure TFilePane.SetShowHidden(AValue: Boolean);
begin
  if FShowHidden <> AValue then
  begin
    FShowHidden := AValue;
    if FList <> nil then
      ApplyVisible(True);
  end;
end;

procedure TFilePane.SetColumnOrder(const AOrder: string);
begin
  if FList <> nil then
    FList.SetColumnOrder(AOrder);
end;

procedure TFilePane.SetDropHintText(const AValue: string);
begin
  if FDropHint <> nil then
    FDropHint.Caption := AValue;
end;

procedure TFilePane.SetEmptyState(const ATitle, ADetail: string);
begin
  FBaseEmptyTitle := ATitle;
  FBaseEmptyDetail := ADetail;
  FList.SetEmptyTitle(ATitle);
  FList.SetEmptyDetail(ADetail);
end;

procedure TFilePane.RefreshFilter;
begin
  ApplyVisible(True);
end;

procedure TFilePane.ClearFilter;
begin
  FFilterGuard := True;
  try
    FFilterText := '';
    FFilterEdit.Text := '';
  finally
    FFilterGuard := False;
  end;
  ApplyVisible(True);
end;

procedure TFilePane.FocusList;
begin
  FList.SetFocus;
end;

function TFilePane.GetActionEntries(AOut: TList): Integer;
begin
  if AOut <> nil then
    AOut.Clear;
  FList.GetActionEntries(AOut);
  if AOut <> nil then
    Result := AOut.Count
  else
    Result := 0;
end;

function TFilePane.SingleItemTarget(out Entry: TFileEntry): Boolean;
var
  Entries: TList;
begin
  Entry := nil;
  Entries := TList.Create;
  try
    FList.GetActionEntries(Entries);
    if Entries.Count = 1 then
      Entry := TFileEntry(Entries[0]);
  finally
    Entries.Free;
  end;
  Result := Entry <> nil;
end;

procedure TFilePane.GetAllNames(ANames: TStrings);
var
  I: Integer;
begin
  if ANames = nil then
    Exit;
  ANames.Clear;
  for I := 0 to FEntries.Count - 1 do
    ANames.Add(TFileEntry(FEntries[I]).Name);
end;

function TFilePane.SelectedEntry: TFileEntry;
begin
  Result := FList.SelectedEntry;
end;

function TFilePane.EntryByName(const AName: string): TFileEntry;
var
  I: Integer;
  E: TFileEntry;
begin
  Result := nil;
  for I := 0 to FEntries.Count - 1 do
  begin
    E := TFileEntry(FEntries[I]);
    if SameText(E.Name, AName) then
      Exit(E);
  end;
end;

procedure TFilePane.ClearActionSelection;
begin
  if FList <> nil then
    FList.UnselectAllVisible;
end;

function TFilePane.HasActionSelection: Boolean;
begin
  Result := (FList.CheckedCount > 0) or (FList.SelectedIndex >= 0);
end;

procedure TFilePane.PathKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  S: string;
begin
  if Key <> VK_RETURN then
    Exit;
  Key := 0;
  if (not FConnected) and (not FLocal) then
    Exit;
  S := Trim(FPathEdit.Text);
  if S = '' then
    Exit;
  if Assigned(FOnNavigateRequest) then
    FOnNavigateRequest(Self, S);
end;

procedure TFilePane.FilterChanged(Sender: TObject);
begin
  if FFilterGuard then
    Exit;
  FFilterText := FFilterEdit.Text;
  ApplyVisible(True);
end;

procedure TFilePane.UpClicked(Sender: TObject);
begin
  if Assigned(FOnUpRequest) then
    FOnUpRequest(Self);
end;

procedure TFilePane.QuickClicked(Sender: TObject);
begin
  if not FLocal then
  begin
    if FConnected and Assigned(FOnNavigateRequest) then
      FOnNavigateRequest(Self, '/');
    Exit;
  end;
  ShowPlacesMenu;
end;

procedure TFilePane.RefreshClicked(Sender: TObject);
begin
  if Assigned(FOnRefreshRequest) then
    FOnRefreshRequest(Self);
end;

procedure TFilePane.NewClicked(Sender: TObject);
begin
  if Assigned(FOnNewFolderRequest) then
    FOnNewFolderRequest(Self);
end;

procedure TFilePane.RenameClicked(Sender: TObject);
begin
  if Assigned(FOnRenameRequest) then
    FOnRenameRequest(Self);
end;

procedure TFilePane.DuplicateClicked(Sender: TObject);
begin
  if Assigned(FOnDuplicateRequest) then
    FOnDuplicateRequest(Self);
end;

procedure TFilePane.CopyToClicked(Sender: TObject);
begin
  if Assigned(FOnCopyToRequest) then
    FOnCopyToRequest(Self);
end;

procedure TFilePane.MoveToClicked(Sender: TObject);
begin
  if Assigned(FOnMoveToRequest) then
    FOnMoveToRequest(Self);
end;

procedure TFilePane.ZipClicked(Sender: TObject);
begin
  if Assigned(FOnZipRequest) then
    FOnZipRequest(Self);
end;

procedure TFilePane.DeleteClicked(Sender: TObject);
begin
  if Assigned(FOnDeleteRequest) then
    FOnDeleteRequest(Self);
end;

procedure TFilePane.PermissionClicked(Sender: TObject);
begin
  if Assigned(FOnPermissionRequest) then
    FOnPermissionRequest(Self);
end;

procedure TFilePane.ListItemActivate(Entry: TFileEntry);
begin
  if Assigned(FOnActivateEntry) then
    FOnActivateEntry(Self, Entry);
end;

procedure TFilePane.ListSelectionChanged;
begin
  if Assigned(FOnSelectionChanged) then
    FOnSelectionChanged(Self);
end;

procedure TFilePane.ListSortRequest(Column: TFileColumn);
begin
  if FSortColumn = Column then
    FSortAscending := not FSortAscending
  else
  begin
    FSortColumn := Column;
    FSortAscending := True;
  end;
  ApplyVisible(True);
end;

procedure TFilePane.ListContextMenu(Entry: TFileEntry; ScreenX, ScreenY: Integer);
begin
  ShowSelectionMenu(Entry, ScreenX, ScreenY);
end;

procedure TFilePane.ListTreeRequest;
begin
  if Assigned(FOnTreeRequest) then
    FOnTreeRequest(Self);
end;

procedure TFilePane.ListPropertiesRequest;
begin
  if Assigned(FOnPropertiesRequest) then
    FOnPropertiesRequest(Self);
end;

procedure TFilePane.ShowSelectionMenu(Entry: TFileEntry; ScreenX, ScreenY: Integer);
var
  EnabledNow, CanDuplicate: Boolean;
  DupEntry: TFileEntry;
begin
  FMenuMode := 2;
  FMenu.ClearItems;
  EnabledNow := FLocal or FConnected;
  CanDuplicate := False;
  if EnabledNow and SingleItemTarget(DupEntry) then
    CanDuplicate := not DupEntry.IsDirectory;
  FMenu.AddItem('New folder', 206, '', False, EnabledNow);
  FMenu.AddItem('Rename', 207, '', False, EnabledNow);
  FMenu.AddItem('Duplicate this', 209, '', False, CanDuplicate);
  if FLocal then
  begin
    FMenu.AddItem('Copy to', 210, '', False, HasActionSelection);
    FMenu.AddItem('Move to', 211, '', False, HasActionSelection);
    FMenu.AddItem('Zip this', 212, '', False, HasActionSelection);
  end;
  FMenu.AddItem('Delete', 208, '', False, EnabledNow);
  FMenu.AddSeparator;
  if Trim(FFilterText) <> '' then
    FMenu.AddItem('Select all matching', 201, 'Ctrl+A')
  else
    FMenu.AddItem('Select all', 201, 'Ctrl+A');
  FMenu.AddItem('Unselect', 202, 'Ctrl+U');
  FMenu.AddItem('Reverse selection', 203);
  FMenu.AddSeparator;
  FMenu.AddItem('Tree', 204, 'Ctrl+T');
  FMenu.AddItem('Properties', 205, 'Alt+Enter');
  FMenu.ShowAt(ScreenX, ScreenY);
end;

procedure TFilePane.ShowPlacesMenu;
var
  Home, Root: string;
begin
  FMenuMode := 1;
  FMenu.ClearItems;
  Home := ExcludeTrailingPathDelimiter(GetUserDir);
  FMenu.AddItem('Home', 101);
  if DirectoryExists(IncludeTrailingPathDelimiter(Home) + 'Desktop') then
    FMenu.AddItem('Desktop', 102);
  if DirectoryExists(IncludeTrailingPathDelimiter(Home) + 'Documents') then
    FMenu.AddItem('Documents', 103);
  if DirectoryExists(IncludeTrailingPathDelimiter(Home) + 'Downloads') then
    FMenu.AddItem('Downloads', 104);
  FMenu.AddSeparator;
  Root := Copy(Home, 1, 3);
  if Root = '' then
    Root := PathDelim;
  if (Length(Home) >= 2) and (Home[2] = ':') then
    Root := Copy(Home, 1, 3);
  FMenu.AddItem('File system', 105);
  FMenu.ShowAt(FQuickBtn.ClientToScreen(Point(0, FQuickBtn.Height)).X,
    FQuickBtn.ClientToScreen(Point(0, FQuickBtn.Height)).Y + Px(2));
end;

procedure TFilePane.MenuChosen(Command: Integer);
var
  Home, Root: string;
begin
  if FMenuMode = 2 then
  begin
    case Command of
      201: FList.SelectAllVisible;
      202: FList.UnselectAllVisible;
      203: FList.ReverseSelection;
      204: ListTreeRequest;
      205: ListPropertiesRequest;
      206: NewClicked(nil);
      207: RenameClicked(nil);
      208: DeleteClicked(nil);
      209: DuplicateClicked(nil);
      210: CopyToClicked(nil);
      211: MoveToClicked(nil);
      212: ZipClicked(nil);
    end;
    Exit;
  end;
  if FMenuMode = 1 then
  begin
    Home := ExcludeTrailingPathDelimiter(GetUserDir);
    Root := PathDelim;
    if (Length(Home) >= 2) and (Home[2] = ':') then
      Root := Copy(Home, 1, 3);
    case Command of
      101: if Assigned(FOnNavigateRequest) then FOnNavigateRequest(Self, Home);
      102: if Assigned(FOnNavigateRequest) then FOnNavigateRequest(Self, IncludeTrailingPathDelimiter(Home) + 'Desktop');
      103: if Assigned(FOnNavigateRequest) then FOnNavigateRequest(Self, IncludeTrailingPathDelimiter(Home) + 'Documents');
      104: if Assigned(FOnNavigateRequest) then FOnNavigateRequest(Self, IncludeTrailingPathDelimiter(Home) + 'Downloads');
      105: if Assigned(FOnNavigateRequest) then FOnNavigateRequest(Self, Root);
    end;
  end;
end;

procedure TFilePane.Resize;
var
  Pad, TopY, ToolY, ToolH, FilterY, FilterH, FooterY, FooterH, ListY, ListH: Integer;
  UpW, QuickW, RefreshW, PathW, Gap, FooterRight: Integer;
begin
  inherited Resize;
  if FList = nil then
    Exit;
  Pad := Px(14);
  TopY := Px(10);
  Gap := Px(6);
  UpW := Px(36);
  QuickW := Px(92);
  if not FLocal then
    QuickW := Px(82);
  RefreshW := Px(36);
  // Section caption.
  FSectionLabel.SetBounds(Pad, TopY, ClientWidth - Pad * 2, Px(15));
  FTitleLabel.SetBounds(Pad, TopY + Px(13), Min(ClientWidth - Pad * 2, Px(112)), Px(28));
  if not FLocal then
  begin
    FPill.SetBounds(Pad + Px(120), TopY + Px(18), Px(92), Px(22));
  end;
  FCountLabel.SetBounds(ClientWidth - Pad - Px(160), TopY + Px(18), Px(160), Px(22));
  ToolY := TopY + Px(47);
  ToolH := Px(36);
  FUpBtn.SetBounds(Pad, ToolY, UpW, ToolH);
  FQuickBtn.SetBounds(Pad + UpW + Gap, ToolY, QuickW, ToolH);
  RefreshW := Px(36);
  PathW := ClientWidth - Pad * 2 - UpW - QuickW - RefreshW - Gap * 3;
  if PathW < Px(80) then
    PathW := Px(80);
  FPathEdit.SetBounds(Pad + UpW + QuickW + Gap * 2, ToolY, PathW, ToolH);
  FRefreshBtn.SetBounds(ClientWidth - Pad - RefreshW, ToolY, RefreshW, ToolH);
  FilterY := ToolY + ToolH + Px(8);
  FilterH := Px(34);
  FFilterEdit.SetBounds(Pad, FilterY, ClientWidth - Pad * 2, FilterH);
  FooterY := ClientHeight - Px(10) - Px(30);
  FooterH := Px(30);
  FNewBtn.SetBounds(Pad, FooterY, Px(104), FooterH);
  FRenameBtn.SetBounds(Pad + Px(104) + Px(2), FooterY, Px(88), FooterH);
  FDeleteBtn.SetBounds(Pad + Px(104) + Px(88) + Px(4), FooterY, Px(76), FooterH);
  FooterRight := Pad + Px(104) + Px(2) + Px(88) + Px(2) + Px(76);
  if FPermissionBtn <> nil then
  begin
    FPermissionBtn.SetBounds(FooterRight + Px(2), FooterY, Px(112), FooterH);
    FooterRight := FooterRight + Px(2) + Px(112);
  end;
  if ClientWidth >= FooterRight + Px(8) + Px(180) + Pad then
  begin
    FDropHint.Visible := True;
    FDropHint.SetBounds(ClientWidth - Pad - Px(180), FooterY + Px(6), Px(180), Px(20));
  end
  else
    FDropHint.Visible := False;
  ListY := FilterY + FilterH + Px(8);
  ListH := FooterY - Px(8) - ListY;
  if ListH < Px(60) then
    ListH := Px(60);
  FList.SetBounds(Pad, ListY, ClientWidth - Pad * 2, ListH);
end;

end.
