local api = vim.api
local M = {}
local popup, target
local timer = vim.uv.new_timer()

local function dismiss()
  timer:stop()
  target = nil
  if popup and api.nvim_win_is_valid(popup) then
    api.nvim_win_close(popup, true)
  end
  popup = nil
end

-- Read the pinned Gitsigns cache so staged changes work too, without moving
-- the editing cursor or launching a Git process on every mouse movement.
local function show()
  local p = vim.fn.getmousepos()
  if not target or p.winid ~= target.winid or p.line ~= target.line then
    return
  end
  local buf = api.nvim_win_get_buf(p.winid)
  local cache = require('gitsigns.cache').cache[buf]
  if not cache then
    return
  end
  local hunks = require 'gitsigns.hunks'
  local h = hunks.find_hunk(p.line, cache.hunks)
  local staged = not h
  h = h or hunks.find_hunk(p.line, cache.hunks_staged)
  if not h then
    return
  end
  local lines = hunks.patch_lines(h, vim.bo[buf].fileformat)
  if #lines == 0 then
    return
  end
  local height = math.min(#lines, 14, math.floor(vim.o.lines / 3))
  local width = 32
  for _, line in ipairs(lines) do
    width = math.max(width, vim.fn.strdisplaywidth(line))
  end
  width = math.min(width, 100, vim.o.columns - 6)
  local above = p.screenrow + height + 3 > vim.o.lines
  local b = api.nvim_create_buf(false, true)
  vim.bo[b].bufhidden = 'wipe'
  api.nvim_buf_set_lines(b, 0, -1, false, lines)
  vim.bo[b].modifiable = false
  local title = (' %s +%d −%d '):format(
    staged and 'Staged' or 'Git',
    h.added.count,
    h.removed.count
  )
  popup = api.nvim_open_win(b, false, {
    relative = 'editor',
    style = 'minimal',
    focusable = false,
    mouse = false,
    row = above and p.screenrow - 1 or p.screenrow,
    col = math.min(p.screencol + 1, vim.o.columns - width - 2),
    anchor = above and 'SW' or 'NW',
    width = width,
    height = height,
    border = 'rounded',
    title = title,
    footer = #lines > height and ' Space h p at change for full diff ' or nil,
  })
  vim.wo[popup].wrap = false
  vim.wo[popup].winblend = 0
  for i, line in ipairs(lines) do
    local group = line:sub(1, 1) == '+' and 'GitSignsAdd' or 'GitSignsDelete'
    api.nvim_buf_add_highlight(b, -1, group, i - 1, 0, -1)
  end
end

function M.setup()
  vim.o.mousemoveevent = true
  vim.keymap.set('n', '<MouseMove>', function()
    local p = vim.fn.getmousepos()
    -- Two sign slots occupy the first four cells, before line numbers.
    if p.winid == 0 or p.line == 0 or p.wincol > 4 then
      if target then
        dismiss()
      end
      return
    end
    if target and target.winid == p.winid and target.line == p.line then
      return
    end
    dismiss()
    if not vim.b[api.nvim_win_get_buf(p.winid)].gitsigns_head then
      return
    end
    target = p
    timer:start(220, 0, vim.schedule_wrap(show))
  end, { desc = 'Preview Git changes in the gutter' })
  api.nvim_create_autocmd(
    { 'CursorMoved', 'InsertEnter', 'WinLeave', 'WinScrolled', 'FocusLost' },
    {
      callback = function()
        if target then
          dismiss()
        end
      end,
    }
  )
end

return M
