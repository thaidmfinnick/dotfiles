-- Runners: dev processes in floating terminals, started from the command palette
-- ("Run: Desktop (dev)", "Run: Server", ...). Each runner lives in its own floating
-- layer labelled run:<kind>. Hidden runners keep running. The terminal stays open
-- when the command stops, so you can re-run it with ↑ + enter.
--
-- A runner starts in the directory of the focused pane in the current tab, so open
-- the palette from a pane inside the repo (or worktree) you want to run.
local tree = require("modules.tree")

local RUNNERS = {
  desktop = { title = "Desktop", cmd = "mise run desktop",
              modes = { "dev", "prod", "local" }, bounds = { 0.01, 0.52, 0.32, 0.46 } },
  mobile  = { title = "Mobile",  cmd = "mise run mobile",
              modes = { "dev", "prod", "local" }, bounds = { 0.34, 0.52, 0.32, 0.46 } },
  server  = { title = "Server",  cmd = "mise run server",
              bounds = { 0.67, 0.52, 0.32, 0.46 } },
}
local ORDER = { desktop = 1, mobile = 2, server = 3 }

local last_tiled_block -- main pane to return to when runners are hidden

local function runner_kind(label)
  return label and label:match("^run:([%w_]+)")
end

-- Every runner currently open: { kind, label, block_id, layer_id, window_id, minimized }.
local function list_runners()
  local view, err = rex.session.view{}
  if err ~= nil then error(err, 0) end
  local out = {}
  for _, w in ipairs(view.windows) do
    for _, layer in ipairs(w.layers) do
      if layer.kind ~= "tiled" then
        for _, b in ipairs(layer.blocks or {}) do
          local kind = runner_kind(b.label)
          if kind then
            table.insert(out, {
              kind = kind, label = b.label, block_id = b.block_id, layer_id = layer.layer_id,
              window_id = w.window_id, minimized = layer.state == "minimized",
            })
          end
        end
      end
    end
  end
  table.sort(out, function(a, b) return (ORDER[a.kind] or 9) < (ORDER[b.kind] or 9) end)
  return out, view
end

local function require_runners()
  local runners, view = list_runners()
  if #runners == 0 then error("no runners; start one with Run: … in the command palette", 0) end
  return runners, view, tree.active_window(view)
end

local function any_visible_here(runners, view)
  for _, r in ipairs(runners) do
    if not r.minimized and r.window_id == view.active_window_id then return true end
  end
  return false
end

-- Move a runner's floating layer into the active window (tab) if it lives in another one.
local function bring_here(r, view)
  local active = tree.active_window(view)
  if not active or active.window_id == r.window_id then return r.layer_id end
  local anchor = active.focused_block_id
  if not anchor or runner_kind(anchor) then
    anchor = tree.first_block(active.layers[1].layout)
  end
  local _, e = rex.session.move_block{ block_id = r.block_id, anchor_block_id = anchor }
  if e ~= nil then error(e, 0) end
  local res, e2 = rex.session.float_block{ block_id = r.block_id, bounds = RUNNERS[r.kind].bounds }
  if e2 ~= nil then error(e2, 0) end
  return res.layer_id
end

local function show_all(runners, view)
  for _, r in ipairs(runners) do
    r.layer_id = bring_here(r, view)
    rex.session.set_layer_state{ layer_id = r.layer_id, state = "normal" }
  end
end

