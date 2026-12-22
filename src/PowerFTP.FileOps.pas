unit PowerFTP.FileOps;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, PowerFTP.Types;

type
  TLocalPathList = class(TObject)
  public
    Files: TStringList; // relative paths of files
    Dirs: TStringList;  // relative paths of directories, including empty ones
    constructor Create;
    destructor Destroy; override;
  end;

function ListLocalDirectory(const Path: string; IncludeHidden: Boolean; Entries: TList; out Error: string): Boolean;
function LocalParentDirectory(const Path: string): string;
function LocalSameOrInside(const Child, Parent: string): Boolean;
function LocalPathsEqual(const A, B: string): Boolean;
function LocalDefaultDirectory: string;
function LocalPathForDisplay(const Path: string): string;
procedure ScanLocalTree(const Root: string; Result: TLocalPathList; out Error: string);
function CopyLocalPath(const Source, Target: string; Errors: TStrings): Boolean;
function MoveLocalPath(const Source, Target: string; Errors: TStrings): Boolean;
function DeleteLocalPaths(Paths: TStrings; Errors: TStrings;
  OnDeleted: TPathItemEvent = nil; IsCancelled: TPathCancelEvent = nil): Boolean;
function DeleteLocalPath(const Path: string; Errors: TStrings;
  OnDeleted: TPathItemEvent = nil; IsCancelled: TPathCancelEvent = nil): Boolean;
function EnsureLocalDirectory(const Path: string; out Error: string): Boolean;
function LocalTotalBytes(const Tree: TLocalPathList; const Root: string): Int64;
function IsSymlink(const Path: string): Boolean;

implementation

{$IFDEF UNIX}
uses
  BaseUnix;
{$ENDIF}

constructor TLocalPathList.Create;
begin
  inherited Create;
  Files := TStringList.Create;
  Dirs := TStringList.Create;
end;

destructor TLocalPathList.Destroy;
begin
  Files.Free;
  Dirs.Free;
  inherited Destroy;
end;

function NormalizeLocalForCompare(const Path: string): string;
begin
  Result := ExcludeTrailingPathDelimiter(ExpandFileName(Path));
end;

function LocalPathsEqual(const A, B: string): Boolean;
begin
{$IFDEF WINDOWS}
  Result := SameText(NormalizeLocalForCompare(A), NormalizeLocalForCompare(B));
{$ELSE}
  Result := NormalizeLocalForCompare(A) = NormalizeLocalForCompare(B);
{$ENDIF}
end;

function LocalSameOrInside(const Child, Parent: string): Boolean;
var
  C, P: string;
begin
  C := NormalizeLocalForCompare(Child);
  P := NormalizeLocalForCompare(Parent);
{$IFDEF WINDOWS}
  C := LowerCase(C);
  P := LowerCase(P);
{$ENDIF}
  if C = P then
    Exit(True);
  Result := (Length(C) > Length(P)) and (Copy(C, 1, Length(P)) = P) and
    ((C[Length(P) + 1] = PathDelim) or (C[Length(P) + 1] = '/'));
end;

function IsSymlink(const Path: string): Boolean;
var
  Target: RawByteString;
begin
  try
    Result := FileGetSymLinkTarget(Path, Target);
  except
    Result := False;
  end;
end;

function ListLocalDirectory(const Path: string; IncludeHidden: Boolean; Entries: TList; out Error: string): Boolean;
var
  Search: TSearchRec;
  Base, Full, AttrError: string;
  E: TFileEntry;
  Res: LongInt;
  Attr: LongInt;
  Hidden: Boolean;
