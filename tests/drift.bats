setup() {
  cd "$BATS_TEST_TMPDIR"
  mkdir scripts bin
  cp "$BATS_TEST_DIRNAME/../scripts/drift.py" scripts/
  echo 'exit 0' > scripts/link.sh
  printf 'brew "shared" unless false\ncask "app"\n' > .brewfile
  export PATH="$PWD/bin:$PATH"
  cat > bin/brew <<'STUB'
#!/bin/sh
case "$*" in
  "list --formula --installed-on-request") printf 'shared\nlocal-tool\n' ;;
  "list --cask") printf 'app\nlocal-app\n' ;;
  *) exit 2 ;;
esac
STUB
  chmod +x bin/brew
}

@test "drift detects unexpected packages with or without a local Brewfile" {
  run python3 scripts/drift.py
  [ "$status" -eq 1 ]
  [[ "$output" == *local-tool*local-app* ]]
  printf '# Local installs\n\nbrew "local-tool"\ncask "local-app"\n' > .brewfile.local
  run python3 scripts/drift.py
  [ "$status" -eq 0 ]
  echo 'cask "local-app"' > .brewfile.local
  run python3 scripts/drift.py
  [ "$status" -eq 1 ]
  [[ "$output" == *local-tool* && "$output" != *local-app* ]]
}

@test "malformed local entries are reported without executing them" {
  printf 'brew "local-tool"\ncask "local-app"\nsystem("touch unexpected")\n' > .brewfile.local
  run python3 scripts/drift.py
  [ "$status" -ne 0 ]
  [[ "$output" == *".brewfile.local:3"* ]]
  [ ! -e unexpected ]
}

@test "Homebrew Bundle reads local declarations relative to the shared file" {
  export PATH="${PATH#*:}" HOMEBREW_NO_AUTO_UPDATE=1
  command -v brew >/dev/null || skip "Homebrew unavailable"
  cp "$BATS_TEST_DIRNAME/../.brewfile" .
  cd bin
  run brew bundle list --all --file="$BATS_TEST_TMPDIR/.brewfile"
  [ "$status" -eq 0 ]
  [[ "$output" == *cmake* && "$output" != *local-tool* ]]
  printf 'brew "local-tool"\ncask "local-app"\n' > ../.brewfile.local
  run brew bundle list --all --file="$BATS_TEST_TMPDIR/.brewfile"
  [ "$status" -eq 0 ]
  [[ "$output" == *local-tool* && "$output" == *local-app* ]]
  echo 'system("touch unexpected")' >> ../.brewfile.local
  run brew bundle list --all --file="$BATS_TEST_TMPDIR/.brewfile"
  [ "$status" -ne 0 ]
  [[ "$output" == *".brewfile.local:3"* ]]
  [ ! -e unexpected ]
}
