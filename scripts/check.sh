#!/usr/bin/env bash
set -euo pipefail
cd -P "$(dirname "${BASH_SOURCE[0]}")/.."
for file in .bashrc .bash_profile .profile bootstrap.sh git/branches.sh legacy/install.sh mac/.settings.osx mac/*.sh scripts/*.sh shell/*.sh shell/*/*.sh; do
  bash -n "$file"
done
if command -v zsh >/dev/null; then
  for file in .zprofile .zshrc .profile shell/*.sh shell/aliases/*.sh shell/functions/*.sh shell/zsh/*.zsh; do zsh -n "$file"; done
fi
git config --file git/config --list >/dev/null

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# Copy only managed sources. Never load real plugins, history or local secrets.
mkdir "$tmp/test checkout"
cp -R .bashrc .bash_profile .profile .zprofile .zshrc bootstrap.sh scripts shell nvim git vim terminals predef.sc "$tmp/test checkout/"
cd "$tmp/test checkout"
export HOME="$tmp/test home"
export XDG_CONFIG_HOME="$HOME/custom config" XDG_STATE_HOME="$HOME/state"
mkdir -p "$XDG_CONFIG_HOME/ghostty" "$HOME/.local/bin"
echo original >"$XDG_CONFIG_HOME/ghostty/config"
ln -s missing "$HOME/.vimrc"
bash scripts/link.sh --check >/dev/null
[[ ! -L "$HOME/.dotfiles" ]]
bash bootstrap.sh --portable >/dev/null
[[ "$XDG_CONFIG_HOME/nvim/lua/dotfiles/go.lua" -ef nvim/lua/dotfiles/go.lua ]]
[[ "$XDG_CONFIG_HOME/nvim/init.lua" -ef nvim/init.lua ]]
[[ "$XDG_CONFIG_HOME/nvim/lua/dotfiles/editor.lua" -ef nvim/lua/dotfiles/editor.lua ]]
[[ "$HOME/.zshrc" -ef .zshrc && "$HOME/.vimrc" -ef vim/vimrc ]]
[[ "$XDG_CONFIG_HOME/ghostty/config" -ef terminals/ghostty/config ]]
grep -qx original "$XDG_STATE_HOME"/dotfiles/backup.*/.config/ghostty/config
[[ $(readlink "$XDG_STATE_HOME"/dotfiles/backup.*/.vimrc) == missing ]]
[[ -z $(bash scripts/link.sh) ]]
echo 'export EXTRA_LOADED=yes' >"$HOME/.extra"
ln -s /usr/bin/true "$HOME/.local/bin/go"
check_shell() {
  local shell=$1 profile=$2
  env -i HOME="$HOME" XDG_CONFIG_HOME="$XDG_CONFIG_HOME" PATH="/usr/bin:/bin:$HOME/.local/bin" \
    GOROOT=/opt/homebrew/opt/go/libexec \
    HOMEBREW_PREFIX=/nonexistent TERM=dumb SHELL="$shell" \
    "$shell" "$3" -ic '
      source "$HOME/$1" || exit 1
      [[ $EXTRA_LOADED == yes && $XDG_CONFIG_HOME == "$HOME/custom config" ]] || exit 2
      [[ $PATH == "$HOME/.local/bin:"* && -z ${GOROOT:-} ]] || exit 3
      (source "$DOT_FOLDER/shell/shortcuts.sh") || exit 4
      cd "$HOME" && mkd "a directory $1" && [[ $PWD == "$HOME/a directory $1" ]] || exit 5
      echo example > sample
      targz sample >/dev/null && tar -tzf sample.tar.gz | grep -qx sample || exit 6
      if targz sample 2>/dev/null; then exit 7; fi
      export UV_CACHE_DIR="$HOME/.cache/uv"
      mkdir -p "$UV_CACHE_DIR" || exit 8
      touch "$UV_CACHE_DIR/CACHEDIR.TAG"
      cache status | grep -q "/.cache/uv" || exit 9
      cache uv-prune | grep -q "Preview only" || exit 10
      if cache uv-prune --apply extra 2>/dev/null; then exit 11; fi
      [[ ! -e "$UV_CACHE_DIR/pruned" ]] || exit 12
      cache uv-prune --apply >/dev/null || exit 13
      [[ -f "$UV_CACHE_DIR/pruned" ]] || exit 14
    ' check "$profile" </dev/null
}
cat >"$HOME/.local/bin/uv" <<'STUB'
#!/bin/sh
case "$*" in
  'cache dir') echo "$UV_CACHE_DIR" ;;
  "cache prune --cache-dir $UV_CACHE_DIR") touch "$UV_CACHE_DIR/pruned" ;;
  *) exit 3 ;;
esac
STUB
chmod +x "$HOME/.local/bin/uv"
check_shell "$(command -v bash)" .bashrc --norc
unlink "$HOME/.cache/uv/pruned"
if command -v zsh >/dev/null; then check_shell "$(command -v zsh)" .zshrc -f; fi
DOTFILES_TEST_ROOT="$tmp" bash scripts/check-loaders.sh
mkdir "$tmp/conflict"
ln -s "$HOME" "$tmp/conflict/.dotfiles"
if HOME="$tmp/conflict" bash scripts/link.sh 2>/dev/null; then exit 1; fi
echo 'Portable checks passed'
