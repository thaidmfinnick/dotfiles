-- Rex config, migrated from Herdr (~/.config/herdr/config.toml) and kitty (~/.config/kitty/kitty.conf)

-- Prefix key (same as herdr [keys].prefix). Change PREFIX to rebind every prefix shortcut below.
local PREFIX = "ctrl+a"
local function prefix(key) return PREFIX .. ">" .. key end

-- Herdr
-- Press the prefix twice to send it to the program in the pane.
rex.bind(prefix(PREFIX), "pane.send_key", { key = PREFIX })

rex.mode("resize", { exclusive = true })
rex.bind("resize/enter", "client.mode.exit")
rex.bind("resize/escape", "client.mode.exit")
rex.bind(prefix("r"), "client.mode.enter", { name = "resize" })
rex.bind("resize/left", "pane.resize", { direction = "left" })
rex.bind("resize/down", "pane.resize", { direction = "down" })
rex.bind("resize/up", "pane.resize", { direction = "up" })
rex.bind("resize/right", "pane.resize", { direction = "right" })

rex.bind("ctrl+alt+h", "client.tab.previous")
rex.bind("ctrl+alt+l", "client.tab.next")

rex.bind("ctrl+alt+shift+left", "pane.resize", { direction = "left" })
rex.bind("ctrl+alt+shift+right", "pane.resize", { direction = "right" })
rex.bind("ctrl+alt+shift+up", "pane.resize", { direction = "up" })
rex.bind("ctrl+alt+shift+down", "pane.resize", { direction = "down" })

rex.bind(prefix("shift+h"), "client.tab.move", { direction = "backward" })
rex.bind(prefix("shift+l"), "client.tab.move", { direction = "forward" })

-- kitty
rex.bind("cmd+n", "client.window.new")
rex.bind("ctrl+j", "pane.focus_next")
rex.bind("ctrl+k", "pane.focus_previous")
rex.bind("ctrl+l", "client.tab.next")
rex.bind("ctrl+h", "client.tab.previous")
rex.bind("shift+up", "pane.move", { direction = "up" })
rex.bind("shift+left", "pane.move", { direction = "left" })
rex.bind("shift+right", "pane.move", { direction = "right" })
rex.bind("shift+down", "pane.move", { direction = "down" })
rex.bind("ctrl+shift+left", "pane.resize", { direction = "left" })
rex.bind("ctrl+shift+right", "pane.resize", { direction = "right" })
rex.bind("ctrl+shift+up", "pane.resize", { direction = "up" })
rex.bind("ctrl+shift+down", "pane.resize", { direction = "down" })
rex.bind("cmd+g", "com.superlogical.terminal.clear")
rex.bind("ctrl+s", "pane.zoom")

-- herdr-nvim style toggle: prefix, then e, shows/hides an nvim pane beside the focused pane.
-- Hiding detaches the pane, so nvim keeps running (buffers, undo, cursor survive).
-- One nvim per window (tab), labelled "nvim@<window id suffix>".
rex.action{
  name  = "nvim_here",
  title = "Toggle Nvim Beside Pane",
  run   = function(ctx, args)
    local list, lerr = rex.session.list_blocks{}
    if lerr ~= nil then error(lerr, 0) end

    local win
    for _, b in ipairs(list.blocks) do
      if b.block_id == ctx.block_id then win = b.window_id end
    end
    if not win then error("no focused pane", 0) end
    local label = "nvim@" .. win:sub(-8)

    local mine
    for _, b in ipairs(list.blocks) do
      if b.label == label then mine = b end
    end

    if mine and mine.placement == "placed" then
      local _, err = rex.session.detach_block{ block_id = mine.block_id }
      if err ~= nil then error(err, 0) end
      return
    end

    if mine then
      local _, err = rex.session.move_block{
        block_id = mine.block_id, anchor_block_id = ctx.block_id,
        direction = "horizontal", side = "before", ratio = 0.5,
      }
      if err ~= nil then error(err, 0) end
      rex.session.focus_block{ block_id = mine.block_id }
      return
    end

    local cwd
    local r = rex.block.call("com.superlogical.terminal", "pwd", { block_id = ctx.block_id })
    if r and r.pwd then
      cwd = r.pwd:gsub("^file://[^/]*", "")
      cwd = cwd:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)
    end
    local _, err = rex.session.new_split{
      anchor_id = ctx.block_id,
      direction = "horizontal",
      side      = "before",
      ratio     = 0.5,
      focus     = true,
      layout    = rex.layout.block{
        flavor  = "com.superlogical.terminal.shell",
        label   = label,
        options = { command = { "nvim", "." }, cwd = cwd },
      },
    }
    if err ~= nil then error(err, 0) end
  end,
}
rex.bind(prefix("e"), "nvim_here")

