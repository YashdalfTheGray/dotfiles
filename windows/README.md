# Windows Setup

Just Tern for now. The rest of the Windows setup will land here as it gets figured out.

## Dotfiles Included

The folders under `windows/` mirror where the files go, the same way `linux/` mirrors `$HOME`.

| Source in repo | Destination | Notes |
| --- | --- | --- |
| `windows/AppData/Roaming/Tern/` | `%APPDATA%\Tern\` | Tern `settings.json` + custom `themes/prism.css`. The theme is identical to `linux/.config/tern/themes/prism.css`; the settings differ from Linux (widgets, opacity, no blur) |

## Tern

[Tern](https://stencil.so/tern) is a native terminal from Stencil whose sessions live in a per-user daemon, so they outlive the window.

### Install

Run the official installer in PowerShell. You don't need an admin shell for it.

```powershell
irm https://stencil.so/tern.ps1 | iex
```

The script picks the x64 or ARM64 build, checks the download against the release's signed manifest, and then runs Tern's installer silently for the current user. That puts Tern in `%LOCALAPPDATA%\Programs\Tern`, adds a Start menu entry, puts the `tern` command on your user `PATH`, and registers it in Add/Remove Programs. Tern updates itself after that, so you won't need to run the script again.

If you'd rather click through a regular installer, download the `.exe` from [stencil.so/tern](https://stencil.so/tern) instead. It installs to the same place.

### Configure

Tern keeps its config in `%APPDATA%\Tern`, which is the Windows equivalent of `~/.config/tern`. From the repo root, copy the config over:

```powershell
New-Item -ItemType Directory -Force "$env:APPDATA\Tern" | Out-Null
Copy-Item -Recurse -Force windows\AppData\Roaming\Tern\* "$env:APPDATA\Tern\"
```

Do this before you launch Tern for the first time, or quit and reopen Tern afterward so it picks up the settings.

**Note** - `settings.json` expects the `Monaspace Argon NF` and `Inter` fonts to be installed. Font setup for Windows isn't covered here yet.

### Uninstall

The same script can remove Tern. Your settings, sessions, and other data stay in `%APPDATA%\Tern` and `%LOCALAPPDATA%\Tern`.

```powershell
& ([scriptblock]::Create((irm https://stencil.so/tern.ps1))) -Uninstall
```

## Resources

- [Tern](https://stencil.so/tern) - downloads for every platform
- [stencil-hq/tern](https://github.com/stencil-hq/tern) - source, README, and the [`install.ps1`](https://github.com/stencil-hq/tern/blob/main/install.ps1) installer script
- [Tern docs](https://docs.stencil.so/tern/)
