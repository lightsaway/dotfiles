#!/usr/bin/env bash
set -euo pipefail
command -v vim >/dev/null || {
  echo "Vim unavailable, skipping"; exit 0
}
cd -P "$(dirname "${BASH_SOURCE[0]}")/.."
if grep -E '^[[:space:]]*Plug ' vim/vimrc | grep -Ev "'commit': '[a-f0-9]{40}'"; then
  echo "Unpinned Vim dependency" >&2
  exit 1
fi
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/.vim" "$tmp/bin"
# Never download plugins or start a language server during a test.
printf '#!/bin/sh\nexit 1\n' >"$tmp/bin/curl"
chmod +x "$tmp/bin/curl"
cp vim/vimrc "$tmp/.vimrc"
if [[ -f "$HOME/.vim/autoload/plug.vim" ]]; then
  mkdir "$tmp/.vim/autoload"
  cp "$HOME/.vim/autoload/plug.vim" "$tmp/.vim/autoload/"
fi
cd "$tmp"
export HOME="$tmp" PATH="$tmp/bin:$PATH"
cat >check.vim <<'VIM'
call assert_equal(0, &compatible)
call assert_equal(1, &swapfile)
call assert_equal(1, &writebackup)
call assert_true(isdirectory(expand('~/.vim/swap')))
call assert_equal('', maparg('<Tab>', 'i'))
source ~/.vimrc
call assert_equal(1, count(execute('autocmd DotfilesVim BufWritePre *.js'), 'StripTrailingSpace'))
edit sample.md
call setline(1, 'hard break  ')
write
call assert_equal(['hard break  '], readfile('sample.md'))
edit sample.tsx
call assert_equal(2, &shiftwidth)
call setline(1, 'const x = 1  ')
write
call assert_equal(['const x = 1'], readfile('sample.tsx'))
if executable('node')
  call mkdir(expand('~/.vim/plugin'), 'p')
  call writefile([], expand('~/.vim/plugin/coc.vim'))
  source ~/.vimrc
endif
edit sample.scala
setfiletype scala
if executable('node')
  call assert_equal(1, get(maparg(',ws','n',0,1), 'buffer', 0))
endif
edit sample.txt
call assert_equal('', maparg(',ws', 'n'))
if !empty(v:errors)
  call writefile(v:errors, 'failures')
  cquit
endif
qa!
VIM
if ! vim -es -i NONE -u "$HOME/.vimrc" -V1log -S check.vim; then
  grep -E 'E[0-9]+:' log || true
  if [[ -f failures ]]; then cat failures; fi
  exit 1
fi
echo 'Vim checks passed'