-- Layout tree helpers (session.view): leaves are { block_id, rect }, splits are { split = { direction, before, after } }.
local function first_block(node)
  if node.block_id then return node.block_id end
  if node.split then return first_block(node.split.before) end
end

local function find_parent(node, id)
  local s = node and node.split
  if not s then return nil end
  if s.before.block_id == id then return s, "before", s.after end
  if s.after.block_id == id then return s, "after", s.before end
  local p, side, sib = find_parent(s.before, id)
  if p then return p, side, sib end
  return find_parent(s.after, id)
end

local function leaves(node, out)
  out = out or {}
  if not node then return out end
  if node.block_id then table.insert(out, node) end
  if node.split then leaves(node.split.before, out); leaves(node.split.after, out) end
  return out
end

-- The tiled layout that holds the block, plus its split parent/side/sibling.
local function locate(id)
  local view, err = rex.session.view{}
  if err ~= nil then error(err, 0) end
  for _, w in ipairs(view.windows) do
    for _, layer in ipairs(w.layers) do
      for _, leaf in ipairs(leaves(layer.layout)) do
        if leaf.block_id == id then
          local split, side, sibling = find_parent(layer.layout, id)
          return layer.layout, leaf, split, side, sibling
        end
      end
    end
  end
end

-- Place the focused pane above/below/left/right of its split sibling.
local function stack_pane(ctx, direction, side)
  local _, _, split, _, sibling = locate(ctx.block_id)
  if not split then error("pane is not in a split", 0) end
  local _, e = rex.session.move_block{
    block_id = ctx.block_id, anchor_block_id = first_block(sibling),
    direction = direction, side = side, ratio = 0.5,
  }
  if e ~= nil then error(e, 0) end
  rex.session.focus_block{ block_id = ctx.block_id }
end

-- Swap the focused pane with its neighbour in a direction (like herdr pane swap).
local function swap_pane(ctx, dir)
  local layout, me = locate(ctx.block_id)
  if not me then error("no focused pane", 0) end
  local eps = 1e-6
  local x, y, w, h = me.rect[1], me.rect[2], me.rect[3], me.rect[4]
  local best, best_overlap
  for _, o in ipairs(leaves(layout)) do
    if o.block_id ~= me.block_id then
      local ox, oy, ow, oh = o.rect[1], o.rect[2], o.rect[3], o.rect[4]
      local touches, overlap
      if dir == "left" then touches = math.abs(ox + ow - x) < eps
      elseif dir == "right" then touches = math.abs(x + w - ox) < eps
      elseif dir == "up" then touches = math.abs(oy + oh - y) < eps
      else touches = math.abs(y + h - oy) < eps end
      if dir == "left" or dir == "right" then
        overlap = math.min(y + h, oy + oh) - math.max(y, oy)
      else
        overlap = math.min(x + w, ox + ow) - math.max(x, ox)
      end
      if touches and overlap > eps and (not best_overlap or overlap > best_overlap) then
        best, best_overlap = o, overlap
      end
    end
  end
  if not best then return end
  local _, e = rex.session.swap_blocks{ block_id = me.block_id, other_block_id = best.block_id }
  if e ~= nil then error(e, 0) end
  rex.session.focus_block{ block_id = me.block_id }
end

