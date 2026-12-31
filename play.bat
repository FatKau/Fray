@echo off
rem Opens the game in its own window, without the Godot editor.
"%USERPROFILE%\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe" --path "%~dp0." --windowed --resolution 1280x720
