-- Rex config, migrated from Herdr (~/.config/herdr/config.toml) and kitty (~/.config/kitty/kitty.conf)

-- Herdr (prefix ctrl+a)
rex.bind("ctrl+a>ctrl+a", "pane.send_key", { key = "ctrl+a" })

rex.mode("resize", { exclusive = true })
rex.bind("resize/enter", "client.mode.exit")
rex.bind("resize/escape", "client.mode.exit")
rex.bind("ctrl+a>r", "client.mode.enter", { name = "resize" })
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

rex.bind("ctrl+a>shift+h", "client.tab.move", { direction = "backward" })
rex.bind("ctrl+a>shift+l", "client.tab.move", { direction = "forward" })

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
rex.bind("ctrl+shift+up", "pane.resize", { direction = "down" })
rex.bind("ctrl+shift+down", "pane.resize", { direction = "up" })
rex.bind("cmd+g", "com.superlogical.terminal.clear")
rex.bind("ctrl+s", "pane.zoom")

-- herdr-nvim style toggle: ctrl+a e shows/hides an nvim pane beside the focused pane.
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
rex.bind("ctrl+a>e", "nvim_here")
