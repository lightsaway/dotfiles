#!/usr/bin/env bash

# Use the same cache locations from every project, without changing the caller's cwd.
cache() (
  local action=preview
  case "${1:-}" in
    -h | --help)
      printf '%s\n' 'cache [status]' 'cache TARGET [--apply]' \
        'cache all [--apply]  (cache --apply is shorthand for cache all --apply)' \
        'All includes shared downloads, Playwright browsers and aged Docker build cache.' \
        'Uses uv-prune. Docker images and inspection-only caches are excluded.' \
        'Targets: uv-prune uv npm bun-prune bun pnpm yarn yarn-mac go go-mod cargo' \
        '         docker docker-images playwright xcode zig' \
        'Cleanup previews by default. Use --apply to execute.'
      return 0
      ;;
    --apply)
      if (($# != 1)); then
        cache --help >&2; return 2
      fi
      set -- all
      action=apply
      ;;
    '' | status)
      if (($# > 1)); then
        cache --help >&2; return 2
      fi
      action=status
      ;;
    *)
      if (($# == 2)) && [[ $2 == --apply ]]; then
        action=apply
      elif (($# != 1)); then
        cache --help >&2
        return 2
      fi
      ;;
  esac
  cd -- "${DOT_FOLDER:-$HOME/.dotfiles}" || return 1
  command bash scripts/cache.sh "$action" "${1:-}"
)

# Create a new directory and enter it
function mkd() {
  local last
  for last in "$@"; do mkdir -p -- "$last" || return; done
  [[ $# -gt 0 ]] && cd -- "$last"
}

# Create a .tar.gz archive, using `zopfli`, `pigz` or `gzip` for compression
function targz() {
  [[ $# == 1 && -n "$1" ]] || {
    echo "Usage: targz path" >&2; return 2
  }
  local tmpFile="${1%/}.tar" size zippedSize
  [[ "$tmpFile" == -* ]] && tmpFile="./$tmpFile"
  if [[ -e "$tmpFile" || -L "$tmpFile" || -e "$tmpFile.gz" || -L "$tmpFile.gz" ]]; then
    echo "Archive already exists" >&2
    return 1
  fi
  tar -cvf "$tmpFile" --exclude=".DS_Store" -- "$1" || return 1
  size=$(wc -c <"$tmpFile") || return 1

  local cmd=""
  if ((size < 52428800)) && hash zopfli 2>/dev/null; then
    cmd="zopfli"
  else
    if hash pigz 2>/dev/null; then
      cmd="pigz"
    else
      cmd="gzip"
    fi
  fi

  echo "Compressing .tar ($((size / 1000)) kB) using \`${cmd}\`…"
  "${cmd}" -v "${tmpFile}" || return 1
  [ -f "${tmpFile}" ] && rm "${tmpFile}"

  zippedSize=$(wc -c <"$tmpFile.gz") || return 1
  echo "${tmpFile}.gz ($((zippedSize / 1000)) kB) created successfully."
}

# Report disk usage without relying on glob expansion in an empty directory.
function fs() {
  if [[ $# -gt 0 ]]; then
    command du -sh -- "$@"
  else
    find . -mindepth 1 -maxdepth 1 -exec du -sh {} +
  fi
}

# Keep the POSIX diff command available for normal options and pipelines.
function gdiff() { git diff --no-index --color-words -- "$@"; }

# Temporary shell without the user's startup hooks or persistent history.
function incognito() {
  if [[ -n "${ZSH_VERSION:-}" ]]; then
    HISTFILE=/dev/null zsh -f -i
  else
    HISTFILE=/dev/null bash --noprofile --norc -i
  fi
}

function cpwd() {
  if ! command -v pbcopy >/dev/null; then
    echo "No clipboard available in this session" >&2
    return 1
  fi
  printf '%s' "$PWD" | pbcopy
}

# Create a data URL from a file
function dataurl() {
  local mimeType encoded
  [[ $# == 1 && -f "$1" ]] || {
    echo 'Usage: dataurl file' >&2; return 2
  }
  mimeType=$(file -b --mime-type -- "$1") || return
  encoded=$(openssl base64 -A -in "$1") || return
  if [[ $mimeType == text/* ]]; then
    mimeType="${mimeType};charset=utf-8"
  fi
  printf 'data:%s;base64,%s\n' "$mimeType" "$encoded"
}

# Start an HTTP server from a directory, optionally specifying the port
function server() {
  local port="${1:-8000}"
  if command -v open >/dev/null; then
    (sleep 1 && open "http://127.0.0.1:${port}/") &
  fi
  python3 -m http.server --bind 127.0.0.1 "$port"
}

# Compare original and compressed sizes, including empty files.
function gz() {
  local original compressed
  [[ $# == 1 && -f "$1" ]] || {
    echo 'Usage: gz file' >&2; return 2
  }
  original=$(wc -c <"$1") || return
  compressed=$(
    set -o pipefail
    gzip -c <"$1" | wc -c
  ) || return
  awk -v a="$original" -v b="$compressed" 'BEGIN {
        printf "orig: %d bytes\ngzip: %d bytes", a, b
        if (a) printf " (%.2f%%)", 100*b/a
        print ""
    }'
}

# Accept piped input, a file path or a JSON string.
function json() {
  if [[ $# == 0 ]]; then
    python3 -m json.tool
  elif [[ $# == 1 && -f "$1" ]]; then
    python3 -m json.tool <"$1"
  else
    python3 -m json.tool <<<"$*"
  fi
}

# Run `dig` and display the most useful info
function digga() {
  command dig +nocmd "$1" any +multiline +noall +answer
}

# Escape UTF-8 bytes without treating input as a printf format.
function escape() {
  printf '%s' "$*" | od -An -v -tx1 | awk '{for(i=1;i<=NF;i++) printf "\\x%s", toupper($i)}'
  if [[ -t 1 ]]; then printf '\n'; fi
}

# Show all the names (CNs and SANs) listed in the SSL certificate for a given domain
function getcertnames() {
  if [ -z "${1:-}" ]; then
    echo "ERROR: No domain specified."
    return 1
  fi

  local domain="${1}"
  echo "Testing ${domain}…"
  echo ""

  local tmp=$(echo -e "GET / HTTP/1.0\nEOT" |
    openssl s_client -connect "${domain}:443" -servername "${domain}" 2>&1)

  if [[ "${tmp}" = *"-----BEGIN CERTIFICATE-----"* ]]; then
    local certText=$(echo "${tmp}" |
      openssl x509 -text -certopt "no_aux, no_header, no_issuer, no_pubkey, \
			no_serial, no_sigdump, no_signame, no_validity, no_version")
    echo "Common Name:"
    echo ""
    echo "${certText}" | grep "Subject:" | sed -e "s/^.*CN=//" | sed -e "s/\/emailAddress=.*//"
    echo ""
    echo "Subject Alternative Name(s):"
    echo ""
    echo "${certText}" | grep -A 1 "Subject Alternative Name:" |
      sed -e "2s/DNS://g" -e "s/ //g" | tr "," "\n" | tail -n +2
    return 0
  else
    echo "ERROR: Certificate not found."
    return 1
  fi
}

# `v` with no arguments opens the current directory in Vim, otherwise opens the given location
function v() {
  if [[ $# == 0 ]]; then set -- .; fi
  if command -v vim >/dev/null; then vim "$@"; else vi "$@"; fi
}

function restart() {
  sudo shutdown -r now
}

# `tre` is a shorthand for `tree` with hidden files and color enabled
function tre() {
  tree -aC -I '.git|node_modules|bower_components' --dirsfirst "$@" | less -FRNX
}

function kfk_send() {
  [[ -n "${1:-}" ]] || {
    echo 'Usage: kfk_send topic [bootstrap-server]' >&2; return 2
  }
  kafka-console-producer --bootstrap-server "${2:-localhost:9092}" --topic "$1"
}

function kfk_read() {
  [[ -n "${1:-}" ]] || {
    echo 'Usage: kfk_read topic [bootstrap-server]' >&2; return 2
  }
  kafka-console-consumer --bootstrap-server "${2:-localhost:9092}" --topic "$1" --from-beginning
}

# Never overwrite existing encodings or consume terminal input.
function wav2mp3() {
  find . -type f -name '*.wav' -exec bash -c '
        ffmpeg -nostdin -n -i "$1" -c:a libmp3lame -qscale:a 2 "${1%.wav}.mp3"
    ' _ {} \;
}
function wav2ogg() {
  find . -type f -name '*.wav' -exec bash -c '
        ffmpeg -nostdin -n -i "$1" -c:a libvorbis -q:a 4 "${1%.wav}.ogg"
    ' _ {} \;
}

_dotfiles_drop_audio() {
  local extension=$1
  shift
  case $# in
    0)
      find . -type f -iname "*.$extension" -print
      echo "Preview only. Add --apply to delete matching files." >&2
      ;;
    1)
      [[ $1 == --apply ]] || return 2
      find . -type f -iname "*.$extension" -print -delete
      ;;
    *) return 2 ;;
  esac
}
wavDrop() { _dotfiles_drop_audio wav "$@"; }
oggDrop() { _dotfiles_drop_audio ogg "$@"; }

cleanup() {
  case $# in
    0)
      find . -type f -name .DS_Store -print
      echo "Preview only. Add --apply to remove these files." >&2
      ;;
    1)
      [[ $1 == --apply ]] || return 2
      find . -type f -name .DS_Store -print -delete
      ;;
    *) return 2 ;;
  esac
}
