@echo off
setlocal
title Schwarz - Godot 4 (Vulkan Forward+)

set "PROJECT_DIR=%~dp0"
if "%PROJECT_DIR:~-1%"=="\" set "PROJECT_DIR=%PROJECT_DIR:~0,-1%"

if defined GODOT_BIN if exist "%GODOT_BIN%" (
    start "" "%GODOT_BIN%" --path "%PROJECT_DIR%"
    exit /b 0
)

where godot >nul 2>&1
if %errorlevel%==0 (
    start "" godot --path "%PROJECT_DIR%"
    exit /b 0
)

where godot4 >nul 2>&1
if %errorlevel%==0 (
    start "" godot4 --path "%PROJECT_DIR%"
    exit /b 0
)

for %%G in (
    "%PROJECT_DIR%\..\Godot\Godot_v4.8-stable_win64.exe"
    "E:\spiele\Godot\Godot_v4.8-stable_win64.exe"
    "C:\Program Files\Godot\Godot.exe"
    "C:\Godot\Godot_v4.8-stable_win64.exe"
) do (
    if exist %%~G (
        start "" "%%~G" --path "%PROJECT_DIR%"
        exit /b 0
    )
)

echo Godot 4 wurde nicht automatisch gefunden.
echo Oeffne stattdessen "%PROJECT_DIR%\project.godot" direkt in Godot 4.8+
echo oder setze die Umgebungsvariable GODOT_BIN auf deine Godot-EXE.
pause
exit /b 1
