unit PowerFTP.Listing;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, PowerFTP.Types;

type
  TListingFormat = (lfAuto, lfUnix, lfDos, lfMlsd);

function ParseListing(const Text: string; Format: TListingFormat = lfAuto): TList;
function TryParseListingLine(const Line: string; out Entry: TFileEntry): Boolean;
function TryParseMlsdLine(const Line: string; out Entry: TFileEntry): Boolean;
function ParseUnixPermission(const Mode: string; IsDirectory: Boolean = False): string;

implementation

uses
  RegExpr, DateUtils;

var
  UnixGroupRegex: TRegExpr;
  UnixNoGroupRegex: TRegExpr;
  DosRegex: TRegExpr;

function ParseUnixPermission(const Mode: string; IsDirectory: Boolean = False): string;
var
  S, Digits, Perms: string;
  Special, I, Bits: Integer;
begin
  S := Trim(Mode);
  Digits := '';
  for I := 1 to Length(S) do
    if S[I] in ['0'..'7'] then
      Digits := Digits + S[I];
  if Digits = '' then
  begin
    if IsDirectory then
      Exit('drwxr-xr-x');
    Exit('-rw-r--r--');
  end;
  if Length(Digits) > 4 then
    Digits := Copy(Digits, Length(Digits) - 3, 4);
  while Length(Digits) < 3 do
    Digits := '0' + Digits;
  if Length(Digits) = 3 then
  begin
    Special := 0;
    Perms := Digits;
  end
  else
  begin
    Special := StrToIntDef(Copy(Digits, 1, 1), 0);
    Perms := Copy(Digits, 2, 3);
  end;
  if IsDirectory then
    Result := 'd'
  else
    Result := '-';
  for I := 1 to 3 do
  begin
    Bits := StrToIntDef(Copy(Perms, I, 1), 0);
    if (Bits and 4) <> 0 then Result := Result + 'r' else Result := Result + '-';
    if (Bits and 2) <> 0 then Result := Result + 'w' else Result := Result + '-';
    if (Bits and 1) <> 0 then Result := Result + 'x' else Result := Result + '-';
  end;
  if (Special and 4) <> 0 then
  begin
    if Result[4] = 'x' then Result[4] := 's' else Result[4] := 'S';
  end;
  if (Special and 2) <> 0 then
  begin
    if Result[7] = 'x' then Result[7] := 's' else Result[7] := 'S';
  end;
  if (Special and 1) <> 0 then
  begin
    if Result[10] = 'x' then Result[10] := 't' else Result[10] := 'T';
  end;
end;

function ParseMlsdTimestamp(const Value: string; out Modified: TDateTime): Boolean;
var
  Y, M, D, H, N, S: Integer;
  DateVal, TimeVal: TDateTime;
begin
  Modified := 0;
  Result := False;
  if Length(Value) < 14 then
    Exit;
  Y := StrToIntDef(Copy(Value, 1, 4), 0);
  M := StrToIntDef(Copy(Value, 5, 2), 0);
  D := StrToIntDef(Copy(Value, 7, 2), 0);
  H := StrToIntDef(Copy(Value, 9, 2), 0);
  N := StrToIntDef(Copy(Value, 11, 2), 0);
  S := StrToIntDef(Copy(Value, 13, 2), 0);
  if not TryEncodeDate(Y, M, D, DateVal) then
    Exit;
  if not TryEncodeTime(H, N, S, 0, TimeVal) then
    Exit;
  try
    Modified := UniversalTimeToLocal(DateVal + TimeVal);
  except
    Modified := DateVal + TimeVal;
  end;
  Result := True;
end;

function TryParseMlsdLine(const Line: string; out Entry: TFileEntry): Boolean;
var
  S, Facts, Name, Part, Key, Value, TypeValue, OwnerValue, ModeValue: string;
  Sep, I, Eq: Integer;
  SizeValue: Int64;
  Modified: TDateTime;
  HasSize: Boolean;
