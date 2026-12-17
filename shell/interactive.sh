# Shared interactive commands load after framework aliases.
[[ $- == *i* && -z ${_dotfiles_interactive_loaded:-} ]] || return 0
_dotfiles_interactive_loaded=1

# Source aliases and functions based on OS
_DOTFILES_SHELL="${DOT_FOLDER}/shell"

[[ -f "${_DOTFILES_SHELL}/aliases/common.sh" ]] && source "${_DOTFILES_SHELL}/aliases/common.sh"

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
