@echo off
rem Drag a .flash file onto this .bat file
if "%~1"=="" (
  echo Drag a .flash file onto this .bat file
  pause
  exit /b
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Repair-FlashSave.ps1" "%~1"
