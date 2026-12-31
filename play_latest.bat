@echo off
rem Gets the newest Fray from GitHub and opens it in the Godot editor. Press F5 there to play.
rem Works from anywhere, such as the desktop. It keeps its own copy in the "Fray Latest" folder of your user folder
rem and never touches any other copy. Changes you make in that copy are kept.
setlocal
set "REPO=https://github.com/FatKau/Fray.git"
set "DIR=%USERPROFILE%\Fray Latest"
set "NEWEST=origin/feat/david-fist-gust"

set "GODOT=%USERPROFILE%\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64.exe"
if exist "%GODOT%" goto have_godot
set "GODOT="
for /r "%USERPROFILE%\Downloads" %%f in (Godot_v4.8*win64.exe) do if not defined GODOT set "GODOT=%%f"
if defined GODOT goto have_godot
for /r "%USERPROFILE%\Desktop" %%f in (Godot_v4.8*win64.exe) do if not defined GODOT set "GODOT=%%f"
if defined GODOT goto have_godot
echo Could not find Godot 4.8 in your Downloads or Desktop folder.
pause
exit /b 1

:have_godot
git --version >nul 2>&1
if not errorlevel 1 goto have_git
echo Git is needed to download Fray. Install it from https://git-scm.com/download/win and run this again.
pause
exit /b 1

:have_git
if exist "%DIR%\.git" goto update
echo Downloading Fray for the first time...
git clone --config core.autocrlf=false "%REPO%" "%DIR%"
if not errorlevel 1 goto update
echo The download failed. Check your internet connection and run this again.
pause
exit /b 1

:update
echo Getting the newest version...
git -C "%DIR%" fetch --prune origin
if errorlevel 1 goto offline
rem Once main has everything from the development branch, or that branch is gone, main is the newest.
git -C "%DIR%" rev-parse --verify --quiet %NEWEST% >nul
if errorlevel 1 goto use_main
git -C "%DIR%" merge-base --is-ancestor %NEWEST% origin/main
if errorlevel 1 goto merge
:use_main
set "NEWEST=origin/main"
:merge
git -C "%DIR%" merge --quiet --ff-only %NEWEST%
if errorlevel 1 goto kept
echo.
git -C "%DIR%" log -1 --format="You have the latest Fray, updated %%cr."
goto open

:offline
echo.
echo Could not reach GitHub, so this opens the version you already have.
pause
goto open

:kept
echo.
echo NOT UPDATED: you changed files that the new version changes too. Your changes are safe.
echo This opens the version you already have. Ask Claude to combine the two.
pause

:open
start "" "%GODOT%" --editor --path "%DIR%"
