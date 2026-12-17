#!/usr/bin/env bash
# Preview by default. Cleanup always delegates to a single cache owner.
set -euo pipefail
action=${1:-preview}
target=${2:-}
cache=${XDG_CACHE_HOME:-"$HOME/.cache"}
mac="$HOME/Library/Caches"

fail() {
  echo "$*" >&2; exit 2
}
show_size() {
  if [[ -d "$2" ]]; then
    printf '%-14s ' "$1"
    du -sh "$2"
  fi
}

case "$action" in
  status)
    if command -v uv >/dev/null; then
      uv_dir=$(uv cache dir)
      show_size uv "$uv_dir"
    fi
    if command -v go >/dev/null; then
      go_dir=$(go env GOCACHE)
      show_size go "$go_dir"
    fi
    show_size yarn "$cache/yarn/v6"
    show_size yarn-mac "$mac/Yarn/v6"
    show_size Coursier "$mac/Coursier"
    show_size Coursier "$cache/coursier"
    show_size JetBrains "$mac/JetBrains"
    show_size JetBrains "$cache/JetBrains"
    exit 0
    ;;
  preview | apply) ;;
  *) fail 'Expected status, preview or apply' ;;
esac

case "$target" in
  uv-prune | uv)
    dir=$(uv cache dir)
    if [[ "$target" == uv-prune ]]; then
      cmd=(uv cache prune --cache-dir "$dir")
    else
      cmd=(uv cache clean --cache-dir "$dir")
    fi
    ;;
  yarn | yarn-mac)
    [[ $(yarn --version) == 1.* ]] || fail 'Requires Yarn Classic 1.x'
    base="$cache/yarn"
    if [[ "$target" == yarn-mac ]]; then base="$mac/Yarn"; fi
    dir="$base/v6"
    [[ ! -L "$base" ]] || fail "Refusing symlinked cache root: $base"
    cmd=(yarn --cache-folder "$base" cache clean)
    ;;
  go)
    dir=$(go env GOCACHE)
    cmd=(go clean -cache)
    ;;
  *) fail 'Choose a cache from uv-prune, uv, yarn, yarn-mac or go' ;;
esac

[[ "$dir" == /* && "$dir" != / && ! -L "$dir" ]] || fail "Unsafe or disabled cache: $dir"
if [[ ! -d "$dir" ]]; then
  echo "No cache at $dir"; exit 0
fi
[[ ! "$dir" -ef "$HOME" && ! "$dir" -ef / ]] || fail 'Refusing home or filesystem root'
case "$target" in
  uv*) [[ -f "$dir/CACHEDIR.TAG" ]] || fail 'Missing uv cache marker' ;;
  yarn*) [[ $(yarn --silent --cache-folder "$base" cache dir) == "$dir" ]] ||
    fail 'Yarn resolved a different cache directory' ;;
esac
printf 'Cache: %s\nCommand:' "$dir"
printf ' %q' "${cmd[@]}"
printf '\n'
if [[ "$action" == apply ]]; then
  "${cmd[@]}"
else
  echo "Preview only. Run 'cache $target --apply' or 'make cache-clean CACHE=$target APPLY=1' to execute."
fi
