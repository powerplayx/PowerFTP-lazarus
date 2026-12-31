#requires -Version 5.1
[CmdletBinding()]
param(
  [string]$LazarusDir = $env:LAZARUS_DIR,
  [string]$WixDir = $env:WIX,
  [switch]$SkipBuild
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
# Product version scheme: 0.93 + build/100. Build 11 is 0.93 + 0.11 = 1.04.
$baseVersion = [decimal]0.93
$buildNumber = 40
$version = ($baseVersion + [decimal]$buildNumber / 100).ToString('0.00', [System.Globalization.CultureInfo]::InvariantCulture)
$msi = Join-Path $root "dist\PowerFTP-$version-win64.msi"
$wxs = Join-Path $root 'installer\PowerFTP.wxs'
$buildDir = Join-Path $root 'build\installer'
$wixobj = Join-Path $buildDir 'PowerFTP.wixobj'
$wixpdb = Join-Path $buildDir 'PowerFTP.wixpdb'

function Resolve-WixDir([string]$Preferred) {
  $candidates = New-Object System.Collections.Generic.List[string]
  if ($Preferred) { $candidates.Add($Preferred) }
  if ($env:WIX) { $candidates.Add($env:WIX) }
  foreach ($base in @([Environment]::GetFolderPath('ProgramFilesX86'), [Environment]::GetFolderPath('ProgramFiles'))) {
    if ($base) {
      foreach ($edition in @('v3.14', 'v3.11')) {
        $candidates.Add((Join-Path $base "WiX Toolset $edition\bin"))
      }
    }
  }
  $onPath = Get-Command 'candle.exe' -ErrorAction SilentlyContinue
  if ($onPath) { $candidates.Add((Split-Path -Parent $onPath.Source)) }

  foreach ($candidate in $candidates) {
    if (-not $candidate) { continue }
    foreach ($dir in @($candidate, (Join-Path $candidate 'bin'))) {
      if ((Test-Path -LiteralPath (Join-Path $dir 'candle.exe')) -and
          (Test-Path -LiteralPath (Join-Path $dir 'light.exe'))) {
        return (Resolve-Path -LiteralPath $dir).Path
      }
    }
  }
  throw 'WiX Toolset v3 was not found. Set WIX, pass -WixDir, or install WiX Toolset v3.14.'
}

function Assert-InstallFolder([string]$MsiPath) {
  $installer = New-Object -ComObject WindowsInstaller.Installer
  $database = $installer.OpenDatabase($MsiPath, 0)
  $view = $database.OpenView('SELECT Directory, Directory_Parent, DefaultDir FROM Directory')
  $view.Execute() | Out-Null
  $found = $false
  try {
    while ($true) {
      $record = $view.Fetch()
      if ($null -eq $record) { break }
      if (($record.StringData(1) -eq 'InstallFolder') -and
          ($record.StringData(2) -eq 'ProgramFiles64Folder')) {
        $longName = ($record.StringData(3) -split '\|')[-1]
        if ($longName -eq 'PowerFTP lazarus') {
          $found = $true
        }
      }
    }
  } finally {
    $view.Close()
  }
  if (-not $found) {
    Remove-Item -LiteralPath $MsiPath -Force -ErrorAction SilentlyContinue
    throw 'The MSI default install folder is not C:\Program Files\PowerFTP lazarus\.'
  }
}

if (-not $SkipBuild) {
  if (-not $LazarusDir) {
    if (Test-Path -LiteralPath 'C:\Lazarus\lazbuild.exe') {
      $LazarusDir = 'C:\Lazarus'
    } else {
      throw 'Lazarus was not found. Set LAZARUS_DIR, pass -LazarusDir, or install it at C:\Lazarus.'
    }
  }
  if (-not (Test-Path -LiteralPath (Join-Path $LazarusDir 'lazbuild.exe'))) {
    throw "lazbuild.exe was not found in '$LazarusDir'."
  }

  # Make the matching FPC compiler visible to lazbuild. Some portable or
  # extracted Lazarus layouts do not have the user IDE configuration yet.
  $env:LAZARUS_DIR = $LazarusDir
  $fpcRoot = Join-Path $LazarusDir 'fpc'
  if (Test-Path -LiteralPath $fpcRoot) {
    $fpcDir = Get-ChildItem -LiteralPath $fpcRoot -Directory |
      Sort-Object Name -Descending |
      ForEach-Object { Join-Path $_.FullName 'bin\x86_64-win64' } |
      Where-Object { Test-Path -LiteralPath (Join-Path $_ 'fpc.exe') } |
      Select-Object -First 1
    if ($fpcDir) {
      $env:Path = "$fpcDir;$env:Path"
    }
  }

  & cmd.exe /c "`"$root\build-windows.bat`""
  if ($LASTEXITCODE -ne 0) {
    throw "Windows build failed with exit code $LASTEXITCODE."
  }
}

$required = @(
  'dist\PowerFTP.exe',
  'dist\assets\powerftp.ico',
  'dist\assets\powerftp.png',
  'dist\assets\powerftp-16.png',
  'dist\assets\powerftp-32.png',
  'dist\assets\powerftp-48.png',
  'dist\assets\powerftp-64.png',
  'dist\assets\powerftp-128.png',
  'dist\assets\powerftp-256.png',
  'dist\cacert.pem',
  'vendor\openssl\win64\libcrypto-3-x64.dll',
  'vendor\openssl\win64\libssl-3-x64.dll',
  'vendor\openssl\win64\LICENSE.txt'
)
foreach ($relative in $required) {
  if (-not (Test-Path -LiteralPath (Join-Path $root $relative))) {
    throw "Required build input is missing: $relative"
  }
}

$wxsText = Get-Content -LiteralPath $wxs -Raw
if ($wxsText -notmatch ('Version="' + [regex]::Escape($version) + '"')) {
  throw "Product Version in installer\PowerFTP.wxs does not match installer version $version."
}

$resolvedWix = Resolve-WixDir $WixDir
$candle = Join-Path $resolvedWix 'candle.exe'
$light = Join-Path $resolvedWix 'light.exe'
New-Item -ItemType Directory -Force -Path $buildDir | Out-Null
$env:Path = "$resolvedWix;$env:Path"

Push-Location (Join-Path $root 'installer')
try {
  & $candle -nologo -arch x64 -ext WixUIExtension -out $wixobj $wxs
  if ($LASTEXITCODE -ne 0) {
    throw "candle.exe failed with exit code $LASTEXITCODE."
  }
  & $light -nologo -ext WixUIExtension -cultures:en-us -b (Join-Path $root 'installer') -out $msi -pdbout $wixpdb $wixobj
  if ($LASTEXITCODE -ne 0) {
    throw "light.exe failed with exit code $LASTEXITCODE."
  }
  Assert-InstallFolder $msi
} finally {
  Pop-Location
}

$hash = (Get-FileHash -LiteralPath $msi -Algorithm SHA256).Hash
Write-Host "Built: $msi"
Write-Host "SHA256: $hash"
