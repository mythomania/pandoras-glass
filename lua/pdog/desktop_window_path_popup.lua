-- pdog.window_path_popup as a popup of a window on the desktop.
--: local controls = require("ui.control")
--: local elements = require("ui.elements")
--: local window_path_popups = require("pdog.window_path_popup")
--: local nears = require("ui.attached_popup")
--: local presentations = require("pdog.presentation")

local M = {}

-- Longer paths go on in the next line (logical pixels).
local MAX_PATH_WIDTH = 560
-- How long it stays after the pointer left the name and it (ms), so that the pointer can go from one to the other.
local WINDOW_PATH_POPUP_LINGER_MS = 300

local function draw_window_path_popup_background(list, w, h, args)
	list:round_rect(0, 0, w, h, args[3] or 0, args[1], 1, args[2])
end
--: is(draw_window_path_popup_background, elements.DrawFunction)

local function draw_hover_highlight(list, w, h, args, status)
	if status.is_hovered then list:round_rect(0, 0, w, h, args[2] or 0, args[1]) end
end
--: is(draw_hover_highlight, elements.DrawFunction)

local PATH_BUTTON_LAYOUT = { measure_intrinsic_widths = function(children)
	local narrow, whole = children.get_child(2):measure_intrinsic_widths()
	return narrow + 8, whole + 8
end, place_children = function(children, room)
	local label = children.get_child(2)
	local w, h = label:measure(room.width - 8, nil)
	label:set_position(4, 2)
	children.get_child(1):measure(w + 8, h + 4)
	children.get_child(1):set_position(0, 0)
	return w + 8, h + 4
end } --: is(PATH_BUTTON_LAYOUT, elements.LayoutManager)

local WRAPPING_PATH_LAYOUT = { measure_intrinsic_widths = function(children)
	local narrowest, total = 0, 0
	for i = 1, children.count do
		local narrow, whole = children.get_child(i):measure_intrinsic_widths()
		narrowest, total = math.max(narrowest, narrow), total + whole
	end
	return math.min(narrowest, MAX_PATH_WIDTH), math.min(total, MAX_PATH_WIDTH)
end, place_children = function(children, room)
	local max_width = math.min(room.width, MAX_PATH_WIDTH)
	local x, y, line_height, widest = 0, 0, 0, 0
	for i = 1, children.count do
		local child = children.get_child(i)
		local _, whole = child:measure_intrinsic_widths()
		local w, h = child:measure(math.min(whole, max_width), nil)
		if x > 0 and x + w > max_width then x, y, line_height = 0, y + line_height, 0 end
		child:set_position(x, y)
		x, line_height = x + w, math.max(line_height, h)
		widest = math.max(widest, x)
	end
	return widest, y + line_height
end } --: is(WRAPPING_PATH_LAYOUT, elements.LayoutManager)

local PADDED_PATH_LAYOUT = { measure_intrinsic_widths = function(children)
	local narrow, whole = children.get_child(2):measure_intrinsic_widths()
	return narrow + 12, whole + 12
end, place_children = function(children, room)
	local inner = children.get_child(2)
	local w, h = inner:measure(room.width - 12, nil)
	inner:set_position(6, 4)
	children.get_child(1):measure(w + 12, h + 8)
	children.get_child(1):set_position(0, 0)
	return w + 12, h + 8
end } --: is(PADDED_PATH_LAYOUT, elements.LayoutManager)

local PATH_AND_HINT_LAYOUT = { measure_intrinsic_widths = function(children)
	local narrow, whole = children.get_child(1):measure_intrinsic_widths()
	local hint_narrow = children.get_child(2):measure_intrinsic_widths()
	return math.max(narrow, hint_narrow), math.max(whole, hint_narrow)
end, place_children = function(children, room)
	local path, hint = children.get_child(1), children.get_child(2)
	local w, h = path:measure(room.width, nil)
	local hint_narrow = hint:measure_intrinsic_widths()
	local hint_width, hint_height = hint:measure(math.max(w, hint_narrow), nil)
	path:set_position(0, 0)
	hint:set_position(4, h + 2)
	return math.max(w, hint_width + 4), h + 2 + hint_height
end } --: is(PATH_AND_HINT_LAYOUT, elements.LayoutManager)

