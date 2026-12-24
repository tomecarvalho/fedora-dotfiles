-- Hyprland configuration (Lua) — https://wiki.hypr.land/configuring/

-- DMS_STARTUP_BEGIN
hl.on("hyprland.start", function()
	hl.exec_cmd("dbus-update-activation-environment --systemd --all")
	if not os.getenv("HYPRLAND_NO_SD_TARGET") then
		hl.exec_cmd("systemctl --user start hyprland-session.target")
	end
end)
-- DMS_STARTUP_END

-- Passed on to systemd, and so to DMS and the apps it launches, by the startup hook above.
hl.env("EDITOR", "nvim")
hl.env("TERMINAL", "kitty")
-- GCR SSH agent (gcr-ssh-agent.socket). It only sets this in systemd's environment, which
-- niri-session imports but start-hyprland doesn't, so apps launched by binds would lack it.
hl.env("SSH_AUTH_SOCK", os.getenv("XDG_RUNTIME_DIR") .. "/gcr/ssh")

hl.config({
	input = {
		-- empty inherits XKB_DEFAULT_LAYOUT (libxkbcommon), falls back to "us"
		kb_layout = "",
		numlock_by_default = true,
		-- Scroll windows under the cursor without focusing them, click to focus
		follow_mouse = 2,
		-- dms/input.lua is required later and wins per key
		touchpad = {
			tap_to_click = true,
			natural_scroll = true,
		},
	},
	general = {
		gaps_in = 5,
		gaps_out = 5,
		border_size = 2,
		layout = "dwindle",
	},
	decoration = {
		rounding = 12,
		active_opacity = 1.0,
		inactive_opacity = 1.0,
		shadow = {
			enabled = true,
			range = 30,
			render_power = 4,
			offset = "0 5",
			color = "rgba(00000070)",
		},
		-- On by default. It also blurs the transparent shadow margins of X11 menus (e.g. Claude Desktop's).
		blur = {
			enabled = false,
		},
	},
	misc = {
		disable_hyprland_logo = true,
		disable_splash_rendering = true,
		-- E.g. links and notifications opening in an app that's already running
		focus_on_activate = true,
	},
	dwindle = {
		preserve_split = true,
	},
	master = {
		mfact = 0.5,
	},
})

hl.window_rule({ match = { class = "^(org\\.wezfurlong\\.wezterm)$" }, tile = true })
hl.window_rule({ match = { class = "^(org\\.gnome\\.)" }, rounding = 12 })
hl.window_rule({ match = { class = "^(gnome-control-center)$" }, tile = true })
hl.window_rule({ match = { class = "^(pavucontrol)$" }, tile = true })
hl.window_rule({ match = { class = "^(nm-connection-editor)$" }, tile = true })
hl.window_rule({ match = { class = "^(org\\.gnome\\.Calculator)$" }, float = true })
hl.window_rule({ match = { class = "^(gnome-calculator)$" }, float = true })
hl.window_rule({ match = { class = "^(galculator)$" }, float = true })
hl.window_rule({ match = { class = "^(blueman-manager)$" }, float = true })
hl.window_rule({ match = { class = "^(xdg-desktop-portal)$" }, float = true })
hl.window_rule({
	match = { class = "^(steam)$", title = "^(notificationtoasts)" },
	no_initial_focus = true,
	pin = true,
})
hl.window_rule({
	match = { class = "^(.*firefox)$", title = "^(Picture-in-Picture)$" },
	float = true,
	pin = true,
})
hl.window_rule({ match = { class = "^(zoom)$" }, float = true })
hl.layer_rule({ match = { namespace = "^(quickshell)$" }, no_anim = true })
hl.layer_rule({ match = { namespace = "^dms:.*" }, no_anim = true })
hl.layer_rule({ match = { namespace = "^dms:notification-popup$" }, no_screen_share = true })

require("dms.colors")
-- Device-specific and not versioned, so it's missing until DMS generates it.
if package.searchpath("dms.outputs", package.path) then
	require("dms.outputs")
end
require("dms.layout")
require("dms.animations")
require("dms.cursor")
require("dms.input")
require("dms.binds")
require("custom.actions") -- Used by dms.binds-user
require("dms.binds-user")
require("dms.windowrules")

-- Custom files - don't forget to stow them.
require("custom.layout")
require("custom.gestures")
require("custom.windowrules")
require("custom.recent-windows")
require("custom.xwayland")

-- Machine- or layer-specific config (e.g. stowed by another dotfiles repo).
if package.searchpath("local", package.path) then
	require("local")
end
