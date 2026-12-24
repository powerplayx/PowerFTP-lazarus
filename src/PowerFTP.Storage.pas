unit PowerFTP.Storage;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Classes, PowerFTP.Types, PowerFTP.Crypto;

type
  TStorage = class(TObject)
  private
    FCipher: TCredentialCipher;
    function ReadTextFile(const Path: string; out Text: string): Boolean;
    procedure WriteTextFileAtomic(const Path, Text: string);
    function LoadSitesFromJson(Json: string; ImportMode: Boolean; out Skipped: Integer): TList;
  public
    DataDirectory: string;
    SitesFilePath: string;
    SettingsFilePath: string;
    LastError: string;
    constructor Create; overload;
    constructor Create(const ADataDirectory: string); overload;
    destructor Destroy; override;
    function LoadSites: TList;
    procedure SaveSites(Sites: TList);
    function LoadSettings: TAppSettings;
    procedure SaveSettings(Settings: TAppSettings);
    function ExportSitesJson(Sites: TList; IncludePasswords: Boolean): string;
    function ImportSitesJson(const Json: string; out Skipped: Integer): TList;
    function ImportSitesFile(const FileName: string; out Skipped: Integer): TList;
    property Cipher: TCredentialCipher read FCipher;
  end;

function ResolveDefaultDataDirectory: string;

implementation

uses
  fpjson, jsonparser, DateUtils, Math;

function JsonQuote(const Value: string): string;
var
  I: Integer;
  C: Char;
begin
  Result := '"';
  for I := 1 to Length(Value) do
  begin
    C := Value[I];
    case C of
      '"': Result := Result + '\"';
      '\': Result := Result + '\\';
      #8: Result := Result + '\b';
      #9: Result := Result + '\t';
      #10: Result := Result + '\n';
      #12: Result := Result + '\f';
      #13: Result := Result + '\r';
    else
      if Ord(C) < 32 then
        Result := Result + '\u' + IntToHex(Ord(C), 4)
      else
        Result := Result + C;
    end;
  end;
  Result := Result + '"';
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

function JsonGetString(Obj: TJSONObject; const Key, Fallback: string): string;
var
  D: TJSONData;
begin
  D := JsonFind(Obj, Key);
  if D = nil then
    Exit(Fallback);
  try
    Result := D.AsString;
  except
    Result := Fallback;
  end;
end;

function JsonGetInt(Obj: TJSONObject; const Key: string; Fallback: Integer): Integer;
var
  D: TJSONData;
begin
  D := JsonFind(Obj, Key);
  if D = nil then
    Exit(Fallback);
  try
    Result := D.AsInteger;
  except
    Result := Fallback;
  end;
end;

function JsonGetBool(Obj: TJSONObject; const Key: string; Fallback: Boolean): Boolean;
var
  D: TJSONData;
begin
  D := JsonFind(Obj, Key);
  if D = nil then
    Exit(Fallback);
  try
    Result := D.AsBoolean;
  except
    Result := Fallback;
  end;
end;

function ResolveDefaultDataDirectory: string;
var
  Override: string;
begin
  Override := Trim(GetEnvironmentVariable('POWERFTP_DATA_DIR'));
  if Override <> '' then
    Exit(IncludeTrailingPathDelimiter(ExcludeTrailingPathDelimiter(Override)));
  Result := IncludeTrailingPathDelimiter(ExcludeTrailingPathDelimiter(GetAppConfigDir(False))) + 'PowerFTP';
  Result := IncludeTrailingPathDelimiter(Result);
end;

constructor TStorage.Create;
begin
  Create(ResolveDefaultDataDirectory);
end;

constructor TStorage.Create(const ADataDirectory: string);
var
  Dir: string;
begin
  inherited Create;
  Dir := Trim(ADataDirectory);
  if Dir = '' then
    Dir := ResolveDefaultDataDirectory;
  DataDirectory := IncludeTrailingPathDelimiter(ExcludeTrailingPathDelimiter(ExpandFileName(Dir)));
  SitesFilePath := DataDirectory + 'sites.json';
  SettingsFilePath := DataDirectory + 'settings.json';
  LastError := '';
  FCipher := TCredentialCipher.Create(DataDirectory);
  try
    ForceDirectories(DataDirectory);
  except
    on E: Exception do
      LastError := 'Could not create the data directory: ' + E.Message;
  end;
