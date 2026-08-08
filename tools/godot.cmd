@echo off
setlocal

for %%I in ("%~dp0..") do set "ELLIPSIS_ROOT=%%~fI"
set "ELLIPSIS_GODOT_DIR=%ELLIPSIS_ROOT%\Godot_v4.7-stable_win64.exe"
set "ELLIPSIS_GODOT_EXE=%ELLIPSIS_GODOT_DIR%\Godot_v4.7-stable_win64_console.exe"
set "ELLIPSIS_GODOT_PROFILE=%ELLIPSIS_GODOT_DIR%\editor_data"

if not exist "%ELLIPSIS_GODOT_EXE%" (
	echo Godot executable not found: %ELLIPSIS_GODOT_EXE% 1>&2
	exit /b 1
)

if not exist "%ELLIPSIS_GODOT_PROFILE%" mkdir "%ELLIPSIS_GODOT_PROFILE%"
set "APPDATA=%ELLIPSIS_GODOT_PROFILE%"
set "LOCALAPPDATA=%ELLIPSIS_GODOT_PROFILE%"

"%ELLIPSIS_GODOT_EXE%" %*
exit /b %ERRORLEVEL%
