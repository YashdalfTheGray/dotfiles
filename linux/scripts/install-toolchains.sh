#!/usr/bin/env bash
set -euo pipefail

echo "==> Installing mise + Node LTS..."
curl -fsSL https://mise.run | sh
export PATH="$HOME/.local/bin:$PATH"
"$HOME/.local/bin/mise" use --global node@lts

echo "==> Installing uv..."
curl -LsSf https://astral.sh/uv/install.sh | sh

echo "==> Installing rustup (Rust toolchain)..."
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path

echo "==> Installing rbenv + ruby-build..."
if [[ ! -d "$HOME/.rbenv" ]]; then
  git clone --depth=1 https://github.com/rbenv/rbenv.git "$HOME/.rbenv"
fi
mkdir -p "$HOME/.rbenv/plugins"
if [[ ! -d "$HOME/.rbenv/plugins/ruby-build" ]]; then
  git clone --depth=1 https://github.com/rbenv/ruby-build.git "$HOME/.rbenv/plugins/ruby-build"
fi

echo "==> Installing latest stable Go from go.dev (official tarball -> /usr/local/go)..."
GO_VERSION="$(curl -fsSL 'https://go.dev/VERSION?m=text' | head -n 1)"
GO_TARBALL="${GO_VERSION}.linux-amd64.tar.gz"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
curl -fsSL "https://go.dev/dl/${GO_TARBALL}" -o "$TMP_DIR/$GO_TARBALL"
sudo rm -rf /usr/local/go
sudo tar -C /usr/local -xzf "$TMP_DIR/$GO_TARBALL"

echo "==> Installing AI coding CLIs (Codex, Claude Code, Antigravity CLI)..."
curl -fsSL https://chatgpt.com/codex/install.sh | sh
curl -fsSL https://claude.ai/install.sh | bash
curl -fsSL https://antigravity.google/cli/install.sh | bash

echo "==> Done! Open a new shell (or run 'exec zsh') to pick up all toolchains."
