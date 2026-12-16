@echo off
rem Prepares this Flutter project the first time: adds the Android/iOS
rem project files and downloads the packages the app uses.
cd /d "%~dp0"
where flutter >nul 2>nul
if errorlevel 1 (
  echo Flutter is not installed, or not on PATH. See README.md.
  pause
  exit /b 1
)
call flutter create . --org pk.formulaone --project-name fms_attendance --platforms android,web
if errorlevel 1 goto failed
call flutter pub get
if errorlevel 1 goto failed
echo.
echo Done. Connect a phone or start an emulator, then run:  flutter run
pause
exit /b 0
:failed
echo.
echo Something went wrong above. Run "flutter doctor" to check your setup.
pause
exit /b 1
