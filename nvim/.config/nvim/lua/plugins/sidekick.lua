local context = require 'config.codex_context'

return {
  'folke/sidekick.nvim',
  opts = {
    nes = { enabled = false },
    cli = {
      win = {
        layout = 'right',
        wo = { winbar = "  %<%{get(t:, 'agent_location', 'Codex')}" },
        split = { width = 0.40 },
        keys = {
          vim_normal = {
            'jk',
            'stopinsert',
            mode = 't',
            desc = 'Navigate chat with Vim motions',
          },
          hide_cmd_l = { '<D-l>', 'hide', mode = 'nt', desc = 'Hide sidebar' },
          hide_f8 = { '<F8>', 'hide', mode = 'nt', desc = 'Hide sidebar' },
        },
      },
    },
  },
  config = function(_, opts)
    context.setup()
    require('sidekick').setup(opts)
    -- Only discover Codex and Claude sessions for this sidebar.
    local editor = 'nvim -u NONE -i NONE -n'
    require('sidekick.config').cli.tools = {
      claude = { env = { VISUAL = editor, EDITOR = editor } },
      codex = { env = { VISUAL = editor, EDITOR = editor } },
    }
  end,
  keys = {
    {
      '<leader>am',
      context.switch,
      desc = 'Switch between Codex and Claude Code',
    },
    {
      '<leader>ac',
      context.toggle,
      mode = { 'n', 'x' },
      desc = 'AI sidebar or attach selection',
    },
    {
      '<D-l>',
      context.attach,
      mode = { 'n', 'x', 'i' },
      desc = 'Focus sidebar or attach visual selection',
    },
    {
      '<F8>',
      context.attach,
      mode = { 'n', 'x', 'i' },
      desc = 'Focus sidebar or attach visual selection',
    },
  },
}
