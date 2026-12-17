# Shared interactive commands load after framework aliases.
[[ $- == *i* && -z ${_dotfiles_interactive_loaded:-} ]] || return 0
_dotfiles_interactive_loaded=1

# Source aliases and functions based on OS
_DOTFILES_SHELL="${DOT_FOLDER}/shell"

[[ -f "${_DOTFILES_SHELL}/aliases/common.sh" ]] && source "${_DOTFILES_SHELL}/aliases/common.sh"

# The Dropbox alias takes precedence over Oh My Zsh's directory stack.
# Keep other providers visible to the collision check in dot doctor.
if [[ -n ${ZSH_VERSION:-} && -n ${ZSH:-} ]] && [[ ${aliases[d]:-} == *Dropbox* ]]; then
  if [[ ${functions_source[d]:-} == "$ZSH/lib/directories.zsh" ]]; then
    unfunction d
    if [[ ${_comps[d]:-} == _dirs ]]; then compdef -d d; fi
  fi
fi

case "$(uname -s)" in
  Darwin)
    [[ -f "${_DOTFILES_SHELL}/aliases/darwin.sh" ]] && source "${_DOTFILES_SHELL}/aliases/darwin.sh"
    [[ -f "${_DOTFILES_SHELL}/functions/darwin.sh" ]] && source "${_DOTFILES_SHELL}/functions/darwin.sh"
    ;;
  Linux | FreeBSD | OpenBSD | NetBSD | DragonFly)
    [[ -f "${_DOTFILES_SHELL}/aliases/linux.sh" ]] && source "${_DOTFILES_SHELL}/aliases/linux.sh"
    ;;
esac
[[ -f "${_DOTFILES_SHELL}/functions/common.sh" ]] && source "${_DOTFILES_SHELL}/functions/common.sh"
unset _DOTFILES_SHELL

# Keep the Autojump shortcut while sharing zoxide's history and directory hook.
if command -v zoxide >/dev/null; then
  if ! typeset -f z >/dev/null; then
    if [[ -n ${ZSH_VERSION:-} ]]; then
      eval "$(zoxide init zsh)"
    else
      eval "$(zoxide init bash)"
    fi
  fi
  if typeset -f z >/dev/null && ! command -v j >/dev/null; then
    function j() { z "$@"; }
  fi
elif [[ -n ${HOMEBREW_PREFIX:-} && -s "$HOMEBREW_PREFIX/etc/autojump.sh" ]]; then
  source "$HOMEBREW_PREFIX/etc/autojump.sh"
fi

# Load only NVM's lightweight completion after shell completion is initialized.
if command -v nvm >/dev/null; then
  for _completion in "$NVM_DIR/bash_completion" "${HOMEBREW_PREFIX:-/opt/homebrew}/opt/nvm/etc/bash_completion.d/nvm" /usr/local/opt/nvm/etc/bash_completion.d/nvm; do
    if [[ -r "$_completion" ]]; then
      source "$_completion"
      break
    fi
  done
  unset _completion
fi

source "$DOT_FOLDER/shell/commands.sh"

# One local file check. Never run a health check on startup.
if [[ -t 0 && -t 2 && $- != *c* && -s "$HOME/.local/state/dotfiles/health.attention" ]]; then
  printf '%s\n' 'Workstation checks need attention. Run dot report.' >&2
fi