begin
  Result := False;
  Error := '';
  Base := ExpandFileName(Path);
  if not DirectoryExists(Base) then
  begin
    Error := 'The local folder does not exist: ' + Base;
    Exit;
  end;
  Base := IncludeTrailingPathDelimiter(Base);
  Res := FindFirst(Base + '*', faAnyFile, Search);
  try
    while Res = 0 do
    begin
      if (Search.Name <> '.') and (Search.Name <> '..') then
      begin
        Full := Base + Search.Name;
        Attr := Search.Attr;
        Hidden := (Search.Name <> '') and (Search.Name[1] = '.');
        if not Hidden then
          Hidden := ((Attr and faHidden) <> 0) or ((Attr and faSysFile) <> 0);
        if IncludeHidden or not Hidden then
        begin
          E := TFileEntry.Create;
          E.Name := Search.Name;
          E.IsDirectory := (Attr and faDirectory) <> 0;
          E.IsHidden := Hidden;
          E.Modified := Search.TimeStamp;
          if E.IsDirectory then
            E.Size := 0
          else
          begin
            E.Size := Search.Size;
            try
              E.Owner := '';
            except
              E.Owner := '';
            end;
          end;
          if Entries <> nil then
            Entries.Add(E)
          else
            E.Free;
        end;
      end;
      Res := FindNext(Search);
    end;
  finally
    FindClose(Search);
  end;
  Result := True;
end;

function LocalParentDirectory(const Path: string): string;
begin
  Result := ExtractFileDir(ExcludeTrailingPathDelimiter(ExpandFileName(Path)));
  if Result = '' then
    Result := Path;
end;

function LocalDefaultDirectory: string;
begin
  Result := GetUserDir;
  if Result = '' then
    Result := GetCurrentDir;
  Result := ExcludeTrailingPathDelimiter(Result);
end;

function LocalPathForDisplay(const Path: string): string;
begin
  Result := ExpandFileName(Path);
  if (Length(Result) > 1) and (Result[Length(Result)] = PathDelim) then
    Result := ExcludeTrailingPathDelimiter(Result);
end;

procedure ScanLocalTree(const Root: string; Result: TLocalPathList; out Error: string);
var
  Base: string;

  procedure Walk(const Dir, Relative: string);
  var
    Search: TSearchRec;
    Res: LongInt;
    Full, Rel: string;
  begin
    Res := FindFirst(IncludeTrailingPathDelimiter(Dir) + '*', faAnyFile, Search);
    try
      while Res = 0 do
      begin
        if (Search.Name <> '.') and (Search.Name <> '..') then
        begin
          Full := IncludeTrailingPathDelimiter(Dir) + Search.Name;
          Rel := Search.Name;
          if Relative <> '' then
            Rel := Relative + '/' + Search.Name;
          if IsSymlink(Full) then
          begin
            // Symbolic links and junctions are not followed during uploads.
          end
          else if (Search.Attr and faDirectory) <> 0 then
          begin
            Result.Dirs.Add(Rel);
            Walk(Full, Rel);
          end
          else
            Result.Files.Add(Rel);
        end;
        Res := FindNext(Search);
      end;
    finally
      FindClose(Search);
    end;
  end;

begin
  Error := '';
  Base := ExpandFileName(Root);
  if not DirectoryExists(Base) then
  begin
    Error := 'The local folder does not exist: ' + Base;
    Exit;
  end;
  Walk(Base, '');
end;

function LocalTotalBytes(const Tree: TLocalPathList; const Root: string): Int64;
var
  I: Integer;
  Info: TFileStream;
begin
  Result := 0;
  if Tree = nil then
    Exit;
  for I := 0 to Tree.Files.Count - 1 do
  begin
    try
      Info := TFileStream.Create(IncludeTrailingPathDelimiter(Root) + Tree.Files[I], fmOpenRead or fmShareDenyNone);
      try
        Inc(Result, Info.Size);
      finally
        Info.Free;
      end;
    except
      // Unreadable files count as zero; the transfer reports the real error later.
    end;
  end;
end;

function EnsureLocalDirectory(const Path: string; out Error: string): Boolean;
begin
  Error := '';
  try
    ForceDirectories(Path);
    Result := DirectoryExists(Path);
    if not Result then
      Error := 'Could not create the local folder: ' + Path;
  except
    on E: Exception do
    begin
      Error := 'Could not create the local folder: ' + E.Message;
      Result := False;
    end;
  end;
