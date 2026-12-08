-- Obsidian-style live preview for Markdown and MDX: headings, lists,
-- checkboxes, tables, callouts and code blocks render in the buffer, and the
-- line under the cursor shows its raw Markdown so it stays editable.
return {
  {
    "MeanderingProgrammer/render-markdown.nvim",
    ft = { "markdown", "mdx" },
    dependencies = {
      "nvim-treesitter/nvim-treesitter",
      "nvim-mini/mini.icons",
    },
    opts = {
      file_types = { "markdown", "mdx" },
      -- Render while typing too, not only in normal mode.
      render_modes = true,
      -- Completion for callouts (> [!NOTE]) and checkboxes through blink.cmp.
      completions = { lsp = { enabled = true } },
      heading = { sign = false },
      code = { sign = false, width = "block", right_pad = 1 },
    },
    config = function(_, opts)
      require("render-markdown").setup(opts)
      Snacks.toggle({
        name = "Render Markdown",
        get = function()
          return require("render-markdown.state").enabled
        end,
        set = function(enabled)
          local m = require("render-markdown")
          if enabled then
            m.enable()
          else
            m.disable()
          end
        end,
      }):map("<leader>um")
    end,
  },
}
