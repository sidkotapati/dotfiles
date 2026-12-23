local api = vim.api
local M = {}
local popup, target, hover_action
local timer = vim.uv.new_timer()

local function dismiss()
  timer:stop()
  target = nil
  if popup and api.nvim_win_is_valid(popup) then
    api.nvim_win_close(popup, true)
  end
  popup = nil
  hover_action = nil
end

local ns = api.nvim_create_namespace 'git_change_preview'

-- A zero-length range is anchored immediately before the changed lines.
local function start(range)
  return range.start + (range.count == 0 and 1 or 0)
end

-- Gitsigns can split one edit into adjacent add/delete/change hunks.
-- Reassemble them for display only, leaving staging and navigation untouched.
local function block(line, hunks)
  local h, index = require('gitsigns.hunks').find_hunk(line, hunks)
  if not h then
    return
  end
  local function adjacent(x, y)
    return start(x.added) + x.added.count == start(y.added)
      and start(x.removed) + x.removed.count == start(y.removed)
  end
  local first, last = index, index
  while first > 1 and adjacent(hunks[first - 1], hunks[first]) do
    first = first - 1
  end
  while last < #hunks and adjacent(hunks[last], hunks[last + 1]) do
    last = last + 1
  end
  if first == last then
    return h
  end
  local merged = {}
  for _, side in ipairs { 'removed', 'added' } do
    local lines = {}
    for i = first, last do
      vim.list_extend(lines, hunks[i][side].lines)
    end
    merged[side] = {
      start = start(hunks[first][side]) - (#lines == 0 and 1 or 0),
      count = #lines,
      lines = lines,
    }
  end
  return merged
end

local function render(buf, h, original)
  local old, new = h.removed, h.added
  local a, b = start(old), start(new)
  local digits =
    math.max(3, #tostring(math.max(a + old.count, b + new.count) + 1))
  local fmt = ' %' .. digits .. 's  %' .. digits .. 's │ %s '
  local lines, colors = {}, {}
  local function row(left, right, marker, text, color)
    lines[#lines + 1] = fmt:format(left or '', right or '', marker)
      .. text:gsub('\r$', '')
    colors[#lines] = color
  end
  local function context(left, right)
    if left < 1 or right < 1 or right > api.nvim_buf_line_count(buf) then
      return false
    end
    local text = api.nvim_buf_get_lines(buf, right - 1, right, false)[1]
    -- Never label a neighboring change as unchanged context.
    if
      not original
      or not original[left]
      or original[left]:gsub('\r$', '') ~= text
    then
      return false
    end
    row(left, right, ' ', text, 'GitPreviewContext')
    return true
  end
  local before = math.min(2, a - 1, b - 1)
  for i = 1, before do
    local prev = original and original[a - i]
    if
      not prev
      or prev:gsub('\r$', '')
        ~= api.nvim_buf_get_lines(buf, b - i - 1, b - i, false)[1]
    then
      before = i - 1
      break
    end
  end
  for i = before, 1, -1 do
    context(a - i, b - i)
  end
  for i, text in ipairs(old.lines) do
    row(a + i - 1, nil, '-', text, 'GitPreviewRemoved')
  end
  for i, text in ipairs(new.lines) do
    row(nil, b + i - 1, '+', text, 'GitPreviewAdded')
  end
  for i = 0, 1 do
    if not context(a + old.count + i, b + new.count + i) then
      break
    end
  end

  local preview = api.nvim_create_buf(false, true)
  vim.bo[preview].bufhidden = 'wipe'
  vim.bo[preview].tabstop = vim.bo[buf].tabstop
  api.nvim_buf_set_lines(preview, 0, -1, false, lines)
  vim.bo[preview].modifiable = false
  for i, color in ipairs(colors) do
    api.nvim_buf_set_extmark(preview, ns, i - 1, 0, { line_hl_group = color })
  end
  local prefix = #fmt:format('', '', ' ')
  local function emphasize(regions, offset, group)
    for _, region in ipairs(regions) do
      if region[4] > region[3] then
        api.nvim_buf_add_highlight(
          preview,
          ns,
          group,
          offset + region[1] - 1,
          prefix + region[3] - 1,
          prefix + region[4] - 1
        )
      end
    end
  end
  if old.count == new.count and old.count <= 100 then
    local removed, added =
      require('gitsigns.diff_int').run_word_diff(old.lines, new.lines)
    emphasize(removed, before, 'GitPreviewRemovedWord')
    emphasize(added, before + old.count, 'GitPreviewAddedWord')
  end
  return preview, lines
end

local function reset_hunk(buf, line, staged)
  if staged then
    vim.notify(
      'This change is staged. Unstage it with Space h u first.',
      vim.log.levels.INFO
    )
    return
  end
  local ok = vim.fn.confirm('Discard this Git change?', '&Discard\n&Cancel', 2)
  if ok ~= 1 then
    return
  end
  require('gitsigns').reset_hunk { line, line }
  dismiss()
end

local function show(p, keyboard)
  local buf = api.nvim_win_get_buf(p.winid)
  local cache = require('gitsigns.cache').cache[buf]
  if not cache then
    return
  end
  local h = block(p.line, cache.hunks)
  local staged = not h
  h = h or block(p.line, cache.hunks_staged)
  if not h then
    return
  end
  local b, lines =
    render(buf, h, staged and cache.compare_text_head or cache.compare_text)
  local width = 36
  for _, line in ipairs(lines) do
    width = math.max(width, vim.fn.strdisplaywidth(line))
  end
  width = math.min(width, vim.o.columns - 6)
  local above = p.screenrow > vim.o.lines / 2
  local available = above and p.screenrow - 3 or vim.o.lines - p.screenrow - 3
  local height =
    math.max(1, math.min(#lines, available, keyboard and vim.o.lines or 16))
  local footer
  if keyboard then
    footer = ' x reset hunk · q close '
  else
    footer = staged and ' Staged · Space h u to unstage '
      or ' Click here or press Space h r to discard '
  end
  if #lines > height then
    footer = footer .. ' · Space h p to scroll '
  end
  popup = api.nvim_open_win(b, keyboard, {
    relative = 'editor',
    style = 'minimal',
    focusable = keyboard,
    mouse = keyboard,
    row = above and p.screenrow - 1 or p.screenrow,
    col = math.max(0, math.min(p.screencol + 1, vim.o.columns - width - 2)),
    anchor = above and 'SW' or 'NW',
    width = width,
    height = height,
    border = 'rounded',
    title = (' %s +%d −%d '):format(
      staged and 'Staged' or 'Git',
      h.added.count,
      h.removed.count
    ),
    footer = footer,
  })
  vim.wo[popup].wrap = false
  vim.wo[popup].winblend = 0
  if not keyboard and not staged then
    hover_action = { buf = buf, line = p.line, popup = popup }
  end
  if keyboard then
    vim.keymap.set('n', 'x', function()
      reset_hunk(buf, p.line, staged)
    end, { buffer = b, nowait = true, desc = 'Reset this Git hunk' })
    for _, key in ipairs { 'q', '<Esc>', '<leader>hp' } do
      vim.keymap.set('n', key, dismiss, { buffer = b, nowait = true })
    end
    api.nvim_create_autocmd('BufLeave', {
      buffer = b,
      once = true,
      callback = function()
        local win = popup
        vim.schedule(function()
          if popup == win then
            dismiss()
          end
        end)
      end,
    })
  end
end

function M.preview()
  dismiss()
  local win = api.nvim_get_current_win()
  local line = vim.fn.line '.'
  show({
    winid = win,
    line = line,
    screenrow = vim.fn.screenpos(win, line, vim.fn.col '.').row,
    screencol = api.nvim_win_get_position(win)[2] + 1,
  }, true)
end

local function highlights()
  api.nvim_set_hl(0, 'GitPreviewContext', { fg = '#9099b7' })
  api.nvim_set_hl(0, 'GitPreviewRemoved', { bg = '#43232f', fg = '#ffb4b4' })
  api.nvim_set_hl(0, 'GitPreviewAdded', { bg = '#163a32', fg = '#a5e6b3' })
  api.nvim_set_hl(0, 'GitPreviewRemovedWord', { bg = '#80374b', bold = true })
  api.nvim_set_hl(0, 'GitPreviewAddedWord', { bg = '#226447', bold = true })
end

function M.setup()
  highlights()
  api.nvim_create_autocmd('ColorScheme', { callback = highlights })
  vim.o.mousemoveevent = true
  vim.keymap.set('n', '<MouseMove>', function()
    if popup and not target and api.nvim_win_is_valid(popup) then
      return
    end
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
    timer:start(
      220,
      0,
      vim.schedule_wrap(function()
        if target == p and api.nvim_win_is_valid(p.winid) then
          show(p, false)
        end
      end)
    )
  end, { desc = 'Preview Git changes in the gutter' })
  -- Clicking the highlighted Git gutter bar is the reliable mouse target
  -- for the undo action. Float footer clicks can be swallowed by the terminal.
  vim.keymap.set({ 'n', 'i' }, '<LeftMouse>', function()
    local p = vim.fn.getmousepos()
    local action = hover_action
    if not action or not api.nvim_win_is_valid(action.popup)
      or not target or p.winid ~= target.winid or p.wincol > 4
      or p.line ~= action.line or api.nvim_win_get_buf(p.winid) ~= action.buf
    then
      return '<LeftMouse>'
    end
    -- Expression mappings cannot edit text. Confirm after the mapping returns.
    vim.schedule(function()
      if action == hover_action and api.nvim_get_current_buf() == action.buf then
        reset_hunk(action.buf, action.line, false)
      end
    end)
    return ''
  end, { expr = true, desc = 'Click Git bar to reset hunk' })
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