begin
  Result := False;
  Entry := nil;
  S := TrimRight(Line);
  if S = '' then
    Exit;
  Sep := Pos(' ', S);
  if Sep <= 1 then
    Exit;
  Facts := Copy(S, 1, Sep - 1);
  Name := Copy(S, Sep + 1, MaxInt);
  if Name = '' then
    Exit;
  TypeValue := '';
  OwnerValue := '';
  ModeValue := '';
  SizeValue := 0;
  Modified := 0;
  HasSize := False;
  I := 1;
  while I <= Length(Facts) do
  begin
    while (I <= Length(Facts)) and (Facts[I] = ';') do
      Inc(I);
    Sep := I;
    while (I <= Length(Facts)) and (Facts[I] <> ';') do
      Inc(I);
    Part := Copy(Facts, Sep, I - Sep);
    Eq := Pos('=', Part);
    if Eq > 1 then
    begin
      Key := UpperCase(Copy(Part, 1, Eq - 1));
      Value := Copy(Part, Eq + 1, MaxInt);
      if Key = 'TYPE' then
        TypeValue := LowerCase(Value)
      else if Key = 'SIZE' then
      begin
        SizeValue := StrToInt64Def(Value, 0);
        HasSize := True;
      end
      else if Key = 'MODIFY' then
        ParseMlsdTimestamp(Value, Modified)
      else if Key = 'UNIX.OWNER' then
        OwnerValue := Value
      else if Key = 'UNIX.MODE' then
        ModeValue := Value;
    end;
  end;
  if (TypeValue = '') or (TypeValue = 'cdir') or (TypeValue = 'pdir') then
    Exit;
  if (Name = '.') or (Name = '..') then
    Exit;
  Entry := TFileEntry.Create;
  Entry.Name := Name;
  Entry.IsDirectory := TypeValue = 'dir';
  Entry.IsHidden := IsRemoteHidden(Name);
  if Entry.IsDirectory then
    Entry.Size := 0
  else if HasSize then
    Entry.Size := SizeValue
  else
    Entry.Size := 0;
  Entry.Modified := Modified;
  Entry.Owner := OwnerValue;
  if ModeValue <> '' then
    Entry.Permission := ParseUnixPermission(ModeValue, Entry.IsDirectory);
  Result := True;
end;

function MonthIndex(const M: string): Integer;
const
  Names: array[0..11] of string = ('jan', 'feb', 'mar', 'apr', 'may', 'jun',
    'jul', 'aug', 'sep', 'oct', 'nov', 'dec');
var
  I: Integer;
  S: string;
begin
  Result := 0;
  S := LowerCase(Copy(M, 1, 3));
  for I := 0 to 11 do
    if S = Names[I] then
      Exit(I + 1);
end;

function ParseUnixTimestamp(const Mon, Day, When: string; out Modified: TDateTime): Boolean;
var
  M, D, Y, H, N: Integer;
  Candidate, DateVal, TimeVal: TDateTime;
  Colon: Integer;
begin
  Result := False;
  Modified := 0;
  M := MonthIndex(Mon);
  D := StrToIntDef(Day, 0);
  if (M = 0) or (D <= 0) then
    Exit;
  Colon := Pos(':', When);
  if Colon > 0 then
  begin
    H := StrToIntDef(Copy(When, 1, Colon - 1), 0);
    N := StrToIntDef(Copy(When, Colon + 1, MaxInt), 0);
    Y := YearOf(Now);
    if not TryEncodeDate(Y, M, D, DateVal) then
      Exit;
    if not TryEncodeTime(H, N, 0, 0, TimeVal) then
      Exit;
    Candidate := DateVal + TimeVal;
    if Candidate > IncDay(Now, 1) then
      Candidate := IncYear(Candidate, -1);
    Modified := Candidate;
  end
  else
  begin
    Y := StrToIntDef(When, 0);
    if not TryEncodeDate(Y, M, D, DateVal) then
      Exit;
    Modified := DateVal;
  end;
  Result := True;
end;

function ParseDosTimestamp(const DateS, TimeS: string; out Modified: TDateTime): Boolean;
var
  Parts: TStringList;
  M, D, Y, H, N, S, Sep, P, AM: Integer;
  TimePart, Suffix: string;
  DateVal, TimeVal: TDateTime;
