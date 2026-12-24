-- Niri-like actions that have no Hyprland dispatcher, for the binds in dms/binds-user.lua.
-- Global, so that the DMS keybind editor can keep referring to them by name.
actions = {}

-- Just under the exact fractions, see custom/layout.lua.
local HALF = 0.4999
local HEIGHT_PRESETS = { 1 / 3, 1 / 2, 2 / 3 }
local TOLERANCE = 0.01
local FLOATING_STEP = 50

local previous_widths = {}

-- The column of a tiled window: { index, width, windows }. Nil for floating windows.
local function column_of(window)
	return window and type(window.layout) == "table" and window.layout.column or nil
end

local function is_tabbed(window)
	return window.group ~= nil and window.group.size > 1
end

local function focus(window)
	hl.dispatch(hl.dsp.focus({ window = window }))
end

local function layout(message)
	hl.dispatch(hl.dsp.layout(message))
end

-- One window per column of the window's workspace, from first to last.
local function column_heads(window)
	local heads = {}
	for _, other in ipairs(hl.get_workspace_windows(window.workspace)) do
		local column = column_of(other)
		if column then
			heads[column.index + 1] = column.windows[1]
		end
	end
	return heads
end

-- Stacks tiled windows that each have their own, adjacent column into the first one's column.
local function stack(windows)
	for i = 2, #windows do
		local target, column = column_of(windows[1]), column_of(windows[i])
		if target and column and target.index ~= column.index then
			focus(windows[i])
			layout("consume_or_expel " .. (column.index > target.index and "prev" or "next"))
		end
	end
end

-- Moves the focused column (or floating window) and follows it. Target: { workspace } or { monitor }.
local function move_column(target)
	local window = hl.get_active_window()
	if not window then
		return
	end

	local column = column_of(window)
	if not column or #column.windows == 1 then
		hl.dispatch(hl.dsp.window.move(target))
		return
	end

	for _, member in ipairs(column.windows) do
		hl.dispatch(hl.dsp.window.move({
			window = member,
			workspace = target.workspace,
			monitor = target.monitor,
			follow = false,
		}))
	end
	stack(column.windows)
	focus(window)
	layout("colresize " .. column.width)
end

function actions.move_column_to_workspace(workspace)
	return function()
		move_column({ workspace = workspace })
	end
end

function actions.move_column_to_monitor(monitor)
	return function()
		move_column({ monitor = monitor })
	end
end

-- Left/right between columns. Floating windows use the directional focus.
function actions.focus_column(direction)
	return function()
		if column_of(hl.get_active_window()) then
			layout("focus " .. direction)
		else
			hl.dispatch(hl.dsp.focus({ direction = direction }))
		end
	end
end

function actions.focus_first_column()
	local window = hl.get_active_window()
	if column_of(window) then
		focus(column_heads(window)[1])
	end
end

function actions.focus_last_column()
	local window = hl.get_active_window()
	if column_of(window) then
		local heads = column_heads(window)
		focus(heads[#heads])
	end
end

-- Up/down through a column's tabs or stacked windows, stopping at the ends.
function actions.focus_in_column(direction)
	local step = direction == "d" and 1 or -1

	return function()
		local window = hl.get_active_window()
		local column = column_of(window)
		if window and is_tabbed(window) then
			local index = window.group.current_index + step
			if index >= 1 and index <= window.group.size then
				hl.dispatch(hl.dsp.group.active({ index = index }))
				return
			end
		end

		if not column then
			hl.dispatch(hl.dsp.focus({ direction = direction }))
		elseif column.windows[window.layout.index_in_column + 1 + step] then
			layout("focus " .. direction)
		end
	end
end

function actions.move_column(direction)
	return function()
		if column_of(hl.get_active_window()) then
			layout("swapcol " .. direction)
		else
			local x = direction == "l" and -FLOATING_STEP or FLOATING_STEP
			hl.dispatch(hl.dsp.window.move({ x = x, y = 0, relative = true }))
		end
	end
end

function actions.move_column_to_first()
	local column = column_of(hl.get_active_window())
	for _ = 1, column and column.index or 0 do
		layout("swapcol l")
	end
end

function actions.move_column_to_last()
	local window = hl.get_active_window()
	local column = column_of(window)
	for _ = 1, column and #column_heads(window) - column.index - 1 or 0 do
		layout("swapcol r")
	end
end

-- Reorders the focused window among its column's tabs or stacked windows.
function actions.move_in_column(direction)
	local step = direction == "d" and 1 or -1

	return function()
		local window = hl.get_active_window()
		local column = column_of(window)
		if not window then
			return
		elseif is_tabbed(window) then
			local index = window.group.current_index + step
			if index >= 1 and index <= window.group.size then
				hl.dispatch(hl.dsp.group.move_window({ forward = step == 1 }))
			end
		elseif not column then
			hl.dispatch(hl.dsp.window.move({ x = 0, y = step * FLOATING_STEP, relative = true }))
		elseif column.windows[window.layout.index_in_column + 1 + step] then
			hl.dispatch(hl.dsp.window.swap({ direction = direction }))
		end
	end
end

-- Takes the window out of its tabs or stack, or puts a lone window into the adjacent column.
function actions.consume_or_expel(direction)
	local side = direction == "l" and "prev" or "next"
	local step = direction == "l" and -1 or 1

	return function()
		local window = hl.get_active_window()
		local column = column_of(window)
		if not column then
			return
		elseif is_tabbed(window) then
			hl.dispatch(hl.dsp.window.move({ out_of_group = direction }))
			return
		end

		local neighbour = #column.windows == 1 and column_heads(window)[column.index + 1 + step]
		if neighbour and neighbour.group then
			neighbour.group:add(window)
		else
			layout("consume_or_expel " .. side)
		end
	end
end

-- Shows the whole column as tabs, or stacks its tabs again.
function actions.toggle_tabs()
	local window = hl.get_active_window()
	if not window then
		return
	end

	if window.group then
		local members = window.group.members
		hl.dispatch(hl.dsp.group.toggle())
		if column_of(window) then
			stack(members)
			focus(window)
		end
		return
	end

	local column = column_of(window)
	hl.dispatch(hl.dsp.group.toggle())
	for i, member in ipairs(column and column.windows or {}) do
		if member.address ~= window.address then
			window.group:add(member, i)
		end
	end
	focus(window)
end

-- Toggles between full width and the previous width.
function actions.maximize_column()
	local window = hl.get_active_window()
	if not window then
		return
	end

	local column = column_of(window)
	if window.fullscreen ~= 0 or not column then
		hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }))
	elseif column.width < 1 - TOLERANCE then
		previous_widths[window.address] = column.width
		layout("colresize 1.0")
	else
		layout("colresize " .. (previous_widths[window.address] or HALF))
	end
