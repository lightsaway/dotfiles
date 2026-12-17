setup() {
  cd "$BATS_TEST_DIRNAME/.."
  export HOME="$BATS_TEST_TMPDIR/report home"
  export PATH="$HOME/bin:$PATH"
  root="$HOME/.dotfiles"
  state="$HOME/.local/state/dotfiles"
  mkdir -p "$HOME/bin" "$root/scripts" "$state/private"
  cp scripts/{dot.sh,health.sh} "$root/scripts/"
  if [ -f scripts/reports.py ]; then cp scripts/reports.py "$root/scripts/"; fi
  echo 'echo "Workstation OK"' > "$root/scripts/doctor.sh"
  echo 'print("Links OK")' > "$root/scripts/drift.py"
  echo 'print("Backups OK")' > "$root/scripts/private-backup.py"
  printf '#!/bin/sh\necho "Available updates checked"\n' > "$HOME/bin/make"
  printf '#!/bin/sh\necho called >> "$HOME/notified"\n' > "$HOME/bin/osascript"
  cp "$HOME/bin/osascript" "$HOME/bin/notify-send"
  chmod +x "$HOME/bin/"*
}
cli() { bash "$root/scripts/dot.sh" "$@"; }

@test "health summarizes the saved report, history and diffs do not rerun checks" {
  run cli health
  [ "$status" -eq 0 ]
  [[ "$output" == *"Healthy"*"dot report --full"* ]]
  run cli report --full
  [[ "$output" == *"$(cat "$state/health.log")"* ]]
  run cli health --quiet
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  run cli report --diff
  [[ "$output" == *"No changes"* ]]
  echo 'echo "Workstation changed"' > "$root/scripts/doctor.sh"
  cli health --quiet
  unlink "$root/scripts/doctor.sh"
  run cli report --diff
  [[ "$output" == *"-Workstation OK"*"+Workstation changed"* ]]
  run cli report 2 --full
  [[ "$output" == *"Workstation OK"* ]]
  run cli history
  [ "${#lines[@]}" -eq 3 ]
  [ ! -e "$HOME/notified" ]
}

@test "migrates a legacy report and expires only dated reports after 30 days" {
  echo 'Previous health result' > "$state/health.log"
  mkdir -p "$state/reports"
  touch "$state/reports/20000101T000000.000000Z.log" "$state/reports/notes.log"
  run cli report
  [[ "$output" == *"Previous health result"* ]]
  cli health --quiet
  run cli report 2
  [[ "$output" == *"Previous health result"* ]]
  [ ! -e "$state/reports/20000101T000000.000000Z.log" ]
  [ -e "$state/reports/notes.log" ]
  run cli report ../health.log
  [ "$status" -ne 0 ]
}

@test "notify only on new issues, clear warnings on recovery" {
  echo 'print("New package"); exit(1)' > "$root/scripts/drift.py"
  run cli health
  [ "$status" -eq 1 ]
  [[ "$output" == *"Needs attention"*"Changes"*"New package"* ]]
  [ -s "$state/health.attention" ]
  run cli health --quiet
  [ "$status" -eq 1 ]
  [ "$(wc -l < "$HOME/notified")" -eq 1 ]
  echo 'print("Links OK")' > "$root/scripts/drift.py"
  cli health --quiet
  [ ! -e "$state/health.attention" ]
  [ "$(wc -l < "$HOME/notified")" -eq 1 ]
}

@test "empty history gives guidance and malformed arguments do not launch checks" {
  run cli history
  [[ "$output" == *"dot health"* ]]
  run cli health unexpected
  [ "$status" -eq 2 ]
  [ ! -e "$state/health.log" ]
}

@test "summary counts tools, drift, backups and updates without listing them" {
  echo 'printf "Portable links OK\ngit          /bin/git\nnode         /bin/node\n"' > "$root/scripts/doctor.sh"
  echo 'print("brew entries outside .brewfile (2): secret-tool, other"); exit(1)' > "$root/scripts/drift.py"
  echo 'print("Unchanged /private/file")' > "$root/scripts/private-backup.py"
  printf '#!/bin/sh\necho outdated-app\necho outdated-tool\n' > "$HOME/bin/make"
  run cli health
  [ "$status" -eq 1 ]
  [[ "$output" == *"2 tools"*"2 formulae"*"1 file"*"2 packages"* ]]
  [[ "$output" != *"/bin/"* && "$output" != *"secret-tool"* && "$output" != *"outdated-app"* ]]
  summary=$output
  run cli report
  [ "$output" = "$summary" ]
  run cli report --full
  [[ "$output" == *"/bin/git"*"secret-tool"*"outdated-app"* ]]
  run cli health --full
  [ "$status" -eq 1 ]
  [[ "$output" == *"/bin/node"*"health.log"* ]]
}
