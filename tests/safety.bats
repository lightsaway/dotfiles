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
  printf '#!/bin/sh\necho "$@"\n' > "$HOME/brew"
  chmod +x "$HOME/brew"
  run env PATH="$HOME:$PATH" APPLY=1 make brew-cleanup
  [ "$status" -eq 0 ]
  [[ "$output" != *--force* && "$output" != *--prune=all* ]]
  run env PATH="$HOME:$PATH" make brew-cleanup APPLY=1
  [[ "$output" == *--force* && "$output" == *--prune=all* ]]
}
