[[ $- == *i* && -z ${_dotfiles_bash_loaded:-} ]] || return 0
_dotfiles_bash_loaded=1
source "$HOME/.profile"
source "$DOT_FOLDER/shell/bash/history.sh"
source "$DOT_FOLDER/shell/bash/completion.sh"
source "$DOT_FOLDER/shell/interactive.sh"
