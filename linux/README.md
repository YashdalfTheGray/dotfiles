# Linux (Ubuntu 26.04 LTS) Setup

Reproducible workstation setup for Ubuntu 26.04 LTS (tested on Framework Laptop 13), ported from `work/` (macOS) with Ghostty replacing iTerm2.

## Automated Setup

Run these scripts from the repo root (or `linux/`):

```bash
chmod +x linux/scripts/*.sh

# 1. Core apt packages + snaps (ghostty, antigravity)
./linux/scripts/install-packages.sh

# 2. Third-party desktop apps (Google Chrome, 1Password + CLI, VS Code, Tern)
./linux/scripts/install-desktop-apps.sh

# 3. Fonts: Inter v4.1 + Monaspace Nerd Fonts v1.400
./linux/scripts/install-fonts.sh

# 4. GNOME Shell extensions (Auto Move Windows, Blur my Shell, Just Perfection, Deperto, Top Bar Organizer)
./linux/scripts/install-gnome-extensions.sh

# 5. GNOME Tweaks, Caps Lock -> Super, 3 fixed workspaces, dock, & extension dconf settings
./linux/scripts/apply-gnome-settings.sh

# 6. 1Password SSH agent config + per-machine Git commit signing key
./linux/scripts/setup-git-ssh.sh "Your Name" "your@email.com"

# 7. Dev toolchains & AI CLIs: mise + Node LTS, uv, rustup, rbenv + ruby-build, official Go, Codex, Claude Code, Antigravity CLI
./linux/scripts/install-toolchains.sh

# 8. Cloud & infra: Docker Engine (+ Compose/Buildx), Terraform, Tailscale, AWS CLI v2 + Session Manager plugin
./linux/scripts/install-cloud-tools.sh
```

> **Note:** After running `apply-gnome-settings.sh`, **log out and log back in** once so GNOME Wayland activates `caps:super` (Caps Lock → Super).

---

## Runbooks

For fixing a machine rather than setting one up, see the [runbooks](runbooks/README.md). They cover figuring out why a machine won't boot, checking whether an SSD can still be trusted, and building a recovery partition inside the machine.

---

## Dotfiles Included

Everything under `linux/` mirrors `$HOME`, so `linux/.config/tern/` goes to `~/.config/tern/`. The one exception is `linux/system/`, which mirrors `/` instead. Those files are owned by root and need `sudo` to install, so they live under their own prefix where they can't be mistaken for files you copy into your home directory. They're listed separately below.

Copy these into `$HOME`:

