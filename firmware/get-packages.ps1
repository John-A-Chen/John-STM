# Downloads what the firmware is built from into packages\ (about 250 MB, kept out of git).
# Skips anything that is already there.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$packages = "$PSScriptRoot\packages"
New-Item -ItemType Directory -Force $packages | Out-Null

function Get-Zip($name, $url, $sha256) {
    if (Test-Path "$packages\$name") { "$name is already here"; return }
    "Downloading $name"
    Invoke-WebRequest $url -OutFile "$packages\$name.zip"
    if ((Get-FileHash "$packages\$name.zip" -Algorithm SHA256).Hash -ne $sha256) { throw "$name.zip isn't the file this project was tested with" }
    Expand-Archive "$packages\$name.zip" "$packages\$name"
}
function Get-Repo($name, $commit) {
    if (Test-Path "$packages\$name") { "$name is already here"; return }
    "Downloading $name"
    git init -q "$packages\$name"
    git -C "$packages\$name" fetch -q --depth 1 "https://github.com/STMicroelectronics/$name" $commit
    if ($LASTEXITCODE) { throw "Couldn't download $name" }
    git -C "$packages\$name" checkout -q FETCH_HEAD
}

Get-Zip 'lvgl' 'https://github.com/lvgl/lvgl/archive/refs/tags/v9.6.1.zip' '9dcb43a02ff682832a045ed1560407256a58a8cc803dae4241da5fbecefb43fc'
Get-Zip 'renode' 'https://github.com/renode/renode/releases/download/v1.17.1/renode-1.17.1.windows-portable.zip' '226e7f984e9532847733ef3befe11063a225991e6ad7e7c1423d1f59edf2e744'
Get-Repo 'stm32u5xx-hal-driver' 'e2007e33cad187ed599a483d63c9b0299e944b73'
Get-Repo 'cmsis-device-u5' '624374fa1e21ca195d6f2102ac0caaa50d0ea4c8'
Get-Repo 'cmsis-core' 'd563fe539b0010022ca61001d0dbd1b4d10b050b'
