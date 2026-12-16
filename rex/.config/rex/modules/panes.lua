-- Pane layout actions: swap with a neighbour, re-dock beside the split sibling,
-- and flip a split between stacked and side by side.
local tree = require("modules.tree")

-- Place the focused pane above/below/left/right of its split sibling.
local function stack_pane(ctx, direction, side)
  local _, _, split, _, sibling = tree.locate(ctx.block_id)
  if not split then error("pane is not in a split", 0) end
  local _, e = rex.session.move_block{
    block_id = ctx.block_id, anchor_block_id = tree.first_block(sibling),
    direction = direction, side = side, ratio = 0.5,
  }
  if e ~= nil then error(e, 0) end
  rex.session.focus_block{ block_id = ctx.block_id }
end

-- Swap the focused pane with its neighbour in a direction (like herdr pane swap).
local function swap_pane(ctx, dir)
  local layout, me = tree.locate(ctx.block_id)
  if not me then error("no focused pane", 0) end
  local eps = 1e-6
  local x, y, w, h = me.rect[1], me.rect[2], me.rect[3], me.rect[4]
  local best, best_overlap
  for _, o in ipairs(tree.leaves(layout)) do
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
    local _, _, split, side, sibling = tree.locate(ctx.block_id)
    if not split then error("pane is not in a split", 0) end
    local dir = split.direction == "vertical" and "horizontal" or "vertical"
    local _, e = rex.session.move_block{
      block_id = ctx.block_id, anchor_block_id = tree.first_block(sibling),
      direction = dir, side = side, ratio = 0.5,
    }
    if e ~= nil then error(e, 0) end
    rex.session.focus_block{ block_id = ctx.block_id }
  end,
}
