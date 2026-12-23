local clang = { c = true, cpp = true, objc = true, objcpp = true, cuda = true }

-- Let the C indenter align an under-indented line in one keystroke.
local function smart_indent()
  if not clang[vim.bo.filetype] or vim.fn.mode() ~= 'i' then return end
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local line = vim.api.nvim_get_current_line()
  if line:sub(1, col):find('%S') or vim.fn.indent(row) >= vim.fn.cindent(row) then return end
  -- Native insert-mode Ctrl-F reindents without invoking the Find mapping.
  vim.api.nvim_feedkeys(vim.keycode('<C-f>'), 'ni', false)
  return true
end

local function in_comment()
  -- Check the character just typed, including at the end of a comment.
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  if col == 0 then return false end
  if vim.treesitter.highlighter.active[vim.api.nvim_get_current_buf()] then
    local node = vim.treesitter.get_node { pos = { row - 1, col - 1 }, ignore_injections = true }
    if node and node:type():find('comment') then return true end
  end
  -- Vim syntax handles C++ on machines without a Tree-sitter parser.
  for _, id in ipairs(vim.fn.synstack(row, col)) do
    if vim.fn.synIDattr(id, 'name'):lower():find('comment') then return true end
  end
  return false
end

return {
  'saghen/blink.cmp',
  event = 'VimEnter',
  version = '*',
  dependencies = {
    -- Snippet Engine
    {
      'L3MON4D3/LuaSnip',
      version = '2.*',
      build = (function()
        -- Build Step is needed for regex support in snippets.
        -- This step is not supported in many windows environments.
        -- Remove the below condition to re-enable on windows.
        if vim.fn.has 'win32' == 1 or vim.fn.executable 'make' == 0 then
          return
        end
        return 'make install_jsregexp'
      end)(),
      dependencies = {
        -- `friendly-snippets` contains a variety of premade snippets.
        --    See the README about individual language/framework/plugin snippets:
        --    https://github.com/rafamadriz/friendly-snippets
        -- {
        --   'rafamadriz/friendly-snippets',
        --   config = function()
        --     require('luasnip.loaders.from_vscode').lazy_load()
        --   end,
        -- },
      },
      opts = {},
    },
    'folke/lazydev.nvim',
  },
  --- @module 'blink.cmp'
  --- @type blink.cmp.Config
  opts = {
    enabled = function()
      return not clang[vim.bo.filetype] or not in_comment()
    end,
    keymap = {
      -- 'default' (recommended) for mappings similar to built-in completions
      --   <c-y> to accept ([y]es) the completion.
      --    This will auto-import if your LSP supports it.
      --    This will expand snippets if the LSP sent a snippet.
      -- 'super-tab' for tab to accept
      -- 'enter' for enter to accept
      -- 'none' for no mappings
      --
      -- For an understanding of why the 'default' preset is recommended,
      -- you will need to read `:help ins-completion`
      --
      -- No, but seriously. Please read `:help ins-completion`, it is really good!
      --
      -- All presets have the following mappings:
      -- <tab>/<s-tab>: move to right/left of your snippet expansion
      -- <c-space>: Open menu or open docs if already open
      -- <c-n>/<c-p> or <up>/<down>: Select next/previous item
      -- <c-e>: Hide menu
      -- <c-k>: Toggle signature help
      --
      -- See :h blink-cmp-config-keymap for defining your own keymap
      preset = 'default',
      ['<CR>'] = { 'select_and_accept', 'fallback' },
      ['<Tab>'] = { 'select_and_accept', 'snippet_forward', smart_indent, 'fallback' },

      -- For more advanced Luasnip keymaps (e.g. selecting choice nodes, expansion) see:
      --    https://github.com/L3MON4D3/LuaSnip?tab=readme-ov-file#keymaps
    },

    appearance = {
      -- 'mono' (default) for 'Nerd Font Mono' or 'normal' for 'Nerd Font'
      -- Adjusts spacing to ensure icons are aligned
      nerd_font_variant = 'mono',
    },

    completion = {
      trigger = {
        show_on_keyword = true,
        show_on_trigger_character = true,
        show_on_backspace_in_keyword = true,
        show_on_blocked_trigger_characters = function()
          if clang[vim.bo.filetype] then return { ' ', '\n', '\t', ':' } end
          return { ' ', '\n', '\t' }
        end,
      },
      menu = { auto_show = true },
      list = { selection = { preselect = true, auto_insert = false } },
      ghost_text = { enabled = true },
      -- By default, you may press `<c-space>` to show the documentation.
      -- Optionally, set `auto_show = true` to show the documentation after a delay.
      documentation = { auto_show = false, auto_show_delay_ms = 500 },
    },

    sources = {
      default = function()
        if clang[vim.bo.filetype] then return { 'lsp', 'path' } end
        return { 'lsp', 'path', 'snippets', 'buffer', 'lazydev' }
      end,
      -- Blink bypasses this threshold for manual requests and LSP triggers.
      min_keyword_length = function(ctx)
        if not clang[vim.bo.filetype] then return 0 end
        local prefix = ctx.line:sub(1, ctx.bounds.start_col - 1)
        return prefix:sub(-2) == '::' and 1 or 2
      end,
      providers = {
        lazydev = {
          module = 'lazydev.integrations.blink',
          score_offset = 100,
        },
      },
    },

    snippets = { preset = 'luasnip' },

    -- Blink.cmp includes an optional, recommended rust fuzzy matcher,
    -- which automatically downloads a prebuilt binary when enabled.
    --
    -- By default, we use the Lua implementation instead, but you may enable
    -- the rust implementation via `'prefer_rust_with_warning'`
    --
    -- See :h blink-cmp-config-fuzzy for more information
    fuzzy = { implementation = 'lua' },

    -- Shows a signature help window while you type arguments for a function
    signature = {
      enabled = true,
      trigger = {
        show_on_insert = true,
        show_on_accept = true,
        show_on_trigger_character = true,
      },
      window = {
        -- Blink otherwise prefers whichever side has more free space.
        direction_priority = function()
          return vim.fn.winline() >= 4 and { 'n' } or { 's' }
        end,
        border = 'rounded',
        winblend = 0,
        show_documentation = false,
      },
    },
  },
}
