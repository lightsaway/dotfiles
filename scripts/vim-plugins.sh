#!/usr/bin/env bash
set -euo pipefail
case ${1:-install} in
  install) action=PlugInstall ;;
  update) action=PlugUpdate ;;
  *) exit 2 ;;
esac
plug="$HOME/.vim/autoload/plug.vim"
if [[ ! -s "$plug" ]]; then
  mkdir -p "$(dirname "$plug")"
  tmp=$(mktemp "$plug.XXXXXXXX")
  trap 'rm -f "$tmp"' EXIT
  bash "$(dirname "${BASH_SOURCE[0]}")/verified-install.sh" vim-plug >"$tmp"
  mv "$tmp" "$plug"
fi
vim -N -es -i NONE --cmd 'let g:coc_start_at_startup=0' -u "$HOME/.vimrc" +"$action --sync" +qa
