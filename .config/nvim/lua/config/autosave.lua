local api = vim.api
local pending = {}

local function writable(buf)
  if not api.nvim_buf_is_loaded(buf) then return false end
  local opts = vim.bo[buf]
  return opts.modified and opts.modifiable and not opts.readonly
    and opts.buftype == '' and opts.buflisted
    and api.nvim_buf_get_name(buf) ~= ''
    and not api.nvim_buf_get_name(buf):match('^%a[%w+.-]*://')
end

api.nvim_create_autocmd('ModeChanged', {
  group = api.nvim_create_augroup('NormalModeAutosave', { clear = true }),
  pattern = '*:n',
  callback = function(event)
    local buf = event.buf
    if not writable(buf) then return end
    local token = {}
    pending[buf] = token
    vim.defer_fn(function()
      if pending[buf] ~= token then return end
      pending[buf] = nil
      if not writable(buf) then return end
      -- Another edit will schedule its own save on the next return.
      if api.nvim_get_current_buf() == buf and api.nvim_get_mode().mode ~= 'n' then return end
      local ok, err = pcall(api.nvim_buf_call, buf, function()
        vim.cmd "silent keepjumps update"
      end)
      if not ok then vim.notify('Autosave failed: ' .. tostring(err), vim.log.levels.WARN) end
    end, 120)
  end,
})
