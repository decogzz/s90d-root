@echo off
rem Idempotent volatile-mask session: re-applies /run systemd masks if absent.
rem Safe to run any time; a TV reboot clears /run, the next run re-applies.
rem GENERATED from config/debloat.services by scripts/debloat.py sync.
rem Fallback only: launch.bat is the full one-shot (masks + Discover cleanup).
rem Single-clone layout: the repo lives in WSL; pushd maps the wsl.localhost share.
pushd "%~dp0..\.."
set "ROOT=%CD%"
set "PATH=%PATH%;C:\Program Files\Git\usr\bin"
set "STANDALONE=%ROOT%\tools\downloads\root-zip\samsung-tv-root-0.0.12-windows-x86_64\samsung-tv-root.exe"
if not exist "%STANDALONE%" (
  echo Extracting the standalone root tool from the release zip.
  %SystemRoot%\System32\tar.exe -xf "%ROOT%\tools\downloads\samsung-tv-root-0.0.12-windows-x86_64.zip" -C "%ROOT%\tools\downloads\root-zip"
)
if not exist "%STANDALONE%" (
  echo The standalone root tool is missing and the release zip did not provide it.
  popd
  exit /b 1
)
"%STANDALONE%" --sdb "%ROOT%\tools\tizen-sdb\sdb.exe" archive-root root 192.168.50.36 --command-timeout 150 --command "if [ -L /run/systemd/system/adagent-service.service ]; then echo masks-present; else for s in adagent-service.service contents-recognition-service.service contents-cognition-service-manager.service contents-ui-detector-service.service screen-analysis-service-manager.service abnormal_user_behavior.service org.tizen.remotepc.service slive-provider-daemon.service reporterCA.service scs-agent.service pushd.service register-device.service registertv-service.service registerav-service.service org.tizen.tv.tagpro-service-tv.service mirroring-recognition-manager.service aifw-msf-service.service canalysis-service.service org.tizen.tv.sp-kpi.service emergency-log-transmitter.service sesd.service user-presence.service wifi-presence.service wifi-presence.path connman-logger.service devicetracker.service issue_report_agent.service ContentServiceManager.service content-tiles-provider.service content-grab-service.service content-grab-service.path content-db-provider.service csf-content-engine.service com.samsung.tv.preview-updater.service pisa-service.service pisa-service.path pisa-service.socket swu-auto-upgrade.service was-background-update.service was-background-update.path org.tizen.tv.automation-service.service org.tizen.tv.automation-service.path vddebugmenu.service muse-server.service org.tizen.aitech_daemon_service.service org.tizen.NPUManager.service aifw-data-manager.service com.samsung.tv.ai-interpreter-service.service com.samsung.tv.context-aware-agent.service com.samsung.tv.context-aware-service.service display-rotator.service display-rotator.socket usb-launcher-service.service ambient-ua-agent.service gamebar-service.service gamepad-service.service gamepad-driver.service org.tizen.tv.gamepadservice.busname pvr-service.service pvod-appfw.pvodservice.service QSysLink.service sddp.service org.tizen.mbr-daemon.service org.tizen.mbr-daemon.path; do systemctl mask --runtime --now $s; done; echo REAPPLIED; fi; free | head -2"
popd
