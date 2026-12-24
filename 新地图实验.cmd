@echo off
setlocal
cd /d "%~dp0"
set "engine=D:\Program Files (x86)\Steam\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe"
if not exist "%engine%" set "engine=godot"
"%engine%" --path . -- --floor-workshop
if errorlevel 1 pause
