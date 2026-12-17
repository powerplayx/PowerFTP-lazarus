unit PowerFTP.SitesForm;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Graphics, Forms, StdCtrls, PowerFTP.Types;

type
  TSitesForm = class(TForm)
  private
    FSites: TList;
    FStorage: TObject;
    FCurrentId: string;
    FList: TObject;
    FTitleLabel, FSubtitleLabel: TLabel;
    FNewBtn, FEditBtn, FDuplicateBtn, FDeleteBtn, FImportBtn, FExportBtn, FUseBtn: TObject;
    FStoreRef: TObject;
    procedure SetCurrentId(const Value: string);
    function SelectedSite: TSiteProfile;
    function SelectedIndex: Integer;
    procedure Reload(const SelectId: string = '');
    procedure UpdateButtons;
    procedure NotifyChanged;
    procedure DrawSiteRow(Sender: TObject; Index: Integer; ACanvas: TCanvas; const ARow: TRect;
      ASelected, AHovered, AFocused: Boolean);
    procedure ListSelectionChanged(Sender: TObject);
    procedure ListActivate(Sender: TObject; Index: Integer);
    procedure NewClicked(Sender: TObject);
    procedure EditClicked(Sender: TObject);
    procedure DuplicateClicked(Sender: TObject);
    procedure DeleteClicked(Sender: TObject);
    procedure ImportClicked(Sender: TObject);
    procedure ExportClicked(Sender: TObject);
    procedure UseClicked(Sender: TObject);
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent; ASites: TList; AStorage: TObject);
    property CurrentSiteId: string read FCurrentId write SetCurrentId;
  end;

function SitesManagerDialog(AOwner: TComponent; ASites: TList; AStorage: TObject; var ACurrentSiteId: string): Boolean;

implementation

uses
  Types, Controls, LCLType, Dialogs, Math,
  PowerFTP.Theme, PowerFTP.Controls, PowerFTP.RowList, PowerFTP.Dialogs,
  PowerFTP.SiteEditorForm, PowerFTP.Storage;

function SitesManagerDialog(AOwner: TComponent; ASites: TList; AStorage: TObject; var ACurrentSiteId: string): Boolean;
var
  F: TSitesForm;
begin
  F := TSitesForm.Create(AOwner, ASites, AStorage);
  try
    F.CurrentSiteId := ACurrentSiteId;
    Result := F.ShowModal = mrOk;
    if Result then
      ACurrentSiteId := F.CurrentSiteId;
  finally
    F.Free;
  end;
end;

constructor TSitesForm.Create(AOwner: TComponent; ASites: TList; AStorage: TObject);
var
  P: TThemePalette;
  List: TRowList;
  BottomY: Integer;
