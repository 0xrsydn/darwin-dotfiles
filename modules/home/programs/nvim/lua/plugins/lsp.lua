-- LSP servers come from Nix (extraPackages in neovim.nix), so Mason stays off.
-- LazyVim enables each server listed here with vim.lsp.config/vim.lsp.enable
-- and supplies the keymaps (gd, gr, K, <leader>ca, <leader>cr, <leader>cd, ...).
return {
  { "mason-org/mason.nvim", enabled = false },
  { "mason-org/mason-lspconfig.nvim", enabled = false },

  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        -- The nix and json extras (lazyvim.json) add these, but neither binary
        -- is installed; nixd replaces nil to avoid nix 2.31.x test failures.
        nil_ls = { enabled = false },
        jsonls = { enabled = false },

        nixd = {
          settings = {
            nixd = {
              formatting = { command = { "nixfmt" } },
            },
          },
        },

        pyright = {
          settings = {
            python = {
              analysis = {
                typeCheckingMode = "basic",
                autoSearchPaths = true,
                useLibraryCodeForTypes = true,
              },
            },
          },
        },

        ts_ls = {},

        rust_analyzer = {
          settings = {
            ["rust-analyzer"] = {
              checkOnSave = { command = "clippy" },
            },
          },
        },

        gopls = {},
        clangd = {},

        mdx_analyzer = {
          -- Prefer the project's TypeScript; otherwise use the Nix one, since
          -- the server fails to start without a tsdk.
          before_init = function(_, config)
            local ts = config.init_options.typescript
            if not ts.tsdk or ts.tsdk == "" then
              local tsdk = require("lspconfig.util").get_typescript_server_path(config.root_dir)
              ts.tsdk = tsdk ~= "" and tsdk or vim.env.NVIM_TYPESCRIPT_TSDK
            end
          end,
        },

        -- Markdown links: follow [[wiki links]] and [text](file.md#heading)
        -- with gd, list backlinks with gr, complete note names and headings.
        -- mdx.nvim sets the "mdx" filetype, so list it alongside markdown.
        marksman = {
          filetypes = { "markdown", "markdown.mdx", "mdx" },
        },

        -- Harper grammar checking for prose. Keep the profile quiet so it does
        -- not enforce capitalization, spelling, sentence length, or house style.
        harper_ls = {
          filetypes = { "markdown", "text" },
          settings = {
            ["harper-ls"] = {
              diagnosticSeverity = "hint",
              linters = {
                AvoidContractions = false,
                AvoidCurses = false,
                Cant = false,
                CapitalizePersonalPronouns = false,
                GoogleNames = false,
                LongSentences = false,
                OrthographicConsistency = false,
                OxfordComma = false,
                SentenceCapitalization = false,
                SpellCheck = false,
                UseTitleCase = false,
              },
            },
          },
        },
      },
    },
  },
}
