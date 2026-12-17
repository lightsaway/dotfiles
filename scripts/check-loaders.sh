#!/usr/bin/env bash
# Run inside check.sh's temporary portable installation.
set -euo pipefail
[[ "$HOME/.dotfiles" -ef "$PWD" && -n "${DOTFILES_TEST_ROOT:-}" && "$HOME" == "$DOTFILES_TEST_ROOT/test home" ]]
mkdir -p "$HOME/brew/etc/profile.d" "$HOME/.sdkman/bin" "$HOME/.sdkman/candidates/java/current/bin"
echo 'COMPLETION_COUNT=$((${COMPLETION_COUNT:-0}+1))' > "$HOME/brew/etc/profile.d/bash_completion.sh"
echo 'EXTRA_COUNT=$((${EXTRA_COUNT:-0}+1))' > "$HOME/.extra"
cat > "$HOME/.sdkman/bin/sdkman-init.sh" <<'SDK'
SDK_COUNT=$((${SDK_COUNT:-0}+1))
sdk() { echo "$1" > "$HOME/sdk-result"; }
SDK
mkdir -p "$HOME/.nvm/versions/node/v20.1.0/bin" "$HOME/.nvm/alias"
ln -s /usr/bin/true "$HOME/.nvm/versions/node/v20.1.0/bin/node"
echo v20.1.0 > "$HOME/.nvm/alias/default"
cat > "$HOME/.nvm/nvm.sh" <<'NVM'
NVM_COUNT=$((${NVM_COUNT:-0}+1))
nvm() { echo "$1" > "$HOME/nvm-result"; }
NVM
echo 'ALIAS_COUNT=$((${ALIAS_COUNT:-0}+1))' >> shell/aliases/common.sh
check_loader() {
  local shell=$1 mode=$2 entry=$3 option=$4
  env -i HOME="$HOME" SHELL="$shell" PATH="/usr/bin:$HOME/.local/bin:/bin:$HOME/.local/bin" TERM=dumb \
    HOMEBREW_PREFIX="$HOME/brew" "$shell" "$option" "$mode" '
    source "$HOME/$1" || exit 20
    source "$HOME/$1" || exit 21
    [[ $EXTRA_COUNT == 1 && -z ${SDK_COUNT:-} ]] || exit 22
    [[ $JAVA_HOME == "$HOME/.sdkman/candidates/java/current" ]] || exit 23
    [[ :$PATH: == *":$JAVA_HOME/bin:"* ]] || exit 24
    [[ $PATH != *"$HOME/.local/bin:"*"$HOME/.local/bin"* ]] || exit 25
    [[ -z ${NVM_COUNT:-} && $(command -v node) == "$HOME/.nvm/versions/node/v20.1.0/bin/node" ]] || exit 33
    nvm first && nvm second || exit 34
    [[ $NVM_COUNT == 1 && $(<"$HOME/nvm-result") == second ]] || exit 35
    if [[ $- == *i* ]]; then
      [[ $ALIAS_COUNT == 1 ]] || { echo "$SHELL $1 aliases=$ALIAS_COUNT"; exit 26; }
      if [[ -n ${BASH_VERSION:-} ]]; then
        [[ $COMPLETION_COUNT == 1 ]] || exit 27
      else
        type compdef >/dev/null || exit 28
      fi
      sdk first && sdk second || exit 29
      [[ $SDK_COUNT == 1 && $(<"$HOME/sdk-result") == second ]] || exit 30
    else
      [[ -z ${COMPLETION_COUNT:-}${ALIAS_COUNT:-}${HISTCONTROL:-} ]] || exit 31
    fi
  ' check "$entry" </dev/null
}
for shell in /bin/bash "$(command -v bash)"; do
  check_loader "$shell" -ic .bashrc --norc
  check_loader "$shell" -lic .bash_profile --noprofile
  check_loader "$shell" -lc .bash_profile --noprofile
done
if command -v zsh >/dev/null; then
  check_loader zsh -lc .zprofile -f
  check_loader zsh -ic .zshrc -f
  mkdir -p "$HOME/.dotfiles/oh-my-zsh"
  printf '%s\n' 'alias gl="git pull"' 'compdef() { :; }' > "$HOME/.dotfiles/oh-my-zsh/oh-my-zsh.sh"
  env -i HOME="$HOME" PATH=/usr/bin:/bin HOMEBREW_PREFIX=/nonexistent TERM=dumb zsh -flic '
    source ~/.zprofile && source ~/.zshrc && source ~/.zshrc || exit 32
    [[ $EXTRA_COUNT == 1 && $ALIAS_COUNT == 1 && $aliases[gl] == "git log --oneline -20" ]]
  ' </dev/null
fi
echo 'Shell loader checks passed'
