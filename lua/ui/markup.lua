-- Converts a description (ui.page_description) to HTML: elements with attributes, children and texts, as data. ui.page writes them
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
local filling_css = require("ui.object_fit_css")
local looks = require("ui.style_sheets")
local planes = require("ui.zoomable_plane")
local things = require("ui.page_description")
local toolbars = require("ui.toolbar")

local M = {}

-- address: the URL for the browser; w, h: the original size in CSS pixels.
--: local Picture = filling_css.PictureResource

-- Attributes without a value have "".
--: Attribute = { String, String }
--: ElementOrigin = OneOf(
--:   { discriminator = "thing", page_element = things.PageElement, id_prefix = String }, { discriminator = "item", item = things.MenuItem },
--:   { discriminator = "row", table = things.TableElement, id = String, id_prefix = String },
--:   { discriminator = "one", choice_element = things.SingleChoiceElement, key = String }, { discriminator = "dialog", dialog = things.DialogElement })
--: Element = {
--:   discriminator = "element", tag = String, attributes = List(Attribute), children = List(HtmlNode),
--:   element_origin = Optional(ElementOrigin),
--: }
--: Words = { discriminator = "words", text = String }
--: HtmlNode = OneOf(Element, Words)

-- pictures(name): the program's picture with this name. is_stepped(name): whether that of a plane is available in tiles, which the script puts into a <picture> while scrolling. documents(name): the address of a frame with the document, on the same server (pages.sandboxed_iframe). is_drawn(name): the script draws the document (page/drawn.js), so it's a canvas; is_written(name): or fills it with elements, so it's a <div>. rows(table) -> the first and the last row to include; the markup
-- states the total. is_unseen: as for the rows of ui.page_description' Table.
-- prefix: what all ids begin with. A page that has one is in an article, as one of several in a document.
--: MarkupOptions = {
--:   prefix = Optional(String), pictures = Optional(filling_css.GetPictureResource), is_stepped = Optional(Function({ String }, { Boolean })),
--:   documents = Optional(Function({ String }, { String })), is_drawn = Optional(Function({ String }, { Boolean })),
--:   is_written = Optional(Function({ String }, { Boolean })), rows = Function({ things.TableElement }, { Number, Number }),
--:   is_unseen = Optional(Boolean),
--: }

-- Encodes a key as a part of an id: unique for each key, and without spaces, which ids can't contain. Most keys don't change.
-- "\0" is kept, because HTML can't contain it.
local function id_of(key)
	--: is(key, String)
	--: returns(String)
	if key == "" then return "%" end
	if not key:find("[%s%c%%/:+]") then return key end
	return (key:gsub("%%", "%%25"):gsub("/", "%%2F"):gsub(":", "%%3A"):gsub("%+", "%%2B"):gsub(" ", "+")
		:gsub("\t", "%%09"):gsub("\n", "%%0A"):gsub("\v", "%%0B"):gsub("\f", "%%0C"):gsub("\r", "%%0D"))
end
local function dialog_id(o, key)
	--: is(o, MarkupOptions)
	--: is(key, String)
	--: returns(String)
	return (o.prefix or "") .. "dialog:" .. id_of(key)
end

local KEYS = { ctrl = "Control", alt = "Alt", shift = "Shift", super = "Meta", delete = "Delete", enter = "Enter", escape = "Escape",
	space = "Space", up = "ArrowUp", down = "ArrowDown", left = "ArrowLeft", right = "ArrowRight", page_up = "PageUp",
	page_down = "PageDown", home = "Home", ["end"] = "End", backspace = "Backspace", tab = "Tab", media_play = "MediaPlayPause", media_previous = "MediaTrackPrevious", media_next = "MediaTrackNext" }
--: is(KEYS, Map(String, String))
for small, large in ("aA bB cC dD eE fF gG hH iI jJ kK lL mM nN oO pP qQ rR sS tT uU vV wW xX yY zZ"):gmatch("(%l)(%u)") do KEYS[small] = large end
for i = 1, 12 do KEYS[("f%d"):format(i)] = ("F%d"):format(i) end

