-- Load servers from the host or project environment. No automatic downloads.
local servers = {
  metals = 'metals', clangd = 'clangd', gopls = 'gopls', rust_analyzer = 'rust-analyzer',
  pyright = 'pyright-langserver', ts_ls = 'typescript-language-server',
  lua_ls = 'lua-language-server', zls = 'zls', nil_ls = 'nil',
}
vim.api.nvim_create_autocmd('LspAttach', {
  group = vim.api.nvim_create_augroup('DotfilesLsp', { clear = true }),
  callback = function(ev)
    local client = vim.lsp.get_client_by_id(ev.data.client_id)
    if not client then return end
    local function bind(key, fn, desc)
      vim.keymap.set('n', key, fn, { buffer = ev.buf, desc = desc })
    end
    bind('gd', vim.lsp.buf.definition, 'Definition')
    bind('gy', vim.lsp.buf.type_definition, 'Type definition')
    bind('gi', vim.lsp.buf.implementation, 'Implementation')
    bind('gr', vim.lsp.buf.references, 'References')
    bind('K', vim.lsp.buf.hover, 'Documentation')
    bind('<leader>rn', vim.lsp.buf.rename, 'Rename')
    bind('<leader>ca', vim.lsp.buf.code_action, 'Code action')
    bind('<leader>o', vim.lsp.buf.document_symbol, 'Outline')
    if client:supports_method('textDocument/completion') then
      vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = true })
      vim.keymap.set('i', '<C-Space>', vim.lsp.completion.get, { buffer = ev.buf })
    end
  end,
})
for name, exe in pairs(servers) do
  if vim.fn.executable(exe) == 1 then vim.lsp.enable(name) end
end
