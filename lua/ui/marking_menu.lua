-- A marking menu (Kurtenbach and Buxton): commands arranged in a circle around a point, each in a fixed slot. If it's opened while the button is held down, a stroke toward a command runs it when
-- the button is released, even before the menu is visible. After a short delay, the menu is shown. Releasing the button near the center keeps it open like a normal menu. As in ~/git/interact, packages/menus
-- (radialMenu), except for the delay, which isn't implemented there.
--
--   marking.new({ person, colors, open }) -> menu; colors(): active: behind the entry that would be chosen; active_line: around it, instead of line, or nil. marked: the background of selected text; marked_line: a line around that, or nil. halo: the outline of letters, or nil. round: the corner radius of controls beside the content, in logical pixels; the entries of the menu use three times as much. open(root, x, y, pointer) -> a ui.attached_popup centered on this point of the window, or nil
--   menu:open(x, y, is_held, slots, chosen): slots: by number, clockwise from 1 at the top, each an Item or nil. chosen(what, id, slot): what: "run", or "place" if it was dragged to that slot
--   menu:is_open(); menu:close(); menu:move(x, y); menu:press(x, y); menu:release(x, y): for the pointer over the window or the menu, in logical pixels of the window
--   menu:commands() -> commands for ui.input_bindings: "menu 1" to "menu 8" select a slot, "menu next", "menu before", "menu run", "menu close". The menu doesn't read keys itself
--   menu.near: its ui.attached_popup, or nil; menu:next_ms(); menu:wait(): shows the menu once the delay has passed
local bindings = require("ui.input_bindings")
local changes = require("object_store.change_tracking")
local display = require("draw.display_list")
local elements = require("ui.elements")
local nears = require("ui.attached_popup")
local signs = require("ui.icons")

local M = {}

local abs, atan2, cos, floor, max, min, pi, sin, sqrt = math.abs, math.atan2, math.cos, math.floor, math.max, math.min, math.pi, math.sin, math.sqrt

local SLOTS = 8
M.SLOTS = SLOTS
-- DEAD: the minimum length of a stroke; FAR: the distance of the entries from the center; in logical pixels. WAIT_MS: the delay before the menu is shown, a third of a second as in Kurtenbach's work.
local DEAD, FAR, WAIT_MS = 16, 104, 333

-- hint: such as its key. sign: one of ui.icons', before the label.
--: Item = { is_destructive = Optional(Boolean), id = String, label = String, hint = Optional(String), sign = Optional(String) }
-- What a button with a sign shows: "icon", "label" or "icon_and_label"; nil: "icon"
--: ButtonAppearance = { button_content = Optional(String) }
--: Colors = {
--:   fill = Number, line = Number, ink = Number, danger = Number, danger_halo = Optional(display.Halo), secondary_text_color = Number,
--:   active = Number, active_line = Optional(Number), selected_text_background_color = Number, marked_line = Optional(Number),
--:   corner_radius_px = Number, text_halo = Optional(display.Halo),
--: }
--: Open = Function({ Function({ String }, { elements.Element }), Number, Number, nears.Pointer }, { Optional(nears.Near) })
--: ItemActionCallback = Function({ String, String, Number }, {})
--: Options = { person = elements.UserPreferences, colors = Function({}, { Colors }), now_ms = Function({}, { Number }), open = Open }
--: Box = { x = Number, y = Number, width = Number, height = Number }
--: Shown = {
--:   x = Number, y = Number, is_held = Boolean, slots = Map(Number, Item), chosen = ItemActionCallback, active = Optional(Number),
--:   since = Number, boxes = Map(Number, Box), w = Number, h = Number, from = Optional(Number),
--: }

local Menu = {}
Menu.__index = Menu

function M.new(o)
	--: is(o, Options)
	--: returns(Menu)
	local menu = setmetatable({ o = o, shown = nil, attached_popup = nil, changes = changes.new() }, Menu)
	--: is(menu.shown, Optional(Shown)); is(menu.attached_popup, Optional(nears.Near))
	return menu
