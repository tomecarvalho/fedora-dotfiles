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
			-- Filled tabs instead of a title over the wallpaper with a thin line under it.
			-- The fill colors come from DMS (dms/colors.lua).
			gradients = true,
			indicator_height = 0,
			height = 18,
			gaps_in = 4,
			gaps_out = 4,
			gradient_rounding = 6,
			gradient_round_only_edges = false,
			font_size = 12,
			font_weight_active = "semibold",
			text_padding = 10,
			text_color = "rgb(1f1f28)",
			text_color_inactive = "rgb(ffffff)",
		},
	},
	binds = {
		-- Cooldown of the mouse wheel binds, in ms
		scroll_event_delay = 150,
	},
})
