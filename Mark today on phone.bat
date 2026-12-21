@echo off
title Mark today from the phone
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0mark_today_on_phone.ps1"
pause
