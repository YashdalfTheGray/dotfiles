# Windows Setup

Mostly a client machine: a nice shell, a nice terminal, and the fonts to go with them.

This sets up PowerShell 7, Git, [Oh My Posh](https://ohmyposh.dev/), [Tern](https://stencil.so/tern), [eza](https://github.com/eza-community/eza), Node.js through [mise](https://mise.jdx.dev/), and the Inter and Monaspace Argon NF fonts. Everything installs at its newest version, nothing is pinned. There's no Git config here since this machine is primarily used to connect to other ones.

## Setup

Each step builds on the one before it, so go in order.

### 1. Install PowerShell 7

Windows only ships with Windows PowerShell 5.1, and the scripts here need PowerShell 7.7 or newer. Open the built-in PowerShell and run

```powershell
winget install --id Microsoft.PowerShell --exact --source winget
```

If PowerShell 7 is already installed, this upgrades it. Once it's done, close that window and open **PowerShell 7** from the Start menu. Use it for everything below.

### 2. Install Git

In PowerShell 7, run

```powershell
winget install --id Git.Git --exact --source winget
```

You may see an admin prompt. Once it's done, open a new PowerShell 7 window so that `git` is on your `PATH`.

### 3. Clone this repo

```powershell
git clone https://github.com/YashdalfTheGray/dotfiles.git "$HOME\dotfiles"
Set-Location "$HOME\dotfiles"
```

### 4. Run the scripts

These install everything else. Run them from the repo root.

```powershell
# 1. Oh My Posh, eza, and Tern
.\windows\scripts\install-packages.ps1

# 2. Fonts: Inter + Monaspace Argon NF, for the current user
.\windows\scripts\install-fonts.ps1

# 3. Dev toolchains: mise + the newest Node.js
.\windows\scripts\install-toolchains.ps1
```

They are all safe to run again when you want newer versions.

**Note** - If you have an older Oh My Posh that came with a classic installer (14.x, for example), run `winget uninstall --id JanDeDobbeleer.OhMyPosh` before the first script. This is because newer versions ship as an MSIX package, and winget may not upgrade from one kind of installer to the other.

### 5. Copy the dotfiles

This overwrites your existing PowerShell profile and Tern settings, so back those up first if you want to keep them.

```powershell
New-Item -ItemType Directory -Force (Split-Path $PROFILE), "$env:APPDATA\Tern" | Out-Null
Copy-Item -Force windows\Documents\PowerShell\Microsoft.PowerShell_profile.ps1 $PROFILE
Copy-Item -Recurse -Force windows\AppData\Roaming\Tern\* "$env:APPDATA\Tern\"
```

Then sign out and back in so that everything picks up the new fonts and `PATH`, and open Tern from the Start menu. Run `node -v` and `npm -v` to check that Node.js is there.

## Node.js and Other Tools

We use mise here since the Linux, macOS, and work setups already use it, so the commands are the same everywhere. Some examples are listed below.

| Command | What it does |
| --- | --- |
| `mise use --global node@latest` | Installs the newest Node.js release and makes it the default |
| `mise use node@24` | Uses Node.js 24 in the current project and saves that to its `mise.toml` |
| `mise ls` | Lists the tools you have installed |
| `mise registry` | Lists the other tools mise can install, like Python, Go, and Terraform |

**Note** - If you already have Node.js from the nodejs.org installer, uninstall it from Windows Settings so that you don't end up with two copies.

## Dotfiles Included

The folders under `windows/` mirror where the files go, the same way `linux/` mirrors `$HOME`.

| Source in repo | Destination | Notes |
| --- | --- | --- |
| `windows/Documents/PowerShell/Microsoft.PowerShell_profile.ps1` | `$PROFILE` | Starts Oh My Posh with the `dracula` theme, then mise, and adds the aliases below. The theme is downloaded the first time a shell starts and cached after that, so the first start needs internet access |
| `windows/AppData/Roaming/Tern/` | `%APPDATA%\Tern\` | Tern `settings.json` + custom `themes/prism.css`. The theme is identical to `linux/.config/tern/themes/prism.css`; the settings differ from Linux (widgets, opacity, no blur) |

## Aliases

These come from the PowerShell profile and match the ones in `linux/.zshrc` where that makes sense. If `eza` isn't installed, `l`, `llg`, and `t` fall back to what comes with Windows. There's no `reload` here since Windows can't replace a running shell the way `exec zsh` does, so open a new tab after changing the profile.

| Alias | What it does |
| --- | --- |
| `l` | Lists everything in a folder with `eza`, including hidden files |
| `llg` | Same as `l`, plus icons and Git status |
| `t` | Shows a folder as a tree with `eza`. `t -L 2` stops after two levels |
| `c` | Clears the screen |
| `pbcopy`, `pbpaste` | Copies piped text to the clipboard, and prints what's on it |
| `pwshconfig` | Opens the PowerShell profile in VS Code |
| `qr <url>` | Prints a QR code for a URL |
| `unixnow`, `now-in-unix` | Prints the current Unix time in milliseconds |

## Updating

Tern updates itself. For PowerShell and Git, rerun the `winget` commands from steps 1 and 2. For Oh My Posh, eza, the fonts, mise, and Node.js, run `git pull` and rerun the scripts.

## Uninstalling Tern

Tern's install script can also remove it. Your settings, sessions, and other data stay in `%APPDATA%\Tern` and `%LOCALAPPDATA%\Tern`.

```powershell
& ([scriptblock]::Create((irm https://stencil.so/tern.ps1))) -Uninstall
```

## Resources

- [Oh My Posh on Windows](https://ohmyposh.dev/docs/installation/windows)
- [Tern docs](https://docs.stencil.so/tern/)
- [stencil-hq/tern](https://github.com/stencil-hq/tern) - source and the [`install.ps1`](https://github.com/stencil-hq/tern/blob/main/install.ps1) installer script
- [mise on Windows](https://mise.jdx.dev/installing-mise.html#windows)
- [Inter](https://github.com/rsms/inter)
- [Monaspace](https://github.com/githubnext/monaspace)
