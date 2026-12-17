# Bash and Zsh share the environment. Other login shells can read this safely.
if [ -z "${BASH_VERSION:-}" ] && [ -z "${ZSH_VERSION:-}" ]; then
    return 0
fi
if [ -z "${_dotfiles_profile_loaded:-}" ]; then
    _dotfiles_profile_loaded=1
    . "$HOME/.dotfiles/shell/env.sh"
    if [ -r "$HOME/.extra" ]; then . "$HOME/.extra"; fi
fi
