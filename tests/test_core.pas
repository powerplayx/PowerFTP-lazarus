program test_core;
{$mode objfpc}{$H+}

uses
  Classes, SysUtils, DateUtils,
  PowerFTP.Types, PowerFTP.Listing, PowerFTP.Crypto, PowerFTP.Storage,
  PowerFTP.FileOps;

var
  Failures: Integer = 0;
  WorkDir: string;

procedure Check(ACondition: Boolean; const ALabel: string);
begin
  if not ACondition then
  begin
    Inc(Failures);
    Writeln('FAIL: ', ALabel);
  end;
end;

procedure CheckEqualText(const Expected, Actual: string; const ALabel: string);
begin
  if Expected <> Actual then
  begin
    Inc(Failures);
    Writeln('FAIL: ', ALabel, ' expected [', Expected, '] got [', Actual, ']');
  end;
end;

procedure TestListing;
var
  Text: string;
  Entries: TList;
  E: TFileEntry;
  I: Integer;
  Function Entry(Index: Integer): TFileEntry;
  begin
    Result := TFileEntry(Entries[Index]);
  end;
begin
  Text :=
    'total 24'#13#10 +
    '-rw-r--r--    1 ftp      ftp          1234 Jan 02 12:34 readme.txt'#13#10 +
    'drwxr-xr-x    2 ftp      ftp          4096 Dec 14 17:50 My Folder'#13#10 +
    'lrwxrwxrwx    1 ftp      ftp             7 Jan 01  2024 latest -> releases/2024'#13#10 +
    '-rw-r--r-- 1 1000 1000 4321 Jan 02 2024 file with spaces.txt'#13#10 +
    '01-02-24  03:04PM       <DIR>          Docs'#13#10 +
    '01-02-2024  03:04PM              9876 report.pdf'#13#10 +
    '-rw-r--r--    1 ftp      ftp          2048 Jan 02 12:34 .env'#13#10 +
    'garbage line that should be ignored'#13#10;
  Entries := ParseListing(Text);
  try
    Check(Entries.Count = 7, 'unix listing count');
    if Entries.Count = 7 then
    begin
      E := Entry(0);
      CheckEqualText('readme.txt', E.Name, 'unix file name');
      Check(not E.IsDirectory, 'unix file directory flag');
      Check(E.Size = 1234, 'unix file size');
      Check((HourOf(E.Modified) = 12) and (MinuteOf(E.Modified) = 34), 'unix file time');
      CheckEqualText('-rw-r--r--', E.Permission, 'unix file permissions');
      CheckEqualText('ftp', E.Owner, 'unix file owner');
      E := Entry(1);
      CheckEqualText('My Folder', E.Name, 'folder with spaces');
      Check(E.IsDirectory, 'folder directory flag');
      CheckEqualText('drwxr-xr-x', E.Permission, 'folder permissions');
      E := Entry(2);
      CheckEqualText('latest', E.Name, 'symlink target stripped');
      Check(YearOf(E.Modified) = 2024, 'symlink year');
      E := Entry(3);
      CheckEqualText('file with spaces.txt', E.Name, 'no-group fallback name');
      Check(E.Size = 4321, 'no-group fallback size');
      E := Entry(4);
      CheckEqualText('Docs', E.Name, 'DOS folder name');
      Check(E.IsDirectory, 'DOS folder flag');
      E := Entry(5);
      CheckEqualText('report.pdf', E.Name, 'DOS file name');
      Check(E.Size = 9876, 'DOS file size');
      Check(HourOf(E.Modified) = 15, 'DOS PM time');
      CheckEqualText('', E.Permission, 'DOS has no permission');
      CheckEqualText('', E.Owner, 'DOS has no owner');
      E := Entry(6);
      CheckEqualText('.env', E.Name, 'hidden filename');
      Check(E.IsHidden, 'hidden dotfile flag');
    end;
  finally
    for I := 0 to Entries.Count - 1 do
      TObject(Entries[I]).Free;
    Entries.Free;
  end;

  Text :=
    'type=file;size=1234;modify=20240102123456; readme.txt'#13#10 +
    'type=dir;size=0;modify=20240102123456; My Folder'#13#10 +
    'type=cdir;modify=20240102123456; .'#13#10 +
    'type=pdir;modify=20240102123456; ..'#13#10 +
    'type=file;size=2048;modify=20240102123456; .env'#13#10 +
    'type=OS.unix=slink;size=7;modify=20240102123456; latest'#13#10 +
    'not an mlsd line'#13#10;
  Entries := ParseListing(Text, lfMlsd);
  try
    Check(Entries.Count = 4, 'MLSD count');
    if Entries.Count = 4 then
    begin
      E := Entry(0);
      CheckEqualText('readme.txt', E.Name, 'MLSD file name');
      Check(E.Size = 1234, 'MLSD file size');
      Check(YearOf(E.Modified) = 2024, 'MLSD modified date');
      Check(Entry(1).IsDirectory, 'MLSD directory flag');
      CheckEqualText('My Folder', Entry(1).Name, 'MLSD folder name');
      Check(Entry(2).IsHidden, 'MLSD dotfile hidden flag');
      CheckEqualText('.env', Entry(2).Name, 'MLSD dotfile name');
      Check(not Entry(3).IsDirectory, 'MLSD symlink is not a directory');
      CheckEqualText('latest', Entry(3).Name, 'MLSD symlink name');
    end;
  finally
    for I := 0 to Entries.Count - 1 do
      TObject(Entries[I]).Free;
    Entries.Free;
  end;

  Check(ParseListing('').Count = 0, 'empty listing');
  CheckEqualText('drwxr-xr-x', ParseUnixPermission('0755', True), 'permission 0755');
  CheckEqualText('-rw-r--r--', ParseUnixPermission('0644', False), 'permission 0644');
