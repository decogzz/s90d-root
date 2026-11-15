@echo off
setlocal EnableExtensions
for %%I in ("%~dp0..\..") do set "ROOT=%%~fI"
if not exist "%ROOT%\controller\pyproject.toml" for %%I in ("%~dp0..") do set "ROOT=%%~fI"
set "PYTHONUTF8=1"
set "PYTHONIOENCODING=utf-8"
set "PATH=%PATH%;C:\Program Files\Git\usr\bin"
rem Windows-side virtualenv lives outside the repo (controller\.venv is the WSL one).
if not defined LOCALAPPDATA set "LOCALAPPDATA=%USERPROFILE%\AppData\Local"
set "UV_PROJECT_ENVIRONMENT=%LOCALAPPDATA%\s90d-controller-venv"
set "TV_IP=192.168.50.36"
set "SDB=%ROOT%\tools\tizen-sdb\sdb.exe"
set "SAMSUNG_TV_ROOT_COMMON_PAYLOAD_DIRECTORY=%ROOT%\tools\payloads\common"
cd /d "%ROOT%\controller"
"%ROOT%\tools\uv\uv.exe" run python "%ROOT%\scripts\inspect-lite.py"