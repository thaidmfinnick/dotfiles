-- herdr-nvim style toggle: shows/hides an nvim pane beside the focused pane.
-- Hiding detaches the pane, so nvim keeps running (buffers, undo, cursor survive).
-- One nvim per window (tab), labelled "nvim@<window id suffix>".
local tree = require("modules.tree")

rex.action{
  name  = "nvim_here",
  title = "Toggle Nvim Beside Pane",
  run   = function(ctx)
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

    local cwd = tree.block_cwd(ctx.block_id)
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