end

local function angle_of(slot) return (slot - 1) / SLOTS * 2 * pi end

local function slot_toward(dx, dy)
	--: is(dx, Number)
	--: is(dy, Number)
	--: returns(Number)
	return floor(atan2(dx, -dy) / (2 * pi) * SLOTS + 0.5) % SLOTS + 1
end

local function back(list, w, h, args)
	list:round_rect(0, 0, w, h, min(h / 2, (args[3] or 0) * 3), args[1], 1, args[2])
end
--: is(back, elements.DrawFunction)

local function dot(list, w, h, args)
	list:round_rect(w / 2 - 4, h / 2 - 4, 8, 8, 4, args[1], 1, args[2])
end
--: is(dot, elements.DrawFunction)

local PADDED = { measure_intrinsic_widths = function(children)
	local _, width = children.get_child(2):measure_intrinsic_widths()
	return width + 28, width + 28
end, place_children = function(children, room)
	local text = children.get_child(2)
	local _, width = text:measure_intrinsic_widths()
	local _, h = text:measure(width, nil)
	text:set_position(14, 7)
	children.get_child(1):measure(width + 28, h + 14)
	children.get_child(1):set_position(0, 0)
	return room.width, h + 14
end } --: is(PADDED, elements.LayoutManager)
local BESIDE = { measure_intrinsic_widths = function(children)
	local w = 0
	for i = 1, children.count do
		local _, width = children.get_child(i):measure_intrinsic_widths()
		w = w + width + (i > 1 and 12 or 0)
	end
	return w, w
end, place_children = function(children, room)
	local x, h, highs = 0, 0, {} --: is(highs, List(Number))
	for i = 1, children.count do
		local child = children.get_child(i)
		local _, width = child:measure_intrinsic_widths()
		local _, height = child:measure(width, nil)
		highs[i], h = height, max(h, height)
	end
	-- A sign is lower than the letters beside it: each stands in the middle of the line.
	for i = 1, children.count do
		local child = children.get_child(i)
		local _, width = child:measure_intrinsic_widths()
		child:set_position(x, (h - (highs[i] or h)) / 2)
		x = x + width + 12
	end
	return room.width, h
end } --: is(BESIDE, elements.LayoutManager)