end;

procedure TestRemoteParentPaths;
begin
  CheckEqualText('/', ParentRemoteDirectory('/'), 'remote parent of root');
  CheckEqualText('/', ParentRemoteDirectory('/Documents/'), 'remote parent of top-level folder');
  CheckEqualText('/Documents/', ParentRemoteDirectory('/Documents/Sub/'), 'remote parent of nested folder');
  CheckEqualText('/Documents/', ParentRemoteDirectory('/Documents/Sub'), 'remote parent without trailing slash');
  CheckEqualText('/', ParentRemoteDirectory('/Documents'), 'remote parent of folder without trailing slash');
end;

procedure TestUnixModes;
var
  Mode: LongInt;
begin
  Check(TryParseUnixMode('755', Mode), 'parse octal mode 755');
  Check(Mode = 493, 'octal mode 755 value');
  Check(TryParseUnixMode('4755', Mode), 'parse octal mode 4755');
  Check(Mode = 2541, 'octal mode 4755 value');
  Check(not TryParseUnixMode('78', Mode), 'reject short octal mode');
  Check(not TryParseUnixMode('789', Mode), 'reject non-octal mode');
  Check(not TryParseUnixMode('', Mode), 'reject empty octal mode');
  CheckEqualText('755', UnixPermissionToModeText('drwxr-xr-x', True), 'symbolic folder mode');
  CheckEqualText('644', UnixPermissionToModeText('-rw-r--r--', False), 'symbolic file mode');
  CheckEqualText('700', UnixPermissionToModeText('drwx------', True), 'symbolic private folder mode');
  CheckEqualText('4755', UnixPermissionToModeText('-rwsr-xr-x', False), 'symbolic setuid mode');
  CheckEqualText('755', UnixPermissionToModeText('', True), 'folder mode fallback');
  CheckEqualText('644', UnixPermissionToModeText('', False), 'file mode fallback');
end;

