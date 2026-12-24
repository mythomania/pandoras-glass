-- Writes a description (ui.things) and its look as a page: HTML and CSS as somebody would write them by hand. It is the same
-- that ui.shown shows in a window, and tests/page_test.lua compares where everything is.
--
--   page.html(page, options) -> the document. It needs no script to be read; what its buttons do is not in it.
--   page.css(page) -> the style sheet of its look. page.BASE: what is the same for all pages, to be loaded before that.
local elements = require("ui.elements")
local lays = require("ui.lays")
local looks = require("ui.looks")
local things = require("ui.things")
local types = require("ui.lays.types")

local M = {}

local rem = types.rem

-- What browsers do by themselves and a window doesn't is taken away here, and nothing of a look is said. Sizes of fields are
-- those of ui.shown, except where a group is as wide as a field in it would like to be: there, the room around the text of the
-- field comes on top of the 12em, and Firefox takes the width of 20 letters, as it doesn't know `contain` for fields.
M.BASE = [[
@layer base {
	*, ::before, ::after { box-sizing: border-box; }
	body, h1, p, menu, td { margin: 0; padding: 0; }
	html { text-align: left; font-family: system-ui, sans-serif; }
	html:dir(rtl) { text-align: right; }
	h1, p, td, li, button, input { unicode-bidi: plaintext; }
	h1, button, input { font: inherit; }
	header { position: sticky; top: 0; z-index: 1; background: inherit; }
	search { display: contents; }
	button, input { margin: 0; padding: 0; border: 0; color: inherit; background: none; text-align: inherit; }
	input { flex: 0 1 12em; width: 100%; min-width: 3em; contain: inline-size; contain-intrinsic-inline-size: 12em; }
	::selection { background: color-mix(in srgb, currentcolor 25%, transparent); }
	header, main, div, tbody, tr, menu { display: grid; grid-template-columns: 100%; }
	table, td { display: block; }
	thead { position: absolute; width: 1px; height: 1px; overflow: hidden; clip-path: inset(50%); }
	tr { cursor: default; }
	h1, p, td, button { overflow-wrap: break-word; }
	menu { list-style: none; }
	[popover]:not(:popover-open) { display: none; }
	:focus { outline: none; }
}
]]

-- HTML ----------------------------------------------------------------------------------------------

-- An attribute without a value has "". Text is escaped when it is written.
--: Attribute = { String, String }
--: Tag = { kind = "tag", tag = String, attributes = List(Attribute), children = List(Piece) }
--: Words = { kind = "words", text = String }
--: Piece = OneOf(Tag, Words)

-- rows: how many lines of a table to write; the page says how many there are. rtl: from right to left. styles: the
-- addresses of the style sheets, in order. scripts: of modules.
--: Options = { language = String, rtl = Boolean, rows = Number, styles = List(String), scripts = Optional(List(String)) }

local ESCAPED = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;" }
--: is(ESCAPED, Map(String, String))
local function escape(text) return (text:gsub("[&<>]", ESCAPED)) end
--: is_function(escape, { String }, { String })
local function quoted(text) return (text:gsub('[&"]', ESCAPED)) end
--: is_function(quoted, { String }, { String })

-- A key as an id, which can't have spaces.
local function id_of(key) return (key:gsub("[%s%c]", "-")) end
--: is_function(id_of, { String }, { String })

local KEYS = { ctrl = "Control", alt = "Alt", shift = "Shift", super = "Meta", delete = "Delete", enter = "Enter", escape = "Escape",
	space = "Space", up = "ArrowUp", down = "ArrowDown", left = "ArrowLeft", right = "ArrowRight", page_up = "PageUp",
	page_down = "PageDown", home = "Home", ["end"] = "End", backspace = "Backspace", tab = "Tab" }
--: is(KEYS, Map(String, String))

-- As aria-keyshortcuts wants them.
local function shortcuts(keys)
	--: is(keys, Optional(List(String)))
	local out = {}
	--: is(out, List(String))
	for i, key in ipairs(keys or {}) do
		out[i] = key:gsub("[^+]+", function(part) return KEYS[part] or part:upper() end)
	end
	return table.concat(out, " ")
