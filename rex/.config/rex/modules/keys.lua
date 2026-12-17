-- Every key binding, in one place. Kept aligned with herdr (~/.config/herdr/config.toml
-- + herdr defaults) where both have the feature.
return function(PREFIX)
  local function prefix(key) return PREFIX .. ">" .. key end

  -- Prefix -----------------------------------------------------------------
  -- Press the prefix twice to send it to the program in the pane.
  rex.bind(prefix(PREFIX), "pane.send_key", { key = PREFIX })

  -- Resize mode: prefix, then r, then arrows; enter / esc to leave
  rex.mode("resize", { exclusive = true })
  rex.bind(prefix("r"), "client.mode.enter", { name = "resize" })
  rex.bind("resize/enter", "client.mode.exit")
  rex.bind("resize/escape", "client.mode.exit")
  rex.bind("resize/left", "pane.resize", { direction = "left" })
  rex.bind("resize/down", "pane.resize", { direction = "down" })
  rex.bind("resize/up", "pane.resize", { direction = "up" })
  rex.bind("resize/right", "pane.resize", { direction = "right" })

  -- Focus pane: prefix, then hjkl; cycle with tab / shift+tab
  rex.bind(prefix("h"), "pane.focus.left")
  rex.bind(prefix("j"), "pane.focus.down")
  rex.bind(prefix("k"), "pane.focus.up")
  rex.bind(prefix("l"), "pane.focus.right")
  rex.bind(prefix("tab"), "pane.focus_next")
  rex.bind(prefix("shift+tab"), "pane.focus_previous")

  -- Pane layout (modules/panes.lua)
  rex.bind(prefix("space"), "pane_toggle_split")          -- stacked <-> side by side
  rex.bind(prefix("alt+left"), "pane_swap_left")          -- swap with neighbour (as herdr)
  rex.bind(prefix("alt+down"), "pane_swap_down")
  rex.bind(prefix("alt+up"), "pane_swap_up")
  rex.bind(prefix("alt+right"), "pane_swap_right")
  rex.bind(prefix("shift+alt+down"), "pane_below_other")  -- re-dock beside split sibling (rex only)
  rex.bind(prefix("shift+alt+up"), "pane_above_other")
  rex.bind(prefix("shift+alt+left"), "pane_left_of_other")
  rex.bind(prefix("shift+alt+right"), "pane_right_of_other")

  -- Panes: split right (v) / down (-), close (x), zoom (z), rename (shift+p), copy mode ([)
  rex.bind(prefix("v"), "pane.split.right")
  rex.bind(prefix("-"), "pane.split.down")
  rex.bind(prefix("x"), "pane.close")
  rex.bind(prefix("z"), "pane.zoom")
  rex.bind(prefix("shift+p"), "pane.rename")
  rex.bind(prefix("["), "pane.copy_mode.enter")

  -- nvim beside the pane (modules/nvim.lua): ctrl+q, no prefix
  rex.bind("ctrl+q", "nvim_here")

  -- Tabs: new (c), close (shift+x), rename (shift+t), move (shift+h / l), jump 1..9
  rex.bind(prefix("c"), "client.tab.new")
  rex.bind(prefix("shift+x"), "client.tab.close")
  rex.bind(prefix("shift+t"), "client.tab.rename")
  rex.bind(prefix("shift+h"), "client.tab.move", { direction = "backward" })
  rex.bind(prefix("shift+l"), "client.tab.move", { direction = "forward" })
  for i = 1, 9 do
    rex.bind(prefix(tostring(i)), "client.tab.goto", { index = i })
  end

  -- Sidebar (b)
  rex.bind(prefix("b"), "client.sidebar.toggle")

  -- No prefix ----------------------------------------------------------------
  -- Tabs: ctrl+alt+hjkl (h/k previous, j/l next)
  rex.bind("ctrl+alt+h", "client.tab.previous")
  rex.bind("ctrl+alt+k", "client.tab.previous")
  rex.bind("ctrl+alt+j", "client.tab.next")
  rex.bind("ctrl+alt+l", "client.tab.next")

  -- Panes (kitty habits): ctrl+h / l left / right, ctrl+j / k next / previous
  rex.bind("ctrl+h", "pane.focus.left")
  rex.bind("ctrl+l", "pane.focus.right")
  rex.bind("ctrl+j", "pane.focus_next")
  rex.bind("ctrl+k", "pane.focus_previous")
  rex.bind("ctrl+s", "pane.zoom")
  rex.bind("shift+up", "pane.move", { direction = "up" })
  rex.bind("shift+left", "pane.move", { direction = "left" })
  rex.bind("shift+right", "pane.move", { direction = "right" })
  rex.bind("shift+down", "pane.move", { direction = "down" })

  -- Resize: ctrl+shift+arrows or ctrl+alt+shift+arrows
  for _, d in ipairs({ "left", "right", "up", "down" }) do
    rex.bind("ctrl+shift+" .. d, "pane.resize", { direction = d })
    rex.bind("ctrl+alt+shift+" .. d, "pane.resize", { direction = d })
  end

  -- Runners (modules/runners.lua), VS Code style
  rex.bind("cmd+j", "runners_toggle")
  rex.bind("cmd+shift+j", "runners_focus_next")
  rex.bind("ctrl+alt+1", "runners_solo_desktop")         -- only this runner; again to hide
  rex.bind("ctrl+alt+2", "runners_solo_mobile")
  rex.bind("ctrl+alt+3", "runners_solo_server")

  -- Misc
  rex.bind("cmd+n", "client.window.new")
  rex.bind("cmd+g", "com.superlogical.terminal.clear")
end
