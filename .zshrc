[[ $- == *i* && -z ${_dotfiles_zsh_loaded:-} ]] || return 0
_dotfiles_zsh_loaded=1
source "$HOME/.profile"
source "$DOT_FOLDER/shell/zsh/plugins.zsh"
source "$DOT_FOLDER/shell/interactive.sh"
source "$DOT_FOLDER/shell/zsh/integrations.zsh"
