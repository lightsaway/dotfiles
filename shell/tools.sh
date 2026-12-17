# Use the selected Node binary immediately. Resolve dynamic aliases through NVM.
_dotfiles_node() {
    local loader version bin=""
    for loader in "${NVM_DIR:-$HOME/.nvm}/nvm.sh" "${HOMEBREW_PREFIX:-/opt/homebrew}/opt/nvm/nvm.sh" /usr/local/opt/nvm/nvm.sh; do
        [[ -s "$loader" ]] && break
    done
    [[ -s "$loader" ]] || return 0
    export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
    if [[ ${NVM_BIN:-} == "$NVM_DIR"/versions/node/*/bin && -x "$NVM_BIN/node" ]]; then
        bin=$NVM_BIN
    elif [[ -r "$NVM_DIR/alias/default" ]]; then
        version=$(<"$NVM_DIR/alias/default")
        if [[ $version =~ ^v?[0-9]+[.][0-9]+[.][0-9]+$ ]]; then
            bin="$NVM_DIR/versions/node/v${version#v}/bin"
        fi
    fi
    if [[ -z $bin || ! -x "$bin/node" ]]; then
        source "$loader"
        return
    fi
    export NVM_BIN="$bin" NVM_INC="${bin%/bin}/include/node"
    _dotfiles_prepend_path "$bin"
    _dotfiles_nvm_loader=$loader
    nvm() {
        unset -f nvm
        source "$_dotfiles_nvm_loader" --no-use || return
        unset _dotfiles_nvm_loader
        nvm "$@"
    }
}
_dotfiles_node
unset -f _dotfiles_node

# Expose installed SDKs without starting the SDKMAN command framework.
[[ -s "${SDKMAN_DIR:-$HOME/.sdkman}/bin/sdkman-init.sh" ]] || return 0
export SDKMAN_DIR="${SDKMAN_DIR:-$HOME/.sdkman}"
export SDKMAN_CANDIDATES_DIR="$SDKMAN_DIR/candidates"
_dotfiles_sdk_paths() {
    local candidate name bin
    if [[ -n ${ZSH_VERSION:-} ]]; then setopt localoptions nullglob; fi
    for candidate in "$SDKMAN_CANDIDATES_DIR"/*/current; do
        [[ -d "$candidate" ]] || continue
        name=${candidate%/current}
        name=${name##*/}
        bin=$candidate
        [[ ! -d "$candidate/bin" ]] || bin="$candidate/bin"
        case ":$PATH:" in *":$bin:"*) ;; *) PATH="$bin:$PATH" ;; esac
        case "$name" in
            java) export JAVA_HOME="$candidate" ;;
            scala) export SCALA_HOME="$candidate" ;;
            sbt) export SBT_HOME="$candidate" ;;
            [a-z]*)
                if [[ $name != *[!a-z0-9_]* ]]; then
                    export "$(printf %s "$name" | tr '[:lower:]' '[:upper:]')_HOME=$candidate"
                fi ;;
        esac
    done
}
_dotfiles_sdk_paths
unset -f _dotfiles_sdk_paths

if [[ $- == *i* ]]; then
    sdk() {
        unset -f sdk
        source "$SDKMAN_DIR/bin/sdkman-init.sh" || return
        sdk "$@"
    }
fi
