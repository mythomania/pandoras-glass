-- A marking menu (Kurtenbach and Buxton): commands in a circle around a point, each in a fixed slot. If the menu is opened while the button
-- is pressed, a stroke toward a command runs it when the button is released, even before the menu is visible. The menu appears after a
-- short delay. If the user releases the button near the center, it stays open like a normal menu. Slots are numbered clockwise from 1 at
-- the top.
local input_bindings = require("ui.input_bindings")
local change_tracking = require("object_store.change_tracking")
local display_lists = require("draw.display_list")
local elements = require("ui.elements")
local attached_popup = require("ui.attached_popup")
local icons = require("ui.icons")
local controls = require("ui.control")

local M = {}

local abs, atan2, cos, floor, max, min, pi, sin, sqrt = math.abs, math.atan2, math.cos, math.floor, math.max, math.min, math.pi, math.sin, math.sqrt

local SLOT_COUNT = 8
M.SLOT_COUNT = SLOT_COUNT
-- MIN_STROKE_LENGTH_PX, MENU_RADIUS_PX: in logical pixels. The radius is the distance of the items from the center. SHOW_DELAY_MS: a third
-- of a second, as in the work of Kurtenbach.
local MIN_STROKE_LENGTH_PX, MENU_RADIUS_PX, SHOW_DELAY_MS = 16, 104, 333

-- shortcut_text: a hint, such as the key of the command. icon_name: from ui.icons, displayed before the label.
--: MarkingMenuItem = { is_destructive = Optional(Boolean), id = String, label = String, shortcut_text = Optional(String), icon_name = Optional(String) }
-- button_content: what a button with an icon displays: "icon", "label" or "icon_and_label". nil: "icon".
--: ButtonAppearance = { button_content = Optional(String) }
-- The colors of controls beside the content. active_background_color, active_border_color: for the item that would be chosen. If the latter
-- is nil, its border is the usual one.
-- selected_text_outline_color: nil for no line around selected text. corner_radius_px: the items of a marking menu use three times this
-- radius.
--: ControlColors = {
--:   background_color = Number, border_color = Number, text_color = Number, destructive_text_color = Number, destructive_text_halo = Optional(display_lists.Halo), secondary_text_color = Number,
--:   active_background_color = Number, active_border_color = Optional(Number), selected_text_background_color = Number, selected_text_outline_color = Optional(Number),
--:   corner_radius_px = Number, text_halo = Optional(display_lists.Halo),
--: }
-- Opens a popup with this content, centered at a point of the window. Returns nil if that isn't possible.
--: OpenMenuPopup = Function({ Function({ String }, { elements.Element }), Number, Number, attached_popup.PointerEventCallback }, { Optional(attached_popup.AttachedPopup) })
-- Called with the action, the id of the item, and its slot. "run": the user has chosen the item. "place": the user has dragged it to this
-- slot.
--: ItemActionCallback = Function({ OneOf("run", "place"), String, Number }, {})
--: MarkingMenuOptions = { user_preferences = elements.UserPreferences, get_colors = Function({}, { ControlColors }), now_ms = Function({}, { Number }), open_popup = OpenMenuPopup }
--: is_data_type(MarkingMenuOptions)
--: local Box = controls.Box
--: OpenMenu = {
--:   x = Number, y = Number, is_button_held = Boolean, items_by_slot = Map(Number, MarkingMenuItem), on_item_action = ItemActionCallback, active_slot = Optional(Number),
--:   opened_at_ms = Number, boxes_by_slot = Map(Number, Box), width = Number, height = Number, pressed_slot = Optional(Number),
--: }

local MarkingMenu = {}
MarkingMenu.__index = MarkingMenu

function M.new(options)
	--: is(options, MarkingMenuOptions)
	--: returns(MarkingMenu)
	local menu = setmetatable({ options = options, open_menu = nil, attached_popup = nil, changes = change_tracking.create_change_log() }, MarkingMenu)
	--: is(menu.open_menu, Optional(OpenMenu)); is(menu.attached_popup, Optional(attached_popup.AttachedPopup))
	return menu
