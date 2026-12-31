@echo off
rem Leave this running and Fray opens in Godot by itself soon after something is merged into main on GitHub.
rem It checks once a minute. If Godot is open it waits until Godot is closed, so it never interrupts a game.
rem Close its window to stop it. To stop it starting with Windows, delete it from the shell:startup folder.
setlocal
set "REPO=https://github.com/FatKau/Fray.git"
set "DIR=%USERPROFILE%\Fray Latest"
set "STARTUP=%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup"
set "LAUNCHER=%TEMP%\fray_play_latest.bat"
set "GIT_TERMINAL_PROMPT=0"
set "EVERY=60"
if defined FRAY_EVERY set "EVERY=%FRAY_EVERY%"
if "%~1"=="watch" goto watch

git --version >nul 2>&1
if not errorlevel 1 goto have_git
echo Git is needed to download Fray. Install it from https://git-scm.com/download/win and run this again.
pause
exit /b 1

:have_git
if exist "%STARTUP%\Auto Play Latest Fray.bat" goto minimise
choice /c YN /m "Start this by itself whenever you sign in to Windows"
if errorlevel 2 goto minimise
copy /y "%~f0" "%STARTUP%\Auto Play Latest Fray.bat" >nul
if errorlevel 1 echo Could not add it to Windows startup. It still works while this window is open.

:minimise
start "Fray auto-play" /min cmd /c call "%~f0" watch
exit /b 0

:watch
title Fray auto-play
set "TRIED="
set "TOLD="
if exist "%DIR%\.git" goto check
echo Downloading Fray for the first time...
git clone --config core.autocrlf=false "%REPO%" "%DIR%"
if errorlevel 1 goto wait
goto open

:check
if not exist "%DIR%\.git" goto watch
git -C "%DIR%" fetch --quiet --prune origin
if errorlevel 1 goto wait
set "NEW="
for /f %%h in ('git -C "%DIR%" rev-parse origin/main') do set "NEW=%%h"
if not defined NEW goto wait
rem Nothing new, or this version was already opened but clashed with local changes.
git -C "%DIR%" merge-base --is-ancestor origin/main HEAD
if not errorlevel 1 goto wait
if "%NEW%"=="%TRIED%" goto wait

rem Something new
tasklist 2>nul | "%SystemRoot%\System32\find.exe" "Godot" >nul
if errorlevel 1 goto open
if "%TOLD%"=="%NEW%x" goto wait
set "TOLD=%NEW%x"
echo %TIME:~0,5% A new version is ready. It opens once you close Godot.
start "" /b powershell -NoProfile -Command "Add-Type -AssemblyName System.Windows.Forms,System.Drawing; $n = New-Object Windows.Forms.NotifyIcon; $n.Icon = [Drawing.SystemIcons]::Information; $n.Visible = $true; $n.ShowBalloonTip(10000, 'New Fray version ready', 'It opens by itself once you close Godot.', 'Info'); Start-Sleep 12; $n.Dispose()"
goto wait

:open
set "TRIED=%NEW%"
echo %TIME:~0,5% Opening the newest Fray...
rem The update can replace the launcher, and Windows misreads a batch file that changes while it runs, so run a copy.
copy /y "%DIR%\play_latest.bat" "%LAUNCHER%" >nul
start "Fray" /wait cmd /c "%LAUNCHER%"

:wait
ping -n %EVERY% 127.0.0.1 >nul
goto check
