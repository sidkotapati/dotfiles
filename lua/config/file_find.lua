local M = {}
local api = vim.api
local ns = api.nvim_create_namespace 'file_find'

function M.open()
  local win, buf = api.nvim_get_current_win(), api.nvim_get_current_buf()
  if vim.bo[buf].buftype ~= '' then
    return
  end
  local origin = api.nvim_win_get_cursor(win)
  local input = api.nvim_create_buf(false, true)
  vim.bo[input].bufhidden = 'wipe'
  vim.bo[input].filetype = 'FileFind'
  vim.b[input].completion = false
  local width = math.min(52, vim.o.columns - 4)
  local panel = api.nvim_open_win(input, true, {
    relative = 'editor',
    anchor = 'NE',
    row = 1,
    col = vim.o.columns - 1,
    width = width,
    height = 1,
    border = 'rounded',
    style = 'minimal',
    title = ' Find ',
    footer = ' Tab replace · Enter next · Esc close ',
  })
  vim.wo[panel].winblend = 0
  vim.wo[panel].wrap = false
  vim.wo[panel].signcolumn = 'yes'
  vim.wo[panel].cursorline = true
  vim.bo[input].autoindent = false
  api.nvim_set_hl(0, 'FileFindHit', { bg = '#584720', fg = '#ffe6a1' })
  api.nvim_set_hl(
    0,
    'FileFindCurrent',
    { bg = '#ffad52', fg = '#141620', bold = true }
  )
  local hits, index = {}, 0
  local query, replacement = '', ''
  local expanded, closed = false, false
  local tick, all_id, active_id

  local function remove(id)
    if id and api.nvim_win_is_valid(win) then
      pcall(vim.fn.matchdelete, id, win)
    end
  end
  local function cleanup()
    closed = true
    remove(all_id)
    remove(active_id)
  end
  local function close()
    if closed then
      return
    end
    local cursor = api.nvim_win_is_valid(win) and api.nvim_win_get_cursor(win)
    vim.cmd.stopinsert()
    if api.nvim_win_is_valid(panel) then
      api.nvim_win_close(panel, true)
    end
    -- Leaving insert mode normally moves one cell left in the restored window.
    vim.schedule(function()
      if
        cursor
        and api.nvim_get_current_win() == win
        and api.nvim_win_get_buf(win) == buf
      then
        api.nvim_win_set_cursor(win, cursor)
      end
    end)
  end
  api.nvim_create_autocmd(
    'WinClosed',
    { pattern = tostring(panel), once = true, callback = cleanup }
  )
  api.nvim_create_autocmd('BufLeave', {
    buffer = input,
    callback = function()
      vim.schedule(function()
        if not closed and api.nvim_get_current_win() ~= panel then
          close()
        end
      end)
    end,
  })
  local function focus_match()
    remove(active_id)
    active_id = nil
    local hit = hits[index]
    if hit then
      active_id = vim.fn.matchaddpos(
        'FileFindCurrent',
        { { hit[1], hit[2] + 1, #query } },
        102,
        -1,
        { window = win }
      )
      api.nvim_win_set_cursor(win, hit)
      api.nvim_win_call(win, function()
        vim.cmd 'silent! normal! zv'
      end)
    end
    local field = api.nvim_win_get_cursor(panel)[1]
    local title = field == 1 and 'Find' or 'Replace'
    local count = query ~= '' and ('  %d/%d'):format(index, #hits) or ''
    local footer = field == 1 and ' Tab replace · Enter next · Esc close '
      or ' Tab find · Enter replace · Ctrl Enter all '
    api.nvim_win_set_config(
      panel,
      { title = ' ' .. title .. count .. ' ', footer = footer }
    )
  end

  -- Use literal byte positions for edits and one window-local pattern for all
  -- visible matches. Never change the user's / register or highlight settings.
  local function scan(anchor)
    tick = api.nvim_buf_get_changedtick(buf)
    remove(all_id)
    all_id = nil
    hits, index = {}, 0
    if query ~= '' then
      for row, line in ipairs(api.nvim_buf_get_lines(buf, 0, -1, false)) do
        local from = 1
        while true do
          local first, last = line:find(query, from, true)
          if not first then
            break
          end
          hits[#hits + 1] = { row, first - 1 }
          if
            index == 0
            and (
              row > anchor[1] or (row == anchor[1] and first - 1 >= anchor[2])
            )
          then
            index = #hits
          end
          from = last + 1
        end
      end
      if #hits > 0 then
        if index == 0 then
          index = 1
        end
        all_id = vim.fn.matchadd(
          'FileFindHit',
          [[\C\V]] .. vim.fn.escape(query, [[\]]),
          101,
          -1,
          { window = win }
        )
      end
    end
    focus_match()
  end

  local function sync()
    if closed then
      return false
    end
    if not api.nvim_win_is_valid(win) or api.nvim_win_get_buf(win) ~= buf then
      close()
      return false
    end
    local lines = api.nvim_buf_get_lines(input, 0, -1, false)
    if #lines ~= (expanded and 2 or 1) then
      api.nvim_buf_set_lines(
        input,
        0,
        -1,
        false,
        expanded and { query, replacement } or { query }
      )
      return false
    end
    replacement = lines[2] or replacement
    if query ~= lines[1] or tick ~= api.nvim_buf_get_changedtick(buf) then
      query = lines[1]
      scan(origin)
    end
    return true
  end
  local function field(n)
    local text = n == 1 and query or replacement
    api.nvim_win_set_cursor(panel, { n, #text })
    vim.cmd 'startinsert!'
    focus_match()
  end
  local function toggle()
    if not sync() then
      return
    end
    expanded = not expanded
    api.nvim_win_set_height(panel, expanded and 2 or 1)
    api.nvim_buf_set_lines(
      input,
      0,
      -1,
      false,
      expanded and { query, replacement } or { query }
    )
    api.nvim_buf_clear_namespace(input, ns, 0, -1)
    for i = 1, expanded and 2 or 1 do
      api.nvim_buf_set_extmark(
        input,
        ns,
        i - 1,
        0,
        {
          sign_text = i == 1 and '⌕' or '↳',
          sign_hl_group = i == 1 and 'Title' or 'GitSignsAdd',
        }
      )
    end
    field(expanded and 2 or 1)
  end
  local function move(delta)
    if not sync() or #hits == 0 then
      return
    end
    index = (index - 1 + delta) % #hits + 1
    focus_match()
  end
  local function replace(all)
    if not sync() or not hits[index] then
      return
    end
    if vim.bo[buf].readonly or not vim.bo[buf].modifiable then
      vim.notify('Cannot edit this file', vim.log.levels.WARN)
      return
    end
    if
      all
      and vim.fn.confirm(
          ('Replace %d matches in this file?'):format(#hits),
          '&Replace all\n&Cancel',
          1
        )
        ~= 1
    then
      return
    end
    if tick ~= api.nvim_buf_get_changedtick(buf) then
      scan(origin)
      return
    end
    local current = hits[index]
    local last = all and #hits or index
    api.nvim_buf_call(buf, function()
      -- Separate each Enter action from earlier edits in the same insert session.
      vim.cmd 'let &l:undolevels = &l:undolevels'
      for i = last, all and 1 or index, -1 do
        if i < last then
          vim.cmd.undojoin()
        end
        local row, col = unpack(hits[i])
        api.nvim_buf_set_text(
          buf,
          row - 1,
          col,
          row - 1,
          col + #query,
          { replacement }
        )
      end
    end)
    if all then
      close()
      return
    end
    scan { current[1], current[2] + #replacement }
  end
  local function map(key, fn)
    vim.keymap.set({ 'i', 'n' }, key, fn, { buffer = input, nowait = true })
  end
  map('<Esc>', close)
  map('<C-c>', close)
  map('<F12>', function() field(1) end)
  map('<C-f>', function()
    field(1)
  end)
  map('<C-r>', toggle)
  map('<Tab>', function()
    if not expanded then
      toggle()
    else
      field(3 - api.nvim_win_get_cursor(panel)[1])
    end
  end)
  map('<CR>', function()
    if api.nvim_win_get_cursor(panel)[1] == 1 then
      move(1)
    else
      replace(false)
    end
  end)
  map('<C-CR>', function()
    if expanded then
      replace(true)
    else
      toggle()
    end
  end)
  map('<Up>', function()
    move(-1)
  end)
  map('<Down>', function()
    move(1)
  end)
  vim.keymap.set('i', '<BS>', function()
    return api.nvim_win_get_cursor(panel)[2] > 0 and '<BS>' or ''
  end, { buffer = input, expr = true })
  api.nvim_create_autocmd({ 'TextChangedI', 'TextChanged' }, {
    buffer = input,
    callback = function()
      sync()
    end,
  })
  api.nvim_buf_set_extmark(
    input,
    ns,
    0,
    0,
    { sign_text = '⌕', sign_hl_group = 'Title' }
  )
  scan(origin)
  vim.cmd 'startinsert!'
end
return M
