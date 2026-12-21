@echo off
title FMS app tests
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0run_app_tests.ps1"
pause
