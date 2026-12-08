-- Loaded by LazyVim after its own autocommands (lazyvim/config/autocmds.lua).

-- Prose: wrap at word boundaries, keep list indents on wrapped lines, and let
-- render-markdown conceal markup (the cursor line always shows raw text).
vim.api.nvim_create_autocmd("FileType", {
  pattern = { "markdown", "mdx" },
  callback = function()
    vim.opt_local.wrap = true
    vim.opt_local.linebreak = true
    vim.opt_local.breakindent = true
    vim.opt_local.conceallevel = 2
  end,
})
