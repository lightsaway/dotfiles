#!/usr/bin/env bash
set -euo pipefail
cd -P "$(dirname "${BASH_SOURCE[0]}")/.."
if [[ ${1:-} == schedule ]]; then
  shift
  exec python3 scripts/schedule.py "$@"
fi
exec python3 scripts/reports.py "$@"
