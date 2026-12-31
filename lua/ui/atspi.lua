-- Provides the accessible content of UIs (ui.meaning) over AT-SPI: the protocol of screen readers on Linux, on a separate D-Bus. The interfaces
-- are described in at-spi2-core's xml/; the mapping of roles and states follows the W3C's Core Accessibility API Mappings.
--
--   atspi.new(conn, name) -> reader. conn: input.dbus' connection to the accessibility bus; name: the program's
--   reader:add(ui, title): adds a window; reader:remove(ui)
--   reader:sync(): has to be called after possible changes; sends events for them if somebody listens
--   reader:close()
--
-- Requests can arrive at any time while a window is idle, and are answered on demand. sync only
-- checks what has been requested before, to send events when it changes.
local bars = require("ui.bar")
local changes = require("object_store.change_tracking")
local dbus = require("input.dbus")
local edits = require("text.edit")
local editor = require("text.editor")
local controls = require("ui.control")
local fields = require("ui.text_field")
local meanings = require("ui.meaning")
local segment = require("unicode.segment")
local tree = require("ui.element_tree")
local typing = require("ui.text_field_renderer")
local pieces = require("text.piece_tree")
local utf8 = require("unicode.utf8")
local v = require("input.dbus_value")

local M = {}

local floor, max, min = math.floor, math.max, math.min

local BASE = "/org/a11y/atspi/accessible/"
local ROOT, NULL, CACHE = BASE .. "root", "/org/a11y/atspi/null", "/org/a11y/atspi/cache"
local REGISTRY, REGISTRY_PATH = "org.a11y.atspi.Registry", "/org/a11y/atspi/registry"
local SPI, PROPERTIES = "org.a11y.atspi.", "org.freedesktop.DBus.Properties"

-- For each ARIA role: the number in AtspiRole, and its name.
--: Role = { number = Number, name = String }
local ROLES = {
	alert = { number = 2, name = "alert" }, status = { number = 54, name = "status bar" }, alertdialog = { number = 16, name = "dialog" }, application = { number = 78, name = "embedded" },
	button = { number = 43, name = "button" }, checkbox = { number = 7, name = "check box" },
	columnheader = { number = 57, name = "table column header" }, combobox = { number = 11, name = "combo box" }, dialog = { number = 16, name = "dialog" },
	cell = { number = 56, name = "table cell" }, grid = { number = 55, name = "table" },
	treegrid = { number = 66, name = "tree table" },
	gridcell = { number = 56, name = "table cell" }, row = { number = 90, name = "table row" },
	table = { number = 55, name = "table" }, group = { number = 39, name = "panel" }, heading = { number = 83, name = "heading" }, img = { number = 27, name = "image" },
	listbox = { number = 98, name = "list box" }, menu = { number = 33, name = "menu" }, meter = { number = 103, name = "level bar" },
	menuitem = { number = 35, name = "menu item" }, menuitemcheckbox = { number = 8, name = "check menu item" },
	menuitemradio = { number = 45, name = "radio menu item" }, option = { number = 32, name = "list item" },
	password = { number = 40, name = "password text" }, radio = { number = 44, name = "radio button" }, radiogroup = { number = 39, name = "panel" },
	link = { number = 88, name = "link" }, deletion = { number = 125, name = "content deletion" }, insertion = { number = 126, name = "content insertion" },
	progressbar = { number = 42, name = "progress bar" }, scrollbar = { number = 48, name = "scroll bar" }, separator = { number = 50, name = "separator" },
	terminal = { number = 60, name = "terminal" }, slider = { number = 51, name = "slider" }, text = { number = 29, name = "label" }, textbox = { number = 79, name = "entry" },
	["title bar"] = { number = 104, name = "title bar" }, window = { number = 23, name = "frame" },
}
--: is(ROLES, Map(String, Role))
local UNKNOWN = { number = 67, name = "unknown" }
-- The roles whose `value` is a number from 0 to 1 that nobody sets.
local VALUED = { progressbar = true, meter = true } --: is(VALUED, Set(String))
--: is(UNKNOWN, Role)

-- Bits of AtspiStateType.
local ACTIVE, CHECKED, COLLAPSED, EDITABLE, ENABLED, EXPANDABLE, EXPANDED = 1, 4, 5, 7, 8, 9, 10
local FOCUSABLE, FOCUSED, HORIZONTAL, MODAL, MULTI_LINE, MULTISELECTABLE, SELECTABLE, SELECTED = 11, 12, 14, 16, 17, 18, 22, 23
local SENSITIVE, SHOWING, SINGLE_LINE, VERTICAL, VISIBLE, MANAGES, INDETERMINATE = 24, 25, 26, 29, 30, 31, 32
local SELECTABLE_TEXT, CHECKABLE, HAS_POPUP, READ_ONLY = 38, 41, 42, 43
-- The states whose changes are sent as events.
local TOLD = { [CHECKED] = "checked", [ENABLED] = "enabled", [EXPANDED] = "expanded", [SELECTED] = "selected",
	[SENSITIVE] = "sensitive", [SHOWING] = "showing", [INDETERMINATE] = "indeterminate" }
--: is(TOLD, Map(Number, String))

--: States = Map(Number, Boolean)
-- What was last reported about something: name, states and children; nil if it hasn't been requested.
--: Known = { name = String, value = Optional(String), states = States, children = Optional(List(String)), count = Number }
-- content: of the focused field; caret and the other end of the selection are counted in code points.
--: Typed = { id = String, content = pieces.PieceTree, caret = Number, anchor = Number }
-- The cached selection of the view id, because clients request the selected items one by one, and there can be 100,000.
-- told: whether it has changed since.
--: Chosen = { id = String, keys = List(String), reader = changes.ChangeReader, told = Boolean }
--: Window = {
--:   number = Number, ui = tree.UI, title = String, meaning = meanings.Meaning, known = Map(String, Known), focus = Optional(String),
--:   active = Boolean, typed = Optional(Typed), chosen = Optional(Chosen), said = Map(String, String),
--: }
--: Object = { window = Window, id = String, about = meanings.About }
--: Values = List(v.Value)
--: Answered = { String, Values }

local Reader = {}
Reader.__index = Reader

-- Object paths -------------------------------------------------------------------------------

local function path_of(window, id)
	--: is(window, Window)
	--: is(id, String)
	--: returns(String)
	if id == "" then return BASE .. window.number end
	return BASE .. window.number .. "/" .. id:gsub("[^A-Za-z0-9]", function(c) return ("_%02x"):format(c:byte() or 0) end)
end

