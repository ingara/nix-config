-- Left-hand aliases for the horizontal focus and move pair. settings.luau
-- gives each action one chord (Option+H/L, Option+Shift+H/L), so the second
-- chords live here.
local wm = omniwm
wm.keymap.set("Option+A", wm.cmd.focus("left"))
wm.keymap.set("Option+D", wm.cmd.focus("right"))
wm.keymap.set("Option+Shift+A", wm.cmd.move("left"))
wm.keymap.set("Option+Shift+D", wm.cmd.move("right"))
