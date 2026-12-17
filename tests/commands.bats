setup() {
  cd "$BATS_TEST_DIRNAME/.."
  export HOME="$BATS_TEST_TMPDIR/test home"
  export DOT_FOLDER="$HOME/.dotfiles"
  mkdir -p "$HOME/bin"
  ln -s "$PWD" "$DOT_FOLDER"
  export PATH="$HOME/bin:$PATH"
}

@test "dot works outside the repo, completes and preserves Graphviz" {
  printf '#!/bin/sh\necho graphviz\n' > "$HOME/bin/dot"
  chmod +x "$HOME/bin/dot"
  cd "$HOME"
  for shell in bash zsh; do
    command -v "$shell" >/dev/null || continue
    run "$shell" -fc '
      source "$DOT_FOLDER/shell/commands.sh"
      dot help | grep -q doctor || exit 1
      dot cache --help | grep -q docker || exit 2
      [[ $(dot -V) == graphviz ]] || exit 3
      if [[ -n ${ZSH_VERSION:-} ]]; then
        compadd() { echo "$@"; }
        CURRENT=3
        words=(dot cache "")
        _dotfiles_complete | grep -q cargo || exit 4
      else
        COMP_CWORD=2
        COMP_WORDS=(dot cache car)
        _dotfiles_complete
        [[ ${COMPREPLY[0]} == cargo ]] || exit 5
      fi
    '
    [ "$status" -eq 0 ]
  done
}

@test "cron is opt-in, repeatable, and preserves other jobs" {
  export SHELL=/bin/bash
  cat > "$HOME/bin/crontab" <<'STUB'
#!/bin/sh
if [ "$1" = -l ]; then cat "$HOME/jobs"; else cat > "$HOME/jobs"; fi
STUB
  chmod +x "$HOME/bin/crontab"
  echo '# keep' > "$HOME/jobs"
  bash scripts/dot.sh schedule
  [ "$(cat "$HOME/jobs")" = '# keep' ]
  bash scripts/dot.sh schedule --apply
  bash scripts/dot.sh schedule --apply
  grep -q "health --quiet" "$HOME/jobs"
  [ "$(grep -c managed-by-dotfiles-health "$HOME/jobs")" = 1 ]
  bash scripts/dot.sh schedule --remove --apply
  [ "$(cat "$HOME/jobs")" = '# keep' ]
}

@test "cache report sorts shared paths and ignores project overrides" {
  mkdir -p "$HOME/.cache/uv" "$HOME/.npm/_cacache" "$HOME/project"
  dd if=/dev/zero of="$HOME/.cache/uv/file" bs=1024 count=128 2>/dev/null
  run env UV_CACHE_DIR="$HOME/project" bash scripts/dot.sh cache status
  [ "$status" -eq 0 ]
  [[ "$output" == *"/.cache/uv"*"/.npm/_cacache"* ]]
  [[ "$output" != *"/project"* ]]
}

@test "j delegates to zoxide in both interactive shells and preserves argument boundaries" {
  cat > "$HOME/bin/zoxide" <<'STUB'
#!/bin/sh
case "$*" in
  'init bash'|'init zsh') echo 'z() { [[ $# == 2 && $1 == pgmq && $2 == "two words" ]] && cd "$HOME/pgmq"; }' ;;
  *) exit 1 ;;
esac
STUB
  chmod +x "$HOME/bin/zoxide"
  mkdir "$HOME/pgmq"
  for shell in bash zsh; do
    command -v "$shell" >/dev/null || continue
    opts=(--noprofile --norc)
    if [[ $shell == zsh ]]; then opts=(-f); fi
    run "$shell" "${opts[@]}" -ic '
      source "$DOT_FOLDER/shell/interactive.sh"
      j pgmq "two words" && [[ $PWD -ef "$HOME/pgmq" ]] || exit 1
      j missing && exit 1
      exit 0
    '
    [ "$status" -eq 0 ]
  done
}