begin
  inherited CreateNew(AOwner);
  P := Palette;
  FSites := ASites;
  FStorage := AStorage;
  FCurrentId := '';
  BorderStyle := bsDialog;
  BorderIcons := [biSystemMenu];
  Caption := 'Saved sites';
  Color := P.Back;
  Position := poOwnerFormCenter;
  ShowInTaskBar := stNever;
  KeyPreview := True;
  Font.Name := UiFontName;
  Font.Size := Round(10 * GuiScale);
  ClientWidth := Px(900);
  ClientHeight := Px(620);

  FTitleLabel := TLabel.Create(Self);
  FTitleLabel.Parent := Self;
  FTitleLabel.AutoSize := False;
  FTitleLabel.Transparent := False;
  FTitleLabel.Color := P.Back;
  FTitleLabel.Font.Name := UiFontName;
  FTitleLabel.Font.Size := Round(18 * GuiScale);
  FTitleLabel.Font.Bold := True;
  FTitleLabel.Font.Color := P.Text;
  FTitleLabel.Caption := 'Saved sites';
  FTitleLabel.SetBounds(Px(26), Px(20), Px(600), Px(36));

  FSubtitleLabel := TLabel.Create(Self);
  FSubtitleLabel.Parent := Self;
  FSubtitleLabel.AutoSize := False;
  FSubtitleLabel.Transparent := False;
  FSubtitleLabel.Color := P.Back;
  FSubtitleLabel.Font.Name := UiFontName;
  FSubtitleLabel.Font.Size := Round(9.5 * GuiScale);
  FSubtitleLabel.Font.Color := P.TextMuted;
  FSubtitleLabel.Caption := 'Save server details once, then connect with one tap. Passwords are encrypted on this computer.';
  FSubtitleLabel.SetBounds(Px(26), Px(56), Px(840), Px(22));

  List := TRowList.Create(Self);
  List.Parent := Self;
  List.SetBounds(Px(24), Px(96), Px(852), Px(412));
  List.RowHeight := Px(68);
  List.EmptyTitle := 'No saved sites';
  List.EmptyDetail := 'Create a site to connect to an FTP or FTPS server.';
  List.OnDrawRow := @DrawSiteRow;
  List.OnSelectionChanged := @ListSelectionChanged;
  List.OnRowActivate := @ListActivate;
  FList := List;

  BottomY := ClientHeight - Px(22) - Px(42);
  FNewBtn := TFlatButton.Create(Self);
  TFlatButton(FNewBtn).Parent := Self;
  TFlatButton(FNewBtn).Caption := 'New site';
  TFlatButton(FNewBtn).ButtonStyle := fbsPrimary;
  TFlatButton(FNewBtn).Icon := fiAdd;
  TFlatButton(FNewBtn).OnClick := @NewClicked;
  TFlatButton(FNewBtn).SetBounds(Px(24), BottomY, Px(112), Px(42));

  FEditBtn := TFlatButton.Create(Self);
  TFlatButton(FEditBtn).Parent := Self;
  TFlatButton(FEditBtn).Caption := 'Edit';
  TFlatButton(FEditBtn).ButtonStyle := fbsSecondary;
  TFlatButton(FEditBtn).Icon := fiPencil;
  TFlatButton(FEditBtn).OnClick := @EditClicked;
  TFlatButton(FEditBtn).SetBounds(Px(144), BottomY, Px(86), Px(42));

  FDuplicateBtn := TFlatButton.Create(Self);
  TFlatButton(FDuplicateBtn).Parent := Self;
  TFlatButton(FDuplicateBtn).Caption := 'Duplicate';
  TFlatButton(FDuplicateBtn).ButtonStyle := fbsSecondary;
  TFlatButton(FDuplicateBtn).Icon := fiDuplicate;
  TFlatButton(FDuplicateBtn).OnClick := @DuplicateClicked;
  TFlatButton(FDuplicateBtn).SetBounds(Px(238), BottomY, Px(112), Px(42));

  FDeleteBtn := TFlatButton.Create(Self);
  TFlatButton(FDeleteBtn).Parent := Self;
  TFlatButton(FDeleteBtn).Caption := 'Delete';
  TFlatButton(FDeleteBtn).ButtonStyle := fbsSecondary;
  TFlatButton(FDeleteBtn).Icon := fiTrash;
  TFlatButton(FDeleteBtn).OnClick := @DeleteClicked;
  TFlatButton(FDeleteBtn).SetBounds(Px(358), BottomY, Px(94), Px(42));

  FImportBtn := TFlatButton.Create(Self);
  TFlatButton(FImportBtn).Parent := Self;
  TFlatButton(FImportBtn).Caption := 'Import';
  TFlatButton(FImportBtn).ButtonStyle := fbsSecondary;
  TFlatButton(FImportBtn).Icon := fiImport;
  TFlatButton(FImportBtn).OnClick := @ImportClicked;
  TFlatButton(FImportBtn).SetBounds(Px(488), BottomY, Px(100), Px(42));

  FExportBtn := TFlatButton.Create(Self);
  TFlatButton(FExportBtn).Parent := Self;
  TFlatButton(FExportBtn).Caption := 'Export';
  TFlatButton(FExportBtn).ButtonStyle := fbsSecondary;
  TFlatButton(FExportBtn).Icon := fiExport;
  TFlatButton(FExportBtn).OnClick := @ExportClicked;
  TFlatButton(FExportBtn).SetBounds(Px(596), BottomY, Px(100), Px(42));

  FUseBtn := TFlatButton.Create(Self);
  TFlatButton(FUseBtn).Parent := Self;
  TFlatButton(FUseBtn).Caption := 'Use site';
  TFlatButton(FUseBtn).ButtonStyle := fbsPrimary;
  TFlatButton(FUseBtn).Icon := fiCheck;
  TFlatButton(FUseBtn).OnClick := @UseClicked;
  TFlatButton(FUseBtn).SetBounds(Px(778), BottomY, Px(98), Px(42));

  Reload('');
end;

procedure TSitesForm.SetCurrentId(const Value: string);
begin
  FCurrentId := Value;
  if FList <> nil then
    TRowList(FList).Invalidate;
end;

function TSitesForm.SelectedIndex: Integer;
begin
  Result := TRowList(FList).SelectedIndex;
