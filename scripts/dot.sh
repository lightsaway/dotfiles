#!/usr/bin/env bash
set -euo pipefail
root="$HOME/.dotfiles"
[[ -d "$root/scripts" ]] || {
  echo 'Missing ~/.dotfiles checkout' >&2; exit 1
}
command_name=${1:-help}
if (($#)); then shift; fi
case "$command_name" in
  schedule | health | report | history)
    cd "$root"
    exec bash scripts/health.sh "$command_name" "$@"
    ;;
  restore) exec python3 "$root/scripts/private-backup.py" restore "$@" ;;
  cache)
    cd "$root"
    source shell/functions/common.sh
    cache "$@"
    exit 0
    ;;
esac
if (($#)); then
  echo "Unexpected arguments for $command_name" >&2; exit 2
fi
cd "$root"
case "$command_name" in
  help | -h | --help)
    printf '%s\n' 'dot status | doctor | versions | drift | aliases | check' \
      'dot cache [target] [--apply] | benchmark | outdated | update' \
      'dot backup | restore [file.age] [--apply] | health [--full|--quiet] | schedule' \
      'dot report [NUMBER] [--full] | dot report --diff | history'
    ;;
  doctor | check | outdated) exec make "$command_name" ;;
  update)
    command -v brew >/dev/null || {
      echo 'Homebrew required. For Nix use make nix-update.' >&2; exit 1
    }
    exec make update
    ;;
  benchmark) exec make bench-shell ;;
  backup) exec python3 scripts/private-backup.py backup ;;
  aliases)
    grep -hE '^alias ' shell/aliases/common.sh
    git aliases
    ;;
  versions)
    export NVIM_LOG_FILE=/dev/null
    for tool in bash zsh git go node npm bun python3 rustc cargo java vim nvim mise age; do
      command -v "$tool" >/dev/null || continue
      case "$tool" in go) arg=version ;; java) arg=-version ;; *) arg=--version ;; esac
      "$tool" "$arg" 2>&1 | sed -n "1s/^/$tool  /p" || echo "Could not query $tool" >&2
    done
    ;;
  status)
    git status --short --branch
    df -h "$HOME"
    bash scripts/doctor.sh
    ;;
  drift) exec python3 scripts/drift.py ;;
  *)
    echo "Unknown command: $command_name. Run dot help." >&2; exit 2
    ;;
esac
