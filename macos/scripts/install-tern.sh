#!/usr/bin/env bash
set -euo pipefail

# Tern isn't in the Brewfile because Homebrew's `tern` formula is an unrelated
# container scanning tool, and there is no cask for this one.
echo "==> Installing Tern..."
curl -fsSL https://stencil.so/tern.sh | sh
