local function augroup(name) return vim.api.nvim_create_augroup('kickstart_' .. name, { clear = true }) end

vim.api.nvim_create_autocmd('TextYankPost', {
  desc = 'Highlight when yanking (copying) text',
  group = augroup 'highlight_yank',
  callback = function() vim.hl.on_yank() end,
})

vim.api.nvim_create_autocmd('FileType', {
  group = augroup 'json_conceal',
  pattern = { 'json', 'jsonc', 'json5' },
  callback = function() vim.opt_local.conceallevel = 1 end,
})

vim.api.nvim_create_autocmd('FileType', {
  group = augroup 'markdown_diagnostics',
  pattern = 'markdown',
  callback = function() vim.diagnostic.enable(false, { bufnr = 0 }) end,
})

vim.api.nvim_create_autocmd('FileType', {
  desc = 'Soft-wrap prose and move by visual lines',
  group = augroup 'prose_wrap',
  pattern = { 'markdown', 'text' },
  callback = function()
    vim.opt_local.wrap = true
    vim.opt_local.linebreak = true
    vim.opt_local.breakindent = true
    vim.opt_local.showbreak = '↳ '

    local opts = { expr = true, buffer = true, silent = true }
    vim.keymap.set({ 'n', 'x' }, 'j', "v:count == 0 ? 'gj' : 'j'", opts)
    vim.keymap.set({ 'n', 'x' }, 'k', "v:count == 0 ? 'gk' : 'k'", opts)
  end,
})
