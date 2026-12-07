@echo off
rem aidlc.cmd - run the aidlc CLI from PowerShell or cmd on Windows.
rem Finds Git for Windows' sh.exe and runs bin/aidlc with it. The framework is POSIX sh;
rem this file only locates the shell.
setlocal
set "SH="
for /f "delims=" %%i in ('where sh.exe 2^>nul') do if not defined SH set "SH=%%i"
if not defined SH (
  for /f "delims=" %%i in ('where git.exe 2^>nul') do if not defined SH if exist "%%~dpi..\bin\sh.exe" set "SH=%%~dpi..\bin\sh.exe"
)
if not defined SH if exist "%ProgramFiles%\Git\bin\sh.exe" set "SH=%ProgramFiles%\Git\bin\sh.exe"
if not defined SH if exist "%LocalAppData%\Programs\Git\bin\sh.exe" set "SH=%LocalAppData%\Programs\Git\bin\sh.exe"
if not defined SH (
  echo aidlc: Git for Windows was not found. Install it from https://git-scm.com/download/win
  exit /b 2
)
"%SH%" "%~dp0aidlc" %*
exit /b %ERRORLEVEL%