for _, d in ipairs({ "left", "down", "up", "right" }) do
  rex.action{
    name  = "pane_swap_" .. d,
    title = "Swap Pane " .. d:gsub("^%l", string.upper),
    run   = function(ctx) swap_pane(ctx, d) end,
  }
end

rex.action{
  name  = "pane_below_other",
  title = "Move Pane Below Other",
  run   = function(ctx) stack_pane(ctx, "vertical", "after") end,
}
rex.action{
  name  = "pane_above_other",
  title = "Move Pane Above Other",
  run   = function(ctx) stack_pane(ctx, "vertical", "before") end,
}
rex.action{
  name  = "pane_left_of_other",
  title = "Move Pane Left of Other",
  run   = function(ctx) stack_pane(ctx, "horizontal", "before") end,
}
rex.action{
  name  = "pane_right_of_other",
  title = "Move Pane Right of Other",
  run   = function(ctx) stack_pane(ctx, "horizontal", "after") end,
}
-- Flip the focused pane and its neighbour between stacked and side by side.
rex.action{
  name  = "pane_toggle_split",
  title = "Toggle Pane Split Direction",
  run   = function(ctx)
    local _, _, split, side, sibling = locate(ctx.block_id)
    if not split then error("pane is not in a split", 0) end
    local dir = split.direction == "vertical" and "horizontal" or "vertical"
    local _, e = rex.session.move_block{
      block_id = ctx.block_id, anchor_block_id = first_block(sibling),
      direction = dir, side = side, ratio = 0.5,
    }
    if e ~= nil then error(e, 0) end
    rex.session.focus_block{ block_id = ctx.block_id }
  end,
}

rex.bind(prefix("space"), "pane_toggle_split")
-- Aligned with herdr (~/.config/herdr/config.toml + herdr defaults), using PREFIX.
-- Swap pane with neighbour: prefix, then alt+arrows (same as herdr)
rex.bind(prefix("alt+left"), "pane_swap_left")
rex.bind(prefix("alt+down"), "pane_swap_down")
rex.bind(prefix("alt+up"), "pane_swap_up")
rex.bind(prefix("alt+right"), "pane_swap_right")
-- Re-dock pane beside its split sibling: prefix, then shift+alt+arrows (rex only)
rex.bind(prefix("shift+alt+down"), "pane_below_other")
rex.bind(prefix("shift+alt+up"), "pane_above_other")
rex.bind(prefix("shift+alt+left"), "pane_left_of_other")
rex.bind(prefix("shift+alt+right"), "pane_right_of_other")

-- Focus pane: prefix, then hjkl; cycle with tab / shift+tab
rex.bind(prefix("h"), "pane.focus.left")
rex.bind(prefix("j"), "pane.focus.down")
rex.bind(prefix("k"), "pane.focus.up")
rex.bind(prefix("l"), "pane.focus.right")
rex.bind(prefix("tab"), "pane.focus_next")
rex.bind(prefix("shift+tab"), "pane.focus_previous")

-- Panes: split right (v) / down (-), close (x), zoom (z), rename (shift+p), copy mode ([)
rex.bind(prefix("v"), "pane.split.right")
rex.bind(prefix("-"), "pane.split.down")
rex.bind(prefix("x"), "pane.close")
rex.bind(prefix("z"), "pane.zoom")
rex.bind(prefix("shift+p"), "pane.rename")
rex.bind(prefix("["), "pane.copy_mode.enter")

-- Tabs: new (c), close (shift+x), rename (shift+t), jump 1..9
rex.bind(prefix("c"), "client.tab.new")
rex.bind(prefix("shift+x"), "client.tab.close")
rex.bind(prefix("shift+t"), "client.tab.rename")
for i = 1, 9 do
  rex.bind(prefix(tostring(i)), "client.tab.goto", { index = i })
end

-- Sessions (= herdr workspaces): ctrl+alt+j / k, sidebar (b)
rex.bind("ctrl+alt+j", "session.next")
rex.bind("ctrl+alt+k", "session.previous")
rex.bind(prefix("b"), "client.sidebar.toggle")
