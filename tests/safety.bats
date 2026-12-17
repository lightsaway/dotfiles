setup() {
  cd "$BATS_TEST_DIRNAME/.."
  export HOME="$BATS_TEST_TMPDIR/temporary home" XDG_CONFIG_HOME="$BATS_TEST_TMPDIR/config"
  export XDG_STATE_HOME="$BATS_TEST_TMPDIR/state"
  mkdir "$HOME"
}

@test "a file blocking a parent fails before any links change" {
  touch "$XDG_CONFIG_HOME"
  for mode in --check apply; do
    run bash scripts/link.sh "$mode"
    [ "$status" -ne 0 ]
    [ ! -L "$HOME/.dotfiles" ]
    [ ! -L "$HOME/.bashrc" ]
  done
}

@test "failed link restores prior files and broken symlinks" {
  echo original > "$HOME/.profile"
  ln -s missing "$HOME/.bash_profile"
  mkdir "$HOME/bin"
  cat > "$HOME/bin/ln" <<'STUB'
#!/bin/sh
case "$3" in */.zshrc) exit 7 ;; esac
exec /bin/ln "$@"
STUB
  chmod +x "$HOME/bin/ln"
  run env PATH="$HOME/bin:$PATH" bash scripts/link.sh
  [ "$status" -eq 7 ]
  [ ! -L "$HOME/.dotfiles" ]
  [ ! -e "$HOME/.bashrc" ]
  [ "$(cat "$HOME/.profile")" = original ]
  [ "$(readlink "$HOME/.bash_profile")" = missing ]
}

@test "rollback previews, refuses changed paths and restores the last real install" {
  echo original > "$HOME/.bashrc"
  bash scripts/link.sh
  bash scripts/link.sh
  bash scripts/link.sh --rollback-preview
  [ -L "$HOME/.bashrc" ]
  unlink "$HOME/.profile"
  echo edited > "$HOME/.profile"
  run bash scripts/link.sh --rollback
  [ "$status" -ne 0 ]
  [ -L "$HOME/.bashrc" ]
  [ "$(cat "$HOME/.profile")" = edited ]
  mv "$HOME/.profile" "$HOME/edited"
  ln -s "$HOME/.dotfiles/.profile" "$HOME/.profile"
  bash scripts/link.sh --rollback
  [ "$(cat "$HOME/.bashrc")" = original ]
  [ ! -L "$HOME/.dotfiles" ]
}

@test "audio deletion previews and only accepts explicit apply" {
  source shell/functions/common.sh
  cd "$HOME"
  touch 'one file.WAV' two.ogg
  wavDrop
  run oggDrop --force
  [ "$status" -ne 0 ]
  [ -e 'one file.WAV' ] && [ -e two.ogg ]
  wavDrop --apply
  [ ! -e 'one file.WAV' ]
  [ -e two.ogg ]
}

@test "brew cleanup ignores an inherited APPLY" {
  printf '#!/bin/sh\n[ "$HOMEBREW_NO_AUTOREMOVE" = 1 ] || exit 1\necho "$@"\n' > "$HOME/brew"
  chmod +x "$HOME/brew"
  run env PATH="$HOME:$PATH" APPLY=1 make brew-cleanup
  [ "$status" -eq 0 ]
  [[ "$output" != *--force* && "$output" != *--prune=all* ]]
  run env PATH="$HOME:$PATH" make brew-cleanup APPLY=1
  [ "$status" -eq 0 ]
  [[ "$output" == *--force* && "$output" == *--prune=all* ]]
  [[ "$output" != *"brew autoremove"* ]]
}

@test "Go update rejects corrupt downloads and switches both verified tools" {
  export PATH="$HOME/.local/bin:$PATH"
  local base="$HOME/.local/opt/go1.2.3"
  mkdir -p "$base/bin" "$HOME/.local/bin" "$HOME/go/bin"
  for tool in go gofmt; do
    printf '#!/bin/sh\necho go1.2.3\n' > "$base/bin/$tool"
    printf '#!/bin/sh\necho go1.2.4\n' > "$HOME/go/bin/$tool"
    chmod +x "$base/bin/$tool" "$HOME/go/bin/$tool"
    ln -s "$base/bin/$tool" "$HOME/.local/bin/$tool"
  done
  tar -czf "$HOME/bundle" -C "$HOME" go
  cat > "$HOME/.local/bin/curl" <<'STUB'
#!/bin/bash
if [[ $* == *mode=json* ]]; then
  printf '[{"stable":true,"files":[{"version":"go1.2.4","filename":"go1.2.4.linux-amd64.tar.gz","sha256":"%s","os":"linux","arch":"amd64","kind":"archive"}]}]' "$HASH"
else
  cp "$HOME/bundle" "${!#}"
fi
STUB
  printf '#!/bin/sh\ncase "$1" in -s) echo Linux;; -m) echo x86_64;; esac\n' > "$HOME/.local/bin/uname"
  chmod +x "$HOME/.local/bin/"{curl,uname}
  run env HASH="$(printf '%064d' 0)" bash scripts/go-update.sh update
  [ "$status" -ne 0 ]
  [[ "$output" == *'Checksum mismatch'* ]]
  [ "$(readlink "$HOME/.local/bin/go")" = "$base/bin/go" ]
  if command -v sha256sum >/dev/null; then hash=$(sha256sum "$HOME/bundle"); else hash=$(shasum -a 256 "$HOME/bundle"); fi
  HASH="${hash%% *}" bash scripts/go-update.sh update
  [ "$(go version)" = go1.2.4 ]
  [ "$(gofmt)" = go1.2.4 ]
  [ -x "$base/bin/go" ]
}

@test "another transaction blocks link and rollback without taking its lock" {
  mkdir -p "$XDG_STATE_HOME/dotfiles/install.lock"
  for mode in apply --rollback --root-only; do
    run bash scripts/link.sh "$mode"
    [ "$status" -ne 0 ]
    [[ "$output" == *install.lock* ]]
    [ -d "$XDG_STATE_HOME/dotfiles/install.lock" ]
  done
  [ ! -e "$HOME/.dotfiles" ]
}

@test "a changed installer cannot execute" {
  mkdir "$HOME/bin"
  cat > "$HOME/bin/curl" <<'STUB'
#!/bin/sh
while [ "$1" != "-o" ]; do shift; done
echo 'touch "$HOME/executed"' > "$2"
STUB
  chmod +x "$HOME/bin/curl"
  run env PATH="$HOME/bin:$PATH" bash scripts/verified-install.sh rustup
  [ "$status" -ne 0 ]
  [[ "$output" == *mismatch* ]]
  [ ! -f "$HOME/executed" ]
}
