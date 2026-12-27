-- A compact control for settings with a few choices each, such as how a list is sorted and what it's filtered by: a button that says what is set, and a panel with the choices. It doesn't know
-- what is being sorted. A Way offers them as View.choosers, and the presentation decides where they are.
--
--   chooser.button(chooser, options), chooser.panel(chooser, options) -> elements. Options: person, colors (ui.marking's), is_open: whether the panel is shown; press(): the button was pressed, or something of a group "do"
--   Chooser: id, label: as of an action, such as "sort", "Sort"
--     says(): what is set now, such as "Size ↓" or "12 of 340 · images"; nil: nothing
--     is_kept(): the button is visible even when the pointer is elsewhere, because otherwise something about the content would be misleading, such as files missing
--     clear: sets it back to nothing; nil: that isn't possible now
--     color(): the color that is set, shown instead of its sign; 0: none. A Choice can have a color, too, which is shown beside its label
--     is_brief: its button only has a sign
--     field: text that is part of the setting. Its owner hears changes through ui.kept
--     groups(): the choices now. pick(id): one of them was pressed
--   Group: is: "one": exactly one choice is set. "any": any number. "do": actions.
--   Groups with a label stand side by side, the others below them
local arranges = require("ui.arrange")
local behaviors = require("ui.behaviors")
local controls = require("ui.control")
local elements = require("ui.elements")
local fields = require("ui.field")
local markings = require("ui.marking")
local typing = require("ui.typing")

local M = {}

local floor, max = math.floor, math.max

--: Choice = { is_destructive = Optional(Boolean), color = Optional(Number), id = String, label = String, note = Optional(String), is_on = Boolean }
--: Group = { label = String, is = OneOf("one", "any", "do"), choices = List(Choice) }
--: Chooser = { color = Optional(Function({}, { Number })), id = String, label = String, says = Function({}, { Optional(String) }), is_kept = Function({}, { Boolean }), clear = Optional(Function({}, {})), is_brief = Optional(Boolean), field = Optional(fields.Field), groups = Function({}, { List(Group) }), pick = Function({ String }, {}) }
--: Options = { person = elements.Person, colors = markings.Colors, is_open = Boolean, press = Function({}, {}) }

-- Logical pixels: the size of the letters, the space around a control, and the size of the signs.
local LETTERS, ACROSS, DOWN, SIGN = 14, 10, 5, 14

local function plate(list, w, h, args, status)
	list:round_rect(0, 0, w, h, args[3] or 0, status.hovered and args[4] or args[1], 1, args[2])
	if status.focused and status.by_key then list:round_rect(2, 2, w - 4, h - 4, max(0, (args[3] or 0) - 2), nil, 1.5, args[5]) end
end
--: is(plate, elements.Draw)
local function sheet(list, w, h, args) list:round_rect(0, 0, w, h, args[3] or 0, args[1], 1, args[2]) end
--: is(sheet, elements.Draw)
local function row_back(list, w, h, args, status)
	if status.hovered then list:round_rect(0, 0, w, h, args[1] or 0, args[2]) end
	if status.focused and status.by_key then list:round_rect(1, 1, w - 2, h - 2, args[1] or 0, nil, 1.5, args[3]) end
end
--: is(row_back, elements.Draw)
local function line(list, w, h, args) list:fill(0, floor(h / 2), w, 1, args[1] or 0) end
--: is(line, elements.Draw)

-- args: the color, and the color of the outline or 0.
local function sign_of(strokes)
	--: is(strokes, List(List(Number)))
	return function(list, _, _, args)
		local color, outline = args[1] or 0, args[2] or 0
		if outline ~= 0 then for _, one in ipairs(strokes) do list:stroke(one, 4, outline) end end
		for _, one in ipairs(strokes) do list:stroke(one, 1.6, color) end
	end
end
--: is_function(sign_of, { List(List(Number)) }, { elements.Draw })
-- In a square of SIGN.
local SIGNS = {
	sort = sign_of({ { 4, 12, 4, 2, 1.5, 4.5 }, { 4, 2, 6.5, 4.5 }, { 10, 2, 10, 12, 7.5, 9.5 }, { 10, 12, 12.5, 9.5 } }),
	filter = sign_of({ { 1.5, 2.5, 12.5, 2.5, 8.5, 7.5, 8.5, 12, 5.5, 10.5, 5.5, 7.5, 1.5, 2.5 } }),
	clear = sign_of({ { 3, 3, 11, 11 }, { 11, 3, 3, 11 } }),
	tick = sign_of({ { 2, 7.5, 5.5, 11, 12, 3 } }),
	none = sign_of({}),
	dot = function(list, w, h, args)
		if (args[2] or 0) ~= 0 then list:round_rect(w / 2 - 4.5, h / 2 - 4.5, 9, 9, 4.5, args[2]) end
		list:round_rect(w / 2 - 3, h / 2 - 3, 6, 6, 3, args[1])
	end,
} --: is(SIGNS, Map(String, elements.Draw))
SIGNS.filter_rows = SIGNS.filter
SIGNS.more = sign_of({ { 1.5, 3, 12.5, 3 }, { 1.5, 7, 12.5, 7 }, { 1.5, 11, 12.5, 11 } })
SIGNS.layout = sign_of({ { 2, 3, 3.5, 3 }, { 6, 3, 12.5, 3 }, { 2, 7, 3.5, 7 }, { 6, 7, 12.5, 7 }, { 2, 11, 3.5, 11 }, { 6, 11, 12.5, 11 } })
SIGNS.speed = sign_of({ { 1.5, 10.5, 1.5, 7.5, 3, 4.5, 5.5, 3, 8.5, 3, 11, 4.5, 12.5, 7.5, 12.5, 10.5 }, { 7, 10, 9.5, 6.5 } })
SIGNS.stroke_size = sign_of({ { 1.5, 2.5, 12.5, 2.5 }, { 1.5, 6.5, 12.5, 6.5 }, { 1.5, 7, 12.5, 7 }, { 1.5, 10.5, 12.5, 10.5 }, { 1.5, 11.5, 12.5, 11.5 }, { 1.5, 12, 12.5, 12 } })
SIGNS.sound_track = sign_of({ { 1.5, 5.5, 3.5, 5.5, 6.5, 3, 6.5, 11, 3.5, 8.5, 1.5, 8.5, 1.5, 5.5 }, { 9, 5, 9.8, 7, 9, 9 }, { 11, 3.5, 12.5, 7, 11, 10.5 } })
SIGNS.subtitles = sign_of({ { 1.5, 3, 12.5, 3, 12.5, 11, 1.5, 11, 1.5, 3 }, { 3.5, 8.5, 6, 8.5 }, { 8, 8.5, 10.5, 8.5 } })
local function sign(name, colors, color)
	--: is(name, String); is(colors, markings.Colors); is(color, Number)
	return { kind = "drawing", w = SIGN, h = SIGN, draw = SIGNS[name] or line, args = { color, colors.halo and colors.halo.color or 0 } }
end
--: is_function(sign, { String, markings.Colors, Number }, { elements.Element })

-- A round sample. args: the color, the line around it, and that around the line. Half of a color that can be seen through is shown without that; none is crossed out.
local function sample(list, w, h, args)
	local r, color, edge, halo = SIGN / 2, args[1] or 0, args[2] or 0, args[3] or 0
	local x, y = w / 2 - r, h / 2 - r
	if halo ~= 0 then list:round_rect(x - 1, y - 1, 2 * r + 2, 2 * r + 2, r + 1, nil, 1, halo) end
	if color >= 2 ^ 24 then
		list:round_rect(x, y, 2 * r, 2 * r, r, color)
		if color < 255 * 2 ^ 24 then list:shape({ x = x, y = y, w = r, h = 2 * r, corners = { r, r, 0, 0, 0, 0, r, r } }, color % 2 ^ 24 + 255 * 2 ^ 24) end
	end
	list:round_rect(x, y, 2 * r, 2 * r, r, nil, 1, edge)
	if color < 2 ^ 24 then list:stroke({ x + 0.3 * r, y + 1.7 * r, x + 1.7 * r, y + 0.3 * r }, 1.5, edge) end
end
--: is(sample, elements.Draw)
local function sample_of(color, colors)
	--: is(color, Number); is(colors, markings.Colors)
	return { kind = "drawing", w = SIGN, h = SIGN, draw = sample, args = { color, colors.pale, colors.halo and colors.halo.color or 0 } }
end
--: is_function(sample_of, { Number, markings.Colors }, { elements.Element })

-- The second child, with room around it, on the first.
local function around(across, down)
	--: is(across, Number); is(down, Number)
	return { widths = function(children)
		local narrow, wide = children.at(2):widths()
		return narrow + 2 * across, wide + 2 * across
	end, place = function(children, room)
		local inner = children.at(2)
		local w, h = inner:measure(max(1, room.w - 2 * across), nil)
		inner:put(across, down)
		children.at(1):measure(max(room.w, w + 2 * across), h + 2 * down)
		children.at(1):put(0, 0)
		return max(room.w, w + 2 * across), h + 2 * down
	end }
end
--: is_function(around, { Number, Number }, { elements.Arrange })
-- Of a sign without text, as high as one with text.
local BRIEF = around(ACROSS - 2, DOWN + 3)
local CONTROL, SMALL, ENTRY, PANEL = around(ACROSS, DOWN), around(7, DOWN + 2), around(6, 4), around(ACROSS, ACROSS)

-- Side by side, from the same top.
local COLUMNS = { widths = function(children)
	local narrow, wide = 0, 0
	for i = 1, children.count do
		local a, b = children.at(i):widths()
		narrow, wide = narrow + a, wide + b
	end
	return narrow, wide + (children.count - 1) * 12
end, place = function(children, room)
	local x, high = 0, 0
	for i = 1, children.count do
		local child = children.at(i)
		local _, wide = child:widths()
		local _, h = child:measure(wide, nil)
		child:put(room.rtl and room.w - x - wide or x, 0)
		x, high = x + wide + 12, max(high, h)
	end
	return room.w, high
end } --: is(COLUMNS, elements.Arrange)
local ROW, BESIDE, PAIR, ROWS, PARTS = arranges.row(8, { [2] = 1 }), arranges.row(6), arranges.row(3), arranges.column(1), arranges.column(2)

function M.button(own, o)
	--: is(own, Chooser); is(o, Options)
	local colors, says, clear = o.colors, own.says(), own.clear
	local is = behaviors.button({ name = says and own.label .. ": " .. says or own.label, press = o.press }) --: is(is, controls.Is)
	is.expanded, is.cursor = o.is_open, "pointer"
	local args = { colors.fill, colors.line, colors.round, colors.active, colors.ink }
	local color_now = own.color
	local content = { color_now and sample_of(color_now(), colors) or sign(own.id, colors, own.is_brief and colors.ink or colors.pale) } --: is(content, List(elements.Element))
	if not own.is_brief then content[2] = { kind = "text", text = says or own.label, style = o.person.style(LETTERS), color = colors.ink, halo = colors.halo } end
	local shown = { kind = "group", key = "open", is = is, arrange = own.is_brief and BRIEF or CONTROL, children = { { kind = "drawing", w = 0, h = 0, draw = plate, args = args, ground = colors.round },
		{ kind = "group", arrange = BESIDE, children = content } } } --: is(shown, elements.Element)
	if not clear or not own.is_kept() then return shown end
	local away = behaviors.button({ name = "Remove " .. own.label:lower(), press = clear }) --: is(away, controls.Is)
	away.cursor = "pointer"
	return { kind = "group", key = "both", arrange = PAIR, children = { shown, { kind = "group", key = "clear", is = away, arrange = SMALL, children = { { kind = "drawing", w = 0, h = 0, draw = plate, args = args, ground = colors.round }, sign("clear", colors, colors.ink) } } } }
end
--: is_function(M.button, { Chooser, Options }, { elements.Element })

local function row_of(own, group, one, o)
	--: is(own, Chooser); is(group, Group); is(one, Choice); is(o, Options)
	local colors = o.colors
	local is = behaviors.button({ name = one.label, press = function()
		own.pick(one.id)
		if group.is == "do" then o.press() end
	end }) --: is(is, controls.Is)
	is.cursor = "pointer"
	if group.is ~= "do" then is.role, is.checked = group.is == "one" and "radio" or "checkbox", tostring(one.is_on) end
	if group.is == "any" then is.set = function() own.pick(one.id) end end
	local children = { sign(one.is_on and (group.is == "one" and "dot" or "tick") or "none", colors, colors.ink),
		{ kind = "text", text = one.label, style = o.person.style(LETTERS), color = one.is_destructive and colors.danger or colors.ink, halo = one.is_destructive and colors.danger_halo or colors.halo } } --: is(children, List(elements.Element))
	local note, color = one.note, one.color
	local mark = children[1]
	if color and mark then children[1] = { kind = "group", arrange = BESIDE, children = { mark, sample_of(color, colors) } } end
	if note then children[#children + 1] = { kind = "text", text = note, style = o.person.style(LETTERS - 2), color = colors.pale, halo = colors.halo } end
	return { kind = "group", key = one.id, is = is, arrange = ENTRY, children = { { kind = "drawing", w = 0, h = 0, draw = row_back, args = { colors.round, colors.active, colors.ink } }, { kind = "group", arrange = ROW, children = children } } }
end
--: is_function(row_of, { Chooser, Group, Choice, Options }, { elements.Element })

function M.panel(own, o)
	--: is(own, Chooser); is(o, Options)
	local colors, columns, children, field = o.colors, {}, {}, own.field
	--: is(columns, List(elements.Element)); is(children, List(elements.Element))
	if field then
		local style = o.person.style(LETTERS + 1)
		local ed = typing.wear(field, style)
		children[1] = { kind = "group", key = "text", arrange = ENTRY, children = { { kind = "drawing", w = 0, h = 0, draw = sheet, args = { 0, colors.pale, colors.round } },
			{ kind = "text", key = "field", text = field.on:text(), style = style, color = colors.ink, halo = colors.halo, editor = ed, stamp = field:shown(), selection = colors.marked, selection_line = colors.marked_line, caret = colors.ink, is = typing.edit({ name = own.label, field = field }) } } }
	end
	local groups = own.groups()
	for _, group in ipairs(groups) do
		if group.label == "" then continue end
		local rows = { { kind = "text", text = group.label, style = o.person.style(LETTERS - 2), color = colors.pale, halo = colors.halo } } --: is(rows, List(elements.Element))
		for i, one in ipairs(group.choices) do rows[i + 1] = row_of(own, group, one, o) end
		columns[#columns + 1] = { kind = "group", key = group.label, is = { role = "group", name = group.label }, arrange = ROWS, children = rows }
	end
	if #columns > 0 then children[#children + 1] = { kind = "group", key = "columns", arrange = COLUMNS, children = columns } end
	for i, group in ipairs(groups) do
		if group.label ~= "" then continue end
		if #children > 0 then children[#children + 1] = { kind = "drawing", w = 0, h = 9, draw = line, args = { colors.line } } end
		local rows = {} --: is(rows, List(elements.Element))
		for k, one in ipairs(group.choices) do rows[k] = row_of(own, group, one, o) end
		children[#children + 1] = { kind = "group", key = "group " .. i, is = { role = "group", name = own.label }, arrange = ROWS, children = rows }
	end
	return { kind = "group", key = "panel", arrange = PANEL, children = { { kind = "drawing", w = 0, h = 0, draw = sheet, args = { colors.fill, colors.line, colors.round * 1.5 }, ground = colors.round * 1.5 }, { kind = "group", key = "all", arrange = PARTS, children = children } } }
end
--: is_function(M.panel, { Chooser, Options }, { elements.Element })

return M
