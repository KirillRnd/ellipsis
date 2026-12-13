@echo off
setlocal
call "%~dp0godot.cmd" --path "%~dp0..\godot" %*
exit /b %errorlevel%