| Source in repo | Destination | Notes |
| --- | --- | --- |
| `linux/.config/ghostty/config.ghostty` & `gtk.css` | `~/.config/ghostty/` | Converted from `work/itermsettings/` (Prism theme + Monaspace Argon NF + ligatures + GTK CSS) |
| `linux/.config/tern/` | `~/.config/tern/` | Tern `settings.json` + custom `themes/prism.css` |
| `linux/.omp/agent/` | `~/.omp/agent/` | `omp` `config.yml`, `AGENTS.md`, `RULES.md`, `mcp.json` (read-only Cloudflare MCP server, see step 8), `prompts/`, `agents/`, and the `investigate` and `debug` skills in `skills/` |
| `linux/bin/install-tarball` | `~/bin/install-tarball` | Installs tarball/zip apps into `~/.local/opt` with a `~/.local/bin` link, desktop entry, and icon; `update`, `remove`, and an AppArmor `sandbox` command for Electron apps. Run `install-tarball help` for usage |
| `linux/bin/game-touchpad` | `~/bin/game-touchpad` | Turns off GNOME's touchpad disable-while-typing only while a game from the games list is running, then restores it |
| `linux/.config/game-touchpad/games` | `~/.config/game-touchpad/games` | Process names `game-touchpad` watches for, one per line (Proton games use their `.exe` name) |
| `linux/.config/systemd/user/game-touchpad.service` | `~/.config/systemd/user/` | Runs `game-touchpad` with the desktop session. See step 10 |
| `linux/bin/display-font-smoothing` | `~/bin/display-font-smoothing` | Sets font antialiasing to grayscale while the laptop panel is on and to subpixel (`rgba`) when only external monitors are lit |
| `linux/.config/systemd/user/display-font-smoothing.service` | `~/.config/systemd/user/` | Runs `display-font-smoothing` with the desktop session. See step 10 |
| `linux/.var/app/com.github.wwmm.easyeffects/data/easyeffects/input/mic-cleanup.json` | same path under `~` | EasyEffects mic preset: DeepFilterNet noise removal, then a compressor and a limiter. See step 11 |
| `linux/.var/app/com.github.wwmm.easyeffects/data/easyeffects/output/` & `irs/` | same paths under `~` | Framework's official FW13 speaker preset (`fw13-easy-effects.json` plus its impulse response) and an empty `flat` preset, from [FrameworkComputer/linux-docs](https://github.com/FrameworkComputer/linux-docs/tree/main/easy-effects) at `e5289ec` |
| `linux/.var/app/com.github.wwmm.easyeffects/data/easyeffects/autoload/output/` | same path under `~` | Loads the speaker preset whenever the built-in speakers (`HiFi__Speaker__sink`, route `Speaker`) are the output |
| `linux/bin/proton-vpn-autoconnect` | `~/bin/proton-vpn-autoconnect` | Connects Proton VPN on any network that isn't home and disconnects it at home. See step 12 |
| `linux/.config/systemd/user/proton-vpn-autoconnect.service` | `~/.config/systemd/user/` | Runs `proton-vpn-autoconnect` with the desktop session. See step 12 |
| `linux/.config/proton-vpn-autoconnect/home-networks.example` | `~/.config/proton-vpn-autoconnect/home-networks` | Your home Wi-Fi names. The real file is gitignored, since SSIDs can be looked up on wardriving maps |
| `linux/.config/autostart/com.github.wwmm.easyeffects.desktop` | `~/.config/autostart/` | Starts EasyEffects hidden in service mode at login so the mic preset applies to every app |
| `linux/.zshrc` | `~/.zshrc` | Ported from `work/.zshrc` for Linux (`wl-copy`/`xclip`, `~/.local/bin`, guarded tool inits) |
| `linux/.tmux.conf` | `~/.tmux.conf` | Ported from `work/.tmux.conf` |
| `linux/.config/nvim/init.vim` | `~/.config/nvim/init.vim` | Ported from `work/.config/nvim/init.vim` (Neovim 0.11.3+) |
| `linux/.claude/` | `~/.claude/` | Claude Code instructions (`CLAUDE.md`), 8 agents, 2 skills, settings |
| `linux/.codex/` | `~/.codex/` | Codex instructions (`AGENTS.md`), 8 agents, 2 skills, `config.toml` |
| `linux/.gemini/config/plugins/personal-setup/` | `~/.gemini/config/plugins/personal-setup/` | Antigravity plugin with split rules (<24 KB each), 8 subagents, 2 skills |

These are retired. They're only here as a record, so don't copy them to a new laptop:

| Source in repo | Replaced by | Notes |
| --- | --- | --- |
| `linux/bin/ambient-kbd-backlight` | Lux Capacitor, see step 15 | Set the keyboard backlight from the ambient light sensor (60% below 10 lux, 30% below 80 lux, off above that), without fading |
| `linux/.config/systemd/user/ambient-kbd-backlight.service` | Lux Capacitor, see step 15 | Ran `ambient-kbd-backlight` with the desktop session |

These install into `/` as root. See step 13 for the commands:

| Source in repo | Destination | Notes |
| --- | --- | --- |
| `linux/system/etc/NetworkManager/dispatcher.d/90-prefer-local-lan` | `/etc/NetworkManager/dispatcher.d/90-prefer-local-lan` | Sends traffic for an approved local subnet straight over the LAN instead of through a Tailscale subnet route. Root `0755` |
| `linux/system/etc/prefer-local-lan.conf.example` | `/etc/prefer-local-lan.conf` | The DHCP domain pattern that decides which networks can be approved. Root `0644`. The real file is gitignored, since it names your sites |

---

## Manual Steps (Human / Interactive)

These steps require browser downloads, account sign-in, interactive prompts, or hardware interaction.

### 1. Third-Party Desktop Apps (`.deb` / External Apt Repos & Snaps)

**Installed via Snap** *(automated in `linux/scripts/install-packages.sh`)*:
* **Ghostty** (`sudo snap install ghostty --classic`)
* **Antigravity** (`sudo snap install antigravity --classic`)
* **Steam** (`sudo snap install steam`)
* **Discord** (`sudo snap install discord`)
* **Slack** (`sudo snap install slack`)

