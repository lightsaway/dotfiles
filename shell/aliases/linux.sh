#!/usr/bin/env bash
# Linux-specific aliases

if command -v apt >/dev/null; then
    alias update='sudo apt update && sudo apt upgrade'
fi

if [[ -n "${WAYLAND_DISPLAY:-}" ]] && command -v wl-copy >/dev/null && command -v wl-paste >/dev/null; then
    alias pbcopy=wl-copy
    alias pbpaste=wl-paste
elif [[ -n "${DISPLAY:-}" ]] && command -v xclip >/dev/null; then
    alias pbcopy='xclip -selection clipboard'
    alias pbpaste='xclip -selection clipboard -o'
fi
if command -v pbcopy >/dev/null; then
    alias c="tr -d '\n' | pbcopy"
fi
if command -v xdg-open >/dev/null; then alias open=xdg-open; fi

# Use command to bypass shell aliases, including aliases set by plugins.
if command -v ip >/dev/null; then
    function localip() { command ip -o -4 addr show scope global | awk 'NR == 1 {split($4, a, "/"); print a[1]}'; }
    function ips() { command ip -o addr show | awk '/inet / {print $2, $4}'; }
    alias ifactive='command ip link show up'
elif command -v ifconfig >/dev/null; then
    function ips() { ifconfig -a | awk '$1 == "inet" {print $2}'; }
    alias localip="ips | grep -v '^127[.]' | head -1"
    alias ifactive='ifconfig -a'
fi

# Flush DNS cache (systemd-resolved)
alias flush="sudo systemd-resolve --flush-caches 2>/dev/null || sudo resolvectl flush-caches 2>/dev/null"

# Lock screen (common DEs)
alias afk="loginctl lock-session 2>/dev/null || xdg-screensaver lock 2>/dev/null"

# Empty trash
if command -v gio >/dev/null; then alias emptytrash="gio trash --empty"; fi

# VSCode
if command -v code >/dev/null; then alias vsc=code; fi
