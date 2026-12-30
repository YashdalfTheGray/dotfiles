#!/usr/bin/env bash
# Installs display-input-lights and its service. Run it again after changing
# either file, since the service runs a copy that only root can edit.
set -euo pipefail

if (( EUID != 0 )); then
  echo "Run this with sudo." >&2
  exit 1
fi
cd "$(dirname "${BASH_SOURCE[0]}")/.."
install -m 755 bin/display-input-lights /usr/local/sbin/
install -m 644 etc/systemd/system/display-input-lights.service /etc/systemd/system/
systemctl daemon-reload
systemctl enable display-input-lights.service
systemctl restart display-input-lights.service
