-- Clear highlights on search when pressing <Esc> in normal mode
vim.keymap.set('n', '<Esc>', '<cmd>nohlsearch<CR>')

-- Diagnostic keymaps
local clang_types = { c = true, cpp = true, objc = true, objcpp = true, cuda = true }
-- Remember an explicit mute across editor restarts. Fresh installs start enabled.
local mute_file = vim.fn.stdpath 'state' .. '/clang-diagnostics-muted'
local clang_muted = vim.fn.filereadable(mute_file) == 1
vim.g.clang_diagnostics_muted = clang_muted

-- Disable clangd at its source too. A plugin restoring a buffer's diagnostics
-- after a diff view must not override the explicit session preference.
local function sync_clang_client(client)
  if client and client.name == 'clangd' then
    local ns = vim.lsp.diagnostic.get_namespace(client.id, false)
    vim.diagnostic.enable(not clang_muted, { ns_id = ns })
  end
end

local function sync_clang_diagnostics(buf)
  if not clang_types[vim.bo[buf].filetype] then return end
  local filter = { bufnr = buf }
  if vim.diagnostic.is_enabled(filter) == clang_muted then
    vim.diagnostic.enable(not clang_muted, filter)
  end
end

-- A new buffer or a reattached language server should respect the session toggle.
vim.api.nvim_create_autocmd({ 'FileType', 'BufEnter', 'LspAttach', 'InsertLeave', 'DiagnosticChanged' }, {
  group = vim.api.nvim_create_augroup('ClangDiagnosticPreference', { clear = true }),
  callback = function(event)
    if not clang_muted then return end
    if event.event == 'LspAttach' then
      sync_clang_client(vim.lsp.get_client_by_id(event.data.client_id))
    end
    sync_clang_diagnostics(event.buf)
  end,
})

vim.keymap.set('n', '<leader>td', function()
  if clang_types[vim.bo.filetype] then
    clang_muted = not clang_muted
    vim.g.clang_diagnostics_muted = clang_muted
    if clang_muted then
      vim.fn.writefile({}, mute_file)
    elseif vim.fn.filereadable(mute_file) == 1 then
      vim.fn.delete(mute_file)
    end
    for _, client in ipairs(vim.lsp.get_clients { name = 'clangd' }) do
      sync_clang_client(client)
    end
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_loaded(buf) then sync_clang_diagnostics(buf) end
    end
    vim.notify('C/C++ diagnostics ' .. (clang_muted and 'OFF' or 'ON') .. ' (remembered)')
    return
  end
  local filter = { bufnr = vim.api.nvim_get_current_buf() }
  local enabled = not vim.diagnostic.is_enabled(filter)
  vim.diagnostic.enable(enabled, filter)
  vim.notify('Diagnostics ' .. (enabled and 'ON' or 'OFF') .. ' for this buffer')
end, { desc = '[T]oggle [D]iagnostics' })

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
vim.keymap.set(editor_modes, '<F9>', '<Esc><Cmd>Telescope find_files<CR>', { desc = 'Find files' })
vim.keymap.set(editor_modes, '<D-b>', '<Esc><Cmd>NvimTreeToggle<CR>', { desc = 'Toggle file tree' })
vim.keymap.set('n', '<leader>e', '<Cmd>NvimTreeToggle<CR>', { desc = 'Toggle file tree' })

vim.keymap.set('i', 'jk', '<Esc>', { desc = 'Exit insert mode' })

-- Preview substitutions in the current file with inccommand=split.
vim.keymap.set('n', '<leader>sR', ':%s/', { desc = '[S]earch and [R]eplace in file' })

vim.keymap.set({ 'n', 'i' }, '<F12>', function()
  require('config.file_find').open()
end, { desc = 'Find and replace in current file' })

vim.keymap.set({ 'n', 'i' }, '<C-f>', function()
  require('config.file_find').open()
end, { desc = 'Find and replace in current file' })

require('config.inline').setup()
