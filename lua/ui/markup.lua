-- Converts a description (ui.things) to HTML: elements with attributes, children and texts, as data. ui.page writes them
-- to a file. In a page, the same code determines the needed elements, so only the code that updates the DOM and
-- passes on events is written by hand. Because this file is also compiled to JavaScript, it can only use what lua/annotated_lua/page.lua supports.
--
--   markup.page(page, options) -> the content of the body
--   markup.thing(page, thing, options, before), markup.row(page, table, id, index, options, before): the same for one thing or row;
--     index: the number of the row; before: as given in `from` of the thing's or table's element
--   An element's `from` is what it was made from, for passing on events.
--   An id is the path of a thing, as in a window: the keys of its ancestors, and its own, separated by "/"; in a row also the
--   name of the cell. So ids are unique if no two siblings have the same key, and don't change when
--   other things are added or removed. The prefixes "main:", "side:" and "dialog:" stand for these parts of the page, and "menu:" for the menu of
--   the thing that follows; after "//" come the parts of that menu. Keys in ids never contain ":" and are never empty.
--   Links, menus of buttons, dialogs, unfolding, fields and checkboxes work without scripts. Context menus
--   exist, but need a script to open; screen readers also need one to know that a checkbox is partly checked.
local filling_css = require("ui.filling_css")
local looks = require("ui.looks")
local planes = require("ui.plane")
local things = require("ui.things")
local toolbars = require("ui.toolbar")

local M = {}

-- address: the URL for the browser; w, h: the original size in CSS pixels.
--: local Picture = filling_css.Picture

-- Attributes without a value have "".
--: Attribute = { String, String }
--: From = OneOf({ is = "thing", thing = things.Thing, before = String }, { is = "item", item = things.Item }, { is = "row", table = things.Table, id = String, before = String }, { is = "one", of = things.Choose, key = String }, { is = "dialog", dialog = things.Dialog })
--: Element = { kind = "element", tag = String, attributes = List(Attribute), children = List(Piece), from = Optional(From) }
--: Words = { kind = "words", text = String }
--: Piece = OneOf(Element, Words)

-- pictures(name): the program's picture with this name. is_stepped(name): whether that of a plane is available in tiles, which the script puts into a <picture> while scrolling. documents(name): the address of a frame with the document, on the same server (pages.framed). is_drawn(name): the script draws the document (page/drawn.js), so it's a canvas; is_written(name): or fills it with elements, so it's a <div>. rows(table) -> the first and the last row to include; the markup
-- states the total. is_unseen: as for the rows of ui.things' Table.
-- prefix: what all ids begin with. A page that has one is in an article, as one of several in a document.
--: Options = { prefix = Optional(String), pictures = Optional(filling_css.Pictures), is_stepped = Optional(Function({ String }, { Boolean })), documents = Optional(Function({ String }, { String })), is_drawn = Optional(Function({ String }, { Boolean })), is_written = Optional(Function({ String }, { Boolean })), rows = Function({ things.Table }, { Number, Number }), is_unseen = Optional(Boolean) }

-- Encodes a key as a part of an id: unique for each key, and without spaces, which ids can't contain. Most keys don't change.
-- "\0" is kept, because HTML can't contain it.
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
	page_down = "PageDown", home = "Home", ["end"] = "End", backspace = "Backspace", tab = "Tab", media_play = "MediaPlayPause", media_previous = "MediaTrackPrevious", media_next = "MediaTrackNext" }
--: is(KEYS, Map(String, String))
for small, large in ("aA bB cC dD eE fF gG hH iI jJ kK lL mM nN oO pP qQ rR sS tT uU vV wW xX yY zZ"):gmatch("(%l)(%u)") do KEYS[small] = large end
for i = 1, 12 do KEYS[("f%d"):format(i)] = ("F%d"):format(i) end

-- In the format of aria-keyshortcuts: the names of KeyboardEvent.key, with letters as printed on keys.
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
-- Attributes whose value is nil are left out.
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

-- The class attribute: the names of the rule and the states.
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

-- look: all rules. asks: the attributes of the last field that requests the focus. before: the prefix of the ids that are being
-- written. thing: creates the elements of a thing; here because things can be nested in each other.
--: Writing = { look = looks.Sheet, options = Options, asks = Optional(Attributes), before = String, is_in_list = Boolean, thing = Function({ Writing, things.Thing }, { List(Piece) }) }

local function field_of(on, el, id)
	--: is(on, Writing)
	--: is(el, things.Field)
	--: is(id, String)
	local all, text = attributes():add("id", id):add("class", class(el.look, el.states)), el.field:text()
	all:on("readonly", not el.field:can_change())
	if el.field.asks then on.asks = all end
	if el.field:has_lines() then return element("textarea", all:add("aria-label", el.label):add("data-letters", el.letters).list, { words(text) }, { is = "thing", thing = el, before = on.before }) end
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

