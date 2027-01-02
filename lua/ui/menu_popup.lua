-- The menu of a whole window as a separate popup, because a window can be smaller than its menu and would cut it off.
local controls = require("ui.control")
local elements = require("ui.elements")
local input_handlers = require("ui.input")
local persistent_state = require("ui.persistent_state")
local style_sheets = require("ui.style_sheets")
local popups = require("window.popup")
local window_renderer = require("ui.window_renderer")
local page_description = require("ui.page_description")
local element_tree = require("ui.element_tree")
local windows = require("window.window")

local ceil = math.ceil

local M = {}

-- Larger than any menu, for measuring its size. In logical pixels.
local MEASURING_SIZE_PX = 4000

--: local Popup = popups.Popup
-- anchor_rect: where the menu opens in the window, in device pixels.
--: MenuPopupOptions = {
--:   window = windows.Window, user_preferences = elements.UserPreferences, now_ms = Function({}, { Number }), style_sheet = style_sheets.StyleSheet, accessible_name = String,
--:   list_items = Function({}, { List(page_description.MenuItem) }), anchor_rect = popups.DeviceRect,
--: }
--: is_data_type(MenuPopupOptions)

local MenuPopup = {}
MenuPopup.__index = MenuPopup

-- Returns the node of the menu.
local function find_menu_node(node)
	--: is(node, element_tree.Node)
	--: returns(Optional(element_tree.Node))
	local control = node.element.control
	if control and control.role == "menu" then return node end
	for _, child in ipairs(node.children) do
		local menu_node = find_menu_node(child)
		if menu_node then return menu_node end
	end
	return nil
end

-- Returns the same style sheet without a background behind the menu.
local function create_backgroundless_style_sheet(sheet)
	--: is(sheet, style_sheets.StyleSheet)
	--: returns(style_sheets.StyleSheet)
	local new_style_sheet = {}
	--: is(new_style_sheet, style_sheets.StyleSheet)
	for name, rule in pairs(sheet) do new_style_sheet[name] = rule end
	new_style_sheet.page = style_sheets.merge_rules(sheet.page, { background_color = style_sheets.NONE, padding_inline_rem = 0, padding_block_rem = 0 })
	new_style_sheet.top, new_style_sheet.group = {}, {}
	return style_sheets.create_style_sheet(new_style_sheet)
end
local backgroundless_style_sheets = weak_map()
--: is(backgroundless_style_sheets, Map(style_sheets.StyleSheet, style_sheets.StyleSheet))

-- Returns nil and an error message if the menu can't be opened.
function M.open(options)
	--: is(options, MenuPopupOptions)
	--: returns(Optional(MenuPopup), Optional(String))
	local ui_state, window = persistent_state.new(nil), options.window
	local style_sheet = backgroundless_style_sheets[options.style_sheet] or create_backgroundless_style_sheet(options.style_sheet)
	backgroundless_style_sheets[options.style_sheet] = style_sheet
	local page = { title = options.accessible_name, style_sheet = style_sheet, header_elements = {}, main_element = { discriminator = "group", key = "all", accessible_name = options.accessible_name, list_menu_items = options.list_items, children = {
		{ discriminator = "text", key = "room", text = " " } } } }
	--: is(page, page_description.Page)
	local ui = element_tree.new({ should_focus_first_element = true, user_preferences = options.user_preferences, ui_state = ui_state,
		create_root_element = window_renderer.new({ user_preferences = options.user_preferences, ui_state = ui_state, get_page = function() return page end }), width = MEASURING_SIZE_PX, height = MEASURING_SIZE_PX, scale = window.scale })
	ui:update()
	local input = input_handlers.new(ui, options.now_ms, { set_text = function() end, read_text = function(_, fn) fn(nil) end })
	-- Open the menu with its key, because the popup determines the position, and not a pointer.
	input:press_key({ key_name = "menu", text = nil, is_shift_pressed = false, is_ctrl_pressed = false, is_alt_pressed = false, is_super_pressed = false, is_repeat = false, time_ms = options.now_ms() })
	ui:update()
	local menu = find_menu_node(ui.root)
	if not menu then
		ui:close()
		return nil, "there is nothing in the menu"
	end
	local _, _, width, height = element_tree.compute_visible_box(menu)
	local popup, error_message = window:open_popup({ anchor_rect = options.anchor_rect, device_width = ceil(width * window.scale), device_height = ceil(height * window.scale), anchor = "top_left",
		gravity = "bottom_right", constraint_adjustments = { "flip_x", "flip_y", "slide_x", "slide_y" }, has_grab = true, is_translucent = true })
	if not popup then
		ui:close()
		return nil, error_message
	end
	ui:resize(ceil(width), ceil(height), window.scale)
	return setmetatable({ ui = ui, input = input, popup = popup, window = window, ui_state = ui_state, now_ms = options.now_ms, is_closed = false }, MenuPopup)
