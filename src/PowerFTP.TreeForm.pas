unit PowerFTP.TreeForm;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Graphics, Forms, StdCtrls, ComCtrls, PowerFTP.Types;

type
  TTreeForm = class(TForm)
  private
    FLocal: Boolean;
    FClient: TObject;
    FPaths: TStringList;
    FInitialPath: string;
    FSelectedPath: string;
    FTree: TTreeView;
    FTitleLabel, FSubtitleLabel, FStatusLabel: TLabel;
    FSelectBtn, FCancelBtn: TObject;
    procedure TreeExpanding(Sender: TObject; Node: TTreeNode; var AllowExpansion: Boolean);
    procedure TreeSelectionChanged(Sender: TObject);
    procedure TreeDblClick(Sender: TObject);
    procedure SelectClicked(Sender: TObject);
    procedure CancelClicked(Sender: TObject);
    function AddPathNode(AParent: TTreeNode; const ACaption, APath: string): TTreeNode;
    function PathOfNode(Node: TTreeNode): string;
    procedure AddDummy(Node: TTreeNode);
    procedure LoadChildren(Node: TTreeNode);
    function RootPathFor(const Path: string): string;
    procedure BuildAndSelect;
    procedure TreeShown(Sender: TObject);
    procedure UpdateStatus;
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent; ALocal: Boolean; AClient: TObject;
      const AInitialPath: string; const ASubtitle: string = '');
    destructor Destroy; override;
    property SelectedPath: string read FSelectedPath;
  end;

function FolderTreeDialog(AOwner: TComponent; ALocal: Boolean; AClient: TObject;
  const AInitialPath: string; out APath: string; const ASubtitle: string = ''): Boolean;

implementation

uses
  Types, Controls, LCLType, Dialogs, Math,
  PowerFTP.Theme, PowerFTP.Controls, PowerFTP.FileOps, PowerFTP.FTPClient;

function FolderTreeDialog(AOwner: TComponent; ALocal: Boolean; AClient: TObject;
  const AInitialPath: string; out APath: string; const ASubtitle: string): Boolean;
var
  F: TTreeForm;
begin
  APath := '';
  F := TTreeForm.Create(AOwner, ALocal, AClient, AInitialPath, ASubtitle);
  try
    Result := F.ShowModal = mrOk;
    if Result then
      APath := F.SelectedPath;
  finally
    F.Free;
  end;
end;

constructor TTreeForm.Create(AOwner: TComponent; ALocal: Boolean; AClient: TObject;
  const AInitialPath: string; const ASubtitle: string);
var
  P: TThemePalette;
begin
  inherited CreateNew(AOwner);
  FLocal := ALocal;
  FClient := AClient;
  FPaths := TStringList.Create;
  FPaths.CaseSensitive := False;
  FInitialPath := AInitialPath;
  FSelectedPath := '';
  P := Palette;
  BorderStyle := bsDialog;
  BorderIcons := [biSystemMenu];
  Caption := 'Choose remote folder';
  if FLocal then
    Caption := 'Choose local folder';
  Color := P.Back;
  Position := poOwnerFormCenter;
  ShowInTaskBar := stNever;
  KeyPreview := True;
  Font.Name := UiFontName;
  Font.Size := Round(10 * GuiScale);
  ClientWidth := Px(660);
  ClientHeight := Px(760);

  FTitleLabel := TLabel.Create(Self);
  FTitleLabel.Parent := Self;
  FTitleLabel.AutoSize := False;
  FTitleLabel.Transparent := False;
  FTitleLabel.Color := P.Back;
  FTitleLabel.Font.Name := UiFontName;
  FTitleLabel.Font.Size := Round(14 * GuiScale);
  FTitleLabel.Font.Bold := True;
  FTitleLabel.Font.Color := P.Text;
  if FLocal then
    FTitleLabel.Caption := 'Local folders'
  else
    FTitleLabel.Caption := 'Remote folders';
  FTitleLabel.SetBounds(Px(26), Px(20), Px(600), Px(30));

  FSubtitleLabel := TLabel.Create(Self);
  FSubtitleLabel.Parent := Self;
  FSubtitleLabel.AutoSize := False;
  FSubtitleLabel.Transparent := False;
  FSubtitleLabel.Color := P.Back;
  FSubtitleLabel.Font.Name := UiFontName;
  FSubtitleLabel.Font.Size := Round(9.5 * GuiScale);
  FSubtitleLabel.Font.Color := P.TextMuted;
  if ASubtitle <> '' then
    FSubtitleLabel.Caption := ASubtitle
  else
    FSubtitleLabel.Caption := 'Expand folders and select one to open in this pane.';
  FSubtitleLabel.SetBounds(Px(26), Px(52), Px(600), Px(22));

  FTree := TTreeView.Create(Self);
  FTree.Parent := Self;
  FTree.SetBounds(Px(28), Px(86), Px(604), Px(548));
  FTree.BorderStyle := bsNone;
  FTree.Color := P.Surface2;
  FTree.Font.Name := UiFontName;
  FTree.Font.Size := Round(10 * GuiScale);
  FTree.Font.Color := P.Text;
  FTree.SelectionColor := P.Selection;
  FTree.ExpandSignColor := P.Accent;
  FTree.Options := [tvoShowRoot, tvoShowButtons, tvoHideSelection, tvoAutoItemHeight];
  FTree.Indent := Px(18);
  FTree.OnExpanding := @TreeExpanding;
  FTree.OnSelectionChanged := @TreeSelectionChanged;
  FTree.OnDblClick := @TreeDblClick;

  FStatusLabel := TLabel.Create(Self);
  FStatusLabel.Parent := Self;
  FStatusLabel.AutoSize := False;
  FStatusLabel.Transparent := False;
  FStatusLabel.Color := P.Back;
  FStatusLabel.Font.Name := UiFontName;
  FStatusLabel.Font.Size := Round(9.5 * GuiScale);
  FStatusLabel.Font.Color := P.TextMuted;
  FStatusLabel.Caption := 'Selected:';
  FStatusLabel.SetBounds(Px(28), Px(648), Px(600), Px(22));

  FCancelBtn := TFlatButton.Create(Self);
  TFlatButton(FCancelBtn).Parent := Self;
  TFlatButton(FCancelBtn).Caption := 'Cancel';
  TFlatButton(FCancelBtn).ButtonStyle := fbsSecondary;
  TFlatButton(FCancelBtn).OnClick := @CancelClicked;
  TFlatButton(FCancelBtn).SetBounds(Px(412), Px(690), Px(100), Px(40));

  FSelectBtn := TFlatButton.Create(Self);
  TFlatButton(FSelectBtn).Parent := Self;
  TFlatButton(FSelectBtn).Caption := 'Select folder';
  TFlatButton(FSelectBtn).ButtonStyle := fbsPrimary;
  TFlatButton(FSelectBtn).Icon := fiCheck;
  TFlatButton(FSelectBtn).OnClick := @SelectClicked;
  TFlatButton(FSelectBtn).SetBounds(Px(524), Px(690), Px(108), Px(40));

  BuildAndSelect;
  OnShow := @TreeShown;
