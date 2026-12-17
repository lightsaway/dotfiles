#!/usr/bin/env bash
# Config-only install. No downloads, package operations or privilege changes.
set -euo pipefail
root=$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
dot="$HOME/.dotfiles"
config=${XDG_CONFIG_HOME:-"$HOME/.config"}
state=${XDG_STATE_HOME:-"$HOME/.local/state"}
mode=${1:-apply}
case "$mode" in apply|--check|--root-only) ;; *) exit 2 ;; esac
case "$config" in /*) ;; *) echo "XDG_CONFIG_HOME must be absolute" >&2; exit 1 ;; esac
case "$state" in /*) ;; *) echo "XDG_STATE_HOME must be absolute" >&2; exit 1 ;; esac

fail() { echo "$*" >&2; exit 1; }
if [[ -e "$dot" || -L "$dot" ]]; then
  [[ "$dot" -ef "$root" ]] || fail "$dot points elsewhere. Refusing to mix checkouts."
elif [[ "$mode" != --check ]]; then
  ln -s "$root" "$dot"
fi
if [[ "$mode" == --root-only ]]; then exit 0; fi

backup=
link_config() {
  local src=$1 dst=$2 key=$3
  [[ -f "$root/$src" ]] || fail "Missing $src"
  if [[ -L "$dst" && "$dst" -ef "$root/$src" ]]; then return; fi
  [[ ! -d "$dst" ]] || fail "Refusing to replace directory $dst"
  [[ ! -e "$dst" || -f "$dst" || -L "$dst" ]] || fail "Unexpected file type at $dst"
  if [[ "$phase" == preview ]]; then
    printf '%s -> %s\n' "$dst" "$dot/$src"
    return
  fi
  mkdir -p "$(dirname "$dst")"
  if [[ -e "$dst" || -L "$dst" ]]; then
    if [[ -z "$backup" ]]; then
      mkdir -p "$state/dotfiles"
      backup=$(mktemp -d "$state/dotfiles/backup.XXXXXXXX")
      echo "Saving replaced files in $backup"
    fi
    mkdir -p "$backup/$(dirname "$key")"
    mv "$dst" "$backup/$key"
  fi
  if ! ln -s "$dot/$src" "$dst"; then
    if [[ -n "$backup" && ( -e "$backup/$key" || -L "$backup/$key" ) ]]; then
      mv "$backup/$key" "$dst"
    fi
    fail "Could not link $dst"
  fi
}

configs() {
  local file
  for file in .profile .bash_profile .bashrc .zprofile .zshrc; do
    link_config "$file" "$HOME/$file" "$file"
  done
  link_config git/config "$HOME/.gitconfig" .gitconfig
  link_config vim/vimrc "$HOME/.vimrc" .vimrc
  link_config vim/coc-settings.json "$HOME/.vim/coc-settings.json" .vim/coc-settings.json
  for file in init.lua lua/dotfiles/editor.lua lua/dotfiles/plugins.lua lua/dotfiles/lsp.lua lua/dotfiles/go.lua; do
    link_config "nvim/$file" "$config/nvim/$file" ".config/nvim/$file"
  done
  link_config predef.sc "$HOME/.ammonite/predef.sc" .ammonite/predef.sc
  for file in ghostty/config tmux/tmux.conf zellij/config.kdl starship.toml atuin/config.toml; do
    link_config "terminals/$file" "$config/$file" ".config/$file"
  done
}
phase=preview
configs
if [[ "$mode" == apply ]]; then
  phase=apply
  configs
fi