end;

function CopyOneFile(const Source, Target: string): Boolean;
var
  Src, Dst: TFileStream;
  Buffer: array[0..131071] of Byte;
  N: Int64;
begin
  Result := False;
  if FileExists(Target) then
  begin
    try
      FileSetAttr(Target, FileGetAttr(Target) and not faReadOnly);
    except
    end;
  end;
  Src := TFileStream.Create(Source, fmOpenRead or fmShareDenyWrite);
  try
    Dst := TFileStream.Create(Target, fmCreate);
    try
      repeat
        N := Src.Read(Buffer, SizeOf(Buffer));
        if N > 0 then
          Dst.WriteBuffer(Buffer, N);
      until N <= 0;
    finally
      Dst.Free;
    end;
    try
      FileSetDate(Target, FileGetDate(Src.Handle));
    except
    end;
  finally
    Src.Free;
  end;
  Result := True;
end;

function CopyLocalPath(const Source, Target: string; Errors: TStrings): Boolean;
var
  Src, Dst: string;
  SrcIsDir, DstExists: Boolean;
  I: Integer;
  Err: string;
  Search: TSearchRec;
  Res: LongInt;
  Child: string;
begin
  Result := False;
  Src := ExpandFileName(Source);
  Dst := ExpandFileName(Target);
  if LocalPathsEqual(Src, Dst) then
  begin
    if Errors <> nil then
      Errors.Add('The source and destination are the same path.');
    Exit;
  end;
  if IsSymlink(Src) then
  begin
    if Errors <> nil then
      Errors.Add('Symbolic links and junctions are not copied: ' + Src);
    Exit;
  end;
  SrcIsDir := DirectoryExists(Src);
  if not SrcIsDir and not FileExists(Src) then
  begin
    if Errors <> nil then
      Errors.Add('The source no longer exists: ' + Src);
    Exit;
  end;
  DstExists := DirectoryExists(Dst) or FileExists(Dst);
  if SrcIsDir then
  begin
    if DstExists and not DirectoryExists(Dst) then
    begin
      if Errors <> nil then
        Errors.Add('A folder cannot be copied onto an existing file: ' + Dst);
      Exit;
    end;
    if LocalSameOrInside(Dst, Src) then
    begin
      if Errors <> nil then
        Errors.Add('A folder cannot be copied into itself: ' + Dst);
      Exit;
    end;
    if not EnsureLocalDirectory(Dst, Err) then
    begin
      if Errors <> nil then
        Errors.Add(Err);
      Exit;
    end;
    Result := True;
    // Copy children recursively.
    Res := FindFirst(IncludeTrailingPathDelimiter(Src) + '*', faAnyFile, Search);
    try
      while Res = 0 do
      begin
        if (Search.Name <> '.') and (Search.Name <> '..') then
        begin
          Child := Search.Name;
          Result := CopyLocalPath(IncludeTrailingPathDelimiter(Src) + Child,
            IncludeTrailingPathDelimiter(Dst) + Child, Errors) and Result;
        end;
        Res := FindNext(Search);
      end;
    finally
      FindClose(Search);
    end;
    Result := Result and DirectoryExists(Dst);
  end
  else
  begin
    if DstExists and DirectoryExists(Dst) then
    begin
      if Errors <> nil then
        Errors.Add('A file cannot be copied over an existing folder: ' + Dst);
      Exit;
    end;
    if not EnsureLocalDirectory(ExtractFileDir(Dst), Err) then
    begin
      if Errors <> nil then
        Errors.Add(Err);
      Exit;
    end;
    try
      Result := CopyOneFile(Src, Dst);
    except
      on E: Exception do
      begin
        if Errors <> nil then
          Errors.Add('Could not copy ' + Src + ': ' + E.Message);
        Result := False;
      end;
    end;
  end;
end;