begin
  Result := False;
  Modified := 0;
  Sep := Pos('/', DateS);
  if Sep = 0 then
    Sep := Pos('-', DateS);
  if Sep = 0 then
    Exit;
  Parts := TStringList.Create;
  try
    Parts.Delimiter := DateS[Sep];
    Parts.StrictDelimiter := True;
    Parts.DelimitedText := DateS;
    if Parts.Count <> 3 then
      Exit;
    M := StrToIntDef(Parts[0], 0);
    D := StrToIntDef(Parts[1], 0);
    Y := StrToIntDef(Parts[2], 0);
  finally
    Parts.Free;
  end;
  if (M < 1) or (D < 1) then
    Exit;
  if Y < 100 then
  begin
    if Y < 70 then
      Y := 2000 + Y
    else
      Y := 1900 + Y;
  end;
  TimePart := UpperCase(Trim(TimeS));
  AM := 0;
  if (Length(TimePart) > 2) and (Copy(TimePart, Length(TimePart) - 1, 2) = 'AM') then
  begin
    AM := 1;
    TimePart := Trim(Copy(TimePart, 1, Length(TimePart) - 2));
  end
  else if (Length(TimePart) > 2) and (Copy(TimePart, Length(TimePart) - 1, 2) = 'PM') then
  begin
    AM := 2;
    TimePart := Trim(Copy(TimePart, 1, Length(TimePart) - 2));
  end;
  P := Pos(':', TimePart);
  if P <= 0 then
  begin
    H := 0;
    N := 0;
    S := 0;
  end
  else
  begin
    H := StrToIntDef(Copy(TimePart, 1, P - 1), 0);
    N := StrToIntDef(Copy(TimePart, P + 1, MaxInt), 0);
    S := 0;
    P := Pos(':', Copy(TimePart, P + 1, MaxInt));
    if P > 0 then
    begin
      N := StrToIntDef(Copy(TimePart, Pos(':', TimePart) + 1, P - 1), 0);
      S := StrToIntDef(Copy(TimePart, Pos(':', TimePart) + P + 1, MaxInt), 0);
    end;
  end;
  if (AM = 2) and (H < 12) then
    Inc(H, 12)
  else if (AM = 1) and (H = 12) then
    H := 0;
  if not TryEncodeDate(Y, M, D, DateVal) then
    Exit;
  if not TryEncodeTime(H, N, S, 0, TimeVal) then
    Exit;
  Modified := DateVal + TimeVal;
  Result := True;
end;

function TryParseListingLine(const Line: string; out Entry: TFileEntry): Boolean;
var
  S, Name, TypeChar, SizeS, DateS, TimeS: string;
  Arrow: Integer;
  Modified: TDateTime;
begin
  Result := False;
  Entry := nil;
  S := TrimRight(Line);
  if Trim(S) = '' then
    Exit;
  S := TrimLeft(S);
  if LowerCase(Copy(S, 1, 6)) = 'total ' then
    Exit;
  if UnixGroupRegex.Exec(S) then
  begin
    TypeChar := UnixGroupRegex.Match[1];
    Name := TrimRight(UnixGroupRegex.Match[11]);
    if Name = '' then
      Exit;
    if TypeChar = 'l' then
    begin
      Arrow := Pos(' -> ', Name);
      if Arrow > 0 then
        Name := Copy(Name, 1, Arrow - 1);
    end;
    if (Name = '.') or (Name = '..') then
      Exit;
    Entry := TFileEntry.Create;
    Entry.Name := Name;
    Entry.IsDirectory := TypeChar = 'd';
    Entry.IsHidden := IsRemoteHidden(Name);
    Entry.Size := StrToInt64Def(UnixGroupRegex.Match[7], 0);
    if Entry.IsDirectory then
      Entry.Size := 0;
    ParseUnixTimestamp(UnixGroupRegex.Match[8], UnixGroupRegex.Match[9],
      UnixGroupRegex.Match[10], Modified);
    Entry.Modified := Modified;
    Entry.Permission := TypeChar + UnixGroupRegex.Match[2] + UnixGroupRegex.Match[3];
    Entry.Owner := UnixGroupRegex.Match[5];
    Result := True;
    Exit;
  end;
  if UnixNoGroupRegex.Exec(S) then
  begin
    TypeChar := UnixNoGroupRegex.Match[1];
    Name := TrimRight(UnixNoGroupRegex.Match[10]);
    if Name = '' then
      Exit;
    if TypeChar = 'l' then
    begin
      Arrow := Pos(' -> ', Name);
      if Arrow > 0 then
        Name := Copy(Name, 1, Arrow - 1);
    end;
    if (Name = '.') or (Name = '..') then
      Exit;
    Entry := TFileEntry.Create;
    Entry.Name := Name;
    Entry.IsDirectory := TypeChar = 'd';
    Entry.IsHidden := IsRemoteHidden(Name);
    Entry.Size := StrToInt64Def(UnixNoGroupRegex.Match[6], 0);
    if Entry.IsDirectory then
      Entry.Size := 0;
    ParseUnixTimestamp(UnixNoGroupRegex.Match[7], UnixNoGroupRegex.Match[8],
      UnixNoGroupRegex.Match[9], Modified);
    Entry.Modified := Modified;
    Entry.Permission := TypeChar + UnixNoGroupRegex.Match[2] + UnixNoGroupRegex.Match[3];
    Entry.Owner := UnixNoGroupRegex.Match[4];
    Result := True;
    Exit;
  end;
  if DosRegex.Exec(S) then
  begin
    DateS := DosRegex.Match[1];
    TimeS := DosRegex.Match[2];
    SizeS := DosRegex.Match[3];
    Name := TrimRight(DosRegex.Match[4]);
    if Name = '' then
      Exit;
    if (Name = '.') or (Name = '..') then
      Exit;
    Entry := TFileEntry.Create;
    Entry.Name := Name;
    Entry.IsDirectory := SameText(SizeS, '<DIR>');
    Entry.IsHidden := IsRemoteHidden(Name);
    if not Entry.IsDirectory then
      Entry.Size := StrToInt64Def(SizeS, 0);
    ParseDosTimestamp(DateS, TimeS, Modified);
    Entry.Modified := Modified;
    Result := True;
  end;
