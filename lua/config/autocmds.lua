-- [[ Basic Autocommands ]]
--  See `:help lua-guide-autocommands`

-- Highlight when yanking (copying) text
--  Try it with `yap` in normal mode
--  See `:help vim.highlight.on_yank()`
vim.api.nvim_create_autocmd('TextYankPost', {
  desc = 'Highlight when yanking (copying) text',
  group = vim.api.nvim_create_augroup(
    'kickstart-highlight-yank',
    { clear = true }
  ),
  callback = function()
    vim.highlight.on_yank()
  end,
})

-- A single colon after an identifier looks like a label to C indentation.
-- Keep the indent stable while the user types a C++ scope operator.
vim.api.nvim_create_autocmd('FileType', {
  pattern = { 'cpp', 'objcpp', 'cuda' },
  callback = function()
    vim.opt_local.cinkeys:remove(':')
    vim.opt_local.indentkeys:remove(':')
  end,
})

require 'config.autosave'
