unit PowerFTP.Updates;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

const
  PowerFTPGitHubUrl = 'https://github.com/powerplayx/PowerFTP-lazarus';
  PowerFTPReleasesUrl = PowerFTPGitHubUrl + '/releases';
  PowerFTPLatestReleaseApiUrl =
    'https://api.github.com/repos/powerplayx/PowerFTP-lazarus/releases/latest';

type
  TReleaseInfo = class(TObject)
  public
    TagName: string;
    Version: string;
    Name: string;
    Notes: string;
    HtmlUrl: string;
    AssetName: string;
    AssetUrl: string;
    AssetSha256: string;
    AssetSize: Int64;
    function DisplayName: string;
  end;

function CompareVersions(const AVersion, BVersion: string): Integer;
function NormalizeVersion(const AVersion: string): string;
function ParseLatestRelease(const AJson: string; out ARelease: TReleaseInfo;
  out AError: string): Boolean;
function FetchLatestRelease(out ARelease: TReleaseInfo;
  out AError: string): Boolean;
function IsAllowedReleaseAssetUrl(const AUrl: string): Boolean;
function DownloadReleaseAsset(const ARelease: TReleaseInfo;
  const ADestination: string; out AError: string): Boolean;

implementation

uses
  fpjson, jsonparser, httpsend, blcksock, ssl_openssl3, PowerFTP.Hash,
  PowerFTP.Types;

const
  MaxReleaseJsonBytes = 4 * 1024 * 1024;
  MaxRedirects = 6;
  HttpTimeoutMs = 20000;

function TReleaseInfo.DisplayName: string;
begin
  if Trim(Name) <> '' then
    Result := Trim(Name)
  else if Trim(Version) <> '' then
    Result := 'PowerFTP ' + Version
  else
    Result := Trim(TagName);
end;

function JsonFind(Obj: TJSONObject; const Key: string): TJSONData;
begin
  Result := nil;
  if Obj = nil then
    Exit;
  Result := Obj.Find(Key);
  if (Result <> nil) and (Result.JSONType = jtNull) then
    Result := nil;
end;

function JsonString(Obj: TJSONObject; const Key, Fallback: string): string;
var
  Data: TJSONData;
begin
  Data := JsonFind(Obj, Key);
  if (Data = nil) or (Data.JSONType <> jtString) then
    Exit(Fallback);
  Result := Data.AsString;
end;

function JsonBool(Obj: TJSONObject; const Key: string; Fallback: Boolean): Boolean;
var
  Data: TJSONData;
begin
  Data := JsonFind(Obj, Key);
  if (Data = nil) or (Data.JSONType <> jtBoolean) then
    Exit(Fallback);
  Result := Data.AsBoolean;
end;

function JsonInt64(Obj: TJSONObject; const Key: string; Fallback: Int64): Int64;
var
  Data: TJSONData;
begin
  Data := JsonFind(Obj, Key);
  if (Data = nil) or (Data.JSONType <> jtNumber) then
    Exit(Fallback);
  try
    Result := Data.AsInt64;
  except
    Result := Fallback;
  end;
end;

function NormalizeVersion(const AVersion: string): string;
var
  Value: string;
  I, Len: Integer;
begin
  Value := Trim(AVersion);
  if (Length(Value) > 0) and (Value[1] in ['v', 'V']) then
    Delete(Value, 1, 1);
  Len := Length(Value);
  I := 1;
  while I <= Len do
  begin
    if not (Value[I] in ['0'..'9', '.']) then
    begin
      Len := I - 1;
      Break;
    end;
    Inc(I);
  end;
  Result := Copy(Value, 1, Len);
  while (Result <> '') and (Result[Length(Result)] = '.') do
    Delete(Result, Length(Result), 1);
end;

type
  TVersionParts = array of Integer;

function ParseVersionParts(const AVersion: string): TVersionParts;
var
  Value, Part: string;
  I, Count: Integer;
  Number: Integer;
begin
  Result := nil;
  Value := NormalizeVersion(AVersion);
  Count := 0;
  Part := '';
  for I := 1 to Length(Value) + 1 do
  begin
    if (I > Length(Value)) or (Value[I] = '.') then
    begin
      if Part <> '' then
        Number := StrToIntDef(Part, 0)
      else
        Number := 0;
      SetLength(Result, Count + 1);
      Result[Count] := Number;
      Inc(Count);
      Part := '';
    end
    else
      Part := Part + Value[I];
  end;
