#Requires -Version 7.7
# Installs or upgrades mise and the newest Node.js release for the current user.

$ErrorActionPreference = 'Stop'
# Makes a failing mise command stop the script instead of being ignored.
$PSNativeCommandUseErrorActionPreference = $true

Write-Host '==> mise'
# mise's own installer instead of winget, since the winget package trails
# releases and can't use `mise self-update`.
Invoke-RestMethod 'https://mise.run/powershell' | Invoke-Expression

Write-Host '==> Node.js'
& "$HOME\.local\bin\mise.exe" use --global node@latest
