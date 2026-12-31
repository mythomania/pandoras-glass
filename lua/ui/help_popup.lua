-- Shows the popup of a field's help (ui.field_help) below the word that it's about, in a popup of its own, as a window can be smaller than a list of suggestions. The field keeps the keyboard focus.
--
--   help_popup.new({ person, colors, scale, open }) -> popup; one for each window. colors() -> ui.marking_menu's. scale() -> device pixels per logical pixel
--     open(root, place, pointer) -> a ui.attached_popup, or nil
--   popup:show(field, x, y, w, h): call it before each frame. field: the one that has the focus, or nil; x, y: where its text begins; w, h: of the window (logical pixels)
--   popup:event(e) -> whether it was for it. popup:is_drawn(), popup:next_ms(), popup:close()
local arranges = require("ui.layout_functions")
local code_colors = require("ui.code_colors")
local controls = require("ui.control")
local elements = require("ui.elements")
local field_help = require("ui.field_help")
local fields = require("ui.text_field")
local marked_up = require("ui.markdown_elements")
local markings = require("ui.marking_menu")
local behinds = require("backdrop.backdrop_renderer")
local nears = require("ui.attached_popup")
local typing = require("ui.text_field_renderer")
local windows = require("window.window")

local M = {}

local floor, max, min = math.floor, math.max, math.min

--: Options = {
--:   person = elements.UserPreferences, colors = Function({}, { markings.ControlColors }), scale = Function({}, { Number }),
--:   open = Function({ Function({ String }, { elements.Element }), nears.AttachedPopupPlacement, Optional(nears.PointerEventCallback) }, { Optional(nears.AttachedPopup) }),
--: }

-- Logical pixels: the letters, the width of a list and the most of a text, the height that the items get at most, and the room around everything.
local LETTERS, WIDE, MOST_WIDE, MOST_HIGH, AROUND = 14, 340, 460, 260, 8

local function sheet(list, w, h, args) list:round_rect(0, 0, w, h, args[3] or 0, args[1], 1, args[2]) end
--: is(sheet, elements.DrawFunction)
local function row_back(list, w, h, args, status)
	if args[3] == 1 or status.is_hovered then list:round_rect(0, 0, w, h, args[1] or 0, args[2]) end
	-- Not only the background says which one it is.
	if args[3] == 1 then list:round_rect(0, 3, 3, max(0, h - 6), 1.5, args[4]) end
end
--: is(row_back, elements.DrawFunction)

-- The second child, with room around it, on the first; as wide as it would like to be, within these bounds.
local function around(across, down, least, most)
	--: is(across, Number); is(down, Number); is(least, Number); is(most, Number)
	--: returns(elements.LayoutManager)
	return { measure_intrinsic_widths = function(children)
		local _, width = children.get_child(2):measure_intrinsic_widths()
		width = max(least, min(most, width)) + 2 * across
		return width, width
	end, place_children = function(children, room)
		local inner = children.get_child(2)
		local _, h = inner:measure(max(1, room.width - 2 * across), nil)
		inner:set_position(across, down)
		children.get_child(1):measure(room.width, h + 2 * down)
		children.get_child(1):set_position(0, 0)
		return room.width, h + 2 * down
	end }
end
local LIST, TEXT, ROW = around(AROUND, AROUND, WIDE, WIDE), around(AROUND, AROUND, 0, MOST_WIDE), around(8, 4, 0, math.huge)
local PARTS, LINES = arranges.create_column_layout(6), arranges.create_column_layout(1)
-- As high as the items, up to MOST_HIGH.
local LIMITED = { measure_intrinsic_widths = function(children) return children.get_child(1):measure_intrinsic_widths() end, place_children = function(children, room)
	local child = children.get_child(1)
	local w, h = child:measure(room.width, MOST_HIGH)
	child:set_position(0, 0)
	return max(w, room.width), h
end } --: is(LIMITED, elements.LayoutManager)

local Popup = {}
Popup.__index = Popup

function M.new(o)
	--: is(o, Options)
	--: returns(Popup)
	local near, help, shown = nil, nil, nil --: is(near, Optional(nears.AttachedPopup)); is(help, Optional(field_help.Help)); is(shown, Optional(field_help.Popup))
	return setmetatable({ o = o, near = near, help = help, shown = shown, at = "" }, Popup)
end

