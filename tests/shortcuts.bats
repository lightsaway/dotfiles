setup() {
  cd "$BATS_TEST_DIRNAME/.."
  export HOME="$BATS_TEST_TMPDIR/shell home" DOT_FOLDER="$PWD"
  export HOMEBREW_PREFIX="$HOME/brew"
  mkdir -p "$HOME/bin" "$HOMEBREW_PREFIX/etc"
  for tool in uname ls bash; do ln -s "$(command -v "$tool")" "$HOME/bin/$tool"; done
  printf '#!/bin/sh\necho "Workstation checked"\n' > "$HOME/bin/make"
  chmod +x "$HOME/bin/make"
  ln -s "$DOT_FOLDER" "$HOME/.dotfiles"
}

# A minimal PATH makes installed tools on the developer machine irrelevant.
both_shells() {
  local shell
  for shell in bash zsh; do
    command -v "$shell" >/dev/null || continue
    local opts=(--norc)
    if [[ $shell == zsh ]]; then opts=(-f); fi
    run env -i HOME="$HOME" DOT_FOLDER="$DOT_FOLDER" HOMEBREW_PREFIX="$HOMEBREW_PREFIX" \
      PATH="$HOME/bin" TERM=dumb "$(command -v "$shell")" "${opts[@]}" -ic "$1"
    echo "$shell: $output"
    [ "$status" -eq 0 ] || return 1
  done
}

@test "doctor sees missing commands, conflicting aliases and changed Git behavior in the calling shell" {
  both_shells '
    source "$DOT_FOLDER/shell/interactive.sh" || exit 1
    report=$(dot doctor) || exit 2
    [[ $report == *"Optional tool missing: zoxide"* && $report == *"Optional tool missing: kubectl"* ]] || exit 5
    unalias gs
    alias gl="git pull"
    alias cache="echo blocked"
    unset -f mkd
    if report=$(dot doctor 2>&1); then exit 3; fi
    [[ $(alias gl) == *"git pull"* ]] || exit 4
    [[ $report == *"Workstation checked"* && $report == *"missing alias gs"* &&
       $report == *"changed alias gl"* && $report == *"collision: cache"* &&
       $report == *"missing function mkd"* ]]
  '
}

@test "optional commands follow installed tools and Autojump works without zoxide" {
  echo 'j() { cd "$HOME/$1"; }' > "$HOMEBREW_PREFIX/etc/autojump.sh"
  mkdir "$HOME/old project"
  for tool in bat fzf eza; do ln -s /usr/bin/true "$HOME/bin/$tool"; done
  both_shells '
    source "$DOT_FOLDER/shell/interactive.sh" || exit 1
    j "old project" && [[ $PWD -ef "$HOME/old project" ]] || exit 2
    dot doctor || exit 3
    unalias preview
    unset -f j
    if report=$(dot doctor 2>&1); then exit 4; fi
    [[ $report == *"missing alias preview"* && $report == *"missing function j"* ]]
  '
}

@test "zoxide takes priority after migration and doctor catches a missing j or conflicting z" {
  echo 'j() { echo legacy; }' > "$HOMEBREW_PREFIX/etc/autojump.sh"
  cat > "$HOME/bin/zoxide" <<'STUB'
#!/bin/sh
echo 'z() { echo "jump $*"; }'
echo 'zi() { :; }'
STUB
  chmod +x "$HOME/bin/zoxide"
  both_shells '
    source "$DOT_FOLDER/shell/interactive.sh" || exit 1
    [[ $(j pgmq) == "jump pgmq" ]] || exit 2
    dot doctor || exit 3
    unset -f j
    alias z="echo conflict"
    if report=$(dot doctor 2>&1); then exit 4; fi
    [[ $report == *"missing function j"* && $report == *"collision: z"* ]]
  '
}

@test "Dropbox takes precedence only when present over the Oh My Zsh directory stack" {
  command -v zsh >/dev/null || skip "Zsh unavailable"
  export ZSH="$HOME/oh-my-zsh"
  mkdir -p "$ZSH/lib"
  echo 'd() { echo directory-stack; }' > "$ZSH/lib/directories.zsh"
  for mode in absent present; do
    if [[ $mode == present ]]; then mkdir "$HOME/Dropbox"; fi
    run env -i HOME="$HOME" ZSH="$ZSH" DOT_FOLDER="$DOT_FOLDER" PATH="$HOME/bin" TERM=dumb \
      "$(command -v zsh)" -fic '
        source "$ZSH/lib/directories.zsh"
        source "$DOT_FOLDER/shell/interactive.sh"
        dot doctor || exit 1
        if [[ -d $HOME/Dropbox ]]; then
          eval d && [[ $PWD -ef "$HOME/Dropbox" ]]
        else
          [[ $(d) == directory-stack ]]
        fi
      '
    [ "$status" -eq 0 ]
  done
}

@test "real zoxide import keeps existing entries and restores Autojump paths in Bash and Zsh" {
  command -v zoxide >/dev/null || skip "zoxide unavailable"
  zoxide import autojump --help >/dev/null 2>&1 || skip "requires zoxide import autojump"
  export XDG_DATA_HOME="$HOME/.local/share" _ZO_DATA_DIR="$HOME/zoxide"
  unset _ZO_EXCLUDE_DIRS _ZO_RESOLVE_SYMLINKS
  mkdir -p "$HOME/Library/autojump" "$XDG_DATA_HOME/autojump" "$HOME/old pgmq" "$HOME/current"
  printf '10.0\t%s\n' "$HOME/old pgmq" > "$HOME/Library/autojump/autojump.txt"
  cp "$HOME/Library/autojump/autojump.txt" "$XDG_DATA_HOME/autojump/"
  zoxide add "$HOME/current"
  zoxide import autojump --merge
  ln -s "$(command -v zoxide)" "$HOME/bin/zoxide"
  both_shells '
    export _ZO_DATA_DIR="$HOME/zoxide"
    source "$DOT_FOLDER/shell/interactive.sh"
    j pgmq && [[ $PWD -ef "$HOME/old pgmq" ]] || exit 1
    z current && [[ $PWD -ef "$HOME/current" ]] || exit 2
    dot doctor
  '
}

@test "sudo passthrough preserves a shell wrapper and rejects redirected aliases" {
  both_shells '
    function sudo() { echo "wrapper $*"; }
    source "$DOT_FOLDER/shell/interactive.sh" || exit 1
    [[ $(eval "sudo gs") == "wrapper git status" ]] || exit 2
    dot doctor || exit 3
    alias sudo="echo redirected"
    if report=$(dot doctor 2>&1); then exit 4; fi
    [[ $report == *"collision: sudo"* ]]
  '
}
