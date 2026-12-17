local opt, map = vim.opt, vim.keymap.set
opt.number = true
opt.relativenumber = true
opt.cursorline = true
opt.signcolumn = 'yes'
opt.scrolloff = 8
opt.sidescrolloff = 8
opt.termguicolors = true
opt.ignorecase = true
opt.smartcase = true
opt.splitbelow = true
opt.splitright = true
opt.undofile = true
opt.swapfile = true
opt.writebackup = true
opt.timeoutlen = 500
opt.updatetime = 250
opt.expandtab = true
opt.shiftwidth = 4
opt.tabstop = 4
opt.softtabstop = -1
opt.completeopt = { 'menu', 'menuone', 'noselect' }
if vim.fn.has('mac') == 1 or vim.env.DISPLAY or vim.env.WAYLAND_DISPLAY then
  opt.clipboard = 'unnamedplus'
end

local group = vim.api.nvim_create_augroup('DotfilesEditor', { clear = true })
vim.api.nvim_create_autocmd('FileType', {
  group = group,
  pattern = { 'javascript', 'javascriptreact', 'typescript', 'typescriptreact',
    'json', 'yaml', 'html', 'css', 'scss', 'nix', 'lua', 'vim' },
  callback = function()
    vim.bo.shiftwidth, vim.bo.tabstop = 2, 2
  end,
})
vim.api.nvim_create_autocmd('FileType', {
  group = group,
  callback = function(ev)
    -- Use installed parsers and leave Vim syntax enabled for other languages.
    if vim.bo[ev.buf].buftype == '' then
      pcall(vim.treesitter.start, ev.buf)
    end
  end,
})

map({ 'n', 'x' }, '<Space>', ':')
map('i', 'jj', '<Esc>')
map('n', '<leader>w', '<cmd>write<CR>', { desc = 'Write file' })
map('n', '<leader>q', '<cmd>bdelete<CR>', { desc = 'Close buffer' })
map('n', '<leader><Space>', '<cmd>nohlsearch<CR>', { desc = 'Clear search' })
for _, dir in ipairs({ 'h', 'j', 'k', 'l' }) do
  map('n', '<C-' .. dir .. '>', '<C-w>' .. dir)
end
map('n', 'H', '<cmd>bprevious<CR>')
map('n', 'L', '<cmd>bnext<CR>')
map('x', 'J', ":move '>+1<CR>gv=gv")
map('x', 'K', ":move '<-2<CR>gv=gv")
map('x', '<', '<gv')
map('x', '>', '>gv')
for _, key in ipairs({ 'n', 'N', '<C-d>', '<C-u>' }) do
  map('n', key, key .. 'zz')
end
map('n', '<leader>d', vim.diagnostic.setloclist, { desc = 'Diagnostics' })
map('n', '<leader>n', '<cmd>Explore<CR>', { desc = 'File explorer' })
