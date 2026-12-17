# Prompt
# =============================================================================
if command -v starship &>/dev/null; then
  eval "$(starship init zsh)"
fi

# =============================================================================
# Key bindings
# =============================================================================
bindkey "\e\e[D" backward-word
bindkey "\e\e[C" forward-word

# =============================================================================
# Tool integrations
# =============================================================================

if command -v zoxide &>/dev/null; then
  eval "$(zoxide init zsh)"
elif [[ -n "$HOMEBREW_PREFIX" && -s "$HOMEBREW_PREFIX/etc/autojump.sh" ]]; then
  source "$HOMEBREW_PREFIX/etc/autojump.sh"
fi

# thefuck
if command -v thefuck &>/dev/null; then
  # Avoid starting Python for every interactive shell.
  function fuck() {
    local init
    init=$(TF_SHELL=zsh thefuck --alias) || return
    unfunction fuck
    eval "$init" && fuck "$@"
  }
fi

# fzf
if command -v fzf &>/dev/null; then
  eval "$(fzf --zsh 2>/dev/null)" || true
fi

# atuin (shell history)
if command -v atuin &>/dev/null; then
  eval "$(atuin init zsh)"
fi

# direnv
if command -v direnv &>/dev/null; then
  eval "$(direnv hook zsh)"
fi

[[ -s "$BUN_INSTALL/_bun" ]] && source "$BUN_INSTALL/_bun"
_load_zsh_plugin zsh-syntax-highlighting
unfunction _load_zsh_plugin
