@echo off
title Reconnect phone to the local portal
set ADB=C:\Android\platform-tools\adb.exe
if not exist "%ADB%" set ADB=adb
echo Phones found:
"%ADB%" devices
"%ADB%" reverse tcp:8001 tcp:8001
if errorlevel 1 (
  echo.
  echo Could not connect. Plug the phone in by USB, unlock it, allow USB debugging, then run this again.
) else (
  echo.
  echo Connected. The app on the phone can now reach http://127.0.0.1:8001
)
pause
