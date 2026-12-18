local function codex()
  local cli = require 'sidekick.cli'
  if vim.fn.mode():match '^[vV\22]' then
    cli.send {
      name = 'codex',
      msg = '{position}\n{selection}',
      focus = true,
      submit = false,
    }
  else
    cli.toggle { name = 'codex', focus = true }
  end
end

return {
  'folke/sidekick.nvim',
  opts = {
    nes = { enabled = false },
    cli = {
      win = {
        layout = 'right',
        split = { width = 0.40 },
        keys = {
          hide_cmd_l = { '<D-l>', 'hide', mode = 'nt', desc = 'Hide Codex' },
          hide_f8 = { '<F8>', 'hide', mode = 'nt', desc = 'Hide Codex' },
        },
      },
    },
  },
  config = function(_, opts)
    require('sidekick').setup(opts)
    -- Only discover Codex sessions for this sidebar.
    require('sidekick.config').cli.tools = { codex = {} }
  end,
  keys = {
    { '<leader>ac', codex, mode = { 'n', 'x' }, desc = 'Codex sidebar or attach selection' },
    { '<D-l>', codex, mode = { 'n', 'x', 'i' }, desc = 'Codex sidebar or attach selection' },
    { '<F8>', codex, mode = { 'n', 'x', 'i' }, desc = 'Codex sidebar or attach selection' },
  },
}
