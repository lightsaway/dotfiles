#!/usr/bin/env bash
set -euo pipefail
cd -P "$(dirname "${BASH_SOURCE[0]}")"

# The config-only path also works on Intel Macs, BSD and other Unix hosts.
case "${1:-}" in
  --portable) exec bash scripts/link.sh ;;
  --switch | "") ;;
  *)
    echo "usage: $0 [--portable|--switch]" >&2; exit 2
    ;;
esac
case "$(uname -s)-$(uname -m)" in
  Darwin-arm64 | Darwin-aarch64) profile=atoshi-mac ;;
  Linux-x86_64 | Linux-amd64) profile=atoshi-linux ;;
  Linux-aarch64 | Linux-arm64) profile=atoshi-linux-arm ;;
  *)
    echo "No Nix profile for this host. Use bash bootstrap.sh --portable." >&2; exit 1
    ;;
esac
if [[ $EUID == 0 ]]; then
  echo "Run as your normal account. macOS activation requests sudo separately." >&2
  exit 1
fi
if [[ $profile == atoshi-mac ]] && ! command -v brew >/dev/null; then
  echo "Install Homebrew first (https://brew.sh) or use --portable." >&2
  exit 1
fi
bash scripts/link.sh --root-only

if ! command -v nix >/dev/null; then
  if [[ ${1:-} == --switch ]]; then
    echo "Run make bootstrap first" >&2; exit 1
  fi
  curl --proto '=https' --tlsv1.2 -fsSL https://install.determinate.systems/nix | sh -s -- install
  if [[ -r /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh ]]; then
    source /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
  fi
fi
export DOTFILES_USER="$(id -un)"
export DOTFILES_HOME="$HOME"
echo "Activating $profile for $DOTFILES_USER ($DOTFILES_HOME)"
if [[ $profile == atoshi-mac ]]; then
  sudo env DOTFILES_USER="$DOTFILES_USER" DOTFILES_HOME="$HOME" \
    "$(command -v nix)" run .#darwin-rebuild -- switch --impure --flake ".#$profile"
else
  nix run .#home-manager -- switch --impure --flake ".#$profile"
fi
echo 'Restart your shell with exec "$SHELL" -l'
