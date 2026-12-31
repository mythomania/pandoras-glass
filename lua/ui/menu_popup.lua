-- The menu of a whole window, in a separate popup, because a window can be smaller than its menu and would cut it off.
--
--   popped.open(options) -> popped, or nil and an error
--   popped:event(e) -> whether the menu handled it. Must get each event of the window before anything else
--   popped:show(): draws if something changed; popped:is_drawn(); popped:next_ms() -> the time until it has something to do in ms, or nil
--   popped.gone: whether an item was chosen or the menu was closed; popped:close()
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

-- Larger than any menu, for measuring its size (logical pixels).
local MEASURING_SIZE_PX = 4000

--: local Popup = popups.Popup
-- place: where in the window it opens, in device pixels.
--: MenuPopupOptions = {
--:   window = windows.Window, user_preferences = elements.UserPreferences, now_ms = Function({}, { Number }), style_sheet = style_sheets.StyleSheet, accessible_name = String,
--:   list_items = Function({}, { List(page_description.MenuItem) }), anchor_rect = popups.Rect,
--: }

local MenuPopup = {}
MenuPopup.__index = MenuPopup

-- Finds the node of the menu.
local function find_menu_node(node)
	--: is(node, element_tree.Node)
	--: returns(Optional(element_tree.Node))
	local is = node.element.control
	if is and is.role == "menu" then return node end
	for _, child in ipairs(node.children) do
		local found = find_menu_node(child)
		if found then return found end
	end
	return nil
end

-- The same look, but without a background behind the menu.
local function create_backgroundless_style_sheet(sheet)
	--: is(sheet, style_sheets.StyleSheet)
	--: returns(style_sheets.StyleSheet)
	local out = {}
	--: is(out, style_sheets.StyleSheet)
	for name, rule in pairs(sheet) do out[name] = rule end
	out.page = style_sheets.merge_rules(sheet.page, { background_color = style_sheets.NONE, padding_inline_rem = 0, padding_block_rem = 0 })
	out.top, out.group = {}, {}
	return style_sheets.create_style_sheet(out)
end
local backgroundless_style_sheets = weak_map()
--: is(backgroundless_style_sheets, Map(style_sheets.StyleSheet, style_sheets.StyleSheet))

function M.open(options)
	--: is(options, MenuPopupOptions)
	--: returns(Optional(MenuPopup), Optional(String))
	local kept, win = persistent_state.new(nil), options.window
	local look = backgroundless_style_sheets[options.style_sheet] or create_backgroundless_style_sheet(options.style_sheet)
	backgroundless_style_sheets[options.style_sheet] = look
	local page = { title = options.accessible_name, style_sheet = look, header_elements = {}, main_element = { discriminator = "group", key = "all", accessible_name = options.accessible_name, list_menu_items = options.list_items, children = {
		{ discriminator = "text", key = "room", text = " " } } } }
	--: is(page, page_description.Page)
	local ui = element_tree.new({ should_focus_first_element = true, person = options.user_preferences, ui_state = kept,
		create_root_element = window_renderer.new({ user_preferences = options.user_preferences, ui_state = kept, get_page = function() return page end }), width = MEASURING_SIZE_PX, height = MEASURING_SIZE_PX, scale = win.scale })
	ui:update()
	local input = input_handlers.new(ui, options.now_ms, { set_text = function() end, read_text = function(_, fn) fn(nil) end })
	-- Opened with the key, because the menu's position is determined by the popup, not by a pointer.
	input:press_key({ key_name = "menu", text = nil, is_shift_pressed = false, is_ctrl_pressed = false, is_alt_pressed = false, is_super_pressed = false, is_repeat = false, time_ms = options.now_ms() })
	ui:update()
	local menu = find_menu_node(ui.root)
	if not menu then
		ui:close()
		return nil, "there is nothing in the menu"
	end
	local _, _, w, h = element_tree.compute_visible_box(menu)
	local popup, error_message = win:open_popup({ rect = options.anchor_rect, w = ceil(w * win.scale), h = ceil(h * win.scale), anchor = "top_left",
		gravity = "bottom_right", constraint_adjustments = { "flip_x", "flip_y", "slide_x", "slide_y" }, grab = true, is_translucent = true })
	if not popup then
		ui:close()
		return nil, error_message
	end
	ui:resize(ceil(w), ceil(h), win.scale)
	return setmetatable({ ui = ui, input = input, popup = popup, window = win, ui_state = kept, now_ms = options.now_ms, is_closed = false }, MenuPopup)
end

function MenuPopup:handle_event(e)
	--: is(e, windows.WindowEvent)
	--: returns(Boolean)
	local popup, input = self.popup, self.input
	if self.is_closed then return false end
	if e.discriminator == "popup_done" and e.popup == popup then
		self.is_closed = true
	elseif e.discriminator == "key" then
		local key = { key_name = e.key, text = e.text, is_shift_pressed = e.shift, is_ctrl_pressed = e.ctrl, is_alt_pressed = e.alt, is_super_pressed = e.is_super_pressed, is_repeat = e["repeat"] or false, time_ms = e.time_ms }
		--: is(key, controls.Key)
		input:press_key(key)
	elseif e.discriminator == "resize" and e.popup == popup then
		self.ui:resize(popup.w / popup.scale, popup.h / popup.scale, popup.scale)
	elseif e.discriminator == "pointer_move" and e.popup == popup then
		input:move_pointer(e.x / popup.scale, e.y / popup.scale)
	elseif e.discriminator == "pointer_leave" and e.popup == popup then
		input:leave_window()
	elseif e.discriminator == "pointer_button" then
		if e.popup ~= popup then
			-- A press outside only closes the menu.
			self.is_closed = self.is_closed or e.is_pressed
		elseif e.button == 1 and e.is_pressed then
			local how = { device = "mouse", is_shift_pressed = e.shift, is_ctrl_pressed = e.ctrl, is_alt_pressed = e.alt, time_ms = e.time_ms }
			--: is(how, input_handlers.PointerModifiers)
			input:press_button(e.x / popup.scale, e.y / popup.scale, "left", how)
		elseif e.button == 1 then
			input:release_button(e.x / popup.scale, e.y / popup.scale)
		end
	else
		return (e.discriminator == "scale" or e.discriminator == "frame") and e.popup == popup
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
	local list, changed = ui:create_frame()
	if list then popup:present_frame(list, changed) end
	self.input:update_hover()
end

function MenuPopup:is_drawn()
	--: returns(Boolean)
	return self.is_closed or not (self.ui.tree_state.is_redraw_needed and self.popup:can_draw_frame())
end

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
