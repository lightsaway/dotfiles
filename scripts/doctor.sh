#!/usr/bin/env bash
# Read-only diagnostics for the invoking account. No installation or downloads.
set -u
cd -P "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
status=0
problem() {
  echo "ERROR: $*" >&2
  status=1
}
for tool in bash git; do command -v "$tool" >/dev/null || problem "Missing $tool"; done
if [[ -e "$HOME/.nix-profile/etc/profile.d/hm-session-vars.sh" && ! -L "$HOME/.dotfiles/.profile" && ! "$HOME/.profile" -ef .profile ]]; then
  echo 'Home Manager detected. Skipping portable link checks.'
  command -v nix >/dev/null || problem 'Nix unavailable'
elif links=$(bash scripts/link.sh --check); then
  if [[ -n "$links" ]]; then
    problem 'Portable links missing or changed. Inspect make link-preview.'
    echo "$links"
  else
    echo 'Portable links OK'
  fi
else
  problem 'Link preflight failed'
fi
if ! git config --includes --list >/dev/null; then problem 'Invalid Git configuration'; fi
for key in user.name user.email; do
  git config --get "$key" >/dev/null || problem "Set $key in ~/.gitconfig-local"
done
for tool in zsh vim nvim node go gofmt gopls shfmt shellcheck gitleaks bats mise lefthook btm dust age age-keygen actionlint; do
  if binary=$(command -v "$tool"); then
    printf '%-12s %s\n' "$tool" "$binary"
  else
    echo "Optional tool missing: $tool"
  fi
done
if command -v go >/dev/null; then
  root=$(GOTOOLCHAIN=local go env GOROOT) || problem 'Cannot query Go root'
  actual=$(GOTOOLCHAIN=local go version 2>/dev/null) || problem 'Cannot run Go'
  expected=$(GOTOOLCHAIN=local "$root/bin/go" version 2>/dev/null) || problem 'Invalid GOROOT'
  [[ "$actual" == "$expected" ]] || problem 'GOROOT and active Go version differ'
  [[ "$(command -v gofmt)" -ef "$root/bin/gofmt" ]] || problem 'gofmt and go resolve to different installations'
  echo "$actual"
fi
if [[ -n ${NVM_BIN:-} && ! "$(command -v node)" -ef "$NVM_BIN/node" ]]; then
  problem 'Node on PATH differs from NVM_BIN'
fi
for binary in "$HOME/.local/bin/"*; do
  if [[ -L "$binary" && ! -e "$binary" ]]; then problem "Broken symlink: $binary"; fi
done
exit "$status"
