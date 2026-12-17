#!/usr/bin/env bash
# Config-only install. No downloads, package operations or privilege changes.
set -euo pipefail
root=$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
dot="$HOME/.dotfiles"
config=${XDG_CONFIG_HOME:-"$HOME/.config"}
state=${XDG_STATE_HOME:-"$HOME/.local/state"}
mode=${1:-apply}
case "$mode" in apply | --check | --root-only | --rollback | --rollback-preview) ;; *) exit 2 ;; esac
fail() {
  echo "$*" >&2; exit 1
}
for dir in "$HOME" "$config" "$state"; do
  [[ $dir == /* && $dir != *$'\n'* ]] || fail "Expected an absolute directory path"
done
store="$state/dotfiles"
exists() { [[ -e "$1" || -L "$1" ]]; }
preflight() {
  local dir=$1
  while ! exists "$dir"; do dir=$(dirname "$dir"); done
  [[ -d "$dir" && -w "$dir" && -x "$dir" ]] || fail "Invalid or unwritable directory: $dir"
}

# Record only links changed by this run. Never source a manifest as shell code.
count=0
link_config() {
  local src=$1 dst=$2 key=$3 target="$dot/$1"
  if [[ $key == root ]]; then
    target=$root
    if exists "$dot"; then
      [[ "$dot" -ef "$root" ]] || fail "$dot points elsewhere. Refusing to mix checkouts."
      return 0
    fi
  else
    [[ -f "$root/$src" ]] || fail "Missing $src"
    if [[ -L "$dst" && "$dst" -ef "$root/$src" ]]; then return 0; fi
    [[ ! -d "$dst" ]] || fail "Refusing to replace directory $dst"
    [[ ! -e "$dst" || -f "$dst" || -L "$dst" ]] || fail "Unexpected file type at $dst"
  fi
  preflight "$(dirname "$dst")"
  if [[ "$mode" == --check ]]; then printf '%s -> %s\n' "$dst" "$target"; fi
  destinations[count]=$dst
  targets[count]=$target
  keys[count]=$key
  count=$((count + 1))
}

configs() {
  local file
  for file in .profile .bash_profile .bashrc .zprofile .zshrc; do
    link_config "$file" "$HOME/$file" "$file"
  done
  link_config scripts/dot.sh "$HOME/.local/bin/dotfiles" .local/bin/dotfiles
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
restore() {
  local i dst key target
  for ((i = count - 1; i >= 0; i--)); do
    dst=${destinations[i]}
    key=${keys[i]}
    target=${targets[i]}
    if exists "$dst"; then
      if [[ -L $dst && $(readlink "$dst") == "$target" ]]; then
        unlink "$dst" || return 1
      else
        echo "Kept changed file $dst. Check $backup" >&2
        continue
      fi
    fi
    if exists "$backup/$key"; then mv "$backup/$key" "$dst" || return 1; fi
  done
}
# mkdir is atomic on both BSD and GNU systems. Never steal an existing lock.
if [[ $mode != --check && $mode != --rollback-preview ]]; then
  mkdir -p "$store"
  lock="$store/install.lock"
  mkdir "$lock" 2>/dev/null || fail "Install or rollback already in progress: $lock"
  trap 'rmdir "$lock"' EXIT
fi
if [[ $mode == --rollback* ]]; then
  [[ -s "$store/latest" ]] || fail "No portable install to roll back"
  read -r id <"$store/latest"
  [[ $id =~ ^backup\.[a-zA-Z0-9]+$ ]] || fail "Invalid backup name"
  backup="$store/$id"
  [[ $(<"$backup/root-path") == "$root" ]] || fail "Backup belongs to another checkout"
  while IFS= read -r key && IFS= read -r dst && IFS= read -r target; do
    [[ -L "$dst" && $(readlink "$dst") == "$target" ]] || fail "Refusing to replace changed path: $dst"
    keys[count]=$key
    destinations[count]=$dst
    targets[count]=$target
    count=$((count + 1))
    echo "Undo link $dst"
  done <"$backup/manifest"
  if [[ $mode == --rollback-preview ]]; then
    echo 'Preview only. Run make rollback APPLY=1'; exit 0
  fi
  restore
  if [[ -s "$backup/previous" ]]; then mv "$backup/previous" "$store/latest"; else unlink "$store/latest"; fi
  exit 0
fi

link_config . "$dot" root
if [[ $mode == --root-only ]]; then
  if ((count)); then ln -s "$root" "$dot"; fi
  exit 0
fi
configs
if ((! count)); then exit 0; fi
preflight "$store"
if [[ $mode == --check ]]; then exit 0; fi
mkdir -p "$store"
backup=$(mktemp -d "$store/backup.XXXXXXXX")
echo "Install record: $backup"
printf '%s\n' "$root" >"$backup/root-path"
if [[ -s "$store/latest" ]]; then cp "$store/latest" "$backup/previous"; fi
total=$count
count=0
trap 'exit 1' HUP INT TERM
trap 'result=$?; if (( result )); then restore || echo "Recovery files: $backup" >&2; fi; rmdir "$lock"' EXIT
for ((i = 0; i < total; i++)); do
  dst=${destinations[i]}
  key=${keys[i]}
  target=${targets[i]}
  mkdir -p "$(dirname "$dst")"
  printf '%s\n' "$key" "$dst" "$target" >>"$backup/manifest"
  count=$((i + 1))
  if exists "$dst"; then
    mkdir -p "$backup/$(dirname "$key")"
    mv "$dst" "$backup/$key"
  fi
  ln -s "$target" "$dst"
done
printf '%s\n' "${backup##*/}" >"$backup/id"
mv "$backup/id" "$store/latest"
trap - HUP INT TERM
trap 'rmdir "$lock"' EXIT
