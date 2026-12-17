local go = require('dotfiles.go')

return {
  { 'tree-sitter/tree-sitter-go', lazy = false, build = go.build_parser },
  { 'mfussenegger/nvim-dap', ft = 'go' },
  { 'leoluz/nvim-dap-go', ft = 'go', dependencies = { 'mfussenegger/nvim-dap' },
    opts = {}, main = 'dap-go' },
  { 'nvim-neotest/neotest', ft = 'go', init = go.setup,
    dependencies = {
      'nvim-neotest/nvim-nio', 'nvim-lua/plenary.nvim', 'antoinemadec/FixCursorHold.nvim',
      { 'fredrikaverpil/neotest-golang', version = '*' },
    },
    config = function()
      require('neotest').setup({ adapters = { require('neotest-golang')({ runner = 'go', go_test_args = { '-v', '-count=1' } }) } })
    end },
  { 'catppuccin/nvim', name = 'catppuccin', priority = 1000,
    config = function() vim.cmd.colorscheme('catppuccin-mocha') end },
  { 'folke/which-key.nvim', event = 'VeryLazy', opts = {} },
  { 'folke/snacks.nvim', priority = 900,
    opts = { picker = { enabled = true }, explorer = { enabled = true } },
    keys = {
      { '<leader>f', function() Snacks.picker.files() end, desc = 'Files' },
      { '<leader>b', function() Snacks.picker.buffers() end, desc = 'Buffers' },
      { '<leader>r', function() Snacks.picker.grep() end, desc = 'Search project' },
      { '<leader>/', function() Snacks.picker.lines() end, desc = 'Search buffer' },
      { '<leader>h', function() Snacks.picker.recent() end, desc = 'Recent files' },
      { '<leader>n', function() Snacks.explorer() end, desc = 'File explorer' },
      { '<leader>gc', function() Snacks.picker.git_log() end, desc = 'Commits' },
      { '<leader>gs', function() Snacks.picker.git_status() end, desc = 'Git status' },
    } },
  { 'tpope/vim-fugitive', cmd = { 'Git', 'Gdiffsplit' },
    keys = {
      { '<leader>gg', '<cmd>Git<CR>', desc = 'Git' },
      { '<leader>gd', '<cmd>Gdiffsplit<CR>', desc = 'Git diff' },
      { '<leader>gb', '<cmd>Git blame<CR>', desc = 'Blame' },
    } },
  { 'lewis6991/gitsigns.nvim', event = { 'BufReadPre', 'BufNewFile' },
    opts = { on_attach = function(buf)
      local gs = require('gitsigns')
      local function bind(lhs, rhs, desc)
        vim.keymap.set('n', lhs, rhs, { buffer = buf, desc = desc })
      end
      bind(']g', function() gs.nav_hunk('next') end, 'Next hunk')
      bind('[g', function() gs.nav_hunk('prev') end, 'Previous hunk')
      bind('<leader>ga', gs.stage_hunk, 'Stage hunk')
      bind('<leader>gu', gs.reset_hunk, 'Reset hunk')
      bind('<leader>gp', gs.preview_hunk, 'Preview hunk')
    end } },
  { 'stevearc/conform.nvim', cmd = 'ConformInfo',
    keys = { { '<leader>F', function()
      require('conform').format({ lsp_format = 'fallback', timeout_ms = 3000 })
    end, mode = { 'n', 'x' }, desc = 'Format' } },
    opts = { formatters_by_ft = {
      go = go.formatters,
      rust = { 'rustfmt' }, lua = { 'stylua' }, python = { 'ruff_format' },
    } } },
  { 'neovim/nvim-lspconfig', config = function() require('dotfiles.lsp') end },
}
