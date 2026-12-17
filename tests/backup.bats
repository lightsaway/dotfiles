setup() {
  command -v age >/dev/null && command -v age-keygen >/dev/null || skip 'Install age'
  cd "$BATS_TEST_DIRNAME/.."
  export HOME="$BATS_TEST_TMPDIR/test home"
  mkdir "$HOME"
  echo example > "$HOME/.extra"
  echo work > "$HOME/.gitconfig-work"
  echo ignore > "$HOME/.other"
}

@test "private backups decrypt, restore missing files only and never overwrite changes" {
  python3 scripts/private-backup.py backup
  [ -s "$HOME/.config/dotfiles/backup.key" ]
  unlink "$HOME/.extra"
  unlink "$HOME/.other"
  python3 scripts/private-backup.py restore
  [ ! -e "$HOME/.extra" ]
  echo changed > "$HOME/.gitconfig-work"
  run python3 scripts/private-backup.py restore --apply
  [ "$status" -ne 0 ]
  [ ! -e "$HOME/.extra" ]
  [ "$(cat "$HOME/.gitconfig-work")" = changed ]
  echo work > "$HOME/.gitconfig-work"
  python3 scripts/private-backup.py restore --apply
  [ "$(cat "$HOME/.extra")" = example ]
  [ ! -e "$HOME/.other" ]
}

@test "private backup rejects symlinks and corrupted snapshots" {
  ln -s "$HOME/.other" "$HOME/.gitconfig-link"
  run python3 scripts/private-backup.py backup
  [ "$status" -ne 0 ]
  unlink "$HOME/.gitconfig-link"
  python3 scripts/private-backup.py backup
  unlink "$HOME/.extra"
  printf broken > "$HOME"/.local/state/dotfiles/private/*.age
  run python3 scripts/private-backup.py restore --apply
  [ "$status" -ne 0 ]
  [ ! -e "$HOME/.extra" ]
}
