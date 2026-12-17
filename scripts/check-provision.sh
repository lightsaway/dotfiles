#!/usr/bin/env bash
# Test the committed installer, including executable file modes, in an empty home.
set -euo pipefail
cd -P "$(dirname "${BASH_SOURCE[0]}")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/empty home" XDG_CONFIG_HOME="$tmp/config" XDG_STATE_HOME="$tmp/state"
mkdir -p "$tmp/portable checkout" "$HOME"
git archive HEAD | tar -xf - -C "$tmp/portable checkout"
cd "$tmp/portable checkout"
bash bootstrap.sh --portable
[[ -x "$HOME/.local/bin/dotfiles" ]]
"$HOME/.local/bin/dotfiles" help
[[ -z $(bash scripts/link.sh --check) ]]
bash scripts/link.sh --rollback
[[ ! -L "$HOME/.dotfiles" && ! -L "$HOME/.local/bin/dotfiles" && ! -L "$HOME/.bashrc" ]]
echo 'Clean checkout provisioning passed'
