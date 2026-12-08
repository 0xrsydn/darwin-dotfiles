-- Terminal Browser (terminal-browser.sh) actions and keys for this Mac,
-- linked to ~/.config/rex/browser.lua and loaded at the end of hermes.lua.
-- After a rebuild, run `rex config reload`.
--
-- Keys (free in Rex's defaults and in hermes.lua's copied bindings):
--   cmd+shift+b     terminal_browser_open  Browser: Open Terminal Browser
--   alt+cmd+[KeyO]  terminal_browser_url   Browser: Open URL in Terminal Browser…
--
-- terminal-browser is an Electron app, so it only runs on this Mac. On a
-- local tab it opens in a split to the right. hermes-vm has no Electron, so
-- from a hermes-vm tab it opens in a tab of a local session and loads the
-- page through hermes-vm with `--ssh`, which reaches hermes-vm's localhost.

local HOME = os.getenv("HOME")
local USER = os.getenv("USER") or "rasyidanakbar"
-- The server's PATH is /usr/bin:/bin:/usr/sbin:/sbin, so name the CLI that
-- ships with the server. terminal-browser runs `$REX_BIN_DIR/rex` to find
-- and split panes.
local REX_BIN_DIR = HOME .. "/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS"
local REX = REX_BIN_DIR .. "/rex"
local BIN = "terminal-browser"
local SSH_TARGET = "hermes@hermes-vm"
local DEFAULT_URL = "http://localhost:3000"
-- Local session that a hermes-vm browser opens in when there is no other
-- local session, and the one it prefers when it exists.
local LOCAL_SESSION = "browser"
local SHELL = "com.superlogical.terminal.shell"
local TERMINAL = "com.superlogical.terminal"

local PATH_PREPEND = {
  "/etc/profiles/per-user/" .. USER .. "/bin",
  "/run/current-system/sw/bin",
  HOME .. "/.local/bin",
  HOME .. "/.cargo/bin",
  "/opt/homebrew/bin",
  "/usr/local/bin",
}
local FULL_PATH = table.concat(PATH_PREPEND, ":") .. ":/usr/bin:/bin:/usr/sbin:/sbin"

local function is_hermes(ctx)
  return ctx.server ~= nil and ctx.server:find("hermes-vm", 1, true) == 1
end

