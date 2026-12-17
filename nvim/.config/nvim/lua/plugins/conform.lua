return {
  'stevearc/conform.nvim',
  event = { 'BufWritePre' },
  cmd = { 'ConformInfo' },
  keys = {
    {
      '<leader>tf',
      function()
        vim.g.disable_clang_format = not vim.g.disable_clang_format
        vim.notify('C/C++ format on save ' .. (vim.g.disable_clang_format and 'OFF' or 'ON'))
      end,
      desc = '[T]oggle C/C++ [F]ormat on save',
    },
    {
      '<leader>f',
      function()
        require('conform').format { async = true, lsp_format = 'fallback' }
      end,
      mode = '',
      desc = '[F]ormat buffer',
    },
  },
  opts = {
    notify_on_error = true,
    format_on_save = function(bufnr)
      local ft = vim.bo[bufnr].filetype
      local is_clang = ft == 'c' or ft == 'cpp'
      if is_clang and vim.g.disable_clang_format then
        return nil
      end
      return { timeout_ms = is_clang and 2000 or 500, lsp_format = 'fallback' }
    end,
    formatters_by_ft = {
      javascript = { 'prettierd' },
      typescript = { 'prettierd' },
      javascriptreact = { 'prettierd' },
      typescriptreact = { 'prettierd' },
      svelte = { 'prettierd' },
      css = { 'prettierd' },
      html = { 'prettierd' },
      json = { 'prettierd' },
      yaml = { 'prettierd' },
      markdown = { 'prettierd' },
      graphql = { 'prettierd' },
      lua = { 'stylua' },
      python = { 'isort', 'black' },
      cpp = { 'clang_format' },
      c = { 'clang_format' },
    },
  },
}