end

-- Returns whether the menu handled the event. It must receive every event of the window before anything else.
function MenuPopup:handle_event(event)
	--: is(event, windows.WindowEvent)
	--: returns(Boolean)
	local popup, input = self.popup, self.input
	if self.is_closed then return false end
	if event.discriminator == "popup_closed" and event.popup == popup then
		self.is_closed = true
	elseif event.discriminator == "key" then
		local key = { key_name = event.key_name, text = event.text, is_shift_pressed = event.is_shift_pressed, is_ctrl_pressed = event.is_ctrl_pressed, is_alt_pressed = event.is_alt_pressed, is_super_pressed = event.is_super_pressed, is_repeat = event.is_repeat or false, time_ms = event.time_ms }
		--: is(key, controls.Key)
		input:press_key(key)
	elseif event.discriminator == "resize" and event.popup == popup then
		self.ui:resize(popup.device_width / popup.scale, popup.device_height / popup.scale, popup.scale)
	elseif event.discriminator == "pointer_move" and event.popup == popup then
		input:move_pointer(event.x / popup.scale, event.y / popup.scale)
	elseif event.discriminator == "pointer_leave" and event.popup == popup then
		input:leave_window()
	elseif event.discriminator == "pointer_button" then
		if event.popup ~= popup then
			-- A press outside only closes the menu.
			self.is_closed = self.is_closed or event.is_pressed
		elseif event.button == 1 and event.is_pressed then
			local modifiers = { device = "mouse", is_shift_pressed = event.is_shift_pressed, is_ctrl_pressed = event.is_ctrl_pressed, is_alt_pressed = event.is_alt_pressed, time_ms = event.time_ms }
			--: is(modifiers, input_handlers.PointerModifiers)
			input:press_button(event.x / popup.scale, event.y / popup.scale, "left", modifiers)
		elseif event.button == 1 then
			input:release_button(event.x / popup.scale, event.y / popup.scale)
		end
	else
		return (event.discriminator == "scale" or event.discriminator == "frame") and event.popup == popup
	end
	self.ui:update()
	if not find_menu_node(self.ui.root) then self.is_closed = true end
	return true
end

function MenuPopup:draw_if_changed()
	--: returns()
	local popup, ui = self.popup, self.ui
	if self.is_closed or not popup:can_draw_frame() then return end
	ui:update()
	if not ui.tree_state.is_redraw_needed then return end
	local display_list, changed_areas = ui:create_frame()
	if display_list then popup:present_frame(display_list, changed_areas) end
	self.input:update_hover()
end

function MenuPopup:is_drawn()
	--: returns(Boolean)
	return self.is_closed or not (self.ui.tree_state.is_redraw_needed and self.popup:can_draw_frame())
end

-- Returns nil if nothing is scheduled.
function MenuPopup:get_ms_until_next_event()
	--: returns(Optional(Number))
	return self.ui_state:get_timer_queue():run_due_timers(self.now_ms())
end

function MenuPopup:close()
	--: returns()
	self.ui:close()
	self.popup:close()
end

M.MenuPopup = MenuPopup

return M