local function append(list, items)
  for _, item in ipairs(items) do
    list[#list + 1] = item
  end
  return list
end

local function trim(s)
  return (s or ""):match("^%s*(.-)%s*$")
end

-- Ask for a URL. Returns nil when the prompt is cancelled or left empty.
local function ask_url(title)
  local answer, reason = rex.ui.input{
    title = title,
    placeholder = DEFAULT_URL,
    value = DEFAULT_URL,
  }
  if type(answer) == "table" then
    answer = answer.text
  end
  if answer == nil then
    if reason ~= nil and reason ~= "cancelled" then
      rex.log("terminal-browser: URL prompt ended (" .. tostring(reason) .. ")")
    end
    return nil
  end
  local url = trim(answer)
  if url == "" then
    return nil
  end
  return url
end

-- The focused pane's working directory, so `./page.html` opens from there.
local function pane_cwd(ctx)
  if ctx.block_id == nil then
    return nil
  end
  local ok, info = pcall(rex.block.call, TERMINAL, "process", { block_id = ctx.block_id })
  if ok and type(info) == "table" and type(info.foreground) == "table" then
    local cwd = info.foreground.cwd
    if type(cwd) == "string" and cwd ~= "" then
      return cwd
    end
  end
  return nil
end

-- terminal-browser's argv, run through env so it gets REX_BIN_DIR and telemetry opt-out.
local function browser_argv(args, extra_env)
  local argv = { "/usr/bin/env" }
  append(argv, extra_env or {})
  argv[#argv + 1] = "DO_NOT_TRACK=1"
  argv[#argv + 1] = "TERMINAL_BROWSER_NO_TELEMETRY=1"
  argv[#argv + 1] = "REX_BIN_DIR=" .. REX_BIN_DIR
  argv[#argv + 1] = BIN
  return append(argv, args or {})
end

-- Open terminal-browser in a split to the right of the focused local pane,
-- or in a new tab when no pane is focused.
local function open_local_split(ctx, args)
  local options = {
    command = browser_argv(args),
    shell = "none",
    path_prepend = PATH_PREPEND,
  }
  local cwd = pane_cwd(ctx)
  if cwd ~= nil then
    options.cwd = cwd
  end
  local layout = { block = { flavor = SHELL, label = "browser", options = options } }

  local res, err
  if ctx.block_id == nil then
    res, err = rex.call("session.new_window", {
      session_id = ctx.session_id,
      window_label = "Browser",
      layout = layout,
    })
  else
    res, err = rex.call("session.new_split", {
      session_id = ctx.session_id,
      anchor_id = ctx.block_id,
      direction = "horizontal",
      side = "after",
      ratio = 0.5,
      focus = true,
      layout = layout,
    })
  end
  if err ~= nil then
    error("terminal-browser: couldn't open a pane: " .. tostring(err), 0)
  end
  return res
end

-- Run the local CLI (never -S), so this reaches this Mac's server even while
-- a hermes-vm tab is in front.
local function local_rex_json(argv)
  local r = rex.exec(append({ REX }, argv), { timeout = 10 })
  if r == nil or not r.ok then
    local why = r == nil and "rex didn't start" or trim(r.stderr)
    error("terminal-browser: `rex " .. table.concat(argv, " ") .. "` failed: " .. why, 0)
  end
  local ok, value = pcall(rex.json.decode, r.stdout or "")
  if not ok or type(value) ~= "table" then
    error("terminal-browser: unexpected output from `rex " .. argv[1] .. "`", 0)
  end
  return value
end

-- Open terminal-browser in a new tab of a local session: the `browser`
-- session if it exists, else the first local session, else a new `browser`
-- session. Then ask the app to show it.
local function open_local_window(label, args)
  -- shell=none skips the login shell, so give env the full PATH.
  local command = browser_argv(args, { "PATH=" .. FULL_PATH })
  local list = local_rex_json({ "ls", "--json" })
  local target
  for _, s in ipairs(list.sessions or {}) do
    if s.label == LOCAL_SESSION then
      target = s
      break
    end
    target = target or s
  end

  local session_id, window_id
  if target == nil then
    local created = local_rex_json(append(
      { "new", LOCAL_SESSION, "--window", label, "--shell=none", "--json", "--" },
      command
    ))
    session_id = created.session_id
    local first = created.initial_windows and created.initial_windows[1]
    window_id = first and first.window_id
  else
    session_id = target.session_id
    local created = local_rex_json(append(
      { "window", "new", "-s", session_id, label, "--shell=none", "--json", "--" },
      command
    ))
    window_id = created.window_id
  end

  local args_select = { session_id = session_id }
  if window_id ~= nil then
    args_select.window_id = window_id
  end
  local ok, err = pcall(rex.client.queue, "session.select", args_select)
  if not ok then
    local where = (target and target.label) or LOCAL_SESSION
    error("terminal-browser: opened in local session '" .. tostring(where) .. "', tab '" .. label
      .. "', but Rex couldn't switch to it: " .. tostring(err), 0)
  end
  return { session_id = session_id, window_id = window_id }
end

-- From hermes-vm, `--ssh` sends the page's requests through hermes-vm, so
-- localhost URLs reach its dev servers.
local function open_from_hermes(url)
  return open_local_window("Browser · hermes-vm", { "open", "--ssh", SSH_TARGET, url })
end

rex.action{
  name = "terminal_browser_open",
  title = "Browser: Open Terminal Browser",
  description = "Open terminal-browser in a split on the right. From hermes-vm, ask for a URL and open it in a local tab through hermes-vm.",
  category = "Browser",
  keywords = "browser web chromium preview terminal-browser split ssh hermes",
  run = function(ctx)
    if is_hermes(ctx) then
      local url = ask_url("Open on hermes-vm (via SSH)")
      if url == nil then
        return
      end
      return open_from_hermes(url)
    end
    if ctx.server ~= nil then
      return open_local_window("Browser", {})
    end
    return open_local_split(ctx, {})
  end,
}

rex.action{
  name = "terminal_browser_url",
  title = "Browser: Open URL in Terminal Browser…",
  description = "Ask for a URL and open it in terminal-browser. From hermes-vm, load it through hermes-vm with --ssh.",
  category = "Browser",
  keywords = "browser web url open preview terminal-browser ssh hermes localhost",
  run = function(ctx)
    local hermes = is_hermes(ctx)
    local url = ask_url(hermes and "Open on hermes-vm (via SSH)" or "Open in Terminal Browser")
    if url == nil then
      return
    end
    if hermes then
      return open_from_hermes(url)
    end
    if ctx.server ~= nil then
      return open_local_window("Browser", { "open", url })
    end
    return open_local_split(ctx, { "open", url })
  end,
}

rex.bind("cmd+shift+b", "terminal_browser_open")
rex.bind("alt+cmd+[KeyO]", "terminal_browser_url")
