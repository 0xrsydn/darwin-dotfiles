-- Rex hermes-vm actions and keybindings for this Mac, linked to
-- ~/.config/rex/hermes.lua and loaded by ~/.config/rex/init.lua.
-- After a rebuild, run `rex config reload`.
--
-- The app resolves keys with this Mac's keymap even while a hermes-vm
-- session is in front, so hermes-vm's own bindings never fire from here.
-- This file copies them: each key hermes-vm binds to one of its init.lua
-- actions runs that action on hermes-vm through the CLI, and its prompts
-- come back to this app. The actions and their keys stay in hermes-vm's
-- config (personal-clan-nix); after changing it, run `rex config reload`
-- on hermes-vm and then here.

local HOME = os.getenv("HOME")
local HERMES = "https://hermes-vm.tail2b4d49.ts.net:7297"
-- The server's PATH is /usr/bin:/bin:/usr/sbin:/sbin, so name the CLI that
-- ships with the server.
local REX = HOME .. "/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex"
local LOG = HOME .. "/Library/Logs/rex-hermes-actions.log"
-- The last keymap hermes-vm sent, so its keys survive a reload while it's
-- unreachable.
local CACHE = HOME .. "/Library/Caches/rex-hermes-keymap.json"
-- Seconds a load waits for hermes-vm before it falls back to the cache.
local FETCH_TIMEOUT = 5
-- Seconds to wait for a remote action that fails before it asks anything,
-- such as attach_agent with no hc terminals, so its error shows in the app.
local QUICK_FAILURE = 3

local function log(msg)
  local f = io.open(LOG, "a")
  if f ~= nil then
    f:write(os.date("%Y-%m-%dT%H:%M:%S "), msg, "\n")
    f:close()
  end
end

local function read_file(path)
  local f = io.open(path, "r")
  if f == nil then
    return nil
  end
  local text = f:read("*a")
  f:close()
  return text
end

local function write_file(path, text)
  local tmp = path .. ".tmp"
  local f = io.open(tmp, "w")
  if f == nil then
    return
  end
  f:write(text)
  f:close()
  os.rename(tmp, path)
end

local function last_line(path)
  local last
  for line in (read_file(path) or ""):gmatch("[^\n]+") do
    if line:match("%S") then
      last = line
    end
  end
  return last
end

local function decode(text)
  local ok, v = pcall(rex.json.decode, text or "")
  if ok then
    return v
  end
  return nil
end