procedure TestNameFilter;
begin
  Check(MatchesNameFilter('report', 'Report-2026.pdf'), 'plain name filter is a case-insensitive substring');
  Check(not MatchesNameFilter('report', 'other.pdf'), 'plain name filter rejects non-matches');
  Check(MatchesNameFilter('*.txt', 'notes.txt'), 'wildcard extension match');
  Check(MatchesNameFilter('*.txt', 'NOTES.TXT'), 'wildcard extension is case-insensitive');
  Check(not MatchesNameFilter('*.txt', 'notes.txt.bak'), 'wildcard extension requires the end');
  Check(MatchesNameFilter('file?.txt', 'file1.txt'), 'single-character wildcard');
  Check(not MatchesNameFilter('file?.txt', 'file12.txt'), 'single-character wildcard rejects extra characters');
  Check(MatchesNameFilter('a*b', 'ab'), 'star matches zero characters');
  Check(MatchesNameFilter('a*b', 'a-middle-b'), 'star matches many characters');
  Check(not MatchesNameFilter('a*b', 'ac'), 'wildcard rejects non-matches');
  Check(MatchesNameFilter('*.*', 'README'), 'star-dot-star matches extensionless names');
  Check(MatchesNameFilter('*.*', 'folder'), 'star-dot-star matches folders');
  Check(MatchesNameFilter('*.*', 'file.txt'), 'star-dot-star matches files');
  Check(MatchesNameFilter('*', 'anything'), 'star matches everything');
  Check(MatchesNameFilter('', 'anything'), 'empty filter matches everything');
end;

procedure TestReceiverLink;
var
  Invite: TReceiverInvite;
  Link: string;
begin
  Invite := TReceiverInvite.Create;
  try
    Invite.Host := '192.0.2.10';
    Invite.Port := 2121;
    Invite.UseTls := True;
    Invite.Username := 'receiver';
    Invite.Password := 'secret';
    Invite.RemotePath := '/';
    Invite.PassiveMode := True;
    Invite.TrustInvalidCertificate := True;
    Link := ReceiverLinkEncode(Invite);
    CheckEqualText(
      'powerftp://receiver?v=1&host=192.0.2.10&port=2121&tls=1&user=receiver&pass=secret&path=%2F&passive=1&trust=1',
      Link, 'receiver link is complete');
  finally
    Invite.Free;
  end;
end;

procedure TestCrypto;
var
  Cipher: TCredentialCipher;
  Protected: string;
begin
  ForceDirectories(WorkDir + '/crypto');
  Cipher := TCredentialCipher.Create(WorkDir + '/crypto');
  try
    Protected := Cipher.Protect('s3cr3t-test-password');
    Check(Pos('s3cr3t-test-password', Protected) = 0, 'cipher does not store plaintext');
    Check(Cipher.Unprotect(Protected) = 's3cr3t-test-password', 'cipher roundtrip');
    Check(Cipher.Unprotect('pfa1:not-valid') = '', 'cipher rejects malformed input');
  finally
    Cipher.Free;
  end;
end;

procedure TestStorage;
var
  Store: TStorage;
  Sites: TList;
  Loaded: TList;
  Site: TSiteProfile;
  Settings, LoadedSettings: TAppSettings;
  Json: string;
  Imported: TList;
  Skipped: Integer;
  Text: string;
  SkipIdx: Integer;
