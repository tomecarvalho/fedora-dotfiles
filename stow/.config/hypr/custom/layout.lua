-- The scrolling layout itself is selected by DMS (dms/layout.lua).
hl.config({
	general = {
		-- The scrolling layout adds gaps_in (1, set by DMS) to the left and right screen edges only,
		-- so top and bottom need 1 more to look even.
		gaps_out = { top = 2, right = 1, bottom = 2, left = 1 },
	},
	scrolling = {
		-- Just under 1/3, 1/2 and 2/3: when columns add up to exactly 100%, Hyprland 0.57.2 keeps a
		-- stale scroll offset after expelling a window, which leaves empty space on the left.
		column_width = 0.4999,
		explicit_column_widths = "0.3333, 0.4999, 0.6666",
		-- Stop at the first/last column
		wrap_focus = false,
		wrap_swapcol = false,
	},
	group = {
		groupbar = {
			-- niri-like tab indicator: a thin line per tab, without titles. Hyprland can only place it on top.
			-- The colors come from DMS (dms/colors.lua).
			gradients = false,
			render_titles = false,
			indicator_height = 4,
			indicator_gap = 0,
			gaps_in = 4,
			gaps_out = 2,
			-- In physical pixels, and the ends turn pointy above indicator_height * monitor scale / 2.
			rounding = 2,
			round_only_edges = false,
		},
	},
	binds = {
		-- Cooldown of the mouse wheel binds, in ms
		scroll_event_delay = 150,
	},
})

-- Switch tabs instantly: the crossfade makes both windows see-through, showing the wallpaper.
-- fadeSwitch otherwise only fades between active_opacity and inactive_opacity, which are equal.
hl.animation({ leaf = "fadeSwitch", enabled = false })

-- Stack workspaces vertically, like niri. The speed and curve are those of dms/animations.lua,
-- which sets each leaf, so they don't inherit the style from "workspaces".
for _, leaf in ipairs({ "workspaces", "workspacesIn", "workspacesOut" }) do
	hl.animation({ leaf = leaf, enabled = true, speed = 4.3, bezier = "dms_workspace", style = "slidevert" })
end
