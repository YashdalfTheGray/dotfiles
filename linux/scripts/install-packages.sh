#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APT_LIST="$SCRIPT_DIR/../apt-packages.txt"

echo "==> Installing apt packages..."
PACKAGES=$(grep -vE '^\s*(#|$)' "$APT_LIST")
sudo apt update
# shellcheck disable=SC2086
sudo apt install -y $PACKAGES

echo "==> Installing snaps..."
sudo snap install ghostty --classic
sudo snap install antigravity --classic
sudo snap install steam
sudo snap install discord
sudo snap install slack

echo "==> Installing flatpaks..."
sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
sudo flatpak install -y --noninteractive flathub \
  io.github.kolunmi.Bazaar \
  com.bambulab.BambuStudio \
  org.rncbc.qpwgraph \
  com.github.wwmm.easyeffects \
  org.gnome.Snapshot

echo "==> Done! See linux/README.md for third-party apt repos (1Password, Chrome, VS Code, Claude Desktop, ChatGPT)."