end

local function words(text)
	--: is(text, String)
	return { kind = "words", text = text }
end
--: is_function(words, { String }, { Piece })

-- Attributes: names and values in turn; one whose value is nil is left out.
local function tag(name, attributes, children)
	--: is(name, String)
	--: is(attributes, List(Attribute))
	--: is(children, List(Piece))
	return { kind = "tag", tag = name, attributes = attributes, children = children }
end
--: is_function(tag, { String, List(Attribute), List(Piece) }, { Piece })

local Attributes = {}
Attributes.__index = Attributes
local function attributes()
	local list = {}
	--: is(list, List(Attribute))
	return setmetatable({ list = list }, Attributes)
end
function Attributes:add(name, value)
	--: is(name, String)
	--: is(value, Optional(String))
	if value then
		local one = { name, value }
		--: is(one, Attribute)
		self.list[#self.list + 1] = one
	end
	return self
end
--: is_function(Attributes.add, { Attributes, String, Optional(String) }, { Attributes })

-- The names of its rule and of its states.
local function class(look, states)
	--: is(look, Optional(looks.Rule))
	--: is(states, Optional(List(String)))
	local names = {}
	--: is(names, List(String))
	if look then names[1] = look.name end
	for _, state in ipairs(states or {}) do names[#names + 1] = state end
	return #names > 0 and table.concat(names, " ") or nil
end

-- rows: how many of a table to write at most. asks: the attributes of the last field that wants the focus.
--: Writing = { rows = Number, asks = Optional(Attributes) }

local function field_of(on, el, id)
	--: is(on, Writing)
	--: is(el, things.Field)
	--: is(id, String)
	local all = attributes()
	if el.field.asks then on.asks = all end
	local input = tag("input", all:add("id", id_of(id)):add("class", class(el.look, el.states)):add("type", el.search and "search" or "text")
		:add("aria-label", el.label):add("value", el.field.editor.text):add("autocomplete", "off").list, {})
	return el.search and tag("search", {}, { input }) or input
end
--: is_function(field_of, { Writing, things.Field, String }, { Piece })

local function row_of(on, el, id, index)
	--: is(on, Writing)
	--: is(el, things.Table)
	--: is(id, String)
	--: is(index, Number)
	local cells, list, states = {}, el.list, el.row_states
	--: is(cells, List(Piece))
	for i, cell in ipairs(el.row(id)) do
		local field = cell.field
		cells[i] = tag("td", attributes():add("class", class(cell.look, cell.states)).list,
			{ field and field_of(on, field, id .. "-" .. field.key) or words(cell.text or "") })
	end
	local all = attributes():add("id", id_of(id)):add("class", class(el.row_look, states and states(id))):add("aria-rowindex", tostring(index + 1))
	if list then
		all:add("aria-selected", list.o.choice:has(id) and "true" or "false"):add("tabindex", list.o.choice.active == id and "0" or "-1")
	end
	return tag("tr", all.list, cells)
end
--: is_function(row_of, { Writing, things.Table, String, Number }, { Piece })

local function table_of(on, el)
	--: is(on, Writing)
	--: is(el, things.Table)
	local heads, rows, count, list = {}, {}, el.source.count(), el.list
	--: is(heads, List(Piece))
	--: is(rows, List(Piece))
	for i, column in ipairs(el.columns) do heads[i] = tag("th", { { "scope", "col" } }, { words(column.name) }) end
	local reached = false
	for i = 1, math.min(count, on.rows) do
		local id = el.source.key_at(i)
		if id then
			rows[#rows + 1] = row_of(on, el, id, i)
			reached = reached or list ~= nil and list.o.choice.active == id
		end
	end
	local all = attributes():add("id", id_of(el.key)):add("class", class(el.look, el.states)):add("role", list and "grid" or nil):add("aria-label", el.name)
		:add("aria-multiselectable", list and "true" or nil):add("aria-rowcount", tostring(count + 1))
	local keys = shortcuts(el.keys)
	-- Tab gets to the active row, or to all of it if that isn't there.
	all:add("aria-keyshortcuts", keys ~= "" and keys or nil):add("tabindex", list and (reached and "-1" or "0") or nil)
	return tag("table", all.list, { tag("thead", {}, { tag("tr", {}, heads) }), tag("tbody", {}, rows) })
end
--: is_function(table_of, { Writing, things.Table }, { Piece })

local function menu_of(el)
	--: is(el, things.Table)
	local items = {}
	--: is(items, List(Piece))
	for i, one in ipairs(el.menu and el.menu() or {}) do
		items[i] = tag("li", attributes():add("role", "menuitem"):add("tabindex", "-1"):add("aria-disabled", one.off and "true" or nil).list, { words(one.text) })
	end
	return tag("menu", { { "id", id_of(el.key) .. "-menu" }, { "role", "menu" }, { "aria-label", el.name }, { "popover", "" } }, items)
end
--: is_function(menu_of, { things.Table }, { Piece })

local function thing(on, el)
	--: is(on, Writing)
	--: is(el, things.Thing)
	local id = id_of(el.key)
	if el.kind == "heading" then return tag("h1", attributes():add("id", id):add("class", class(el.look, el.states)).list, { words(el.text) })
	elseif el.kind == "text" then return tag("p", attributes():add("id", id):add("class", class(el.look, el.states)).list, { words(el.text) })
	elseif el.kind == "button" then
		local keys = shortcuts(el.keys)
		return tag("button", attributes():add("id", id):add("class", class(el.look, el.states)):add("type", "button"):add("disabled", el.off and "" or nil)
			:add("aria-label", el.label ~= el.text and el.label or nil):add("aria-keyshortcuts", keys ~= "" and keys or nil).list, { words(el.text) })
	elseif el.kind == "field" then return field_of(on, el, el.key)
	elseif el.kind == "group" then
		local children = {}
		--: is(children, List(Piece))
		for i, child in ipairs(el.children) do children[i] = thing(on, child) end
		return tag("div", attributes():add("id", id):add("class", class(el.look, el.states)):add("role", el.label and "group" or nil):add("aria-label", el.label).list, children)
	else return table_of(on, el) end
end
--: is_function(thing, { Writing, things.Thing }, { Piece })

local VOID = { input = true, meta = true, link = true }
--: is(VOID, Map(String, Boolean))
-- Those whose children stand on lines of their own: room between them doesn't count there.
local BLOCK = { html = true, head = true, body = true, header = true, main = true, table = true, thead = true, tbody = true, div = true, menu = true, search = true }
--: is(BLOCK, Map(String, Boolean))

local function write(piece, out, indent)
	--: is(piece, Piece)
	--: is(out, List(String))
	--: is(indent, Optional(String))
	if piece.kind == "words" then
		out[#out + 1] = escape(piece.text)
		return
	end
	if indent then out[#out + 1] = indent end
	out[#out + 1] = "<" .. piece.tag
	for _, a in ipairs(piece.attributes) do out[#out + 1] = a[2] == "" and " " .. a[1] or (' %s="%s"'):format(a[1], quoted(a[2])) end
	out[#out + 1] = ">"
	if VOID[piece.tag] then return end
	local deep = indent and BLOCK[piece.tag] and #piece.children > 0
	for _, child in ipairs(piece.children) do write(child, out, deep and (indent or "") .. (piece.tag == "html" and "" or "\t") or nil) end
	if deep and indent then out[#out + 1] = indent end
	out[#out + 1] = "</" .. piece.tag .. ">"
end
--: is_function(write, { Piece, List(String), Optional(String) }, {})

function M.html(page, o)
	--: is(page, things.Page)
	--: is(o, Options)
	local head = { tag("meta", { { "charset", "utf-8" } }, {}), tag("meta", { { "name", "viewport" }, { "content", "width=device-width" } }, {}),
		tag("title", {}, { words(page.title) }) }
	--: is(head, List(Piece))
	for _, address in ipairs(o.styles) do head[#head + 1] = tag("link", { { "rel", "stylesheet" }, { "href", address } }, {}) end
	for _, address in ipairs(o.scripts or {}) do head[#head + 1] = tag("script", { { "type", "module" }, { "src", address } }, {}) end
	local top, main, on = {}, page.main, { rows = o.rows }
	--: is(top, List(Piece))
	--: is(on, Writing)
	for i, el in ipairs(page.top) do top[i] = thing(on, el) end
	local body = { tag("header", {}, top), tag("main", {}, { thing(on, main) }) }
	--: is(body, List(Piece))
	local asks = on.asks
	if asks then asks:add("autofocus", "") end
	if main.kind == "table" then
		if main.menu then body[3] = menu_of(main) end
	else
		-- Only tables have menus so far.
	end
	local out = { "<!doctype html>" }
	--: is(out, List(String))
	write(tag("html", attributes():add("lang", o.language):add("dir", o.rtl and "rtl" or nil).list, { tag("head", {}, head), tag("body", {}, body) }), out, "\n")
	return table.concat(out) .. "\n"
end
--: is_function(M.html, { things.Page, Options }, { String })

-- CSS -----------------------------------------------------------------------------------------------

-- What has the rule that is named like a kind, in the order in which they are written.
local KINDS = { "page", "top", "heading", "text", "button", "field", "group", "table", "row", "cell", "menu", "item" }
--: is(KINDS, List(String))
local ELEMENTS = { page = "body", top = "header", heading = "h1", text = "p", button = "button", field = "input", group = "div",
	table = "table", row = "tr", cell = "td", menu = "menu", item = "menu li" }
--: is(ELEMENTS, Map(String, String))
-- Those that show at all times that the keys go there, as in ui.shown.
local ALWAYS = { field = true, row = true, item = true }
--: is(ALWAYS, Map(String, Boolean))
-- Those that count as active if something in them is.
local AROUND = { group = true, table = true, cell = true }
--: is(AROUND, Map(String, Boolean))
-- Those that have others in them, which their rule arranges.
local HOLDS = { top = true, group = true, table = true, row = true, menu = true }
--: is(HOLDS, Map(String, Boolean))

-- What each word of a look is about. Two that are about the same can't both hold.
local function about(w)
	--: is(w, looks.When)
	return { lay = w.lay ~= nil, across = (w.across or w.before or w.after) ~= nil, down = (w.down or w.top or w.bottom) ~= nil,
		least_w = w.least_w ~= nil, most_w = w.most_w ~= nil, least_h = w.least_h ~= nil, size = w.size ~= nil, color = w.color ~= nil,
		align = w.align ~= nil, fill = w.fill ~= nil, line = w.line ~= nil, round = w.round ~= nil, ring = w.ring ~= nil }
end
--: is_function(about, { looks.When }, { Map(String, Boolean) })

local function clash(a, b)
	--: is(a, looks.When)
	--: is(b, looks.When)
	local other = about(b)
	for what, said in pairs(about(a)) do
		if said and other[what] then return true end
	end
	return false
end

-- A condition on the way to CSS. weak: written so that it counts no more than the rule itself, as a later one has to win.
-- selectors: how many it has that count.
--: Condition = { when = looks.When, weak = Boolean, selectors = Number }

local function condition_of(w)
	--: is(w, looks.When)
	local count = 0
	for _, one in ipairs({ w.hovered or false, w.pressed or false, w.chosen or false, w.active or false, w.off or false, w.state ~= nil }) do
		if one and not w.within then count = count + 1 end
	end
	return { when = w, weak = false, selectors = count }
end
--: is_function(condition_of, { looks.When }, { Condition })

-- In CSS the one with more selectors wins, in a look the later one. So where a later one would lose, the earlier one is made
-- weak; which can be the reason for another.
local function settle(conditions)
	--: is(conditions, List(Condition))
	local changed = true
	while changed do
		changed = false
		for j, later in ipairs(conditions) do
			for i = 1, j - 1 do
				local earlier = conditions[i]
				if earlier and not earlier.weak and earlier.selectors > (later.weak and 0 or later.selectors) and clash(earlier.when, later.when) then
					earlier.weak, changed = true, true
				end
			end
		end
	end
end

local function state_of(w, kind)
	--: is(w, looks.When)
	--: is(kind, Optional(String))
	return (w.state and "." .. w.state or "") .. (w.off and (kind == "item" and '[aria-disabled="true"]' or ":disabled") or "")
		.. (w.chosen and '[aria-selected="true"]' or "") .. (w.hovered and ":hover" or "") .. (w.pressed and ":active" or "")
		.. (w.active and (AROUND[kind or ""] and ":focus-within" or ALWAYS[kind or ""] and ":focus" or ":focus-visible") or "")
end

local function media_of(w)
	--: is(w, looks.When)
	local all = {}
	--: is(all, List(String))
	if w.above then all[#all + 1] = ("(width >= %s)"):format(rem(w.above)) end
	if w.below then all[#all + 1] = ("(width < %s)"):format(rem(w.below)) end
	if w.dark then all[#all + 1] = "(prefers-color-scheme: dark)" end
	if w.still then all[#all + 1] = "(prefers-reduced-motion: reduce)" end
	if w.no_hover then all[#all + 1] = "(hover: none)" end
	return table.concat(all, " and ")
end

local function selector_of(sheet, name)
	--: is(sheet, looks.Sheet)
	--: is(name, String)
	return ELEMENTS[name] or "." .. name
end

local function hex(value)
	--: is(value, Number)
	local a, rgb = math.floor(value / 2 ^ 24) % 256, value % 2 ^ 24
	return a == 255 and ("#%06x"):format(rgb) or ("#%06x%02x"):format(rgb, a)
end

-- areas: rules that are also the name of a place. nested: rules under which some arrangement has places and another hasn't,
-- so that a name of a place counts only in some of them. kinds: of what has a rule. lays: all that can arrange what is in things of a rule.
--: Sheet = { look = looks.Sheet, colors = List(String), known = Map(String, Number), areas = Map(String, Boolean), nested = Map(String, Boolean), lays = Map(String, List(lays.Lay)), kinds = Map(String, String) }

local function color(on, c)
	--: is(on, Sheet)
	--: is(c, looks.Color)
	local known = on.known[c.name]
	if known and known ~= c.value then error("two colors are called " .. c.name, 0) end
	if not known then on.known[c.name], on.colors[#on.colors + 1] = c.value, ("--%s: %s"):format(c.name, hex(c.value)) end
	return "var(--" .. c.name .. ")"
end

local function both(name, a, b)
	--: is(name, String)
	--: is(a, String)
	--: is(b, String)
	return name .. ": " .. (a == b and a or a .. " " .. b)
end

-- The names in the picture of an arrangement, each once.
local function places_of(lay)
	--: is(lay, Optional(lays.Lay))
	local names, seen = {}, {}
	--: is(names, List(String))
	--: is(seen, Map(String, Boolean))
	if not lay or lay.kind ~= "places" then return names end
	for _, line in ipairs(lay.lines) do
		for _, name in ipairs(line) do
			-- A point is a place that stays empty.
			if name ~= "." and not seen[name] then names[#names + 1], seen[name] = name, true end
		end
	end
	return names
end
--: is_function(places_of, { Optional(lays.Lay) }, { List(String) })

-- What another arrangement of the same things may have said and this one doesn't, which would stay as it is.
local USUAL = { gap = "0", ["align-items"] = "normal", ["grid-template"] = "none", ["grid-template-columns"] = "none" }
--: is(USUAL, Map(String, String))

-- lay in CSS, after all the others that a rule can have. base: what holds without a condition, which isn't said again if
-- no other condition can have changed it.
local function arranged(on, lay, name, base)
	--: is(on, Sheet)
	--: is(lay, lays.Lay)
	--: is(name, String)
	--: is(base, Optional(lays.Lay))
	local own, has, said_before, out, all = lays.of(lay).css(), {}, {}, {}, on.lays[name] or {}
	--: is(has, Map(String, Boolean))
	--: is(said_before, Map(String, Boolean))
	--: is(out, List(String))
	for _, line in ipairs(own) do has[line:match("^[^:]*") or ""] = true end
	-- The short form says the columns, too.
	if has["grid-template"] then has["grid-template-columns"] = true end
	for _, other in ipairs(all) do
		for _, line in ipairs(lays.of(other).css()) do
			local property = line:match("^[^:]*") or ""
			local usual = USUAL[property]
			if usual and not has[property] and (base or other ~= lay) then out[#out + 1], has[property] = property .. ": " .. usual, true end
		end
	end
	if base and #all == 2 then
		for _, line in ipairs(lays.of(base).css()) do said_before[line] = true end
	end
	for _, line in ipairs(own) do
		if not said_before[line] then out[#out + 1] = line end
	end
	return out
end
--: is_function(arranged, { Sheet, lays.Lay, String, Optional(lays.Lay) }, { List(String) })

-- Declarations, and blocks for what is inside. first: whether it is the rule itself, not a condition; name: of the rule.
local function said(on, w, name, kind, first)
	--: is(on, Sheet)
	--: is(w, looks.When)
	--: is(name, String)
	--: is(kind, String)
	--: is(first, Boolean)
	local out, blocks, lay = {}, {}, w.lay
	--: is(out, List(String))
	--: is(blocks, List(String))
	if lay and HOLDS[kind] then
		local rule, places = on.look[name], places_of(lay)
		local css = arranged(on, lay, name, not first and rule and rule.lay or nil)
		if kind == "table" then blocks[1] = "tbody {\n\t" .. table.concat(css, ";\n\t") .. ";\n}" else
			for _, line in ipairs(css) do out[#out + 1] = line end
		end
		if on.nested[name] and #places > 0 then
			for _, one in ipairs(places) do blocks[#blocks + 1] = selector_of(on.look, one) .. " {\n\tgrid-area: " .. one .. ";\n}" end
		elseif on.nested[name] then
			local all, seen = {}, {}
			--: is(all, List(String))
			--: is(seen, Map(String, Boolean))
			for _, other in ipairs(on.lays[name] or {}) do
				for _, one in ipairs(places_of(other)) do
					if not seen[one] then all[#all + 1], seen[one] = selector_of(on.look, one), true end
				end
			end
			if #all > 0 then blocks[#blocks + 1] = table.concat(all, ", ") .. " {\n\tgrid-area: auto;\n}" end
		end
	end
	if first and on.areas[name] then out[#out + 1] = "grid-area: " .. name end
	local across, down = w.across, w.down
	if across and down then out[#out + 1] = both("padding", rem(down), rem(across))
	elseif across then out[#out + 1] = "padding-inline: " .. rem(across)
	elseif down then out[#out + 1] = "padding-block: " .. rem(down) end
	if w.before then out[#out + 1] = "padding-inline-start: " .. rem(w.before) end
	if w.after then out[#out + 1] = "padding-inline-end: " .. rem(w.after) end
	if w.top then out[#out + 1] = "padding-block-start: " .. rem(w.top) end
	if w.bottom then out[#out + 1] = "padding-block-end: " .. rem(w.bottom) end
	if w.least_w then out[#out + 1] = "min-width: " .. rem(w.least_w) end
	if w.most_w then out[#out + 1] = "max-width: " .. rem(w.most_w) end
	if w.least_h then out[#out + 1] = "min-height: " .. rem(w.least_h) end
	if w.size then out[#out + 1] = "font-size: " .. rem(w.size) end
	if w.color then out[#out + 1] = "color: " .. color(on, w.color) end
	if w.align then
		-- CSS's own start and end go by the language of each text. The direction counts no more than the rule itself, as
		-- another rule may say something else later.
		out[#out + 1] = "text-align: " .. (w.align == "center" and "center" or w.align == "end" and "right" or "left")
		if w.align ~= "center" then blocks[#blocks + 1] = "&:where(:dir(rtl)) {\n\ttext-align: " .. (w.align == "end" and "left" or "right") .. ";\n}" end
	end
	if w.fill then out[#out + 1] = "background: " .. color(on, w.fill) end
	if w.line then out[#out + 1] = "border: 1px solid " .. color(on, w.line) end
	if w.round then out[#out + 1] = "border-radius: " .. rem(w.round) end
	if w.ring then
		out[#out + 1] = "outline: 2px solid " .. color(on, w.ring)
		out[#out + 1] = "outline-offset: -2px"
	end
	return out, blocks
end
--: is_function(said, { Sheet, looks.When, String, String, Boolean }, { List(String), List(String) })

local function inset(text) return (("\n" .. text):gsub("\n([^\n])", "\n\t%1"):sub(2)) end
--: is_function(inset, { String }, { String })

local function block(selector, declarations, blocks)
	--: is(selector, String)
	--: is(declarations, List(String))
	--: is(blocks, List(String))
	local parts = {}
	--: is(parts, List(String))
	if #declarations > 0 then parts[1] = "\t" .. table.concat(declarations, ";\n\t") .. ";" end
	for _, one in ipairs(blocks) do parts[#parts + 1] = inset(one) end
	return selector .. " {\n" .. table.concat(parts, "\n\n") .. "\n}"
end
--: is_function(block, { String, List(String), List(String) }, { String })

local function written(on, name, kind, conditions)
	--: is(on, Sheet)
	--: is(name, String)
	--: is(kind, String)
	--: is(conditions, List(Condition))
	local rule = on.look[name] or {}
	--: is(rule, looks.Rule)
	local declarations, blocks = said(on, looks.words(rule), name, kind, true)
	for _, c in ipairs(conditions) do
		local w, inner, within = c.when, "", c.when.within
		local own, more = said(on, w, name, kind, false)
		if within then
			inner = (":where(%s%s) &"):format(selector_of(on.look, within), state_of(w, ELEMENTS[within] and within or on.kinds[within]))
		else
			local state = state_of(w, kind)
			inner = state == "" and "" or c.weak and ("&:where(%s)"):format(state) or "&" .. state
		end
		local media, text = media_of(w), nil
		if inner ~= "" then
			text = block(inner, own, more)
			if media ~= "" then text = block("@media " .. media, {}, { text }) end
		elseif media ~= "" then text = block("@media " .. media, own, more)
		else
			-- It always holds.
			text = block("&", own, more)
		end
		if #own + #more > 0 then blocks[#blocks + 1] = text end
	end
	if #declarations + #blocks == 0 then return nil end
	return block(selector_of(on.look, name), declarations, blocks)
end
--: is_function(written, { Sheet, String, String, List(Condition) }, { Optional(String) })

-- Which rules lie over which kinds, in the order of the description.
--: Use = { name = String, kinds = List(String) }
local function uses_of(page)
	--: is(page, things.Page)
	local uses, by = {}, {}
	--: is(uses, List(Use))
	--: is(by, Map(String, Use))
	local function use(look, kind)
		--: is(look, Optional(looks.Rule))
		--: is(kind, String)
		local name = look and look.name
		if not name or ELEMENTS[name] then return end
		local known = by[name]
		if not known then
			known = { name = name, kinds = {} }
			--: is(known, Use)
			uses[#uses + 1], by[name] = known, known
		end
		for _, one in ipairs(known.kinds) do
			if one == kind then return end
		end
		known.kinds[#known.kinds + 1] = kind
	end
	local function walk(el)
		--: is(el, things.Thing)
		use(el.look, el.kind)
		if el.kind == "group" then
			for _, child in ipairs(el.children) do walk(child) end
		elseif el.kind == "table" then
			use(el.row_look, "row")
			local source = el.source
			-- The columns are the same in all.
			for i = 1, math.min(1, source.count()) do
				local id = source.key_at(i)
				for _, cell in ipairs(id and el.row(id) or {}) do use(cell.look, "cell") end
			end
		else
			-- Nothing is in it.
		end
	end
	--: is_function(walk, { things.Thing }, {})
	for _, el in ipairs(page.top) do walk(el) end
	walk(page.main)
	return uses
end
--: is_function(uses_of, { things.Page }, { List(Use) })

function M.css(page)
	--: is(page, things.Page)
	local look = looks.sheet(page.look)
	local on = { look = look, colors = {}, known = {}, areas = {}, nested = {}, lays = {}, kinds = {} }
	--: is(on, Sheet)
	local uses, conditions = uses_of(page), {}
	--: is(conditions, Map(String, List(Condition)))
	for name, rule in pairs(look) do
		local all, ways = {}, {}
		--: is(all, List(Condition))
		--: is(ways, List(lays.Lay))
		if rule.lay then ways[1] = rule.lay end
		for i, w in ipairs(rule.when or {}) do
			all[i] = condition_of(w)
			if w.lay then ways[#ways + 1] = w.lay end
		end
		conditions[name], on.lays[name] = all, ways
	end
	-- What lies over the rule of a kind can have its arrangements, too.
	for _, use in ipairs(uses) do
		on.kinds[use.name] = use.kinds[1]
		local own = on.lays[use.name] or {}
		for _, kind in ipairs(use.kinds) do
			for _, lay in ipairs(on.lays[kind] or {}) do own[#own + 1] = lay end
		end
	end
	for name, ways in pairs(on.lays) do
		local rule = look[name]
		-- Without one of its own, what is in it stands one below the other.
		local pictures, others = 0, not (rule and rule.lay)
		for _, lay in ipairs(ways) do
			local places = places_of(lay)
			if #places == 0 then others = true end
			for _, one in ipairs(places) do
				pictures = pictures + 1
				-- The rule of a kind holds in every arrangement.
				if ELEMENTS[one] then others = true end
			end
		end
		on.nested[name] = others and pictures > 0
	end
	for name, ways in pairs(on.lays) do
		for _, lay in ipairs(on.nested[name] and {} or ways) do
			for _, one in ipairs(places_of(lay)) do on.areas[one] = true end
		end
	end
	for _, all in pairs(conditions) do settle(all) end
	-- A named rule lies over that of a kind, so its conditions win over those, however many selectors they have.
	local changed = true
	while changed do
		changed = false
		for _, use in ipairs(uses) do
			for _, kind in ipairs(use.kinds) do
				for _, c in ipairs(conditions[kind] or {}) do
					for _, later in ipairs(conditions[use.name] or {}) do
						if not c.weak and c.selectors > (later.weak and 0 or later.selectors) and clash(c.when, later.when) then
							c.weak, changed = true, true
						end
					end
				end
				settle(conditions[kind] or {})
			end
		end
	end
	-- But the conditions of the kind win over what it says without one. Those that count too little for that are said again
	-- in it, and so are later ones that have to win over these.
	for _, use in ipairs(uses) do
		local rule = look[use.name] or {}
		--: is(rule, looks.Rule)
		local base, taken = looks.words(rule), {}
		--: is(taken, List(Condition))
		for _, kind in ipairs(use.kinds) do
			for _, c in ipairs(conditions[kind] or {}) do
				local over = clash(c.when, base)
				for _, before in ipairs(taken) do over = over or clash(c.when, before.when) end
				if (c.weak or c.selectors == 0) and over then
					if #use.kinds > 1 then error(use.name .. " lies over several kinds, whose conditions a page can't tell apart", 0) end
					taken[#taken + 1] = condition_of(c.when)
				end
			end
		end
		for _, c in ipairs(conditions[use.name] or {}) do taken[#taken + 1] = c end
		settle(taken)
		conditions[use.name] = taken
	end
	local rules = {}
	--: is(rules, List(String))
	for _, kind in ipairs(KINDS) do
		local all = conditions[kind]
		if all then rules[#rules + 1] = written(on, kind, kind, all) end
	end
	for _, use in ipairs(uses) do rules[#rules + 1] = written(on, use.name, use.kinds[1] or "", conditions[use.name] or {}) end
	table.insert(rules, 1, block(":root", on.colors, {}))
	return table.concat(rules, "\n\n") .. "\n"
end
--: is_function(M.css, { things.Page }, { String })

return M