-- In the format of aria-keyshortcuts: the names of KeyboardEvent.key, with letters as printed on keys.
local function shortcuts(keys)
	--: is(keys, Optional(List(String)))
	--: returns(String)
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
	--: returns(HtmlNode)
	return { discriminator = "words", text = text }
end


local function element(tag, attributes, children, from)
	--: is(tag, String)
	--: is(attributes, List(Attribute))
	--: is(children, List(HtmlNode))
	--: is(from, Optional(ElementOrigin))
	--: returns(HtmlNode)
	return { discriminator = "element", tag = tag, attributes = attributes, children = children, element_origin = from }
end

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
	--: returns(Attributes)
	if value then
		local attribute = { name, value }
		--: is(attribute, Attribute)
		self.list[#self.list + 1] = attribute
	end
	return self
end

function Attributes:on(name, so)
	--: is(name, String)
	--: is(so, Optional(Boolean))
	--: returns(Attributes)
	return self:add(name, so and "" or nil)
end

-- The class attribute: the names of the rule and the states.
local function class(look, states)
	--: is(look, Optional(looks.StyleRule))
	--: is(states, Optional(List(String)))
	--: returns(Optional(String))
	local names = {}
	--: is(names, List(String))
	local name = look and look.name
	if name then names[1] = name end
	for _, state in ipairs(states or {}) do names[#names + 1] = state end
	return #names > 0 and table.concat(names, " ") or nil
end

-- look: all rules. asks: the attributes of the last field that requests the focus. before: the prefix of the ids that are being
-- written. thing: creates the elements of a thing; here because things can be nested in each other.
--: Writing = {
--:   look = looks.StyleSheet, options = MarkupOptions, asks = Optional(Attributes), before = String, is_in_list = Boolean,
--:   thing = Function({ Writing, things.PageElement }, { List(HtmlNode) }),
--: }

local function field_of(on, el, id)
	--: is(on, Writing)
	--: is(el, things.FieldElement)
	--: is(id, String)
	--: returns(HtmlNode)
	local all, text = attributes():add("id", id):add("class", class(el.style_rule, el.state_names)), el.text_field:get_text()
	all:on("readonly", not el.text_field:is_editable())
	if el.text_field.is_focus_requested then on.asks = all end
	if el.text_field:is_multiline() then return element("textarea", all:add("aria-label", el.accessible_name):add("data-letters", el.font_family).list, { words(text) }, { discriminator = "thing", page_element = el, id_prefix = on.before }) end
	local input = element("input", all:add("type", el.text_field.edited_text.password and "password" or el.is_search_field and "search" or "text"):add("aria-label", el.accessible_name):add("value", text):add("autocomplete", "off").list, {}, { discriminator = "thing", page_element = el, id_prefix = on.before })
	return el.is_search_field and element("search", {}, { input }) or input
end

-- from: nil if it belongs to something else.
local function picture_of(on, name, all, label, from)
	--: is(on, Writing)
	--: is(name, String)
	--: is(all, Attributes)
	--: is(label, String)
	--: is(from, Optional(ElementOrigin))
	--: returns(HtmlNode)
	local pictures = on.options.pictures
	local picture = pictures and pictures(name) or error("nobody handed over the picture " .. name, 0)
	return element("img", all:add("src", picture.url):add("alt", label):add("width", ("%d"):format(picture.width)):add("height", ("%d"):format(picture.height)).list, {}, from)
end

-- The content of something that can be pressed. The text only gets its own element if there's something beside it.
local function written_on(on, text, picture, mark)
	--: is(on, Writing)
	--: is(text, String)
	--: is(picture, Optional(String))
	--: is(mark, Boolean)
	--: returns(List(HtmlNode))
	if not picture and not mark then return { words(text) } end
	if picture and text == "" and not mark then return { picture_of(on, picture, attributes(), "", nil) } end
	local span = element("span", {}, { words(text) })
	return picture and { picture_of(on, picture, attributes(), "", nil), span } or { span }
end

-- id: of the menu; top: of the outermost menu. Without a script, choosing an item closes all of them, unless
-- it's disabled.
local function menu_of(on, items, name, id, top)
	--: is(on, Writing)
	--: is(items, List(things.MenuItem))
	--: is(name, String)
	--: is(id, String)
	--: is(top, String)
	--: returns(HtmlNode)
	local html_nodes, first = {}, true
	--: is(html_nodes, List(HtmlNode))
	for _, item in ipairs(items) do
		if item.has_separator_above then html_nodes[#html_nodes + 1] = element("li", { { "role", "separator" } }, {}) end
		local all, more, opens, inner = attributes():add("class", class(nil, item.state_names)):add("role", item.checked_state and "menuitemcheckbox" or "menuitem"):add("type", "button"), item.list_submenu_items, item.opened_dialog_key, id .. "//" .. id_of(item.key)
		if item.checked_state then all:add("aria-checked", item.checked_state) end
		if item.is_disabled then all:add("aria-disabled", "true")
		elseif more then all:add("aria-haspopup", "menu"):add("popovertarget", inner)
		elseif opens then all:add("command", "show-modal"):add("commandfor", dialog_id(on.options, opens))
		else all:add("popovertarget", top):add("popovertargetaction", "hide") end
		-- The first item gets the focus when the menu opens, as in a window.
		all:on("autofocus", first)
		first = false
		local children = { element("button", all.list, written_on(on, item.text, nil, (more or item.checked_state) ~= nil), { discriminator = "item", item = item }) }
		--: is(children, List(HtmlNode))
		if more and not item.is_disabled then children[2] = menu_of(on, more(), item.text, inner, top) end
		html_nodes[#html_nodes + 1] = element("li", { { "role", "none" } }, children)
	end
	return element("menu", { { "id", id }, { "role", "menu" }, { "aria-label", name }, { "popover", "" } }, html_nodes)
end

-- The elements of a menu, next to the one it belongs to.
local function with_menu(on, piece, items, name, id)
	--: is(on, Writing)
	--: is(piece, HtmlNode)
	--: is(items, Optional(Function({}, { List(things.MenuItem) })))
	--: is(name, String)
	--: is(id, String)
	--: returns(List(HtmlNode))
	if not items then return { piece } end
	return { piece, menu_of(on, items(), name, "menu:" .. id, "menu:" .. id) }
end


-- The style of a plane's element, which base.css uses: its size, and the width at which it's shown.
-- The last waves and their outlines: the same one is asked for each time its slider moves.
--: Outline = {
--:   wave = toolbars.Waveform,
--:   shape = String,
--: }
local outlines = {} --: is(outlines, List(Outline))
-- The outline of a waveform as a CSS polygon() in shares of the slider: along the largest samples and back along the least ones; a thin line where the
-- sound is silent or not known.
function M.wave_shape(wave)
	--: is(wave, toolbars.Waveform)
	--: returns(String)
	for _, outline in ipairs(outlines) do
		if outline.wave == wave then return outline.shape end
	end
	local columns, above, below = wave.samples or {}, {}, {} --: is(above, List(String)); is(below, List(String))
	local count = math.floor(#columns / 2)
	local function percent(share)
		--: is(share, Number)
		--: returns(String)
		return math.floor(share * 1000 + 0.5) / 10 .. "%"
	end
	for i = 1, count do
		local x = (i - 0.5) / count * wave.known_fraction
		if x > 1 then break end
		local low, high = columns[2 * i - 1] or 0, columns[2 * i] or 0
		above[#above + 1] = percent(x) .. " " .. percent(math.min(0.48, 0.5 - high / 254))
		below[#below + 1] = percent(x) .. " " .. percent(math.max(0.52, 0.5 - low / 254))
	end
	local points = { "0% 48%" } --: is(points, List(String))
	for _, point in ipairs(above) do points[#points + 1] = point end
	if wave.known_fraction < 1 then points[#points + 1] = percent(wave.known_fraction) .. " 48%" end
	points[#points + 1] = "100% 48%"
	points[#points + 1] = "100% 52%"
	if wave.known_fraction < 1 then points[#points + 1] = percent(wave.known_fraction) .. " 52%" end
	for i = #below, 1, -1 do points[#points + 1] = below[i] or "" end
	points[#points + 1] = "0% 52%"
	local shape = "polygon(" .. table.concat(points, ", ") .. ")"
	if #outlines >= 4 then table.remove(outlines, 1) end
	outlines[#outlines + 1] = { wave = wave, shape = shape }
	return shape
end

function M.plane_style(el, pictures)
	--: is(el, things.PlaneElement); is(pictures, Optional(filling_css.GetPictureResource))
	--: returns(String)
	local plane, wide = el.plane_view, ""
	local inner = plane.fitted_area
	if inner and plane.fit_mode then
		local across, down = ("100cqw * %d / %d"):format(el.content_width, math.max(1, math.floor(inner.width))), ("100cqh * %d / %d"):format(el.content_width, math.max(1, math.floor(inner.height)))
		if plane.fit_mode == "wide" then wide = "; --wide: calc(" .. across .. ")"
		elseif plane.fit_mode == "original" then wide = ("; --wide: %dpx"):format(el.content_width)
		else wide = "; --wide: " .. (plane.fit_mode == "cover" and "max(" or "min(") .. (plane.fit_mode == "whole" and ("%dpx, "):format(el.content_width) or "") .. across .. ", " .. down .. ")" end
	elseif plane.fit_mode == "wide" then wide = "; --wide: 100%"
	elseif plane.fit_mode == "all" then wide = ("; --wide: min(100cqw, 100cqh * %d / %d)"):format(el.content_width, el.content_height)
	elseif plane.fit_mode == "cover" then wide = ("; scrollbar-width: none; --wide: max(100cqw, 100cqh * %d / %d)"):format(el.content_width, el.content_height)
	elseif plane.fit_mode == "original" then wide = ("; --wide: %dpx"):format(el.content_width)
	elseif not plane.fit_mode then wide = ("; --wide: calc(%dpx * %d / 1000000)"):format(el.content_width, math.floor(plane.scale * 1000000 + 0.5)) end
	-- While an area is being drawn, touches draw instead of scrolling.
	return ("--w: %d; --h: %d"):format(el.content_width, el.content_height) .. wide .. (plane:is_selecting_area() and "; touch-action: none" or "") .. (el.background_images and pictures and "; " .. filling_css.format_background_declarations(el.background_images, pictures) or "")
end

-- The style that positions something on a plane.
local function place_on(el, at)
	--: is(el, things.PlaneElement)
	--: is(at, planes.PlaneArea)
	--: returns(String)
	return ("margin-left: calc(100%% * %d / %d); margin-top: calc(100%% * %d / %d); width: calc(100%% * %d / %d); height: calc(100%% * %d / %d)")
		-- Percentages in margins always refer to the width.
		:format(at.x, el.content_width, at.y, el.content_width, at.width, el.content_width, at.height, el.content_height)
end

local function mark_of(el, mark, before)
	--: is(el, things.PlaneElement)
	--: is(mark, planes.PlaneMark)
	--: is(before, String)
	--: returns(HtmlNode)
	local states, list = {}, el.list_box
	--: is(states, List(String))
	for i, state in ipairs(mark.state_names or {}) do states[i] = state end
	-- This has no ARIA equivalent, because it's hidden from screen readers.
	if list and list.list_options.list_selection:is_key_selected(mark.key) then states[#states + 1] = "is-chosen" end
	return element("span", attributes():add("id", before .. id_of(mark.key)):add("class", class(mark.style_rule, states)):add("style", place_on(el, { x = mark.x, y = mark.y, width = mark.width, height = mark.height })).list, mark.text and mark.text ~= "" and { words(mark.text) } or {})
end

local function plane_of(on, el, all, from, id)
	--: is(on, Writing)
	--: is(el, things.PlaneElement)
	--: is(all, Attributes)
	--: is(from, ElementOrigin)
	--: is(id, String)
	--: returns(HtmlNode)
	local name, inside = el.picture_name, {}
	--: is(inside, List(HtmlNode))
	if el.plane_view.is_focus_requested then on.asks = all end
	local area = el.plane_view:get_visible_selected_area()
	local is_stepped = on.options.is_stepped
	if name and is_stepped and is_stepped(name) then inside[1] = element("picture", {}, {}) elseif name then inside[1] = picture_of(on, name, attributes(), "", nil) end
	-- The script draws in it what lies over the picture (browser_client.planes).
	if el.overlay then inside[#inside + 1] = element("svg", { { "aria-hidden", "true" } }, {}) end
	for _, mark in ipairs(el.marks or {}) do inside[#inside + 1] = mark_of(el, mark, id .. "/") end
	if area then inside[#inside + 1] = element("b", attributes():add("style", place_on(el, area)).list, {}) end
	return element("figure", all:add("role", "group"):add("aria-label", el.accessible_name):add("tabindex", "0"):add("style", M.plane_style(el, on.options.pictures)).list, { element("span", {}, inside) }, from)
end

local function row_of(on, el, id, index)
	--: is(on, Writing)
	--: is(el, things.TableElement)
	--: is(id, String)
	--: is(index, Number)
	--: returns(HtmlNode)
	local cells, list, states, before = {}, el.list_box, el.get_row_state_names, on.before
	--: is(cells, List(HtmlNode))
	local own = before .. id_of(el.key) .. "/" .. id_of(id)
	-- Tab gets to the active row, not to each link in all of them.
	on.is_in_list = list ~= nil
	for i, cell in ipairs(el.create_row_cells(id, on.options.is_unseen or false)) do
		local inside = cell.page_element
		on.before = own .. "/" .. id_of(cell.style_rule.name or "") .. "/"
		cells[i] = element("td", attributes():add("class", class(cell.style_rule, cell.state_names)).list, inside and on.thing(on, inside) or { words(cell.text or "") })
	end
	on.before, on.is_in_list = before, false
	local all = attributes():add("id", own):add("class", class(el.row_style_rule, states and states(id))):add("aria-rowindex", ("%d"):format(index + 1)):add("draggable", el.is_row_draggable and "true" or nil)
	if list then
		local level = list.list_options.get_tree_position
		if level then
			local at, is_open = level(id)
			if at then all:add("aria-level", ("%d"):format(at.depth)):add("aria-posinset", ("%d"):format(at.sibling_index)):add("aria-setsize", ("%d"):format(at.sibling_count)) end
			if is_open ~= nil then all:add("aria-expanded", is_open and "true" or "false") end
		end
		all:add("aria-selected", list.list_options.list_selection:is_key_selected(id) and "true" or "false"):add("tabindex", list.list_options.list_selection.active_key == id and "0" or "-1")
	end
	return element("tr", all.list, cells, { discriminator = "row", table = el, id = id, id_prefix = before })
end

local function table_of(on, el)
	--: is(on, Writing)
	--: is(el, things.TableElement)
	--: returns(List(HtmlNode))
	local heads, rows, count, list = {}, {}, el.item_source.count_items(), el.list_box
	--: is(heads, List(HtmlNode))
	--: is(rows, List(HtmlNode))
	for i, column in ipairs(el.columns) do heads[i] = element("th", { { "scope", "col" } }, { words(column.name) }) end
	local own, reached, from, to = on.before .. id_of(el.key), false, on.options.rows(el)
	for i = from, math.min(count, to) do
		local id = el.item_source.find_key_at(i)
		if id then
			rows[#rows + 1] = row_of(on, el, id, i)
			reached = reached or list ~= nil and list.list_options.list_selection.active_key == id
		end
	end
	local all = attributes():add("id", own):add("class", class(el.style_rule, el.state_names)):add("role", list and (list.list_options.get_tree_position and "treegrid" or "grid") or nil):add("aria-label", el.accessible_name)
		:add("aria-multiselectable", list and "true" or nil):add("aria-rowcount", ("%d"):format(count + 1))
	local keys = shortcuts(el.shortcuts)
	-- Tab moves to the active row, or to the whole table if that row isn't in the page.
	all:add("aria-keyshortcuts", keys ~= "" and keys or nil):add("tabindex", list and (reached and "-1" or "0") or nil)
	return with_menu(on, element("table", all.list, { element("thead", {}, { element("tr", {}, heads) }), element("tbody", {}, rows) }, { discriminator = "thing", page_element = el, id_prefix = on.before }),
		el.list_menu_items, el.accessible_name, own)
end

-- before: the prefix of their ids.
local function all_of(on, children, before)
	--: is(on, Writing)
	--: is(children, List(things.PageElement))
	--: is(before, String)
	--: returns(List(HtmlNode))
	local html_nodes, outer = {}, on.before
	--: is(html_nodes, List(HtmlNode))
	on.before = before
	for _, child in ipairs(children) do
		for _, piece in ipairs(on.thing(on, child)) do html_nodes[#html_nodes + 1] = piece end
	end
	on.before = outer
	return html_nodes
end

-- A checkbox or radio button with its text. name: of the radio group; value: of the radio button in it. label: its name if it isn't the text.
local function check_of(all, states, text, checked, off, name, value, from, label)
	--: is(all, Attributes)
	--: is(states, Optional(List(String)))
	--: is(text, String)
	--: is(checked, Boolean)
	--: is(off, Optional(Boolean))
	--: is(name, Optional(String))
	--: is(value, Optional(String))
	--: is(from, ElementOrigin); is(label, Optional(String))
	--: returns(HtmlNode)
	return element("label", all.list, { element("input", attributes():add("aria-label", label):add("class", class(nil, states)):add("type", name and "radio" or "checkbox"):add("name", name)
		:add("value", value):on("checked", checked):on("disabled", off).list, {}, from), element("span", {}, { words(text) }) })
end

local function choose_of(on, el, id)
	--: is(on, Writing)
	--: is(el, things.SingleChoiceElement)
	--: is(id, String)
	--: returns(HtmlNode)
	local source, children, all = el.item_source, {}, attributes():add("id", id):add("class", class(el.style_rule, el.state_names))
	--: is(children, List(HtmlNode))
	if things.shows_all_options(el, on.look) then
		for i = 1, source.count_items() do
			local key = source.find_key_at(i)
			if key then children[#children + 1] = check_of(attributes(), nil, source.get_name(key), key == el.selected_key, el.is_disabled, id, key, { discriminator = "one", choice_element = el, key = key }, nil) end
		end
		return element("fieldset", all:add("role", "radiogroup"):add("aria-label", el.accessible_name):on("disabled", el.is_disabled).list, children, { discriminator = "thing", page_element = el, id_prefix = on.before })
	end
	-- Otherwise, the browser would select the first option.
	if not el.selected_key then children[1] = element("option", { { "value", "" }, { "hidden", "" }, { "selected", "" } }, {}) end
	for i = 1, source.count_items() do
		local key = source.find_key_at(i)
		if key then
			local value = { "value", key }
			--: is(value, Attribute)
			children[#children + 1] = element("option", key == el.selected_key and { value, { "selected", "" } } or { value }, { words(source.get_name(key)) })
		end
	end
	return element("select", all:add("aria-label", el.accessible_name):on("disabled", el.is_disabled).list, children, { discriminator = "thing", page_element = el, id_prefix = on.before })
end

local function thing(on, el)
	--: is(on, Writing)
	--: is(el, things.PageElement)
	--: returns(List(HtmlNode))
	local id = on.before .. id_of(el.key)
	local all, from = attributes():add("id", id):add("class", class(el.style_rule, el.state_names)), { discriminator = "thing", page_element = el, id_prefix = on.before }
	--: is(from, ElementOrigin)
	if el.discriminator == "heading" then return { element("h1", all.list, { words(el.text) }, from) }
	elseif el.discriminator == "text" then
		local done = el.progress
		if done then
			all:add("role", "progressbar"):add("aria-label", el.accessible_name):add("aria-valuenow", ("%d"):format(math.floor(done * 100))):add("aria-valuetext", el.text)
		else all:add("role", el.live_region_politeness) end
		return { element(el.font_family == "fixed" and "pre" or "p", all.list, { words(el.text) }, from) }
	elseif el.discriminator == "picture" then return { picture_of(on, el.picture_name, all, el.alternative_text, from) }
	elseif el.discriminator == "link" then
		if not things.is_allowed_link_url(el.target_url) then error("a link can't lead to " .. el.target_url, 0) end
		return { element("a", all:add("tabindex", on.is_in_list and "-1" or nil):add("href", el.target_url):add("aria-label", el.accessible_name ~= el.text and el.accessible_name or nil).list, written_on(on, el.text, el.picture_name, false), from) }
	elseif el.discriminator == "button" then
		local keys, items, opens, closes = shortcuts(el.shortcuts), el.list_menu_items, el.opened_dialog_key, el.closed_dialog_key
		all:add("type", "button"):add("tabindex", on.is_in_list and "-1" or nil):on("disabled", el.is_disabled):add("aria-label", el.accessible_name ~= el.text and el.accessible_name or nil):add("title", el.text == "" and el.accessible_name or nil):add("aria-keyshortcuts", keys ~= "" and keys or nil)
		if items then all:add("aria-haspopup", "menu"):add("popovertarget", "menu:" .. id)
		elseif opens then all:add("command", "show-modal"):add("commandfor", dialog_id(on.options, opens))
		elseif closes then all:add("command", "close"):add("commandfor", dialog_id(on.options, closes)) end
		return with_menu(on, element("button", all.list, written_on(on, el.text, el.picture_name, items ~= nil), from), items, el.accessible_name or el.text, id)
	elseif el.discriminator == "range" then
		-- With 100 for all of it, an arrow key goes 1 further in every browser.
		all:add("type", "range"):add("tabindex", on.is_in_list and "-1" or nil):add("min", "0"):add("max", "100"):add("step", "any"):add("value", ("%d"):format(math.floor(el.value * 100)))
		-- Its waveform: ui.styles clips the track with --wave and colors it up to --at.
		local wave = el.waveform
		if wave and wave.samples then all:add("data-wave", "1"):add("style", "--at: " .. math.floor(el.value * 1000 + 0.5) / 10 .. "%; --wave: " .. M.wave_shape(wave)) end
		return { element("input", all:add("aria-label", el.accessible_name):add("aria-valuetext", el.value_text):on("disabled", el.is_disabled).list, {}, from) }
	elseif el.discriminator == "meter" then
		-- ui.styles fills it up to --at.
		local share = math.max(0, math.min(1, el.value))
		all:add("role", "meter"):add("aria-label", el.accessible_name):add("aria-valuemin", "0"):add("aria-valuemax", "100"):add("aria-valuenow", ("%d"):format(math.floor(share * 100 + 0.5))):add("aria-valuetext", el.value_text)
		return { element("span", all:add("style", "--at: " .. math.floor(share * 1000 + 0.5) / 10 .. "%").list, {}, from) }
	elseif el.discriminator == "field" then return { field_of(on, el, id) }
	elseif el.discriminator == "check" then
		local states = {}
		--: is(states, List(String))
		if el.checked_state == "mixed" then states[1] = "mixed" end
		for _, state in ipairs(el.state_names or {}) do states[#states + 1] = state end
		return { check_of(attributes():add("id", id):add("class", class(el.style_rule, states)), states, el.text, el.checked_state == "true", el.is_disabled, nil, nil, from, el.accessible_name) }
	elseif el.discriminator == "one_of" then return { choose_of(on, el, id) }
	elseif el.discriminator == "unfold" then
		local children = { element("summary", {}, { element("span", {}, { words(el.text) }) }) }
		--: is(children, List(HtmlNode))
		local outer = on.before
		on.before = id .. "/"
		for _, piece in ipairs(on.thing(on, el.content)) do children[#children + 1] = piece end
		on.before = outer
		return { element("details", all:on("open", el.is_open).list, children, from) }
	elseif el.discriminator == "group" then
		local menu, before = el.list_menu_items, id .. "/"
		if el.key == "" then
			if menu then error("a group with a menu needs a key", 0) end
			all, before = attributes():add("class", class(el.style_rule, el.state_names)), on.before
		end
		return with_menu(on, element(el.is_navigation and "nav" or "div", all:add("role", (el.accessible_name or menu) and not el.is_navigation and "group" or nil):add("aria-label", el.accessible_name):add("tabindex", menu and "0" or nil).list,
			all_of(on, el.children, before), from), menu, el.accessible_name or "", id)
	elseif el.discriminator == "plane" then return { plane_of(on, el, all, from, id) }
	elseif el.discriminator == "document" then
		local documents, is_drawn, is_written = on.options.documents, on.options.is_drawn, on.options.is_written
		-- One without a label is a picture of what is named beside it.
		if is_written and is_written(el.document_name) and el.accessible_name == "" then return { element("div", all:add("role", "document"):add("aria-hidden", "true").list, {}, from) } end
		if is_written and is_written(el.document_name) then return { element("div", all:add("role", "document"):add("aria-label", el.accessible_name):add("tabindex", "0").list, {}, from) } end
		if is_drawn and is_drawn(el.document_name) then return { element("canvas", all:add("role", "img"):add("aria-label", el.accessible_name):add("tabindex", "0").list, {}, from) } end
		if not documents then error("nobody has said where the document " .. el.document_name .. " is", 0) end
		if el.style_rule then error("the document " .. el.document_name .. " looks as it says itself, not as a look does", 0) end
		local address = documents(el.document_name)
		-- A different server could return anything.
		if address:find("^[/\\][/\\]") or address:find("^[%w+.-]*:") or address:find("[%z\1-\32]") then error("a document has to be on the same server, not at " .. address, 0) end
		-- The sandbox prevents any scripts in it from running.
		return { element("iframe", all:add("src", address):add("title", el.accessible_name):add("sandbox", "allow-same-origin"):add("referrerpolicy", "no-referrer").list, {}, from) }
	else return table_of(on, el) end
end

local function writing(page, o, before)
	--: is(page, things.Page)
	--: is(o, MarkupOptions)
	--: is(before, String)
	--: returns(Writing)
	return { look = page.style_sheet, options = o, asks = nil, before = before, is_in_list = false, thing = thing }
end

function M.nodes_from_page_element(page, el, o, before)
	--: is(page, things.Page)
	--: is(el, things.PageElement)
	--: is(o, MarkupOptions)
	--: is(before, String)
	--: returns(List(HtmlNode))
	return thing(writing(page, o, before), el)
end

function M.row(page, el, id, index, o, before)
	--: is(page, things.Page)
	--: is(el, things.TableElement)
	--: is(id, String)
	--: is(index, Number)
	--: is(o, MarkupOptions)
	--: is(before, String)
	--: returns(HtmlNode)
	return row_of(writing(page, o, before), el, id, index)
end

function M.page(page, o)
	--: is(page, things.Page)
	--: is(o, MarkupOptions)
	--: returns(List(HtmlNode))
	local on, before = writing(page, o, ""), o.prefix or ""
	-- A document has one main at most.
	local html_nodes = { element("header", {}, all_of(on, page.header_elements, before)), element(before == "" and "main" or "section", {}, all_of(on, { page.main_element }, before .. "main:")) }
	--: is(html_nodes, List(HtmlNode))
	local side = things.get_sidebar(page)
	if side then html_nodes[#html_nodes + 1] = element("aside", {}, all_of(on, { side }, before .. "side:")) end
	for _, dialog in ipairs(page.dialogs or {}) do
		html_nodes[#html_nodes + 1] = element("dialog", attributes():add("id", dialog_id(o, dialog.key)):add("class", class(dialog.style_rule, dialog.state_names)):add("aria-label", dialog.accessible_name):on("open", dialog.is_open).list,
			all_of(on, dialog.children, dialog_id(o, dialog.key) .. "/"), { discriminator = "dialog", dialog = dialog })
	end
	local asks = on.asks
	if asks then asks:add("autofocus", "") end
	return html_nodes
end

return M
