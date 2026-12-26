-- What a description (ui.things) is in HTML: its elements, with their attributes, children and texts, as data. ui.page writes them
-- as a file. In a page, the same code says what has to be there, so that only what brings the elements there up to date and
-- passes on events is written by hand; so it is compiled, too, and has to stay within what page/build takes.
--
--   markup.page(page, options) -> all that is in the body
--   markup.thing(page, thing, options, before), markup.row(page, table, id, index, options, before): the same for one of them;
--     index: the number of the row; before: as the element of the thing, or of the table, says it in `from`
--   An element says what it was made `from`, for who passes on events.
--   An id is the way to a thing, as in a window: the keys of what it is in, and its own, with "/" between them; in a row also the
--   name of the cell. So it's another one for each thing, as long as no two beside each other have the same key, and it stays while
--   others come and go. Before that, "main:", "side:" and "dialog:" say that it is in those, and "menu:" that it is the menu of
--   what follows; after "//" comes what in the menu has one of its own. No key has a ":" in there, and none is empty.
--   Links, menus of buttons, dialogs, what unfolds, and fields and checks work by themselves. Menus that belong to a place
--   are there, but nothing opens them without a script; nor is a check seen to be partly on by those who can't see.
local looks = require("ui.looks")
local planes = require("ui.plane")
local things = require("ui.things")

local M = {}

-- address: where a browser gets it; w, h: how large it is by itself, CSS pixels.
--: Picture = { address = String, w = Number, h = Number }

-- An attribute that only has to be there has "".
--: Attribute = { String, String }
--: From = OneOf({ is = "thing", thing = things.Thing, before = String }, { is = "item", item = things.Item }, { is = "row", table = things.Table, id = String, before = String }, { is = "one", of = things.Choose, key = String }, { is = "dialog", dialog = things.Dialog })
--: Element = { kind = "element", tag = String, attributes = List(Attribute), children = List(Piece), from = Optional(From) }
--: Words = { kind = "words", text = String }
--: Piece = OneOf(Element, Words)

-- pictures(name): what the program has under that name. is_stepped(name): that of a plane is there in tiles, which are put into a <picture> by whoever scrolls it. documents(name): the address of a frame with it, on the same server (pages.framed). rows(table) -> the first and the last line of it to be there; it says
-- itself how many there are.
-- prefix: what all ids begin with. A page that has one is in an article, as one of several in a document.
--: Options = { prefix = Optional(String), pictures = Optional(Function({ String }, { Optional(Picture) })), is_stepped = Optional(Function({ String }, { Boolean })), documents = Optional(Function({ String }, { String })), rows = Function({ things.Table }, { Number, Number }) }

-- A key as a part of an id: another one for each key, and without spaces, which an id can't have. Most are as they are.
-- A "\0" stays as it is; HTML has none.
local function id_of(key)
	--: is(key, String)
	if key == "" then return "%" end
	if not key:find("[%s%c%%/:+]") then return key end
	return (key:gsub("%%", "%%25"):gsub("/", "%%2F"):gsub(":", "%%3A"):gsub("%+", "%%2B"):gsub(" ", "+")
		:gsub("\t", "%%09"):gsub("\n", "%%0A"):gsub("\v", "%%0B"):gsub("\f", "%%0C"):gsub("\r", "%%0D"))
end
--: is_function(id_of, { String }, { String })
local function dialog_id(o, key)
	--: is(o, Options)
	--: is(key, String)
	return (o.prefix or "") .. "dialog:" .. id_of(key)
end
--: is_function(dialog_id, { Options, String }, { String })

local KEYS = { ctrl = "Control", alt = "Alt", shift = "Shift", super = "Meta", delete = "Delete", enter = "Enter", escape = "Escape",
	space = "Space", up = "ArrowUp", down = "ArrowDown", left = "ArrowLeft", right = "ArrowRight", page_up = "PageUp",
	page_down = "PageDown", home = "Home", ["end"] = "End", backspace = "Backspace", tab = "Tab" }
--: is(KEYS, Map(String, String))
for small, large in ("aA bB cC dD eE fF gG hH iI jJ kK lL mM nN oO pP qQ rR sS tT uU vV wW xX yY zZ"):gmatch("(%l)(%u)") do KEYS[small] = large end
for i = 1, 12 do KEYS[("f%d"):format(i)] = ("F%d"):format(i) end

