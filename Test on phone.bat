@echo off
title FMS app tests on the phone
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0test_on_phone.ps1"
pause
