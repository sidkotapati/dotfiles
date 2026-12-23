return {
  cmd = {
    'clangd',
    '-j=' .. #vim.uv.cpu_info(),
    '--clang-tidy',
  },
}
