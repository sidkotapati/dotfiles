return {
  'nvim-tree/nvim-tree.lua',
  cmd = 'NvimTreeToggle',
  opts = {
    filesystem_watchers = { enable = false },
    disable_netrw = false,
    hijack_netrw = false,
    hijack_directories = { enable = false },
    view = { side = 'left', width = 32 },
  },
}
