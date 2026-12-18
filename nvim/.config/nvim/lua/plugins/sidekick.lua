local context = require 'config.codex_context'

return {
  'folke/sidekick.nvim',
  opts = {
    nes = { enabled = false },
    cli = {
      win = {
        layout = 'right',
        wo = { winbar = "  %<%{get(t:, 'codex_location', 'No file')}" },
        split = { width = 0.40 },
        keys = {
          hide_cmd_l = { '<D-l>', 'hide', mode = 'nt', desc = 'Hide Codex' },
          hide_f8 = { '<F8>', 'hide', mode = 'nt', desc = 'Hide Codex' },
        },
      },
    },
  },
  config = function(_, opts)
    context.setup()
    require('sidekick').setup(opts)
    -- Only discover Codex sessions for this sidebar.
    require('sidekick.config').cli.tools = { codex = {} }
  end,
  keys = {
    {
      '<leader>ac',
      context.toggle,
      mode = { 'n', 'x' },
      desc = 'Codex sidebar or attach selection',
    },
    {
      '<D-l>',
      context.attach,
      mode = { 'n', 'x', 'i' },
      desc = 'Reference selection or cursor in Codex',
    },
    {
      '<F8>',
      context.attach,
      mode = { 'n', 'x', 'i' },
      desc = 'Reference selection or cursor in Codex',
    },
  },
}
