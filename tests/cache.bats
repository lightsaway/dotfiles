setup() {
  cd "$BATS_TEST_DIRNAME/.."
  export HOME="$BATS_TEST_TMPDIR/test home" PATH="$BATS_TEST_TMPDIR/bin:$PATH"
  export XDG_CACHE_HOME="$HOME/.cache" PNPM_HOME="$HOME/.local/share/pnpm"
  unset DOCKER_HOST BUILDX_BUILDER
  mkdir -p "$HOME" "$BATS_TEST_TMPDIR/bin"
  touch "$HOME/log"
}

@test "docker previews read-only and applies only aged cache or dangling image prune" {
  cat > "$BATS_TEST_TMPDIR/bin/docker" <<'STUB'
#!/bin/sh
case "$*" in
  'context show') echo default ;;
  'context inspect '*) echo "${ENDPOINT:-unix:///var/run/docker.sock}" ;;
  *'buildx inspect'*) printf 'Driver: %s\nEndpoint: default\n' "${DRIVER:-docker}" ;;
  *'system df'|*'image ls --filter dangling=true') exit 0 ;;
  *) echo "$*" >> "$HOME/log" ;;
esac
STUB
  chmod +x "$BATS_TEST_TMPDIR/bin/docker"
  for target in docker docker-images; do
    bash scripts/cache.sh preview "$target"
    run env ENDPOINT=ssh://remote bash scripts/cache.sh apply "$target"
    [ "$status" -ne 0 ]
    run env DOCKER_HOST=tcp://remote bash scripts/cache.sh apply "$target"
    [ "$status" -ne 0 ]
  done
  run env DRIVER=remote bash scripts/cache.sh apply docker
  [ "$status" -ne 0 ]
  [ ! -s "$HOME/log" ]
  bash scripts/cache.sh apply docker
  bash scripts/cache.sh apply docker-images
  [ "$(cat "$HOME/log")" = $'--context default buildx prune --builder default --filter until=168h --force\n--context default image prune --filter until=168h --force' ]
}

@test "Cargo removes crate downloads only, even when invoked from a Rust project" {
  registry="$HOME/.cargo/registry"
  dir="$registry/cache/index.crates.io-1949cf8c6b5b557f"
  mkdir -p "$dir" "$registry/src" "$HOME/project/target/camera"
  touch "$dir/test.crate" "$dir/keep" "$registry/src/keep" "$HOME/project/target/camera/keep"
  run bash scripts/cache.sh apply cargo
  [ "$status" -ne 0 ]
  echo 'Signature: 8a477f597d28d172789f06886806bc55' > "$registry/CACHEDIR.TAG"
  export DOT_FOLDER="$PWD"
  source shell/functions/common.sh
  cd "$HOME/project"
  cache cargo
  [ -e "$dir/test.crate" ]
  cache cargo --apply
  [ ! -e "$dir/test.crate" ]
  [ -e "$dir/keep" ] && [ -e "$registry/src/keep" ]
  for project in rust rust-stale; do
    run cache "$project" --apply
    [ "$status" -ne 0 ]
  done
  [ -e target/camera/keep ]
}

@test "Zig skips packages and rejects redirected caches before deletion" {
  mkdir -p "$XDG_CACHE_HOME/zig/"{h,b,p} "$HOME/project"
  ln -s "$HOME/project" "$XDG_CACHE_HOME/zig/o"
  run bash scripts/cache.sh apply zig
  [ "$status" -ne 0 ]
  [ -d "$XDG_CACHE_HOME/zig/b" ]
  unlink "$XDG_CACHE_HOME/zig/o"
  bash scripts/cache.sh apply zig
  [ ! -d "$XDG_CACHE_HOME/zig/b" ]
  [ -d "$XDG_CACHE_HOME/zig/p" ]
}

@test "Playwright keeps its links and unrelated data" {
  base="$XDG_CACHE_HOME/ms-playwright"
  if [[ $OSTYPE == darwin* ]]; then base="$HOME/Library/Caches/ms-playwright"; fi
  mkdir -p "$base/"{.links,chromium-1234,custom}
  bash scripts/cache.sh apply playwright
  [ ! -d "$base/chromium-1234" ]
  [ -d "$base/.links" ] && [ -d "$base/custom" ]
}