**Installed via Apt / Official `.deb`** *(each adds its own apt repo in `/etc/apt/sources.list.d/`)*:
* **Google Chrome** (`google-chrome-stable`, repo: `https://dl.google.com/linux/chrome-stable/deb/`) — https://www.google.com/chrome/
* **1Password & 1Password CLI** (`1password`, `1password-cli`, repo: `https://downloads.1password.com/linux/debian/amd64`) — https://support.1password.com/install-linux/#debian-or-ubuntu
* **Visual Studio Code** (`code`, repo: `https://packages.microsoft.com/repos/code`) — https://code.visualstudio.com/download
  * *Settings Sync note:* In VS Code 1.150+, make sure you are in a full **Editor Window** (not the stripped-down Agents Window; press `Ctrl+Shift+N` or run `code -n`), then open **Gear → Backup and Sync Settings...** and sign in.

### 2. GNOME Shell Extensions
Automated by `./linux/scripts/install-gnome-extensions.sh` (or install via **Extension Manager → Browse**):

| Extension | UUID | Purpose |
| --- | --- | --- |
| **Auto Move Windows** | `auto-move-windows@gnome-shell-extensions.gcampax.github.com` | Keeps Dev apps on Workspace 1, Chrome on Workspace 2 |
| **Blur my Shell** | `blur-my-shell@aunetx` | Translucent/blurred top panel and Ubuntu Dock |
| **Just Perfection** | `just-perfection-desktop@just-perfection` | GNOME UI polish & spacing |
| **Deperto** | `deperto@dennisguim.com` | Smooth desktop zoom via scroll |
| **Top Bar Organizer** | `top-bar-organizer@julian.gse.jsts.xyz` | Fixed order for top bar icons, including tray icons like Tern and Tailscale |
| **Lux Capacitor** *(not in the script, see step 15)* | `lux-capacitor@extensions` | Fades the screen and keyboard backlight with the room light |
| **Date Menu Formatter** *(optional)* | — | Custom `yyyy/MM/dd HH:mm` format in the top bar |

After installing the extensions, run `./linux/scripts/apply-gnome-settings.sh` (or `dconf load /org/gnome/shell/extensions/ < linux/dconf/gnome-extensions.ini`) to restore all extension rules and sliders.

* **Note** - The top bar icon order lives in the `[top-bar-organizer]` section of `linux/dconf/gnome-extensions.ini`. After you rearrange icons in its settings, run `dconf dump /org/gnome/shell/extensions/top-bar-organizer/` and paste the keys over that section so the next machine gets the same order.

### 3. Framework Laptop 13 Fingerprint Reader
1. Update firmware and reboot if a fingerprint firmware update is installed:
   ```bash
   sudo fwupdmgr refresh && sudo fwupdmgr update
   ```
2. Enroll your finger in **Settings → System → Users → Fingerprint Login** (or run `fprintd-enroll`).
3. Enable fingerprint auth for `sudo` and system prompts:
   ```bash
   sudo pam-auth-update
   ```
   Check **Fingerprint authentication** (Spacebar), then **Tab → Enter** on **Ok**.
   *(Tip: On a cold boot, type your password once so GNOME Keyring unlocks automatically; use your fingerprint for lock screen and `sudo`.)*

### 4. Oh My Zsh & Zsh Plugins
1. Set `zsh` as your default shell: `chsh -s "$(which zsh)"`
2. Install Oh My Zsh:
   ```bash
   sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
   ```
3. Install the custom plugins referenced in `linux/.zshrc`:
   ```bash
   git clone https://github.com/zsh-users/zsh-autosuggestions "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins/zsh-autosuggestions"
   git clone https://github.com/zdharma-continuum/fast-syntax-highlighting "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins/fast-syntax-highlighting"
   ```
