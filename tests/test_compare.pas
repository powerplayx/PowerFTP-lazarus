program test_compare;
{$mode objfpc}{$H+}

uses
  cthreads, Classes, SysUtils,
  PowerFTP.Types, PowerFTP.Compare, PowerFTP.Server, PowerFTP.FileOps;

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

procedure WriteFile(const Path, Value: string);
var
  F: TFileStream;
begin
  ForceDirectories(ExtractFileDir(Path));
  F := TFileStream.Create(Path, fmCreate);
  try
    if Value <> '' then
      F.WriteBuffer(Value[1], Length(Value));
  finally
    F.Free;
  end;
end;

function FindEntry(AResult: TCompareResult; const APath: string): TCompareEntry;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to AResult.Entries.Count - 1 do
    if TCompareEntry(AResult.Entries[I]).RelativePath = APath then
      Exit(TCompareEntry(AResult.Entries[I]));
end;

function FindPlanItem(APlan: TComparePlan; AKind: TComparePlanKind;
  const ARelative: string): TComparePlanItem;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to APlan.Items.Count - 1 do
    if (TComparePlanItem(APlan.Items[I]).Kind = AKind) and
      (TComparePlanItem(APlan.Items[I]).RelativePath = ARelative) then
      Exit(TComparePlanItem(APlan.Items[I]));
end;

procedure TestCompare;
const
  Port = 22100;
var
  Server: TFTPServer;
  Site: TSiteProfile;
  Err, LocalRoot, RemoteRoot: string;
  Scanner: TCompareScanner;
  ResultData: TCompareResult;
  Plan: TComparePlan;
  E: TCompareEntry;
