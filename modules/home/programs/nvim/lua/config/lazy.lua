local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  local lazyrepo = "https://github.com/folke/lazy.nvim.git"
  local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
  if vim.v.shell_error ~= 0 then
    vim.api.nvim_echo({
      { "Failed to clone lazy.nvim:\n", "ErrorMsg" },
      { out, "WarningMsg" },
      { "\nPress any key to exit..." },
    }, true, {})
    vim.fn.getchar()
    os.exit(1)
  end
end
vim.opt.rtp:prepend(lazypath)
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"
require("lazy").setup({
  spec = {
    {
      "LazyVim/LazyVim",
      import = "lazyvim.plugins",
    },

    { import = "plugins" },
  },


  -- In the dotfiles checkout, keep the lockfile in the repo so :Lazy update
  -- shows up in git; elsewhere use Home Manager's writable copy.
  lockfile = (function()
    local repo_lock = vim.fn.expand("~/Development/dotfiles/modules/home/programs/nvim/lazy-lock.json")
    return vim.uv.fs_stat(repo_lock) and repo_lock or vim.fn.stdpath("config") .. "/lazy-lock.json"
  end)(),

  defaults = {
    lazy = false,
    version = false,
  },

  install = { colorscheme = { "catppuccin-mocha", "habamax" } },

  checker = { enabled = false },
  change_detection = { notify = false },
  performance = {
    rtp = {
      disabled_plugins = {
        "gzip",
        "matchit",
        "matchparen",
        "netrwPlugin",
        "tarPlugin",
        "tohtml",
        "tutor",
        "zipPlugin",
      },
    },
  },
})
