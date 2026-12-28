@echo off
rem Runs the real STM32 program in Renode. It takes about 10 seconds to start.
if not exist "%~dp0build\sim\cube_sim.exe" powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build.ps1" sim || (pause & exit /b 1)
if not exist "%~dp0build\firmware\desk_cube.elf" powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build.ps1" firmware || (pause & exit /b 1)
start "" "%~dp0build\sim\cube_sim.exe" --firmware
