-- A compact control for settings with a few choices each, such as how a list is sorted and what it's filtered by: a button that says what is set, and a panel with the choices. It doesn't know
-- what is being sorted. A Way offers them as View.choosers, and the presentation decides where they are.
--
--   chooser.button(chooser, options), chooser.panel(chooser, options) -> elements. Options: person, colors (ui.marking_menu's), is_open: whether the panel is shown; press(): the button was pressed, or something of a group "do"
--     sign: one of ui.icons' that stands before what the button says; nil: none. shows: what a control with a sign shows, as in ui.buttons. over(hint): the pointer is over something that only shows a sign, or no longer (nil)
--     room: how wide the button can be (logical pixels); nil: any width
--     most: { w, h }: the panel is no larger than this (logical pixels): groups with a label that don't fit side by side go below the others, and what is higher than it scrolls. bar: the ui.bar of that,
--       which the caller keeps while the panel is open. nil, either of them: as large as its content
--   Chooser: id, label: as of an action, such as "sort", "Sort"
--     says(): what is set now, such as "Size ↓" or "12 of 340 · images"; nil: nothing
--     is_kept(): the button is visible even when the pointer is elsewhere, because otherwise something about the content would be misleading, such as files missing
--     clear: sets it back to nothing; nil: that isn't possible now
--     color(): the color that is set, shown instead of its sign; 0: none. A Choice can have a color, too, which is shown beside its label
--     is_brief: its button only has a sign, if it has one
--     field: text that is part of the setting. Its owner hears changes through ui.persistent_state
--     fills(): how what is being typed in the field could go on, now: listed right below it, as the list of ARIA's combobox is, and reached from the field with Down
--       fill(id): one of them was pressed: its owner puts it in the text and gives the keyboard back to the field. The panel stays open. nil: nothing is offered
--     groups(): the choices now. pick(id): one of them was pressed
--   Group: is: "one": exactly one choice is set. "any": any number. "do": actions.
--     is_segmented: of a group "one" whose choices should all stay in sight: they stand in place of the button as joined segments, each with its sign and the set one marked, followed by a
--     segment that opens the panel. With more than MOST_SEGMENTS choices, one without a sign, too little room or `shows` other than "icon", the button is there as for any chooser
--   Choice: sign: one of ui.icons': before its label in a group "do", and alone on a segment. hint: said with its label while the pointer is over its segment, such as its key
--   Groups with a label stand side by side, the others below them. A group without choices isn't shown, so nobody who makes groups has to leave an empty one out
local arranges = require("ui.layout_functions")
local bars = require("ui.bar")
local behaviors = require("ui.behaviors")
local control_height = require("ui.control_height")
local controls = require("ui.control")
local display = require("draw.display_list")
local elements = require("ui.elements")
local fields = require("ui.text_field")
local markings = require("ui.marking_menu")
local signs = require("ui.icons")
local typing = require("ui.text_field_renderer")

local M = {}

local floor, max, min = math.floor, math.max, math.min

--: Choice = {
--:   is_destructive = Optional(Boolean), color = Optional(Number), id = String, label = String, secondary_text = Optional(String),
--:   is_checked = Boolean, sign = Optional(String), hint = Optional(String),
--: }
--: Group = { label = String, discriminator = OneOf("one", "any", "do"), choices = List(Choice), is_segmented = Optional(Boolean) }
--: Chooser = {
--:   color = Optional(Function({}, { Number })), id = String, label = String, get_value_text = Function({}, { Optional(String) }),
--:   is_kept = Function({}, { Boolean }), clear = Optional(Function({}, {})), is_brief = Optional(Boolean), field = Optional(fields.Field),
--:   list_completions = Optional(Function({}, { List(Choice) })), fill = Optional(Function({ String }, {})),
--:   groups = Function({}, { List(Group) }), pick = Function({ String }, {}),
--: }
--: Most = { w = Number, h = Number }
--: Options = {
--:   person = elements.UserPreferences, colors = markings.Colors, is_panel_open = Boolean, press = Function({}, {}), sign = Optional(String),
--:   button_content = Optional(String), on_hint_changed = Optional(Function({ Optional(String) }, {})), room = Optional(Number),
--:   max_panel_size = Optional(Most), bar = Optional(bars.ScrollBarState),
--: }
--: extends(Options, markings.ButtonAppearance)

-- Logical pixels: the size of the letters, the space beside what is in a control, and the size of the signs.
local LETTERS, ACROSS, SIGN = 14, 10, signs.SIDE
-- More choices than this aren't shown as segments. The space beside the sign of a segment, and of the segment that opens the panel (logical pixels).
local MOST_SEGMENTS, SEGMENT, OPENER = signs.MOST_JOINED, 5, 2

local function plate(list, w, h, args, status)
	list:round_rect(0, 0, w, h, args[3] or 0, status.is_hovered and args[4] or args[1], 1, args[2])
	if status.is_focused and status.is_focused_by_keyboard then list:round_rect(2, 2, w - 4, h - 4, max(0, (args[3] or 0) - 2), nil, 1.5, args[5]) end
end
--: is(plate, elements.DrawFunction)
local function sheet(list, w, h, args) list:round_rect(0, 0, w, h, args[3] or 0, args[1], 1, args[2]) end
--: is(sheet, elements.DrawFunction)
local function row_back(list, w, h, args, status)
	if status.is_hovered then list:round_rect(0, 0, w, h, args[1] or 0, args[2]) end
	if status.is_focused and status.is_focused_by_keyboard then list:round_rect(1, 1, w - 2, h - 2, args[1] or 0, nil, 1.5, args[3]) end
end
--: is(row_back, elements.DrawFunction)
local function line(list, w, h, args) list:fill(0, floor(h / 2), w, 1, args[1] or 0) end
--: is(line, elements.DrawFunction)

-- The mark of the one that is set, of those of which exactly one is. args: the color, and the color of the outline or 0.
local function dot(list, w, h, args)
	if (args[2] or 0) ~= 0 then list:round_rect(w / 2 - 4.5, h / 2 - 4.5, 9, 9, 4.5, args[2]) end
	list:round_rect(w / 2 - 3, h / 2 - 3, 6, 6, 3, args[1])
end
--: is(dot, elements.DrawFunction)
-- The sign with that name, or as much empty space. halo: of the letters in that color.
local function sign(name, color, halo)
	--: is(name, String); is(color, Number); is(halo, Optional(display.Halo))
	--: returns(elements.Element)
	local outline = halo and halo.color or 0
	if name == "dot" then return { discriminator = "drawing", width = SIGN, height = SIGN, draw = dot, draw_arguments = { color, outline } } end
	return signs.create_icon_element(name, color, outline) or { discriminator = "drawing", width = SIGN, height = SIGN, draw = function() end, draw_arguments = {} }
end

-- A round sample. args: the color, the line around it, and that around the line. Half of a color that can be seen through is shown without that; none is crossed out.
local SAMPLE = 14
local function sample(list, w, h, args)
	local r, color, edge, halo = SAMPLE / 2, args[1] or 0, args[2] or 0, args[3] or 0
	local x, y = w / 2 - r, h / 2 - r
	if halo ~= 0 then list:round_rect(x - 1, y - 1, 2 * r + 2, 2 * r + 2, r + 1, nil, 1, halo) end
	if color >= 2 ^ 24 then
		list:round_rect(x, y, 2 * r, 2 * r, r, color)
		if color < 255 * 2 ^ 24 then list:shape({ x = x, y = y, width = r, height = 2 * r, corners = { r, r, 0, 0, 0, 0, r, r } }, color % 2 ^ 24 + 255 * 2 ^ 24) end
	end
	list:round_rect(x, y, 2 * r, 2 * r, r, nil, 1, edge)
	if color < 2 ^ 24 then list:stroke({ x + 0.3 * r, y + 1.7 * r, x + 1.7 * r, y + 0.3 * r }, 1.5, edge) end
end
--: is(sample, elements.DrawFunction)
local function sample_of(color, colors)
	--: is(color, Number); is(colors, markings.Colors)
	--: returns(elements.Element)
	return { discriminator = "drawing", width = SAMPLE, height = SAMPLE, draw = sample, draw_arguments = { color, colors.secondary_text_color, colors.text_halo and colors.text_halo.color or 0 } }
end

-- The second child, with room around it, on the first.
local function around(across, down)
	--: is(across, Number); is(down, Number)
	--: returns(elements.LayoutManager)
	return { measure_intrinsic_widths = function(children)
		local narrow, width = children.get_child(2):measure_intrinsic_widths()
		return narrow + 2 * across, width + 2 * across
	end, place_children = function(children, room)
		local inner = children.get_child(2)
		local w, h = inner:measure(max(1, room.width - 2 * across), nil)
		inner:set_position(across, down)
		children.get_child(1):measure(max(room.width, w + 2 * across), h + 2 * down)
		children.get_child(1):set_position(0, 0)
		return max(room.width, w + 2 * across), h + 2 * down
	end }
end
-- The same for what stands in a bar.
local function in_bar(across)
	--: is(across, Number)
	--: returns(elements.LayoutManager)
	return { measure_intrinsic_widths = function(children)
		local narrow, width = children.get_child(2):measure_intrinsic_widths()
		return narrow + 2 * across, width + 2 * across
	end, place_children = function(children, room)
		local inner = children.get_child(2)
		local w, h = inner:measure(max(1, room.width - 2 * across), nil)
		local height, top = control_height.get_height_and_content_top(h)
		inner:set_position(across, top)
		children.get_child(1):measure(max(room.width, w + 2 * across), height)
		children.get_child(1):set_position(0, 0)
		return max(room.width, w + 2 * across), height
	end }
end
-- BRIEF: of a sign without text.
local BRIEF, CONTROL, SMALL, ENTRY, PANEL = in_bar(SEGMENT), in_bar(ACROSS), in_bar(7), around(6, 4), around(ACROSS, ACROSS)

-- Side by side, from the same top. Those that the width has no room for begin again at the side, below the others. BETWEEN: the space between two side by side, and BELOW: between those and the next below (logical pixels).
local BETWEEN, BELOW = 12, 10
local COLUMNS = { measure_intrinsic_widths = function(children)
	local narrow, width = 0, 0
	for i = 1, children.count do
		local _, b = children.get_child(i):measure_intrinsic_widths()
		narrow, width = max(narrow, b), width + b
	end
	return narrow, width + (children.count - 1) * BETWEEN
end, place_children = function(children, room)
	local x, y, height = 0, 0, 0
	for i = 1, children.count do
		local child = children.get_child(i)
		local _, width = child:measure_intrinsic_widths()
		if x > 0 and x + width > room.width then x, y, height = 0, y + height + BELOW, 0 end
		local _, h = child:measure(width, nil)
		child:set_position(room.is_right_to_left and room.width - x - width or x, y)
		x, height = x + width + BETWEEN, max(height, h)
	end
	return room.width, y + height
end } --: is(COLUMNS, elements.LayoutManager)
local ROW, BESIDE, PAIR, ROWS, PARTS = arranges.row(8, { [2] = 1 }), arranges.row(6), arranges.row(3), arranges.column(1), arranges.column(2)

-- A sign with this much space beside it, on the first child.
local function segment(beside)
	--: is(beside, Number)
	--: returns(elements.LayoutManager)
	local width, height, top = SIGN + 2 * beside, control_height.get_height_and_content_top(SIGN)
	return { measure_intrinsic_widths = function() return width, width end, place_children = function(children)
		children.get_child(2):measure(SIGN, SIGN)
		children.get_child(2):set_position(beside, top)
		children.get_child(1):measure(width, height)
		children.get_child(1):set_position(0, 0)
		return width, height
	end }
end
local ONE, OPENS, JOINED, WHOLE = segment(SEGMENT), segment(OPENER), arranges.row(0), around(0, 0)
-- A segment: marked if it's the set one, and otherwise only under the pointer. args: 1 if it's set, the roundness, its fill and line when set, the fill under the pointer, the color of the focus.
local function part_back(list, w, h, args, status)
	local r = max(0, (args[2] or 0) - 2)
	if args[1] == 1 then list:round_rect(2, 2, w - 4, h - 4, r, args[3], 1, args[4])
	elseif status.is_hovered then list:round_rect(2, 2, w - 4, h - 4, r, args[5]) end
	if status.is_focused and status.is_focused_by_keyboard then list:round_rect(2, 2, w - 4, h - 4, r, nil, 1.5, args[6]) end
end
--: is(part_back, elements.DrawFunction)

-- The group that stands as segments, if there is one and it can.
local function segmented(own, o)
	--: is(own, Chooser); is(o, Options)
	--: returns(Optional(Group))
	if (o.button_content or "icon") ~= "icon" then return nil end
	local room = o.room
	for _, group in ipairs(own.groups()) do
		if group.is_segmented and group.discriminator == "one" then
			local count = #group.choices
			if count < 2 or count > MOST_SEGMENTS or room and count * (SIGN + 2 * SEGMENT) + SIGN + 2 * OPENER > room then return nil end
			for _, choice in ipairs(group.choices) do if not signs.SIGNS[choice.sign or ""] then return nil end end
			return group
		end
	end
	return nil
end

local function segments(own, group, o)
	--: is(own, Chooser); is(group, Group); is(o, Options)
	--: returns(elements.Element)
	local colors, over, parts = o.colors, o.on_hint_changed, {} --: is(parts, List(elements.Element))
	local function hinted(is, hint)
		--: is(is, controls.ControlProperties); is(hint, String)
		--: returns(controls.ControlProperties)
		is.cursor_shape = "pointer"
		if over then
			is.on_pointer_enter = function() over(hint) end
			is.on_pointer_leave = function() over(nil) end
		end
		return is
	end
	for i, choice in ipairs(group.choices) do
		local id, hint = choice.id, choice.hint
		local is = hinted(behaviors.create_button_control({ name = choice.label, press = function() own.pick(id) end }), hint and choice.label .. " · " .. hint or choice.label)
		is.role, is.checked_state = "radio", tostring(choice.is_checked)
		parts[i] = { discriminator = "group", key = id, control = is, layout_manager = ONE, children = { { discriminator = "drawing", width = 0, height = 0, draw = part_back, draw_arguments = { choice.is_checked and 1 or 0, colors.corner_radius_px, colors.active, colors.active_line or colors.ink, colors.active, colors.ink } },
			sign(choice.sign or "", colors.ink, colors.text_halo) } }
	end
	local name = own.label .. " options"
	local opens = hinted(behaviors.create_button_control({ name = name, press = o.press }), name)
	opens.is_expanded = o.is_panel_open
	parts[#parts + 1] = { discriminator = "group", key = "open", control = opens, layout_manager = OPENS, children = { { discriminator = "drawing", width = 0, height = 0, draw = part_back, draw_arguments = { 0, colors.corner_radius_px, colors.active, colors.line, colors.active, colors.ink } }, sign("more_choices", colors.secondary_text_color, colors.text_halo) } }
	return { discriminator = "group", key = "segments", layout_manager = WHOLE, children = { { discriminator = "drawing", width = 0, height = 0, draw = sheet, draw_arguments = { colors.fill, colors.line, colors.corner_radius_px }, background_corner_radius = colors.corner_radius_px },
		{ discriminator = "group", key = "choices", control = { role = "radiogroup", name = group.label ~= "" and group.label or own.label }, layout_manager = JOINED, children = parts } } }
end

function M.button(own, o)
	--: is(own, Chooser); is(o, Options)
	--: returns(elements.Element)
	local colors, says, clear, shows, over = o.colors, own.get_value_text(), own.clear, o.button_content or "icon", o.on_hint_changed
	local args = { colors.fill, colors.line, colors.corner_radius_px, colors.active, colors.ink }
	local group = segmented(own, o)
	local shown = nil --: is(shown, Optional(elements.Element))
	if group then
		shown = segments(own, group, o)
	else
		local name = says and own.label .. ": " .. says or own.label
		local is = behaviors.create_button_control({ name = name, press = o.press }) --: is(is, controls.ControlProperties)
		is.is_expanded, is.cursor_shape = o.is_panel_open, "pointer"
		local color_now, named = own.color, shows ~= "label" and o.sign or nil --: is(named, Optional(String))
		-- What is set says more than the chooser's own sign, where each choice has one.
		for _, each in ipairs(own.groups()) do
			if each.is_segmented and shows ~= "label" then for _, choice in ipairs(each.choices) do if choice.is_checked and choice.sign then named = choice.sign end end end
		end
		local is_alone = own.is_brief == true and (color_now ~= nil or named ~= nil and shows == "icon")
		local content = {} --: is(content, List(elements.Element))
		if color_now then content[1] = sample_of(color_now(), colors) elseif named then content[1] = sign(named, is_alone and colors.ink or colors.secondary_text_color, colors.text_halo) end
		if not is_alone then content[#content + 1] = { discriminator = "text", text = says or own.label, style = o.person.get_text_style(LETTERS), color = colors.ink, text_halo = colors.text_halo } end
		if is_alone and over then
			is.on_pointer_enter = function() over(name) end
			is.on_pointer_leave = function() over(nil) end
		end
		shown = { discriminator = "group", key = "open", control = is, layout_manager = is_alone and BRIEF or CONTROL, children = { { discriminator = "drawing", width = 0, height = 0, draw = plate, draw_arguments = args, background_corner_radius = colors.corner_radius_px },
			{ discriminator = "group", layout_manager = BESIDE, children = content } } }
	end
	if not clear or not own.is_kept() then return shown end
	local away = behaviors.create_button_control({ name = "Remove " .. own.label:lower(), press = clear }) --: is(away, controls.ControlProperties)
	away.cursor_shape = "pointer"
	return { discriminator = "group", key = "both", layout_manager = PAIR, children = { shown, { discriminator = "group", key = "clear", control = away, layout_manager = SMALL, children = { { discriminator = "drawing", width = 0, height = 0, draw = plate, draw_arguments = args, background_corner_radius = colors.corner_radius_px }, sign("clear", colors.ink, colors.text_halo) } } } }
end

local function row_of(own, group, choice, o)
	--: is(own, Chooser); is(group, Group); is(choice, Choice); is(o, Options)
	--: returns(elements.Element)
	local colors = o.colors
	local is = behaviors.create_button_control({ name = choice.label, press = function()
		own.pick(choice.id)
		if group.discriminator == "do" then o.press() end
	end }) --: is(is, controls.ControlProperties)
	is.cursor_shape = "pointer"
	if group.discriminator ~= "do" then is.role, is.checked_state = group.discriminator == "one" and "radio" or "checkbox", tostring(choice.is_checked) end
	if group.discriminator == "any" then is.set_checked = function() own.pick(choice.id) end end
	local ink, halo = colors.ink, colors.text_halo
	if choice.is_destructive then ink, halo = colors.danger, colors.danger_halo end
	local before = choice.is_checked and (group.discriminator == "one" and "dot" or "tick") or "none"
	if group.discriminator == "do" then before = choice.sign or "none" end
	local children = { sign(before, ink, halo),
		{ discriminator = "text", text = choice.label, style = o.person.get_text_style(LETTERS), color = ink, text_halo = halo } } --: is(children, List(elements.Element))
	local note, color = choice.secondary_text, choice.color
	local mark = children[1]
	if color and mark then children[1] = { discriminator = "group", layout_manager = BESIDE, children = { mark, sample_of(color, colors) } } end
	if note then children[#children + 1] = { discriminator = "text", text = note, style = o.person.get_text_style(LETTERS - 2), color = colors.secondary_text_color, text_halo = colors.text_halo } end
	return { discriminator = "group", key = choice.id, control = is, layout_manager = ENTRY, children = { { discriminator = "drawing", width = 0, height = 0, draw = row_back, draw_arguments = { colors.corner_radius_px, colors.active, colors.ink } }, { discriminator = "group", layout_manager = ROW, children = children } } }
end

-- The thumb of a panel that scrolls: its width, the least it's long, and how far it is from the panel's edge (logical pixels).
local THUMB, LEAST_THUMB, THUMB_IN = 4, 24, 3
-- args: from where to where the content is visible, of 1, and the color.
local function thumb(list, w, h, args)
	local from, to = args[1] or 0, args[2] or 1
	if to - from >= 1 then return end
	local start, size = bars.compute_thumb_extent(from, to, h, LEAST_THUMB)
	list:round_rect(0, start, w, size, w / 2, args[3])
end
--: is(thumb, elements.DrawFunction)

-- A panel that is no larger than `most`. Its children: the sheet, the view with the content, and the thumb, which lies in the space beside the content.
local bounds = {} --: is(bounds, Map(String, elements.LayoutManager))
local function bounded(most)
	--: is(most, Most)
	--: returns(elements.LayoutManager)
	local sign = most.w .. " " .. most.h
	local known = bounds[sign]
	if known then return known end
	local new = { measure_intrinsic_widths = function(children)
		local narrow, width = children.get_child(2):measure_intrinsic_widths()
		return min(narrow + 2 * ACROSS, most.w), min(width + 2 * ACROSS, most.w)
	end, place_children = function(children, room)
		local inner, bar = children.get_child(2), children.get_child(3)
		local w, h = inner:measure(max(1, min(room.width, most.w) - 2 * ACROSS), max(1, most.h - 2 * ACROSS))
		inner:set_position(ACROSS, ACROSS)
		local width, height = w + 2 * ACROSS, h + 2 * ACROSS
		children.get_child(1):measure(width, height)
		children.get_child(1):set_position(0, 0)
		bar:measure(THUMB, h)
		bar:set_position(room.is_right_to_left and THUMB_IN or width - THUMB - THUMB_IN, ACROSS)
		return width, height
	end } --: is(new, elements.LayoutManager)
	bounds[sign] = new
	return new
end

function M.panel(own, o)
	--: is(own, Chooser); is(o, Options)
	--: returns(elements.Element)
	local colors, columns, children, field = o.colors, {}, {}, own.field
	--: is(columns, List(elements.Element)); is(children, List(elements.Element))
	if field then
		local style = o.person.get_text_style(LETTERS + 1)
		local ed = typing.wear(field, style)
		children[1] = { discriminator = "group", key = "text", layout_manager = ENTRY, children = { { discriminator = "drawing", width = 0, height = 0, draw = sheet, draw_arguments = { 0, colors.secondary_text_color, colors.corner_radius_px } },
			{ discriminator = "text", key = "field", text = field.edited_text:text(), style = style, color = colors.ink, text_halo = colors.text_halo, editor = ed, editor_revision = field:get_edit_revision(), selection_color = colors.selected_text_background_color, selection_outline_color = colors.marked_line, caret_color = colors.ink, control = typing.edit({ name = own.label, field = field }) } } }
	end
	local fills, fill = own.list_completions, own.fill
	local offered = field and fills and fill and fills() or {}
	if fill and #offered > 0 then
		local rows = {} --: is(rows, List(elements.Element))
		for i, choice in ipairs(offered) do
			local is = behaviors.create_button_control({ name = choice.secondary_text and choice.label .. ", " .. choice.secondary_text or choice.label, press = function() fill(choice.id) end }) --: is(is, controls.ControlProperties)
			is.role, is.cursor_shape = "option", "pointer"
			local children = { sign("none", colors.ink, colors.text_halo), { discriminator = "text", text = choice.label, style = o.person.get_text_style(LETTERS), color = colors.ink, text_halo = colors.text_halo } } --: is(children, List(elements.Element))
			local note = choice.secondary_text
			if note then children[#children + 1] = { discriminator = "text", text = note, style = o.person.get_text_style(LETTERS - 2), color = colors.secondary_text_color, text_halo = colors.text_halo } end
			rows[i] = { discriminator = "group", key = choice.id, control = is, layout_manager = ENTRY, children = { { discriminator = "drawing", width = 0, height = 0, draw = row_back, draw_arguments = { colors.corner_radius_px, colors.active, colors.ink } }, { discriminator = "group", layout_manager = ROW, children = children } } }
		end
		children[#children + 1] = { discriminator = "group", key = "fills", control = { role = "listbox", name = "Suggestions" }, layout_manager = ROWS, children = rows }
	end
	local groups = own.groups()
	for _, group in ipairs(groups) do
		-- A heading stands for what can be chosen below it: a group that has nothing now isn't there, whoever made it and why it's empty.
		if group.label == "" or #group.choices == 0 then continue end
		local rows = { { discriminator = "text", text = group.label, style = o.person.get_text_style(LETTERS - 2), color = colors.secondary_text_color, text_halo = colors.text_halo } } --: is(rows, List(elements.Element))
		for i, choice in ipairs(group.choices) do rows[i + 1] = row_of(own, group, choice, o) end
		columns[#columns + 1] = { discriminator = "group", key = group.label, control = { role = "group", name = group.label }, layout_manager = ROWS, children = rows }
	end
	if #columns > 0 then children[#children + 1] = { discriminator = "group", key = "columns", layout_manager = COLUMNS, children = columns } end
	for i, group in ipairs(groups) do
		if group.label ~= "" or #group.choices == 0 then continue end
		if #children > 0 then children[#children + 1] = { discriminator = "drawing", width = 0, height = 9, draw = line, draw_arguments = { colors.line } } end
		local rows = {} --: is(rows, List(elements.Element))
		for k, choice in ipairs(group.choices) do rows[k] = row_of(own, group, choice, o) end
		children[#children + 1] = { discriminator = "group", key = "group " .. i, control = { role = "group", name = own.label }, layout_manager = ROWS, children = rows }
	end
	local back = { discriminator = "drawing", width = 0, height = 0, draw = sheet, draw_arguments = { colors.fill, colors.line, colors.corner_radius_px * 1.5 }, background_corner_radius = colors.corner_radius_px * 1.5 } --: is(back, elements.Element)
	local all = { discriminator = "group", key = "all", layout_manager = PARTS, children = children } --: is(all, elements.Element)
	local most, bar = o.max_panel_size, o.bar
	if not most or not bar then return { discriminator = "group", key = "panel", layout_manager = PANEL, children = { back, all } } end
	local pale = colors.secondary_text_color
	local part = elements.create_part("bar", function()
		local from, to = bar:get_visible_range()
		return { discriminator = "drawing", width = THUMB, height = 0, draw = thumb, draw_arguments = { from, to, pale }, control = behaviors.create_scroll_bar_control({ name = own.label, scroll_bar_state = bar, min_thumb_length_px = LEAST_THUMB, on_track_press = function(at)
			bar:scroll_to_fraction(at)
			return true
		end }) }
	end)
	return { discriminator = "group", key = "panel", layout_manager = bounded(most), children = { back, elements.create_single_element_view(all, arranges.lines, bar, true), part } }
end

return M
