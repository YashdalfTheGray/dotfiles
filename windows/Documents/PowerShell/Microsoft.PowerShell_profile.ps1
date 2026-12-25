oh-my-posh init pwsh --config dracula | Invoke-Expression
# Keep mise after Oh My Posh, since it wraps whatever prompt is already defined.
mise activate pwsh | Out-String | Invoke-Expression
