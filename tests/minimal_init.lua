local root = vim.fn.fnamemodify(debug.getinfo(1, 'S').source:sub(2), ':h:h')
-- TODO: nix-shell?
local lazy_root = vim.fn.fnamemodify(root, ':h')
local data_dir = vim.fn.stdpath('data')

-- Disable swap files for testing
vim.opt.swapfile = false

-- Reset runtimepath to only include neovim runtime and our plugin
vim.opt.runtimepath = { root, vim.env.VIMRUNTIME }

-- Add plenary for testing
vim.opt.runtimepath:prepend(lazy_root .. '/plenary.nvim')

-- Add site dir for treesitter parsers
vim.opt.runtimepath:append(data_dir .. '/site')

vim.cmd.runtime('plugin/plenary.vim')

-- Setup tssorter with empty config (use queries only for testing)
require('tssorter').setup({
  sortables = {},
})