end;

procedure TTreeForm.TreeShown(Sender: TObject);
begin
  if FTree.Selected <> nil then
    FTree.Selected.MakeVisible;
end;

destructor TTreeForm.Destroy;
begin
  FPaths.Free;
  inherited Destroy;
end;

procedure TTreeForm.AddDummy(Node: TTreeNode);
begin
  FTree.Items.AddChild(Node, '');
end;

function TTreeForm.AddPathNode(AParent: TTreeNode; const ACaption, APath: string): TTreeNode;
begin
  if AParent = nil then
    Result := FTree.Items.Add(nil, ACaption)
  else
    Result := FTree.Items.AddChild(AParent, ACaption);
  FPaths.Add(APath);
  Result.Data := Pointer(PtrInt(FPaths.Count));
  AddDummy(Result);
end;

function TTreeForm.PathOfNode(Node: TTreeNode): string;
var
  Idx: PtrInt;
begin
  Result := '';
  if Node = nil then
    Exit;
  Idx := PtrInt(Node.Data) - 1;
  if (Idx >= 0) and (Idx < FPaths.Count) then
    Result := FPaths[Idx];
end;

function TTreeForm.RootPathFor(const Path: string): string;
var
  P: string;
begin
  P := ExpandFileName(Path);
  if (Length(P) >= 2) and (P[2] = ':') then
    Result := IncludeTrailingPathDelimiter(Copy(P, 1, 2))
  else
    Result := PathDelim;
end;

procedure TTreeForm.BuildAndSelect;
var
  Target, Root, Remainder, FolderName: string;
  Parts: TStringList;
  RootNode, Node, Child: TTreeNode;
  I, J: Integer;
  Found: Boolean;
  TargetNorm, NodeName: string;
