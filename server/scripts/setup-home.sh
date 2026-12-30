#!/usr/bin/env bash
# Sets up the shell, tmux, Neovim, and the per-user toolchains.
# Run it as yourself, after install-packages.sh and install-tools.sh.
# Safe to run again. It never overwrites a file that's different from the repo's.
set -euo pipefail

if (( EUID == 0 )); then
  echo "Run this as yourself, without sudo." >&2
  exit 1
fi
SERVER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export PATH="$HOME/.local/bin:/usr/local/go/bin:$PATH"

link() {
  local source="$SERVER_DIR/$1" target="$HOME/$1"
  if [[ -e "$target" && ! -L "$target" ]] && ! cmp -s "$source" "$target"; then
    echo "$target is different from $source. Merge or move it first." >&2
    return 1
  fi
  mkdir -p "$(dirname "$target")"
  ln -sfn "$source" "$target"
}

clone() {
  [[ -d "$2" ]] || git clone --depth=1 "$1" "$2"
}

echo "==> Linking config files..."
link .zshrc
link .tmux.conf
link .config/nvim/init.vim
link .config/nvim/plugin/clipboard.lua
link bin/git-file-size-diff

echo "==> Installing Oh My Zsh and its plugins..."
clone https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh"
clone https://github.com/zsh-users/zsh-autosuggestions.git "$HOME/.oh-my-zsh/custom/plugins/zsh-autosuggestions"
clone https://github.com/zdharma-continuum/fast-syntax-highlighting.git "$HOME/.oh-my-zsh/custom/plugins/fast-syntax-highlighting"

echo "==> Installing tmux plugins..."
clone https://github.com/tmux-plugins/tpm.git "$HOME/.tmux/plugins/tpm"
"$HOME/.tmux/plugins/tpm/bin/install_plugins"

echo "==> Installing mise with Node LTS, Neovim, and tree-sitter..."
[[ -x "$HOME/.local/bin/mise" ]] || curl -fsSL https://mise.run | sh
mise use --global node@lts neovim@latest tree-sitter@latest

echo "==> Installing uv..."
[[ -x "$HOME/.local/bin/uv" ]] || curl -LsSf https://astral.sh/uv/install.sh | env UV_NO_MODIFY_PATH=1 sh

echo "==> Installing rustup (Rust toolchain)..."
[[ -x "$HOME/.cargo/bin/rustup" ]] || curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path

echo "==> Installing rbenv + ruby-build..."
clone https://github.com/rbenv/rbenv.git "$HOME/.rbenv"
clone https://github.com/rbenv/ruby-build.git "$HOME/.rbenv/plugins/ruby-build"

echo "==> Installing Neovim plugins..."
if [[ ! -e "$HOME/.local/share/nvim/site/autoload/plug.vim" ]]; then
  curl -fsSLo "$HOME/.local/share/nvim/site/autoload/plug.vim" --create-dirs \
    https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim
fi
# The first start complains about plugins that aren't there yet, so that output
# is hidden and the plugin folders are checked instead.
mise exec -- nvim --headless +'PlugInstall --sync' +qa > /dev/null 2>&1 || true
for plugin in nvim-treesitter vim-go blink.cmp mini.ai; do
  [[ -d "$HOME/.local/share/nvim/plugged/$plugin" ]] || { echo "Neovim's $plugin plugin didn't install. Open nvim and run :PlugInstall." >&2; exit 1; }
done

echo "==> Done! Run 'chsh -s /usr/bin/zsh' if zsh isn't your login shell yet, then log in again."