-- The content of something that can be pressed. The text only gets its own element if there's something beside it.
local function written_on(on, text, picture, mark)
	--: is(on, Writing)
	--: is(text, String)
	--: is(picture, Optional(String))
	--: is(mark, Boolean)
	if not picture and not mark then return { words(text) } end
	if picture and text == "" and not mark then return { picture_of(on, picture, attributes(), "", nil) } end
	local span = element("span", {}, { words(text) })
	return picture and { picture_of(on, picture, attributes(), "", nil), span } or { span }
end
--: is_function(written_on, { Writing, String, Optional(String), Boolean }, { List(Piece) })

-- id: of the menu; top: of the outermost menu. Without a script, choosing an item closes all of them, unless
-- it's disabled.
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
		local all, more, opens, inner = attributes():add("class", class(nil, one.states)):add("role", one.checked and "menuitemcheckbox" or "menuitem"):add("type", "button"), one.items, one.opens, id .. "//" .. id_of(one.key)
		if one.checked then all:add("aria-checked", one.checked) end
		if one.off then all:add("aria-disabled", "true")
		elseif more then all:add("aria-haspopup", "menu"):add("popovertarget", inner)
		elseif opens then all:add("command", "show-modal"):add("commandfor", dialog_id(on.options, opens))
		else all:add("popovertarget", top):add("popovertargetaction", "hide") end
		-- The first item gets the focus when the menu opens, as in a window.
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

-- The elements of a menu, next to the one it belongs to.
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


