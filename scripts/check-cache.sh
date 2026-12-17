#!/usr/bin/env bash
# Never inherit the developer's cache locations or run real cleanup on their data.
set -euo pipefail
cd -P "$(dirname "${BASH_SOURCE[0]}")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/scripts"
cp scripts/cache.sh "$tmp/scripts/"
cp Makefile "$tmp/"
cd "$tmp"
export HOME="$tmp/test home"
export XDG_CACHE_HOME="$HOME/.cache"
export UV_CACHE_DIR="$XDG_CACHE_HOME/uv" GOCACHE="$XDG_CACHE_HOME/go-build"
mkdir -p "$UV_CACHE_DIR" "$GOCACHE" "$HOME/Library/Caches/Yarn/v6"
echo keep >"$XDG_CACHE_HOME/sibling"
# Stub uv to exercise the Make interface even when uv isn't installed.
mkdir bin
cat >bin/uv <<'STUB'
#!/bin/sh
case "$*" in
  'cache dir') echo "$UV_CACHE_DIR" ;;
  "cache prune --cache-dir $UV_CACHE_DIR") echo prune >> "$HOME/log" ;;
  "cache clean --cache-dir $UV_CACHE_DIR") echo clean >> "$HOME/log" ;;
  *) exit 3 ;;
esac
STUB
chmod +x bin/uv
test_make() {
  env -i HOME="$HOME" PATH="$tmp/bin:$PATH" UV_CACHE_DIR="$UV_CACHE_DIR" APPLY=1 \
    make cache-clean "$@" >/dev/null
}
if test_make CACHE=unknown APPLY=1 2>/dev/null; then exit 1; fi
if test_make CACHE=uv APPLY=1 2>/dev/null; then exit 1; fi
echo 'Signature: 8a477f597d28d172789f06886806bc55' >"$UV_CACHE_DIR/CACHEDIR.TAG"
test_make CACHE=uv
test_make CACHE=uv-prune APPLY=0
[[ ! -e "$HOME/log" ]]
test_make CACHE=uv-prune APPLY=1
test_make CACHE=uv APPLY=1
[[ $(cat "$HOME/log") == $'prune\nclean' ]]
ln -s "$UV_CACHE_DIR" "$tmp/link"
if UV_CACHE_DIR="$tmp/link" test_make CACHE=uv APPLY=1 2>/dev/null; then exit 1; fi

# Exercise native tools when present, with a clean environment and explicit paths.
isolated() {
  env -i HOME="$HOME" PATH="$PATH" XDG_CACHE_HOME="$XDG_CACHE_HOME" \
    UV_CACHE_DIR="$UV_CACHE_DIR" GOCACHE="$GOCACHE" "$@"
}
if command -v uv >/dev/null; then
  isolated bash scripts/cache.sh apply uv-prune
  isolated bash scripts/cache.sh apply uv
  [[ ! -e "$UV_CACHE_DIR/CACHEDIR.TAG" ]]
fi
if command -v yarn >/dev/null && [[ $(isolated yarn --version) == 1.* ]]; then
  yarn_dir="$HOME/Library/Caches/Yarn/v6"
  mkdir "$yarn_dir/test-package"
  isolated bash scripts/cache.sh preview yarn-mac
  [[ -d "$yarn_dir/test-package" ]]
  isolated bash scripts/cache.sh apply yarn-mac
  [[ ! -d "$yarn_dir/test-package" ]]
fi
if command -v go >/dev/null; then
  mkdir "$GOCACHE/00"
  touch "$GOCACHE/00/test"
  isolated bash scripts/cache.sh apply go
  [[ ! -e "$GOCACHE/00/test" ]]
fi
grep -qx keep "$XDG_CACHE_HOME/sibling"
echo 'Cache checks passed'
