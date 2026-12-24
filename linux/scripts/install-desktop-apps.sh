#!/usr/bin/env bash
set -euo pipefail

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

sudo apt update
sudo apt install -y ca-certificates curl gnupg openssl

echo "==> Installing Google Chrome..."
curl -fsSL "https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb" -o "$TMP_DIR/google-chrome.deb"
sudo apt install -y "$TMP_DIR/google-chrome.deb"

echo "==> Adding 1Password official apt repo..."
curl -sS https://downloads.1password.com/linux/keys/1password.asc \
  | sudo gpg --dearmor --yes --output /usr/share/keyrings/1password-archive-keyring.gpg
echo 'deb [arch=amd64 signed-by=/usr/share/keyrings/1password-archive-keyring.gpg] https://downloads.1password.com/linux/debian/amd64 stable main' \
  | sudo tee /etc/apt/sources.list.d/1password.list >/dev/null
sudo mkdir -p /etc/debsig/policies/AC2D62742012EA22/ /usr/share/debsig/keyrings/AC2D62742012EA22
curl -sS https://downloads.1password.com/linux/debian/debsig/1password.pol \
  | sudo tee /etc/debsig/policies/AC2D62742012EA22/1password.pol >/dev/null
curl -sS https://downloads.1password.com/linux/keys/1password.asc \
  | sudo gpg --dearmor --yes --output /usr/share/debsig/keyrings/AC2D62742012EA22/debsig.gpg

echo "==> Adding Microsoft VS Code official apt repo..."
curl -sSL https://packages.microsoft.com/keys/microsoft.asc \
  | sudo gpg --dearmor --yes --output /usr/share/keyrings/microsoft.gpg
cat <<'EOF' | sudo tee /etc/apt/sources.list.d/vscode.sources >/dev/null
Types: deb
URIs: https://packages.microsoft.com/repos/code
Suites: stable
Components: main
Architectures: amd64,arm64,armhf
Signed-By: /usr/share/keyrings/microsoft.gpg
EOF

echo "==> Adding Proton VPN official apt repo..."
# Pinned with Proton's published checksum, from https://protonvpn.com/support/linux-vpn-debian-ubuntu
PROTON_RELEASE=protonvpn-stable-release_1.0.10_all.deb
curl -fsSL "https://repo.protonvpn.com/debian/dists/stable/main/binary-all/$PROTON_RELEASE" -o "$TMP_DIR/$PROTON_RELEASE"
echo "c8a9fffb4ebdd63db08ce7f11c9b0ac394064ae6a210feb9ab63a0f7d8d060a7  $TMP_DIR/$PROTON_RELEASE" | sha256sum --check -
sudo apt install -y "$TMP_DIR/$PROTON_RELEASE"

echo "==> Installing 1Password, 1Password CLI, VS Code, and Proton VPN (GUI app + protonvpn CLI)..."
sudo apt update
sudo apt install -y 1password 1password-cli code proton-vpn-gnome-desktop

echo "==> Installing Tern..."
curl -fsSL https://stencil.so/tern.sh | sh

echo "==> Done! Still download manually from their web pages:"
echo "  - Claude Desktop (.deb): https://claude.ai/download"
echo "  - Codex / ChatGPT Desktop (.deb): OpenAI Linux download"
