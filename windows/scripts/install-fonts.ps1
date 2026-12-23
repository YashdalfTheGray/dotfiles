#Requires -Version 7.7
# Installs Inter and Monaspace Argon NF for the current user from their newest
# GitHub releases. Per-user fonts need no admin rights.

$ErrorActionPreference = 'Stop'
# Invoke-WebRequest's progress bar slows downloads down considerably.
$ProgressPreference = 'SilentlyContinue'

$FontDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
$FontKey = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'

# Asset picks the release zip; Files picks the faces inside it. Inter's static
# TTFs skip Inter Display, and Monaspace Argon NF skips the Wide and SemiWide
# widths.
$Fonts = @(
	@{ Repo = 'rsms/inter'; Asset = '^Inter-[\d.]+\.zip$'; Files = '^Inter-[A-Za-z]+\.ttf$' }
	@{ Repo = 'githubnext/monaspace'; Asset = '^monaspace-nerdfonts-v[\d.]+\.zip$'; Files = '^MonaspaceArgonNF-(?!(Semi)?Wide)[A-Za-z]+\.otf$' }
)

New-Item -ItemType Directory -Force $FontDir | Out-Null
if (-not (Test-Path $FontKey)) {
	New-Item -Force $FontKey | Out-Null
}

$TempDir = Join-Path ([IO.Path]::GetTempPath()) "install-fonts-$([guid]::NewGuid().ToString('N'))"
New-Item -ItemType Directory $TempDir | Out-Null
$Locked = @()
try {
	foreach ($Font in $Fonts) {
		$Release = Invoke-RestMethod "https://api.github.com/repos/$($Font.Repo)/releases/latest"
		$Asset = $Release.assets | Where-Object name -Match $Font.Asset | Select-Object -First 1
		if (-not $Asset) {
			throw "$($Font.Repo) $($Release.tag_name) has no asset matching $($Font.Asset)"
		}
		Write-Host "==> $($Font.Repo) $($Release.tag_name)"

		$Zip = Join-Path $TempDir $Asset.name
		Invoke-WebRequest $Asset.browser_download_url -OutFile $Zip
		$Extracted = Join-Path $TempDir $Asset.name.Replace('.zip', '')
		Expand-Archive $Zip -DestinationPath $Extracted

		$Files = Get-ChildItem $Extracted -Recurse -File | Where-Object Name -Match $Font.Files
		if (-not $Files) {
			throw "$($Asset.name) has no files matching $($Font.Files)"
		}
		foreach ($File in $Files) {
			$Target = Join-Path $FontDir $File.Name
			if ((Test-Path $Target) -and (Get-FileHash $Target).Hash -eq (Get-FileHash $File.FullName).Hash) {
				continue
			}
			try {
				Copy-Item $File.FullName $Target -Force
			} catch [System.IO.IOException] {
				# Windows keeps loaded fonts open, so a changed face can't be
				# replaced until nothing is using it.
				$Locked += $File.Name
				continue
			}
			$Type = if ($File.Extension -eq '.otf') { 'OpenType' } else { 'TrueType' }
			Set-ItemProperty -Path $FontKey -Name "$($File.BaseName) ($Type)" -Value $Target
		}
		Write-Host "    $($Files.Count) faces in $FontDir"
	}
} finally {
	Remove-Item -Recurse -Force $TempDir -ErrorAction SilentlyContinue
}

if ($Locked) {
	throw "These fonts are in use and weren't replaced; sign out, sign back in, and rerun: $($Locked -join ', ')"
}
Write-Host '==> Done. Apps that were already open pick up new fonts after you sign out and back in.'