4. Optional CLI tools referenced in `linux/.zshrc` (install via `mise`, `cargo`, or `apt` as needed): `eza`, `zoxide`, `mise`, `rbenv`. *(Ubuntu 26.04 ships Neovim 0.11.6 in `apt`, which satisfies `init.vim`'s `0.11.3+` requirement.)*

### 5. Tern
Automated by `./linux/scripts/install-desktop-apps.sh`. To install only Tern, run
```bash
curl -fsSL https://stencil.so/tern.sh | sh
```
This puts the newest release in `~/.local/share/tern/build`, links it as `~/.local/bin/tern`, and adds Tern to the app menu. Tern updates itself after that.

* **Note** - If you installed Tern by hand from the beta tarball, run `rm -f ~/.local/bin/tern ~/.local/share/applications/tern.desktop` before the installer. This is because the installer only replaces `~/.local/bin/tern` when it's a link, so your shell would keep running the old copy.

### 6. Neovim & tmux Plugin Managers
* **Neovim (`vim-plug`):**
  ```bash
  sh -c 'curl -fLo "${XDG_DATA_HOME:-$HOME/.local/share}"/nvim/site/autoload/plug.vim --create-dirs \
    https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim'
  ```
  Then open `nvim` and run `:PlugInstall`.
* **tmux (`tpm`):**
  ```bash
  git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm
  ```
  Then start `tmux` and press `Ctrl-b` + `I` to install plugins.

### 7. 1Password SSH Agent, `federator`, & Per-Machine Git Signing Key
* **Build `federator` into `~/bin/`** *(requires Go)*:
  ```bash
  git clone https://github.com/YashdalfTheGray/federator.git ~/git-yash/federator
  (cd ~/git-yash/federator && make)
  mkdir -p ~/bin && cp ~/git-yash/federator/federator ~/bin/federator && chmod +x ~/bin/federator
  ```
  Then configure `~/.aws/credentials` (base profile) and `~/.aws/config` (`credential_process = /home/$USER/bin/federator creds ... --awscli`).
* **Passwordless SSH via 1Password:**
  1. In 1Password: **Settings → Developer → Use the SSH agent** (and **Security → Unlock using system authentication** for fingerprint unlock).
  2. Save your SSH key as an **SSH Key** item in your Private vault.
  3. Add to `~/.ssh/config`:
     ```sshconfig
     Host *
       IdentityAgent ~/.1password/agent.sock
     ```
* **Per-machine Git commit signing (automated by `./linux/scripts/setup-git-ssh.sh`):**
  Generates `~/.ssh/git_signing` (Ed25519, labeled with `$(hostname)`), sets `gpg.format=ssh`, `commit.gpgsign=true`, `tag.gpgsign=true`, and prints `~/.ssh/git_signing.pub`. Upload that `.pub` key to **GitHub → Settings → SSH and GPG keys → New SSH key** with **Key type: Signing Key** and the machine hostname as the title. *(Works independently of whether you use HTTPS or SSH for git remotes.)*

### 8. Read-Only Cloudflare Token for Agents
`~/.omp/agent/mcp.json` connects omp to Cloudflare's MCP server with a read-only API token. The token is not in this repo. omp reads it from `~/.config/cloudflare/readonly-token` each time it connects, and leaves the server out of the session if the file is missing.

* **Token:** stored in 1Password as `op://Private/Cloudflare/API Token - agent-readonly`. It has only Read permissions, including **User → User Details → Read**, which the MCP server needs to identify the account.
* **Copy it to the machine** from any computer with the 1Password CLI. The token never shows on screen or in shell history:
  ```bash
  op read 'op://Private/Cloudflare/API Token - agent-readonly' \
    | ssh <machine> 'umask 077 && mkdir -p ~/.config/cloudflare && cat > ~/.config/cloudflare/readonly-token'
  ```
  On the machine itself, run `op read ... > ~/.config/cloudflare/readonly-token` under `umask 077` instead.
* Run the same command again after you rotate the token. `mcp.json` does not change.
* Agents must not use the `cf` CLI or Wrangler. The `cf` CLI is for your own writes. See "Cloudflare access" in `AGENTS.md`.

### 9. Tailscale Login & Tray Icon
`./linux/scripts/install-cloud-tools.sh` installs `tailscale` from Tailscale's official apt repo (`https://pkgs.tailscale.com/stable/ubuntu`, added as `/etc/apt/sources.list.d/tailscale.sources`), and the `tailscaled` service starts on its own. Joining your tailnet needs a browser, so that part is manual:

```bash
sudo tailscale up --operator=$USER
```

It prints a login URL; open it and sign in. `--operator=$USER` lets you run `tailscale` commands afterwards without `sudo`. Run `tailscale status` to confirm the machine shows up.

* **Top bar icon:** the script also runs `tailscale configure systray --enable-startup=freedesktop`, which adds a login autostart entry for Tailscale's own tray app (`tailscale systray`, in beta). It shows in the GNOME top bar through Ubuntu's built-in AppIndicator extension (`ubuntu-appindicators@ubuntu.com`, enabled by default), with connect/disconnect, exit nodes, and account switching. It needs the `--operator=$USER` from the login step. To show it without logging out, run `tailscale systray &disown`.
* **Note** - Don't use `--enable-startup=systemd` instead. Its user unit can start before the GNOME session bus is up and exit, so the icon never appears ([tailscale/tailscale#20311](https://github.com/tailscale/tailscale/issues/20311)).

### 10. Session Watchers (Touchpad, Fonts)
These are small shell loops that GNOME doesn't have settings for. Each one runs as a systemd user service tied to the desktop session. After copying the scripts into `~/bin` and the units into `~/.config/systemd/user/`, enable them with

```bash
systemctl --user daemon-reload
systemctl --user enable --now game-touchpad.service display-font-smoothing.service
```

* **`game-touchpad`** checks every 2 seconds for a process from `~/.config/game-touchpad/games`. While one is running, it turns off touchpad disable-while-typing. When the game exits, it puts back the previous value. To add a game, start it and run `pgrep -l <part of the name>`, then add that name to the file. You don't need to restart anything.
* **`display-font-smoothing`** reacts to Mutter's `MonitorsChanged` signal (plugging in a monitor, closing the lid, changing Settings → Displays). It reads `/sys/class/drm/*/enabled` to check whether the built-in panel (`eDP`) is lit. Subpixel antialiasing only kicks in once the panel is off, since it fringes on the laptop panel.
* Check what they're doing with `journalctl --user -u game-touchpad -u display-font-smoothing -f`.

### 11. Mic Cleanup & Audio Patch Bay (EasyEffects + qpwgraph)
`./linux/scripts/install-packages.sh` installs both from Flathub. EasyEffects puts a virtual `Easy Effects Source` in front of the default mic, so anything recording from the default input gets the cleaned-up audio.

1. Copy the EasyEffects presets, impulse response, autoload rule, and autostart entry into place (see the table above).
1. Run `./linux/scripts/apply-easyeffects-settings.sh`. It turns on the `flat` fallback so the speaker EQ doesn't follow you onto headphones, HDMI, or Bluetooth, then starts EasyEffects in the background and loads `mic-cleanup`. EasyEffects remembers both across restarts, so you only do this once.

1. Open **qpwgraph** to see the whole PipeWire graph and drag cables between apps and devices, for example to route one app's output into another app's input.

* **Note** - EasyEffects processes whatever mic is the default input. On this laptop that's the headset jack's mic, not the built-in digital mic, unless you switch it in Settings → Sound.
* **Speakers:** the autoload rule is tied to this laptop's device name. On a different machine, pick the speakers in EasyEffects' Output page and set the autoload preset there instead.

### 12. Proton VPN Away From Home
`./linux/scripts/install-desktop-apps.sh` adds Proton's apt repo (checksum-pinned) and installs `proton-vpn-gnome-desktop`, which includes both the GUI app and the `protonvpn` CLI. They can't run at the same time, and the watcher uses the CLI, so leave the GUI app closed.

1. Sign in once with `protonvpn signin <username>`. It asks for your password and keeps the session in your keyring.
1. Copy `home-networks.example` to `~/.config/proton-vpn-autoconnect/home-networks` and list your home Wi-Fi names, one per line. Case doesn't matter.
1. Enable the watcher with `systemctl --user enable --now proton-vpn-autoconnect.service`.

* A network only counts as home if it's on your list **and** uses a Wi-Fi password or certificates (WPA/WPA2/WPA3). An open or OWE network that borrows a home name still gets the VPN. Wired connections always count as away.
* It only acts when you move between home and away, so connecting or disconnecting by hand sticks until you change networks. On a public network it waits for full connectivity first, so captive portal sign-in pages still work. Failed connects retry with backoff (30 seconds, up to 5 minutes).
* **Note** - This is autoconnect, not leak protection. Traffic goes out normally before you log in, while the VPN is connecting, behind a captive portal, and if the tunnel drops. Turn on Proton's kill switch (`protonvpn config`) if you need that, and expect it to get in the way of captive portals.
* Check what it's doing with `journalctl --user -u proton-vpn-autoconnect -f`.

### 13. Prefer the Local Network Over Tailscale Subnet Routes
When a Tailscale subnet router advertises the same subnet you're sitting on, Tailscale's routing table wins and traffic to machines in the next room takes a trip through the tailnet. `90-prefer-local-lan` fixes that per network. When it finds a private subnet that's both directly connected and advertised over Tailscale, it asks you once on the desktop whether to use the local network for it. If you approve, it adds an `ip rule` at priority 2500 that looks the subnet up in the main table first.

A network can only be approved when the domain name its DHCP server hands out matches `domain_pattern` in `/etc/prefer-local-lan.conf`. Each approval remembers the domain, subnet, gateway, and DHCP server, and all four have to match again before the rule comes back. The prompt warns you about this too: DHCP details can be imitated, so only approve networks you recognize.

The script ties itself together with three triggers:

* NetworkManager runs it as a dispatcher script whenever a connection goes up or down or its DHCP lease changes.
* A root timer, `prefer-local-lan.timer`, rechecks every 30 seconds. This is because Tailscale can change its routes without NetworkManager noticing.
* A user service, `prefer-local-lan-prompt.service`, runs with your desktop session and shows the approval prompt. Approving goes through `pkexec`, so you'll get a password or fingerprint prompt.

`setup` writes those units itself, so they're not in the repo. To install it on a new laptop, run these from the repo root:

1. Install the prompt dependencies with `sudo apt install zenity pkexec`. `install-packages.sh` already does this through `apt-packages.txt`.
1. Create the config from the example, then set your own pattern in it:
   ```bash
   sudo install -o root -g root -m 0644 linux/system/etc/prefer-local-lan.conf.example /etc/prefer-local-lan.conf
   sudoedit /etc/prefer-local-lan.conf
   ```
   `domain_pattern` is a Python regular expression that has to match the whole DHCP domain name, for example `home\.internal` to match only `home.internal`, the domain the runbooks use. Run `nmcli -g DHCP4.OPTION device show <wifi-device> | tr '|' '\n' | grep domain_name` while you're on one of your networks to see the domain it hands out. A network that doesn't hand out a domain never qualifies. The file has to be a regular file owned by root and not writable by anyone else, because it decides which networks can skip Tailscale. If it's missing, unsafe, or doesn't have exactly one non-empty `domain_pattern` line with a valid pattern, no network qualifies and the script removes the rules it added, including when you run `approve` or `seed`.
1. Install the script:
   ```bash
   D=/etc/NetworkManager/dispatcher.d/90-prefer-local-lan
   sudo install -o root -g root -m 0755 linux/system/etc/NetworkManager/dispatcher.d/90-prefer-local-lan "$D"
   ```
1. Create and start the units. Run `setup` once as root for the timer and once as yourself for the prompt:
   ```bash
   sudo "$D" setup
   "$D" setup
   ```
1. Join one of your networks and approve it when the prompt shows up. Approvals are kept in `/var/lib/prefer-local-lan/approved.json`, so you only do this once per network.

To update the script later, install the new copy over the old one and sync. This is all you need as long as the new version writes its `ip rule` lines the same way, which is the usual case. The new copy picks up the rules the old one recorded in `/run/prefer-local-lan/owned.json`.

```bash
D=/etc/NetworkManager/dispatcher.d/90-prefer-local-lan
sudo install -o root -g root -m 0755 linux/system/etc/NetworkManager/dispatcher.d/90-prefer-local-lan "$D"
sudo "$D" sync
```

If a new version changes how it writes its rules, it won't recognize the old ones, since it only removes rules it can find by their exact text. Take them down with the old copy first, and make sure nothing runs the old copy in the meantime. Otherwise a timer run or a DHCP renewal could put them back after `clear`, and they'd be left behind for good.

```bash
D=/etc/NetworkManager/dispatcher.d/90-prefer-local-lan
sudo systemctl stop prefer-local-lan.timer
sudo chmod 0644 "$D"   # neither NetworkManager nor the service can start a non-executable copy
while pgrep -af "$D" | grep -vq " desktop$"; do sleep 1; done
sudo /usr/bin/python3 -I "$D" clear
sudo install -o root -g root -m 0755 linux/system/etc/NetworkManager/dispatcher.d/90-prefer-local-lan "$D"
sudo "$D" sync
sudo systemctl start prefer-local-lan.timer
```

The `while` line waits for any run that had already started to finish on its own. It ignores the desktop prompt, which keeps running the whole time and never touches the rules itself. Don't stop `prefer-local-lan.service` to speed this up: killing a run partway through can leave a rule in place that it hadn't recorded yet, and `clear` can't find that one.

* `ip -4 rule show priority 2500` lists every rule at priority 2500, which is where this script puts its own. Compare it with `/run/prefer-local-lan/owned.json` to see which ones it manages.
* `journalctl -u prefer-local-lan -u NetworkManager-dispatcher` shows the root side, including config file errors. `journalctl --user -u prefer-local-lan-prompt` shows the prompt.
* `sudo "$D" reset` forgets every approval.

### 14. Remote Desktop (Remmina)
`./linux/scripts/install-packages.sh` installs Remmina from Ubuntu's archive through `apt-packages.txt`, along with its RDP plugin. The VNC plugin and `remmina-plugin-secret` come along as recommended packages. The secret plugin saves connection passwords in your GNOME keyring instead of in Remmina's own files.

Your connections aren't in this repo, so recreate them in Remmina on a new laptop. This is because the profiles in `~/.local/share/remmina/` name your machines and refer to saved passwords, and `~/.config/remmina/remmina.pref` holds the key Remmina encrypts passwords with when there's no keyring. Neither belongs in a public repo.

### 15. Auto Brightness (Lux Capacitor)
GNOME 50 changes the screen brightness in visible steps and doesn't adjust the keyboard backlight to the room at all. [Lux Capacitor](https://github.com/EricGetsIT/lux-capacitor) is a GNOME extension that fades both. We install it from a clone instead of with its own installer, since the installer also pulls in webcam packages we don't use.

1. Clone the release we use:
   ```bash
   git clone --branch v0.4.1 https://github.com/EricGetsIT/lux-capacitor.git ~/git-yash/lux-capacitor
   cd ~/git-yash/lux-capacitor
   ```
1. Install the resume hook, then run it once to reset the sensor. This is because the Framework's light sensor can get stuck at 0 lux after a suspend, and the hook reconnects it on every resume.
   ```bash
   sudo bash scripts/install-resume-hook.sh
   sudo /usr/lib/systemd/system-sleep/90-restart-iio-sensor-proxy post
   ```
1. Run `monitor-sensor --light`, shine a light near the webcam, then cover it. The number should move both ways.
1. Copy the extension into place:
   ```bash
   ext=~/.local/share/gnome-shell/extensions/lux-capacitor@extensions
   rm -rf "$ext" && mkdir -p "$ext"
   cp -r lux-capacitor@extensions/. "$ext/"
   glib-compile-schemas "$ext/schemas"
   ```
1. Load the settings by running `./linux/scripts/apply-gnome-settings.sh` from this repo, if you haven't already. They're in the `[lux-capacitor]` section of `linux/dconf/gnome-extensions.ini`: use only the light sensor, light the keyboard at 32 lux and below, and turn it off after 60 seconds without input.
1. Log out and back in, then run `gnome-extensions enable lux-capacitor@extensions`. It turns off GNOME's own automatic brightness for you.

A few things work differently than you might expect:

* The screen brightens almost right away but waits several seconds before it dims, so a passing shadow doesn't do anything.
* Moving the screen slider teaches it the brightness you like at that light level. Turning the screen's **Auto Brightness** off and on again erases everything it learned.
* Changing the keyboard backlight by hand, including with `Fn+Space`, turns keyboard auto off. Turn it back on under the arrow on the **Keyboard** tile in Quick Settings.
* If the screen goes dim and stays there, the sensor is probably stuck. Run the hook by hand with the second command from step 2.

To update, run `git fetch --tags` in the clone, check out the new tag, and repeat the hook and copy steps. Log out and back in afterward. To go back to GNOME's automatic brightness, run `gnome-extensions disable lux-capacitor@extensions`.

**Note** - The extension changes private parts of GNOME Shell, and some of those are already gone from GNOME's development branch. It supports GNOME 50 and 51, so check for a newer release before you upgrade past that. GNOME has also merged [its own screen fade](https://github.com/GNOME/gnome-shell/commit/a3643bce7cdea2ffb6f6df89da3bab08c48a27c5), which wasn't in any release up to 51.2. It doesn't cover the keyboard backlight.
