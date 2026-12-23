-- The scrolling layout itself is selected by DMS (dms/layout.lua).
hl.config({
	scrolling = {
		-- Just under 1/3, 1/2 and 2/3: when columns add up to exactly 100%, Hyprland 0.57.2 keeps a
		-- stale scroll offset after expelling a window, which leaves empty space on the left.
		column_width = 0.4999,
		explicit_column_widths = "0.3333, 0.4999, 0.6666",
		-- Stop at the first/last column
		wrap_focus = false,
		wrap_swapcol = false,
	},
	binds = {
		-- Cooldown of the mouse wheel binds, in ms
		scroll_event_delay = 150,
	},
})
