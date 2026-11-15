@echo off
setlocal EnableExtensions
rem Single-clone layout: this repo lives in WSL and runs from Windows through
rem a pushd-mapped wsl.localhost drive (cmd cannot cd into a UNC path; pushd
rem maps one). The TV calls back to this PC's Windows NIC, so everything here
rem stays a Windows process - never run this inside WSL, whose NAT blocks it.
pushd "%~dp0"
if errorlevel 1 (
  echo Could not switch into "%~dp0". Run launch.bat from cmd on Windows.
  exit /b 1
)
set "ROOT=%CD%"

if not exist "C:\Program Files\Git\usr\bin\openssl.exe" (
  echo Install Git for Windows first. The TV calls back to this PC through openssl.
  popd
  exit /b 1
)
set "PATH=C:\Program Files\Git\usr\bin;%PATH%"

rem The Windows-side virtualenv lives OUTSIDE the repo: controller\.venv here
rem is the WSL (Linux) one, and uv would replace it with a Windows one.
if not defined LOCALAPPDATA set "LOCALAPPDATA=%USERPROFILE%\AppData\Local"
set "UV_PROJECT_ENVIRONMENT=%LOCALAPPDATA%\s90d-controller-venv"

if not exist "%ROOT%\tools\uv\uv.exe" call :fetch_uv
if errorlevel 1 goto tooling_fail
if not exist "%ROOT%\tools\tizen-sdb\sdb.exe" call :fetch_sdb
if errorlevel 1 goto tooling_fail
if not exist "%ROOT%\tools\payloads\common\SamsungTvArchiveRoot.dll" call :fetch_payloads
if errorlevel 1 goto tooling_fail
if not exist "%ROOT%\config.toml" copy /y "%ROOT%\config\daemon.example.toml" "%ROOT%\config.toml" >nul

set "TV_ENV=%ROOT%\config\tv.example.env"
if exist "%ROOT%\config\local\tv.env" set "TV_ENV=%ROOT%\config\local\tv.env"
set "TV_IP="
for /f "usebackq tokens=1,* delims==" %%A in ("%TV_ENV%") do (
  if "%%A"=="TV_IP" set "TV_IP=%%B"
)
if not defined TV_IP (
  echo %TV_ENV% is missing TV_IP.
  popd
  exit /b 1
)

echo Connecting to the TV at %TV_IP%:26101
"%ROOT%\tools\tizen-sdb\sdb.exe" connect %TV_IP%:26101
if errorlevel 1 goto connect_fail

echo Stopping a leftover daemon, if one is running.
powershell -NoProfile -ExecutionPolicy Bypass -File "%ROOT%\tools\windows\stop-daemon.ps1"

echo Applying the debloat list. This can take a couple of minutes.
set "SDB=%ROOT%\tools\tizen-sdb\sdb.exe"
set "SAMSUNG_TV_ROOT_COMMON_PAYLOAD_DIRECTORY=%ROOT%\tools\payloads\common"
cd /d "%ROOT%\controller"
"%ROOT%\tools\uv\uv.exe" run python "%ROOT%\scripts\apply-once.py"
if errorlevel 1 goto acquire_fail
popd
exit /b 0

:fetch_uv
echo Downloading uv.
mkdir "%ROOT%\tools\downloads" 2>nul
mkdir "%ROOT%\tools\uv" 2>nul
curl -fsSL -o "%ROOT%\tools\downloads\uv-windows.zip" https://github.com/astral-sh/uv/releases/latest/download/uv-x86_64-pc-windows-msvc.zip
if errorlevel 1 exit /b 1
%SystemRoot%\System32\tar.exe -xf "%ROOT%\tools\downloads\uv-windows.zip" -C "%ROOT%\tools\uv"
if not exist "%ROOT%\tools\uv\uv.exe" exit /b 1
exit /b 0

:fetch_sdb
echo Downloading sdb.
mkdir "%ROOT%\tools\downloads\sdb-pkg" 2>nul
mkdir "%ROOT%\tools\tizen-sdb" 2>nul
curl -fsSL -o "%ROOT%\tools\downloads\sdb_4.2.36_windows-64.zip" https://download.tizen.org/sdk/tizenstudio/official/binary/sdb_4.2.36_windows-64.zip
if errorlevel 1 exit /b 1
%SystemRoot%\System32\tar.exe -xf "%ROOT%\tools\downloads\sdb_4.2.36_windows-64.zip" -C "%ROOT%\tools\downloads\sdb-pkg"
copy /y "%ROOT%\tools\downloads\sdb-pkg\data\tools\sdb.exe" "%ROOT%\tools\tizen-sdb\sdb.exe" >nul
if not exist "%ROOT%\tools\tizen-sdb\sdb.exe" exit /b 1
exit /b 0

:fetch_payloads
echo Downloading controller payloads.
mkdir "%ROOT%\tools\downloads\root-zip" 2>nul
mkdir "%ROOT%\tools\payloads\common" 2>nul
curl -fsSL -o "%ROOT%\tools\downloads\samsung-tv-root-0.0.12-windows-x86_64.zip" https://github.com/chris-ritsen/samsung-tv-root/releases/download/v0.0.12/samsung-tv-root-0.0.12-windows-x86_64.zip
if errorlevel 1 exit /b 1
%SystemRoot%\System32\tar.exe -xf "%ROOT%\tools\downloads\samsung-tv-root-0.0.12-windows-x86_64.zip" -C "%ROOT%\tools\downloads\root-zip" samsung-tv-root-0.0.12-windows-x86_64/_internal/payloads/common
copy /y "%ROOT%\tools\downloads\root-zip\samsung-tv-root-0.0.12-windows-x86_64\_internal\payloads\common\*" "%ROOT%\tools\payloads\common\" >nul
if not exist "%ROOT%\tools\payloads\common\SamsungTvArchiveRoot.dll" exit /b 1
exit /b 0

:tooling_fail
echo A first-run download failed. Fix the network and run launch.bat again.
popd
exit /b 1

:connect_fail
echo.
echo sdb could not connect. On the TV: Smart Hub, Apps, 12345.
echo Turn Developer Mode on, set Host PC IP to this PC, and let the TV reboot.
popd
exit /b 1

:acquire_fail
echo.
echo Root did not come up. If Windows Firewall asked, allow the controller on private networks.
echo Wait about two minutes, then run launch.bat again.
popd
exit /b 1
