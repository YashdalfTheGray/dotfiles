oh-my-posh init pwsh --config dracula | Invoke-Expression
# Keep mise after Oh My Posh, since it wraps whatever prompt is already defined.
mise activate pwsh | Out-String | Invoke-Expression

# Aliases, ported from linux/.zshrc. PowerShell aliases can't take arguments of
# their own, so anything with flags is a function instead.
Set-Alias c Clear-Host
Set-Alias pbcopy Set-Clipboard
Set-Alias pbpaste Get-Clipboard

if (Get-Command eza -ErrorAction Ignore) {
	# Linux also passes -H and -S, but eza has no such columns on Windows.
	function l { eza -abhl @args }
	function llg { eza -abhl --git --icons=auto @args }
	function t { eza --tree @args }
} else {
	function l { Get-ChildItem -Force @args }
	function llg { Get-ChildItem -Force @args }
	function t { tree.com @args /F }
}

function pwshconfig { code $PROFILE }
# A new shell rather than `. $PROFILE`, which would only load into this
# function's own scope.
function reload { pwsh -NoLogo; exit }
Set-Alias sourcream reload

function qr([Parameter(Mandatory)][string]$Url) {
	curl.exe --fail --silent --show-error "https://qrenco.de/$([uri]::EscapeDataString($Url))"
}

function unixnow { [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() }
Set-Alias now-in-unix unixnow