begin
  LocalRoot := WorkDir + '/local';
  RemoteRoot := WorkDir + '/remote';
  ForceDirectories(LocalRoot);
  ForceDirectories(RemoteRoot);
  WriteFile(LocalRoot + '/same.txt', 'same');
  WriteFile(RemoteRoot + '/same.txt', 'same');
  WriteFile(LocalRoot + '/local-only.txt', 'only local');
  WriteFile(RemoteRoot + '/remote-only.txt', 'only remote');
  WriteFile(LocalRoot + '/local-newer.txt', 'local content is longer');
  WriteFile(RemoteRoot + '/local-newer.txt', 'old');
  WriteFile(LocalRoot + '/remote-newer.txt', 'old');
  WriteFile(RemoteRoot + '/remote-newer.txt', 'remote content is longer');
  WriteFile(LocalRoot + '/sub/nested-local.txt', 'nested local');
  ForceDirectories(LocalRoot + '/local-empty-dir');
  ForceDirectories(RemoteRoot + '/remote-only-dir');
  WriteFile(RemoteRoot + '/remote-only-dir/child.txt', 'remote child');
  ForceDirectories(LocalRoot + '/conflict');
  WriteFile(RemoteRoot + '/conflict', 'remote file');
  WriteFile(LocalRoot + '/ignored.pftmp', 'download temp');
  WriteFile(RemoteRoot + '/.ignored.powerftp-1234-00000001.part', 'upload part');

  Server := TFTPServer.Create;
  try
    Check(Server.Start(RemoteRoot, 'compare-user', 'compare-pass', Port, False, Err),
      'start compare server: ' + Err);
    if not Server.Running then
      Exit;
    Site := TSiteProfile.Create;
    try
      Site.Name := 'Compare test';
      Site.Host := '127.0.0.1';
      Site.Port := Port;
      Site.Username := 'compare-user';
      Site.Password := 'compare-pass';
      Scanner := TCompareScanner.Create(LocalRoot, '/', Site);
      try
        Check(Scanner.Scan(ResultData, Err), 'compare scan: ' + Err);
        if ResultData = nil then
          Exit;
        try
          Check(Scanner.GetProgress > 0, 'scan reports progress');
          Check(ResultData.SameCount = 1, 'identical file counted');
          Check(FindEntry(ResultData, 'same.txt') = nil, 'identical file has no difference row');
          Check(FindEntry(ResultData, 'ignored.pftmp') = nil, 'download temp is ignored');
          Check(FindEntry(ResultData, '.ignored.powerftp-1234-00000001.part') = nil,
            'upload part temp is ignored');
          E := FindEntry(ResultData, 'local-only.txt');
          Check((E <> nil) and (E.Status = cmpLocalOnly), 'local-only file status');
          E := FindEntry(ResultData, 'remote-only.txt');
          Check((E <> nil) and (E.Status = cmpRemoteOnly), 'remote-only file status');
          E := FindEntry(ResultData, 'local-newer.txt');
          Check((E <> nil) and (E.Status = cmpLocalNewer), 'larger local file is local newer');
          E := FindEntry(ResultData, 'remote-newer.txt');
          Check((E <> nil) and (E.Status = cmpRemoteNewer), 'larger remote file is remote newer');
          E := FindEntry(ResultData, 'sub/nested-local.txt');
          Check((E <> nil) and (E.Status = cmpLocalOnly), 'nested local file status');
          E := FindEntry(ResultData, 'local-empty-dir');
          Check((E <> nil) and (E.Status = cmpLocalOnly) and E.LocalIsDirectory,
            'local-only empty directory status');
          E := FindEntry(ResultData, 'remote-only-dir/child.txt');
          Check((E <> nil) and (E.Status = cmpRemoteOnly), 'nested remote file status');
          E := FindEntry(ResultData, 'conflict');
          Check((E <> nil) and (E.Status = cmpTypeMismatch), 'file/folder type conflict detected');

          Plan := BuildComparePlan(ResultData, csdUpload, False);
          try
            Check(Plan.CountKind(cplUploadFile) = 4, 'upload plan file count');
            Check(Plan.CountKind(cplCreateRemoteDir) = 2, 'upload plan remote directory count');
            Check(Plan.CountKind(cplDeleteRemote) = 0, 'upload plan keeps extras by default');
            Check(Plan.ConflictCount = 1, 'upload plan skips type conflict');
            Check(FindPlanItem(Plan, cplUploadFile, 'local-newer.txt') <> nil,
              'upload plan includes local newer file');
            Check(FindPlanItem(Plan, cplUploadFile, 'remote-newer.txt') <> nil,
              'local-to-remote sync uploads remote newer file for local wins');
            E := nil;
          finally
            Plan.Free;
          end;

          Plan := BuildComparePlan(ResultData, csdUpload, True);
          try
            Check(Plan.CountKind(cplDeleteRemote) = 2,
              'upload mirror deletes top-level remote extras only');
            Check(FindPlanItem(Plan, cplDeleteRemote, 'remote-only-dir') <> nil,
              'upload mirror deletes remote-only directory');
            Check(FindPlanItem(Plan, cplDeleteRemote, 'remote-only-dir/child.txt') = nil,
              'upload mirror prunes descendant of deleted directory');
          finally
            Plan.Free;
          end;

          Plan := BuildComparePlan(ResultData, csdDownload, False);
          try
            Check(Plan.CountKind(cplDownloadFile) = 4, 'download plan file count');
            Check(Plan.CountKind(cplCreateLocalDir) = 1, 'download plan local directory count');
            Check(Plan.CountKind(cplDeleteLocal) = 0, 'download plan keeps extras by default');
            Check(Plan.ConflictCount = 1, 'download plan skips type conflict');
            Check(FindPlanItem(Plan, cplDownloadFile, 'remote-only.txt') <> nil,
              'download plan includes remote-only file');
            Check(FindPlanItem(Plan, cplDownloadFile, 'local-newer.txt') <> nil,
              'remote-to-local sync downloads local newer file for remote wins');
            E := nil;
          finally
            Plan.Free;
          end;

          Plan := BuildComparePlan(ResultData, csdDownload, True);
          try
            Check(Plan.CountKind(cplDeleteLocal) = 3,
              'download mirror deletes top-level local extras only');
            Check(FindPlanItem(Plan, cplDeleteLocal, 'sub') <> nil,
              'download mirror deletes local-only directory');
            Check(FindPlanItem(Plan, cplDeleteLocal, 'sub/nested-local.txt') = nil,
              'download mirror prunes descendant of deleted directory');
            Check(FindPlanItem(Plan, cplDeleteLocal, 'local-only.txt') <> nil,
              'download mirror deletes local-only file');
          finally
            Plan.Free;
          end;
        finally
          ResultData.Free;
        end;
      finally
        Scanner.Free;
      end;
    finally
      Site.Free;
    end;
    Server.Stop;
  finally
    Server.Free;
  end;
end;

begin
  WorkDir := '/tmp/powerftp-compare-tests-' + IntToStr(GetProcessID);
  if DirectoryExists(WorkDir) then
    DeleteLocalPath(WorkDir, nil);
  ForceDirectories(WorkDir);
  try
    TestCompare;
    if Failures = 0 then
      Writeln('compare tests passed')
    else
    begin
      Writeln(Failures, ' compare test(s) failed');
      Halt(1);
    end;
  finally
    DeleteLocalPath(WorkDir, nil);
  end;
end.
