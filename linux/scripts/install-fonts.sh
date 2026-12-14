#!/usr/bin/env bash
set -euo pipefail

FONT_DIR="$HOME/.local/share/fonts"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

mkdir -p "$FONT_DIR/inter" "$FONT_DIR/monaspace-nerdfonts"

echo "==> Downloading Inter v4.1..."
curl -sL "https://github.com/rsms/inter/releases/download/v4.1/Inter-4.1.zip" -o "$TMP_DIR/Inter.zip"
unzip -o -q -j "$TMP_DIR/Inter.zip" 'extras/ttf/*.ttf' -d "$FONT_DIR/inter"

echo "==> Downloading Monaspace Nerd Fonts v1.400..."
curl -sL "https://github.com/githubnext/monaspace/releases/download/v1.400/monaspace-nerdfonts-v1.400.zip" -o "$TMP_DIR/monaspace-nf.zip"
unzip -o -q "$TMP_DIR/monaspace-nf.zip" 'NerdFonts/*' -d "$FONT_DIR/monaspace-nerdfonts"

echo "==> Refreshing font cache..."
fc-cache -f "$FONT_DIR"

echo "==> Installed fonts:"
fc-list : family | grep -iE '^(inter|monaspace (argon|krypton|neon|radon|xenon) nf)$' | sort -u
