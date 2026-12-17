#!/usr/bin/env bash
# Only manage local, versioned Go archives. Never replace a package manager's files.
set -euo pipefail
fail() {
  echo "$*" >&2; exit 1
}
case ${1:-} in check | update) ;; *) fail 'Use check or update' ;; esac
case $(uname -s) in Darwin) os=darwin ;; Linux) os=linux ;; FreeBSD) os=freebsd ;; *) fail 'Use your OS package manager' ;; esac
case $(uname -m) in arm64 | aarch64) arch=arm64 ;; amd64 | x86_64) arch=amd64 ;; *) fail 'Use your OS package manager' ;; esac
opt="$HOME/.local/opt"
bin="$HOME/.local/bin"
meta=$(curl --proto '=https' -fsSL --max-time 30 'https://go.dev/dl/?mode=json')
record=$(jq -er --arg os "$os" --arg arch "$arch" '
  [.[] | select(.stable) | .files[] | select(.os==$os and .arch==$arch and .kind=="archive")][0]
  | select(. != null) | [.version,.filename,.sha256] | @tsv' <<<"$meta")
read -r version archive digest <<<"$record"
[[ $version =~ ^go[0-9]+\.[0-9]+\.[0-9]+$ && $archive == "$version.$os-$arch.tar.gz" && $digest =~ ^[a-f0-9]{64}$ ]] || fail 'Invalid release metadata'
current=$(GOTOOLCHAIN=local go env GOVERSION 2>/dev/null || echo unavailable)
echo "Active Go: $current. Stable release for $os/$arch: $version"
if [[ $1 == check ]]; then exit 0; fi
for tool in go gofmt; do
  link="$bin/$tool"
  [[ -L $link ]] || fail "Refusing to replace unmanaged $link"
  path=$(readlink "$link")
  [[ $path == "$opt"/go*/bin/"$tool" && -x "$path" ]] || fail "Unexpected link: $link"
  if [[ $tool == go ]]; then
    old=${path%/bin/go}
    [[ ${old##*/} =~ ^go[0-9]+\.[0-9]+\.[0-9]+$ && $old == "$opt/${old##*/}" ]] || fail 'Unexpected Go directory'
  else
    [[ $path == "$old/bin/gofmt" ]] || fail 'Mismatched Go links'
  fi
done
if [[ $old == "$opt/$version" ]]; then
  echo 'Local archive is current'; exit 0
fi
[[ ! -e "$opt/$version" && ! -L "$opt/$version" ]] || fail 'Target directory already exists'
tmp=$(mktemp -d "$opt/.go-update.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
curl --proto '=https' --proto-redir '=https' -fsSL --retry 2 "https://go.dev/dl/$archive" -o "$tmp/archive"
if command -v sha256sum >/dev/null; then sum=$(sha256sum "$tmp/archive"); else sum=$(shasum -a 256 "$tmp/archive"); fi
[[ ${sum%% *} == "$digest" ]] || fail 'Checksum mismatch'
tar -xzf "$tmp/archive" -C "$tmp"
unset GOROOT
export GOTOOLCHAIN=local
[[ $("$tmp/go/bin/go" env GOVERSION) == "$version" && -x "$tmp/go/bin/gofmt" ]] || fail 'Invalid Go archive'
mv "$tmp/go" "$opt/$version"
for tool in go gofmt; do ln -s "$opt/$version/bin/$tool" "$tmp/$tool.link"; done
ln -s "$old/bin/go" "$tmp/previous"
mv -f "$tmp/go.link" "$bin/go"
if ! mv -f "$tmp/gofmt.link" "$bin/gofmt"; then
  mv -f "$tmp/previous" "$bin/go"; exit 1
fi
"$bin/go" version
echo "Previous toolchain retained in $old"
