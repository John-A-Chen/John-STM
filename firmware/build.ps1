# Builds the simulator, the STM32 program, or both.
#   .\build.ps1            both
#   .\build.ps1 sim
#   .\build.ps1 firmware
param([ValidateSet('all', 'sim', 'firmware')][string]$What = 'all')
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$plugins = Get-ChildItem 'C:\ST' -Filter 'STM32CubeIDE_*' | Sort-Object Name | Select-Object -Last 1 | ForEach-Object { "$($_.FullName)\STM32CubeIDE\plugins" }
function Find-Tool($name) {
    Get-ChildItem $plugins -Directory -Filter "com.st.stm32cube.ide.mcu.externaltools.$name*" |
        Where-Object { Test-Path "$($_.FullName)\tools\bin" } | Select-Object -Last 1 | ForEach-Object { "$($_.FullName)\tools\bin" }
}
$env:PATH = "$(Find-Tool 'cmake.win32');$(Find-Tool 'ninja.win32');$(Find-Tool 'gnu-tools-for-stm32');$env:PATH"

if ($What -ne 'firmware') {
    $vs = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -property installationPath
    if (-not $vs) { throw 'The simulator needs the Visual Studio C++ build tools.' }
    cmd /c "`"$vs\VC\Auxiliary\Build\vcvars64.bat`" >nul && set" | ForEach-Object {
        if ($_ -match '^(PATH|INCLUDE|LIB|LIBPATH)=(.*)$') { Set-Item "env:$($Matches[1])" $Matches[2] }
    }
    cmake -S $root -B "$root\build\sim" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_C_COMPILER=cl --log-level=WARNING
    if ($LASTEXITCODE) { exit 1 }
    cmake --build "$root\build\sim"
    if ($LASTEXITCODE) { exit 1 }
}
if ($What -ne 'sim') {
    cmake -S $root -B "$root\build\firmware" -G Ninja -DCMAKE_BUILD_TYPE=Release "-DCMAKE_TOOLCHAIN_FILE=$root\stm32\arm-gcc.cmake" --log-level=WARNING
    if ($LASTEXITCODE) { exit 1 }
    cmake --build "$root\build\firmware"
    if ($LASTEXITCODE) { exit 1 }
}
