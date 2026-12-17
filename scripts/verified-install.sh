#!/usr/bin/env bash
# Pin the first-stage installers. Review upstream changes before refreshing pins.
set -euo pipefail
case ${1:-} in
  brew)
    url=https://raw.githubusercontent.com/Homebrew/install/d8ffea0653ca1f246393a66aeea69383e61ebdeb/install.sh
    hash=1a3e980f037257256f665a6dd3a67091d6f760e62459ea73c1bbd2e454c6530b
    ;;
  sdkman)
    url='https://get.sdkman.io?rcupdate=false'
    hash=26ab700709ba5ed8eff1ec0e303da57ff4c4124b3508594baea171f76438c37b
    ;;
  rustup)
    url=https://sh.rustup.rs
    hash=ebecdaf415e016c8f33721c5f8fddcd6bfb50e35a571113ff581baa9de4283a1
    ;;
  nix)
    url=https://install.determinate.systems/nix
    hash=38aa2df07ba8ef0e3c0e66bfe3b14c201106e161d02ba3c86a005f78830cc34a
    ;;
  vim-plug)
    url=https://raw.githubusercontent.com/junegunn/vim-plug/d80f495fabff8446972b8695ba251ca636a047b0/plug.vim
    hash=20b4c895f98d13848204698068c4dd031730d4e7c9c4b630d6273b9b9afcdcdb
    ;;
  *) exit 2 ;;
esac
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
curl --proto '=https' --proto-redir '=https' --tlsv1.2 -fsSL --max-time 90 "$url" -o "$tmp"
if command -v sha256sum >/dev/null; then sum=$(sha256sum "$tmp"); else sum=$(shasum -a 256 "$tmp"); fi
[[ ${sum%% *} == "$hash" ]] || {
  echo "$1 checksum mismatch. Review upstream before updating the pin." >&2; exit 1
}
if [[ ${2:-} == --verify ]]; then
  echo "$1 verified"; exit 0
fi
case "$1" in
  brew) /bin/bash "$tmp" ;;
  sdkman) bash "$tmp" ;;
  rustup) sh "$tmp" -y --no-modify-path ;;
  nix) sh "$tmp" install ;;
  vim-plug) cat "$tmp" ;;
esac