end

local function angle_from_slot(slot) return (slot - 1) / SLOT_COUNT * 2 * pi end

local function slot_from_direction(dx, dy)
	--: is(dx, Number)
	--: is(dy, Number)
	--: returns(Number)
	return floor(atan2(dx, -dy) / (2 * pi) * SLOT_COUNT + 0.5) % SLOT_COUNT + 1
end

local function draw_item_background(display_list, width, height, args)
	display_list:round_rect(0, 0, width, height, min(height / 2, (args[3] or 0) * 3), args[1], 1, args[2])
end
--: is(draw_item_background, elements.DrawFunction)

local function draw_center(display_list, width, height, args)
	display_list:round_rect(width / 2 - 4, height / 2 - 4, 8, 8, 4, args[1], 1, args[2])
end
--: is(draw_center, elements.DrawFunction)

local ITEM_LAYOUT = { measure_intrinsic_widths = function(children)
	local _, width = children.get_child(2):measure_intrinsic_widths()
	return width + 28, width + 28
end, place_children = function(children, available_space)
	local text = children.get_child(2)
	local _, width = text:measure_intrinsic_widths()
	local _, height = text:measure(width, nil)
	text:set_position(14, 7)
	children.get_child(1):measure(width + 28, height + 14)
	children.get_child(1):set_position(0, 0)
	return available_space.width, height + 14
end } --: is(ITEM_LAYOUT, elements.LayoutManager)
local ITEM_CONTENT_LAYOUT = { measure_intrinsic_widths = function(children)
	local total_width = 0
	for i = 1, children.count do
		local _, width = children.get_child(i):measure_intrinsic_widths()
		total_width = total_width + width + (i > 1 and 12 or 0)
	end
	return total_width, total_width
end, place_children = function(children, available_space)
	local x, row_height, child_heights = 0, 0, {} --: is(child_heights, List(Number))
	for i = 1, children.count do
		local child = children.get_child(i)
		local _, width = child:measure_intrinsic_widths()
		local _, height = child:measure(width, nil)
		child_heights[i], row_height = height, max(row_height, height)
	end
	-- The icon is less high than the text, so each is vertically centered.
	for i = 1, children.count do
		local child = children.get_child(i)
		local _, width = child:measure_intrinsic_widths()
		child:set_position(x, (row_height - (child_heights[i] or row_height)) / 2)
		x = x + width + 12
	end
	return available_space.width, row_height
end } --: is(ITEM_CONTENT_LAYOUT, elements.LayoutManager)

