-- cornice's Hyprland fragment (Lua config), added by the Home Manager module.

local mainMod = "SUPER"
local cornice = "cornice"

hl.on("hyprland.start", function()
	hl.exec_cmd(cornice .. " start")
end)

-- The overlay (popovers, tray menus, sidebar) does its own ~90 ms fade; the
-- compositor's layer fade on top of it was what made opening feel slow.
hl.layer_rule({ match = { namespace = "cornice-overlay" }, no_anim = true })

-- The notepad is a quick scratch window: floating and centred over whatever
-- is open, at the size it asks for, rather than taking a tile.
hl.window_rule({ match = { class = "^(cornice-notepad)$" }, float = true, center = true })

hl.bind(mainMod .. " + ALT + B", hl.dsp.exec_cmd(cornice .. " restart"))
hl.bind(mainMod .. " + ALT + P", hl.dsp.exec_cmd(cornice .. " toggle"))
hl.bind(mainMod .. " + ALT + SHIFT + P", hl.dsp.exec_cmd(cornice .. " restart"))
hl.bind(mainMod .. " + ALT + C", hl.dsp.exec_cmd(cornice .. " calendar"))
hl.bind(mainMod .. " + ALT + M", hl.dsp.exec_cmd(cornice .. " mixer"))
hl.bind(mainMod .. " + ALT + V", hl.dsp.exec_cmd(cornice .. " clipboard"))
hl.bind(mainMod .. " + ALT + S", hl.dsp.exec_cmd(cornice .. " sidebar"))
hl.bind(mainMod .. " + ALT + O", hl.dsp.exec_cmd(cornice .. " power"))
hl.bind(mainMod .. " + ALT + N", hl.dsp.exec_cmd(cornice .. " network"))
