#!/usr/bin/env bash
# Validate aliases with disposable repositories, mock network tools and no user rc files.
set -euo pipefail
cd -P "$(dirname "${BASH_SOURCE[0]}")/.."
root=$PWD
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/alias home" GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0 GIT_ALLOW_PROTOCOL=file
export XDG_CONFIG_HOME="$HOME/.config"
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_CONFIG_GLOBAL
mkdir -p "$HOME/Dropbox" "$HOME/bin"
ln -s "$root" "$HOME/.dotfiles"
ln -s "$root/git/config" "$HOME/.gitconfig"
cd "$tmp"
# Parse each Git shell shortcut under POSIX sh without executing its commands.
git --list-cmds=builtins,others >commands
count=0
while IFS= read -r key; do
  value=$(git config -f "$root/git/config" --get "$key")
  case "$value" in
    !*) sh -n -c "${value#!}" ;;
    *) grep -Fx "${value%% *}" commands >/dev/null ||
      {
        echo "Unknown Git command in $key" >&2; exit 1
      } ;;
  esac
  count=$((count + 1))
done < <(git config -f "$root/git/config" --name-only --get-regexp '^alias\.')
[[ $count -gt 0 ]]
for primary in main master; do
  git init -q -b "$primary" "$tmp/$primary"
  cd "$tmp/$primary"
  git config core.hooksPath /dev/null
  git config user.name Test
  git config user.email test@example.invalid
  echo 'two words' >'file with spaces'
  git add .
  git commit -qm 'test phrase'
  git contributors </dev/null | grep -q Test
  echo staged >>'file with spaces'
  git add .
  echo unstaged >>'file with spaces'
  changes=$(git d)
  grep -qx '+staged' <<<"$changes"
  grep -qx '+unstaged' <<<"$changes"
  git restore --staged --worktree -- 'file with spaces'
  git fm 'test phrase' | grep -q 'test phrase'
  git fc 'two words' | grep -q 'test phrase'
  git branch --no-track merged
  git go active >/dev/null 2>&1
  [[ -z $(git for-each-ref --format='%(upstream)' refs/heads/active) ]]
  git branch --no-track other
  git cm >/dev/null 2>&1
  [[ $(git branch --show-current) == "$primary" ]]
  [[ $(git dm 2>/dev/null) == $'active\nmerged\nother' ]]
  git go active >/dev/null 2>&1
  [[ $(git cleanup 2>/dev/null) == $'merged\nother' ]]
  git cleanup --apply >/dev/null
  [[ $(git branch --list | wc -l) -eq 2 ]]
  git show-ref --verify --quiet "refs/heads/$primary"
  [[ -z $(git s) ]]
  git today | grep -q 'test phrase'
  git tag first
  [[ $(git ft HEAD) == first ]]
  if git mpr invalid 2>/dev/null; then exit 1; fi
  if git cleanup --force 2>/dev/null; then exit 1; fi
done
# Exercise push and retag against a disposable file-only remote.
git init -q --bare "$tmp/remote.git"
git remote add origin "$tmp/remote.git"
git push -q
[[ $(git rev-parse --abbrev-ref '@{upstream}') == origin/active ]]
git tag release
git push -q origin refs/tags/release
old=$(git rev-parse HEAD)
git commit -qm next --allow-empty
git retag release | grep -q -- '--apply'
[[ $(git rev-parse release) == "$old" ]]
[[ $(git --git-dir="$tmp/remote.git" rev-parse release) == "$old" ]]
if git retag release --force 2>/dev/null; then exit 1; fi
git push -q --force origin HEAD:refs/tags/release
if git retag release --apply 2>/dev/null; then exit 1; fi
[[ $(git rev-parse release) == "$old" ]]
[[ $(git --git-dir="$tmp/remote.git" rev-parse release) == "$(git rev-parse HEAD)" ]]
git push -q --force origin refs/tags/release
git retag release --apply
[[ $(git rev-parse release) == "$(git rev-parse HEAD)" ]]
if git --git-dir="$tmp/remote.git" show-ref --verify --quiet refs/tags/release; then exit 1; fi
git tag -a signed-or-annotated -m preserve
if git retag signed-or-annotated --apply 2>/dev/null; then exit 1; fi
echo "Git checks passed ($count aliases)"
cd "$tmp"
cat >"$HOME/bin/ip" <<'STUB'
#!/bin/sh
echo '1: eth0 inet 192.0.2.1/24 scope global'
STUB
cat >"$HOME/bin/wl-copy" <<'STUB'
#!/bin/sh
cat > "$HOME/copied"
STUB
cp "$HOME/bin/wl-copy" "$HOME/bin/wl-paste"
printf '#!/bin/sh\nexit 77\n' >"$HOME/bin/dig"
chmod +x "$HOME"/bin/*
cat >exercise.sh <<'TEST'
uname() { echo Linux; }
source "$HOME/.dotfiles/shell/env.sh" || exit 1
source "$DOT_FOLDER/shell/interactive.sh" || exit 1
[[ $(localip) == 192.0.2.1 ]] || exit 2
[[ $(ips) == 'eth0 192.0.2.1/24' ]] || exit 3
[[ $(escape '100%') == '\x31\x30\x30\x25' ]] || exit 4
d || exit 5
[[ $PWD == "$HOME/Dropbox" ]] || exit 6
fs >/dev/null || exit 7
cpwd || exit 8
[[ $(<"$HOME/copied") == "$PWD" ]] || exit 9
touch empty
gz empty | grep -q 'orig: 0 bytes' || exit 10
[[ $(path | head -1) == "$HOME/bin" ]] || exit 11
if command -v python3 >/dev/null; then
  printf '{"a":1}' | json | grep -q '"a": 1' || exit 12
  if json invalid 2>/dev/null; then exit 13; fi
fi
for name in g gd gs gp gl dc dps ls; do alias "$name" >/dev/null || exit 14; done
TEST
for shell in bash zsh; do
  command -v "$shell" >/dev/null || continue
  opt=--norc
  if [[ $shell == zsh ]]; then opt=-f; fi
  env -i HOME="$HOME" SHELL="$(command -v "$shell")" PATH="$HOME/bin:/usr/bin:/bin" \
    HOMEBREW_PREFIX=/nonexistent WAYLAND_DISPLAY=mock TERM=dumb \
    "$shell" "$opt" -ic 'source ./exercise.sh' </dev/null
  echo "$shell alias checks passed"
done
