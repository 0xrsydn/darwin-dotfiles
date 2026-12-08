-- Loaded by LazyVim after its own defaults (lazyvim/config/options.lua).

-- On a Linux machine with no display (SSH, OrbStack), copy through the
-- terminal with OSC 52. Nvim would otherwise pick OrbStack's pbcopy shim,
-- which fails silently on an isolated machine ("dial: no such file").
-- Paste reads Nvim's own register, since terminals often refuse OSC 52 reads.
if vim.fn.has("mac") == 0 and not vim.env.WAYLAND_DISPLAY and not vim.env.DISPLAY then
  local osc52 = require("vim.ui.clipboard.osc52")
  local function paste()
    return { vim.fn.split(vim.fn.getreg(""), "\n"), vim.fn.getregtype("") }
  end
  vim.opt.clipboard = "unnamedplus"
  vim.g.clipboard = {
    name = "OSC 52",
    copy = { ["+"] = osc52.copy("+"), ["*"] = osc52.copy("*") },
    paste = { ["+"] = paste, ["*"] = paste },
  }
end