-- Run a command against hermes-vm and return its decoded JSON output.
local function hermes_json(argv)
  local cmd = { REX, "-S", HERMES }
  for _, a in ipairs(argv) do
    cmd[#cmd + 1] = a
  end
  local r = rex.exec(cmd, { timeout = FETCH_TIMEOUT })
  if r == nil or not r.ok then
    return nil, r
  end
  return decode(r.stdout), r
end

local USER = os.getenv("USER") or "rasyidanakbar"
local LOCAL_PATH_PREPEND = {
  "/etc/profiles/per-user/" .. USER .. "/bin",
  "/run/current-system/sw/bin",
  HOME .. "/.local/bin",
  HOME .. "/.cargo/bin",
  "/opt/homebrew/bin",
  "/usr/local/bin",
}

local function is_hermes(ctx)
  return ctx.server ~= nil and ctx.server:find("hermes-vm", 1, true) == 1
end

local function require_hermes(ctx)
  if not is_hermes(ctx) then
    error("Switch to a hermes-vm session first.", 0)
  end
end

-- Run hermes-vm's action `name` without waiting. An action here has 30
-- seconds, and the remote prompt waits for me longer than that.
--
-- While a hermes-vm session is in front, ctx.server is that host's label and
-- ctx.session_id/ctx.block_id are the remote session and focused pane, so
-- the remote action opens its windows where I'm looking.
local function run_remote(ctx, name, args)
  log(name .. " session=" .. tostring(ctx.session_id) .. " block=" .. tostring(ctx.block_id))
  require_hermes(ctx)
  -- sh appends the CLI's output to the log, so a failure leaves a trace.
  local argv = { "/bin/sh", "-c", 'log=$1; shift; exec "$@" >>"$log" 2>&1', "sh", LOG }
  for _, a in ipairs({ REX, "-S", HERMES, "-s", ctx.session_id }) do
    argv[#argv + 1] = a
  end
  if ctx.block_id ~= nil then
    argv[#argv + 1] = "-b"
    argv[#argv + 1] = ctx.block_id
  end
  for _, a in ipairs({ "do", name, "--origin", ctx.origin == "key" and "key" or "palette" }) do
    argv[#argv + 1] = a
  end
  if args ~= nil and next(args) ~= nil then
    argv[#argv + 1] = "--args"
    argv[#argv + 1] = rex.json.encode(args)
  end
  local h, err = rex.exec.start(argv, { detach = true, stdout = false, stderr = false })
  if h == nil then
    error(err, 0)
  end
  -- A remote prompt keeps the command running, so a timeout here is the
  -- normal case, and the command carries on detached.
  local r = h:wait(QUICK_FAILURE)
  if r ~= nil and not r.ok then
    local msg = last_line(LOG) or ("exit " .. tostring(r.code))
    error((msg:gsub("^Error: ", "")), 0)
  end
end

local FALLBACK_BINDINGS = {
  { keys = { "cmd+shift+e" }, action = "rex_tree_toggle" },
  { keys = { "cmd+shift+o" }, action = "rex_tree_find" },
  { keys = { "ctrl+cmd+right" }, action = "rex_tree_wider" },
  { keys = { "ctrl+cmd+left" }, action = "rex_tree_narrower" },
  { keys = { "alt+cmd+[KeyV]" }, action = "open_nvim" },
}

local local_handlers = {}
local rex_tree_path = HOME .. "/.config/rex/rex_tree.lua"
local tree_ok, tree_mod = pcall(dofile, rex_tree_path)
if tree_ok and type(tree_mod) == "table" and type(tree_mod.setup) == "function" then
  local_handlers = tree_mod.setup{
    bind = false,
    rex_bin = REX,
    path_prepend = LOCAL_PATH_PREPEND,
    dispatch = function(name, ctx, args, run_local)
      if is_hermes(ctx) then
        return run_remote(ctx, name, args)
      end
      return run_local(ctx, args)
    end,
  } or {}
end

-- One action runs any hermes-vm action: keys pass its name as `action`, and
-- the command palette asks for one. Actions that also exist locally (rex-tree,
-- open_nvim) run directly on this Mac when a local tab is focused.
rex.action{
  name = "hermes",
  title = "hermes-vm: Run Action…",
  category = "hermes-vm",
  run = function(ctx, args)
    local name = args.action
    if name ~= nil and not is_hermes(ctx) and local_handlers[name] ~= nil then
      return local_handlers[name](ctx, args.args or {})
    end
    require_hermes(ctx)
    if name == nil then
      local list = hermes_json({ "actions", "--json" })
      local items = {}
      for _, a in ipairs((list and list.actions) or {}) do
        -- Dotted names are block methods; init.lua actions have no dot.
        if a.title ~= nil and not a.name:find(".", 1, true) then
          items[#items + 1] = { id = a.name, title = a.title, subtitle = a.description }
        end
      end
      if #items == 0 then
        error("hermes-vm didn't list any actions.", 0)
      end
      name = rex.ui.pick{ title = "Run on hermes-vm", items = items }
      if name == nil then
        return
      end
    end
    run_remote(ctx, name, args.args)
  end,
}

-- Copy hermes-vm's bindings. Fetch them now, or use the last copy.
local function hermes_bindings()
  local keymap, r = hermes_json({ "keymap", "--json" })
  if keymap ~= nil and keymap.bindings ~= nil then
    write_file(CACHE, rex.json.encode(keymap))
    return keymap.bindings, "hermes-vm"
  end
  local why = r == nil and "not reachable" or (r.timed_out and "timed out" or r.stderr)
  rex.log("hermes-vm keymap unavailable (" .. tostring(why) .. "), using " .. CACHE)
  local cached = decode(read_file(CACHE))
  return (cached and cached.bindings) or {}, "cache"
end

local DIRECT_ACTIONS = {}
for name in pairs(local_handlers) do
  DIRECT_ACTIONS[name] = true
end

local function register_hermes_proxy(spec)
  DIRECT_ACTIONS[spec.name] = true
  rex.action{
    name = spec.name,
    title = spec.title,
    description = spec.description,
    category = spec.category,
    keywords = spec.keywords,
    run = function(ctx, args)
      return run_remote(ctx, spec.name, args)
    end,
  }
end

register_hermes_proxy{
  name = "deploy_machine",
  title = "Fleet: Deploy Machine…",
  description = "Build and deploy a machine from main@origin on hermes-vm.",
  category = "Fleet",
  keywords = "fleet deploy build machine clan hermes nixos",
}

register_hermes_proxy{
  name = "attach_agent",
  title = "Agents: Attach hc Terminal…",
  description = "Pick a live herdr-core terminal on hermes-vm and attach to it.",
  category = "Agents",
  keywords = "agent hc herdr attach terminal hermes",
}

local bindings, from = hermes_bindings()
local bound_actions = {}
local count = 0
for _, b in ipairs(bindings) do
  -- Only hermes-vm's own init.lua actions, outside modes. A dotted action
  -- is the app's or a block's, which this Mac's keymap already handles.
  if b.mode == nil and b.action ~= nil and not b.action:find(".", 1, true) then
    local key = table.concat(b.keys, ">")
    if DIRECT_ACTIONS[b.action] then
      rex.bind(key, b.action, b.args)
    else
      rex.bind(key, "hermes", { action = b.action, args = b.args })
    end
    bound_actions[b.action] = true
    count = count + 1
  end
end
for _, fb in ipairs(FALLBACK_BINDINGS) do
  if not bound_actions[fb.action] then
    local key = table.concat(fb.keys, ">")
    if DIRECT_ACTIONS[fb.action] then
      rex.bind(key, fb.action)
    else
      rex.bind(key, "hermes", { action = fb.action })
    end
    count = count + 1
  end
end
rex.log("copied " .. count .. " hermes-vm bindings from " .. from)

-- Terminal Browser actions and keys. Loaded last so its keys stay on top of
-- the copied hermes-vm bindings.
local browser_ok, browser_err = pcall(dofile, HOME .. "/.config/rex/browser.lua")
if not browser_ok then
  rex.log("terminal-browser config not loaded: " .. tostring(browser_err))
end
