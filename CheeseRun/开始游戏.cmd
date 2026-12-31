@echo off
setlocal
set "portable=%~dp0..\CheeseTools\Godot\Godot_v4.5.1-stable_win64.exe"
if exist "%portable%" (
    start "" "%portable%" --path "%~dp0."
    exit /b 0
)
where.exe godot >nul 2>&1
if errorlevel 1 (
    echo Install Godot 4.5.1 and import CheeseRun/project.godot, or add godot.exe to PATH.
    pause
    exit /b 1
)
start "" godot --path "%~dp0."
