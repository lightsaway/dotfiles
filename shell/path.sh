if [[ -n "${ZSH_VERSION:-}" ]]; then
    typeset -U path PATH
fi

if [[ "$OSTYPE" == darwin* && -z "${HOMEBREW_PREFIX:-}" ]]; then
    for _brew in /opt/homebrew/bin/brew /usr/local/bin/brew; do
        if [[ -x "$_brew" ]]; then
            eval "$("$_brew" shellenv)"
            break
        fi
    done
    unset _brew
fi

export PNPM_HOME="${PNPM_HOME:-$HOME/.local/share/pnpm}"
export BUN_INSTALL="${BUN_INSTALL:-$HOME/.bun}"
for _bin in "$GOPATH/bin" "$HOME/.cargo/bin" "$PNPM_HOME" "$BUN_INSTALL/bin"; do
    case ":$PATH:" in
        *":$_bin:"*) ;;
        *) [[ -d "$_bin" ]] && PATH="$_bin:$PATH" ;;
    esac
done
_dotfiles_prepend_path() {
    local dirs=":$PATH:"
    while [[ $dirs == *":$1:"* ]]; do
        dirs=${dirs/":$1:"/:}
    done
    PATH="$1${dirs%:}"
}
source "$DOT_FOLDER/shell/tools.sh"
# Keep user-installed executables ahead of package managers.
if [[ -d "$HOME/.local/bin" ]]; then _dotfiles_prepend_path "$HOME/.local/bin"; fi
unset -f _dotfiles_prepend_path
export PATH
unset _bin

# Older profiles exported Homebrew's GOROOT even for user-installed Go.
case "${GOROOT:-}" in
    /opt/homebrew/opt/go/libexec|/usr/local/opt/go/libexec)
        if [[ "$(command -v go)" == "$HOME/.local/bin/go" ]]; then
            unset GOROOT
        fi ;;
esac