-- What explains, for each popup that is shown: it's read once, although the popup is described again when the pointer enters it, and each time another item is active.
--: Read = { ink = Number, texts = Map(String, List(elements.Element)) }
local function described(o, help, popup, read)
	--: is(o, Options); is(help, field_help.Help); is(popup, field_help.Popup); is(read, Read)
	--: returns(elements.Element)
	local colors, person, items = o.colors(), o.person, popup.items
	local function explained(text, size, ink)
		--: is(text, String); is(size, Number); is(ink, Number)
		--: returns(List(elements.Element))
		if read.ink ~= colors.text_color then read.ink, read.texts = colors.text_color, {} end
		local new = read.texts[text] or marked_up.elements(text, { person = person, size = size, ink = ink, line = colors.border_color, halo = colors.text_halo, wide = true, most_bytes = field_help.MOST })
		read.texts[text] = new
		return new
	end
	local children, explaining, by_kind = {}, {}, code_colors.problems(colors.text_color) --: is(children, List(elements.Element)); is(explaining, List(elements.Element))
	for i, text in ipairs(popup.texts) do
		local kind = text.kind
		-- What is wrong is a text, what explains is Markdown.
		if not kind then
			for j, el in ipairs(explained(text.text, LETTERS, colors.text_color)) do explaining[#explaining + 1] = { discriminator = "group", key = "text " .. i .. " " .. j, layout_manager = LINES, children = { el } } end
			continue
		end
		children[#children + 1] = { discriminator = "text", key = "text " .. i, text = field_help.format_popup_text(text), style = person.get_text_style(LETTERS), color = kind and by_kind[kind] or colors.text_color, text_halo = colors.text_halo, should_fill_width = true }
	end
	if #items > 0 then
		local source = { count_items = function() return #items end, find_key_at = function(i) return items[i] and tostring(i) or nil end, find_index_of = function(key)
			local i = tonumber(key) or 1
			return min(i, #items + 1), items[i] ~= nil
		end, get_name = function(key)
			local item = items[tonumber(key) or 0]
			return item and item.label or ""
		end } --: is(source, controls.ItemSource)
		local function item(key)
			--: is(key, String)
			--: returns(elements.Element)
			local i = tonumber(key) or 0
			local one, is_active = items[i], i == popup.active
			if not one then return { discriminator = "drawing", width = 0, height = 0, draw = sheet, draw_arguments = {} } end
			local lines, about = { { discriminator = "text", text = one.label, style = person.get_text_style(LETTERS), color = colors.text_color, text_halo = colors.text_halo, is_single_line = true } }, one.about --: is(lines, List(elements.Element))
			if is_active and about then lines[2] = { discriminator = "group", layout_manager = PARTS, children = explained(about, LETTERS - 2, colors.secondary_text_color) } end
			return { discriminator = "group", control = { role = "option", name = one.label, is_selected = is_active, cursor_shape = "pointer", should_preserve_focus = true, press = function() help:choose(i) end }, layout_manager = ROW, children = {
				{ discriminator = "drawing", width = 0, height = 0, draw = row_back, draw_arguments = { colors.corner_radius_px, colors.active_background_color, is_active and 1 or 0, colors.active_border_color or colors.text_color } },
				{ discriminator = "group", layout_manager = LINES, children = lines } } }
		end
		children[#children + 1] = { discriminator = "group", layout_manager = LIMITED, children = { { discriminator = "view", key = "items", item_source = source, create_item_element = item, scrolling_layout = arranges.scrolling_list_layout, should_fit_content = true,
			control = { role = "listbox", name = popup.kind == "completion" and "Suggestions" or "Fixes", active_item_key = popup.active > 0 and tostring(popup.active) or nil, scroll_request_id = popup.active } } } }
	end
	-- Fixes stand next to what they fix, however long the explanation is.
	for _, one in ipairs(explaining) do children[#children + 1] = one end
	return { discriminator = "group", layout_manager = #items > 0 and LIST or TEXT, children = { { discriminator = "drawing", width = 0, height = 0, draw = sheet, draw_arguments = { colors.background_color, colors.border_color, colors.corner_radius_px }, background_corner_radius = colors.corner_radius_px }, { discriminator = "group", layout_manager = PARTS, children = children } } }
end

function Popup:close()
	local near = self.near
	self.near, self.shown, self.help = nil, nil, nil
	if near then near:close() end
end

function Popup:update_popup(field, x, y, w, h)
	--: is(field, Optional(fields.Field)); is(x, Number); is(y, Number); is(w, Number); is(h, Number)
	local help = field and field.help
	local now, near = help and help.popup, self.near
	if near and near.is_closed then
		-- The desktop has closed it.
		if help and now and now == self.shown then help:close_popup() end
		self:close()
		return
	end
	if not field or not help or not now then return near and self:close() end
	local left, top, height = typing.get_editor(field):find_caret_position(now.at)
	if not left or not top or not height or x + left < 0 or x + left > w or y + top + height < 0 or y + top > h then
		-- It was scrolled away, or is folded.
		if near then self:close() end
		return
	end
	local scale = self.o.scale()
	local place = { anchor_rect = { x = floor((x + left) * scale), y = floor((y + top) * scale), w = 1, h = max(1, floor(height * scale)) }, anchor = "bottom_left", gravity = "bottom_right", offset_x = 0, offset_y = floor(2 * scale), constraint_adjustments = { "flip_y", "slide_x" } } --: is(place, nears.AttachedPopupPlacement)
	local at = place.anchor_rect.x .. " " .. place.anchor_rect.y
	-- Another kind of popup is another one, so that it isn't seen in the size of the one before.
	local shown = self.shown
	if near and shown and (shown.kind ~= now.kind or help ~= self.help) then
		self:close()
		near = nil
	end
	self.shown = now
	if not near then
		local read = { ink = 0, texts = {} } --: is(read, Read)
		local function root()
			--: returns(elements.Element)
			help.changes:read("")
			local popup = help.popup
			if not popup then return { discriminator = "drawing", width = 1, height = 1, draw = function() end, draw_arguments = {} } end
			return described(self.o, help, popup, read)
		end
		near = self.o.open(root, place, function(what)
			if what == "enter" then help:hold(true) elseif what == "leave" then help:hold(false) end
			return false
		end)
		self.near, self.help, self.at = near, help, at
	elseif at ~= self.at then
		near:set_placement(place)
		self.at = at
	end
	if near then near:draw_if_changed() end
end

function Popup:event(e)
	--: is(e, windows.WindowEvent)
	--: returns(Boolean)
	local near = self.near
	return near ~= nil and near:handle_event(e)
end

function Popup:backs(out)
	--: is(out, List(behinds.BackdropArea))
	--: returns()
	local near = self.near
	if near then near:add_backdrop_areas(out) end
end

function Popup:is_drawn()
	local near = self.near
	return not near or near:is_drawn()
end

function Popup:next_ms()
	--: returns(Optional(Number))
	local near = self.near
	return near and near:get_ms_until_next_event()
end

M.Popup = Popup

return M