end;

function CompareVersions(const AVersion, BVersion: string): Integer;
var
  A, B: TVersionParts;
  I, Count, Left, Right: Integer;
begin
  A := ParseVersionParts(AVersion);
  B := ParseVersionParts(BVersion);
  Count := Length(A);
  if Length(B) > Count then
    Count := Length(B);
  for I := 0 to Count - 1 do
  begin
    if I < Length(A) then
      Left := A[I]
    else
      Left := 0;
    if I < Length(B) then
      Right := B[I]
    else
      Right := 0;
    if Left < Right then
      Exit(-1);
    if Left > Right then
      Exit(1);
  end;
  Result := 0;
end;

function SafeAssetName(const AName: string): Boolean;
begin
  Result := (Trim(AName) <> '') and
    (Pos('/', AName) = 0) and (Pos('\', AName) = 0) and
    (Pos('..', AName) = 0);
end;

function IsAllowedReleaseAssetUrl(const AUrl: string): Boolean;
begin
  Result := LowerCase(Copy(Trim(AUrl), 1,
    Length('https://github.com/powerplayx/powerftp-lazarus/releases/download/'))) =
    'https://github.com/powerplayx/powerftp-lazarus/releases/download/';
end;

function ParseLatestRelease(const AJson: string; out ARelease: TReleaseInfo;
  out AError: string): Boolean;
var
  Root: TJSONObject;
  Data: TJSONData;
  Assets: TJSONArray;
  Asset: TJSONObject;
  Release: TReleaseInfo;
  Tag, AssetName, AssetUrl, Digest, Sha: string;
  Size: Int64;
  I, J: Integer;
  FoundMsi, HasPreferred: Boolean;
begin
  ARelease := nil;
  AError := '';
  Root := nil;
  try
    try
      Data := GetJSON(AJson);
      if (Data = nil) or (Data.JSONType <> jtObject) then
      begin
        Data.Free;
        AError := 'GitHub returned an unexpected release response.';
        Exit(False);
      end;
      Root := TJSONObject(Data);
    except
      on E: Exception do
      begin
        AError := 'Could not read the GitHub release information: ' + E.Message;
        Exit(False);
      end;
    end;

    Tag := Trim(JsonString(Root, 'tag_name', ''));
    if Tag = '' then
    begin
      AError := 'The GitHub response does not include a release tag.';
      Exit(False);
    end;
    if JsonBool(Root, 'draft', False) or JsonBool(Root, 'prerelease', False) then
    begin
      AError := 'GitHub returned a draft or prerelease instead of the latest stable release.';
      Exit(False);
    end;

    Release := TReleaseInfo.Create;
    Release.TagName := Tag;
    Release.Version := NormalizeVersion(Tag);
    if Release.Version = '' then
      Release.Version := Tag;
    Release.Name := Trim(JsonString(Root, 'name', ''));
    Release.Notes := JsonString(Root, 'body', '');
    Release.HtmlUrl := Trim(JsonString(Root, 'html_url', ''));
    if (Release.HtmlUrl = '') or
      (LowerCase(Copy(Release.HtmlUrl, 1,
        Length('https://github.com/powerplayx/powerftp-lazarus/'))) <>
        'https://github.com/powerplayx/powerftp-lazarus/') then
      Release.HtmlUrl := PowerFTPReleasesUrl + '/tag/' + Tag;

    FoundMsi := False;
    HasPreferred := False;
    Data := JsonFind(Root, 'assets');
    if (Data <> nil) and (Data.JSONType = jtArray) then
    begin
      Assets := TJSONArray(Data);
      for I := 0 to Assets.Count - 1 do
      begin
        if (Assets.Items[I] = nil) or
          (Assets.Items[I].JSONType <> jtObject) then
          Continue;
        Asset := TJSONObject(Assets.Items[I]);
        AssetName := Trim(JsonString(Asset, 'name', ''));
        AssetUrl := Trim(JsonString(Asset, 'browser_download_url', ''));
        if (LowerCase(ExtractFileExt(AssetName)) <> '.msi') or
          (not SafeAssetName(AssetName)) or
          (not IsAllowedReleaseAssetUrl(AssetUrl)) then
          Continue;
        if FoundMsi and not ((Pos('win64', LowerCase(AssetName)) > 0) and
          not HasPreferred) then
          Continue;
        if FoundMsi and not (Pos('win64', LowerCase(AssetName)) > 0) then
          Continue;
        Size := JsonInt64(Asset, 'size', 0);
        Digest := LowerCase(Trim(JsonString(Asset, 'digest', '')));
        Sha := '';
        if Copy(Digest, 1, 7) = 'sha256:' then
          Sha := Copy(Digest, 8, MaxInt);
        if Length(Sha) <> 64 then
          Sha := '';
        for J := 1 to Length(Sha) do
          if not (Sha[J] in ['0'..'9', 'a'..'f']) then
          begin
            Sha := '';
            Break;
          end;
        Release.AssetName := AssetName;
        Release.AssetUrl := AssetUrl;
        Release.AssetSize := Size;
        Release.AssetSha256 := LowerCase(Sha);
        FoundMsi := True;
        HasPreferred := Pos('win64', LowerCase(AssetName)) > 0;
      end;
    end;

    ARelease := Release;
    Result := True;
  finally
    Root.Free;
  end;
end;

function HeaderValue(AHeaders: TStrings; const AName: string): string;
var
  I, Colon: Integer;
  Line: string;
begin
  Result := '';
  for I := 0 to AHeaders.Count - 1 do
  begin
    Line := AHeaders[I];
    Colon := Pos(':', Line);
    if (Colon > 1) and SameText(Trim(Copy(Line, 1, Colon - 1)), AName) then
      Exit(Trim(Copy(Line, Colon + 1, MaxInt)));
  end;
end;

function FindCABundle: string;
var
  Candidates: array[0..4] of string;
  I: Integer;
begin
  Candidates[0] := GetEnvironmentVariable('SSL_CERT_FILE');
  Candidates[1] := ExtractFilePath(ParamStr(0)) + 'cacert.pem';
  Candidates[2] := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) +
    'assets' + PathDelim + 'cacert.pem';
  Candidates[3] := IncludeTrailingPathDelimiter(GetCurrentDir) +
    'assets' + PathDelim + 'cacert.pem';
  Candidates[4] := IncludeTrailingPathDelimiter(GetCurrentDir) + 'cacert.pem';
  for I := 0 to High(Candidates) do
    if (Candidates[I] <> '') and FileExists(Candidates[I]) then
      Exit(Candidates[I]);
  Result := '';
end;

function ResponseErrorMessage(AResponseCode: Integer; AResponse: TStream): string;
var
  Body, Text: string;
  Data: TJSONData;
  OldPosition: Int64;
begin
  Result := '';
  if (AResponse <> nil) and (AResponse.Size > 0) then
  begin
    OldPosition := AResponse.Position;
    SetLength(Body, AResponse.Size);
    AResponse.Position := 0;
    AResponse.ReadBuffer(Body[1], Length(Body));
    AResponse.Position := OldPosition;
    try
      if (Trim(Body) <> '') and (Trim(Body)[1] = '{') then
      begin
        Data := GetJSON(Body);
        try
          if (Data <> nil) and (Data.JSONType = jtObject) then
          begin
            Text := Trim(JsonString(TJSONObject(Data), 'message', ''));
            if Text <> '' then
              Result := Text;
          end;
        finally
          Data.Free;
        end;
      end;
    except
      // The HTTP status line remains a useful fallback for non-JSON error pages.
    end;
  end;
  if Result = '' then
    Result := 'HTTP ' + IntToStr(AResponseCode)
  else
    Result := 'HTTP ' + IntToStr(AResponseCode) + ': ' + Result;
end;

function HttpGet(const AUrl, AAccept: string; AResponse: TStream;
  out AError: string): Boolean;
var
  Current, Location, CABundle: string;
  HTTP: THTTPSend;
  Hop, Code: Integer;
begin
  Result := False;
  AError := '';
  Current := Trim(AUrl);
  for Hop := 0 to MaxRedirects do
  begin
    if LowerCase(Copy(Current, 1, 8)) <> 'https://' then
    begin
      AError := 'The update server returned an insecure download address.';
      Exit;
    end;
    HTTP := THTTPSend.Create;
    try
      HTTP.Timeout := HttpTimeoutMs;
      HTTP.Protocol := '1.1';
      HTTP.UserAgent := 'PowerFTP/' + PowerFTPVersion;
      HTTP.Headers.Add('Accept: ' + AAccept);
      HTTP.Sock.SSL.VerifyCert := True;
      HTTP.Sock.SSL.SSLType := LT_all;
      CABundle := FindCABundle;
      if CABundle <> '' then
        HTTP.Sock.SSL.CertCAFile := CABundle;
      HTTP.OutputStream := AResponse;
      if not HTTP.HTTPMethod('GET', Current) then
      begin
        AError := 'Could not connect to GitHub: ' + HTTP.Sock.LastErrorDesc;
        Exit;
      end;
      Code := HTTP.ResultCode;
      if (Code = 301) or (Code = 302) or (Code = 303) or
        (Code = 307) or (Code = 308) then
      begin
        Location := HeaderValue(HTTP.Headers, 'Location');
        if Location = '' then
        begin
          AError := 'GitHub returned an update redirect without a destination.';
          Exit;
        end;
        if LowerCase(Copy(Location, 1, 8)) = 'https://' then
          Current := Location
        else if Copy(Location, 1, 2) = '//' then
          Current := 'https:' + Location
        else
        begin
          AError := 'The update server returned an insecure download address.';
          Exit;
        end;
        Continue;
      end;
      if Code <> 200 then
      begin
        AError := 'GitHub returned ' + ResponseErrorMessage(Code, AResponse);
        Exit;
      end;
      AResponse.Position := AResponse.Size;
      Result := True;
      Exit;
    finally
      HTTP.Free;
    end;
  end;
  AError := 'GitHub returned too many redirects.';
end;

function FetchLatestRelease(out ARelease: TReleaseInfo;
  out AError: string): Boolean;
var
  BodyStream: TMemoryStream;
  Body: string;
begin
  ARelease := nil;
  AError := '';
  BodyStream := TMemoryStream.Create;
  try
    if not HttpGet(PowerFTPLatestReleaseApiUrl, 'application/vnd.github+json',
      BodyStream, AError) then
      Exit(False);
    if BodyStream.Size > MaxReleaseJsonBytes then
    begin
      AError := 'The GitHub release response is unexpectedly large.';
      Exit(False);
    end;
    SetLength(Body, BodyStream.Size);
    if Length(Body) > 0 then
    begin
      BodyStream.Position := 0;
      BodyStream.ReadBuffer(Body[1], Length(Body));
    end;
  finally
    BodyStream.Free;
  end;
  Result := ParseLatestRelease(Body, ARelease, AError);
end;

function DownloadReleaseAsset(const ARelease: TReleaseInfo;
  const ADestination: string; out AError: string): Boolean;
var
  PartPath, ActualHash: string;
  Stream: TFileStream;
  Size: Int64;
begin
  Result := False;
  AError := '';
  if ARelease = nil then
  begin
    AError := 'No release information is available.';
    Exit;
  end;
  if not IsAllowedReleaseAssetUrl(ARelease.AssetUrl) then
  begin
    AError := 'The release does not provide a trusted Windows installer download.';
    Exit;
  end;
  PartPath := ADestination + '.part';
  try
    ForceDirectories(ExtractFileDir(ADestination));
    if FileExists(PartPath) then
      DeleteFile(PartPath);
    Stream := TFileStream.Create(PartPath, fmCreate);
    try
      if not HttpGet(ARelease.AssetUrl, 'application/octet-stream', Stream, AError) then
        Exit(False);
    finally
      Stream.Free;
    end;
    Stream := TFileStream.Create(PartPath, fmOpenRead or fmShareDenyWrite);
    try
      Size := Stream.Size;
    finally
      Stream.Free;
    end;
    if (ARelease.AssetSize > 0) and (Size <> ARelease.AssetSize) then
    begin
      AError := 'The downloaded installer has an unexpected size.';
      Exit(False);
    end;
    if ARelease.AssetSha256 <> '' then
    begin
      if not SHA256FileHex(PartPath, ActualHash) then
      begin
        AError := 'The downloaded installer could not be read for verification.';
        Exit(False);
      end;
      if not SameText(ActualHash, ARelease.AssetSha256) then
      begin
        AError := 'The downloaded installer failed its SHA-256 verification.';
        Exit(False);
      end;
    end;
    if FileExists(ADestination) then
      DeleteFile(ADestination);
    if not RenameFile(PartPath, ADestination) then
    begin
      AError := 'Could not save the downloaded installer: ' + ADestination;
      Exit(False);
    end;
    Result := True;
  finally
    if FileExists(PartPath) then
      DeleteFile(PartPath);
  end;
end;

end.
