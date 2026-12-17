#!/usr/bin/env bash
# Only change per-user animation preferences. Never kill a running app.
set -euo pipefail
[[ $(uname -s) == Darwin ]] || {
  echo 'macOS only' >&2; exit 1
}
mode=${1:-status}
state="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/mac-animations"
case "$mode" in
  status)
    pmset -g custom | grep -Ei 'Power:|powermode' || true
    df -h /System/Volumes/Data
    ;;
  apply)
    umask 077
    mkdir -p "$state"
    ;;
  restore) [[ -d "$state" ]] || {
    echo 'No saved settings'; exit 0
  } ;;
  *)
    echo "Usage: $0 [status|apply|restore]" >&2; exit 2
    ;;
esac

preference() {
  local domain=$1 key=$2 type=$3 value=$4 old file="$state/$1.$2"
  old=$(defaults read "$domain" "$key" 2>/dev/null) || old=unset
  case "$mode" in
    status) printf '%s %s = %s (profile %s)\n' "$domain" "$key" "$old" "$value" ;;
    apply)
      if [[ ! -f "$file" ]]; then
        printf '%s\n' "$old" >"$file.tmp"
        mv "$file.tmp" "$file"
      fi
      defaults write "$domain" "$key" "-$type" "$value"
      ;;
    restore)
      [[ -f "$file" ]] || return 0
      value=$(cat "$file")
      if [[ "$value" == unset ]]; then
        if [[ "$old" != unset ]]; then defaults delete "$domain" "$key"; fi
      else
        defaults write "$domain" "$key" "-$type" "$value"
      fi
      rm "$file"
      ;;
  esac
}

preference com.apple.dock launchanim bool false
preference com.apple.dock mineffect string scale
preference com.apple.dock autohide-delay float 0
preference com.apple.dock autohide-time-modifier float 0.12
preference com.apple.finder DisableAllAnimations bool true
preference NSGlobalDomain NSAutomaticWindowAnimationsEnabled bool false

if [[ "$mode" != status ]]; then
  echo 'Sign out and back in when convenient for all changes to take effect.'
fi