end;

destructor TStorage.Destroy;
begin
  FCipher.Free;
  inherited Destroy;
end;

function TStorage.ReadTextFile(const Path: string; out Text: string): Boolean;
var
  FS: TFileStream;
  Data: AnsiString;
begin
  Result := False;
  Text := '';
  if not FileExists(Path) then
    Exit;
  FS := TFileStream.Create(Path, fmOpenRead or fmShareDenyWrite);
  try
    SetLength(Data, FS.Size);
    if Length(Data) > 0 then
      FS.ReadBuffer(Data[1], Length(Data));
  finally
    FS.Free;
  end;
  if (Length(Data) >= 3) and (Copy(Data, 1, 3) = #$EF#$BB#$BF) then
    Delete(Data, 1, 3);
  Text := Data;
  Result := True;
end;

procedure TStorage.WriteTextFileAtomic(const Path, Text: string);
var
  Temp, TmpName: string;
  FS: TFileStream;
  Data: AnsiString;
begin
  ForceDirectories(ExtractFileDir(Path));
  TmpName := ExtractFileName(Path) + '.tmp-' + SiteId;
  Temp := IncludeTrailingPathDelimiter(ExtractFileDir(Path)) + TmpName;
  Data := Text;
  try
    FS := TFileStream.Create(Temp, fmCreate);
    try
      if Length(Data) > 0 then
        FS.WriteBuffer(Data[1], Length(Data));
    finally
      FS.Free;
    end;
    if FileExists(Path) then
    begin
      if not RenameFile(Temp, Path) then
      begin
        if not DeleteFile(Path) then
          raise Exception.Create('Could not replace ' + Path);
        if not RenameFile(Temp, Path) then
          raise Exception.Create('Could not move the new file into place.');
      end;
    end
    else if not RenameFile(Temp, Path) then
      raise Exception.Create('Could not move the new file into place.');
  except
    if FileExists(Temp) then
      DeleteFile(Temp);
    raise;
  end;
end;

function TStorage.LoadSitesFromJson(Json: string; ImportMode: Boolean; out Skipped: Integer): TList;
var
  Root, Row, SiteObj: TJSONObject;
  SitesArr, SitesImport: TJSONArray;
  Item: TJSONData;
  I: Integer;
  Site: TSiteProfile;
  ProtocolValue, IdValue: string;
  UsedIds: TStringList;
  PortValue: Integer;
  D: TJSONData;

  function GetObjField(Obj: TJSONObject; const Key: string): TJSONObject;
  var
    X: TJSONData;
  begin
    Result := nil;
    X := JsonFind(Obj, Key);
    if (X <> nil) and (X.JSONType = jtObject) then
      Result := TJSONObject(X);
  end;

begin
  Result := TList.Create;
  Skipped := 0;
  Root := nil;
  try
    try
      D := GetJSON(Json, True);
    except
      on E: Exception do
      begin
        LastError := 'The site file is not valid JSON: ' + E.Message;
        Exit;
      end;
    end;
    if (D = nil) or (D.JSONType <> jtObject) then
    begin
      D.Free;
      LastError := 'The site file has an unexpected structure.';
      Exit;
    end;
    Root := TJSONObject(D);
    SitesArr := nil;
    SitesImport := nil;
    Item := JsonFind(Root, 'sites');
    if (Item = nil) or (Item.JSONType <> jtArray) then
    begin
      if ImportMode then
        LastError := 'The export file does not contain a "sites" list.'
      else
        LastError := 'The site file does not contain a "sites" list.';
      Exit;
    end;
    SitesArr := TJSONArray(Item);
    if ImportMode then
    begin
      SiteObj := Root;
      ProtocolValue := JsonGetString(SiteObj, 'format', '');
      if (ProtocolValue <> '') and not SameText(ProtocolValue, 'PowerFTP-sites') then
      begin
        LastError := 'This is not a PowerFTP sites export (format: ' + ProtocolValue + ').';
        Exit;
      end;
    end
    else
    begin
      SiteObj := Root;
      // Site files have a version and a sites array; format is only used by exports.
    end;
    UsedIds := TStringList.Create;
    try
      UsedIds.CaseSensitive := False;
      for I := 0 to SitesArr.Count - 1 do
      begin
        Item := SitesArr.Items[I];
        if (Item = nil) or (Item.JSONType <> jtObject) then
        begin
          Inc(Skipped);
          Continue;
        end;
        Row := TJSONObject(Item);
        if Trim(JsonGetString(Row, 'host', '')) = '' then
        begin
          Inc(Skipped);
          Continue;
        end;
        Site := TSiteProfile.Create;
        try
          Site.Host := Trim(JsonGetString(Row, 'host', ''));
          Site.Name := Trim(JsonGetString(Row, 'name', Site.Host));
          if Site.Name = '' then
            Site.Name := Site.Host;
          Site.Port := JsonGetInt(Row, 'port', 21);
          if (Site.Port < 1) or (Site.Port > 65535) then
            Site.Port := 21;
          ProtocolValue := LowerCase(Trim(JsonGetString(Row, 'protocol', ProtocolFTP)));
          if (ProtocolValue = ProtocolFTPS) or (ProtocolValue = 'ftpes') or (ProtocolValue = 'tls') then
            Site.Protocol := ProtocolFTPS
          else
            Site.Protocol := ProtocolFTP;
          Site.Username := JsonGetString(Row, 'username', '');
          if ImportMode then
            Site.Password := JsonGetString(Row, 'password', '')
          else
            Site.Password := FCipher.Unprotect(JsonGetString(Row, 'passwordProtected', ''));
          Site.RemotePath := JsonGetString(Row, 'remotePath', '/');
          if Trim(Site.RemotePath) = '' then
            Site.RemotePath := '/';
          Site.LocalPath := JsonGetString(Row, 'localPath', '');
          Site.PassiveMode := JsonGetBool(Row, 'passiveMode', True);
          Site.TrustInvalidCertificate := JsonGetBool(Row, 'trustInvalidCertificate', False);
          if ImportMode then
          begin
            Site.Id := SiteId;
          end
          else
          begin
            IdValue := Trim(JsonGetString(Row, 'id', ''));
            if (IdValue = '') or (UsedIds.IndexOf(IdValue) >= 0) then
              IdValue := SiteId;
            Site.Id := IdValue;
          end;
          UsedIds.Add(Site.Id);
          Result.Add(Site);
        except
          Site.Free;
          Inc(Skipped);
        end;
      end;
    finally
      UsedIds.Free;
    end;
  finally
    D.Free;
  end;
end;

function TStorage.LoadSites: TList;
var
  Text: string;
  Skipped: Integer;
begin
  LastError := '';
  if not ReadTextFile(SitesFilePath, Text) then
    Exit(TList.Create);
  try
    Result := LoadSitesFromJson(Text, False, Skipped);
  except
    on E: Exception do
    begin
      LastError := 'Could not read saved sites: ' + E.Message;
      Result := TList.Create;
    end;
  end;
end;

procedure TStorage.SaveSites(Sites: TList);
var
  Root, Obj: TJSONObject;
  Arr: TJSONArray;
  I: Integer;
  Site: TSiteProfile;
  Protected: string;
  Json: string;
begin
  Root := TJSONObject.Create;
  try
    Root.Add('version', 1);
    Arr := TJSONArray.Create;
    Root.Add('sites', Arr);
    if Sites <> nil then
      for I := 0 to Sites.Count - 1 do
      begin
        Site := TSiteProfile(Sites[I]);
        if Site = nil then
          Continue;
        Obj := TJSONObject.Create;
        Obj.Add('id', Site.Id);
        Obj.Add('name', Site.Name);
        Obj.Add('host', Site.Host);
        Obj.Add('port', Site.Port);
        Obj.Add('protocol', Site.Protocol);
        Obj.Add('username', Site.Username);
        Protected := FCipher.Protect(Site.Password);
        if (Site.Password <> '') and (Protected = '') then
          raise Exception.Create('Could not encrypt the saved password.');
        Obj.Add('passwordProtected', Protected);
        Obj.Add('remotePath', Site.RemotePath);
        Obj.Add('localPath', Site.LocalPath);
        Obj.Add('passiveMode', Site.PassiveMode);
        Obj.Add('trustInvalidCertificate', Site.TrustInvalidCertificate);
        Arr.Add(Obj);
      end;
    Json := Root.FormatJSON([foUseTabChar], 0);
    WriteTextFileAtomic(SitesFilePath, Json + LineEnding);
  finally
    Root.Free;
  end;
end;

function TStorage.LoadSettings: TAppSettings;
var
  Text, ThemeValue, PaneValue: string;
  D: TJSONData;
  Root: TJSONObject;
  Settings: TAppSettings;
  StoredBool: Boolean;
  ZoomValue: Integer;
begin
  Settings := TAppSettings.Create;
  Result := Settings;
  LastError := '';
  if not ReadTextFile(SettingsFilePath, Text) then
    Exit;
  D := nil;
  try
    try
      D := GetJSON(Text, True);
    except
      on E: Exception do
      begin
        LastError := 'Could not read settings: ' + E.Message;
        Exit;
      end;
    end;
    if (D = nil) or (D.JSONType <> jtObject) then
      Exit;
    Root := TJSONObject(D);
    ThemeValue := LowerCase(Trim(JsonGetString(Root, 'theme', ThemeDark)));
    if (ThemeValue = ThemeLight) or (ThemeValue = ThemeBlue) then
      Settings.Theme := ThemeValue
    else
      Settings.Theme := ThemeDark;
    Settings.LastSiteId := JsonGetString(Root, 'lastSiteId', '');
    Settings.LocalPath := JsonGetString(Root, 'localPath', '');
    Settings.WindowWidth := JsonGetInt(Root, 'windowWidth', 1400);
    if Settings.WindowWidth <= 600 then
      Settings.WindowWidth := 1400;
    Settings.WindowHeight := JsonGetInt(Root, 'windowHeight', 840);
    if Settings.WindowHeight <= 400 then
      Settings.WindowHeight := 840;
    Settings.Maximized := JsonGetBool(Root, 'maximized', False);
    PaneValue := LowerCase(Trim(JsonGetString(Root, 'paneMode', '')));
    if not PaneModeValid(PaneValue) then
    begin
      StoredBool := JsonGetBool(Root, 'showRemotePane', True);
      if StoredBool then
        PaneValue := PaneBoth
      else
        PaneValue := PaneLocal;
    end;
    Settings.PaneMode := PaneModeNormalize(PaneValue);
    Settings.ShowRemotePane := Settings.PaneMode <> PaneLocal;
    Settings.ColumnOrder := NormalizeColumnOrder(JsonGetString(Root, 'columnOrder', DefaultColumnOrder));
    Settings.ShowHiddenFiles := JsonGetBool(Root, 'showHiddenFiles', False);
    ZoomValue := JsonGetInt(Root, 'zoomPercent', 100);
    Settings.ZoomPercent := AppZoomNormalize(ZoomValue);
    Settings.ServeRoot := JsonGetString(Root, 'serveRoot', '');
    Settings.ServeUsername := JsonGetString(Root, 'serveUsername', '');
    Settings.ServePassword := FCipher.Unprotect(JsonGetString(Root, 'servePasswordProtected', ''));
    Settings.ServePort := JsonGetInt(Root, 'servePort', ServerDefaultPort);
    if (Settings.ServePort < 1) or (Settings.ServePort > 65535) then
      Settings.ServePort := ServerDefaultPort;
    Settings.ServeUseTls := JsonGetBool(Root, 'serveUseTls', True);
  finally
    D.Free;
  end;
end;

procedure TStorage.SaveSettings(Settings: TAppSettings);
var
  Root: TJSONObject;
  Protected: string;
  Json: string;
  Mode: string;
begin
  if Settings = nil then
    Exit;
  Root := TJSONObject.Create;
  try
    Mode := PaneModeNormalize(Settings.PaneMode);
    Root.Add('theme', Settings.Theme);
    Root.Add('lastSiteId', Settings.LastSiteId);
    Root.Add('localPath', Settings.LocalPath);
    Root.Add('windowWidth', Settings.WindowWidth);
    Root.Add('windowHeight', Settings.WindowHeight);
    Root.Add('maximized', Settings.Maximized);
    Root.Add('showRemotePane', Mode <> PaneLocal);
    Root.Add('paneMode', Mode);
    Root.Add('columnOrder', NormalizeColumnOrder(Settings.ColumnOrder));
    Root.Add('showHiddenFiles', Settings.ShowHiddenFiles);
    Root.Add('zoomPercent', AppZoomNormalize(Settings.ZoomPercent));
    Root.Add('serveRoot', Settings.ServeRoot);
    Root.Add('serveUsername', Settings.ServeUsername);
    Protected := FCipher.Protect(Settings.ServePassword);
    if (Settings.ServePassword <> '') and (Protected = '') then
      raise Exception.Create('Could not encrypt the Serve password.');
    Root.Add('servePasswordProtected', Protected);
    Root.Add('servePort', Settings.ServePort);
    Root.Add('serveUseTls', Settings.ServeUseTls);
    Json := Root.FormatJSON([foUseTabChar], 0);
    WriteTextFileAtomic(SettingsFilePath, Json + LineEnding);
  finally
    Root.Free;
  end;
end;

function TStorage.ExportSitesJson(Sites: TList; IncludePasswords: Boolean): string;
var
  I, Count: Integer;
  Site: TSiteProfile;
  S: TStringList;
  SiteJson: TStringList;
  Prefix, Suffix: string;
  Authored: string;
begin
  Count := 0;
  if Sites <> nil then
    for I := 0 to Sites.Count - 1 do
      if Sites[I] <> nil then
        Inc(Count);
  S := TStringList.Create;
  try
    S.LineBreak := #10;
    S.Add('{');
    S.Add('  "format": "PowerFTP-sites",');
    S.Add('  "version": 1,');
    S.Add('  "application": "PowerFTP",');
    S.Add('  "exportedAt": ' + JsonQuote(FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z',
      LocalTimeToUniversal(Now))) + ',');
    if IncludePasswords then
      S.Add('  "includePasswords": true,')
    else
      S.Add('  "includePasswords": false,');
    S.Add('  "siteCount": ' + IntToStr(Count) + ',');
    S.Add('  "sites": [');
    SiteJson := TStringList.Create;
    try
      SiteJson.LineBreak := #10;
      if Sites <> nil then
        for I := 0 to Sites.Count - 1 do
        begin
          Site := TSiteProfile(Sites[I]);
          if Site = nil then
            Continue;
          SiteJson.Add('    {');
          SiteJson.Add('      "name": ' + JsonQuote(Site.Name) + ',');
          SiteJson.Add('      "host": ' + JsonQuote(Site.Host) + ',');
          SiteJson.Add('      "port": ' + IntToStr(Site.Port) + ',');
          SiteJson.Add('      "protocol": ' + JsonQuote(Site.Protocol) + ',');
          SiteJson.Add('      "username": ' + JsonQuote(Site.Username) + ',');
          if IncludePasswords then
            SiteJson.Add('      "password": ' + JsonQuote(Site.Password) + ',');
          SiteJson.Add('      "remotePath": ' + JsonQuote(Site.RemotePath) + ',');
          SiteJson.Add('      "localPath": ' + JsonQuote(Site.LocalPath) + ',');
          if Site.PassiveMode then
            SiteJson.Add('      "passiveMode": true,')
          else
            SiteJson.Add('      "passiveMode": false,');
          if Site.TrustInvalidCertificate then
            SiteJson.Add('      "trustInvalidCertificate": true')
          else
            SiteJson.Add('      "trustInvalidCertificate": false');
          if I < Sites.Count - 1 then
            SiteJson.Add('    },')
          else
            SiteJson.Add('    }');
        end;
      for I := 0 to SiteJson.Count - 1 do
        S.Add(SiteJson[I]);
    finally
      SiteJson.Free;
    end;
    S.Add('  ]');
    S.Add('}');
    Result := S.Text;
  finally
    S.Free;
  end;