begin
  ForceDirectories(WorkDir + '/data');
  Store := TStorage.Create(WorkDir + '/data');
  try
    Settings := TAppSettings.Create;
    Settings.Theme := ThemeDark;
    Settings.PaneMode := PaneBoth;
    Settings.ZoomPercent := 125;
    Settings.LastSiteId := 's1';
    Settings.ServePassword := 'serve-only';
    Settings.ColumnOrder := 'size, modified, size, bogus';
    Store.SaveSettings(Settings);
    Settings.Free;
    LoadedSettings := Store.LoadSettings;
    try
      CheckEqualText(ThemeDark, LoadedSettings.Theme, 'settings theme roundtrip');
      Check(LoadedSettings.ZoomPercent = 125, 'settings zoom roundtrip');
      CheckEqualText('s1', LoadedSettings.LastSiteId, 'settings last site roundtrip');
      CheckEqualText('serve-only', LoadedSettings.ServePassword, 'serve password roundtrip');
      CheckEqualText('size,modified,name,extension,permission,owner',
        LoadedSettings.ColumnOrder, 'column order roundtrip and sanitize');
    finally
      LoadedSettings.Free;
    end;

    Sites := TList.Create;
    Site := TSiteProfile.Create;
    Site.Id := 's1';
    Site.Name := 'Storage Site';
    Site.Host := 'ftp.example.test';
    Site.Port := 2121;
    Site.Protocol := ProtocolFTPS;
    Site.Username := 'alice';
    Site.Password := 'secret-alpha';
    Site.RemotePath := '/incoming';
    Sites.Add(Site);
    Site := TSiteProfile.Create;
    Site.Id := 's2';
    Site.Name := 'Second site';
    Site.Host := '127.0.0.1';
    Site.Username := 'bob';
    Site.Password := 'secret-beta';
    Sites.Add(Site);
    Store.SaveSites(Sites);
    CheckEqualText('', Store.LastError, 'save sites has no error');
    Loaded := Store.LoadSites;
    try
      Check(Loaded.Count = 2, 'sites count roundtrip');
      if Loaded.Count = 2 then
      begin
        CheckEqualText('Storage Site', TSiteProfile(Loaded[0]).Name, 'sites name roundtrip');
        CheckEqualText('secret-alpha', TSiteProfile(Loaded[0]).Password, 'password roundtrip');
        CheckEqualText(ProtocolFTPS, TSiteProfile(Loaded[0]).Protocol, 'protocol roundtrip');
      end;
    finally
      for SkipIdx := 0 to Loaded.Count - 1 do
        TObject(Loaded[SkipIdx]).Free;
      Loaded.Free;
    end;
    // The on-disk site file must not contain the plaintext password.
    with TStringList.Create do
    try
      LoadFromFile(Store.SitesFilePath);
      Check(Pos('secret-alpha', Text) = 0, 'site file does not contain plaintext password');
    finally
      Free;
    end;
    Json := Store.ExportSitesJson(Sites, False);
    Check(Pos('secret-alpha', Json) = 0, 'export without passwords omits plaintext');
    Json := Store.ExportSitesJson(Sites, True);
    Check(Pos('secret-alpha', Json) > 0, 'export with passwords includes plaintext');
    Imported := Store.ImportSitesJson(Json, Skipped);
    try
      Check(Imported.Count = 2, 'import helper returns both sites');
      Check(Skipped = 0, 'import helper reports no skipped entries');
    finally
      for SkipIdx := 0 to Imported.Count - 1 do
        TObject(Imported[SkipIdx]).Free;
      Imported.Free;
    end;
    for SkipIdx := 0 to Sites.Count - 1 do
      TObject(Sites[SkipIdx]).Free;
    Sites.Free;
  finally
    Store.Free;
  end;
end;

procedure TestFileOps;
var
  Root: string;
  Entries: TList;
  Errors: TStringList;
  Tree: TLocalPathList;
  Text: string;
  Stream: TStringList;
  EntryIdx: Integer;
begin
  Root := WorkDir + '/files';
  ForceDirectories(Root + '/sub/deep');
  with TStringList.Create do
  try
    Text := 'file-one';
    SaveToFile(Root + '/one.txt');
    Text := 'file-two';
    SaveToFile(Root + '/sub/two.txt');
    Text := 'file-three';
    SaveToFile(Root + '/sub/deep/three.txt');
  finally
    Free;
  end;
  Entries := TList.Create;
  Check(ListLocalDirectory(Root, True, Entries, Text), 'list local directory');
  Check(Entries.Count = 2, 'local listing includes directory and file');
  for EntryIdx := 0 to Entries.Count - 1 do
    TObject(Entries[EntryIdx]).Free;
  Entries.Free;
  Tree := TLocalPathList.Create;
  try
    ScanLocalTree(Root, Tree, Text);
    Check(Tree.Files.Count = 3, 'scan tree finds three files');
    Check(Tree.Dirs.Count >= 2, 'scan tree finds directories');
  finally
    Tree.Free;
  end;
  Errors := TStringList.Create;
  try
    Check(CopyLocalPath(Root, WorkDir + '/copied', Errors), 'copy local tree');
    Check(FileExists(WorkDir + '/copied/sub/deep/three.txt'), 'copied tree contains deep file');
    Stream := TStringList.Create;
    try
      Stream.LoadFromFile(WorkDir + '/copied/sub/deep/three.txt');
      CheckEqualText('file-three', Trim(Stream.Text), 'copied file content');
    finally
      Stream.Free;
    end;
    Check(DeleteLocalPath(WorkDir + '/copied', Errors), 'delete copied tree');
    Check(not DirectoryExists(WorkDir + '/copied'), 'copied tree is gone');
    ForceDirectories(WorkDir + '/move-src/sub');
    Stream := TStringList.Create;
    try
      Stream.Text := 'move-me';
      Stream.SaveToFile(WorkDir + '/move-src/sub/move.txt');
    finally
      Stream.Free;
    end;
    Check(MoveLocalPath(WorkDir + '/move-src', WorkDir + '/move-dst', Errors),
      'move local tree');
    Check(not DirectoryExists(WorkDir + '/move-src'), 'moved source tree is gone');
    Check(FileExists(WorkDir + '/move-dst/sub/move.txt'),
      'moved tree contains deep file');
    Stream := TStringList.Create;
    try
      Stream.LoadFromFile(WorkDir + '/move-dst/sub/move.txt');
      CheckEqualText('move-me', Trim(Stream.Text), 'moved file content');
    finally
      Stream.Free;
    end;
  finally
    Errors.Free;
  end;