begin
  if FLocal then
    Target := ExpandFileName(FInitialPath)
  else
    Target := RemoteNormalizeDirectory(FInitialPath);
  if FLocal then
  begin
    if not DirectoryExists(Target) then
      Target := LocalDefaultDirectory;
    Root := ExcludeTrailingPathDelimiter(RootPathFor(Target));
    if Root = '' then
      Root := PathDelim;
    if Length(Root) = 2 then
      Root := Root + PathDelim;
  end
  else
    Root := '/';
  TargetNorm := Target;
  if FLocal and (Length(TargetNorm) > Length(Root)) then
  begin
    if Root = PathDelim then
      Remainder := Copy(TargetNorm, 2, MaxInt)
    else
      Remainder := Copy(TargetNorm, Length(Root) + 1, MaxInt);
  end
  else if FLocal then
    Remainder := ''
  else
    Remainder := Copy(RemoteNormalizeFile(TargetNorm), 2, MaxInt);

  Node := AddPathNode(nil, Root, Root);
  RootNode := Node;
  if FLocal and (Root = PathDelim) then
    Node.Text := '/';
  if FLocal and (Length(Root) = 3) and (Root[2] = ':') then
    Node.Text := Root;
  Node.Expand(False);

  Parts := TStringList.Create;
  try
    Parts.StrictDelimiter := True;
    if FLocal then
      Parts.Delimiter := PathDelim
    else
      Parts.Delimiter := '/';
    Parts.DelimitedText := Remainder;
    Node := RootNode;
    for I := 0 to Parts.Count - 1 do
    begin
      FolderName := Parts[I];
      if (FolderName = '') or (FolderName = '.') then
        Continue;
      if (Node.Count = 1) and (Node[0].Data = nil) then
      begin
        Node[0].Delete;
        LoadChildren(Node);
      end;
      Found := False;
      Child := nil;
      for J := 0 to Node.Count - 1 do
      begin
        NodeName := Node[J].Text;
        if (FLocal and SameText(FolderName, NodeName)) or
          ((not FLocal) and (FolderName = NodeName)) then
        begin
          Child := Node[J];
          Found := True;
          Break;
        end;
      end;
      if not Found then
        Break;
      Node.Expand(False);
      Node := Child;
    end;
    FTree.Selected := Node;
    if Node <> nil then
      Node.MakeVisible;
    UpdateStatus;
  finally
    Parts.Free;
  end;
end;

procedure TTreeForm.TreeExpanding(Sender: TObject; Node: TTreeNode; var AllowExpansion: Boolean);
begin
  AllowExpansion := True;
  if (Node.Count = 1) and (Node[0].Data = nil) then
  begin
    Node[0].Delete;
    LoadChildren(Node);
  end;
end;

procedure TTreeForm.LoadChildren(Node: TTreeNode);
var
  Path, Err, FolderName, ChildPath: string;
  Entries: TList;
  I, J: Integer;
  E: TFileEntry;
  Names: TStringList;
  Child: TTreeNode;
begin
  Path := PathOfNode(Node);
  Names := TStringList.Create;
  Entries := TList.Create;
  try
    if FLocal then
    begin
      if not ListLocalDirectory(Path, True, Entries, Err) then
      begin
        FStatusLabel.Caption := Err;
        Exit;
      end;
    end
    else
    begin
      if (FClient = nil) or not TFTPClient(FClient).Connected then
      begin
        FStatusLabel.Caption := 'Not connected.';
        Exit;
      end;
      if not TFTPClient(FClient).ListDirectory(Path, Entries, Err) then
      begin
        FStatusLabel.Caption := Err;
        Exit;
      end;
    end;
    for I := 0 to Entries.Count - 1 do
    begin
      E := TFileEntry(Entries[I]);
      if E.IsDirectory then
      begin
        FolderName := E.Name;
        if FLocal then
          ChildPath := IncludeTrailingPathDelimiter(Path) + FolderName
        else
          ChildPath := RemoteNormalizeDirectory(Path) + FolderName;
        Names.AddObject(ChildPath, TObject(1));
      end;
    end;
    Names.Sort;
    for I := 0 to Names.Count - 1 do
    begin
      ChildPath := Names[I];
      FolderName := ExtractFileName(ExcludeTrailingPathDelimiter(ChildPath));
      Child := AddPathNode(Node, FolderName, ChildPath);
    end;
  finally
    for J := 0 to Entries.Count - 1 do
      TObject(Entries[J]).Free;
    Entries.Free;
    Names.Free;
  end;
end;

procedure TTreeForm.TreeSelectionChanged(Sender: TObject);
begin
  UpdateStatus;
end;

procedure TTreeForm.UpdateStatus;
var
  Path: string;
begin
  Path := PathOfNode(FTree.Selected);
  if Path = '' then
    FStatusLabel.Caption := 'Selected:'
  else
    FStatusLabel.Caption := FitText(FStatusLabel.Canvas, 'Selected: ' + Path, FStatusLabel.Width);
  FSelectedPath := Path;
  if FSelectBtn <> nil then
    TFlatButton(FSelectBtn).Enabled := Path <> '';
end;

procedure TTreeForm.TreeDblClick(Sender: TObject);
begin
  if FTree.Selected <> nil then
    SelectClicked(Self);
end;

procedure TTreeForm.SelectClicked(Sender: TObject);
var
  Path: string;
begin
  Path := PathOfNode(FTree.Selected);
  if Path = '' then
    Exit;
  if FLocal then
  begin
    if not DirectoryExists(Path) then
      Exit;
    FSelectedPath := ExcludeTrailingPathDelimiter(ExpandFileName(Path));
  end
  else
    FSelectedPath := RemoteNormalizeDirectory(Path);
  ModalResult := mrOk;
end;

procedure TTreeForm.CancelClicked(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TTreeForm.KeyDown(var Key: Word; Shift: TShiftState);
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
    SelectClicked(Self);
  end;
end;

end.
