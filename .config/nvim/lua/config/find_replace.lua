local M = {}
local api = vim.api
local ns = api.nvim_create_namespace 'find_replace'
local limit = 5000
local excludes = { '.git', 'target', 'node_modules', 'dist', 'build' }

-- Store byte offsets, not patterns. Replacement strings are never executed as commands.
local function collect(rows, file, line, text, query)
  local from = 1
  while #rows <= limit do
    local i, j = text:find(query, from, true)
    if not i then
      break
    end
    rows[#rows + 1] = { file = file, line = line, col = i - 1, text = text }
    from = j + 1
  end
end

local function scan_buffer(rows, file, buf, query)
  for n, text in ipairs(api.nvim_buf_get_lines(buf, 0, -1, false)) do
    collect(rows, file, n, text, query)
    if #rows > limit then
      break
    end
  end
end

-- Only edit buffers. Validate every previewed line before making the first change.
local function apply(rows, query, replacement)
  local groups = {}
  for _, r in ipairs(rows) do
    local group = groups[r.file] or {}
    groups[r.file] = group
    group[#group + 1] = r
  end
  for file, group in pairs(groups) do
    local b = type(file) == 'number' and file or vim.fn.bufadd(file)
    vim.fn.bufload(b)
    local bo = vim.bo[b]
    if bo.readonly or not bo.modifiable or bo.buftype ~= '' then
      error('Cannot edit ' .. file, 0)
    end
    group.buf = b
    for _, r in ipairs(group) do
      if api.nvim_buf_get_lines(b, r.line - 1, r.line, false)[1] ~= r.text then
        error('File changed. Check refreshed matches before retrying.', 0)
      end
    end
  end
  for _, group in pairs(groups) do
    local b = group.buf
    vim.bo[b].buflisted = true
    api.nvim_buf_call(b, function()
      -- Reverse order keeps earlier byte offsets valid. One undo step per file.
      for i = #group, 1, -1 do
        if i < #group then
          vim.cmd.undojoin()
        end
        local r = group[i]
        api.nvim_buf_set_text(
          b,
          r.line - 1,
          r.col,
          r.line - 1,
          r.col + #query,
          { replacement }
        )
      end
    end)
  end
end

local function panel(s, pos)
  local width = math.min(pos.width, vim.o.columns - 4)
  local height = math.max(1, math.min(pos.height - 1, vim.o.lines - 9))
  local input, list =
    api.nvim_create_buf(false, true), api.nvim_create_buf(false, true)
  local function float(b, row, h, title, focus)
    vim.bo[b].bufhidden = 'wipe'
    vim.bo[b].filetype = 'FindReplace'
    local win = api.nvim_open_win(b, focus, {
      relative = 'editor',
      row = row,
      col = pos.col,
      width = width,
      height = h,
      style = 'minimal',
      border = 'rounded',
      title = title,
      title_pos = 'center',
      focusable = focus,
      zindex = 60,
    })
    vim.wo[win].winblend = 0
    vim.wo[win].wrap = false
    vim.wo[win].winhighlight =
      'Normal:TelescopeNormal,FloatBorder:TelescopeBorder,FloatTitle:TelescopeTitle'
    return win
  end
  local results = float(list, pos.row + 4, height, ' Matches ', false)
  local win = float(
    input,
    pos.row,
    2,
    ' ' .. s.title .. ' · Literal · Tab switch · Ctrl R search ',
    true
  )
  vim.b[input].completion = false
  vim.wo[win].signcolumn = 'yes'
  api.nvim_buf_set_lines(input, 0, -1, false, { s.query, s.replacement })
  local function field(n)
    local line = api.nvim_buf_get_lines(input, n - 1, n, false)[1]
    api.nvim_win_set_cursor(win, { n, #line })
    vim.cmd 'startinsert!'
  end
  local rows, selected, generation, job, closed = {}, 1, 0
  local status
  local function close()
    if closed then
      return
    end
    closed = true
    vim.cmd.stopinsert()
    if job then
      pcall(job.kill, job, 15)
    end
    for _, w in ipairs { results, win } do
      if api.nvim_win_is_valid(w) then
        api.nvim_win_close(w, true)
      end
    end
  end
  api.nvim_create_autocmd(
    'WinClosed',
    { pattern = tostring(win), once = true, callback = close }
  )
  local function draw()
    if closed then
      return
    end
    local lines, spans = {}, {}
    local first = math.max(
      1,
      math.min(selected - math.floor(height / 2), #rows - height + 1)
    )
    for i = first, math.min(#rows, first + height - 1) do
      local r = rows[i]
      local name = s.dir and r.file:sub(#s.root + 2) .. ':' or ''
      local prefix = (i == selected and '› ' or '  ')
        .. name
        .. r.line
        .. '  '
      local before = r.text:sub(1, r.col):gsub('^%s+', '')
      local after = r.text:sub(r.col + #s.query + 1)
      local left = prefix .. before
      local new = s.replacement == '' and '∅' or s.replacement
      if vim.fn.strdisplaywidth(left .. s.query .. new) + 6 > width then
        left = prefix .. '…'
        if vim.fn.strdisplaywidth(left .. s.query .. new) + 6 > width then
          left = '  ' .. r.line .. '  …'
        end
      end
      local arrow = ' → '
      lines[#lines + 1] = left .. s.query .. arrow .. new .. after
      spans[#lines] = {
        #left,
        #left + #s.query,
        #left + #s.query + #arrow,
        #new,
        i == selected,
      }
    end
    if #lines == 0 then
      lines[1] = '  ' .. (status or 'No exact matches')
    end
    api.nvim_buf_set_lines(list, 0, -1, false, lines)
    api.nvim_buf_clear_namespace(list, ns, 0, -1)
    for i, x in ipairs(spans) do
      api.nvim_buf_add_highlight(list, ns, 'DiagnosticError', i - 1, x[1], x[2])
      api.nvim_buf_add_highlight(
        list,
        ns,
        'DiagnosticOk',
        i - 1,
        x[3],
        x[3] + x[4]
      )
      if x[5] then
        api.nvim_buf_set_extmark(
          list,
          ns,
          i - 1,
          0,
          { line_hl_group = 'TelescopeSelection', priority = 5 }
        )
      end
    end
    local label = status or (#rows .. ' matches')
    api.nvim_win_set_config(results, {
      title = ' ' .. label .. ' ',
      footer = ' ↑↓ select · Enter replace · Ctrl Enter all · Esc cancel ',
      footer_pos = 'center',
    })
  end
  local function refresh()
    generation = generation + 1
    local id = generation
    if job then
      pcall(job.kill, job, 15)
      job = nil
    end
    rows = {}
    local q = s.query
    local function finish(found, err)
      if closed or generation ~= id then
        return
      end
      job = nil
      if #found > limit then
        err = 'Over ' .. limit .. ' matches · refine search'
      end
      rows = err and {} or found
      status = err
      selected = math.max(1, math.min(selected, #rows))
      draw()
    end
    if q == '' then
      return finish({}, 'Type a search term')
    end
    local found = {}
    if not s.dir then
      scan_buffer(found, s.buf, s.buf, q)
      return finish(found)
    end
    status = 'Searching…'
    draw()
    vim.defer_fn(function()
      if closed or id ~= generation then
        return
      end
      local args = {
        'rg',
        '--sort',
        'path',
        '--json',
        '--fixed-strings',
        '--case-sensitive',
        '--no-config',
      }
      for _, d in ipairs(excludes) do
        vim.list_extend(args, { '-g', '!' .. d .. '/' })
      end
      vim.list_extend(args, { '--', q, '.' })
      local size, chunks = 0, {}
      job = vim.system(
        args,
        {
          cwd = s.root,
          stdout = function(_, data)
            if not data then
              return
            end
            size = size + #data
            if size <= 8000000 then
              table.insert(chunks, data)
            elseif job and id == generation then
              pcall(job.kill, job, 15)
            end
          end,
        },
        vim.schedule_wrap(function(res)
          if closed or id ~= generation then
            return
          end
          if size > 8000000 then
            return finish({}, 'Too many results · refine search')
          end
          if res.code > 1 then
            return finish(
              {},
              'Search failed: ' .. vim.trim(res.stderr or ''):match '[^\n]*'
            )
          end
          local seen = {}
          for raw in table.concat(chunks):gmatch '[^\n]+' do
            local event = vim.json.decode(raw)
            local d = event.data
            if event.type == 'match' and d.path.text and d.lines.text then
              local file =
                vim.fs.joinpath(s.root, (d.path.text:gsub('^%./', '')))
              local b = vim.fn.bufnr(file)
              if b > 0 and api.nvim_buf_is_loaded(b) then
                if not seen[file] then
                  scan_buffer(found, file, b, q)
                end
                seen[file] = true
              else
                collect(
                  found,
                  file,
                  d.line_number,
                  d.lines.text:gsub('\r?\n$', ''),
                  q
                )
              end
            end
            if #found > limit then
              break
            end
          end
          finish(found)
        end)
      )
    end, 100)
  end
  local function sync()
    local lines = api.nvim_buf_get_lines(input, 0, -1, false)
    if #lines ~= 2 then
      api.nvim_buf_set_lines(input, 0, -1, false, { s.query, s.replacement })
      vim.notify('Use single-line text in each field', vim.log.levels.WARN)
      return false
    end
    local changed = lines[1] ~= s.query
    s.query, s.replacement = lines[1], lines[2]
    api.nvim_buf_clear_namespace(input, ns, 0, -1)
    for i, sign in ipairs { '⌕', '↳' } do
      api.nvim_buf_set_extmark(input, ns, i - 1, 0, {
        sign_text = sign,
        sign_hl_group = i == 1 and 'DiagnosticError' or 'DiagnosticOk',
      })
    end
    if changed then
      selected = 1
      refresh()
    else
      draw()
    end
    return true
  end
  api.nvim_create_autocmd({ 'TextChangedI', 'TextChanged' }, {
    buffer = input,
    callback = function()
      sync()
    end,
  })
  local function replace(all)
    if not sync() or not rows[selected] or s.query == s.replacement then
      return
    end
    local targets = all and rows or { rows[selected] }
    if all then
      local files = {}
      for _, r in ipairs(rows) do
        files[r.file] = true
      end
      local msg = ('Replace %d matches in %d files? Changes will be unsaved.'):format(
        #rows,
        vim.tbl_count(files)
      )
      if vim.fn.confirm(msg, '&Replace all\n&Cancel', 1) ~= 1 then
        return
      end
    end
    local ok, err = pcall(apply, targets, s.query, s.replacement)
    if not ok then
      vim.notify(tostring(err), vim.log.levels.ERROR)
    elseif all then
      close()
      vim.schedule(function()
        vim.cmd.redraw()
        api.nvim_echo(
          { { ('Replaced %d matches · unsaved'):format(#targets) } },
          false,
          {}
        )
      end)
      return
    elseif s.replacement:find(s.query, 1, true) then
      selected = selected + 1
    end
    refresh()
  end
  local function map(key, fn)
    vim.keymap.set({ 'i', 'n' }, key, fn, { buffer = input, nowait = true })
  end
  map('<Esc>', close)
  map('<C-c>', close)
  map('<C-r>', function()
    sync()
    close()
    vim.schedule(function()
      M.open(s.dir, s)
    end)
  end)
  map('<Tab>', function()
    field(3 - api.nvim_win_get_cursor(win)[1])
  end)
  vim.keymap.set('i', '<BS>', function()
    return api.nvim_win_get_cursor(win)[2] > 0 and '<BS>' or ''
  end, { buffer = input, expr = true })
  for key, delta in pairs {
    ['<Up>'] = -1,
    ['<Down>'] = 1,
    ['<C-p>'] = -1,
    ['<C-n>'] = 1,
  } do
    map(key, function()
      selected = math.max(1, math.min(#rows, selected + delta))
      draw()
    end)
  end
  map('<CR>', function()
    replace(false)
  end)
  map('<C-CR>', function()
    replace(true)
  end)
  map('<C-s>', function()
    replace(true)
  end)
  api.nvim_win_set_cursor(win, { 2, #s.replacement })
  vim.schedule(function()
    if not closed and api.nvim_get_current_win() == win then
      api.nvim_feedkeys(
        api.nvim_replace_termcodes('<Esc>A', true, false, true),
        'ni',
        false
      )
    end
  end)
  sync()
  refresh()
end

function M.open(dir, s)
  s = s
    or {
      dir = dir,
      root = vim.fn.getcwd(),
      buf = api.nvim_get_current_buf(),
      title = dir and 'Directory' or 'Current file',
      query = '',
      replacement = '',
    }
  local actions = require 'telescope.actions'
  local state = require 'telescope.actions.state'
  local opts = require('telescope.themes').get_dropdown {
    layout_config = { width = 0.90, height = 0.80 },
    winblend = 0,
    previewer = false,
    default_text = s.query,
    prompt_title = s.title .. ' · Ctrl R replace',
    attach_mappings = function(buf, map)
      local function toggle()
        local p = state.get_current_picker(buf)
        local pos = api.nvim_win_get_position(p.prompt_win)
        local layout = {
          row = math.max(0, pos[1] - 1),
          col = math.max(0, pos[2] - 1),
          width = api.nvim_win_get_width(p.prompt_win),
          height = api.nvim_win_get_height(p.results_win),
        }
        s.query = p:_get_prompt()
        actions.close(buf)
        vim.schedule(function()
          panel(s, layout)
        end)
      end
      -- Reserve Ctrl-R for replacement here, without waiting for Telescope's insert chords.
      for _, suffix in ipairs { '<C-w>', '<C-a>', '<C-f>', '<C-l>' } do
        map('i', '<C-r>' .. suffix, false)
      end
      for _, mode in ipairs { 'i', 'n' } do
        map(mode, '<C-r>', toggle, { nowait = true })
        map(mode, '<Esc>', actions.close)
      end
      return true
    end,
  }
  local builtin = require 'telescope.builtin'
  if dir then
    opts.cwd = s.root
    opts.additional_args = { '--fixed-strings', '--no-config' }
    for _, d in ipairs(excludes) do
      vim.list_extend(opts.additional_args, { '-g', '!' .. d .. '/' })
    end
    builtin.live_grep(opts)
  else
    opts.bufnr = s.buf
    -- Project exclusions like build/ also match Bazel fastbuild/ paths.
    opts.file_ignore_patterns = {}
    builtin.current_buffer_fuzzy_find(opts)
  end
end
return M