end;

function TSitesForm.SelectedSite: TSiteProfile;
var
  Index: Integer;
begin
  Result := nil;
  Index := SelectedIndex;
  if (FSites <> nil) and (Index >= 0) and (Index < FSites.Count) then
    Result := TSiteProfile(FSites[Index]);
end;

procedure TSitesForm.UpdateButtons;
var
  HasSelection: Boolean;
begin
  HasSelection := SelectedSite <> nil;
  TFlatButton(FEditBtn).Enabled := HasSelection;
  TFlatButton(FDuplicateBtn).Enabled := HasSelection;
  TFlatButton(FDeleteBtn).Enabled := HasSelection;
  TFlatButton(FUseBtn).Enabled := HasSelection;
  if FList <> nil then
    TRowList(FList).RowCount := FSites.Count;
end;

procedure TSitesForm.Reload(const SelectId: string);
var
  I, Sel: Integer;
  Rows: TRowList;
begin
  Rows := TRowList(FList);
  Rows.RowCount := FSites.Count;
  Sel := 0;
  if SelectId <> '' then
  begin
    Sel := -1;
    for I := 0 to FSites.Count - 1 do
      if TSiteProfile(FSites[I]).Id = SelectId then
      begin
        Sel := I;
        Break;
      end;
    if Sel < 0 then
      Sel := 0;
  end;
  if FSites.Count = 0 then
    Rows.SelectedIndex := -1
  else
  begin
    Rows.SelectedIndex := -1;
    Rows.SelectedIndex := Sel;
  end;
  Rows.Invalidate;
  UpdateButtons;
end;

procedure TSitesForm.NotifyChanged;
begin
  if FList <> nil then
    TRowList(FList).Invalidate;
  UpdateButtons;
end;

procedure TSitesForm.DrawSiteRow(Sender: TObject; Index: Integer; ACanvas: TCanvas;
  const ARow: TRect; ASelected, AHovered, AFocused: Boolean);
var
  P: TThemePalette;
  Site: TSiteProfile;
  IconR, BadgeR: TRect;
  TextX, MaxRight, NameRight: Integer;
  Subtitle: string;
  BadgeText: string;
begin
  P := Palette;
  if (Index < 0) or (Index >= FSites.Count) then
    Exit;
  Site := TSiteProfile(FSites[Index]);
  TextX := ARow.Left + Px(74);
  NameRight := ARow.Right - Px(96);
  if Site.Id = FCurrentId then
    NameRight := ARow.Right - Px(112);
  IconR := Rect(ARow.Left + Px(18), ARow.Top + (ARow.Bottom - ARow.Top - Px(34)) div 2,
    ARow.Left + Px(56), ARow.Top + (ARow.Bottom - ARow.Top - Px(34)) div 2 + Px(34));
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := P.AccentSoft;
  ACanvas.Pen.Style := psClear;
  ACanvas.Ellipse(IconR);
  ACanvas.Pen.Style := psSolid;
  DrawIconGlyph(ACanvas, fiSites, Rect(IconR.Left + Px(8), IconR.Top + Px(7), IconR.Right - Px(8), IconR.Bottom - Px(7)), P.Accent, Max(1, Round(1.6 * GuiScale)));
  ACanvas.Brush.Style := bsClear;
  ACanvas.Font.Name := UiFontName;
  ACanvas.Font.Size := Round(Max(9.0, 11.5 * GuiScale));
  ACanvas.Font.Bold := True;
  ACanvas.Font.Color := P.Text;
  ACanvas.TextOut(TextX, ARow.Top + Px(13), FitText(ACanvas, Site.Name, Max(Px(40), NameRight - TextX)));
  ACanvas.Font.Size := Round(Max(7.5, 9.5 * GuiScale));
  ACanvas.Font.Bold := False;
  ACanvas.Font.Color := P.TextMuted;
  Subtitle := Site.ProtocolLabel + '  ·  ' + Site.UserLabel + '@' + Site.Host + ':' + IntToStr(Site.Port) +
    '  ·  ' + Site.RemotePath;
  ACanvas.TextOut(TextX, ARow.Top + Px(38), FitText(ACanvas, Subtitle, Max(Px(40), ARow.Right - Px(20) - TextX)));
  if Site.Id = FCurrentId then
  begin
    BadgeText := 'Current';
    BadgeR := Rect(ARow.Right - Px(90), ARow.Top + (ARow.Bottom - ARow.Top - Px(24)) div 2,
      ARow.Right - Px(18), ARow.Top + (ARow.Bottom - ARow.Top - Px(24)) div 2 + Px(24));
    FillRounded(ACanvas, BadgeR, Px(6), P.AccentSoft, clNone);
    ACanvas.Brush.Style := bsClear;
    ACanvas.Font.Size := Round(Max(7.0, 8.5 * GuiScale));
    ACanvas.Font.Bold := True;
    ACanvas.Font.Color := P.Accent;
    ACanvas.TextOut(BadgeR.Left + (BadgeR.Right - BadgeR.Left - ACanvas.TextWidth(BadgeText)) div 2,
      BadgeR.Top + (BadgeR.Bottom - BadgeR.Top - ACanvas.TextHeight(BadgeText)) div 2, BadgeText);
  end;
