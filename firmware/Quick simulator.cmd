@echo off
if not exist "%~dp0build\sim\cube_sim.exe" powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build.ps1" sim || (pause & exit /b 1)
start "" "%~dp0build\sim\cube_sim.exe"
