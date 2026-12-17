#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# Dotfiles installer (Homebrew path, macOS)
# Idempotent — safe to re-run at any time
# =============================================================================

# Resolve to repo root (this script lives in legacy/)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DOT_FOLDER="${HOME}/.dotfiles"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

info()  { printf "${GREEN}[✓] %s${NC}\n" "$1"; }
warn()  { printf "${YELLOW}[!] %s${NC}\n" "$1"; }
error() { printf "${RED}[✗] %s${NC}\n" "$1"; }
step()  { printf "\n${GREEN}==> %s${NC}\n" "$1"; }

# =============================================================================
# 1. Ensure dotfiles are linked to ~/.dotfiles
# =============================================================================
step "Linking dotfiles"

[[ $(uname -s) == Darwin ]] || { echo "Use make link on non-macOS hosts" >&2; exit 1; }
bash "$SCRIPT_DIR/scripts/link.sh" --root-only

# =============================================================================
# 2. Homebrew
# =============================================================================
step "Homebrew"

if ! command -v brew &>/dev/null; then
  info "Installing Homebrew..."
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  # Source brew for current session (Apple Silicon)
  if [ -f /opt/homebrew/bin/brew ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  fi
else
  info "Homebrew already installed"
fi

info "Updating Homebrew..."
brew update
brew upgrade

info "Installing from .brewfile..."
brew bundle --file="$SCRIPT_DIR/.brewfile"

# =============================================================================
# 4. Oh-My-Zsh
# =============================================================================
step "Oh-My-Zsh"

export ZSH="${DOT_FOLDER}/oh-my-zsh"
export ZSH_CUSTOM="${ZSH}/custom"

if [ ! -d "$ZSH" ]; then
  info "Installing oh-my-zsh..."
  git clone https://github.com/ohmyzsh/ohmyzsh.git "$ZSH"
else
  info "Oh-my-zsh already installed"
fi

# Plugins (clone only if missing)
_omz_plugin() {
  local name="$1" repo="$2"
  local dest="${ZSH_CUSTOM}/plugins/${name}"
  if [ ! -d "$dest" ]; then
    git clone "$repo" "$dest"
    info "Installed zsh plugin: $name"
  else
    info "zsh plugin already installed: $name"
  fi
}

_omz_plugin "zsh-autosuggestions" "https://github.com/zsh-users/zsh-autosuggestions"
_omz_plugin "zsh-syntax-highlighting" "https://github.com/zsh-users/zsh-syntax-highlighting"

# =============================================================================
# 5. SDKMAN
# =============================================================================
step "SDKMAN"

if [ ! -d "${HOME}/.sdkman" ]; then
  info "Installing SDKMAN..."
  curl -fsSL "https://get.sdkman.io?rcupdate=false" | bash
else
  info "SDKMAN already installed"
fi

# =============================================================================
# 6. Rust
# =============================================================================
step "Rust"

if ! command -v rustup &>/dev/null; then
  info "Installing Rust..."
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path
else
  info "Rust already installed ($(rustc --version 2>/dev/null || echo 'unknown'))"
fi

# =============================================================================
# 7. Symlink all config files
# =============================================================================
step "Symlinking configs"

bash "$SCRIPT_DIR/scripts/link.sh"

# =============================================================================
# 8. Register shells
# =============================================================================
step "Shell registration"

_register_shell() {
  local shell_path="$1"
  if [ -x "$shell_path" ] && ! grep -qF "$shell_path" /etc/shells 2>/dev/null; then
    echo "$shell_path" | sudo tee -a /etc/shells >/dev/null
    info "Registered $shell_path"
  fi
}

# Apple Silicon paths
_register_shell "/opt/homebrew/bin/bash"
_register_shell "/opt/homebrew/bin/zsh"
# Intel paths
_register_shell "/usr/local/bin/bash"
_register_shell "/usr/local/bin/zsh"

# =============================================================================
# 9. Vim plugins
# =============================================================================
step "Vim plugins"

if command -v vim &>/dev/null; then
  info "Installing/updating vim plugins..."
  bash "$SCRIPT_DIR/scripts/vim-plugins.sh" install
  info "Vim plugins synced"
fi

# =============================================================================
# 10. Misc
# =============================================================================
[ ! -f "${HOME}/.hushlogin" ] && touch "${HOME}/.hushlogin"

# =============================================================================
# Done
# =============================================================================
printf "\n"
info "All done! Restart your shell: exec \$SHELL -l"