end;

function ParseListing(const Text: string; Format: TListingFormat): TList;
var
  Lines: TStringList;
  I, SpacePos: Integer;
  E: TFileEntry;
  S, Facts: string;
  LooksMlsd: Boolean;
begin
  Result := TList.Create;
  if Text = '' then
    Exit;
  Lines := TStringList.Create;
  try
    Lines.Text := StringReplace(Text, #13, '', [rfReplaceAll]);
    LooksMlsd := False;
    if Format = lfAuto then
    begin
      for I := 0 to Lines.Count - 1 do
      begin
        S := Trim(Lines[I]);
        if S = '' then
          Continue;
        SpacePos := Pos(' ', S);
        if SpacePos <= 1 then
          Continue;
        Facts := Copy(S, 1, SpacePos - 1);
        if Pos(';', Facts) > 0 then
        begin
          LooksMlsd := True;
          Break;
        end;
      end;
    end;
    for I := 0 to Lines.Count - 1 do
    begin
      if (Format = lfMlsd) or ((Format = lfAuto) and LooksMlsd) then
      begin
        if TryParseMlsdLine(Lines[I], E) then
        begin
          Result.Add(E);
          Continue;
        end;
        if Format = lfMlsd then
          Continue;
      end;
      if Format = lfMlsd then
        Continue;
      if TryParseListingLine(Lines[I], E) then
        Result.Add(E);
    end;
  finally
    Lines.Free;
  end;
end;

procedure SetRegex(Regex: TRegExpr; const Pattern: string; IgnoreCase: Boolean = False);
begin
  Regex.Expression := Pattern;
  Regex.ModifierI := IgnoreCase;
  Regex.ModifierS := False;
  Regex.ModifierM := False;
  Regex.Compile;
end;

initialization
  UnixGroupRegex := TRegExpr.Create;
  SetRegex(UnixGroupRegex,
    '^([-dlbcps])([rwxstST-]{9})([+.@]?)\s+(\d+)\s+(\S+)\s+(\S+)\s+(\d+)\s+([A-Za-z]{3})\s+(\d{1,2})\s+(\d{4}|\d{1,2}:\d{2})\s+(.+)$');
  UnixNoGroupRegex := TRegExpr.Create;
  SetRegex(UnixNoGroupRegex,
    '^([-dlbcps])([rwxstST-]{9})([+.@]?)\s+(\d+)\s+(\S+)\s+(\d+)\s+([A-Za-z]{3})\s+(\d{1,2})\s+(\d{4}|\d{1,2}:\d{2})\s+(.+)$');
  DosRegex := TRegExpr.Create;
  SetRegex(DosRegex,
    '^(\d{1,2}[-/]\d{1,2}[-/]\d{2,4})\s+(\d{1,2}:\d{2}(?::\d{2})?\s*(?:[AP]M)?)\s+(<DIR>|\d+)\s+(.+)$', True);

finalization
  UnixGroupRegex.Free;
  UnixNoGroupRegex.Free;
  DosRegex.Free;

end.
