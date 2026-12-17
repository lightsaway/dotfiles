#!/usr/bin/env bash
# Preview by default. Bulk runs use the same checks as individual targets.
set -euo pipefail
scripts=$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)
action=${1:-preview}
target=${2:-}
cache=${XDG_CACHE_HOME:-"$HOME/.cache"}
mac="$HOME/Library/Caches"

fail() {
  echo "$*" >&2; exit 2
}
[[ $# -le 2 ]] || fail 'Too many arguments'
case "$action" in
  status) exec python3 "$scripts/cache-report.py" ;;
  preview | apply) ;;
  *) fail 'Expected status, preview or apply' ;;
esac

if [[ $target == all ]]; then
  # Keep uv-linked environments intact. Docker images are separate from build cache.
  targets=(uv-prune npm bun pnpm yarn go go-mod cargo playwright zig docker)
  if [[ $OSTYPE == darwin* ]]; then targets+=(yarn-mac xcode); fi
  failed=''
  skipped=''
  for item in "${targets[@]}"; do
    case "$item" in
      uv-prune) tool=uv ;;
      go-mod) tool=go ;;
      yarn-mac) tool=yarn ;;
      cargo | playwright | zig | xcode) tool=python3 ;;
      *) tool=$item ;;
    esac
    if ! command -v "$tool" >/dev/null; then
      skipped="$skipped $item"
      continue
    fi
    if [[ $item == cargo && ! -d "$HOME/.cargo/registry/cache" ]]; then continue; fi
    if [[ $item == zig && ! -d "$cache/zig" ]]; then continue; fi
    if [[ $item == yarn && ! -d "$cache/yarn/v6" ]]; then continue; fi
    if [[ $item == yarn-mac && ! -d "$mac/Yarn/v6" ]]; then continue; fi
    if [[ $item == pnpm ]]; then
      # Never inherit a project store or another account's PNPM_HOME.
      for pnpm_home in "$HOME/.local/share/pnpm" "$HOME/Library/pnpm"; do
        if [[ ! -d "$pnpm_home/store" ]]; then continue; fi
        printf '\n[pnpm]\n'
        if ! PNPM_HOME="$pnpm_home" bash "$scripts/cache.sh" "$action" pnpm; then
          failed="$failed pnpm"
        fi
      done
      continue
    fi
    printf '\n[%s]\n' "$item"
    if ! bash "$scripts/cache.sh" "$action" "$item"; then
      failed="$failed $item"
    fi
  done
  if [[ -n $skipped ]]; then echo "Skipped (tool unavailable):$skipped"; fi
  if [[ -n $failed ]]; then
    echo "Failed:$failed" >&2
    exit 1
  fi
  if [[ $action == preview ]]; then
    echo "Preview only. Run 'dot cache all --apply' to clean shared caches."
  else
    echo 'Shared cache cleanup complete.'
  fi
  exit 0
fi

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
