vim.g.mapleader = ','
vim.g.maplocalleader = ','
require('dotfiles.editor')

-- Opening a file should never require a network connection.
local manager = vim.fn.stdpath('data') .. '/lazy/lazy.nvim'
if vim.fn.isdirectory(manager) == 1 then
  vim.opt.rtp:prepend(manager)
  require('lazy').setup(require('dotfiles.plugins'), {
    lockfile = vim.fn.resolve(vim.fn.stdpath('config') .. '/init.lua'):gsub('init%.lua$', 'lazy-lock.json'),
    install = { missing = vim.env.DOTFILES_NVIM_INSTALL == '1' },
    checker = { enabled = false },
    change_detection = { notify = false },
  })
end
