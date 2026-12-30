program test_updates;
{$mode objfpc}{$H+}

uses
  Classes, SysUtils, PowerFTP.Updates, PowerFTP.Hash;

var
  Failures: Integer = 0;

procedure Check(ACondition: Boolean; const ALabel: string);
begin
  if not ACondition then
  begin
    Inc(Failures);
    Writeln('FAIL: ', ALabel);
  end;
end;

procedure TestVersionComparison;
begin
  Check(CompareVersions('1.31', '1.32') < 0, '1.31 is older than 1.32');
  Check(CompareVersions('v1.32', '1.31') > 0, 'leading v is ignored');
  Check(CompareVersions('1.9', '1.10') < 0, 'numeric version parts are compared');
  Check(CompareVersions('1.32', '1.32.0') = 0, 'missing trailing parts are zero');
  Check(CompareVersions('1.32.1', '1.32') > 0, 'extra trailing part is newer');
  Check(NormalizeVersion('V1.32-beta') = '1.32', 'prerelease suffix is excluded');
end;

procedure TestSHA256;
var
  FileName, Hash: string;
  Stream: TFileStream;
  Value: string;
begin
  Check(SHA256String('') =
    'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
    'SHA-256 empty string');
  Check(SHA256String('abc') =
    'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    'SHA-256 abc');
  Value := 'abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq';
  Check(SHA256String(Value) =
    '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1',
    'SHA-256 two-block message');

  FileName := GetTempDir + 'powerftp-sha256-test.bin';
  Stream := TFileStream.Create(FileName, fmCreate);
  try
    Stream.WriteBuffer(Value[1], Length(Value));
  finally
    Stream.Free;
  end;
  try
    Check(SHA256FileHex(FileName, Hash), 'SHA-256 file can be hashed');
    Check(Hash =
      '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1',
      'SHA-256 file matches string');
  finally
    DeleteFile(FileName);
  end;
end;

procedure TestReleaseParsing;
const
  JsonWithInstaller =
    '{"tag_name":"v1.32","name":"PowerFTP 1.32","body":"Release notes",' +
    '"html_url":"https://github.com/powerplayx/PowerFTP-lazarus/releases/tag/v1.32",' +
    '"draft":false,"prerelease":false,"assets":[' +
    '{"name":"PowerFTP.exe","size":99,"browser_download_url":"https://github.com/powerplayx/PowerFTP-lazarus/releases/download/v1.32/PowerFTP.exe"},' +
    '{"name":"PowerFTP-1.32-win64.msi","size":12345,' +
    '"browser_download_url":"https://github.com/powerplayx/PowerFTP-lazarus/releases/download/v1.32/PowerFTP-1.32-win64.msi",' +
    '"digest":"sha256:ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"}]}';
  JsonWithoutInstaller =
    '{"tag_name":"v1.32","name":"PowerFTP 1.32","body":"Notes","assets":[]}';
var
  Release: TReleaseInfo;
  Error: string;
begin
  Release := nil;
  Check(ParseLatestRelease(JsonWithInstaller, Release, Error),
    'release JSON with installer parses');
  if Release <> nil then
  begin
    Check(Release.TagName = 'v1.32', 'tag name parsed');
    Check(Release.Version = '1.32', 'version parsed');
    Check(Release.AssetName = 'PowerFTP-1.32-win64.msi', 'MSI asset selected');
    Check(Release.AssetSize = 12345, 'asset size parsed');
    Check(Release.AssetSha256 =
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      'asset digest parsed');
    Check(IsAllowedReleaseAssetUrl(Release.AssetUrl), 'asset URL is trusted');
    Release.Free;
  end;

  Release := nil;
  Check(ParseLatestRelease(JsonWithoutInstaller, Release, Error),
    'release JSON without installer parses');
  if Release <> nil then
  begin
    Check(Release.AssetUrl = '', 'missing installer leaves no download URL');
    Release.Free;
  end;

  Release := nil;
  Check(not ParseLatestRelease('not json', Release, Error),
    'invalid release JSON is rejected');
  Check(Release = nil, 'invalid JSON does not return a release');
  Check(not ParseLatestRelease('{"name":"No tag"}', Release, Error),
    'release without tag is rejected');
  Check(not ParseLatestRelease(
    '{"tag_name":"v1.32","prerelease":true}', Release, Error),
    'prerelease is rejected');

  Check(not IsAllowedReleaseAssetUrl(
    'https://example.com/powerplayx/PowerFTP-lazarus/releases/download/v1.32/a.msi'),
    'foreign installer URL is rejected');
  Check(IsAllowedReleaseAssetUrl(
    'https://github.com/powerplayx/PowerFTP-lazarus/releases/download/v1.32/a.msi'),
    'GitHub installer URL is accepted');
end;

begin
  TestVersionComparison;
  TestSHA256;
  TestReleaseParsing;
  if Failures = 0 then
    Writeln('All update tests passed.')
  else
  begin
    Writeln(Failures, ' update test(s) failed.');
    Halt(1);
  end;
end.