end

-- Widens the column into the space that the other fully visible columns leave free.
function actions.expand_column()
	local window = hl.get_active_window()
	local column = column_of(window)
	if not column then
		return
	end

	local monitor = window.monitor
	local left, right = monitor.x, monitor.x + monitor.width / monitor.scale
	local free = 1
	for i, head in pairs(column_heads(window)) do
		if i ~= column.index + 1 and head.at.x >= left and head.at.x + head.size.x <= right then
			free = free - column_of(head).width
		end
	end
	if free > column.width then
		layout("colresize " .. free)
	end
end

-- Gives the focused column and the one to its right the given widths.
function actions.split(left, right)
	return function()
		local window = hl.get_active_window()
		local column = column_of(window)
		if not column then
			return
		end

		layout("colresize " .. left)
		if column_heads(window)[column.index + 2] then
			layout("focus r")
			layout("colresize " .. right)
			focus(window)
		end
	end
end

-- Resizes the window to a fraction of its column. No effect on a window alone in its column.
local function set_height(window, get_fraction)
	local column = column_of(window)
	if not column or #column.windows == 1 then
		return
	end

	local total = 0
	for _, member in ipairs(column.windows) do
		total = total + member.size.y
	end
	local delta = get_fraction(window.size.y / total, #column.windows) * total - window.size.y
	hl.dispatch(hl.dsp.window.resize({ x = 0, y = math.floor(delta + 0.5), relative = true }))
end

function actions.cycle_height()
	set_height(hl.get_active_window(), function(current)
		for _, preset in ipairs(HEIGHT_PRESETS) do
			if preset > current + TOLERANCE then
				return preset
			end
		end
		return HEIGHT_PRESETS[1]
	end)
end

function actions.reset_height()
	set_height(hl.get_active_window(), function(_, count)
		return 1 / count
	end)
end

function actions.adjust_height(change)
	return function()
		set_height(hl.get_active_window(), function(current)
			return math.min(math.max(current + change, 0.1), 0.9)
		end)
	end
end

-- Focuses the last used floating window from a tiled one, and vice versa.
function actions.focus_floating_or_tiled()
	local window = hl.get_active_window()
	if not window then
		return
	end

	local target
	for _, other in ipairs(hl.get_workspace_windows(window.workspace)) do
		if
			other.floating ~= window.floating
			and not other.hidden
			and (not target or other.focus_history_id < target.focus_history_id)
		then
			target = other
		end
	end
	if target then
		focus(target)
	end
end

-- Swaps the workspace's number with the previous (-1) or next (1) one on the same monitor.
function actions.move_workspace(step)
	return function()
		local current = hl.get_active_workspace()
		if not current then
			return
		end

		local neighbour
		for _, other in ipairs(hl.get_workspaces()) do
			local distance = not other.special and (other.id - current.id) * step or 0
			if
				distance > 0
				and other.monitor == current.monitor
				and (not neighbour or distance < (neighbour.id - current.id) * step)
			then
				neighbour = other
			end
		end
		if not neighbour then
			return
		end

		local current_id, neighbour_id, temporary_id = current.id, neighbour.id, 99999
		hl.dispatch(hl.dsp.workspace.change_id({ workspace = tostring(current_id), id = temporary_id }))
		hl.dispatch(hl.dsp.workspace.change_id({ workspace = tostring(neighbour_id), id = current_id }))
		hl.dispatch(hl.dsp.workspace.change_id({ workspace = tostring(temporary_id), id = neighbour_id }))
	end
end

-- Sends the focused window to the scratchpad, or brings it back to the current workspace.
function actions.move_to_or_from_scratchpad()
	local window = hl.get_active_window()
	if not window then
		return
	end

	if window.workspace.special then
		hl.dispatch(hl.dsp.window.move({ workspace = "+0" }))
	else
		hl.dispatch(hl.dsp.window.move({ workspace = "special", follow = false }))
	end
end

-- Lets apps such as remote desktops and VMs grab Hyprland's keybinds, or stops them from doing so.
function actions.toggle_shortcuts_inhibit()
	local blocked = hl.get_config("binds.disable_keybind_grabbing")
	hl.config({ binds = { disable_keybind_grabbing = not blocked } })
	hl.notification.create({
		text = blocked and "Apps can grab keybinds" or "Apps can't grab keybinds",
		timeout = 2000,
	})
end