end;

function TStorage.ImportSitesJson(const Json: string; out Skipped: Integer): TList;
var
  Root, SiteObj: TJSONObject;
  Arr: TJSONArray;
  I: Integer;
  D: TJSONData;
  Item: TJSONData;
  FormatValue: string;
  Site: TSiteProfile;
  ProtocolValue: string;
begin
  Result := TList.Create;
  Skipped := 0;
  LastError := '';
  D := nil;
  try
    try
      D := GetJSON(Json, True);
    except
      on E: Exception do
      begin
        LastError := 'The file is not valid JSON: ' + E.Message;
        Exit;
      end;
    end;
    if (D = nil) or (D.JSONType <> jtObject) then
    begin
      LastError := 'The export file has an unexpected structure.';
      Exit;
    end;
    Root := TJSONObject(D);
    FormatValue := JsonGetString(Root, 'format', '');
    if (FormatValue <> '') and not SameText(FormatValue, 'PowerFTP-sites') then
    begin
      LastError := 'This is not a PowerFTP sites export (format: ' + FormatValue + ').';
      Exit;
    end;
    Item := JsonFind(Root, 'sites');
    if (Item = nil) or (Item.JSONType <> jtArray) then
    begin
      LastError := 'The export file does not contain a "sites" list.';
      Exit;
    end;
    Arr := TJSONArray(Item);
    for I := 0 to Arr.Count - 1 do
    begin
      try
        SiteObj := TJSONObject(Arr.Items[I]);
      except
        Inc(Skipped);
        Continue;
      end;
      if Trim(JsonGetString(SiteObj, 'host', '')) = '' then
      begin
        Inc(Skipped);
        Continue;
      end;
      Site := TSiteProfile.Create;
      Site.Id := SiteId;
      Site.Host := Trim(JsonGetString(SiteObj, 'host', ''));
      Site.Name := Trim(JsonGetString(SiteObj, 'name', Site.Host));
      if Site.Name = '' then
        Site.Name := Site.Host;
      Site.Port := JsonGetInt(SiteObj, 'port', 21);
      if (Site.Port < 1) or (Site.Port > 65535) then
        Site.Port := 21;
      ProtocolValue := LowerCase(Trim(JsonGetString(SiteObj, 'protocol', ProtocolFTP)));
      if (ProtocolValue = ProtocolFTPS) or (ProtocolValue = 'ftpes') or (ProtocolValue = 'tls') then
        Site.Protocol := ProtocolFTPS
      else
        Site.Protocol := ProtocolFTP;
      Site.Username := JsonGetString(SiteObj, 'username', '');
      Site.Password := JsonGetString(SiteObj, 'password', '');
      Site.RemotePath := JsonGetString(SiteObj, 'remotePath', '/');
      if Trim(Site.RemotePath) = '' then
        Site.RemotePath := '/';
      Site.LocalPath := JsonGetString(SiteObj, 'localPath', '');
      Site.PassiveMode := JsonGetBool(SiteObj, 'passiveMode', True);
      Site.TrustInvalidCertificate := JsonGetBool(SiteObj, 'trustInvalidCertificate', False);
      Result.Add(Site);
    end;
  finally
    if D <> nil then
      D.Free;
  end;
end;

function TStorage.ImportSitesFile(const FileName: string; out Skipped: Integer): TList;
var
  Text: string;
begin
  Skipped := 0;
  LastError := '';
  try
    if not ReadTextFile(FileName, Text) then
    begin
      LastError := 'The selected file could not be read.';
      Exit(TList.Create);
    end;
    Result := ImportSitesJson(Text, Skipped);
  except
    on E: Exception do
    begin
      LastError := 'Could not import sites: ' + E.Message;
      Result := TList.Create;
    end;
  end;
end;

end.