end;

procedure TSitesForm.ListSelectionChanged(Sender: TObject);
begin
  UpdateButtons;
end;

procedure TSitesForm.ListActivate(Sender: TObject; Index: Integer);
begin
  if (Index >= 0) and (Index < FSites.Count) then
    UseClicked(Self);
end;

procedure TSitesForm.NewClicked(Sender: TObject);
var
  NewSite: TSiteProfile;
  Names: TStringList;
  I: Integer;
begin
  if not SiteEditorDialog(Self, nil, NewSite) then
    Exit;
  Names := TStringList.Create;
  try
    for I := 0 to FSites.Count - 1 do
      Names.Add(TSiteProfile(FSites[I]).Name);
    NewSite.Name := MakeUniqueName(NewSite.Name, Names);
  finally
    Names.Free;
  end;
  FSites.Add(NewSite);
  try
    TStorage(FStorage).SaveSites(FSites);
  except
    on E: Exception do
    begin
      FSites.Delete(FSites.IndexOf(NewSite));
      NewSite.Free;
      ShowErrorDialog('Could not save sites', E.Message);
      Exit;
    end;
  end;
  FCurrentId := NewSite.Id;
  Reload(NewSite.Id);
end;

procedure TSitesForm.EditClicked(Sender: TObject);
var
  Site, Edited: TSiteProfile;
  Names: TStringList;
  I: Integer;
begin
  Site := SelectedSite;
  if Site = nil then
    Exit;
  if not SiteEditorDialog(Self, Site, Edited) then
    Exit;
  Names := TStringList.Create;
  try
    for I := 0 to FSites.Count - 1 do
      if TSiteProfile(FSites[I]) <> Site then
        Names.Add(TSiteProfile(FSites[I]).Name);
    if (Edited.Name <> Site.Name) and (Names.IndexOf(Edited.Name) >= 0) then
      Edited.Name := MakeUniqueName(Edited.Name, Names);
  finally
    Names.Free;
  end;
  Site.Name := Edited.Name;
  Site.Host := Edited.Host;
  Site.Port := Edited.Port;
  Site.Protocol := Edited.Protocol;
  Site.Username := Edited.Username;
  Site.Password := Edited.Password;
  Site.RemotePath := Edited.RemotePath;
  Site.LocalPath := Edited.LocalPath;
  Site.PassiveMode := Edited.PassiveMode;
  Site.TrustInvalidCertificate := Edited.TrustInvalidCertificate;
  Edited.Free;
  try
    TStorage(FStorage).SaveSites(FSites);
  except
    on E: Exception do
      ShowErrorDialog('Could not save sites', E.Message);
  end;
  Reload(Site.Id);
end;

procedure TSitesForm.DuplicateClicked(Sender: TObject);
var
  Site, CopySite: TSiteProfile;
  Names: TStringList;
  I: Integer;
begin
  Site := SelectedSite;
  if Site = nil then
    Exit;
  CopySite := Site.Clone;
  CopySite.Id := SiteId;
  Names := TStringList.Create;
  try
    for I := 0 to FSites.Count - 1 do
      Names.Add(TSiteProfile(FSites[I]).Name);
    CopySite.Name := MakeUniqueName(Site.Name + ' copy', Names);
  finally
    Names.Free;
  end;
  FSites.Add(CopySite);
  try
    TStorage(FStorage).SaveSites(FSites);
  except
    on E: Exception do
    begin
      FSites.Delete(FSites.IndexOf(CopySite));
      CopySite.Free;
      ShowErrorDialog('Could not save sites', E.Message);
      Exit;
    end;
  end;
  Reload(CopySite.Id);
end;

