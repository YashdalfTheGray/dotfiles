#!/usr/bin/env bash
set -euo pipefail

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

sudo apt update
sudo apt install -y ca-certificates curl gnupg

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

echo "==> Installing 1Password, 1Password CLI, and VS Code..."
sudo apt update
sudo apt install -y 1password 1password-cli code

echo "==> Done! Still download manually from their web pages:"
echo "  - Claude Desktop (.deb): https://claude.ai/download"
echo "  - Codex / ChatGPT Desktop (.deb): OpenAI Linux download"
echo "  - Tern beta tarball: https://build.stencil.so/tern"
