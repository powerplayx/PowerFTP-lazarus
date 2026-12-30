@echo off
setlocal
set "ROOT=%~dp0"
if not defined LAZARUS_DIR set "LAZARUS_DIR=C:\Lazarus"
if not exist "%LAZARUS_DIR%\lazbuild.exe" (
  echo lazbuild.exe was not found in "%LAZARUS_DIR%".
  echo Set LAZARUS_DIR to your Lazarus installation.
  exit /b 1
)
"%LAZARUS_DIR%\lazbuild.exe" --lazarusdir="%LAZARUS_DIR%" --ws=win32 --os=win64 --cpu=x86_64 "%~dp0PowerFTP.lpi"
if errorlevel 1 exit /b 1
if not exist "%~dp0dist\assets" mkdir "%~dp0dist\assets"
copy /Y "%~dp0assets\powerftp.ico" "%~dp0dist\assets\" >nul
copy /Y "%~dp0assets\powerftp.png" "%~dp0dist\assets\" >nul
copy /Y "%~dp0assets\powerftp-*.png" "%~dp0dist\assets\" >nul
copy /Y "%~dp0LICENSE" "%~dp0dist\" >nul
copy /Y "%~dp0THIRD-PARTY-NOTICES.md" "%~dp0dist\" >nul
copy /Y "%~dp0assets\cacert.pem" "%~dp0dist\" >nul
if not exist "%~dp0dist\licenses" mkdir "%~dp0dist\licenses"
copy /Y "%~dp0vendor\openssl\win64\*.dll" "%~dp0dist\" >nul
copy /Y "%~dp0vendor\openssl\win64\LICENSE.txt" "%~dp0dist\licenses\OpenSSL-LICENSE.txt" >nul
copy /Y "%~dp0assets\MPL-2.0.txt" "%~dp0dist\licenses\MPL-2.0.txt" >nul
echo Built: %~dp0dist\PowerFTP.exe
endlocal
