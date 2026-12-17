#!/usr/bin/env bash
# Opt-in integration test for the linked Neovim profile and local Go tools.
set -euo pipefail
export PATH="${GOBIN:-$(go env GOPATH)/bin}:$PATH"
for tool in goimports gofumpt golangci-lint govulncheck dlv nvim; do
  command -v "$tool" >/dev/null || {
    echo "Missing $tool" >&2; exit 1
  }
done
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd -P "$tmp"
export GOWORK=off GOPROXY=off
go mod init example.org/editorcheck
cat >sample_test.go <<'GO'
package editorcheck

import "testing"

func TestSelected(t *testing.T) {
	if err := os.WriteFile("selected",nil,0600); err != nil {
		t.Fatal(err)
	}
}

func TestOther(t *testing.T) {
	if err := os.WriteFile("other",nil,0600); err != nil {
		t.Fatal(err)
	}
}
GO
cat >smoke.lua <<'LUA'
local function check()
  assert(vim.v.errmsg == '', vim.v.errmsg)
  assert(vim.treesitter.get_parser(0, 'go'), 'Go parser unavailable')
  assert(vim.treesitter.query.get('go', 'highlights'), 'No Go highlights')
  local function trigger(key)
    local mapping = vim.fn.maparg(key, 'n', false, true)
    assert(mapping.buffer == 1 and mapping.callback, 'Missing Go mapping ' .. key)
    mapping.callback()
  end
  require('conform').format({ timeout_ms = 5000 })
  vim.cmd('silent write')
  local src = table.concat(vim.fn.readfile('sample_test.go'), '\n')
  assert(src:find('"os"', 1, true) and src:find('0o600', 1, true), 'Go formatting failed')
  vim.fn.search('os.WriteFile', 'w')
  local line = vim.fn.line('.')
  local test = require('neotest')
  local position
  require('nio').run(function()
    local tree = test.run.get_tree_from_args({})
    position = tree and tree:data().name or 'missing'
  end)
  assert(vim.wait(20000, function() return position ~= nil end), 'Test discovery timeout')
  assert(position == 'TestSelected', 'Expected TestSelected, got ' .. position)
  trigger(',tn')
  assert(vim.wait(60000, function() return vim.fn.filereadable('selected') == 1 end), 'Nearest test did not run')
  assert(vim.fn.filereadable('other') == 0, 'Ran an unrelated test')
  print('Nearest test and formatting passed')
  local dap = require('dap')
  trigger(',db')
  trigger(',dt')
  assert(vim.wait(60000, function()
    local session = dap.session()
    return session and session.current_frame and session.current_frame.line == line
  end), 'Breakpoint was not reached')
  trigger(',dc')
  assert(vim.wait(10000, function() return not dap.session() end), 'Debugger did not finish')
  print('Delve breakpoint passed')
end
local ok, err = pcall(check)
if not ok then print(err); vim.cmd('cquit') end
vim.cmd('qa!')
LUA
nvim --headless -i NONE sample_test.go '+autocmd VimEnter * lua vim.schedule(function() dofile("smoke.lua") end)'
golangci-lint run --no-config ./...
go test ./...
