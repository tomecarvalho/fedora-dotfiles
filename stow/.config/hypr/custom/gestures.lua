-- Touchpad gestures, like niri's.

-- Taken by workspace switching in the DMS stock binds (dms/binds.lua)
hl.gesture({ fingers = 3, direction = "horizontal", action = "unset" })
hl.gesture({ fingers = 3, direction = "horizontal", action = "scroll_move" })
hl.gesture({ fingers = 3, direction = "vertical", action = "workspace" })

hl.gesture({
	fingers = 4,
	direction = "up",
	action = function()
		hl.exec_cmd("dms ipc call hypr openOverview")
	end,
})
hl.gesture({
	fingers = 4,
	direction = "down",
	action = function()
		hl.exec_cmd("dms ipc call hypr closeOverview")
	end,
})
