# Interactive command manifest. Source in a subshell to inspect the caller's
# aliases and functions without running them or altering the session.
errors=0
checked=0

problem() {
  printf 'ERROR: %s\n' "$*" >&2
  errors=$((errors + 1))
}

# Look past aliases (e.g. dig=doggo) when deciding which tools are installed.
installed() {
  if [[ -n ${ZSH_VERSION:-} ]]; then
    whence -p "$1" >/dev/null
  else
    type -P "$1" >/dev/null
  fi
}

# Compare the shell's own quoting, including trailing spaces.
alias_matches() {
  [[ $(builtin alias -- "$1") == "$(builtin alias -- "$1=$2" && builtin alias -- "$1")" ]]
}

expect() {
  local kind=$1 name has_alias has_function
  shift
  for name in "$@"; do
    checked=$((checked + 1))
    has_alias=no
    has_function=no
    builtin alias -- "$name" >/dev/null 2>&1 && has_alias=yes
    typeset -f -- "$name" >/dev/null 2>&1 && has_function=yes
    if [[ $has_alias == yes && $has_function == yes ]]; then
      # The trailing space expands the next word while preserving the wrapper.
      if [[ $name == sudo ]] && alias_matches sudo 'sudo '; then
        printf 'sudo delegates to a shell function (inspect with typeset -f sudo)\n'
        continue
      fi
      problem "collision: $name is both an alias and a function"
    elif [[ $kind == alias && $has_alias == no || $kind == function && $has_function == no ]]; then
      problem "missing $kind $name"
    fi
  done
}

binding() {
  local before=$errors
  expect alias "$1"
  if ((errors == before)) && ! alias_matches "$1" "$2"; then
    problem "changed alias $1 (expected $2)"
  fi
}

expect alias .. ... .... ..... '~' - dl dt p lg k h j_log_pretty pods l la ls serve dps
expect alias grep fgrep egrep week urlencode map reload path
binding sudo 'sudo '
binding g git
binding gs 'git status'
binding gd 'git diff'
binding gl 'git log --oneline -20'
binding gp 'git push'
binding dc 'docker compose'
expect function dot cache mkd targz fs gdiff incognito cpwd dataurl server gz json digga
expect function escape getcertnames v restart tre kfk_send kfk_read wav2mp3 wav2ogg wavDrop oggDrop cleanup

if [[ -d $HOME/Dropbox || -d $HOME/Library/CloudStorage/Dropbox || -d $HOME/Documents/Dropbox ]]; then
  expect alias d
fi
if installed eza; then expect alias lt ll; else expect alias lsd; fi
if installed bat; then
  expect alias cat
  if installed fzf; then expect alias preview; fi
fi
if installed dust; then binding du dust; fi
if installed duf; then binding df duf; fi
if installed procs; then binding ps procs; fi
if installed doggo; then binding dig doggo; fi
if installed fd; then binding f fd; fi
if installed dig; then
  expect alias publicip
  if [[ $OSTYPE == darwin* ]] && ! installed ip; then expect alias ip; fi
fi
if ! installed hd; then expect alias hd; fi
if ! installed md5sum; then expect alias md5sum; fi
if ! installed sha1sum; then expect alias sha1sum; fi
if installed lwp-request; then expect alias GET HEAD POST PUT DELETE TRACE OPTIONS; fi
if installed grunt; then expect alias grunt; fi

if [[ -n ${ZSH_VERSION:-} && -n ${_dotfiles_zsh_loaded:-} ]] && installed thefuck; then
  expect function fuck
fi
if installed zoxide; then
  expect function j z zi
  if typeset -f j >/dev/null && [[ $(typeset -f j) != *'z "$@"'* ]]; then
    problem 'collision: j does not forward to zoxide'
  fi
elif [[ -n ${HOMEBREW_PREFIX:-} && -s $HOMEBREW_PREFIX/etc/autojump.sh ]]; then
  expect function j
fi
if [[ -s ${NVM_DIR:-$HOME/.nvm}/nvm.sh || -n ${_dotfiles_nvm_loader:-} ]]; then expect function nvm; fi
if [[ -s ${SDKMAN_DIR:-$HOME/.sdkman}/bin/sdkman-init.sh ]]; then expect function sdk; fi

case "$(uname -s)" in
  Darwin)
    expect function cdf s localip ips ifactive o
    expect alias update flush lscleanup c emptytrash show hide hidedesktop showdesktop
    expect alias spotoff spoton plistbuddy stfu pumpitup chromekill afk
    if [[ -d /Applications/Google\ Chrome.app ]]; then expect alias chrome; fi
    if [[ -d /Applications/Google\ Chrome\ Canary.app ]]; then expect alias canary; fi
    if [[ -e /System/Library/Frameworks/JavaScriptCore.framework/Versions/A/Resources/jsc ]]; then expect alias jsc; fi
    if installed wdutil; then expect alias wifiinfo; fi
    if [[ -x /Applications/Sublime\ Text.app/Contents/SharedSupport/bin/subl ]]; then expect alias subl; fi
    if installed code || [[ -x /Applications/Visual\ Studio\ Code.app/Contents/Resources/app/bin/code ]]; then expect alias vsc; fi
    ;;
  Linux | FreeBSD | OpenBSD | NetBSD | DragonFly)
    expect alias flush afk
    if installed apt; then expect alias update; fi
    if installed xdg-open; then expect alias open; fi
    if installed gio; then expect alias emptytrash; fi
    if installed code; then expect alias vsc; fi
    if [[ -n ${WAYLAND_DISPLAY:-} ]] && installed wl-copy && installed wl-paste; then
      expect alias pbcopy pbpaste c
    elif [[ -n ${DISPLAY:-} ]] && installed xclip; then
      expect alias pbcopy pbpaste c
    elif installed pbcopy; then
      expect alias c
    fi
    if installed ip; then
      expect function localip ips
      expect alias ifactive
    elif installed ifconfig; then
      expect function ips
      expect alias localip ifactive
    fi
    ;;
esac

# Aliases may be defined before a workstation has its optional tools.
# Report unavailable commands separately from a broken shell configuration.
for pair in lg:lazygit k/pods:kubectl j_log_pretty:jq dc/dps:docker serve/urlencode:python3; do
  if ! installed "${pair#*:}"; then
    printf 'Optional tool missing: %s (used by %s)\n' "${pair#*:}" "${pair%:*}"
  fi
done
if ! installed zoxide && ! command -v j >/dev/null; then
  echo 'Optional tool missing: zoxide (directory jumping unavailable)'
elif installed zoxide && ! installed fzf; then
  echo 'Optional tool missing: fzf (used by zi)'
fi

if ((errors)); then
  printf 'Shell shortcut issues: %d (%d checked). Reload after updating dotfiles.\n' "$errors" "$checked" >&2
  return 1
fi
printf 'Shell shortcuts OK (%d checked)\n' "$checked"
