-- Sharp X11 apps on displays with fractional scaling, the way xwayland-satellite does it for niri:
-- render them at native resolution instead of upscaling them, and have them scale themselves by DPI.
hl.config({ xwayland = { force_zero_scaling = true } })

-- X11 has a single DPI for all monitors. The largest scale is right on that monitor (the laptop's)
-- and makes X11 apps bigger on the others; math.min would do the opposite, like xwayland-satellite.
-- Apps only read it when they start.
local function update_dpi()
	local scale
	for _, monitor in ipairs(hl.get_monitors()) do
		scale = math.max(scale or monitor.scale, monitor.scale)
	end
	if scale then
		hl.exec_cmd(("echo 'Xft.dpi: %d' | xrdb -nocpp -merge"):format(math.floor(96 * scale + 0.5)))
	end
end

for _, event in ipairs({ "hyprland.start", "config.reloaded", "monitor.layout_changed", "monitor.removed" }) do
	hl.on(event, update_dpi)
end
