@echo off
setlocal
title HEX Launcher

call :port_ready
if not errorlevel 1 goto open_hex

where opencode >nul 2>nul
if errorlevel 1 (
  echo OpenCode was not found.
  echo Install OpenCode and make sure opencode is available in PATH.
  echo https://opencode.ai/docs
  pause
  exit /b 1
)

echo Starting OpenCode for HEX in the background...
powershell -NoProfile -WindowStyle Hidden -Command "Start-Process -FilePath 'opencode' -ArgumentList 'serve','--hostname','127.0.0.1','--port','4096','--cors','https://hex-mind.github.io' -WindowStyle Hidden"

for /L %%I in (1,1,30) do (
  timeout /t 1 /nobreak >nul
  call :port_ready
  if not errorlevel 1 goto open_hex
)

echo OpenCode did not start on port 4096.
echo Check the OpenCode window for details.
pause
exit /b 1

:open_hex
start "" "https://hex-mind.github.io/?server=http://localhost:4096"
exit /b 0

:port_ready
powershell -NoProfile -Command "$client = New-Object System.Net.Sockets.TcpClient; try { $client.Connect('127.0.0.1', 4096); exit 0 } catch { exit 1 } finally { $client.Dispose() }" >nul 2>nul
exit /b %errorlevel%
