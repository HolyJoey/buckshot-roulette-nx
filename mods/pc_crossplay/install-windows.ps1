# Buckshot Roulette NX crossplay mod: installer for the Steam version on Windows (started by "Install (Windows).bat").
# Finds the game in your Steam libraries and puts both parts in place:
#   override.cfg  -> the game folder (next to Buckshot Roulette.exe)
#   nx_crossplay  -> %APPDATA%\Godot\app_userdata\Buckshot Roulette (the game only loads extra scripts from there)
# usage: install-windows.ps1 [-Uninstall] [-GameFolder <folder>]
# Works with Windows PowerShell 5.1 (built into Windows 10 and 11).
param(
	[switch]$Uninstall,
	[string]$GameFolder = ""
)
$ErrorActionPreference = "Stop"
$Files = $PSScriptRoot
$UserDir = Join-Path $env:APPDATA "Godot\app_userdata\Buckshot Roulette"

function Get-SteamRoots {
	$roots = @()
	foreach ($key in @("HKCU:\Software\Valve\Steam", "HKLM:\SOFTWARE\WOW6432Node\Valve\Steam", "HKLM:\SOFTWARE\Valve\Steam")) {
		try {
			$item = Get-ItemProperty -Path $key -ErrorAction Stop
			foreach ($name in @("SteamPath", "InstallPath")) {
				if ($item.$name) { $roots += ($item.$name -replace "/", "\") }
			}
		} catch {}
	}
	$roots += "${env:ProgramFiles(x86)}\Steam"
	$roots += "$env:ProgramFiles\Steam"
	return $roots | Where-Object { $_ -and (Test-Path (Join-Path $_ "steamapps")) } | Select-Object -Unique
}

function Get-Libraries {
	$libs = @()
	foreach ($root in Get-SteamRoots) {
		$libs += $root
		$vdf = Join-Path $root "steamapps\libraryfolders.vdf"
		if (Test-Path $vdf) {
			foreach ($line in Get-Content -LiteralPath $vdf) {
				if ($line -match '^\s*"path"\s*"(.*)"\s*$') { $libs += ($Matches[1] -replace '\\\\', '\') }
			}
		}
	}
	return $libs | Select-Object -Unique
}

function Find-Builds {
	$builds = @()
	if ($GameFolder -ne "") {
		$game = $GameFolder.TrimEnd('\', '/')
		if ((Split-Path $game -Leaf) -like "Buckshot Roulette_*") { $game = Split-Path $game -Parent }
		$b = Join-Path $game "Buckshot Roulette_windows"
		if (Test-Path $b) { $builds += $b }
		elseif (Test-Path (Join-Path $game "Buckshot Roulette.exe")) { $builds += $game }
		return $builds
	}
	$seen = @{}
	foreach ($lib in Get-Libraries) {
		$b = Join-Path $lib "steamapps\common\Buckshot Roulette\Buckshot Roulette_windows"
		if (Test-Path $b) {
			$real = (Resolve-Path -LiteralPath $b).Path.ToLower()
			if (-not $seen.ContainsKey($real)) { $seen[$real] = $true; $builds += $b }
		}
	}
	return $builds
}

function Test-Ours($path) {
	return (Test-Path -LiteralPath $path) -and ((Get-Content -LiteralPath $path -Raw) -match "nx_crossplay")
}

$builds = @(Find-Builds)
if ($builds.Count -eq 0) {
	Write-Host "Buckshot Roulette was not found in your Steam libraries."
	Write-Host "In Steam: right-click Buckshot Roulette > Manage > Browse local files, then paste that folder's path here."
	$GameFolder = (Read-Host "Game folder").Trim('"', ' ')
	if ($GameFolder -ne "") { $builds = @(Find-Builds) }
	if ($builds.Count -eq 0) { Write-Host "No Buckshot Roulette.exe found there."; exit 1 }
}

$status = 0
foreach ($build in $builds) {
	Write-Host "Game: $build"
	$cfg = Join-Path $build "override.cfg"
	$backup = Join-Path $build "override.cfg.before-nx-crossplay"
	try {
		if ($Uninstall) {
			if (Test-Ours $cfg) {
				Remove-Item -LiteralPath $cfg
				Write-Host "  removed override.cfg"
				if (Test-Path -LiteralPath $backup) { Move-Item -LiteralPath $backup $cfg; Write-Host "  put back your earlier override.cfg" }
			}
			continue
		}
		if ((Test-Path -LiteralPath $cfg) -and -not (Test-Ours $cfg)) {
			Move-Item -LiteralPath $cfg $backup -Force
			Write-Host "  kept your own override.cfg as override.cfg.before-nx-crossplay"
		}
		Copy-Item -LiteralPath (Join-Path $Files "override.cfg") $cfg -Force
		Write-Host "  override.cfg -> game folder"
	} catch {
		Write-Host "  could not change $cfg : $($_.Exception.Message)"
		$status = 1
	}
}

$modDir = Join-Path $UserDir "nx_crossplay"
try {
	if ($Uninstall) {
		if (Test-Path -LiteralPath $modDir) { Remove-Item -LiteralPath $modDir -Recurse -Force; Write-Host "  removed $modDir" }
	} else {
		New-Item -ItemType Directory -Force -Path $modDir | Out-Null
		Copy-Item -Path (Join-Path $Files "nx_crossplay\*.gd") -Destination $modDir -Force
		Write-Host "  nx_crossplay -> $UserDir"
	}
} catch {
	Write-Host "  could not change $modDir : $($_.Exception.Message)"
	$status = 1
}

Write-Host ""
if ($Uninstall) {
	Write-Host "Done: the crossplay mod is removed."
} elseif ($status -eq 0) {
	Write-Host "Done. Start Buckshot Roulette from Steam: the main menu now has MULTIPLAYER: CROSSPLAY."
	Write-Host "Select it to switch between crossplay (Switch + modded PCs) and normal Steam lobbies (applies at the next start)."
} else {
	Write-Host "Something could not be installed (see above)."
}
exit $status