-- As aria-keyshortcuts wants them: by the names of KeyboardEvent.key, letters as they are written on keys.
local function shortcuts(keys)
	--: is(keys, Optional(List(String)))
	local out = {}
	--: is(out, List(String))
	for i, key in ipairs(keys or {}) do
		local parts = {}
		--: is(parts, List(String))
		for part in key:gmatch("[^+]+") do parts[#parts + 1] = KEYS[part] or part end
		out[i] = table.concat(parts, "+")
	end
	return table.concat(out, " ")
end

local function words(text)
	--: is(text, String)
	return { kind = "words", text = text }
end
--: is_function(words, { String }, { Piece })


local function element(tag, attributes, children, from)
	--: is(tag, String)
	--: is(attributes, List(Attribute))
	--: is(children, List(Piece))
	--: is(from, Optional(From))
	return { kind = "element", tag = tag, attributes = attributes, children = children, from = from }
end
--: is_function(element, { String, List(Attribute), List(Piece), Optional(From) }, { Piece })

local Attributes = {}
Attributes.__index = Attributes
local function attributes()
	local list = {}
	--: is(list, List(Attribute))
	return setmetatable({ list = list }, Attributes)
end
-- One whose value is nil is left out.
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

function Attributes:on(name, so)
	--: is(name, String)
	--: is(so, Optional(Boolean))
	return self:add(name, so and "" or nil)
end
--: is_function(Attributes.on, { Attributes, String, Optional(Boolean) }, { Attributes })

-- The names of its rule and of its states.
local function class(look, states)
	--: is(look, Optional(looks.Rule))
	--: is(states, Optional(List(String)))
	local names = {}
	--: is(names, List(String))
	local name = look and look.name
	if name then names[1] = name end
	for _, state in ipairs(states or {}) do names[#names + 1] = state end
	return #names > 0 and table.concat(names, " ") or nil
end

-- look: all rules. asks: the attributes of the last field that wants the focus. before: what the ids of what is written now
-- begin with. thing: makes the elements of a thing, which may be in any other.
--: Writing = { look = looks.Sheet, options = Options, asks = Optional(Attributes), before = String, is_in_list = Boolean, thing = Function({ Writing, things.Thing }, { List(Piece) }) }

local function field_of(on, el, id)
	--: is(on, Writing)
	--: is(el, things.Field)
	--: is(id, String)
	local all, text = attributes():add("id", id):add("class", class(el.look, el.states)), el.field:text()
	all:on("readonly", not el.field:can_change())
	if el.field.asks then on.asks = all end
	if el.field:has_lines() then return element("textarea", all:add("aria-label", el.label).list, { words(text) }, { is = "thing", thing = el, before = on.before }) end
	local input = element("input", all:add("type", el.search and "search" or "text"):add("aria-label", el.label):add("value", text):add("autocomplete", "off").list, {}, { is = "thing", thing = el, before = on.before })
	return el.search and element("search", {}, { input }) or input
end
--: is_function(field_of, { Writing, things.Field, String }, { Piece })

-- from: nil if it belongs to something else.
local function picture_of(on, name, all, label, from)
	--: is(on, Writing)
	--: is(name, String)
	--: is(all, Attributes)
	--: is(label, String)
	--: is(from, Optional(From))
	local pictures = on.options.pictures
	local picture = pictures and pictures(name) or error("nobody handed over the picture " .. name, 0)
	return element("img", all:add("src", picture.address):add("alt", label):add("width", ("%d"):format(picture.w)):add("height", ("%d"):format(picture.h)).list, {}, from)
end
--: is_function(picture_of, { Writing, String, Attributes, String, Optional(From) }, { Piece })

-- What is written on something that can be pressed. Its text gets an element of its own if there is anything beside it.
local function written_on(on, text, picture, mark)
	--: is(on, Writing)
	--: is(text, String)
	--: is(picture, Optional(String))
	--: is(mark, Boolean)
	if not picture and not mark then return { words(text) } end
	local span = element("span", {}, { words(text) })
	return picture and { picture_of(on, picture, attributes(), "", nil), span } or { span }
end
--: is_function(written_on, { Writing, String, Optional(String), Boolean }, { List(Piece) })

-- id: of the menu; top: of the one that all others belong to. Without a script, what can be chosen closes them all, unless
-- it is off.
local function menu_of(on, items, name, id, top)
	--: is(on, Writing)
	--: is(items, List(things.Item))
	--: is(name, String)
	--: is(id, String)
	--: is(top, String)
	local out, first = {}, true
	--: is(out, List(Piece))
	for _, one in ipairs(items) do
		if one.line then out[#out + 1] = element("li", { { "role", "separator" } }, {}) end
		local all, more, opens, inner = attributes():add("role", one.checked and "menuitemcheckbox" or "menuitem"):add("type", "button"), one.items, one.opens, id .. "//" .. id_of(one.key)
		if one.checked then all:add("aria-checked", one.checked) end
		if one.off then all:add("aria-disabled", "true")
		elseif more then all:add("aria-haspopup", "menu"):add("popovertarget", inner)
		elseif opens then all:add("command", "show-modal"):add("commandfor", dialog_id(on.options, opens))
		else all:add("popovertarget", top):add("popovertargetaction", "hide") end
		-- As in a window, the first one has the keys when it opens.
		all:on("autofocus", first)
		first = false
		local children = { element("button", all.list, written_on(on, one.text, nil, (more or one.checked) ~= nil), { is = "item", item = one }) }
		--: is(children, List(Piece))
		if more and not one.off then children[2] = menu_of(on, more(), one.text, inner, top) end
		out[#out + 1] = element("li", { { "role", "none" } }, children)
	end
	return element("menu", { { "id", id }, { "role", "menu" }, { "aria-label", name }, { "popover", "" } }, out)
end
--: is_function(menu_of, { Writing, List(things.Item), String, String, String }, { Piece })

-- What stands beside what it belongs to.
local function with_menu(on, piece, items, name, id)
	--: is(on, Writing)
	--: is(piece, Piece)
	--: is(items, Optional(Function({}, { List(things.Item) })))
	--: is(name, String)
	--: is(id, String)
	if not items then return { piece } end
	return { piece, menu_of(on, items(), name, "menu:" .. id, "menu:" .. id) }
end
--: is_function(with_menu, { Writing, Piece, Optional(Function({}, { List(things.Item) })), String, String }, { List(Piece) })


-- What only the element itself can say of a plane, which base.css reads: its size, and how wide it is shown.
function M.plane_style(el)
	--: is(el, things.Plane)
	local plane, wide = el.plane, ""
	if plane.fits == "wide" then wide = "; --wide: 100%"
	elseif not plane.fits then wide = ("; --wide: calc(%dpx * %d / 1000000)"):format(el.w, math.floor(plane.scale * 1000000 + 0.5)) end
	-- A finger draws then, and doesn't scroll.
	return ("--w: %d; --h: %d"):format(el.w, el.h) .. wide .. (plane:gives() and "; touch-action: none" or "")
end
--: is_function(M.plane_style, { things.Plane }, { String })

-- What says where something is on a plane.
local function place_on(el, at)
	--: is(el, things.Plane)
	--: is(at, planes.Area)
	return ("margin-left: calc(100%% * %d / %d); margin-top: calc(100%% * %d / %d); width: calc(100%% * %d / %d); height: calc(100%% * %d / %d)")
		-- Margins are always parts of the width.
		:format(at.x, el.w, at.y, el.w, at.w, el.w, at.h, el.h)
end

local function mark_of(el, mark, before)
	--: is(el, things.Plane)
	--: is(mark, planes.Mark)
	--: is(before, String)
	local states, list = {}, el.list
	--: is(states, List(String))
	for i, state in ipairs(mark.states or {}) do states[i] = state end
	-- There is no word of ARIA's for something that nobody is told of.
	if list and list.o.choice:has(mark.key) then states[#states + 1] = "is-chosen" end
	return element("span", attributes():add("id", before .. id_of(mark.key)):add("class", class(mark.look, states)):add("style", place_on(el, { x = mark.x, y = mark.y, w = mark.w, h = mark.h })).list, {})
end
--: is_function(mark_of, { things.Plane, planes.Mark, String }, { Piece })

local function plane_of(on, el, all, from, id)
	--: is(on, Writing)
	--: is(el, things.Plane)
	--: is(all, Attributes)
	--: is(from, From)
	--: is(id, String)
	local name, inside = el.picture, {}
	--: is(inside, List(Piece))
	if el.plane.asks then on.asks = all end
	local area = el.plane:area()
	local is_stepped = on.options.is_stepped
	if name and is_stepped and is_stepped(name) then inside[1] = element("picture", {}, {}) elseif name then inside[1] = picture_of(on, name, attributes(), "", nil) end
	for _, mark in ipairs(el.marks or {}) do inside[#inside + 1] = mark_of(el, mark, id .. "/") end
	if area then inside[#inside + 1] = element("b", attributes():add("style", place_on(el, area)).list, {}) end
	return element("figure", all:add("role", "group"):add("aria-label", el.label):add("tabindex", "0"):add("style", M.plane_style(el)).list, { element("span", {}, inside) }, from)
end
--: is_function(plane_of, { Writing, things.Plane, Attributes, From, String }, { Piece })

local function row_of(on, el, id, index)
	--: is(on, Writing)
	--: is(el, things.Table)
	--: is(id, String)
	--: is(index, Number)
	local cells, list, states, before = {}, el.list, el.row_states, on.before
	--: is(cells, List(Piece))
	local own = before .. id_of(el.key) .. "/" .. id_of(id)
	-- Tab gets to the active row, not to each link in all of them.
	on.is_in_list = list ~= nil
	for i, cell in ipairs(el.row(id)) do
		local inside = cell.thing
		on.before = own .. "/" .. id_of(cell.look.name or "") .. "/"
		cells[i] = element("td", attributes():add("class", class(cell.look, cell.states)).list, inside and on.thing(on, inside) or { words(cell.text or "") })
	end
	on.before, on.is_in_list = before, false
	local all = attributes():add("id", own):add("class", class(el.row_look, states and states(id))):add("aria-rowindex", ("%d"):format(index + 1))
	if list then
		local level = list.o.level
		if level then
			local at, is_open = level(id)
			if at then all:add("aria-level", ("%d"):format(at.level)):add("aria-posinset", ("%d"):format(at.index)):add("aria-setsize", ("%d"):format(at.count)) end
			if is_open ~= nil then all:add("aria-expanded", is_open and "true" or "false") end
		end
		all:add("aria-selected", list.o.choice:has(id) and "true" or "false"):add("tabindex", list.o.choice.active == id and "0" or "-1")
	end
	return element("tr", all.list, cells, { is = "row", table = el, id = id, before = before })
end
--: is_function(row_of, { Writing, things.Table, String, Number }, { Piece })

local function table_of(on, el)
	--: is(on, Writing)
	--: is(el, things.Table)
	local heads, rows, count, list = {}, {}, el.source.count(), el.list
	--: is(heads, List(Piece))
	--: is(rows, List(Piece))
	for i, column in ipairs(el.columns) do heads[i] = element("th", { { "scope", "col" } }, { words(column.name) }) end
	local own, reached, from, to = on.before .. id_of(el.key), false, on.options.rows(el)
	for i = from, math.min(count, to) do
		local id = el.source.key_at(i)
		if id then
			rows[#rows + 1] = row_of(on, el, id, i)
			reached = reached or list ~= nil and list.o.choice.active == id
		end
	end
	local all = attributes():add("id", own):add("class", class(el.look, el.states)):add("role", list and (list.o.level and "treegrid" or "grid") or nil):add("aria-label", el.name)
		:add("aria-multiselectable", list and "true" or nil):add("aria-rowcount", ("%d"):format(count + 1))
	local keys = shortcuts(el.keys)
	-- Tab gets to the active row, or to all of it if that isn't there.
	all:add("aria-keyshortcuts", keys ~= "" and keys or nil):add("tabindex", list and (reached and "-1" or "0") or nil)
	return with_menu(on, element("table", all.list, { element("thead", {}, { element("tr", {}, heads) }), element("tbody", {}, rows) }, { is = "thing", thing = el, before = on.before }),
		el.menu, el.name, own)
end
--: is_function(table_of, { Writing, things.Table }, { List(Piece) })

-- before: what their ids begin with.
local function all_of(on, children, before)
	--: is(on, Writing)
	--: is(children, List(things.Thing))
	--: is(before, String)
	local out, outer = {}, on.before
	--: is(out, List(Piece))
	on.before = before
	for _, child in ipairs(children) do
		for _, piece in ipairs(on.thing(on, child)) do out[#out + 1] = piece end
	end
	on.before = outer
	return out
end
--: is_function(all_of, { Writing, List(things.Thing), String }, { List(Piece) })

-- A box that can be ticked, and its text beside it. name: of a radio button's group; value: what it stands for there.
local function check_of(all, states, text, checked, off, name, value, from)
	--: is(all, Attributes)
	--: is(states, Optional(List(String)))
	--: is(text, String)
	--: is(checked, Boolean)
	--: is(off, Optional(Boolean))
	--: is(name, Optional(String))
	--: is(value, Optional(String))
	--: is(from, From)
	return element("label", all.list, { element("input", attributes():add("class", class(nil, states)):add("type", name and "radio" or "checkbox"):add("name", name)
		:add("value", value):on("checked", checked):on("disabled", off).list, {}, from), element("span", {}, { words(text) }) })
end
--: is_function(check_of, { Attributes, Optional(List(String)), String, Boolean, Optional(Boolean), Optional(String), Optional(String), From }, { Piece })

local function choose_of(on, el, id)
	--: is(on, Writing)
	--: is(el, things.Choose)
	--: is(id, String)
	local source, children, all = el.source, {}, attributes():add("id", id):add("class", class(el.look, el.states))
	--: is(children, List(Piece))
	if things.is_spread(el, on.look) then
		for i = 1, source.count() do
			local key = source.key_at(i)
			if key then children[#children + 1] = check_of(attributes(), nil, source.name(key), key == el.value, el.off, id, key, { is = "one", of = el, key = key }) end
		end
		return element("fieldset", all:add("role", "radiogroup"):add("aria-label", el.label):on("disabled", el.off).list, children, { is = "thing", thing = el, before = on.before })
	end
	-- A browser would choose the first one by itself.
	if not el.value then children[1] = element("option", { { "value", "" }, { "hidden", "" }, { "selected", "" } }, {}) end
	for i = 1, source.count() do
		local key = source.key_at(i)
		if key then
			local value = { "value", key }
			--: is(value, Attribute)
			children[#children + 1] = element("option", key == el.value and { value, { "selected", "" } } or { value }, { words(source.name(key)) })
		end
	end
	return element("select", all:add("aria-label", el.label):on("disabled", el.off).list, children, { is = "thing", thing = el, before = on.before })
end
--: is_function(choose_of, { Writing, things.Choose, String }, { Piece })

local function thing(on, el)
	--: is(on, Writing)
	--: is(el, things.Thing)
	local id = on.before .. id_of(el.key)
	local all, from = attributes():add("id", id):add("class", class(el.look, el.states)), { is = "thing", thing = el, before = on.before }
	--: is(from, From)
	if el.kind == "heading" then return { element("h1", all.list, { words(el.text) }, from) }
	elseif el.kind == "text" then
		local done = el.done
		if done then
			all:add("role", "progressbar"):add("aria-label", el.label):add("aria-valuenow", ("%d"):format(math.floor(done * 100))):add("aria-valuetext", el.text)
		else all:add("role", el.live) end
		return { element(el.letters == "fixed" and "pre" or "p", all.list, { words(el.text) }, from) }
	elseif el.kind == "picture" then return { picture_of(on, el.picture, all, el.label, from) }
	elseif el.kind == "link" then
		if not things.is_address(el.to) then error("a link can't lead to " .. el.to, 0) end
		return { element("a", all:add("tabindex", on.is_in_list and "-1" or nil):add("href", el.to):add("aria-label", el.label ~= el.text and el.label or nil).list, written_on(on, el.text, el.picture, false), from) }
	elseif el.kind == "button" then
		local keys, items, opens, closes = shortcuts(el.keys), el.menu, el.opens, el.closes
		all:add("type", "button"):on("disabled", el.off):add("aria-label", el.label ~= el.text and el.label or nil):add("aria-keyshortcuts", keys ~= "" and keys or nil)
		if items then all:add("aria-haspopup", "menu"):add("popovertarget", "menu:" .. id)
		elseif opens then all:add("command", "show-modal"):add("commandfor", dialog_id(on.options, opens))
		elseif closes then all:add("command", "close"):add("commandfor", dialog_id(on.options, closes)) end
		return with_menu(on, element("button", all.list, written_on(on, el.text, el.picture, items ~= nil), from), items, el.label or el.text, id)
	elseif el.kind == "field" then return { field_of(on, el, id) }
	elseif el.kind == "check" then
		local states = {}
		--: is(states, List(String))
		if el.checked == "mixed" then states[1] = "mixed" end
		for _, state in ipairs(el.states or {}) do states[#states + 1] = state end
		return { check_of(attributes():add("id", id):add("class", class(el.look, states)), states, el.text, el.checked == "true", el.off, nil, nil, from) }
	elseif el.kind == "one_of" then return { choose_of(on, el, id) }
	elseif el.kind == "unfold" then
		local children = { element("summary", {}, { element("span", {}, { words(el.text) }) }) }
		--: is(children, List(Piece))
		local outer = on.before
		on.before = id .. "/"
		for _, piece in ipairs(on.thing(on, el.inside)) do children[#children + 1] = piece end
		on.before = outer
		return { element("details", all:on("open", el.open).list, children, from) }
	elseif el.kind == "group" then
		local menu, before = el.menu, id .. "/"
		if el.key == "" then
			if menu then error("a group with a menu needs a key", 0) end
			all, before = attributes():add("class", class(el.look, el.states)), on.before
		end
		return with_menu(on, element(el.is_navigation and "nav" or "div", all:add("role", (el.label or menu) and not el.is_navigation and "group" or nil):add("aria-label", el.label):add("tabindex", menu and "0" or nil).list,
			all_of(on, el.children, before), from), menu, el.label or "", id)
	elseif el.kind == "plane" then return { plane_of(on, el, all, from, id) }
	elseif el.kind == "document" then
		local documents = on.options.documents
		if not documents then error("nobody has said where the document " .. el.document .. " is", 0) end
		if el.look then error("the document " .. el.document .. " looks as it says itself, not as a look does", 0) end
		local address = documents(el.document)
		-- Another server could put anything there.
		if address:find("^[/\\][/\\]") or address:find("^[%w+.-]*:") or address:find("[%z\1-\32]") then error("a document has to be on the same server, not at " .. address, 0) end
		-- No script runs in it, whatever it says.
		return { element("iframe", all:add("src", address):add("title", el.label):add("sandbox", "allow-same-origin"):add("referrerpolicy", "no-referrer").list, {}, from) }
	else return table_of(on, el) end
end
--: is_function(thing, { Writing, things.Thing }, { List(Piece) })

local function writing(page, o, before)
	--: is(page, things.Page)
	--: is(o, Options)
	--: is(before, String)
	return { look = page.look, options = o, asks = nil, before = before, is_in_list = false, thing = thing }
end
--: is_function(writing, { things.Page, Options, String }, { Writing })

function M.thing(page, el, o, before)
	--: is(page, things.Page)
	--: is(el, things.Thing)
	--: is(o, Options)
	--: is(before, String)
	return thing(writing(page, o, before), el)
end
--: is_function(M.thing, { things.Page, things.Thing, Options, String }, { List(Piece) })

function M.row(page, el, id, index, o, before)
	--: is(page, things.Page)
	--: is(el, things.Table)
	--: is(id, String)
	--: is(index, Number)
	--: is(o, Options)
	--: is(before, String)
	return row_of(writing(page, o, before), el, id, index)
end
--: is_function(M.row, { things.Page, things.Table, String, Number, Options, String }, { Piece })

function M.page(page, o)
	--: is(page, things.Page)
	--: is(o, Options)
	local on, before = writing(page, o, ""), o.prefix or ""
	-- A document has one main at most.
	local out = { element("header", {}, all_of(on, page.top, before)), element(before == "" and "main" or "section", {}, all_of(on, { page.main }, before .. "main:")) }
	--: is(out, List(Piece))
	local side = things.side_of(page)
	if side then out[#out + 1] = element("aside", {}, all_of(on, { side }, before .. "side:")) end
	for _, one in ipairs(page.dialogs or {}) do
		out[#out + 1] = element("dialog", attributes():add("id", dialog_id(o, one.key)):add("class", class(one.look, one.states)):add("aria-label", one.name):on("open", one.open).list,
			all_of(on, one.children, dialog_id(o, one.key) .. "/"), { is = "dialog", dialog = one })
	end
	local asks = on.asks
	if asks then asks:add("autofocus", "") end
	return out
end
--: is_function(M.page, { things.Page, Options }, { List(Piece) })

return M
