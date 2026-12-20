#!/usr/bin/env bash
set -euo pipefail

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

CODENAME="$(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")"
ARCH="$(dpkg --print-architecture)"

sudo apt update
sudo apt install -y ca-certificates curl gnupg unzip
sudo install -m 0755 -d /etc/apt/keyrings

echo "==> Adding Docker official apt repo ($CODENAME)..."
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor --yes -o /etc/apt/keyrings/docker.gpg
sudo chmod a+r /etc/apt/keyrings/docker.gpg
cat <<EOF | sudo tee /etc/apt/sources.list.d/docker.sources >/dev/null
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: ${CODENAME}
Components: stable
Signed-By: /etc/apt/keyrings/docker.gpg
EOF

echo "==> Adding HashiCorp official apt repo ($CODENAME)..."
curl -fsSL https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor --yes -o /etc/apt/keyrings/hashicorp.gpg
sudo chmod a+r /etc/apt/keyrings/hashicorp.gpg
cat <<EOF | sudo tee /etc/apt/sources.list.d/hashicorp.sources >/dev/null
Types: deb
URIs: https://apt.releases.hashicorp.com
Suites: ${CODENAME}
Components: main
Architectures: ${ARCH}
Signed-By: /etc/apt/keyrings/hashicorp.gpg
EOF

echo "==> Adding Tailscale official apt repo ($CODENAME)..."
# Tailscale publishes the key already dearmored, so it goes straight into the keyring.
curl -fsSL "https://pkgs.tailscale.com/stable/ubuntu/${CODENAME}.noarmor.gpg" | sudo tee /etc/apt/keyrings/tailscale.gpg >/dev/null
sudo chmod a+r /etc/apt/keyrings/tailscale.gpg
cat <<EOF | sudo tee /etc/apt/sources.list.d/tailscale.sources >/dev/null
Types: deb
URIs: https://pkgs.tailscale.com/stable/ubuntu
Suites: ${CODENAME}
Components: main
Signed-By: /etc/apt/keyrings/tailscale.gpg
EOF

echo "==> Installing Docker Engine (+ Compose/Buildx), Terraform, and Tailscale..."
sudo apt update
sudo apt install -y \
  docker-ce \
  docker-ce-cli \
  containerd.io \
  docker-buildx-plugin \
  docker-compose-plugin \
  terraform \
  tailscale

echo "==> Enabling the Tailscale tray icon at login..."
# Runs as you, not root: it writes an autostart entry to ~/.config/autostart.
# Tailscale recommends the freedesktop autostart over its systemd unit, which
# can start before the GNOME session bus and exit (tailscale/tailscale#20311).
tailscale configure systray --enable-startup=freedesktop

echo "==> Adding $USER to the docker group..."
sudo usermod -aG docker "$USER"

echo "==> Installing AWS CLI v2..."
curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "$TMP_DIR/awscliv2.zip"
unzip -q "$TMP_DIR/awscliv2.zip" -d "$TMP_DIR"
sudo "$TMP_DIR/aws/install" --update

echo "==> Installing AWS Session Manager plugin..."
curl -fsSL "https://s3.amazonaws.com/session-manager-downloads/plugin/latest/ubuntu_64bit/session-manager-plugin.deb" -o "$TMP_DIR/session-manager-plugin.deb"
sudo apt install -y "$TMP_DIR/session-manager-plugin.deb"

echo "==> Done! Versions:"
docker --version
docker compose version
terraform version | head -n 1
tailscale version | head -n 1
aws --version
session-manager-plugin --version
echo ""
echo "Note: Log out and log back in (or run 'newgrp docker') so you can run 'docker' without sudo."
echo "Note: Run 'sudo tailscale up --operator=\$USER' to log this machine into your tailnet."
