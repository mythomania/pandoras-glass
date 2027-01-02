-- A popup that belongs to a window and is displayed beside or above it, possibly outside of its bounds. It's as large as its content. The
-- window has the keyboard focus, so the system sends no keys to the popup, and the caller passes on those that are for it.
local backdrop_renderer = require("backdrop.backdrop_renderer")
local effects = require("backdrop.effects")
local controls = require("ui.control")
local elements = require("ui.elements")
local text_fields = require("ui.text_field")
local input_handlers = require("ui.input")
local effect_interface = require("backdrop.effect_interface")
local persistent_state = require("ui.persistent_state")
local data_exchange = require("window.data_exchange")
local popups = require("window.popup")
local element_tree = require("ui.element_tree")
local windows = require("window.window")

local M = {}

local ceil, max, min = math.ceil, math.max, math.min

-- Larger than any content, for measuring its preferred size. In logical pixels.
local MEASURING_SIZE_PX = 4000
local BUTTON_NAMES = { "left", "middle", "right" }
-- If the compositor hasn't reported the new position of a popup for this long after it was moved, assume that it won't. In milliseconds.
local PLACEMENT_TIMEOUT_MS = 300
--: is(BUTTON_NAMES, List(String))

-- As for open_popup() in window.window, but without a size. The compositor can always move the popup to keep it on the screen, regardless
-- of constraint_adjustments.
-- is_pointer_transparent, can_span_monitors: as in PopupPlacement of window.popup.
--: AttachedPopupPlacement = {
--:   anchor_rect = popups.DeviceRect, anchor = popups.PopupAlignment, gravity = popups.PopupAlignment, offset_x = Optional(Number), offset_y = Optional(Number),
--:   constraint_adjustments = Optional(List(popups.ConstraintAdjustment)), is_pointer_transparent = Optional(Boolean), can_span_monitors = Optional(Boolean),
--: }
-- Called for pointer events before the content receives them. Returns whether it handled the event. The arguments are "enter", "move",
-- "leave", "press" or "release", the position relative to the top left corner of the window in logical pixels, and the event.
--: PointerEventCallback = Function({ String, Number, Number, windows.WindowEvent }, { Boolean })
-- get_backdrop_effects: returns the effects for what is behind the backgrounds of the popup. copy_text(selection, text): as in ui.window.
-- ui_state: that of the content. set_cursor_shape: called when the shape of the pointer changes.
-- only_shown_element_path: the popup has the size of this element of the content and shows only it.
--: AttachedPopupOptions = {
--:   get_backdrop_effects = Function({}, { List(effect_interface.Effect) }), copy_text = Function({ data_exchange.SelectionName, String }, {}), window = windows.Window,
--:   user_preferences = elements.UserPreferences, now_ms = Function({}, { Number }), ui_state = persistent_state.UiState,
--:   create_content = Function({ String }, { elements.Element }), placement = AttachedPopupPlacement, set_cursor_shape = Function({ windows.MouseCursorShape }, {}),
--:   on_pointer_event = Optional(PointerEventCallback), only_shown_element_path = Optional(String),
--: }
--: is_data_type(AttachedPopupOptions)

-- How far one step of a wheel scrolls, in logical pixels. As in ui.window.
local WHEEL_STEP_PX = 108

local AttachedPopup = {}
AttachedPopup.__index = AttachedPopup

