local M = {}
local api = vim.api
local focusing = false
local active = 'codex'
local labels = { codex = 'Codex', claude = 'Claude Code' }

local function location()
  local path = api.nvim_buf_get_name(0)
  if vim.bo.buftype ~= '' or path == '' then
    return
  end
  local mode = vim.fn.mode()
  if not mode:match '^[vV\22]' then
    return
  end
  local row, col = vim.fn.line '.', vim.fn.charcol '.'
  local range
  local first, start = vim.fn.line 'v', vim.fn.charcol 'v'
  if first > row or (first == row and start > col) then
    first, start, row, col = row, col, first, start
  end
  if mode == 'V' then
    range = first == row and ('L%d'):format(first)
      or ('L%d-L%d'):format(first, row)
  else
    if mode == '\22' then
      start, col = math.min(start, col), math.max(start, col)
    end
    range = ('L%d:C%d-L%d:C%d'):format(first, start, row, col)
  end
  local name = vim.fs.relpath(vim.fn.getcwd(), path) or path
  local ref = '@' .. vim.fn.strtrans(name) .. ':' .. range
  return ref, vim.bo.modified or vim.fn.filereadable(path) == 0
end

local function update()
  if focusing or vim.bo.buftype ~= '' then
    return
  end
  local ref, unsaved = location()
  local label = labels[active]
    .. (ref and '  ' .. ref or '')
    .. (unsaved and '  [unsaved]' or '')
  if vim.t.agent_location ~= label then
    vim.t.agent_location = label
    vim.cmd.redrawstatus()
  end
end

function M.setup()
  local group = api.nvim_create_augroup('AgentLocation', { clear = true })
  api.nvim_create_autocmd({
    'CursorMoved',
    'CursorMovedI',
    'ModeChanged',
    'BufEnter',
    'BufModifiedSet',
    'BufFilePost',
  }, {
    group = group,
    callback = function()
      if vim.bo.buftype == '' and not focusing then
        for _, w in ipairs(api.nvim_tabpage_list_wins(0)) do
          if vim.w[w].sidekick_cli then
            update()
            return
          end
        end
      end
    end,
  })
  update()
end

function M.switch()
  local next_tool = active == 'codex' and 'claude' or 'codex'
  if vim.fn.executable(next_tool) ~= 1 then
    vim.notify(
      labels[next_tool] .. ' is not installed or missing from PATH',
      vim.log.levels.WARN
    )
    return
  end
  local cli = require 'sidekick.cli'
  -- Hide rather than close, so drafts and histories stay with their own CLI.
  cli.hide { name = active }
  active = next_tool
  vim.t.agent_location = labels[active]
  vim.schedule(function()
    cli.show { name = active, focus = true }
  end)
end

function M.toggle()
  if vim.fn.mode():match '^[vV\22]' then
    return M.attach()
  end
  update()
  require('sidekick.cli').toggle { name = active, focus = true }
end

function M.attach()
  if not vim.fn.mode():match '^[vV\22]' then
    update()
    require('sidekick.cli').show { name = active, focus = true }
    return
  end
  local ref, unsaved = location()
  if not ref then
    vim.notify(
      'Select a named file to reference in the sidebar',
      vim.log.levels.INFO
    )
    return
  end
  update()
  if unsaved then
    vim.notify 'The agent reads the saved version. Save before submitting to include edits.'
  end
  -- Keep the selected range while Sidekick exits Visual mode to focus the CLI.
  focusing = true
  if active == 'claude' then
    ref = ref:gsub(':L(%d+)%-L(%d+)$', '#L%1-%2'):gsub(':L(%d+)$', '#L%1')
  end
  require('sidekick.cli').send {
    name = active,
    text = { { { ref } } },
    focus = true,
    submit = false,
  }
  vim.schedule(function()
    focusing = false
  end)
end

return M