function M.create_window_path_popup(window_path_popup_dependencies)
	--: is(window_path_popup_dependencies, window_path_popups.WindowPathPopupOptions)
	--: returns(window_path_popups.WindowPathPopup)
	local window_path_popup, window_path_popup_content = nil, nil --: is(window_path_popup, Optional(nears.AttachedPopup)); is(window_path_popup_content, Optional(elements.Element))
	-- window_path_popup_show_due_ms: when it's to open; window_path_popup_close_due_ms: when it's to close; nil: not due.
	local window_path_popup_show_due_ms, window_path_popup_close_due_ms, is_pointer_on_window_name, is_pointer_on_window_path_popup = nil, nil, false, false --: is(window_path_popup_show_due_ms, Optional(Number)); is(window_path_popup_close_due_ms, Optional(Number))

	local function close_open_window_path_popup()
		--: returns()
		window_path_popup_show_due_ms, window_path_popup_close_due_ms, is_pointer_on_window_path_popup = nil, nil, false
		if window_path_popup then window_path_popup:close() end
		window_path_popup, window_path_popup_content = nil, nil
	end

	local function create_window_path_element(folder_links, name)
		--: is(folder_links, List(presentations.ParentFolderLink)); is(name, String)
		--: returns(elements.Element)
		local colors, person = window_path_popup_dependencies.get_popup_colors(), window_path_popup_dependencies.popup_user_preferences
		local function text(label, size, color)
			--: is(label, String); is(size, Number); is(color, Number)
			--: returns(elements.Element)
			return { discriminator = "text", text = label, style = person.get_text_style(size), color = color, text_halo = colors.text_halo, is_single_line = true }
		end
		local function button(key, label, press, drag)
			--: is(key, String); is(label, String); is(press, Function({ controls.PressEvent }, {})); is(drag, Function({}, {}))
			--: returns(elements.Element)
			return { discriminator = "group", key = key, layout_manager = PATH_BUTTON_LAYOUT, control = { role = "button", name = label, cursor_shape = "pointer", press = press, on_drag = function(event)
				--: is(event, controls.DragEvent)
				if event.is_start then drag() end
			end }, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_hover_highlight, draw_arguments = { colors.active_background_color, colors.corner_radius_px } }, text(label, 14, colors.text_color) } }
		end
		local parts = {} --: is(parts, List(elements.Element))
		for i, link in ipairs(folder_links) do
			parts[#parts + 1] = button("folder " .. i, link.linked_folder_name, function(event)
				--: is(event, controls.PressEvent)
				close_open_window_path_popup()
				link.show_linked_folder(event.is_ctrl_pressed and "new_tab" or event.is_shift_pressed and "new_window" or nil)
			end, function() link.drag_linked_folder(window_path_popup_dependencies.window_path_popup_control_id) end)
			-- The root's name is a slash already.
			if link.linked_folder_name:sub(-1) ~= "/" then parts[#parts + 1] = text("/", 14, colors.secondary_text_color) end
		end
		parts[#parts + 1] = button("name", name, function(event)
			--: is(event, controls.PressEvent)
			close_open_window_path_popup()
			window_path_popup_dependencies.press_window_name(event.is_ctrl_pressed and "name:ctrl+click" or "name:click")
		end, function() window_path_popup_dependencies.press_window_name("name:drag") end)
		return { discriminator = "group", layout_manager = PADDED_PATH_LAYOUT, control = { role = "group", name = "Path" }, children = {
			{ discriminator = "drawing", width = 0, height = 0, draw = draw_window_path_popup_background, draw_arguments = { colors.background_color, colors.border_color, colors.corner_radius_px }, background_corner_radius = colors.corner_radius_px },
			{ discriminator = "group", layout_manager = PATH_AND_HINT_LAYOUT, children = { { discriminator = "group", layout_manager = WRAPPING_PATH_LAYOUT, children = parts }, text(window_path_popup_dependencies.get_window_name_hint(), 12, colors.secondary_text_color) } } } }
	end

	local function open_window_path_popup_beside_name()
		--: returns()
		local box, name, folder_links = window_path_popup_dependencies.find_window_name_control_box(), window_path_popup_dependencies.get_window_name_label(), window_path_popup_dependencies.list_window_path_folder_links()
		if not box or not name or not folder_links then return end
		window_path_popup_content = create_window_path_element(folder_links, name)
		window_path_popup = window_path_popup_dependencies.open_popup_beside_window_name(function()
			--: returns(elements.Element)
			return window_path_popup_content or { discriminator = "drawing", width = 1, height = 1, draw = function() end, draw_arguments = {} }
		end, box, function(what, _, _, window_event)
			if what == "enter" or what == "leave" then
				is_pointer_on_window_path_popup = what == "enter"
				window_path_popup_close_due_ms = what == "leave" and window_path_popup_dependencies.get_now_ms() + WINDOW_PATH_POPUP_LINGER_MS or nil
			end
			local current_window_path_popup = window_path_popup
			if not current_window_path_popup or what ~= "press" or window_event.discriminator ~= "pointer_button" or window_event.button ~= 2 then return false end
			-- The middle button on a folder opens it in a new tab.
			for _, node in ipairs(current_window_path_popup.input:list_nodes_at(window_event.x / current_window_path_popup.popup.scale, window_event.y / current_window_path_popup.popup.scale)) do
				local link = folder_links[tonumber(node.path:match("folder (%d+)")) or 0]
				if link then
					close_open_window_path_popup()
					link.show_linked_folder("new_tab")
					return true
				end
			end
			return false
		end)
	end

	return { notify_control_hover_changed = function(control_key, is_entered)
		if control_key ~= "name" then
			-- What the other controls say would lie where the path is.
			if is_entered then close_open_window_path_popup() end
			return false
		end
		is_pointer_on_window_name = is_entered
		if not is_entered then
			window_path_popup_show_due_ms, window_path_popup_close_due_ms = nil, window_path_popup_dependencies.get_now_ms() + WINDOW_PATH_POPUP_LINGER_MS
			return window_path_popup ~= nil
		end
		window_path_popup_close_due_ms = nil
		if window_path_popup then return true end
		if not window_path_popup_dependencies.list_window_path_folder_links() then return false end
		window_path_popup_show_due_ms = window_path_popup_dependencies.get_now_ms() + window_path_popup_dependencies.window_path_popup_delay_ms
		return true
	end, close_window_path_popup = close_open_window_path_popup, draw_window_path_popup_if_changed = function()
		local now = window_path_popup_dependencies.get_now_ms()
		if window_path_popup_dependencies.is_window_path_popup_blocked() or window_path_popup and window_path_popup.is_closed then return close_open_window_path_popup() end
		if window_path_popup_show_due_ms and now >= window_path_popup_show_due_ms and not window_path_popup then
			window_path_popup_show_due_ms = nil
			open_window_path_popup_beside_name()
		end
		if window_path_popup_close_due_ms and now >= window_path_popup_close_due_ms and not is_pointer_on_window_name and not is_pointer_on_window_path_popup then return close_open_window_path_popup() end
		if window_path_popup then window_path_popup:draw_if_changed() end
	end, find_open_window_path_popup = function() return window_path_popup end, handle_window_path_popup_event = function(event)
		local current_window_path_popup = window_path_popup
		return current_window_path_popup ~= nil and current_window_path_popup:handle_event(event)
	end, add_window_path_popup_backdrop_areas = function(backdrop_areas)
		if window_path_popup then window_path_popup:add_backdrop_areas(backdrop_areas) end
	end, is_window_path_popup_drawn = function()
		local current_window_path_popup = window_path_popup
		return not current_window_path_popup or current_window_path_popup:is_drawn()
	end, get_ms_until_window_path_popup_event = function()
		local now, current_window_path_popup = window_path_popup_dependencies.get_now_ms(), window_path_popup
		local least = current_window_path_popup and current_window_path_popup:get_ms_until_next_event() or math.huge
		if window_path_popup_show_due_ms then least = math.min(least, math.max(0, window_path_popup_show_due_ms - now)) end
		if window_path_popup_close_due_ms and not is_pointer_on_window_name and not is_pointer_on_window_path_popup then least = math.min(least, math.max(0, window_path_popup_close_due_ms - now)) end
		return least
	end }
end

return M