-- Returns the adjustments of the placement and those for moving the popup along the edge. Without them, a popup without enough space on
-- either side of its anchor would extend beyond the screen.
local function add_slide_adjustments(adjust)
	--: is(adjust, Optional(List(popups.ConstraintAdjustment)))
	--: returns(List(popups.ConstraintAdjustment))
	local slide_adjustments, has_x, has_y = {}, false, false --: is(slide_adjustments, List(popups.ConstraintAdjustment))
	for i, name in ipairs(adjust or {}) do
		slide_adjustments[i], has_x, has_y = name, has_x or name == "slide_x", has_y or name == "slide_y"
	end
	if not has_x then slide_adjustments[#slide_adjustments + 1] = "slide_x" end
	if not has_y then slide_adjustments[#slide_adjustments + 1] = "slide_y" end
	return slide_adjustments
end

local function create_popup_placement(placement, width, height, trailing_space_px)
	--: is(placement, AttachedPopupPlacement); is(width, Number); is(height, Number); is(trailing_space_px, Number)
	--: returns(popups.PopupPlacement)
	return { reserved_right_device_width = ceil(trailing_space_px), anchor_rect = placement.anchor_rect, device_width = max(1, ceil(width)) + ceil(trailing_space_px), device_height = max(1, ceil(height)), anchor = placement.anchor, gravity = placement.gravity, offset_x = placement.offset_x, offset_y = placement.offset_y, constraint_adjustments = add_slide_adjustments(placement.constraint_adjustments), is_pointer_transparent = placement.is_pointer_transparent, can_span_monitors = placement.can_span_monitors, has_grab = false, is_translucent = true }
end

-- The element tree of the content, laid out in its preferred size, which is not larger than get_available_popup_size() of the window.
local function create_popup_element_tree(options)
	--: is(options, AttachedPopupOptions)
	local window = options.window
	local preferred_size = { width = 1, height = 1 }
	-- fixed_width_px: the width that the popup keeps, in logical pixels, nil if it can change.
	local held_width = { fixed_width_px = nil } --: is(held_width, { fixed_width_px = Optional(Number) })
	-- only_shown_element_box: of options.only_shown_element_path in the content, once it has been laid out. The popup then has its size and shows only it.
	local only_shown_element_layout = { only_shown_element_box = nil } --: is(only_shown_element_layout, { only_shown_element_box = Optional(controls.Box) })
	-- Gives the content its preferred size, regardless of the available space.
	local root_layout = { measure_intrinsic_widths = function(children)
		local child = children.get_child(1)
		return child:measure_intrinsic_widths()
	end, place_children = function(children, available_space)
		local child = children.get_child(1)
		local _, width = child:measure_intrinsic_widths()
		local _, height = child:measure(width, nil)
		local only_shown_element_box = only_shown_element_layout.only_shown_element_box
		child:set_position(only_shown_element_box and -only_shown_element_box.x or 0, only_shown_element_box and -only_shown_element_box.y or 0)
		return available_space.width, available_space.height or height
	end } --: is(root_layout, elements.LayoutManager)
	-- Records the preferred size of the content for the popup. If the popup keeps its width, wider content is clipped, because it would
	-- otherwise extend into the space of what comes after the popup.
	local content_layout = { measure_intrinsic_widths = function(children) return children.get_child(1):measure_intrinsic_widths() end, place_children = function(children, available_space)
		local child = children.get_child(1)
		local narrow, width = child:measure_intrinsic_widths()
		-- The logical pixels of the window are also those of the popup.
		local max_width, max_height = window:get_available_popup_size(options.placement.can_span_monitors or false)
		if max_width then width = max(narrow, min(width, max_width)) end
		local content_width, height = child:measure(width, nil)
		child:set_position(0, 0)
		if only_shown_element_layout.only_shown_element_box then return max(content_width, width), height end
		preferred_size.width, preferred_size.height = min(max(content_width, width), max_width or math.huge), min(height, max_height or math.huge)
		return held_width.fixed_width_px or available_space.width, available_space.height or height
	end } --: is(content_layout, elements.LayoutManager)
	local inner = { discriminator = "group", layout_manager = content_layout, clip_border = { border_width_px = 0, corner_radius_px = 0 }, children = { elements.create_part("near", options.create_content) } } --: is(inner, elements.Element)
	local ui = element_tree.new({ should_focus_first_element = false, user_preferences = options.user_preferences, ui_state = options.ui_state, width = MEASURING_SIZE_PX, height = MEASURING_SIZE_PX, scale = window.scale,
		create_root_element = function() return { discriminator = "group", layout_manager = root_layout, children = { inner } } end })
	ui:update()
	local only_shown_element_path = options.only_shown_element_path
	if only_shown_element_path then
		local only_shown_element_node = ui.tree_state.nodes_by_path[only_shown_element_path]
		local only_shown_element_box = only_shown_element_node and element_tree.compute_node_box(only_shown_element_node)
		if not only_shown_element_box then
			ui:close()
			return nil, preferred_size, held_width
		end
		only_shown_element_layout.only_shown_element_box = only_shown_element_box
		preferred_size.width, preferred_size.height = only_shown_element_box.width, only_shown_element_box.height
	end
	return ui, preferred_size, held_width
end

local function create_popup_input_handler(options, ui)
	--: is(options, AttachedPopupOptions); is(ui, element_tree.UI)
	--: returns(input_handlers.Input)
	local window = options.window
	return input_handlers.new(ui, options.now_ms, { set_text = options.copy_text, read_text = function(selection_name, callback) window:read_clipboard_text(selection_name, callback) end })
end

-- Returns nil and an error message if the popup can't be opened.
-- The popup is never larger than get_available_popup_size() of the window. The content is laid out in this width, and clipped where
-- it's still larger. Content that can be longer has to scroll by itself, like the panel of ui.chooser.
function M.open(options)
	--: is(options, AttachedPopupOptions)
	--: returns(Optional(AttachedPopup), Optional(String))
	local window = options.window
	local ui, preferred_size, held_width = create_popup_element_tree(options)
	if not ui then return nil, "the element to show isn't there" end
	local popup, error_message = window:open_popup(create_popup_placement(options.placement, preferred_size.width * window.scale, preferred_size.height * window.scale, 0))
	if not popup then
		-- Otherwise, what the content has read would keep notifying it, and the whole window would stay in memory.
		ui:close()
		return nil, error_message
	end
	local input = create_popup_input_handler(options, ui)
	ui:resize(max(1, ceil(preferred_size.width)), max(1, ceil(preferred_size.height)), window.scale)
	return setmetatable({ ui = ui, input = input, popup = popup, window = window, options = options, preferred_size = preferred_size, width = preferred_size.width, height = preferred_size.height, placement = options.placement, trailing_space_px = 0, placement_requested_at_ms = options.now_ms(), is_closed = false, is_pointer_inside = false, held_width = held_width }, AttachedPopup)
end

-- Shows other content in a popup that is open, which the compositor keeps as it is: the pointer stays on it, also on a compositor that only
-- says which surface the pointer is on when the pointer moves. The previous object is closed without closing the popup. Only options.placement
-- isn't used: the popup stays where it is until set_placement().
function M.replace_popup_content(previous_popup, options)
	--: is(previous_popup, AttachedPopup); is(options, AttachedPopupOptions)
	--: returns(Optional(AttachedPopup))
	local ui, preferred_size, held_width = create_popup_element_tree(options)
	if not ui then return nil end
	previous_popup.is_closed = true
	previous_popup.input:cancel_gesture()
	previous_popup.ui:close()
	ui:resize(max(1, ceil(previous_popup.width)), max(1, ceil(previous_popup.height)), options.window.scale)
	return setmetatable({ ui = ui, input = create_popup_input_handler(options, ui), popup = previous_popup.popup, window = options.window, options = options, preferred_size = preferred_size, width = previous_popup.width, height = previous_popup.height, placement = previous_popup.placement, trailing_space_px = previous_popup.trailing_space_px, placement_requested_at_ms = previous_popup.placement_requested_at_ms, is_closed = false, is_pointer_inside = previous_popup.is_pointer_inside, held_width = held_width }, AttachedPopup)
end

local function update_cursor(self)
	--: is(self, AttachedPopup)
	--: returns()
	self.options.set_cursor_shape(self.input:get_cursor_shape())
end

-- Returns whether the event was for this popup.
function AttachedPopup:handle_event(event)
	--: is(event, windows.WindowEvent)
	--: returns(Boolean)
	local popup, input, on_pointer_event = self.popup, self.input, self.options.on_pointer_event
	if self.is_closed or event.discriminator == "key" or event.discriminator == "key_up" or event.discriminator == "modifier_or_dead_key" or event.discriminator == "ime" or event.discriminator == "close" or event.discriminator == "focus" or event.discriminator == "decoration" or event.discriminator == "window_origin_moved" or event.discriminator == "press_outside_window" then return false end
	-- The window handles drags and touches, also those over the popup.
	if event.discriminator == "drag" or event.discriminator == "touch_down" or event.discriminator == "touch_move" or event.discriminator == "touch_up" or event.discriminator == "touch_cancel" then return false end
	if event.popup ~= popup then return false end
	local left, top = popup:get_position()
	local function report_pointer_event(event_type, x, y)
		--: is(event_type, String); is(x, Number); is(y, Number)
		--: returns(Boolean)
		return on_pointer_event ~= nil and on_pointer_event(event_type, (left + x) / self.window.scale, (top + y) / self.window.scale, event)
	end
	if event.discriminator == "popup_closed" then self.is_closed = true
	elseif event.discriminator == "resize" then self.ui:resize(popup.device_width / popup.scale, popup.device_height / popup.scale, popup.scale)
	elseif event.discriminator == "pointer_move" then
		local is_new = not self.is_pointer_inside
		self.is_pointer_inside = true
		if is_new then report_pointer_event("enter", event.x, event.y) end
		if not report_pointer_event("move", event.x, event.y) then
			input:move_pointer(event.x / popup.scale, event.y / popup.scale)
			update_cursor(self)
		end
	elseif event.discriminator == "pointer_leave" then
		self.is_pointer_inside = false
		report_pointer_event("leave", 0, 0)
		input:leave_window()
	elseif event.discriminator == "pointer_button" then
		if report_pointer_event(event.is_pressed and "press" or "release", event.x, event.y) then return true end
		local x, y, name = event.x / popup.scale, event.y / popup.scale, BUTTON_NAMES[event.button]
		local modifiers = { device = "mouse", is_shift_pressed = event.is_shift_pressed, is_ctrl_pressed = event.is_ctrl_pressed, is_alt_pressed = event.is_alt_pressed, time_ms = event.time_ms } --: is(modifiers, input_handlers.PointerModifiers)
		if name and event.is_pressed then input:press_button(x, y, name, modifiers) elseif name then input:release_button(x, y, name) end
	elseif event.discriminator == "scroll" then
		input:scroll_wheel(event.x / popup.scale, event.y / popup.scale, event.steps_y and event.steps_y * WHEEL_STEP_PX or event.delta_y / popup.scale, event.steps_x and event.steps_x * WHEEL_STEP_PX or event.delta_x / popup.scale)
	else return true end
	return true
end

-- Returns whether the content handled the key.
function AttachedPopup:handle_key(key_event)
	--: is(key_event, controls.Key)
	--: returns(Boolean)
	return self.input:press_key(key_event)
end

function AttachedPopup:cancel_selection_frame_or_painting()
	--: returns(Boolean)
	return self.input:cancel_selection_frame_or_painting()
end

function AttachedPopup:get_focused_text_field()
	--: returns(Optional(text_fields.Field), Number, Number)
	local field, x, y = self.input:get_focused_text_field()
	return field, x, y
end

-- The path of the element that a press at this position would go to, or nil. The position is relative to the top left corner of the window, as that of get_box().
function AttachedPopup:find_pressable_element_path_at_window_position(x_device_px, y_device_px)
	--: is(x_device_px, Number); is(y_device_px, Number)
	--: returns(Optional(String))
	if self.is_closed then return nil end
	local popup_left_device_px, popup_top_device_px = self.popup:get_position()
	return self.input:find_pressable_element_path_at((x_device_px - popup_left_device_px) / self.popup.scale, (y_device_px - popup_top_device_px) / self.popup.scale)
end

-- The box of an element in device pixels, relative to the top left corner of the window, or nil if it isn't there.
function AttachedPopup:find_element_box_in_window(element_path)
	--: is(element_path, String)
	--: returns(Optional(popups.DeviceRect))
	local element_node = not self.is_closed and self.ui.tree_state.nodes_by_path[element_path]
	local element_box = element_node and element_tree.compute_node_box(element_node)
	if not element_box then return nil end
	local popup_left_device_px, popup_top_device_px = self.popup:get_position()
	local scale = self.popup.scale
	return { x = popup_left_device_px + element_box.x * scale, y = popup_top_device_px + element_box.y * scale, width = element_box.width * scale, height = element_box.height * scale }
end

-- Returns the box of the popup in device pixels, relative to the top left corner of the window, or nil if the compositor hasn't reported it
-- yet.
function AttachedPopup:get_box()
	--: returns(Optional(popups.DeviceRect))
	local popup = self.popup
	if self.is_closed or not popup:can_draw_frame() then return nil end
	local x, y = popup:get_position()
	return { x = x, y = y, width = ceil(self.width * self.window.scale), height = popup.device_height }
end

-- Adds the areas of the window that are behind the backgrounds of the popup, for backdrop.backdrop_renderer.
function AttachedPopup:add_backdrop_areas(backdrop_areas)
	--: is(backdrop_areas, List(backdrop_renderer.BackdropArea))
	--: returns()
	local popup, wanted = self.popup, self.options.get_backdrop_effects()
	if self.is_closed or #wanted == 0 or not popup:can_draw_frame() then return end
	local left, top, scale = 0, 0, self.window.scale
	left, top = popup:get_position()
	for _, background in ipairs(self.ui:list_backgrounds()) do
		backdrop_areas[#backdrop_areas + 1] = { x = left / scale + background.x, y = top / scale + background.y, width = background.width, height = background.height, corner_radius_px = min(background.corner_radius_px, background.width / 2, background.height / 2), effects = wanted }
	end
end

local function create_current_popup_placement(self, placement)
	--: is(self, AttachedPopup); is(placement, AttachedPopupPlacement)
	--: returns(popups.PopupPlacement)
	local trailing_space_px, available_size = self.trailing_space_px, self.window:get_available_popup_size(placement.can_span_monitors or false)
	if available_size then trailing_space_px = max(0, min(trailing_space_px, available_size - self.width)) end
	return create_popup_placement(placement, self.width * self.window.scale, self.height * self.window.scale, trailing_space_px * self.window.scale)
end

function AttachedPopup:set_placement(placement)
	--: is(placement, AttachedPopupPlacement)
	--: returns()
	self.placement, self.placement_requested_at_ms = placement, self.options.now_ms()
	self.popup:move(create_current_popup_placement(self, placement))
end

-- Returns what get_box() will return after set_placement(placement), or nil if only the desktop can tell.
function AttachedPopup:predict_box(placement)
	--: is(placement, AttachedPopupPlacement)
	--: returns(Optional(popups.DeviceRect))
	local x, y = self.popup:predict_position(create_current_popup_placement(self, placement))
	return x and { x = x, y = y, width = ceil(self.width * self.window.scale), height = ceil(self.height * self.window.scale) } or nil
end

-- Returns whether get_box() returns the current box, and not one from before the popup was moved.
function AttachedPopup:is_placement_confirmed()
	--: returns(Boolean)
	if self.is_closed or not self.popup:can_draw_frame() then return false end
	return self.popup:is_placed() or self.options.now_ms() - self.placement_requested_at_ms >= PLACEMENT_TIMEOUT_MS
end

-- While is_held is true, the popup keeps its current width. Wider content is clipped, and beside narrower content the popup is empty.
function AttachedPopup:hold_width(is_held)
	--: is(is_held, Boolean)
	--: returns()
	self.held_width.fixed_width_px = is_held and self.width or nil
end

-- Reserves space after the popup for others that follow it. In logical pixels. This space counts when the compositor moves the popup onto
-- the screen, but it's empty and lets pointer events through. The popup with this space is never wider than the available size, so that
-- others without space there are moved onto the screen separately.
function AttachedPopup:set_trailing_space(trailing_space_px)
	--: is(trailing_space_px, Number)
	--: returns()
	if self.is_closed or self.trailing_space_px == trailing_space_px then return end
	self.trailing_space_px = trailing_space_px
	self:set_placement(self.placement)
end

function AttachedPopup:draw_if_changed()
	--: returns()
	local popup, ui = self.popup, self.ui
	if self.is_closed or not popup:can_draw_frame() then return end
	ui:update()
	local width = self.held_width.fixed_width_px or self.preferred_size.width
	if width ~= self.width or self.preferred_size.height ~= self.height then
		self.width, self.height = width, self.preferred_size.height
		self:set_placement(self.placement)
	end
	local parts = {} --: is(parts, List(popups.RoundedRect))
	if effects.asks_blur(self.options.get_backdrop_effects()) then
		for i, background in ipairs(ui:list_backgrounds()) do parts[i] = { x = background.x, y = background.y, width = background.width, height = background.height, corner_radius_px = background.corner_radius_px } end
	end
	if popup:set_background_blur(parts) then ui.tree_state.is_redraw_needed = true end
	local display_list, changed_areas = ui:create_frame()
	if not display_list then return end
	popup:present_frame(display_list, changed_areas)
	self.input:update_hover()
	-- Another element may be under the pointer now.
	if self.is_pointer_inside then update_cursor(self) end
end

function AttachedPopup:is_drawn()
	--: returns(Boolean)
	return self.is_closed or not (self.ui.tree_state.is_redraw_needed and self.popup:can_draw_frame())
end

function AttachedPopup:get_ms_until_next_event()
	--: returns(Optional(Number))
	return self.ui:run_due_timers(self.options.now_ms())
end

function AttachedPopup:close()
	--: returns()
	self.is_closed = true
	-- The release of a button that is pressed in it won't arrive.
	self.input:cancel_gesture()
	self.ui:close()
	self.popup:close()
end

M.AttachedPopup = AttachedPopup

return M
