#Requires -Version 7.7
# Installs or upgrades Oh My Posh and eza (winget) and Tern (its own installer)
# to their newest releases. PowerShell 7 and Git come from the README's first
# steps instead, since you need both to clone this repo and run this script.

$ErrorActionPreference = 'Stop'

# winget exit codes that mean the newest version is already installed.
$AlreadyCurrent = @(
	0,
	-1978335189, # 0x8A15002B APPINSTALLER_CLI_ERROR_UPDATE_NOT_APPLICABLE
	-1978335135  # 0x8A150061 APPINSTALLER_CLI_ERROR_PACKAGE_ALREADY_INSTALLED
)

function Install-WingetPackage([string]$Id) {
	Write-Host "==> $Id"
	# `winget install` upgrades an existing install to the newest version.
	winget install --id $Id --exact --source winget `
		--accept-package-agreements --accept-source-agreements --disable-interactivity
	if ($LASTEXITCODE -notin $AlreadyCurrent) {
		throw "winget failed for $Id (exit code $LASTEXITCODE)"
	}
}

Install-WingetPackage 'JanDeDobbeleer.OhMyPosh'
Install-WingetPackage 'eza-community.eza'

Write-Host '==> Tern'
# Tern isn't on winget. Its installer fetches the newest stable release and
# checks it against the release's signed manifest before running it.
Invoke-RestMethod 'https://stencil.so/tern.ps1' | Invoke-Expression
