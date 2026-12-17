#!/usr/bin/env bash
[[ -z ${_dotfiles_env_loaded:-} ]] || return 0
_dotfiles_env_loaded=1

# Dotfiles location
export DOT_FOLDER="${HOME}/.dotfiles"

# XDG Base Directories
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"

# Keep existing histories and caches in place. New hosts use XDG paths.
if [[ ! -e "$HOME/.npm" ]]; then
    export npm_config_cache="${npm_config_cache:-$XDG_CACHE_HOME/npm}"
fi
if [[ ! -e "$HOME/.lesshst" ]]; then
    export LESSHISTFILE="${LESSHISTFILE:-$XDG_STATE_HOME/lesshst}"
fi

# Editor
if command -v vim >/dev/null; then
    export EDITOR="${EDITOR:-vim}"
else
    export EDITOR="${EDITOR:-vi}"
fi
export GIT_EDITOR="${GIT_EDITOR:-$EDITOR}"

# Go
export GOPATH="${GOPATH:-$HOME/golang}"

# Home Manager supplies its own Oh My Zsh paths.
export ZSH="${ZSH:-$DOT_FOLDER/oh-my-zsh}"
export ZSH_CUSTOM="${ZSH_CUSTOM:-$ZSH/custom}"

source "$DOT_FOLDER/shell/path.sh"
