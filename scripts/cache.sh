#!/usr/bin/env bash
# Preview by default. Operate on one shared cache at a time.
set -euo pipefail
scripts=$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)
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

[[ $# -le 2 ]] || fail 'Too many arguments'
case "$action" in
  status)
    show_size npm "${npm_config_cache:-$HOME/.npm}/_cacache"
    show_size bun "${BUN_INSTALL_CACHE_DIR:-${BUN_INSTALL:-$HOME/.bun}/install/cache}"
    show_size bun-temp "$cache/bun/@t@"
    show_size bun-temp "$mac/bun/@t@"
    show_size pnpm "${PNPM_HOME:-$HOME/.local/share/pnpm}/store"
    show_size cargo "$HOME/.cargo/registry/cache"
    show_size zig "$cache/zig"
    show_size playwright "$mac/ms-playwright"
    show_size playwright "$cache/ms-playwright"
    for name in ModuleCache SDKStatCaches SymbolCache; do
      show_size xcode "$HOME/Library/Developer/Xcode/DerivedData/$name.noindex"
    done
    if command -v docker >/dev/null; then
      echo 'Use cache docker for a live Docker report.'
    fi
    if command -v uv >/dev/null; then
      uv_dir=$(uv cache dir)
      show_size uv "$uv_dir"
    fi
    if command -v go >/dev/null; then
      go_dir=$(go env GOCACHE)
      show_size go "$go_dir"
      show_size go-mod "$(go env GOMODCACHE)"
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
  yarn | npm | playwright | zig)
    [[ $cache == "$HOME/.cache" || $cache == "$mac" ]] || fail 'Refusing a redirected XDG cache root'
    ;;
esac
case "$target" in
  docker | docker-images) exec bash "$scripts/cache-docker.sh" "$action" "$target" ;;
  cargo | zig | xcode | playwright)
    exec python3 "$scripts/cache-files.py" "$action" "$target"
    ;;
  npm)
    base=$(npm config get cache)
    [[ $base == "$HOME/.npm" || $base == "$cache/npm" ]] || fail 'Expected the shared npm cache'
    [[ "$base" == /* && ! -L "$base" ]] || fail 'Unsafe npm cache'
    dir="$base/_cacache"
    cmd=(npm cache clean --force --cache "$base")
    ;;
  bun | bun-prune)
    dir=$(bun pm cache)
    [[ $dir == "$HOME/.bun/install/cache" || $dir == "$HOME/.cache/bun/install/cache" ]] || fail "Refusing nonstandard Bun cache: $dir"
    if [[ $target == bun-prune ]]; then cmd=(bun pm cache prune); else cmd=(bun pm cache rm); fi
    ;;
  pnpm)
    base="${PNPM_HOME:-$HOME/.local/share/pnpm}/store"
    [[ $base == "$HOME/.local/share/pnpm/store" || $base == "$HOME/Library/pnpm/store" ]] || fail 'Refusing a redirected pnpm store'
    dir=$(pnpm --store-dir="$base" store path)
    [[ $dir == "$base/"* && ${dir##*/} =~ ^v[0-9]+$ && ${dir%/*} == "$base" ]] || fail "Unexpected pnpm store: $dir"
    cmd=(pnpm --store-dir="$base" store prune)
    ;;
  go-mod)
    dir=$(go env GOMODCACHE)
    [[ $dir == "$HOME/go/pkg/mod" || $dir == "$HOME/golang/pkg/mod" ]] || fail 'Expected a populated Go module cache under HOME'
    cmd=(env GOMODCACHE="$dir" go clean -modcache)
    ;;
  uv-prune | uv)
    dir=$(uv cache dir)
    [[ $dir == "$HOME/.cache/uv" || $dir == "$mac/uv" ]] || fail 'Refusing a non-shared uv cache'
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
    [[ $dir == "$HOME/.cache/go-build" || $dir == "$mac/go-build" ]] || fail 'Refusing a non-shared Go cache'
    cmd=(env GOCACHE="$dir" go clean -cache)
    ;;
  *) fail 'Unknown target. See cache --help' ;;
esac

[[ "$dir" == /* && "$dir" != / && ! -L "$dir" ]] || fail "Unsafe or disabled cache: $dir"
if [[ ! -d "$dir" ]]; then
  echo "No cache at $dir"; exit 0
fi
[[ ! "$dir" -ef "$HOME" && ! "$dir" -ef / ]] || fail 'Refusing home or filesystem root'
if [[ $target == go-mod && ! -d "$dir/cache/download" ]]; then fail 'Missing module download cache'; fi
physical=$(cd -P "$dir" && pwd)
real_home=$(cd -P "$HOME" && pwd)
[[ "$physical" == "$real_home/${dir#"$HOME/"}" && $dir == "$HOME/"* ]] || fail 'Refusing redirected cache'
case "$target" in
  uv*) [[ -f "$dir/CACHEDIR.TAG" && ! -L "$dir/CACHEDIR.TAG" ]] || fail 'Missing uv cache marker' ;;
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
