-- Clear highlights on search when pressing <Esc> in normal mode
vim.keymap.set('n', '<Esc>', '<cmd>nohlsearch<CR>')

-- Diagnostic keymaps
vim.keymap.set('n', '<leader>td', function()
  local filter = { bufnr = vim.api.nvim_get_current_buf() }
  local enabled = not vim.diagnostic.is_enabled(filter)
  vim.diagnostic.enable(enabled, filter)
  vim.notify('Diagnostics ' .. (enabled and 'ON' or 'OFF') .. ' for this buffer')
end, { desc = '[T]oggle [D]iagnostics for this buffer' })

vim.keymap.set(
  'n',
  '<leader>q',
  vim.diagnostic.setloclist,
  { desc = 'Open diagnostic [Q]uickfix list' }
)

-- Tab close keymap
vim.keymap.set('n', 'gC', '<cmd>tabclose<CR>', { desc = 'Tab [C]lose' })

-- NOTE: This won't work in all terminal emulators/tmux/etc. Try your own mapping
-- or just use <C-\><C-n> to exit terminal mode
vim.keymap.set(
  't',
  '<Esc><Esc>',
  '<C-\\><C-n>',
  { desc = 'Exit terminal mode' }
)

-- Keybinds to make split navigation easier.
vim.keymap.set(
  'n',
  '<C-h>',
  '<C-w><C-h>',
  { desc = 'Move focus to the left window' }
)
vim.keymap.set(
  'n',
  '<C-l>',
  '<C-w><C-l>',
  { desc = 'Move focus to the right window' }
)
vim.keymap.set(
  'n',
  '<C-j>',
  '<C-w><C-j>',
  { desc = 'Move focus to the lower window' }
)
vim.keymap.set(
  'n',
  '<C-k>',
  '<C-w><C-k>',
  { desc = 'Move focus to the upper window' }
)

-- NOTE: Some terminals have colliding keymaps or are not able to send distinct keycodes
vim.keymap.set('n', '<C-S-h>', '<C-w>H', { desc = 'Move window to the left' })
vim.keymap.set('n', '<C-S-l>', '<C-w>L', { desc = 'Move window to the right' })
vim.keymap.set('n', '<C-S-j>', '<C-w>J', { desc = 'Move window to the lower' })
vim.keymap.set('n', '<C-S-k>', '<C-w>K', { desc = 'Move window to the upper' })

-- Ghostty sends Command as the Super modifier via CSI u.
local editor_modes = { 'n', 'i', 'x' }
vim.keymap.set(editor_modes, '<D-p>', '<Esc><Cmd>Telescope find_files<CR>', { desc = 'Find files' })
vim.keymap.set(editor_modes, '<D-b>', '<Esc><Cmd>NvimTreeToggle<CR>', { desc = 'Toggle file tree' })
vim.keymap.set('n', '<leader>e', '<Cmd>NvimTreeToggle<CR>', { desc = 'Toggle file tree' })

vim.keymap.set('i', 'jk', '<Esc>', { desc = 'Exit insert mode' })

-- Preview substitutions in the current file with inccommand=split.
vim.keymap.set('n', '<leader>sR', ':%s/', { desc = '[S]earch and [R]eplace in file' })

vim.keymap.set({ 'n', 'i' }, '<C-f>', function()
  require('config.file_find').open()
end, { desc = 'Find and replace in current file' })
