#!/usr/bin/env bash
# Installs Go, Terraform, AWS CLI v2, and the Session Manager plugin on Agra.
# Doesn't touch networking. Safe to run again to update everything.
set -euo pipefail

if (( EUID != 0 )); then
  echo "Run this with sudo." >&2
  exit 1
fi
if [[ "$(dpkg --print-architecture)" != amd64 ]]; then
  echo "The AWS downloads below are amd64 only." >&2
  exit 1
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR" /usr/local/go.new' EXIT
CODENAME="$(. /etc/os-release && echo "$VERSION_CODENAME")"

echo "==> Installing Terraform from HashiCorp's apt repo ($CODENAME)..."
curl -fsSL https://apt.releases.hashicorp.com/gpg | gpg --dearmor -o "$TMP_DIR/hashicorp.gpg"
install -D -m 0644 "$TMP_DIR/hashicorp.gpg" /etc/apt/keyrings/hashicorp.gpg
cat > /etc/apt/sources.list.d/hashicorp.sources <<REPO
Types: deb
URIs: https://apt.releases.hashicorp.com
Suites: ${CODENAME}
Components: main
Architectures: amd64
Signed-By: /etc/apt/keyrings/hashicorp.gpg
REPO
apt-get update
apt-get install -y --no-remove terraform

echo "==> Installing Go from go.dev..."
curl -fsSL 'https://go.dev/dl/?mode=json' -o "$TMP_DIR/go.json"
GO_RELEASE="$(jq -r '.[0].files[] | select(.os == "linux" and .arch == "amd64" and .kind == "archive") | "\(.filename) \(.sha256)"' "$TMP_DIR/go.json")"
read -r GO_FILE GO_SHA256 <<< "$GO_RELEASE"
curl -fsSL "https://go.dev/dl/$GO_FILE" -o "$TMP_DIR/$GO_FILE"
echo "$GO_SHA256  $TMP_DIR/$GO_FILE" | sha256sum --check --quiet
# Unpack next to the old version so a failed download or unpack can't remove it.
rm -rf /usr/local/go.new
mkdir /usr/local/go.new
tar -C /usr/local/go.new --strip-components=1 -xzf "$TMP_DIR/$GO_FILE"
rm -rf /usr/local/go
mv /usr/local/go.new /usr/local/go

echo "==> Installing AWS CLI v2 and the Session Manager plugin..."
curl -fsSL https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip -o "$TMP_DIR/awscliv2.zip"
unzip -q "$TMP_DIR/awscliv2.zip" -d "$TMP_DIR"
"$TMP_DIR/aws/install" --update
curl -fsSL https://s3.amazonaws.com/session-manager-downloads/plugin/latest/ubuntu_64bit/session-manager-plugin.deb \
  -o "$TMP_DIR/session-manager-plugin.deb"
dpkg -i "$TMP_DIR/session-manager-plugin.deb"

echo "==> Done. Versions:"
/usr/local/go/bin/go version
terraform version
aws --version
session-manager-plugin --version