end;

procedure TestDuplicateNames;
var
  Existing: TStringList;
begin
  Existing := TStringList.Create;
  try
    Existing.Add('report.pdf');
    CheckEqualText('report - Copy.pdf',
      MakeDuplicateName('report.pdf', False, Existing), 'duplicate free file name');
    Existing.Add('report - Copy.pdf');
    CheckEqualText('report - Copy (2).pdf',
      MakeDuplicateName('report.pdf', False, Existing), 'duplicate numbered file name');
    Existing.Clear;
    Existing.Add('photos');
    CheckEqualText('photos - Copy',
      MakeDuplicateName('photos', True, Existing), 'duplicate folder name');
    Existing.Add('photos - Copy');
    CheckEqualText('photos - Copy (2)',
      MakeDuplicateName('photos', True, Existing), 'duplicate numbered folder name');
    Existing.Clear;
    Existing.Add('.env');
    CheckEqualText('.env - Copy',
      MakeDuplicateName('.env', False, Existing), 'duplicate dotfile name');
    Existing.Clear;
    Existing.Add('archive.tar.gz');
    CheckEqualText('archive.tar - Copy.gz',
      MakeDuplicateName('archive.tar.gz', False, Existing), 'duplicate keeps last extension');
  finally
    Existing.Free;
  end;
end;

procedure TestColumnOrder;
var
  Settings: TAppSettings;
begin
  Settings := TAppSettings.Create;
  try
    CheckEqualText(DefaultColumnOrder, Settings.ColumnOrder, 'default column order');
  finally
    Settings.Free;
  end;
  CheckEqualText('modified,name,extension,permission,owner,size',
    NormalizeColumnOrder('modified,name'), 'column order appends missing columns in default order');
  CheckEqualText(DefaultColumnOrder, NormalizeColumnOrder(''),
    'empty column order falls back to default');
  CheckEqualText('owner,extension,size,permission,modified,name',
    NormalizeColumnOrder('OWNER,extension,size,permission,modified,name'),
    'column order is case-insensitive and keeps all keys');
end;

procedure TestDateTimeText;
begin
  CheckEqualText('2026-01-02 03:04:05',
    ModTimeText(EncodeDate(2026, 1, 2) + EncodeTime(3, 4, 5, 0)),
    'modified datetime uses yyyy-mm-dd hh:nn:ss');
  CheckEqualText('—', ModTimeText(0), 'unknown modified datetime is a dash');
end;

begin
  WorkDir := '/tmp/powerftp-core-tests-' + IntToStr(GetProcessID);
  if DirectoryExists(WorkDir) then
    DeleteLocalPath(WorkDir, nil);
  ForceDirectories(WorkDir);
  try
    TestRemoteParentPaths;
    TestUnixModes;
    TestNameFilter;
    TestListing;
    TestReceiverLink;
    TestCrypto;
    TestStorage;
    TestColumnOrder;
    TestDateTimeText;
    TestFileOps;
    TestDuplicateNames;
    if Failures = 0 then
      Writeln('core tests passed')
    else
    begin
      Writeln(Failures, ' core test(s) failed');
      Halt(1);
    end;
  finally
    DeleteLocalPath(WorkDir, nil);
  end;
end.
