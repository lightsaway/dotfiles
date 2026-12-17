local M = {}

-- Compile the generated C parser at plugin installation time. The grammar and
-- its highlight queries come from the same revision in lazy-lock.json.
function M.build_parser(plugin)
  local root = plugin.dir
  vim.fn.mkdir(root .. '/parser', 'p')
  vim.fn.mkdir(root .. '/queries/go', 'p')
  local result = vim.system({
    'cc', '-O2', '-fPIC', '-shared', '-Isrc', 'src/parser.c', '-o', 'parser/go.so',
  }, { cwd = root, text = true }):wait()
  assert(result.code == 0, result.stderr)
  assert(vim.uv.fs_copyfile(root .. '/queries/highlights.scm', root .. '/queries/go/highlights.scm'))
end

function M.formatters()
  local tools = {}
  if vim.fn.executable('goimports') == 1 then table.insert(tools, 'goimports') end
  if vim.fn.executable('gofumpt') == 1 then table.insert(tools, 'gofumpt') end
  if #tools == 0 then return { 'gofmt' } end
  return tools
end

local function run_module(argv)
  local root = vim.fs.root(0, 'go.mod')
  if not root then return vim.notify('No enclosing go.mod', vim.log.levels.WARN) end
  if vim.fn.executable(argv[1]) == 0 then
    return vim.notify('Missing executable ' .. argv[1], vim.log.levels.ERROR)
  end
  vim.cmd('botright 12new')
  vim.bo.bufhidden = 'wipe'
  vim.fn.jobstart(argv, { cwd = root, term = true })
end

function M.setup()
  vim.api.nvim_create_autocmd('FileType', {
    group = vim.api.nvim_create_augroup('DotfilesGo', { clear = true }),
    pattern = 'go',
    callback = function(ev)
      local function bind(lhs, fn, desc)
        vim.keymap.set('n', lhs, fn, { buffer = ev.buf, desc = desc })
      end
      bind('<leader>tn', function() require('neotest').run.run() end, 'Test nearest')
      bind('<leader>tf', function() require('neotest').run.run(vim.fn.expand('%:p')) end, 'Test file')
      bind('<leader>ts', function() require('neotest').summary.toggle() end, 'Test summary')
      bind('<leader>to', function() require('neotest').output.open({ enter = true }) end, 'Test output')
      bind('<leader>dt', function() require('dap-go').debug_test() end, 'Debug nearest test')
      bind('<leader>db', function() require('dap').toggle_breakpoint() end, 'Toggle breakpoint')
      bind('<leader>dc', function() require('dap').continue() end, 'Start or continue debugging')
      bind('<leader>dx', function() require('dap').terminate() end, 'Stop debugging')
      bind('<F10>', function() require('dap').step_over() end, 'Step over')
      bind('<F11>', function() require('dap').step_into() end, 'Step into')
      bind('<leader>gl', function() run_module({ 'golangci-lint', 'run', './...' }) end, 'Lint Go module')
      bind('<leader>gv', function() run_module({ 'govulncheck', './...' }) end, 'Scan Go module for vulnerabilities')
    end,
  })
end

return M