local function create_menu_element(self)
	--: is(self, MarkingMenu)
	--: returns(elements.Element)
	self.changes:record_read("")
	local open_menu, colors, user_preferences = self.open_menu, self.options.get_colors(), self.options.user_preferences
	if not open_menu then return { discriminator = "drawing", width = 1, height = 1, draw = draw_center, draw_arguments = { colors.background_color, colors.border_color } } end
	local children, slots = { { discriminator = "drawing", key = "middle", width = 0, height = 0, draw = draw_center, draw_arguments = { colors.background_color, colors.border_color } } }, {}
	--: is(children, List(elements.Element)); is(slots, List(Number))
	for slot = 1, SLOT_COUNT do
		local item = open_menu.items_by_slot[slot]
		if item then
			local is_active, hint = open_menu.active_slot == slot, item.shortcut_text
			local text_color, text_halo = colors.text_color, colors.text_halo
			if item.is_destructive then text_color, text_halo = colors.destructive_text_color, colors.destructive_text_halo end
			local content_children = {} --: is(content_children, List(elements.Element))
			local icon = item.icon_name and icons.create_icon_element(item.icon_name, text_color, text_halo and text_halo.color or 0)
			if icon then content_children[1] = icon end
			content_children[#content_children + 1] = { discriminator = "text", key = "label", text = item.label, style = user_preferences.get_text_style(15), color = text_color, text_halo = text_halo, is_single_line = true }
			if hint then content_children[#content_children + 1] = { discriminator = "text", key = "hint", text = hint, style = user_preferences.get_text_style(13), color = colors.secondary_text_color, text_halo = colors.text_halo, is_single_line = true } end
			slots[#slots + 1] = slot
			children[#children + 1] = { discriminator = "group", key = tostring(slot), layout_manager = ITEM_LAYOUT, control = { role = "menuitem", name = item.label, is_selected = is_active }, children = {
				{ discriminator = "drawing", width = 0, height = 0, draw = draw_item_background, draw_arguments = { is_active and colors.active_background_color or colors.background_color, is_active and colors.active_border_color or colors.border_color, colors.corner_radius_px }, background_corner_radius = colors.corner_radius_px * 3 },
				{ discriminator = "group", layout_manager = ITEM_CONTENT_LAYOUT, children = content_children } } }
		end
	end
	local function measure_items(items)
		--: is(items, elements.LayoutChildren)
		--: returns(Number, Number, List(Box))
		local half_width, half_height, item_boxes = MENU_RADIUS_PX, MENU_RADIUS_PX, {}
		--: is(item_boxes, List(Box))
		for i, slot in ipairs(slots) do
			local child = items.get_child(i + 1)
			local _, width = child:measure_intrinsic_widths()
			local item_width, item_height = child:measure(width, nil)
			local angle = angle_from_slot(slot)
			local x, y = sin(angle) * MENU_RADIUS_PX * 0.75, -cos(angle) * MENU_RADIUS_PX - item_height / 2
			-- Items at the sides are aligned with the circle, and those at the top and bottom are centered.
			x = abs(x) < 1 and -item_width / 2 or x > 0 and x or x - item_width
			item_boxes[i] = { x = x, y = y, width = item_width, height = item_height }
			half_width, half_height = max(half_width, abs(x), abs(x + item_width)), max(half_height, abs(y), abs(y + item_height))
		end
		return half_width + 1, half_height + 1, item_boxes
	end
	local layout_manager = { measure_intrinsic_widths = function(items)
		local half_width = measure_items(items)
		return half_width * 2, half_width * 2
	end, place_children = function(items)
		local half_width, half_height, item_boxes = measure_items(items)
		local center = items.get_child(1)
		center:measure(half_width * 2, half_height * 2)
		center:set_position(0, 0)
		open_menu.width, open_menu.height = half_width * 2, half_height * 2
		for i, box in ipairs(item_boxes) do
			items.get_child(i + 1):set_position(half_width + box.x, half_height + box.y)
			local placed_box = { x = half_width + box.x, y = half_height + box.y, width = box.width, height = box.height } --: is(placed_box, Box)
			open_menu.boxes_by_slot[slots[i] or 0] = placed_box
		end
		return half_width * 2, half_height * 2
	end } --: is(layout_manager, elements.LayoutManager)
	return { discriminator = "group", key = "menu", layout_manager = layout_manager, control = { role = "menu", name = "Actions" }, children = children }
end

local function set_active_slot(self, slot)
	--: is(self, MarkingMenu)
	--: is(slot, Optional(Number))
	--: returns()
	local open_menu = self.open_menu
	if not open_menu then return end
	if slot and not open_menu.items_by_slot[slot] then slot = nil end
	if open_menu.active_slot == slot then return end
	open_menu.active_slot = slot
	self.changes:record_change("")
end

local function open_popup(self)
	--: is(self, MarkingMenu)
	--: returns()
	local open_menu = self.open_menu
	if not open_menu or self.attached_popup then return end
	self.attached_popup = self.options.open_popup(function() return create_menu_element(self) end, open_menu.x, open_menu.y, function(event_type, x, y)
		if event_type == "move" then self:handle_pointer_move(x, y) elseif event_type == "press" then self:handle_press(x, y) elseif event_type == "release" then self:handle_release(x, y) end
		return true
	end)
end

-- x, y: in logical pixels of the window. is_held: the button is pressed, so the menu only appears after the delay.
function MarkingMenu:open(x, y, is_held, slots, chosen)
	--: is(x, Number)
	--: is(y, Number)
	--: is(is_held, Boolean)
	--: is(slots, Map(Number, MarkingMenuItem))
	--: is(chosen, ItemActionCallback)
	--: returns()
	self:close()
	local open_menu = { x = x, y = y, is_button_held = is_held, items_by_slot = slots, on_item_action = chosen, active_slot = nil, opened_at_ms = self.options.now_ms(), boxes_by_slot = {}, width = 0, height = 0, pressed_slot = nil } --: is(open_menu, OpenMenu)
	self.open_menu = open_menu
	if not is_held then open_popup(self) end
end

function MarkingMenu:is_open()
	--: returns(Boolean)
	return self.open_menu ~= nil
end

function MarkingMenu:close()
	--: returns()
	local closed_popup = self.attached_popup
	self.attached_popup, self.open_menu = nil, nil
	if closed_popup then closed_popup:close() end
end

-- Returns the slot of the item at a position. At the edge of the screen, the center of the menu can differ from the requested point.
local function find_slot_at(self, x, y)
	--: is(self, MarkingMenu)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Optional(Number))
	local open_menu, shown_popup = self.open_menu, self.attached_popup
	if not open_menu or not shown_popup then return nil end
	local left, top = shown_popup.popup:get_position()
	x, y = x - left / shown_popup.window.scale, y - top / shown_popup.window.scale
	for slot, box in pairs(open_menu.boxes_by_slot) do
		if x >= box.x and x < box.x + box.width and y >= box.y and y < box.y + box.height then return slot end
	end
	return nil
end

-- Returns what the user chooses with the button pressed. Without a stroke, this is nothing, because at the edge of the screen, an item can
-- be where the button was pressed.
local function choose_slot_from_stroke(open_menu, slot, x, y)
	--: is(open_menu, OpenMenu)
	--: is(slot, Optional(Number))
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Optional(Number))
	local dx, dy = x - open_menu.x, y - open_menu.y
	if sqrt(dx * dx + dy * dy) < MIN_STROKE_LENGTH_PX then return nil end
	return slot or slot_from_direction(dx, dy)