-- Directory to run in: the focused pane of the current tab. If a runner is focused,
-- use the main pane it was opened from (or the tab's first pane) instead.
local function current_cwd(ctx, runners, view)
  local block = ctx and ctx.block_id
  for _, r in ipairs(runners) do
    if r.block_id == block then
      block = last_tiled_block
      if not block then
        for _, w in ipairs(view.windows) do
          if w.window_id == r.window_id then block = tree.first_block(w.layers[1].layout) end
        end
      end
    end
  end
  local cwd = tree.block_cwd(block)
  if not cwd then error("can't read the current pane's directory; focus a terminal pane first", 0) end
  return cwd
end

local function start_runner(ctx, kind, mode)
  local spec = RUNNERS[kind]
  local label = "run:" .. kind .. (mode and (":" .. mode) or "")
  local cmd = spec.cmd .. (mode and (" " .. mode) or "")
  local runners, view = list_runners()
  local cwd = current_cwd(ctx, runners, view)
  local from_runner = false
  for _, r in ipairs(runners) do
    if r.block_id == (ctx and ctx.block_id) then from_runner = true end
  end
  if not from_runner and ctx then last_tiled_block = ctx.block_id end
  for _, r in ipairs(runners) do
    if r.kind == kind then
      -- Same runner, same mode, same folder: just show it.
      if r.label == label and tree.block_cwd(r.block_id) == cwd then
        rex.session.set_layer_state{ layer_id = bring_here(r, view), state = "normal", focus = true }
        return
      end
      -- Other mode (dev -> prod) or other folder (repo -> worktree): replace it.
      rex.session.close_layer{ layer_id = r.layer_id }
    end
  end
  local _, err = rex.session.new_layer{
    bounds = spec.bounds,
    focus  = true,
    layout = rex.layout.block{
      flavor  = "com.superlogical.terminal.shell",
      label   = label,
      options = { cwd = cwd, initial_input = cmd .. "\n" },
    },
  }
  if err ~= nil then error(err, 0) end
end

for kind, spec in pairs(RUNNERS) do
  for _, mode in ipairs(spec.modes or { false }) do
    rex.action{
      name  = "run_" .. kind .. (mode and ("_" .. mode) or ""),
      title = "Run: " .. spec.title .. (mode and (" (" .. mode .. ")") or ""),
      run   = function(ctx) start_runner(ctx, kind, mode or nil) end,
    }
  end
end

-- Show all runners in the current tab, or hide them (and refocus the main pane) if any is showing.
rex.action{
  name  = "runners_toggle",
  title = "Runners: Show / Hide",
  run   = function()
    local runners, view, active = require_runners()
    local visible = any_visible_here(runners, view)
    if not visible then
      local focused = active and active.focused_block_id
      local focused_is_runner = false
      for _, r in ipairs(runners) do
        if r.block_id == focused then focused_is_runner = true end
      end
      if focused and not focused_is_runner then last_tiled_block = focused end
      show_all(runners, view)
      return
    end
    for _, r in ipairs(runners) do
      rex.session.set_layer_state{ layer_id = r.layer_id, state = "minimized" }
    end
    local back = last_tiled_block
    if not back and active then back = tree.first_block(active.layers[1].layout) end
    if back then rex.session.focus_block{ block_id = back } end
  end,
}

-- Solo one runner: show and focus it, hide the others. Pressing it again while it is
-- the focused runner hides it and returns to the main pane.
for kind, spec in pairs(RUNNERS) do
  rex.action{
    name  = "runners_solo_" .. kind,
    title = "Runners: Solo " .. spec.title,
    run   = function()
      local runners, view, active = require_runners()
      local target
      for _, r in ipairs(runners) do
        if r.kind == kind then target = r end
      end
      if not target then
        error("no " .. kind .. " runner; start one with Run: " .. spec.title .. " in the command palette", 0)
      end
      local focused = active and active.focused_block_id
      local focused_is_runner = false
      for _, r in ipairs(runners) do
        if r.block_id == focused then focused_is_runner = true end
      end

      -- Already soloed and focused: hide it and go back.
      if focused == target.block_id and not target.minimized
          and target.window_id == view.active_window_id then
        rex.session.set_layer_state{ layer_id = target.layer_id, state = "minimized" }
        local back = last_tiled_block
        if not back and active then back = tree.first_block(active.layers[1].layout) end
        if back then rex.session.focus_block{ block_id = back } end
        return
      end

      if focused and not focused_is_runner then last_tiled_block = focused end
      for _, r in ipairs(runners) do
        if r ~= target and not r.minimized then
          rex.session.set_layer_state{ layer_id = r.layer_id, state = "minimized" }
        end
      end
      local layer = bring_here(target, view)
      rex.session.set_layer_state{ layer_id = layer, state = "normal", focus = true }
      rex.session.focus_block{ block_id = target.block_id }
    end,
  }
end

-- Cycle focus among runners only: desktop -> mobile -> server -> desktop.
-- Hidden runners are shown first.
rex.action{
  name  = "runners_focus_next",
  title = "Runners: Focus Next",
  run   = function()
    local runners, view, active = require_runners()
    local focused = active and active.focused_block_id
    local idx = 0
    for i, r in ipairs(runners) do
      if r.block_id == focused and r.window_id == active.window_id and not r.minimized then idx = i end
    end
    if idx == 0 then last_tiled_block = focused end
    local visible = any_visible_here(runners, view)
    if not visible then show_all(runners, view) end
    local nxt = runners[idx % #runners + 1]
    local layer = visible and bring_here(nxt, view) or nxt.layer_id
    rex.session.set_layer_state{ layer_id = layer, state = "normal", focus = true }
    rex.session.focus_block{ block_id = nxt.block_id }
  end,
}

rex.action{
  name  = "runners_stop_all",
  title = "Runners: Stop All",
  run   = function()
    for _, r in ipairs((list_runners())) do rex.session.close_layer{ layer_id = r.layer_id } end
  end,
}