-- The style of a plane's element, which base.css uses: its size, and the width at which it's shown.
-- The last waves and their outlines: the same one is asked for each time its slider moves.
--: Outline = {
--:   wave = toolbars.Wave,
--:   shape = String,
--: }
local outlines = {} --: is(outlines, List(Outline))
-- The outline of a waveform as a CSS polygon() in shares of the slider: along the largest samples and back along the least ones; a thin line where the
-- sound is silent or not known.
function M.wave_shape(wave)
	--: is(wave, toolbars.Wave)
	for _, one in ipairs(outlines) do
		if one.wave == wave then return one.shape end
	end
	local columns, above, below = wave.columns or {}, {}, {} --: is(above, List(String)); is(below, List(String))
	local count = math.floor(#columns / 2)
	local function percent(share)
		--: is(share, Number)
		return math.floor(share * 1000 + 0.5) / 10 .. "%"
	end
	--: is_function(percent, { Number }, { String })
	for i = 1, count do
		local x = (i - 0.5) / count * wave.share
		if x > 1 then break end
		local low, high = columns[2 * i - 1] or 0, columns[2 * i] or 0
		above[#above + 1] = percent(x) .. " " .. percent(math.min(0.48, 0.5 - high / 254))
		below[#below + 1] = percent(x) .. " " .. percent(math.max(0.52, 0.5 - low / 254))
	end
	local points = { "0% 48%" } --: is(points, List(String))
	for _, point in ipairs(above) do points[#points + 1] = point end
	if wave.share < 1 then points[#points + 1] = percent(wave.share) .. " 48%" end
	points[#points + 1] = "100% 48%"
	points[#points + 1] = "100% 52%"
	if wave.share < 1 then points[#points + 1] = percent(wave.share) .. " 52%" end
	for i = #below, 1, -1 do points[#points + 1] = below[i] or "" end
	points[#points + 1] = "0% 52%"
	local shape = "polygon(" .. table.concat(points, ", ") .. ")"
	if #outlines >= 4 then table.remove(outlines, 1) end
	outlines[#outlines + 1] = { wave = wave, shape = shape }
	return shape
end
--: is_function(M.wave_shape, { toolbars.Wave }, { String })

function M.plane_style(el, pictures)
	--: is(el, things.Plane); is(pictures, Optional(filling_css.Pictures))
	local plane, wide = el.plane, ""
	local inner = plane.inner
	if inner and plane.fits then
		local across, down = ("100cqw * %d / %d"):format(el.w, math.max(1, math.floor(inner.w))), ("100cqh * %d / %d"):format(el.w, math.max(1, math.floor(inner.h)))
		if plane.fits == "wide" then wide = "; --wide: calc(" .. across .. ")"
		elseif plane.fits == "original" then wide = ("; --wide: %dpx"):format(el.w)
		else wide = "; --wide: " .. (plane.fits == "cover" and "max(" or "min(") .. (plane.fits == "whole" and ("%dpx, "):format(el.w) or "") .. across .. ", " .. down .. ")" end
	elseif plane.fits == "wide" then wide = "; --wide: 100%"
	elseif plane.fits == "all" then wide = ("; --wide: min(100cqw, 100cqh * %d / %d)"):format(el.w, el.h)
	elseif plane.fits == "cover" then wide = ("; scrollbar-width: none; --wide: max(100cqw, 100cqh * %d / %d)"):format(el.w, el.h)
	elseif plane.fits == "original" then wide = ("; --wide: %dpx"):format(el.w)
	elseif not plane.fits then wide = ("; --wide: calc(%dpx * %d / 1000000)"):format(el.w, math.floor(plane.scale * 1000000 + 0.5)) end
	-- While an area is being drawn, touches draw instead of scrolling.
	return ("--w: %d; --h: %d"):format(el.w, el.h) .. wide .. (plane:gives() and "; touch-action: none" or "") .. (el.fills and pictures and "; " .. filling_css.fills(el.fills, pictures) or "")
end
--: is_function(M.plane_style, { things.Plane, Optional(filling_css.Pictures) }, { String })

-- The style that positions something on a plane.
local function place_on(el, at)
	--: is(el, things.Plane)
	--: is(at, planes.Area)
	return ("margin-left: calc(100%% * %d / %d); margin-top: calc(100%% * %d / %d); width: calc(100%% * %d / %d); height: calc(100%% * %d / %d)")
		-- Percentages in margins always refer to the width.
		:format(at.x, el.w, at.y, el.w, at.w, el.w, at.h, el.h)
end

local function mark_of(el, mark, before)
	--: is(el, things.Plane)
	--: is(mark, planes.Mark)
	--: is(before, String)
	local states, list = {}, el.list
	--: is(states, List(String))
	for i, state in ipairs(mark.states or {}) do states[i] = state end
	-- This has no ARIA equivalent, because it's hidden from screen readers.
	if list and list.o.choice:has(mark.key) then states[#states + 1] = "is-chosen" end
	return element("span", attributes():add("id", before .. id_of(mark.key)):add("class", class(mark.look, states)):add("style", place_on(el, { x = mark.x, y = mark.y, w = mark.w, h = mark.h })).list, mark.text and mark.text ~= "" and { words(mark.text) } or {})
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
	-- The script draws in it what lies over the picture (in_page.planes).
	if el.over then inside[#inside + 1] = element("svg", { { "aria-hidden", "true" } }, {}) end
	for _, mark in ipairs(el.marks or {}) do inside[#inside + 1] = mark_of(el, mark, id .. "/") end
	if area then inside[#inside + 1] = element("b", attributes():add("style", place_on(el, area)).list, {}) end
	return element("figure", all:add("role", "group"):add("aria-label", el.label):add("tabindex", "0"):add("style", M.plane_style(el, on.options.pictures)).list, { element("span", {}, inside) }, from)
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
	for i, cell in ipairs(el.row(id, on.options.is_unseen or false)) do
		local inside = cell.thing
		on.before = own .. "/" .. id_of(cell.look.name or "") .. "/"
		cells[i] = element("td", attributes():add("class", class(cell.look, cell.states)).list, inside and on.thing(on, inside) or { words(cell.text or "") })
	end
	on.before, on.is_in_list = before, false
	local all = attributes():add("id", own):add("class", class(el.row_look, states and states(id))):add("aria-rowindex", ("%d"):format(index + 1)):add("draggable", el.can_drag and "true" or nil)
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
	-- Tab moves to the active row, or to the whole table if that row isn't in the page.
	all:add("aria-keyshortcuts", keys ~= "" and keys or nil):add("tabindex", list and (reached and "-1" or "0") or nil)
	return with_menu(on, element("table", all.list, { element("thead", {}, { element("tr", {}, heads) }), element("tbody", {}, rows) }, { is = "thing", thing = el, before = on.before }),
		el.menu, el.name, own)
end
--: is_function(table_of, { Writing, things.Table }, { List(Piece) })

-- before: the prefix of their ids.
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

-- A checkbox or radio button with its text. name: of the radio group; value: of the radio button in it. label: its name if it isn't the text.
local function check_of(all, states, text, checked, off, name, value, from, label)
	--: is(all, Attributes)
	--: is(states, Optional(List(String)))
	--: is(text, String)
	--: is(checked, Boolean)
	--: is(off, Optional(Boolean))
	--: is(name, Optional(String))
	--: is(value, Optional(String))
	--: is(from, From); is(label, Optional(String))
	return element("label", all.list, { element("input", attributes():add("aria-label", label):add("class", class(nil, states)):add("type", name and "radio" or "checkbox"):add("name", name)
		:add("value", value):on("checked", checked):on("disabled", off).list, {}, from), element("span", {}, { words(text) }) })
end
--: is_function(check_of, { Attributes, Optional(List(String)), String, Boolean, Optional(Boolean), Optional(String), Optional(String), From, Optional(String) }, { Piece })

local function choose_of(on, el, id)
	--: is(on, Writing)
	--: is(el, things.Choose)
	--: is(id, String)
	local source, children, all = el.source, {}, attributes():add("id", id):add("class", class(el.look, el.states))
	--: is(children, List(Piece))
	if things.is_spread(el, on.look) then
		for i = 1, source.count() do
			local key = source.key_at(i)
			if key then children[#children + 1] = check_of(attributes(), nil, source.name(key), key == el.value, el.off, id, key, { is = "one", of = el, key = key }, nil) end
		end
		return element("fieldset", all:add("role", "radiogroup"):add("aria-label", el.label):on("disabled", el.off).list, children, { is = "thing", thing = el, before = on.before })
	end
	-- Otherwise, the browser would select the first option.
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
		all:add("type", "button"):add("tabindex", on.is_in_list and "-1" or nil):on("disabled", el.off):add("aria-label", el.label ~= el.text and el.label or nil):add("title", el.text == "" and el.label or nil):add("aria-keyshortcuts", keys ~= "" and keys or nil)
		if items then all:add("aria-haspopup", "menu"):add("popovertarget", "menu:" .. id)
		elseif opens then all:add("command", "show-modal"):add("commandfor", dialog_id(on.options, opens))
		elseif closes then all:add("command", "close"):add("commandfor", dialog_id(on.options, closes)) end
		return with_menu(on, element("button", all.list, written_on(on, el.text, el.picture, items ~= nil), from), items, el.label or el.text, id)
	elseif el.kind == "range" then
		-- With 100 for all of it, an arrow key goes 1 further in every browser.
		all:add("type", "range"):add("tabindex", on.is_in_list and "-1" or nil):add("min", "0"):add("max", "100"):add("step", "any"):add("value", ("%d"):format(math.floor(el.value * 100)))
		-- Its waveform: ui.styles clips the track with --wave and colors it up to --at.
		local wave = el.wave
		if wave and wave.columns then all:add("data-wave", "1"):add("style", "--at: " .. math.floor(el.value * 1000 + 0.5) / 10 .. "%; --wave: " .. M.wave_shape(wave)) end
		return { element("input", all:add("aria-label", el.label):add("aria-valuetext", el.text):on("disabled", el.off).list, {}, from) }
	elseif el.kind == "meter" then
		-- ui.styles fills it up to --at.
		local share = math.max(0, math.min(1, el.value))
		all:add("role", "meter"):add("aria-label", el.label):add("aria-valuemin", "0"):add("aria-valuemax", "100"):add("aria-valuenow", ("%d"):format(math.floor(share * 100 + 0.5))):add("aria-valuetext", el.text)
		return { element("span", all:add("style", "--at: " .. math.floor(share * 1000 + 0.5) / 10 .. "%").list, {}, from) }
	elseif el.kind == "field" then return { field_of(on, el, id) }
	elseif el.kind == "check" then
		local states = {}
		--: is(states, List(String))
		if el.checked == "mixed" then states[1] = "mixed" end
		for _, state in ipairs(el.states or {}) do states[#states + 1] = state end
		return { check_of(attributes():add("id", id):add("class", class(el.look, states)), states, el.text, el.checked == "true", el.off, nil, nil, from, el.label) }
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
		local documents, is_drawn, is_written = on.options.documents, on.options.is_drawn, on.options.is_written
		-- One without a label is a picture of what is named beside it.
		if is_written and is_written(el.document) and el.label == "" then return { element("div", all:add("role", "document"):add("aria-hidden", "true").list, {}, from) } end
		if is_written and is_written(el.document) then return { element("div", all:add("role", "document"):add("aria-label", el.label):add("tabindex", "0").list, {}, from) } end
		if is_drawn and is_drawn(el.document) then return { element("canvas", all:add("role", "img"):add("aria-label", el.label):add("tabindex", "0").list, {}, from) } end
		if not documents then error("nobody has said where the document " .. el.document .. " is", 0) end
		if el.look then error("the document " .. el.document .. " looks as it says itself, not as a look does", 0) end
		local address = documents(el.document)
		-- A different server could return anything.
		if address:find("^[/\\][/\\]") or address:find("^[%w+.-]*:") or address:find("[%z\1-\32]") then error("a document has to be on the same server, not at " .. address, 0) end
		-- The sandbox prevents any scripts in it from running.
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
