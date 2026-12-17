ZSH_THEME=""  # Prompt handled by Starship
plugins=(git kubectl docker dotenv docker-compose tmux)

if [[ -f "$ZSH/oh-my-zsh.sh" ]]; then
  source "$ZSH/oh-my-zsh.sh"
elif (( ! $+functions[compdef] )); then
  autoload -Uz compinit
  compinit -i -d "${ZDOTDIR:-$HOME}/.zcompdump-$ZSH_VERSION"
fi

_load_zsh_plugin() {
  local name=$1 file
  for file in "$ZSH_CUSTOM/plugins/$name/$name.zsh" "${HOMEBREW_PREFIX:-/opt/homebrew}/share/$name/$name.zsh"; do
    if [[ -r "$file" ]]; then
      source "$file"
      return
    fi
  done
}
_load_zsh_plugin zsh-autosuggestions