@test "Xcode keeps project DerivedData" {
  [[ $OSTYPE == darwin* ]] || skip "macOS only"
  base="$HOME/Library/Developer/Xcode/DerivedData"
  mkdir -p "$base/"{ModuleCache.noindex,App-abcdefghijklmnopqrstuvwxyzab}
  bash scripts/cache.sh apply xcode
  [ ! -d "$base/ModuleCache.noindex" ]
  [ -d "$base/App-abcdefghijklmnopqrstuvwxyzab" ]
}

@test "native JS and Go cache commands keep package stores and build directories distinct" {
  mkdir -p "$HOME/.npm/_cacache" "$HOME/.bun/install/cache" "$PNPM_HOME/store/v10" "$HOME/golang/pkg/mod/cache/download"
  cat > "$BATS_TEST_TMPDIR/bin/native" <<'STUB'
#!/bin/sh
case "${0##*/} $*" in
  'npm config get cache') echo "$HOME/.npm" ;;
  'bun pm cache') echo "${BUN_TEST_DIR:-$HOME/.bun/install/cache}" ;;
  'pnpm --store-dir='*' store path') echo "$PNPM_HOME/store/v10" ;;
  'go env GOMODCACHE') echo "$HOME/golang/pkg/mod" ;;
  *) echo "${0##*/} $*" >> "$HOME/log" ;;
esac
STUB
  chmod +x "$BATS_TEST_TMPDIR/bin/native"
  for tool in npm bun pnpm go; do ln -s native "$BATS_TEST_TMPDIR/bin/$tool"; done
  for target in npm bun bun-prune pnpm go-mod; do bash scripts/cache.sh preview "$target"; done
  run env BUN_TEST_DIR="$HOME/project" bash scripts/cache.sh apply bun
  [ "$status" -ne 0 ]
  [ ! -s "$HOME/log" ]
  for target in npm bun bun-prune pnpm go-mod; do bash scripts/cache.sh apply "$target"; done
  grep -Fx "npm cache clean --force --cache $HOME/.npm" "$HOME/log"
  grep -Fx 'bun pm cache rm' "$HOME/log"
  grep -Fx 'bun pm cache prune' "$HOME/log"
  grep -Fx "pnpm --store-dir=$PNPM_HOME/store store prune" "$HOME/log"
  grep -Fx 'go clean -modcache' "$HOME/log"
}

@test "project cache overrides and symlinked parents cannot redirect cleanup" {
  mkdir -p "$HOME/project/"{uv,go-build}
  touch "$HOME/project/uv/CACHEDIR.TAG"
  printf '#!/bin/sh\necho "$UV_CACHE_DIR"\n' > "$BATS_TEST_TMPDIR/bin/uv"
  printf '#!/bin/sh\necho "$GOCACHE"\n' > "$BATS_TEST_TMPDIR/bin/go"
  chmod +x "$BATS_TEST_TMPDIR/bin/"{uv,go}
  export UV_CACHE_DIR="$HOME/project/uv" GOCACHE="$HOME/project/go-build"
  for target in uv uv-prune go; do
    run bash scripts/cache.sh preview "$target"
    [ "$status" -ne 0 ]
  done
  export XDG_CACHE_HOME="$HOME/project"
  run bash scripts/cache.sh preview uv
  [ "$status" -ne 0 ]
  export XDG_CACHE_HOME="$HOME/.cache" UV_CACHE_DIR="$HOME/.cache/uv"
  ln -s "$HOME/project" "$HOME/.cache"
  run bash scripts/cache.sh apply uv
  [ "$status" -ne 0 ]
}

@test "cleanup previews DS_Store files and rejects unknown flags" {
  source shell/functions/common.sh
  cd "$HOME"
  touch .DS_Store keep
  cleanup
  run cleanup --force
  [ "$status" -ne 0 ]
  [ -f .DS_Store ]
  cleanup --apply
  [ ! -e .DS_Store ]
  [ -f keep ]
}
