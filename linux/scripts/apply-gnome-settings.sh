#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "==> Applying GNOME theme, typography, and scaling..."
gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark'
gsettings set org.gnome.desktop.interface accent-color 'blue'
gsettings set org.gnome.desktop.interface gtk-theme 'Yaru-blue-dark'
gsettings set org.gnome.desktop.interface icon-theme 'Yaru-blue-dark'
gsettings set org.gnome.desktop.interface font-name 'Inter 11'
gsettings set org.gnome.desktop.interface document-font-name 'Inter 11'
gsettings set org.gnome.desktop.interface monospace-font-name 'Monaspace Argon NF 11'
gsettings set org.gnome.desktop.interface font-antialiasing 'grayscale'
gsettings set org.gnome.desktop.interface font-hinting 'slight'
gsettings set org.gnome.desktop.interface text-scaling-factor 0.8
gsettings set org.gnome.desktop.interface show-battery-percentage true

echo "==> Mapping Caps Lock -> Super..."
gsettings set org.gnome.desktop.input-sources xkb-options "['caps:super']"

echo "==> Configuring 3 fixed workspaces & disabling auto-maximize..."
gsettings set org.gnome.mutter dynamic-workspaces false
gsettings set org.gnome.mutter auto-maximize false
gsettings set org.gnome.mutter workspaces-only-on-primary false
gsettings set org.gnome.desktop.wm.preferences num-workspaces 3

echo "==> Freeing Super+1..9 from Ubuntu Dock & binding Super+1/2/3 to workspaces..."
gsettings set org.gnome.shell.extensions.dash-to-dock hot-keys false
for i in {1..9}; do
  gsettings set org.gnome.shell.keybindings "switch-to-application-$i" "[]"
done
for i in 1 2 3; do
  gsettings set org.gnome.desktop.wm.keybindings "switch-to-workspace-$i" "['<Super>$i']"
  gsettings set org.gnome.desktop.wm.keybindings "move-to-workspace-$i" "['<Super><Shift>$i']"
done

echo "==> Loading GNOME Shell extension dconf settings..."
dconf load /org/gnome/shell/extensions/ < "$SCRIPT_DIR/../dconf/gnome-extensions.ini"

echo "==> Done! Log out and log back in if Caps Lock -> Super does not activate immediately."