local function element(self)
	--: is(self, Menu)
	--: returns(elements.Element)
	self.changes:read("")
	local shown, colors, person = self.shown, self.o.colors(), self.o.person
	if not shown then return { discriminator = "drawing", width = 1, height = 1, draw = dot, draw_arguments = { colors.fill, colors.line } } end
	local children, numbers = { { discriminator = "drawing", key = "middle", width = 0, height = 0, draw = dot, draw_arguments = { colors.fill, colors.line } } }, {}
	--: is(children, List(elements.Element)); is(numbers, List(Number))
	for slot = 1, SLOTS do
		local item = shown.slots[slot]
		if item then
			local is_active, hint = shown.active == slot, item.hint
			local ink, halo = colors.ink, colors.text_halo
			if item.is_destructive then ink, halo = colors.danger, colors.danger_halo end
			local texts = {} --: is(texts, List(elements.Element))
			local sign = item.sign and signs.create_icon_element(item.sign, ink, halo and halo.color or 0)
			if sign then texts[1] = sign end
			texts[#texts + 1] = { discriminator = "text", key = "label", text = item.label, style = person.get_text_style(15), color = ink, text_halo = halo, is_single_line = true }
			if hint then texts[#texts + 1] = { discriminator = "text", key = "hint", text = hint, style = person.get_text_style(13), color = colors.secondary_text_color, text_halo = colors.text_halo, is_single_line = true } end
			numbers[#numbers + 1] = slot
			children[#children + 1] = { discriminator = "group", key = tostring(slot), layout_manager = PADDED, control = { role = "menuitem", name = item.label, is_selected = is_active }, children = {
				{ discriminator = "drawing", width = 0, height = 0, draw = back, draw_arguments = { is_active and colors.active or colors.fill, is_active and colors.active_line or colors.line, colors.corner_radius_px }, background_corner_radius = colors.corner_radius_px * 3 },
				{ discriminator = "group", layout_manager = BESIDE, children = texts } } }
		end
	end
	local function measured(items)
		--: is(items, elements.LayoutChildren)
		--: returns(Number, Number, List(Box))
		local half, height, sizes = FAR, FAR, {}
		--: is(sizes, List(Box))
		for i, slot in ipairs(numbers) do
			local child = items.get_child(i + 1)
			local _, width = child:measure_intrinsic_widths()
			local w, h = child:measure(width, nil)
			local a = angle_of(slot)
			local x, y = sin(a) * FAR * 0.75, -cos(a) * FAR - h / 2
			-- Entries to the side are aligned to the circle; entries above and below are centered.
			x = abs(x) < 1 and -w / 2 or x > 0 and x or x - w
			sizes[i] = { x = x, y = y, width = w, height = h }
			half, height = max(half, abs(x), abs(x + w)), max(height, abs(y), abs(y + h))
		end
		return half + 1, height + 1, sizes
	end
	local around = { measure_intrinsic_widths = function(items)
		local half = measured(items)
		return half * 2, half * 2
	end, place_children = function(items)
		local half, height, sizes = measured(items)
		local middle = items.get_child(1)
		middle:measure(half * 2, height * 2)
		middle:set_position(0, 0)
		shown.w, shown.h = half * 2, height * 2
		for i, box in ipairs(sizes) do
			items.get_child(i + 1):set_position(half + box.x, height + box.y)
			shown.boxes[numbers[i] or 0] = { x = half + box.x, y = height + box.y, width = box.width, height = box.height }
		end
		return half * 2, height * 2
	end } --: is(around, elements.LayoutManager)
	return { discriminator = "group", key = "menu", layout_manager = around, control = { role = "menu", name = "Actions" }, children = children }
end

local function activate(self, slot)
	--: is(self, Menu)
	--: is(slot, Optional(Number))
	--: returns()
	local shown = self.shown
	if not shown then return end
	if slot and not shown.slots[slot] then slot = nil end
	if shown.active == slot then return end
	shown.active = slot
	self.changes:record_change("")
end

local function show(self)
	--: is(self, Menu)
	--: returns()
	local shown = self.shown
	if not shown or self.attached_popup then return end
	self.attached_popup = self.o.open(function() return element(self) end, shown.x, shown.y, function(what, x, y)
		if what == "move" then self:move(x, y) elseif what == "press" then self:press(x, y) elseif what == "release" then self:release(x, y) end
		return true
	end)
end

function Menu:open(x, y, is_held, slots, chosen)
	--: is(x, Number)
	--: is(y, Number)
	--: is(is_held, Boolean)
	--: is(slots, Map(Number, Item))
	--: is(chosen, ItemActionCallback)
	--: returns()
	self:close()
	local shown = { x = x, y = y, is_held = is_held, slots = slots, chosen = chosen, active = nil, since = self.o.now_ms(), boxes = {}, w = 0, h = 0, from = nil } --: is(shown, Shown)
	self.shown = shown
	if not is_held then show(self) end
end

function Menu:is_open() return self.shown ~= nil end

function Menu:close()
	local near = self.attached_popup
	self.attached_popup, self.shown = nil, nil
	if near then near:close() end
end

-- The slot of the entry at this position. At the edge of a screen, the menu may not be centered on the point where it was requested.
local function under(self, x, y)
	--: is(self, Menu)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Optional(Number))
	local shown, near = self.shown, self.attached_popup
	if not shown or not near then return nil end
	local left, top = near.popup:get_position()
	x, y = x - left / near.win.scale, y - top / near.win.scale
	for slot, box in pairs(shown.boxes) do
		if x >= box.x and x < box.x + box.width and y >= box.y and y < box.y + box.height then return slot end
	end
	return nil
end

-- What a held button chooses. Without a stroke, nothing: at the edge of a screen, an entry can be where the button was pressed.
local function held(shown, slot, x, y)
	--: is(shown, Shown)
	--: is(slot, Optional(Number))
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Optional(Number))
	local dx, dy = x - shown.x, y - shown.y
	if sqrt(dx * dx + dy * dy) < DEAD then return nil end
	return slot or slot_toward(dx, dy)
