-- LazyVim runs nvim-lint (debounced on write, read and InsertLeave).
return {
  {
    "mfussenegger/nvim-lint",
    opts = {
      linters_by_ft = {
        javascript = { "eslint" },
        typescript = { "eslint" },
        javascriptreact = { "eslint" },
        typescriptreact = { "eslint" },
        python = { "ruff" },
        sh = { "shellcheck" },
        bash = { "shellcheck" },
      },
    },
  },
}
