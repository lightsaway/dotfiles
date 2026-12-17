#!/usr/bin/env bash
set -euo pipefail
manager="${XDG_DATA_HOME:-$HOME/.local/share}/nvim/lazy/lazy.nvim"
if [[ ! -d "$manager" ]]; then
  git clone --filter=blob:none --no-checkout https://github.com/folke/lazy.nvim.git "$manager"
  git -C "$manager" checkout --detach 85c7ff3711b730b4030d03144f6db6375044ae82
fi
DOTFILES_NVIM_INSTALL=1 nvim --headless -i NONE \
  '+lua if vim.v.errmsg ~= "" or not package.loaded.lazy then vim.cmd("cquit") end' \
  '+lua for _, p in ipairs(require("lazy").plugins()) do if not p._.installed then print("Missing " .. p.name); vim.cmd("cquit") end end' +qa
