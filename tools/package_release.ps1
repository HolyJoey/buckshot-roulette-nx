# Builds dist/BuckshotRouletteNX-<version>.zip from the current build (no game files).
# usage: powershell -File tools/package_release.ps1 [-Version 1.0.0]
param([string]$Version = "1.0.0", [string]$Icon = "")
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$elf = Join-Path $root "godot/bin/godot.switch.template_release.arm64.elf"
$name = "BuckshotRouletteNX-$Version"
$stage = Join-Path $root "dist/$name"
if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
New-Item -ItemType Directory -Force "$stage/switch/buckshot_roulette", "$stage/pc/patch/nx", "$stage/pc/patch/steam_stub" | Out-Null

New-Item -ItemType Directory -Force "$root/out" | Out-Null
& C:/devkitPro/tools/bin/nacptool.exe --create "Buckshot Roulette" "Mike Klubnika - port by HolyJoey" $Version "$root/out/br.nacp" | Out-Null
$nroArgs = @($elf, "$stage/switch/buckshot_roulette/buckshot_roulette.nro", "--nacp=$root/out/br.nacp")
if ($Icon) { $nroArgs += "--icon=$Icon" } # optional 256x256 JPEG; default: devkitPro's standard icon
& C:/devkitPro/tools/bin/elf2nro.exe @nroArgs | Out-Null
if (-not (Test-Path "$stage/switch/buckshot_roulette/buckshot_roulette.nro")) { throw "elf2nro failed" }

Copy-Item "$root/release_assets/build_pack.bat", "$root/release_assets/build_pack.sh" $stage
Copy-Item "$root/tools/make_switch_pck.py", "$root/tools/pcklib.py", "$root/tools/nro_icon.py" "$stage/pc/"
Copy-Item "$root/patch/nx/*.gd" "$stage/pc/patch/nx/"
Copy-Item "$root/patch/steam_stub/*.gd" "$stage/pc/patch/steam_stub/"
Copy-Item "$root/README.md" $stage; New-Item -ItemType Directory -Force "$stage/docs" | Out-Null; Copy-Item "$root/docs/ADVANCED.md" "$stage/docs/"
Copy-Item -Recurse "$root/LICENSES" $stage

$zip = Join-Path $root "dist/$name.zip"
if (Test-Path $zip) { Remove-Item -Force $zip }
Compress-Archive -Path "$stage/*" -DestinationPath $zip
Get-Item $zip | Select-Object FullName, Length

# The PC crossplay mod: installers at the top, the mod files (override.cfg, nx_crossplay/) under mod/.
# (Compress-Archive does not keep the Linux scripts' run permission: package_release.sh does.)
$mod = Join-Path $root "dist/BuckshotRouletteNX-crossplay-mod-$Version"
$p = Join-Path $root "mods/pc_crossplay"
if (Test-Path $mod) { Remove-Item -Recurse -Force $mod }
New-Item -ItemType Directory -Force "$mod/mod/nx_crossplay" | Out-Null
Copy-Item "$root/LICENSES/GPL-3.0.md", "$p/README.txt", "$p/Install (Windows).bat", "$p/Uninstall (Windows).bat", "$p/install-linux.sh", "$p/uninstall-linux.sh" $mod
Copy-Item "$p/override.cfg", "$p/install-windows.ps1" "$mod/mod/"
Copy-Item "$p/nx_crossplay/NxCrossplay.gd", "$root/patch/steam_stub/SteamStub.gd", "$root/patch/steam_stub/SteamNet.gd" "$mod/mod/nx_crossplay/"
$modZip = "$mod.zip"
if (Test-Path $modZip) { Remove-Item -Force $modZip }
Compress-Archive -Path "$mod/*" -DestinationPath $modZip
Get-Item $modZip | Select-Object FullName, Length