local function object_at(self, path)
	--: is(self, Reader)
	--: is(path, String)
	--: returns(Optional(Object))
	if path:sub(1, #BASE) ~= BASE then return nil end
	local number, rest = path:sub(#BASE + 1):match("^(%d+)/?([A-Za-z0-9_]*)$")
	local window = number and self.windows[tonumber(number) or 0]
	if not window or not rest then return nil end
	-- So that a client that has just selected something sees the result.
	window.ui:update()
	local id = rest:gsub("_(%x%x)", function(code) return string.char(tonumber(code, 16) or 0) end)
	local about = window.meaning:about(id)
	return about and { window = window, id = id, about = about }
end

local function reference(self, path)
	--: is(self, Reader)
	--: is(path, Optional(String))
	--: returns(v.Items)
	return v.items({ v.text(path and self.conn.name or ""), v.text(path or NULL) })
end

local function role_of(is)
	--: is(is, controls.ControlProperties)
	--: returns(Role)
	if is.text_field and is.text_field.edited_text.password then return ROLES.password or UNKNOWN end
	return ROLES[is.role] or UNKNOWN
end

local function name_of(object)
	--: is(object, Object)
	--: returns(String)
	if object.id == "" then return object.window.title end
	return object.about.is.name or ""
end

-- Whether it's an item of a list or table.
local function is_item(is)
	--: is(is, controls.ControlProperties)
	--: returns(Boolean)
	return is.role == "option" or is.role == "row"
end

local function is_table(is)
	--: is(is, controls.ControlProperties)
	--: returns(Boolean)
	return is.role == "grid" or is.role == "treegrid" or is.role == "table"
end

local function is_cell(is)
	--: is(is, controls.ControlProperties)
	--: returns(Boolean)
	return is.role == "gridcell" or is.role == "cell"
end

local function states_of(object)
	--: is(object, Object)
	--: returns(States)
	local about, states = object.about, { [VISIBLE] = true }
	--: is(states, States)
	local is = about.is
	if not is.is_disabled then states[ENABLED], states[SENSITIVE] = true, true end
	if about.box then states[SHOWING] = true end
	if is.is_focusable or is_item(is) then states[FOCUSABLE] = true end
	if about.focused then states[FOCUSED] = true end
	if is_item(is) then states[SELECTABLE] = true end
	if is.is_selected then states[SELECTED] = true end
	if is.checked_state then states[CHECKABLE] = true end
	if is.checked_state == "true" then states[CHECKED] = true elseif is.checked_state == "mixed" then states[INDETERMINATE] = true end
	if is.is_expanded ~= nil then states[EXPANDABLE], states[is.is_expanded and EXPANDED or COLLAPSED] = true, true end
	if is.popup_role then states[HAS_POPUP] = true end
	if is.is_modal then states[MODAL] = true end
	if is.text_field then
		states[is.text_field.edited_text.can_change and EDITABLE or READ_ONLY], states[SELECTABLE_TEXT], states[is.text_field.edited_text.multiline and MULTI_LINE or SINGLE_LINE] = true, true, true
	end
	if about.many then states[MANAGES] = true end
	if is.item_selection and is.item_selection.is_multiple then states[MULTISELECTABLE] = true end
	if is.role == "scrollbar" then states[is.is_horizontal and HORIZONTAL or VERTICAL] = true end
	if object.id == "" and object.window.ui.tree_state.is_window_active then states[ACTIVE] = true end
	return states
end

-- Text ----------------------------------------------------------------------------------------

-- The displayed text of a field. AT-SPI counts in code points; count: how many it has.
--: Shown = { on = edits.Text, ed = editor.Editor, field = fields.Field, content = pieces.PieceTree, count = Number }

local function shown_of(object)
	--: is(object, Object)
	--: returns(Optional(Shown))
	local field = object.about.is.text_field
	if not field then return nil end
	local ed = typing.get_editor(field)
	local content = ed.edited_text.content
	return { on = ed.edited_text, ed = ed, field = field, content = content, count = pieces.points_before(content, content.bytes) }
end

local BULLET = "•"

-- The code point that starts at or before a byte offset, counted from 0.
local function point_of(shown, at)
	--: is(shown, Shown)
	--: is(at, Number)
	--: returns(Number)
	return pieces.points_before(shown.content, at)
end

local function byte_of(shown, point)
	--: is(shown, Shown); is(point, Number)
	--: returns(Number)
	return pieces.point_start(shown.content, point)
end

local function piece(shown, first, last)
	--: is(shown, Shown)
	--: is(first, Number)
	--: is(last, Number)
	--: returns(String)
	local count = shown.count
	if last < 0 then last = count end
	first, last = max(0, min(first, count)), max(0, min(last, count))
	if last <= first then return "" end
	if shown.on.password then return BULLET:rep(last - first) end
	return pieces.get_text_range(shown.content, byte_of(shown, first), byte_of(shown, last))
end

-- How many code points around it are looked at for a word: a paragraph can be as long as the whole text.
local AROUND = 2000

-- From the start of the word that contains a point to the start of the next one; words as in UAX #29.
local function word_at(shown, at, first, last)
	--: is(shown, Shown)
	--: is(at, Number)
	--: is(first, Number)
	--: is(last, Number)
	--: returns(Number, Number)
	first, last = max(first, at - AROUND), min(last, at + AROUND)
	local points = utf8.decode(pieces.get_text_range(shown.content, byte_of(shown, first), byte_of(shown, last)))
	local breaks = segment.word_breaks(points)
	local from, to, began = first, last, true
	for i, point in ipairs(points) do
		if began and segment.wordlike(point) then
			if first + i - 1 > at then
				to = first + i - 1
				break
			end
			from = first + i - 1
		end
		began = breaks[i] == true
	end
	return from, to
end

-- How much is searched at once for the start of a line.
local BACK = 65536
-- The bytes of the line with the one at `at`, with its "\n".
local function paragraph_at(shown, at)
	--: is(shown, Shown); is(at, Number)
	--: returns(Number, Number)
	local content, before = shown.content, at
	local from = 0
	while before > 0 do
		local start = max(0, before - BACK)
		local ends = pieces.get_text_range(content, start, before):match(".*()\n")
		if ends then
			from = start + ends
			break
		end
		before = start
	end
	local ends = pieces.search(content, "\n", at)
	return from, ends and ends + 1 or content.bytes
end

-- unit: "char", "word", "line" or "paragraph"; -> the range of code points
local function unit_at(shown, at, unit)
	--: is(shown, Shown)
	--: is(at, Number)
	--: is(unit, String)
	--: returns(Number, Number)
	local count = shown.count
	at = max(0, min(at, count))
	if unit == "char" then return at, min(count, at + 1) end
	if shown.on.password then return 0, count end
	if unit == "line" then
		local tl, byte = shown.ed.tl, byte_of(shown, at)
		local line, after = tl:line_of(byte, "down"), tl:line_from(byte, "down", 1)
		return point_of(shown, line.start), after and point_of(shown, after.start) or count
	end
	local from, to = paragraph_at(shown, byte_of(shown, at))
	local first, last = point_of(shown, from), point_of(shown, to)
	if unit == "paragraph" then return first, last end
	return word_at(shown, at, first, last)
end

local GRANULARITY = { [0] = "char", [1] = "word", [2] = "paragraph", [3] = "line", [4] = "paragraph" }
--: is(GRANULARITY, Map(Number, String))
-- AtspiTextBoundaryType
local BOUNDARY = { [0] = "char", [1] = "word", [2] = "word", [3] = "paragraph", [4] = "paragraph", [5] = "line", [6] = "line" }
--: is(BOUNDARY, Map(Number, String))

local function select(shown, anchor, caret)
	--: is(shown, Shown)
	--: is(anchor, Number)
	--: is(caret, Number)
	--: returns(Boolean)
	shown.on:select(byte_of(shown, anchor), byte_of(shown, caret), nil)
	shown.field:record_change()
	return true
end

-- Answers -------------------------------------------------------------------------------------

local function number_at(args, i)
	--: is(args, Values)
	--: is(i, Number)
	--: returns(Number)
	return v.as_number(args[i]) or 0
end

-- sig: the D-Bus signature of the values.
local function answered(sig, values)
	--: is(sig, String)
	--: is(values, Values)
	--: returns(Answered)
	return { sig, values }
end

local function text(s)
	--: is(s, String)
	--: returns(Answered)
	return { "s", { v.text(s) } }
end
local function flag(b)
	--: is(b, Boolean)
	--: returns(Answered)
	return { "b", { v.flag(b) } }
end
local function numbers(sig, list)
	--: is(sig, String)
	--: is(list, List(Number))
	--: returns(Answered)
	local values = {}
	--: is(values, Values)
	for i, n in ipairs(list) do values[i] = v.number(floor(n + 0.5)) end
	return { sig, values }
end
local function strings(list)
	--: is(list, List(String))
	--: returns(Answered)
	local values = {}
	--: is(values, Values)
	for i, s in ipairs(list) do values[i] = v.text(s) end
	return { "as", { v.items(values) } }
end
local function pairs_of(map)
	--: is(map, Map(String, String))
	--: returns(v.Items)
	local values = {}
	--: is(values, Values)
	for key, value in pairs(map) do values[#values + 1] = v.items({ v.text(key), v.text(value) }) end
	return v.items(values)
end
local function part_of(shown, from, to)
	--: is(shown, Shown)
	--: is(from, Number)
	--: is(to, Number)
	--: returns(Answered)
	return { "sii", { v.text(piece(shown, from, to)), v.number(from), v.number(to) } }
end

local function interfaces_of(object)
	--: is(object, Object)
	--: returns(List(String))
	local is, list = object.about.is, { SPI .. "Accessible", SPI .. "Component" }
	if is.press then list[#list + 1] = SPI .. "Action" end
	if is.text_field then
		list[#list + 1] = SPI .. "Text"
		if is.text_field.edited_text.can_change then list[#list + 1] = SPI .. "EditableText" end
	end
	if is.wheel_scroll_bar or VALUED[is.role] then list[#list + 1] = SPI .. "Value" end
	if is.item_selection then list[#list + 1] = SPI .. "Selection" end
	if is_table(is) then list[#list + 1] = SPI .. "Table" end
	if is_cell(is) then list[#list + 1] = SPI .. "TableCell" end
	return list
end

-- Remembers that something was requested, so that sync reports its changes. Items that aren't created aren't checked again.
local function know(object)
	--: is(object, Object)
	--: returns(Optional(Known))
	local window, id = object.window, object.id
	local known = window.known[id]
	if known or id ~= "" and not window.ui.tree_state.nodes_by_path[id] then return known end
	known = { name = name_of(object), value = VALUED[object.about.is.role] and object.about.is.value_text or nil, states = states_of(object), children = nil, count = 0 }
	--: is(known, Known)
	window.known[id] = known
	return known
end

local function children_of(object)
	--: is(object, Object)
	--: returns(List(String))
	local list = {}
	--: is(list, List(String))
	for i = 1, object.about.count do list[#list + 1] = object.window.meaning:child(object.id, i) end
	return list
end

-- The maximum number of children per reply, since lists can have 100,000 items. The interface allows applications to refuse.
local MOST = 1000

local ACCESSIBLE = {
	GetRole = function(_, o) return numbers("u", { role_of(o.about.is).number }) end,
	GetRoleName = function(_, o) return text(role_of(o.about.is).name) end,
	GetLocalizedRoleName = function(_, o) return text(role_of(o.about.is).name) end,
	GetState = function(_, o)
		know(o)
		local low, high = 0, 0
		for bit in pairs(states_of(o)) do
			if bit < 32 then low = low + 2 ^ bit else high = high + 2 ^ (bit - 32) end
		end
		return answered("au", { v.items({ v.number(low), v.number(high) }) })
	end,
	GetAttributes = function(_, o)
		local attributes = { toolkit = "pdog" }
		--: is(attributes, Map(String, String))
		if o.about.is.role == "combobox" then
			attributes.valuetext = o.about.is.value_text or ""
		elseif is_item(o.about.is) then
			local above, index = o.window.meaning:parent(o.id)
			local about = above and o.window.meaning:about(above)
			attributes.posinset, attributes.setsize = tostring(index), tostring(about and about.count or 0)
			local level = o.about.is.tree_position
			if level then attributes.level, attributes.posinset, attributes.setsize = tostring(level.depth), tostring(level.sibling_index), tostring(level.sibling_count) end
		-- Without this, Orca reads every item of a list to count them.
		elseif o.about.many then attributes.setsize = tostring(o.about.count) end
		return answered("a{ss}", { pairs_of(attributes) })
	end,
	GetApplication = function(self) return answered("(so)", { reference(self, ROOT) }) end,
	GetInterfaces = function(_, o) return strings(interfaces_of(o)) end,
	GetRelationSet = function() return answered("a(ua(so))", { v.items({}) }) end,
	GetIndexInParent = function(_, o)
		local _, index = o.window.meaning:parent(o.id)
		return numbers("i", { o.id == "" and o.window.number - 1 or index - 1 })
	end,
	GetChildAtIndex = function(self, o, args)
		local id = o.window.meaning:child(o.id, number_at(args, 1) + 1)
		return answered("(so)", { reference(self, id and path_of(o.window, id)) })
	end,
	GetChildren = function(self, o)
		if o.about.count > MOST then return nil end
		local known, list, values = know(o), children_of(o), {}
		--: is(values, Values)
		if known then known.children, known.count = list, o.about.count end
		for i, id in ipairs(list) do values[i] = reference(self, path_of(o.window, id)) end
		return answered("a(so)", { v.items(values) })
	end,
}
--: is(ACCESSIBLE, Map(String, Function({ Reader, Object, Values }, { Optional(Answered) })))

-- Wayland doesn't reveal the position of windows, so all coordinates are relative to the window, or to the parent if requested (2).
local function origin(o, kind)
	--: is(o, Object)
	--: is(kind, Number)
	--: returns(Number, Number)
	local above = kind == 2 and o.window.meaning:parent(o.id) or nil
	local about = above and o.window.meaning:about(above)
	local box = about and about.box
	return box and box.x or 0, box and box.y or 0
end

local function extents(o, kind)
	--: is(o, Object)
	--: is(kind, Number)
	--: returns(List(Number))
	local box, x, y = o.about.box, origin(o, kind)
	if not box then return { 0, 0, 0, 0 } end
	return { box.x - x, box.y - y, box.width, box.height }
end

local COMPONENT = {
	GetExtents = function(_, o, args) return answered("(iiii)", { v.items(numbers("", extents(o, number_at(args, 1)))[2]) }) end,
	GetPosition = function(_, o, args)
		local e = extents(o, number_at(args, 1))
		return numbers("ii", { e[1] or 0, e[2] or 0 })
	end,
	GetSize = function(_, o)
		local e = extents(o, 0)
		return numbers("ii", { e[3] or 0, e[4] or 0 })
	end,
	Contains = function(_, o, args)
		local e, x, y = extents(o, number_at(args, 3)), number_at(args, 1), number_at(args, 2)
		local left, top = e[1] or 0, e[2] or 0
		return flag(x >= left and y >= top and x < left + (e[3] or 0) and y < top + (e[4] or 0))
	end,
	GetAccessibleAtPoint = function(self, o, args)
		local x, y = origin(o, number_at(args, 3))
		return answered("(so)", { reference(self, path_of(o.window, o.window.meaning:at(number_at(args, 1) + x, number_at(args, 2) + y))) })
	end,
	-- The layer of a window or of a widget in it (AtspiComponentLayer).
	GetLayer = function(_, o) return numbers("u", { o.id == "" and 7 or 3 }) end,
	GetMDIZOrder = function() return numbers("n", { 0 }) end,
	GetAlpha = function() return answered("d", { v.number(1) }) end,
	GrabFocus = function(_, o) return flag(o.window.meaning:take_focus(o.id)) end,
	ScrollTo = function(_, o) return flag(o.window.meaning:show(o.id)) end,
}
--: is(COMPONENT, Map(String, Function({ Reader, Object, Values }, { Optional(Answered) })))

local ACTION = {
	GetName = function() return text("click") end,
	GetLocalizedName = function() return text("click") end,
	GetDescription = function() return text("") end,
	GetKeyBinding = function() return text("") end,
	GetActions = function() return answered("a(sss)", { v.items({ v.items({ v.text("click"), v.text(""), v.text("") }) }) }) end,
	DoAction = function(_, o, args) return flag(number_at(args, 1) == 0 and o.window.meaning:press(o.id)) end,
}
--: is(ACTION, Map(String, Function({ Reader, Object, Values }, { Optional(Answered) })))

local function selected(shown)
	--: is(shown, Shown)
	--: returns(Number, Number)
	local anchor, caret = point_of(shown, shown.on.anchor), point_of(shown, shown.on.caret)
	return min(anchor, caret), max(anchor, caret)
end

-- The bounding box of the code points from first up to last, in the window; nil if the field isn't visible.
local function range_box(o, shown, first, last)
	--: is(o, Object)
	--: is(shown, Shown)
	--: is(first, Number)
	--: is(last, Number)
	--: returns(List(Number))
	local node = o.window.ui.tree_state.nodes_by_path[o.id]
	if not node or not o.about.box then return { 0, 0, 0, 0 } end
	local x0, y0, _, h0 = shown.ed.tl:caret_rect(byte_of(shown, first), "down")
	local x1, y1, _, h1 = shown.ed.tl:caret_rect(byte_of(shown, last), "up")
	if y1 ~= y0 then x0, x1 = 0, node.width end
	return { node.drawn_x - tree.get_hidden_start_width(node) + min(x0, x1), node.drawn_y + y0, math.abs(x1 - x0), y1 + h1 - y0 }
end

local TEXT = {
	GetText = function(_, s, args) return text(piece(s, number_at(args, 1), number_at(args, 2))) end,
	GetStringAtOffset = function(_, s, args)
		return part_of(s, unit_at(s, number_at(args, 1), GRANULARITY[number_at(args, 2)] or "char"))
	end,
	GetTextAtOffset = function(_, s, args)
		return part_of(s, unit_at(s, number_at(args, 1), BOUNDARY[number_at(args, 2)] or "char"))
	end,
	GetTextBeforeOffset = function(_, s, args)
		local unit = BOUNDARY[number_at(args, 2)] or "char"
		local from = unit_at(s, number_at(args, 1), unit)
		if from <= 0 then return part_of(s, 0, 0) end
		return part_of(s, unit_at(s, from - 1, unit))
	end,
	GetTextAfterOffset = function(_, s, args)
		local unit = BOUNDARY[number_at(args, 2)] or "char"
		local _, to = unit_at(s, number_at(args, 1), unit)
		if to >= s.count then return part_of(s, to, to) end
		return part_of(s, unit_at(s, to, unit))
	end,
	GetCharacterAtOffset = function(_, s, args)
		local at = number_at(args, 1)
		return numbers("i", { s.on.password and 0x2022 or at >= 0 and utf8.decode(piece(s, at, at + 1))[1] or 0 })
	end,
	SetCaretOffset = function(_, s, args) return flag(select(s, number_at(args, 1), number_at(args, 1))) end,
	GetNSelections = function(_, s) return numbers("i", { s.on.anchor ~= s.on.caret and 1 or 0 }) end,
	GetSelection = function(_, s) return numbers("ii", { selected(s) }) end,
	AddSelection = function(_, s, args) return flag(select(s, number_at(args, 1), number_at(args, 2))) end,
	SetSelection = function(_, s, args) return flag(select(s, number_at(args, 2), number_at(args, 3))) end,
	RemoveSelection = function(_, s)
		local caret = point_of(s, s.on.caret)
		return flag(select(s, caret, caret))
	end,
	GetAttributes = function(_, s) return answered("a{ss}ii", { pairs_of({}), v.number(0), v.number(s.count) }) end,
	GetAttributeRun = function(_, s) return answered("a{ss}ii", { pairs_of({}), v.number(0), v.number(s.count) }) end,
	GetAttributeValue = function() return text("") end,
	GetDefaultAttributes = function() return answered("a{ss}", { pairs_of({}) }) end,
	GetDefaultAttributeSet = function() return answered("a{ss}", { pairs_of({}) }) end,
	GetCharacterExtents = function(o, s, args)
		return numbers("iiii", range_box(o, s, number_at(args, 1), number_at(args, 1) + 1))
	end,
	GetRangeExtents = function(o, s, args) return numbers("iiii", range_box(o, s, number_at(args, 1), number_at(args, 2))) end,
	GetOffsetAtPoint = function(o, s, args)
		local node = o.window.ui.tree_state.nodes_by_path[o.id]
		if not node then return numbers("i", { -1 }) end
		return numbers("i", { point_of(s, (s.ed:position_at(number_at(args, 1) - node.drawn_x + tree.get_hidden_start_width(node), number_at(args, 2) - node.drawn_y))) })
	end,
	ScrollSubstringTo = function(o) return flag(o.window.meaning:show(o.id)) end,
}
--: is(TEXT, Map(String, Function({ Object, Shown, Values }, { Optional(Answered) })))

local function edited(shown)
	--: is(shown, Shown)
	--: returns(Answered)
	shown.field:record_change()
	return flag(true)
end

local EDITABLE_TEXT = {
	SetTextContents = function(_, s, args)
		if not s.on.can_change then return flag(false) end
		s.on:set_text(v.as_text(args[1]) or "")
		return edited(s)
	end,
	InsertText = function(_, s, args)
		if not s.on.can_change then return flag(false) end
		select(s, number_at(args, 1), number_at(args, 1))
		s.on:paste(v.as_text(args[2]) or "")
		return edited(s)
	end,
	DeleteText = function(_, s, args)
		if not s.on.can_change then return flag(false) end
		select(s, number_at(args, 1), number_at(args, 2))
		if s.on.anchor ~= s.on.caret then s.ed:delete(-1, "char") end
		return edited(s)
	end,
}
--: is(EDITABLE_TEXT, Map(String, Function({ Object, Shown, Values }, { Optional(Answered) })))

local function chosen_in(o)
	--: is(o, Object)
	--: returns(List(String))
	local window, choice = o.window, o.about.is.item_selection
	if not choice then return {} end
	local known = window.chosen
	if known and known.id == o.id and not known.reader.is_invalidated then return known.keys end
	if known then changes.forget(known.reader) end
	local reader = changes.reader(function() end)
	local keys = changes.track_reads(reader, function() return choice.list_selected_keys() end) or {}
	window.chosen = { id = o.id, keys = keys, reader = reader, told = false }
	return keys
end

-- Selects (on) or deselects the child at an index from 0.
local function choose_child(o, at, on)
	--: is(o, Object)
	--: is(at, Number)
	--: is(on, Boolean)
	--: returns(Answered)
	local choice, id = o.about.is.item_selection, o.window.meaning:child(o.id, at + 1)
	if not choice or not id then return flag(false) end
	local key, keys = tree.key_from_path_component(id:match("[^/]*$") or ""), {}
	--: is(keys, List(String))
	for _, one in ipairs((choice.is_multiple or not on) and choice.list_selected_keys() or {}) do
		if one ~= key then keys[#keys + 1] = one end
	end
	if on then keys[#keys + 1] = key end
	choice.set_selected_keys(keys)
	return flag(true)
end

local function key_id(o, key)
	--: is(o, Object)
	--: is(key, Optional(String))
	--: returns(Optional(String))
	return key and o.id .. "/" .. tree.path_component_from_key(key) or nil
end

local SELECTION = {
	GetSelectedChild = function(self, o, args)
		local id = key_id(o, chosen_in(o)[number_at(args, 1) + 1])
		return answered("(so)", { reference(self, id and path_of(o.window, id)) })
	end,
	SelectChild = function(_, o, args) return choose_child(o, number_at(args, 1), true) end,
	DeselectChild = function(_, o, args) return choose_child(o, number_at(args, 1), false) end,
	DeselectSelectedChild = function(_, o, args)
		local id = key_id(o, chosen_in(o)[number_at(args, 1) + 1])
		local _, index = o.window.meaning:parent(id or "")
		return choose_child(o, index - 1, false)
	end,
	IsChildSelected = function(_, o, args)
		local id = o.window.meaning:child(o.id, number_at(args, 1) + 1)
		local about = id and o.window.meaning:about(id)
		return flag(about ~= nil and about.is.is_selected == true)
	end,
	SelectAll = function(_, o)
		local choice, keys = o.about.is.item_selection, {}
		--: is(keys, List(String))
		if not choice or not choice.is_multiple then return flag(false) end
		for i = 1, o.about.count do
			local id = o.window.meaning:child(o.id, i)
			if id then keys[#keys + 1] = tree.key_from_path_component(id:match("[^/]*$") or "") end
		end
		choice.set_selected_keys(keys)
		return flag(true)
	end,
	ClearSelection = function(_, o)
		local choice = o.about.is.item_selection
		if choice then choice.set_selected_keys({}) end
		return flag(choice ~= nil)
	end,
}
--: is(SELECTION, Map(String, Function({ Reader, Object, Values }, { Optional(Answered) })))

-- Tables. Orca treats tables without this interface as layout only, and doesn't mention them. Each row is a child of the
-- table and contains its cells, but this interface numbers the cells as if they were children of the table. Only rows that are currently created
-- have cells.
local function cells_in(o, row)
	--: is(o, Object)
	--: is(row, String)
	--: returns(List(String))
	local meaning, found = o.window.meaning, {}
	--: is(found, List(String))
	local about = meaning:about(row)
	for i = 1, about and about.count or 0 do
		local id = meaning:child(row, i)
		local cell = id and meaning:about(id)
		-- A row can also contain a menu.
		if id and cell and is_cell(cell.is) then found[#found + 1] = id end
	end
	return found
end

local function columns_of(o)
	--: is(o, Object)
	--: returns(Number)
	local columns = o.about.is.column_names
	if columns and #columns > 0 then return #columns end
	local node = o.window.ui.tree_state.nodes_by_path[o.id]
	local row = node and node.children[1]
	return row and #cells_in(o, row.path) or 0
end

-- row and column: from 0.
local function cell_at(o, row, column)
	--: is(o, Object)
	--: is(row, Number)
	--: is(column, Number)
	--: returns(Optional(String))
	-- Cells that the table draws itself are its direct children.
	if o.about.is.table_cells then
		local count = columns_of(o)
		if row < 0 or column < 0 or column >= count then return nil end
		return (o.window.meaning:child(o.id, row * count + column + 1))
	end
	local id = o.window.meaning:child(o.id, row + 1)
	return id and cells_in(o, id)[column + 1]
end

-- For a cell: its table, row and column, the latter two from 0.
local function place_in_table(o)
	--: is(o, Object)
	--: returns(Optional(String), Number, Number)
	local meaning = o.window.meaning
	local row = meaning:parent(o.id)
	if not row then return nil, -1, -1 end
	local own, place = o.window.meaning:about(row)
	if own and own.is.table_cells then
		local count = #(own.is.column_names or {})
		local _, place = meaning:parent(o.id)
		return row, floor((place - 1) / max(1, count)), (place - 1) % max(1, count)
	end
	local above, index = meaning:parent(row)
	for i, id in ipairs(cells_in(o, row)) do
		if id == o.id then return above, index - 1, i - 1 end
	end
	return above, index - 1, -1
end

local function rows_chosen(o)
	--: is(o, Object)
	--: returns(List(Number))
	local rows = {}
	--: is(rows, List(Number))
	for _, key in ipairs(chosen_in(o)) do
		local _, index = o.window.meaning:parent(key_id(o, key) or "")
		rows[#rows + 1] = index - 1
	end
	return rows
end

-- The element with the header of a column in the table with this id. column: from 0.
local function header_of(o, id, column)
	--: is(o, Object)
	--: is(id, Optional(String))
	--: is(column, Number)
	--: returns(Optional(String))
	local about = id and o.window.meaning:about(id)
	local columns = about and about.is.column_names
	return id and columns and columns[column + 1] and path_of(o.window, id .. "#" .. ("%d"):format(column + 1)) or nil
end

local function none()
	--: returns(Optional(Answered))
	return text("")
end
local function one()
	--: returns(Optional(Answered))
	return numbers("i", { 1 })
end
local function no()
	--: returns(Optional(Answered))
	return flag(false)
end

local TABLE = {
	GetAccessibleAt = function(self, o, args)
		local id = cell_at(o, number_at(args, 1), number_at(args, 2))
		return answered("(so)", { reference(self, id and path_of(o.window, id)) })
	end,
	GetIndexAt = function(_, o, args) return numbers("i", { number_at(args, 1) * columns_of(o) + number_at(args, 2) }) end,
	GetRowAtIndex = function(_, o, args)
		local n = columns_of(o)
		return numbers("i", { n > 0 and math.floor(number_at(args, 1) / n) or -1 })
	end,
	GetColumnAtIndex = function(_, o, args)
		local n = columns_of(o)
		return numbers("i", { n > 0 and number_at(args, 1) % n or -1 })
	end,
	GetColumnDescription = function(_, o, args)
		local columns = o.about.is.column_names
		return text(columns and columns[number_at(args, 1) + 1] or "")
	end,
	GetRowDescription = none, GetRowExtentAt = one, GetColumnExtentAt = one,
	GetRowHeader = function(self) return answered("(so)", { reference(self, nil) }) end,
	GetColumnHeader = function(self, o, args) return answered("(so)", { reference(self, header_of(o, o.id, number_at(args, 1))) }) end,
	GetSelectedRows = function(_, o)
		local values = {}
		--: is(values, Values)
		for i, row in ipairs(rows_chosen(o)) do values[i] = v.number(row) end
		return answered("ai", { v.items(values) })
	end,
	GetSelectedColumns = function() return answered("ai", { v.items({}) }) end,
	IsRowSelected = SELECTION.IsChildSelected, IsColumnSelected = no, IsSelected = SELECTION.IsChildSelected,
	AddRowSelection = SELECTION.SelectChild, RemoveRowSelection = SELECTION.DeselectChild, AddColumnSelection = no, RemoveColumnSelection = no,
}
--: is(TABLE, Map(String, Function({ Reader, Object, Values }, { Optional(Answered) })))

local CELL = {
	GetRowColumnSpan = function(_, o)
		local _, row, column = place_in_table(o)
		return answered("biiii", { v.flag(row >= 0), v.number(row), v.number(column), v.number(1), v.number(1) })
	end,
	GetRowHeaderCells = function() return answered("a(so)", { v.items({}) }) end,
	GetColumnHeaderCells = function(self, o)
		local above, _, column = place_in_table(o)
		local header = header_of(o, above, column)
		local cells = { header and reference(self, header) or nil }
		--: is(cells, Values)
		return answered("a(so)", { v.items(cells) })
	end,
}
--: is(CELL, Map(String, Function({ Reader, Object, Values }, { Optional(Answered) })))

-- The value of a scroll bar, of a progress indicator or of a meter.
local function bar_value(is)
	--: is(is, controls.ControlProperties)
	--: returns(Number)
	local bar = is.wheel_scroll_bar
	if not bar then return tonumber(is.value_text or "") or 0 end
	local free = 1 - (bar.visible_end - bar.visible_start)
	return free > 0 and bar.visible_start / free or 0
end

-- The type and value of a property.
--: Property = { String, v.Value }
local function property(self, o, interface, name)
	--: is(self, Reader)
	--: is(o, Object)
	--: is(interface, String)
	--: is(name, String)
	--: returns(Optional(Property))
	local is, shown = o.about.is, shown_of(o)
	if interface == "Accessible" then
		if name == "Name" then
			know(o)
			return { "s", v.text(name_of(o)) }
		elseif name == "ChildCount" then
			local known = know(o)
			if known and not known.children then
				known.count = o.about.count
				if known.count <= MOST then known.children = children_of(o) end
			end
			return { "i", v.number(o.about.count) }
		elseif name == "Parent" then
			local above = o.window.meaning:parent(o.id)
			return { "(so)", reference(self, above and path_of(o.window, above) or ROOT) }
		elseif name == "AccessibleId" then return { "s", v.text(o.id) }
		elseif name == "Description" or name == "Locale" or name == "HelpText" then return { "s", v.text("") } end
	elseif interface == "Text" and shown then
		if name == "CharacterCount" then return { "i", v.number(shown.count) }
		elseif name == "CaretOffset" then return { "i", v.number(point_of(shown, shown.on.caret)) } end
	elseif interface == "Action" and name == "NActions" then
		return { "i", v.number(is.press and 1 or 0) }
	elseif interface == "Selection" and is.item_selection then
		if name == "NSelectedChildren" then return { "i", v.number(#chosen_in(o)) } end
	elseif interface == "Table" and is_table(is) then
		if name == "NRows" then
			local cells = is.table_cells
			return { "i", v.number(cells and (cells.count_rows() or -1) or o.about.count) }
		elseif name == "NColumns" then return { "i", v.number(columns_of(o)) }
		elseif name == "NSelectedRows" then return { "i", v.number(is.item_selection and #chosen_in(o) or 0) }
		elseif name == "NSelectedColumns" then return { "i", v.number(0) }
		elseif name == "Caption" or name == "Summary" then return { "(so)", reference(self, nil) } end
	elseif interface == "TableCell" and is_cell(is) then
		local above, row, column = place_in_table(o)
		if name == "Position" then return { "(ii)", v.items({ v.number(row), v.number(column) }) }
		elseif name == "RowSpan" or name == "ColumnSpan" then return { "i", v.number(1) }
		elseif name == "Table" then return { "(so)", reference(self, above and path_of(o.window, above)) } end
	elseif interface == "Value" and (is.wheel_scroll_bar or VALUED[is.role]) then
		if name == "MinimumValue" or name == "MinimumIncrement" then return { "d", v.number(0) }
		elseif name == "MaximumValue" then return { "d", v.number(1) }
		elseif name == "CurrentValue" then return { "d", v.number(bar_value(is)) }
		elseif name == "Text" then return { "s", v.text("") } end
	end
	if name == "version" then return { "u", v.number(1) } end
	return nil
end

local NAMES = { Accessible = { "Name", "Description", "Parent", "ChildCount", "Locale", "AccessibleId", "HelpText" },
	Text = { "CharacterCount", "CaretOffset" }, Action = { "NActions" }, Selection = { "NSelectedChildren" },
	Table = { "NRows", "NColumns", "NSelectedRows", "NSelectedColumns", "Caption", "Summary" },
	TableCell = { "Position", "RowSpan", "ColumnSpan", "Table" },
	Value = { "MinimumValue", "MaximumValue", "MinimumIncrement", "CurrentValue", "Text" } }
--: is(NAMES, Map(String, List(String)))

local function variants(names, get)
	--: is(names, List(String))
	--: is(get, Function({ String }, { Optional(Property) }))
	--: returns(Answered)
	local values = {}
	--: is(values, Values)
	for _, name in ipairs(names) do
		local found = get(name)
		if found then values[#values + 1] = v.items({ v.text(name), v.variant(found[1], found[2]) }) end
	end
	return answered("a{sv}", { v.items(values) })
end

-- The root is the program itself, with its windows as children.
local function root_property(self, interface, name)
	--: is(self, Reader)
	--: is(interface, String)
	--: is(name, String)
	--: returns(Optional(Property))
	if interface == "Application" then
		if name == "ToolkitName" then return { "s", v.text("pdog") }
		elseif name == "Version" or name == "ToolkitVersion" then return { "s", v.text("1") }
		elseif name == "AtspiVersion" then return { "s", v.text("2.1") }
		elseif name == "InterfaceVersion" then return { "u", v.number(1) }
		elseif name == "Id" then return { "i", v.number(self.number) } end
	elseif name == "Name" then return { "s", v.text(self.name) }
	elseif name == "ChildCount" then return { "i", v.number(#self.order) }
	elseif name == "Parent" then return { "(so)", self.desktop or reference(self, nil) }
	elseif name == "Description" or name == "Locale" or name == "AccessibleId" or name == "HelpText" then
		return { "s", v.text("") }
	end
	if name == "version" then return { "u", v.number(1) } end
	return nil
end

local function root_method(self, member, args)
	--: is(self, Reader)
	--: is(member, String)
	--: is(args, Values)
	--: returns(Optional(Answered))
	local children = {}
	--: is(children, Values)
	for i, window in ipairs(self.order) do children[i] = reference(self, path_of(window, "")) end
	if member == "GetRole" then return numbers("u", { 75 })
	elseif member == "GetRoleName" or member == "GetLocalizedRoleName" then return text("application")
	elseif member == "GetChildren" then return answered("a(so)", { v.items(children) })
	elseif member == "GetChildAtIndex" then return answered("(so)", { children[number_at(args, 1) + 1] or reference(self, nil) })
	elseif member == "GetIndexInParent" then return numbers("i", { -1 })
	elseif member == "GetState" then return answered("au", { v.items({ v.number(0), v.number(0) }) })
	elseif member == "GetAttributes" then return answered("a{ss}", { pairs_of({ toolkit = "pdog" }) })
	elseif member == "GetApplication" then return answered("(so)", { reference(self, ROOT) })
	elseif member == "GetInterfaces" then return strings({ SPI .. "Accessible", SPI .. "Application" })
	elseif member == "GetRelationSet" then return answered("a(ua(so))", { v.items({}) })
	elseif member == "GetLocale" then return text("") end
	return nil
end

local function error_answer(name, error_message)
	--: is(name, String)
	--: is(error_message, String)
	--: returns(dbus.MethodReply)
	return { signature = "s", body = { v.text(error_message) }, error = "org.freedesktop.DBus.Error." .. name }
end

local function method(self, o, interface, member, args)
	--: is(self, Reader)
	--: is(o, Object)
	--: is(interface, String)
	--: is(member, String)
	--: is(args, Values)
	--: returns(Optional(Answered))
	local plain = interface == "Accessible" and ACCESSIBLE[member] or interface == "Component" and COMPONENT[member]
		or interface == "Action" and o.about.is.press and ACTION[member]
		or interface == "Selection" and o.about.is.item_selection and SELECTION[member]
		or interface == "Table" and is_table(o.about.is) and TABLE[member]
		or interface == "TableCell" and is_cell(o.about.is) and CELL[member] or nil
	if plain then return plain(self, o, args) end
	local shown = shown_of(o)
	local on_text = interface == "Text" and TEXT[member] or interface == "EditableText" and EDITABLE_TEXT[member] or nil
	if shown and on_text then return on_text(o, shown, args) end
	return nil
end

local function serve(self, call)
	--: is(self, Reader)
	--: is(call, dbus.Call)
	--: returns(dbus.MethodReply)
	local path, member, args = call.path, call.member, call.body
	local of = call.interface or ""
	if member == "Introspect" then return { signature = "s", body = { v.text("<node/>") } } end
	if path == CACHE and member == "GetItems" then
		-- An empty cache: clients request objects when they need them, because there can be any number.
		return { signature = "a((so)(so)(so)iiassusau)", body = { v.items({}) } }
	end
	local o, is_root = nil, path == ROOT
	--: is(o, Optional(Object))
	if not is_root then
		o = object_at(self, path)
		if not o then return error_answer("UnknownObject", "there is nothing at " .. path) end
	end
	local function get(interface, name)
		--: is(interface, String)
		--: is(name, String)
		--: returns(Optional(Property))
		interface = interface:gsub("^org%.a11y%.atspi%.", "")
		if o then return property(self, o, interface, name) end
		return root_property(self, interface, name)
	end
	local answered = nil
	--: is(answered, Optional(Answered))
	if of == PROPERTIES then
		local interface, name = v.as_text(args[1]) or "", v.as_text(args[2]) or ""
		if member == "Get" then
			local found = get(interface, name)
			answered = found and { "v", { v.variant(found[1], found[2]) } }
		elseif member == "GetAll" then
			answered = variants(NAMES[interface:gsub("^org%.a11y%.atspi%.", "")] or {}, function(one) return get(interface, one) end)
		elseif member == "Set" then
			local value = v.as_number(v.as_variant(args[3]))
			local bar = o and o.about.is.wheel_scroll_bar
			if is_root and name == "Id" and value then
				self.number = value
				answered = { "", {} }
			elseif bar and name == "CurrentValue" and value then
				bar:scroll_to_fraction(value * (1 - (bar.visible_end - bar.visible_start)))
				answered = { "", {} }
			end
		end
	elseif o then
		answered = method(self, o, of:gsub("^org%.a11y%.atspi%.", ""), member, args)
	else
		answered = root_method(self, member, args)
	end
	if not answered then return error_answer("UnknownMethod", of .. "." .. member .. " isn't there") end
	return { signature = answered[1], body = answered[2] }
end

-- Events --------------------------------------------------------------------------------------

local function emit(self, window, id, class, member, what, one, two, value)
	--: is(self, Reader)
	--: is(window, Window)
	--: is(id, String)
	--: is(class, String)
	--: is(member, String)
	--: is(what, String)
	--: is(one, Number)
	--: is(two, Number)
	--: is(value, Optional(v.Variant))
	--: returns()
	self.conn:signal(path_of(window, id), SPI .. "Event." .. class, member, "siiva{sv}", { v.text(what), v.number(one), v.number(two),
		value or v.variant("s", v.text("")), v.items({}) })
end

local function object_event(self, window, id, member, what, one, value)
	--: is(self, Reader)
	--: is(window, Window)
	--: is(id, String)
	--: is(member, String)
	--: is(what, String)
	--: is(one, Number)
	--: is(value, Optional(v.Variant))
	--: returns()
	emit(self, window, id, "Object", member, what, one, 0, value)
end

-- Sends events for everything that has changed about a requested object.
local function tell(self, window, id, known)
	--: is(self, Reader)
	--: is(window, Window)
	--: is(id, String)
	--: is(known, Known)
	--: returns()
	local about = window.meaning:about(id)
	if not about or id ~= "" and not window.ui.tree_state.nodes_by_path[id] then
		window.known[id] = nil
		if not about then object_event(self, window, id, "StateChanged", "defunct", 1, nil) end
		return
	end
	local o = { window = window, id = id, about = about }
	--: is(o, Object)
	local name, states = name_of(o), states_of(o)
	if name ~= known.name then
		known.name = name
		object_event(self, window, id, "PropertyChange", "accessible-name", 0, v.variant("s", v.text(name)))
	end
	local value = VALUED[about.is.role] and about.is.value_text or nil
	if value ~= known.value then
		known.value = value
		object_event(self, window, id, "PropertyChange", "accessible-value", 0, v.variant("d", v.number(tonumber(value or "") or 0)))
	end
	for bit, called in pairs(TOLD) do
		if (states[bit] == true) ~= (known.states[bit] == true) then
			object_event(self, window, id, "StateChanged", called, states[bit] and 1 or 0, nil)
		end
	end
	known.states = states
	local before = known.children
	if not before then return end
	local now, there, was = about.count <= MOST and children_of(o) or nil, {}, {}
	--: is(there, Map(String, Boolean))
	--: is(was, Map(String, Boolean))
	for _, child in ipairs(now or {}) do there[child] = true end
	for i, child in ipairs(before) do
		was[child] = true
		if not there[child] then
			object_event(self, window, id, "ChildrenChanged", "remove", i - 1, v.variant("(so)", reference(self, path_of(window, child))))
		end
	end
	for i, child in ipairs(now or {}) do
		if not was[child] then
			object_event(self, window, id, "ChildrenChanged", "add", i - 1, v.variant("(so)", reference(self, path_of(window, child))))
		end
	end
	known.children = now
end

-- How many code points of a change are told: nobody listens to more, and there can be 100 MB.
local MOST_TOLD = 10000

local function tell_text(self, window, id)
	--: is(self, Reader)
	--: is(window, Window)
	--: is(id, Optional(String))
	--: returns()
	local about = id and window.meaning:about(id)
	local shown = id and about and shown_of({ window = window, id = id, about = about })
	if not id or not shown then
		window.typed = nil
		return
	end
	local now = { id = id, content = shown.content, caret = point_of(shown, shown.on.caret), anchor = point_of(shown, shown.on.anchor) }
	--: is(now, Typed)
	local before = window.typed
	window.typed = now
	if not before or before.id ~= id then return end
	local from, to, now_to = pieces.get_changed_range(before.content, now.content)
	local start = pieces.points_before(now.content, from)
	local function changed(what, content, last)
		--: is(what, String); is(content, pieces.PieceTree); is(last, Number)
		--: returns()
		local count = pieces.points_before(content, last) - start
		if count <= 0 then return end
		local text_ = shown.on.password and BULLET:rep(count) or pieces.get_text_range(content, from, min(last, pieces.point_start(content, start + MOST_TOLD)))
		emit(self, window, id, "Object", "TextChanged", what, start, count, v.variant("s", v.text(text_)))
	end
	changed("delete", before.content, to)
	changed("insert", now.content, now_to)
	if now.caret ~= before.caret then object_event(self, window, id, "TextCaretMoved", "", now.caret, nil) end
	local chosen, was = now.caret ~= now.anchor, before.caret ~= before.anchor
	if (chosen or was) and (now.caret ~= before.caret or now.anchor ~= before.anchor) then
		object_event(self, window, id, "TextSelectionChanged", "", 0, nil)
	end
end

-- AtspiLive: the priority with which messages in these roles are announced.
local SOON = { status = 1, alert = 2 }
--: is(SOON, Map(String, Number))

-- Status messages are announced regardless of the focus.
local function announce(self, window)
	--: is(self, Reader)
	--: is(window, Window)
	--: returns()
	local said = {}
	--: is(said, Map(String, String))
	for path, node in pairs(window.ui.tree_state.nodes_by_path) do
		local is = node.element.control
		local soon, words = is and (SOON[is.role] or is.announcement and 1), is and (is.announcement or is.name) or ""
		if soon then
			said[path] = words
			if words ~= "" and words ~= window.said[path] then object_event(self, window, path, "Announcement", "", soon, v.variant("s", v.text(words))) end
		end
	end
	window.said = said
end

function Reader:sync()
	if self.listeners == 0 or self.conn.dead then return end
	for _, window in ipairs(self.order) do
		local active = window.ui.tree_state.is_window_active
		if active ~= window.active then
			window.active = active
			emit(self, window, "", "Window", active and "Activate" or "Deactivate", "", 0, 0, v.variant("s", v.text(window.title)))
			object_event(self, window, "", "StateChanged", "active", active and 1 or 0, nil)
			-- The focus will be reported again.
			window.focus = nil
		end
		for id, known in pairs(window.known) do tell(self, window, id, known) end
		local chosen = window.chosen
		if chosen and chosen.reader.is_invalidated and not chosen.told then
			chosen.told = true
			object_event(self, window, chosen.id, "SelectionChanged", "", 0, nil)
		end
		local focus = window.meaning:focus()
		if active and focus ~= window.focus then
			local before = window.focus
			window.focus = focus
			if before then object_event(self, window, before, "StateChanged", "focused", 0, nil) end
			if focus then object_event(self, window, focus, "StateChanged", "focused", 1, nil) end
		end
		tell_text(self, window, focus)
		announce(self, window)
	end
end

-- Windows -------------------------------------------------------------------------------------

function M.new(conn, name)
	--: is(conn, dbus.Conn)
	--: is(name, String)
	--: returns(Reader)
	local windows, order = {}, {}
	--: is(windows, Map(Number, Window))
	--: is(order, List(Window))
	-- number: the program's id in the registry. desktop: the parent of the program. listeners: how many events clients
	-- have registered for.
	local self = setmetatable({ conn = conn, name = name, windows = windows, order = order, count = 0, number = 0, desktop = nil,
		listeners = 0 }, Reader)
	conn:serve(function(call) return serve(self, call) end)
	conn:watch(function()
		while conn:pump(0) do end
		if conn.dead then conn:watch(nil) end
	end)
	conn:subscribe({ sender = nil, interface = REGISTRY, member = "EventListenerRegistered" },
		function() self.listeners = self.listeners + 1 end)
	conn:subscribe({ sender = nil, interface = REGISTRY, member = "EventListenerDeregistered" }, function()
		self.listeners = max(0, self.listeners - 1)
		if self.listeners == 0 then
			for _, window in ipairs(self.order) do window.known, window.focus, window.typed = {}, nil, nil end
		end
	end)
	conn:call(REGISTRY, REGISTRY_PATH, REGISTRY, "GetRegisteredEvents", "", {}, function(reply)
		local list = reply.ok and v.as_items(reply.body[1])
		if list then self.listeners = self.listeners + #list end
	end)
	conn:call(REGISTRY, ROOT, SPI .. "Socket", "Embed", "(so)", { reference(self, ROOT) }, function(reply)
		local values = v.as_items(reply.body[1])
		if reply.ok and values then self.desktop = v.items(values) end
	end)
	return self
end

function Reader:add(ui, title)
	--: is(ui, tree.UI)
	--: is(title, String)
	--: returns()
	self.count = self.count + 1
	local window = { number = self.count, ui = ui, title = title, meaning = meanings.new(ui), known = {}, focus = nil, active = false,
		typed = nil, chosen = nil, said = {} }
	--: is(window, Window)
	self.windows[self.count] = window
	self.order[#self.order + 1] = window
	if self.listeners > 0 then
		self.conn:signal(ROOT, SPI .. "Event.Object", "ChildrenChanged", "siiva{sv}", { v.text("add"), v.number(#self.order - 1),
			v.number(0), v.variant("(so)", reference(self, path_of(window, ""))), v.items({}) })
	end
end

function Reader:set_title(ui, title)
	--: is(ui, tree.UI)
	--: is(title, String)
	--: returns()
	for _, window in ipairs(self.order) do if window.ui == ui then window.title = title end end
end

function Reader:remove(ui)
	--: is(ui, tree.UI)
	--: returns()
	for i, window in ipairs(self.order) do
		if window.ui == ui then
			table.remove(self.order, i)
			self.windows[window.number] = nil
			if self.listeners > 0 then
				self.conn:signal(ROOT, SPI .. "Event.Object", "ChildrenChanged", "siiva{sv}", { v.text("remove"), v.number(i - 1),
					v.number(0), v.variant("(so)", reference(self, path_of(window, ""))), v.items({}) })
			end
			return
		end
	end
end

function Reader:close()
	self.conn:watch(nil)
	self.conn:close()
end

M.Reader = Reader

return M
