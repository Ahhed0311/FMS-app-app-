@echo off
title FMS app on phone
rem Builds the FMS Attendance app and runs it on the phone connected by USB.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0run_on_phone.ps1"
echo.
pause
