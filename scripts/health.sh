#!/usr/bin/env bash
# Run on demand or from the optional weekly user cron entry.
set -euo pipefail
state="$HOME/.local/state/dotfiles"
if [[ $1 == schedule ]]; then
  shift
  exec python3 scripts/schedule.py "$@"
fi
umask 077
mkdir -p "$state"
tmp=$(mktemp "$state/health.XXXXXXXX")
trap 'rm -f "$tmp"' EXIT
result=0
{
  date -u
  echo '=== Workstation ==='
  bash scripts/doctor.sh || result=1
  echo '=== Changes ==='
  python3 scripts/drift.py || result=1
  echo '=== Private backups ==='
  if [[ -d "$state/private" ]]; then
    python3 scripts/private-backup.py restore || result=1
  else
    echo "No backups yet. Run dot backup."
  fi
  echo '=== Available updates ==='
  make outdated || result=1
} >"$tmp" 2>&1
mv "$tmp" "$state/health.log"
echo "Report: $state/health.log"
exit "$result"
