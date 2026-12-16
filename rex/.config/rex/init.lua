-- Rex config, migrated from Herdr (~/.config/herdr/config.toml) and kitty (~/.config/kitty/kitty.conf).
--
--   modules/keys.lua     every key binding
--   modules/panes.lua    pane swap / re-dock / split-direction actions
--   modules/nvim.lua     nvim beside the pane (herdr-nvim style)
--   modules/runners.lua  dev runners in floating terminals (Run: … in the command palette)
--   modules/tree.lua     layout tree helpers shared by the modules above

-- Prefix key (same as herdr [keys].prefix). Change it to rebind every prefix shortcut.
local PREFIX = "ctrl+a"

require("modules.panes")
require("modules.nvim")
require("modules.runners")
require("modules.keys")(PREFIX)
