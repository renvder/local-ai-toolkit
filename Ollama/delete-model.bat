@echo off
setlocal enabledelayedexpansion

:list
cls
echo === Ollama models ===
set N=0
for /f "skip=1 tokens=1" %%a in ('ollama list 2^>nul') do (
  set /a N+=1
  set "MODEL!N!=%%a"
  echo !N!. %%a
)
if %N%==0 (
  echo No models found. Is Ollama installed and running?
  pause
  exit /b
)
echo.
set /p CHOICE=Enter number to delete, or Q to quit:
if /i "%CHOICE%"=="Q" exit /b
set "TARGET=!MODEL%CHOICE%!"
if "%TARGET%"=="" (
  echo Invalid number.
  timeout /t 2 >nul
  goto list
)
echo.
echo About to delete: %TARGET%
set /p CONFIRM=Type Y to confirm:
if /i not "%CONFIRM%"=="Y" goto list
ollama rm %TARGET%
goto list
