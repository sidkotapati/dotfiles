local overseer = require 'overseer'

overseer.register_tasks {
  {
    name = 'cargo test',
    group = 'rust',
    cmd = { 'cargo', 'test' },
    cwd = '%:p:h',
  },
}

vim.keymap.set('n', 'K', function()
  vim.cmd.RustLsp { 'hover', 'actions' }
end, { silent = true, buffer = vim.api.nvim_get_current_buf() })

vim.keymap.set('n', '<leader>pd', function()
  vim.cmd.RustCheck()
end, { desc = '[P]roject compile [D]ebug' })

vim.keymap.set('n', '<leader>pD', function()
  vim.cmd.RustLsp 'debuggables'
end, { desc = '[P]roject run [D]ebug' })

vim.keymap.set('n', '<leader>pr', function()
  vim.cmd.RustRun()
end, { desc = '[P]roject compile [R]elease' })

vim.keymap.set('n', '<leader>pR', function()
  vim.cmd.RustLsp 'run'
end, { desc = '[P]roject run [R]elease' })

vim.keymap.set('n', '<leader>pt', function()
  overseer.run_task { name = 'cargo test', autostart = true }
end, { desc = '[P]roject compile [T]est', silent = true })