end

-- The position is in logical pixels of the window, also if the pointer is over the menu.
function MarkingMenu:handle_pointer_move(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	local open_menu = self.open_menu
	if not open_menu then return end
	local slot = find_slot_at(self, x, y)
	if open_menu.is_button_held then slot = choose_slot_from_stroke(open_menu, slot, x, y) end
	-- Otherwise, keep the item that was made active with a key.
	if slot or open_menu.is_button_held then set_active_slot(self, slot) end
end

local function run_slot(self, slot)
	--: is(self, MarkingMenu)
	--: is(slot, Optional(Number))
	--: returns()
	local open_menu = self.open_menu
	local item = open_menu and slot and open_menu.items_by_slot[slot]
	-- Close the menu before running the command, so that the command sees the state from before the menu was opened.
	self:close()
	if open_menu and item and slot then open_menu.on_item_action("run", item.id, slot) end
end

function MarkingMenu:handle_press(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	local open_menu = self.open_menu
	if not open_menu then return end
	local slot = find_slot_at(self, x, y)
	if not slot then return self:close() end
	open_menu.pressed_slot = slot
	set_active_slot(self, slot)
end

function MarkingMenu:handle_release(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	local open_menu = self.open_menu
	if not open_menu then return end
	local pressed_slot, slot = open_menu.pressed_slot, find_slot_at(self, x, y)
	if open_menu.is_button_held then
		local chosen = choose_slot_from_stroke(open_menu, slot, x, y)
		if chosen then return run_slot(self, chosen) end
		open_menu.is_button_held = false
		self:handle_pointer_move(x, y)
		open_popup(self)
		return
	end
	if not pressed_slot then return end
	open_menu.pressed_slot = nil
	if slot == pressed_slot then return run_slot(self, slot) end
	local item = open_menu.items_by_slot[pressed_slot]
	local left, top = self.attached_popup and self.attached_popup.popup:get_position()
	local dx, dy = x - (left or 0) / (self.attached_popup and self.attached_popup.window.scale or 1) - open_menu.width / 2, y - (top or 0) / (self.attached_popup and self.attached_popup.window.scale or 1) - open_menu.height / 2
	if item and sqrt(dx * dx + dy * dy) >= MIN_STROKE_LENGTH_PX then
		local target_slot = slot or slot_from_direction(dx, dy)
		open_menu.items_by_slot[pressed_slot], open_menu.items_by_slot[target_slot], open_menu.active_slot = open_menu.items_by_slot[target_slot], item, target_slot
		open_menu.boxes_by_slot = {}
		open_menu.on_item_action("place", item.id, target_slot)
		self.changes:record_change("")
	end
end

-- Returns nil if the menu isn't waiting to appear.
function MarkingMenu:get_ms_until_shown()
	--: returns(Optional(Number))
	local open_menu = self.open_menu
	if not open_menu or self.attached_popup or not open_menu.is_button_held then return nil end
	return max(0, open_menu.opened_at_ms + SHOW_DELAY_MS - self.options.now_ms())
end

-- Shows the menu if the delay has passed.
function MarkingMenu:show_if_due()
	--: returns()
	if self:get_ms_until_shown() == 0 then open_popup(self) end
end

local function activate_slot_near(self, slot)
	--: is(self, MarkingMenu)
	--: is(slot, Number)
	--: returns()
	local open_menu = self.open_menu
	if not open_menu then return end
	for slot_distance = 0, SLOT_COUNT / 2 do
		for _, near_slot in ipairs({ (slot - 1 + slot_distance) % SLOT_COUNT + 1, (slot - 1 - slot_distance) % SLOT_COUNT + 1 }) do
			if open_menu.items_by_slot[near_slot] then return set_active_slot(self, near_slot) end
		end
	end
end

local function move_active_slot(self, direction)
	--: is(self, MarkingMenu)
	--: is(direction, Number)
	--: returns()
	local open_menu = self.open_menu
	if not open_menu then return end
	local slot = open_menu.active_slot or direction > 0 and 0 or 1
	for _ = 1, SLOT_COUNT do
		slot = (slot - 1 + direction) % SLOT_COUNT + 1
		if open_menu.items_by_slot[slot] then return set_active_slot(self, slot) end
	end
end

-- Returns commands for ui.input_bindings: "menu 1" to "menu 8" select a slot, "menu next" and "menu before" change the active item, "menu
-- run" runs it, and "menu close" closes the menu.
function MarkingMenu:create_commands()
	--: returns(input_bindings.Commands)
	local commands = { ["menu next"] = input_bindings.command_from_function(function() move_active_slot(self, 1) end), ["menu before"] = input_bindings.command_from_function(function() move_active_slot(self, -1) end),
		["menu run"] = input_bindings.command_from_function(function()
			local open_menu = self.open_menu
			if open_menu and open_menu.active_slot then run_slot(self, open_menu.active_slot) end
		end), ["menu close"] = input_bindings.command_from_function(function() self:close() end) }
	--: is(commands, input_bindings.Commands)
	for slot = 1, SLOT_COUNT do commands["menu " .. slot] = input_bindings.command_from_function(function() activate_slot_near(self, slot) end) end
	return commands
end

M.MarkingMenu = MarkingMenu

return M
