#!/usr/bin/env bash
set -euo pipefail

SHELL_VERSION="$(gnome-shell --version | awk '{print $3}' | cut -d. -f1)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

EXTENSIONS=(
  "auto-move-windows@gnome-shell-extensions.gcampax.github.com"
  "blur-my-shell@aunetx"
  "just-perfection-desktop@just-perfection"
  "deperto@dennisguim.com"
  "top-bar-organizer@julian.gse.jsts.xyz"
)

echo "==> Installing GNOME Shell extensions for GNOME $SHELL_VERSION..."
for uuid in "${EXTENSIONS[@]}"; do
  echo "  -> $uuid"
  info_json="$(curl -fsSL "https://extensions.gnome.org/extension-info/?uuid=${uuid}&shell_version=${SHELL_VERSION}")"
  download_path="$(printf '%s' "$info_json" | jq -r '.download_url // empty')"
  if [[ -z "$download_path" ]]; then
    echo "     WARN: No compatible version found for GNOME $SHELL_VERSION; install manually in Extension Manager."
    continue
  fi
  zip_file="$TMP_DIR/${uuid}.zip"
  curl -fsSL "https://extensions.gnome.org${download_path}" -o "$zip_file"
  gnome-extensions install --force "$zip_file"
  gnome-extensions enable "$uuid" || true
done

echo "==> Done! Log out and log back in if newly installed extensions do not activate immediately."
