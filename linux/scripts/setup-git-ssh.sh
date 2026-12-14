#!/usr/bin/env bash
set -euo pipefail

GIT_NAME="${1:-}"
GIT_EMAIL="${2:-}"

if [[ -z "$GIT_NAME" || -z "$GIT_EMAIL" ]]; then
  echo "Usage: $0 \"Your Name\" \"your@email.com\""
  exit 1
fi

mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"

# 1. Point SSH at 1Password's SSH agent socket (if not already configured)
SSH_CONFIG="$HOME/.ssh/config"
if [[ ! -f "$SSH_CONFIG" ]] || ! grep -q "IdentityAgent" "$SSH_CONFIG"; then
  cat >> "$SSH_CONFIG" <<'EOF'
Host *
  IdentityAgent ~/.1password/agent.sock
EOF
  chmod 600 "$SSH_CONFIG"
  echo "==> Added 1Password IdentityAgent to $SSH_CONFIG"
else
  echo "==> $SSH_CONFIG already has an IdentityAgent entry; leaving untouched"
fi

# 2. Generate a per-machine Ed25519 Git signing key (never overwrites an existing key)
SIGNING_KEY="$HOME/.ssh/git_signing"
if [[ ! -f "$SIGNING_KEY" ]]; then
  ssh-keygen -t ed25519 -f "$SIGNING_KEY" -C "$(whoami)@$(hostname)"
else
  echo "==> $SIGNING_KEY already exists; keeping existing key"
fi

# 3. Configure Git to auto-sign commits and tags with the per-machine key
git config --global user.name "$GIT_NAME"
git config --global user.email "$GIT_EMAIL"
git config --global gpg.format ssh
git config --global user.signingkey "$SIGNING_KEY.pub"
git config --global commit.gpgsign true
git config --global tag.gpgsign true

echo ""
echo "==> Done! Upload this public key to GitHub -> Settings -> SSH and GPG keys -> New SSH key (Key type: Signing Key):"
echo ""
cat "$SIGNING_KEY.pub"
