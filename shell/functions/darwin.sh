#!/usr/bin/env bash
# macOS-specific functions

# Change working directory to the top-most Finder window location
function cdf() {
	cd "$(osascript -e 'tell app "Finder" to POSIX path of (insertion location as alias)')";
}

# Prefer Sublime when installed, then VS Code or the configured editor.
function s() {
    if [[ $# == 0 ]]; then set -- .; fi
    if command -v subl >/dev/null; then
        subl "$@"
    elif command -v vsc >/dev/null; then
        vsc "$@"
    else
        "${EDITOR:-vi}" "$@"
    fi
}

function localip() {
    local interface
    interface=$(route -n get default 2>/dev/null | awk '/interface:/ {print $2; exit}')
    ipconfig getifaddr "${interface:-en0}"
}
function ips() { ifconfig -a | awk '$1 == "inet" || $1 == "inet6" {print $2}'; }
function ifactive() { ifconfig -a | awk '/^[^[:space:]]/ {name=$1} /status: active/ {print name}'; }

# `o` with no arguments opens the current directory, otherwise opens the given location
function o() {
	if [ $# -eq 0 ]; then
		open .;
	else
		open "$@";
	fi;
}