function MoveLocalPath(const Source, Target: string; Errors: TStrings): Boolean;
begin
  Result := CopyLocalPath(Source, Target, Errors);
  if Result then
    Result := DeleteLocalPath(Source, Errors);
end;

function DeleteSinglePath(const Path: string; Errors: TStrings): Boolean;
var
  Attr: LongInt;
begin
  Result := False;
  try
    if DirectoryExists(Path) and not IsSymlink(Path) then
    begin
      Attr := FileGetAttr(Path);
      if Attr <> -1 then
        try
          FileSetAttr(Path, Attr and not (faReadOnly or faHidden or faSysFile));
        except
        end;
      Result := RemoveDir(Path);
    end
    else
    begin
      Attr := FileGetAttr(Path);
      if Attr <> -1 then
        try
          FileSetAttr(Path, Attr and not (faReadOnly or faHidden or faSysFile));
        except
        end;
      Result := DeleteFile(Path);
      if not Result then
        Result := RemoveDir(Path);
    end;
    if not Result then
    begin
      if Errors <> nil then
        Errors.Add(Path);
    end;
  except
    on E: Exception do
    begin
      if Errors <> nil then
        Errors.Add(Path);
    end;
  end;
end;

function LocalDeleteCancelled(IsCancelled: TPathCancelEvent): Boolean;
begin
  Result := Assigned(IsCancelled) and IsCancelled();
end;

function DeleteLocalPath(const Path: string; Errors: TStrings;
  OnDeleted: TPathItemEvent; IsCancelled: TPathCancelEvent): Boolean;
var
  Search: TSearchRec;
  Res: LongInt;
  Full: string;
  ChildOk: Boolean;
begin
  Result := True;
  if LocalDeleteCancelled(IsCancelled) then
    Exit(False);
  Full := ExpandFileName(Path);
  if IsSymlink(Full) then
  begin
    Result := DeleteSinglePath(Full, Errors);
    if Result and Assigned(OnDeleted) then
      OnDeleted(Full);
    Exit;
  end;
  if DirectoryExists(Full) then
  begin
    Res := FindFirst(IncludeTrailingPathDelimiter(Full) + '*', faAnyFile, Search);
    try
      while Res = 0 do
      begin
        if (Search.Name <> '.') and (Search.Name <> '..') then
        begin
          if LocalDeleteCancelled(IsCancelled) then
          begin
            Result := False;
            Break;
          end;
          ChildOk := DeleteLocalPath(IncludeTrailingPathDelimiter(Full) + Search.Name,
            Errors, OnDeleted, IsCancelled);
          if not ChildOk then
          begin
            Result := False;
            if LocalDeleteCancelled(IsCancelled) then
              Break;
          end;
        end;
        Res := FindNext(Search);
      end;
    finally
      FindClose(Search);
    end;
    if LocalDeleteCancelled(IsCancelled) then
      Exit(False);
    if DeleteSinglePath(Full, Errors) then
    begin
      if Assigned(OnDeleted) then
        OnDeleted(Full);
    end
    else
      Result := False;
  end
  else if FileExists(Full) then
  begin
    Result := DeleteSinglePath(Full, Errors);
    if Result and Assigned(OnDeleted) then
      OnDeleted(Full);
  end
  else
  begin
    if Errors <> nil then
      Errors.Add(Full);
    Result := False;
  end;
end;

function DeleteLocalPaths(Paths: TStrings; Errors: TStrings;
  OnDeleted: TPathItemEvent; IsCancelled: TPathCancelEvent): Boolean;
var
  I: Integer;
begin
  Result := True;
  if Paths = nil then
    Exit;
  for I := 0 to Paths.Count - 1 do
  begin
    if LocalDeleteCancelled(IsCancelled) then
      Exit(False);
    if not DeleteLocalPath(Paths[I], Errors, OnDeleted, IsCancelled) then
      Result := False;
    if LocalDeleteCancelled(IsCancelled) then
      Exit(False);
  end;
end;

end.
