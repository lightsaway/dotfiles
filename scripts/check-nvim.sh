#!/usr/bin/env bash
set -euo pipefail
command -v nvim >/dev/null || { echo 'Neovim unavailable, skipping'; exit 0; }
cd -P "$(dirname "${BASH_SOURCE[0]}")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp" XDG_CONFIG_HOME="$tmp/config" XDG_DATA_HOME="$tmp/data"
export XDG_STATE_HOME="$tmp/state" XDG_CACHE_HOME="$tmp/cache"
unset NVIM_APPNAME VIMINIT DOTFILES_NVIM_INSTALL
mkdir "$XDG_CONFIG_HOME"
cp -R nvim "$XDG_CONFIG_HOME/"
cd "$tmp"
cat > check.lua <<'LUA'
local ok, err = pcall(function()
  assert(vim.v.errmsg == '', vim.v.errmsg)
  assert(vim.g.mapleader == ',')
  assert(vim.o.undofile and vim.o.swapfile and vim.o.writebackup)
  assert(vim.fn.maparg(',w', 'n'):lower() == '<cmd>write<cr>')
  assert(vim.fn.maparg('jj', 'i') == '<Esc>')
  vim.cmd.edit('sample.tsx')
  assert(vim.bo.shiftwidth == 2)
  vim.cmd.edit('sample.md')
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'hard break  ' })
  vim.cmd('silent write')
  assert(vim.fn.readfile('sample.md')[1] == 'hard break  ')
  local lock = vim.json.decode(table.concat(vim.fn.readfile('config/nvim/lazy-lock.json')))
  for _, spec in ipairs(require('dotfiles.plugins')) do
    local name = spec.name or spec[1]:match('[^/]+$')
    assert(lock[name] and #lock[name].commit == 40, name .. ' is not pinned')
  end
  assert(loadfile('config/nvim/lua/dotfiles/lsp.lua'))
  local go = require('dotfiles.go')
  go.setup()
  vim.cmd.edit('sample_test.go')
  assert(vim.fn.maparg(',tn', 'n', false, true).buffer == 1)
  assert(vim.fn.maparg(',dt', 'n', false, true).buffer == 1)
  assert(vim.fn.maparg(',gv', 'n', false, true).buffer == 1)
  vim.cmd.edit('sample.txt')
  assert(vim.fn.maparg(',tn', 'n') == '')
  assert(not package.loaded.lazy)
end)
if not ok then print(err); vim.cmd('cquit') end
vim.cmd('qa!')
LUA
nvim --headless -i NONE '+luafile check.lua'
echo 'Neovim offline checks passed'