procedure TSitesForm.DeleteClicked(Sender: TObject);
var
  Site: TSiteProfile;
  Index: Integer;
begin
  Site := SelectedSite;
  if Site = nil then
    Exit;
  if not ConfirmDialog('Delete site', 'Delete "' + Site.Name + '" from the saved sites?', 'Delete', True) then
    Exit;
  Index := FSites.IndexOf(Site);
  FSites.Delete(Index);
  if Site.Id = FCurrentId then
    FCurrentId := '';
  Site.Free;
  try
    TStorage(FStorage).SaveSites(FSites);
  except
    on E: Exception do
      ShowErrorDialog('Could not save sites', E.Message);
  end;
  if FSites.Count = 0 then
    Reload('')
  else
    Reload('');
end;

procedure TSitesForm.ImportClicked(Sender: TObject);
var
  Dlg: TOpenDialog;
  Imported: TList;
  I: Integer;
  Site, NewSite: TSiteProfile;
  Skipped: Integer;
  ImportedCount: Integer;
  Names: TStringList;
  Existing, Err: string;
begin
  Dlg := TOpenDialog.Create(Self);
  try
    Dlg.Title := 'Import PowerFTP sites';
    Dlg.Filter := 'PowerFTP sites (*.json)|*.json|All files (*.*)|*.*';
    Dlg.Options := [ofFileMustExist];
    if not Dlg.Execute then
      Exit;
    Imported := nil;
    try
      Imported := TStorage(FStorage).ImportSitesFile(Dlg.FileName, Skipped);
      if Imported.Count = 0 then
      begin
        Existing := TStorage(FStorage).LastError;
        if Existing = '' then
          Existing := 'No valid sites were found in that file.';
        ShowErrorDialog('Import sites', Existing);
        Exit;
      end;
      Names := TStringList.Create;
      try
        for I := 0 to FSites.Count - 1 do
          Names.Add(TSiteProfile(FSites[I]).Name);
        for I := 0 to Imported.Count - 1 do
        begin
          Site := TSiteProfile(Imported[I]);
          Site.Name := MakeUniqueName(Site.Name, Names);
          Names.Add(Site.Name);
        end;
      finally
        Names.Free;
      end;
      ImportedCount := Imported.Count;
      for I := 0 to Imported.Count - 1 do
        FSites.Add(Imported[I]);
      Imported.Clear;
      TStorage(FStorage).SaveSites(FSites);
      Err := TStorage(FStorage).LastError;
      if Err <> '' then
        ShowErrorDialog('Sites imported, but could not be saved', Err)
      else if Skipped > 0 then
        ShowInfoDialog('Sites imported', IntToStr(ImportedCount) + ' site(s) imported. ' + IntToStr(Skipped) + ' invalid entr(ies) were skipped.')
      else
        ShowInfoDialog('Sites imported', 'The selected sites were imported.');
      Reload('');
    finally
      if Imported <> nil then
      begin
        for I := 0 to Imported.Count - 1 do
          TObject(Imported[I]).Free;
        Imported.Free;
      end;
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TSitesForm.ExportClicked(Sender: TObject);
var
  IncludePasswords: Boolean;
  Dlg: TSaveDialog;
  Json: string;
  FS: TFileStream;
begin
  if not ExportOptionsDialog(IncludePasswords) then
    Exit;
  Dlg := TSaveDialog.Create(Self);
  try
    Dlg.Title := 'Export PowerFTP sites';
    Dlg.Filter := 'PowerFTP sites (*.json)|*.json|All files (*.*)|*.*';
    Dlg.DefaultExt := 'json';
    Dlg.FileName := 'PowerFTP-sites.json';
    if not Dlg.Execute then
      Exit;
    Json := TStorage(FStorage).ExportSitesJson(FSites, IncludePasswords);
    try
      FS := TFileStream.Create(Dlg.FileName, fmCreate);
      try
        if Length(Json) > 0 then
          FS.WriteBuffer(Json[1], Length(Json));
      finally
        FS.Free;
      end;
      ShowInfoDialog('Sites exported', 'The sites were exported to:' + LineEnding + Dlg.FileName);
    except
      on E: Exception do
        ShowErrorDialog('Could not export sites', E.Message);
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TSitesForm.UseClicked(Sender: TObject);
var
  Site: TSiteProfile;
begin
  Site := SelectedSite;
  if Site = nil then
    Exit;
  FCurrentId := Site.Id;
  ModalResult := mrOk;
end;

procedure TSitesForm.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end;
end;

end.