end

function Menu:move(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	local shown = self.shown
	if not shown then return end
	local slot = under(self, x, y)
	if shown.is_held then slot = held(shown, slot, x, y) end
	-- Otherwise keeps the entry that was activated by key.
	if slot or shown.is_held then activate(self, slot) end
end

local function run(self, slot)
	--: is(self, Menu)
	--: is(slot, Optional(Number))
	--: returns()
	local shown = self.shown
	local item = shown and slot and shown.slots[slot]
	-- Closes the menu before running the command, so that the command finds the previous state.
	self:close()
	if shown and item and slot then shown.chosen("run", item.id, slot) end
end

function Menu:press(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	local shown = self.shown
	if not shown then return end
	local slot = under(self, x, y)
	if not slot then return self:close() end
	shown.from = slot
	activate(self, slot)
end

function Menu:release(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	local shown = self.shown
	if not shown then return end
	local from, slot = shown.from, under(self, x, y)
	if shown.is_held then
		local chosen = held(shown, slot, x, y)
		if chosen then return run(self, chosen) end
		shown.is_held = false
		self:move(x, y)
		show(self)
		return
	end
	if not from then return end
	shown.from = nil
	if slot == from then return run(self, slot) end
	local item = shown.slots[from]
	local left, top = self.attached_popup and self.attached_popup.popup:get_position()
	local dx, dy = x - (left or 0) / (self.attached_popup and self.attached_popup.win.scale or 1) - shown.w / 2, y - (top or 0) / (self.attached_popup and self.attached_popup.win.scale or 1) - shown.h / 2
	if item and sqrt(dx * dx + dy * dy) >= DEAD then
		local to = slot or slot_toward(dx, dy)
		shown.slots[from], shown.slots[to], shown.active = shown.slots[to], item, to
		shown.boxes = {}
		shown.chosen("place", item.id, to)
		self.changes:record_change("")
	end
end

function Menu:next_ms()
	local shown = self.shown
	if not shown or self.attached_popup or not shown.is_held then return nil end
	return max(0, shown.since + WAIT_MS - self.o.now_ms())
end

function Menu:wait()
	if self:next_ms() == 0 then show(self) end
end

local function toward(self, slot)
	--: is(self, Menu)
	--: is(slot, Number)
	--: returns()
	local shown = self.shown
	if not shown then return end
	for far = 0, SLOTS / 2 do
		for _, one in ipairs({ (slot - 1 + far) % SLOTS + 1, (slot - 1 - far) % SLOTS + 1 }) do
			if shown.slots[one] then return activate(self, one) end
		end
	end
end

local function go(self, by)
	--: is(self, Menu)
	--: is(by, Number)
	--: returns()
	local shown = self.shown
	if not shown then return end
	local at = shown.active or by > 0 and 0 or 1
	for _ = 1, SLOTS do
		at = (at - 1 + by) % SLOTS + 1
		if shown.slots[at] then return activate(self, at) end
	end
end

function Menu:commands()
	--: returns(bindings.Commands)
	local out = { ["menu next"] = bindings.command_from_function(function() go(self, 1) end), ["menu before"] = bindings.command_from_function(function() go(self, -1) end),
		["menu run"] = bindings.command_from_function(function()
			local shown = self.shown
			if shown and shown.active then run(self, shown.active) end
		end), ["menu close"] = bindings.command_from_function(function() self:close() end) }
	--: is(out, bindings.Commands)
	for slot = 1, SLOTS do out["menu " .. slot] = bindings.command_from_function(function() toward(self, slot) end) end
	return out
end

M.Menu = Menu

return M
