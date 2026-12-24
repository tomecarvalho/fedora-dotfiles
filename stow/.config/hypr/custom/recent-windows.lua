-- Recent window switching, like niri's recent-windows. It has no preview: each press focuses
-- the next window, and the order only updates once the modifiers are released.

local MODIFIER_KEYS = { "Alt_L", "Alt_R", "Super_L", "Super_R" }
local POLL_MS = 50

-- Windows of the ongoing switch, by most recent use at its start
local switch

-- When each window was last used, by address. Hyprland's own focus history isn't enough, as it also
-- counts the windows that a switch only passes through.
local last_used = {}
local use_count = 0

local function mark_used(window)
	use_count = use_count + 1
	last_used[window.address] = use_count
end

local function is_more_recent(a, b)
	local a_used, b_used = last_used[a.address] or 0, last_used[b.address] or 0
	if a_used ~= b_used then
		return a_used > b_used
	end
	return a.focus_history_id < b.focus_history_id
end

-- Start from Hyprland's history when the config is reloaded
local open_windows = hl.get_windows()
table.sort(open_windows, is_more_recent)
for i = #open_windows, 1, -1 do
	mark_used(open_windows[i])
end

hl.on("window.active", function(window)
	if window and not switch then
		mark_used(window)
	end
end)
hl.on("window.destroy", function(window)
	if window then
		last_used[window.address] = nil
	end
end)

local function is_modifier_down()
	for _, key in ipairs(MODIFIER_KEYS) do
		if hl.is_key_down(key) then
			return true
		end
	end
	return false
end

-- Created on the first switch: `Hyprland --verify-config` crashes on timers created while loading.
local release_timer

local function end_switch_on_release()
	if not is_modifier_down() then
		switch = nil
		release_timer:set_enabled(false)

		local active = hl.get_active_window()
		if active then
			mark_used(active)
		end
	end
end

local function watch_release()
	if release_timer then
		release_timer:set_enabled(true)
	else
		release_timer = hl.timer(end_switch_on_release, { timeout = POLL_MS, type = "repeat" })
	end
end

local function is_candidate(window, active, scope, same_app)
	if not window.mapped or not window.workspace or window.workspace.special then
		return false
	elseif same_app and window.class ~= active.class then
		return false
	elseif scope == "workspace" then
		return window.workspace == active.workspace
	elseif scope == "output" then
		return window.monitor == active.monitor
	end
	return true
end

local function switch_window(step, scope, same_app)
	return function()
		local active = hl.get_active_window()
		if not active then
			return
		end

		local key = scope .. tostring(same_app)
		if not switch or switch.key ~= key then
			local windows = {}
			for _, window in ipairs(hl.get_windows()) do
				if is_candidate(window, active, scope, same_app) then
					table.insert(windows, window)
				end
			end
			table.sort(windows, is_more_recent)
			switch = { key = key, windows = windows, index = 1 }
			watch_release()
		end

		if #switch.windows > 1 then
			switch.index = (switch.index - 1 + step) % #switch.windows + 1
			hl.dispatch(hl.dsp.focus({ window = switch.windows[switch.index] }))
		end
	end
end

-- Super in place of Alt narrows the scope from the monitor to the workspace.
-- Ctrl in addition to Alt expands the scope to all.
local SCOPES = {
	{ mods = "ALT", scope = "output", label = "monitor" },
	{ mods = "ALT + CTRL", scope = "all", label = "all" },
	{ mods = "SUPER", scope = "workspace", label = "workspace" },
}

-- Grave and Escape are redundant, for convenience on 60% keyboards.
local KEYS = {
	{ key = "Tab", same_app = false },
	{ key = "grave", same_app = true },
	{ key = "Escape", same_app = true },
}

for _, scope in ipairs(SCOPES) do
	for _, key in ipairs(KEYS) do
		local label = (key.same_app and "window of the same app" or "window") .. " (" .. scope.label .. ")"
		local forward = scope.mods .. " + " .. key.key
		local backward = scope.mods .. " + SHIFT + " .. key.key

		hl.unbind(forward)
		hl.bind(forward, switch_window(1, scope.scope, key.same_app), {
			description = "Next recent " .. label,
			repeating = true,
		})
		hl.unbind(backward)
		hl.bind(backward, switch_window(-1, scope.scope, key.same_app), {
			description = "Previous recent " .. label,
			repeating = true,
		})
	end
end
