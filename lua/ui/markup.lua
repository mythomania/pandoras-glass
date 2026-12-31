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
local code_colors = require("ui.code_colors")
local colorers = require("writing.syntax_highlighter")
local documents = require("documents.document")
local filling_css = require("ui.object_fit_css")
local looks = require("ui.style_sheets")
local planes = require("ui.zoomable_plane")
local texts = require("unicode.text_operations")
local things = require("ui.page_description")
local toolbars = require("ui.toolbar")

local M = {}

-- address: the URL for the browser; w, h: the original size in CSS pixels.
--: local Picture = filling_css.Picture

-- Attributes without a value have "".
--: Attribute = { String, String }
--: ElementOrigin = OneOf({ discriminator = "thing", page_element = things.PageElement, id_prefix = String }, { discriminator = "item", item = things.Item }, { discriminator = "row", table = things.Table, id = String, id_prefix = String }, { discriminator = "one", choice_element = things.Choose, key = String }, { discriminator = "dialog", dialog = things.Dialog })
--: Element = { discriminator = "element", tag = String, attributes = List(Attribute), children = List(HtmlNode), element_origin = Optional(ElementOrigin) }
--: Words = { discriminator = "words", text = String }
--: HtmlNode = OneOf(Element, Words)

-- What stands where in the code of a formatted text, for its colors; nil: nobody knows it, or not yet. pdog.highlighted_code has one, and lets the writer of a page wait for it.
--: GetCodeRanges = Function({ documents.Code }, { Optional(List(colorers.HighlightedRange)) })
--: CodeOptions = { get_code_ranges = Optional(GetCodeRanges) }

-- pictures(name): the program's picture with this name. is_stepped(name): whether that of a plane is available in tiles, which the script puts into a <picture> while scrolling. documents(name): the address of a frame with the document, on the same server (pages.sandboxed_iframe). is_drawn(name): the script draws the document (page/drawn.js), so it's a canvas; is_written(name): or fills it with elements, so it's a <div>. rows(table) -> the first and the last row to include; the markup
-- states the total. is_unseen: as for the rows of ui.page_description' Table.
-- prefix: what all ids begin with. A page that has one is in an article, as one of several in a document.
--: MarkupOptions = { prefix = Optional(String), pictures = Optional(filling_css.Pictures), is_stepped = Optional(Function({ String }, { Boolean })), documents = Optional(Function({ String }, { String })), is_drawn = Optional(Function({ String }, { Boolean })), is_written = Optional(Function({ String }, { Boolean })), rows = Function({ things.Table }, { Number, Number }), is_unseen = Optional(Boolean), get_code_ranges = Optional(GetCodeRanges) }
--: extends(MarkupOptions, CodeOptions)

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
		local one = { name, value }
		--: is(one, Attribute)
		self.list[#self.list + 1] = one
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
	--: is(look, Optional(looks.Rule))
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
--: Writing = { look = looks.Sheet, options = MarkupOptions, asks = Optional(Attributes), before = String, is_in_list = Boolean, thing = Function({ Writing, things.PageElement }, { List(HtmlNode) }) }

local function field_of(on, el, id)
	--: is(on, Writing)
	--: is(el, things.Field)
	--: is(id, String)
	--: returns(HtmlNode)
	local all, text = attributes():add("id", id):add("class", class(el.style_rule, el.states)), el.field:text()
	all:on("readonly", not el.field:can_change())
	if el.field.is_focus_requested then on.asks = all end
	if el.field:has_lines() then return element("textarea", all:add("aria-label", el.label):add("data-letters", el.letters).list, { words(text) }, { discriminator = "thing", page_element = el, id_prefix = on.before }) end
	local input = element("input", all:add("type", el.field.edited_text.password and "password" or el.search and "search" or "text"):add("aria-label", el.label):add("value", text):add("autocomplete", "off").list, {}, { discriminator = "thing", page_element = el, id_prefix = on.before })
	return el.search and element("search", {}, { input }) or input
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
	return element("img", all:add("src", picture.address):add("alt", label):add("width", ("%d"):format(picture.w)):add("height", ("%d"):format(picture.h)).list, {}, from)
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
	--: is(items, List(things.Item))
	--: is(name, String)
	--: is(id, String)
	--: is(top, String)
	--: returns(HtmlNode)
	local out, first = {}, true
	--: is(out, List(HtmlNode))
	for _, one in ipairs(items) do
		if one.line then out[#out + 1] = element("li", { { "role", "separator" } }, {}) end
		local all, more, opens, inner = attributes():add("class", class(nil, one.states)):add("role", one.checked_state and "menuitemcheckbox" or "menuitem"):add("type", "button"), one.items, one.opens, id .. "//" .. id_of(one.key)
		if one.checked_state then all:add("aria-checked", one.checked_state) end
		if one.is_disabled then all:add("aria-disabled", "true")
		elseif more then all:add("aria-haspopup", "menu"):add("popovertarget", inner)
		elseif opens then all:add("command", "show-modal"):add("commandfor", dialog_id(on.options, opens))
		else all:add("popovertarget", top):add("popovertargetaction", "hide") end
		-- The first item gets the focus when the menu opens, as in a window.
		all:on("autofocus", first)
		first = false
		local children = { element("button", all.list, written_on(on, one.text, nil, (more or one.checked_state) ~= nil), { discriminator = "item", item = one }) }
		--: is(children, List(HtmlNode))
		if more and not one.is_disabled then children[2] = menu_of(on, more(), one.text, inner, top) end
		out[#out + 1] = element("li", { { "role", "none" } }, children)
	end
	return element("menu", { { "id", id }, { "role", "menu" }, { "aria-label", name }, { "popover", "" } }, out)
end

-- The elements of a menu, next to the one it belongs to.
local function with_menu(on, piece, items, name, id)
	--: is(on, Writing)
	--: is(piece, HtmlNode)
	--: is(items, Optional(Function({}, { List(things.Item) })))
	--: is(name, String)
	--: is(id, String)
	--: returns(List(HtmlNode))
	if not items then return { piece } end
	return { piece, menu_of(on, items(), name, "menu:" .. id, "menu:" .. id) }
end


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
	--: returns(String)
	for _, one in ipairs(outlines) do
		if one.wave == wave then return one.shape end
	end
	local columns, above, below = wave.columns or {}, {}, {} --: is(above, List(String)); is(below, List(String))
	local count = math.floor(#columns / 2)
	local function percent(share)
		--: is(share, Number)
		--: returns(String)
		return math.floor(share * 1000 + 0.5) / 10 .. "%"
	end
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

function M.plane_style(el, pictures)
	--: is(el, things.Plane); is(pictures, Optional(filling_css.Pictures))
	--: returns(String)
	local plane, wide = el.plane, ""
	local inner = plane.fitted_area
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
	return ("--w: %d; --h: %d"):format(el.w, el.h) .. wide .. (plane:is_selecting_area() and "; touch-action: none" or "") .. (el.background_images and pictures and "; " .. filling_css.format_background_declarations(el.background_images, pictures) or "")
end

-- The style that positions something on a plane.
local function place_on(el, at)
	--: is(el, things.Plane)
	--: is(at, planes.Area)
	--: returns(String)
	return ("margin-left: calc(100%% * %d / %d); margin-top: calc(100%% * %d / %d); width: calc(100%% * %d / %d); height: calc(100%% * %d / %d)")
		-- Percentages in margins always refer to the width.
		:format(at.x, el.w, at.y, el.w, at.w, el.w, at.h, el.h)
end

local function mark_of(el, mark, before)
	--: is(el, things.Plane)
	--: is(mark, planes.PlaneMark)
	--: is(before, String)
	--: returns(HtmlNode)
	local states, list = {}, el.list
	--: is(states, List(String))
	for i, state in ipairs(mark.states or {}) do states[i] = state end
	-- This has no ARIA equivalent, because it's hidden from screen readers.
	if list and list.list_options.choice:is_key_selected(mark.key) then states[#states + 1] = "is-chosen" end
	return element("span", attributes():add("id", before .. id_of(mark.key)):add("class", class(mark.style_rule, states)):add("style", place_on(el, { x = mark.x, y = mark.y, w = mark.w, h = mark.h })).list, mark.text and mark.text ~= "" and { words(mark.text) } or {})
end

local function plane_of(on, el, all, from, id)
	--: is(on, Writing)
	--: is(el, things.Plane)
	--: is(all, Attributes)
	--: is(from, ElementOrigin)
	--: is(id, String)
	--: returns(HtmlNode)
	local name, inside = el.picture, {}
	--: is(inside, List(HtmlNode))
	if el.plane.is_focus_requested then on.asks = all end
	local area = el.plane:area()
	local is_stepped = on.options.is_stepped
	if name and is_stepped and is_stepped(name) then inside[1] = element("picture", {}, {}) elseif name then inside[1] = picture_of(on, name, attributes(), "", nil) end
	-- The script draws in it what lies over the picture (browser_client.planes).
	if el.overlay then inside[#inside + 1] = element("svg", { { "aria-hidden", "true" } }, {}) end
	for _, mark in ipairs(el.marks or {}) do inside[#inside + 1] = mark_of(el, mark, id .. "/") end
	if area then inside[#inside + 1] = element("b", attributes():add("style", place_on(el, area)).list, {}) end
	return element("figure", all:add("role", "group"):add("aria-label", el.label):add("tabindex", "0"):add("style", M.plane_style(el, on.options.pictures)).list, { element("span", {}, inside) }, from)
end

-- Formatted texts -------------------------------------------------------------------------------------

local LOOKS = { emphasized = "em", strong = "strong", struck = "s", underlined = "u", raised = "sup", lowered = "sub", highlighted = "mark" }
--: is(LOOKS, Map(String, String))

-- What a mark becomes. inner_nodes: those of its element, to which the text under the mark is added, unless the element replaces that. closing_words: what follows that text.
--: MarkedPiece = { mark_element = HtmlNode, inner_nodes = List(HtmlNode), replaces_text = Boolean, closing_words = Optional(String) }
--: OpenMark = { opened_mark = documents.Mark, opened_piece = MarkedPiece }

-- The text of a block with its marks, as `around` makes them. Marks can cross each other, elements can't, so one that does is there more than once.
-- code_ranges: what stands where if it's code, in the order of the text, none in another; each part that can have a color is in an element of its own.
local function inline_nodes(text, marks, around, code_ranges)
	--: is(text, String); is(marks, List(documents.Mark)); is(around, Function({ documents.Mark, String }, { MarkedPiece })); is(code_ranges, Optional(List(colorers.HighlightedRange)))
	--: returns(List(HtmlNode))
	local out, open, cuts, seen, ordered, places, replaced_to = {}, {}, { 0 }, { [0] = true }, {}, {}, 0
	--: is(out, List(HtmlNode)); is(open, List(OpenMark)); is(cuts, List(Number)); is(seen, Set(Number)); is(ordered, List(documents.Mark)); is(places, Map(documents.Mark, Number))
	for i, mark in ipairs(marks) do
		ordered[i], places[mark] = mark, i
		for _, at in ipairs({ mark.from_byte, mark.to_byte }) do if not seen[at] then cuts[#cuts + 1], seen[at] = at, true end end
	end
	local syntax_kinds = {}
	--: is(syntax_kinds, Map(Number, String))
	for _, range in ipairs(code_ranges or {}) do
		local kind = code_colors.get_syntax_kind(range.name)
		if kind then
			for _, at in ipairs({ range.from_byte, range.to_byte }) do if not seen[at] then cuts[#cuts + 1], seen[at] = at, true end end
			syntax_kinds[range.from_byte] = kind
		end
	end
	table.sort(cuts, function(a, b) return a < b end)
	-- A mark can begin or end within a range.
	local range_index, ranges = 1, code_ranges or {}
	for _, at in ipairs(cuts) do
		local range = ranges[range_index]
		while range and range.to_byte <= at do
			range_index = range_index + 1
			range = ranges[range_index]
		end
		if range and range.from_byte < at then syntax_kinds[at] = code_colors.get_syntax_kind(range.name) end
	end
	-- Those around others first.
	table.sort(ordered, function(a, b)
		--: is(a, documents.Mark); is(b, documents.Mark)
		if a.from_byte ~= b.from_byte then return a.from_byte < b.from_byte end
		if a.to_byte ~= b.to_byte then return a.to_byte > b.to_byte end
		return (places[a] or 0) < (places[b] or 0)
	end)
	local parts = texts.split_at_bytes(text, cuts)
	local function under(mark)
		--: is(mark, documents.Mark)
		--: returns(String)
		local own = {}
		--: is(own, List(String))
		for i, at in ipairs(cuts) do if at >= mark.from_byte and at < mark.to_byte then own[#own + 1] = parts[i + 1] or "" end end
		return table.concat(own)
	end
	local function close(count)
		--: is(count, Number)
		--: returns()
		for k = #open, count + 1, -1 do
			local gone, outer = open[k], open[k - 1]
			local into, last_words = outer and outer.opened_piece.inner_nodes or out, gone and gone.opened_piece.closing_words
			if last_words then into[#into + 1] = words(last_words) end
			table.remove(open)
		end
	end
	for i, from in ipairs(cuts) do
		local kept, is_open = 0, {}
		--: is(is_open, Set(documents.Mark))
		for k, one in ipairs(open) do if kept == k - 1 and one.opened_mark.to_byte > from then kept = k end end
		-- Only what ends here says what comes after it; one that is cut goes on.
		for k, one in ipairs(open) do if k > kept and one.opened_mark.to_byte > from then one.opened_piece.closing_words = nil end end
		close(kept)
		for _, one in ipairs(open) do is_open[one.opened_mark] = true end
		for _, mark in ipairs(ordered) do
			local is_place = mark.from_byte == from and mark.to_byte == from
			if from >= replaced_to and (is_place or mark.from_byte <= from and mark.to_byte > from and not is_open[mark]) then
				local last, made = open[#open], around(mark, under(mark))
				local into = last and last.opened_piece.inner_nodes or out
				if not (is_place and not made.replaces_text) then into[#into + 1] = made.mark_element end
				if made.replaces_text then replaced_to = math.max(replaced_to, mark.to_byte)
				elseif not is_place then open[#open + 1] = { opened_mark = mark, opened_piece = made }
				elseif made.closing_words then into[#into + 1] = words(made.closing_words) end
			end
		end
		local part, last = parts[i + 1] or "", open[#open]
		if part ~= "" and from >= replaced_to then
			local into, kind = last and last.opened_piece.inner_nodes or out, syntax_kinds[from]
			into[#into + 1] = kind and element("span", { { "data-syntax", kind } }, { words(part) }) or words(part)
		end
	end
	close(0)
	return out
end

-- What links in a text call a heading without a name of its own: as GitHub and most others have it.
local function heading_name(text)
	--: is(text, String)
	--: returns(String)
	return (texts.fold(text):gsub("[%c!-,./:-@%[-%^`{-~]", ""):gsub(" ", "-"))
end

-- The names of all headings in these blocks, by block, with those in lists and so on. Two never have the same.
local function heading_names(blocks)
	--: is(blocks, List(documents.Block))
	--: returns(Map(documents.Block, String), Set(String))
	local names, taken, headings = {}, {}, {}
	--: is(names, Map(documents.Block, String)); is(taken, Set(String)); is(headings, List(documents.Heading))
	local function look(all)
		--: is(all, List(documents.Block))
		--: returns()
		for _, block in ipairs(all) do
			if block.discriminator == "heading" then headings[#headings + 1] = block
			elseif block.discriminator == "quote" then look(block.blocks)
			elseif block.discriminator == "group" then look(block.blocks)
			elseif block.discriminator == "list" then for _, item in ipairs(block.items) do look(item.blocks) end
			elseif block.discriminator == "table" then for _, row in ipairs(block.rows) do for _, cell in ipairs(row) do look(cell.blocks) end end
			else end
		end
	end
	look(blocks)
	for _, heading in ipairs(headings) do
		local plain, count = heading.name or heading_name(heading.text), 0
		local name = plain
		while taken[name] do
			count = count + 1
			name = plain .. "-" .. ("%d"):format(count)
		end
		names[heading], taken[name] = name, true
	end
	return names, taken
end

-- What is in a formatted text. id: of its element, which the ids in it begin with. picture(address, label, title): the element of a picture. get_code_ranges: as in MarkupOptions. The window lays out the same elements (ui.formatted_text_view).
function M.formatted_text_nodes(blocks, id, picture, get_code_ranges)
	--: is(blocks, List(documents.Block)); is(id, String); is(picture, Function({ String, String, Optional(String) }, { HtmlNode })); is(get_code_ranges, Optional(GetCodeRanges))
	--: returns(List(HtmlNode))
	local names, taken = heading_names(blocks)
	local notes = {}
	--: is(notes, List(documents.Note))

	local function around(mark, text)
		--: is(mark, documents.Mark); is(text, String)
		--: returns(MarkedPiece)
		local function plain(tag, after)
			--: is(tag, String); is(after, Optional(String))
			--: returns(MarkedPiece)
			local children = {}
			--: is(children, List(HtmlNode))
			return { mark_element = element(tag, {}, children), inner_nodes = children, replaces_text = false, closing_words = after }
		end
		local function instead(node)
			--: is(node, HtmlNode)
			--: returns(MarkedPiece)
			return { mark_element = node, inner_nodes = {}, replaces_text = true }
		end
		if mark.discriminator == "look" then return plain(LOOKS[mark.text_style] or "span", nil)
		elseif mark.discriminator == "code" then return plain("code", nil)
		elseif mark.discriminator == "link" then
			local to = mark.address
			local name = texts.strip_prefix(to, "#")
			if name and taken[name] then to = "#" .. id .. "/" .. id_of(name)
			elseif not things.is_address(to) then error("a link can't lead to " .. to, 0) end
			local children = {}
			--: is(children, List(HtmlNode))
			return { mark_element = element("a", attributes():add("href", to):add("title", mark.title).list, children), inner_nodes = children, replaces_text = false }
		elseif mark.discriminator == "picture" then return instead(picture(mark.address, text, mark.title))
		elseif mark.discriminator == "note" then
			notes[#notes + 1] = mark
			local number = ("%d"):format(#notes)
			return instead(element("sup", {}, { element("a", { { "href", "#" .. id .. "//note-" .. number }, { "id", id .. "//note-back-" .. number }, { "role", "doc-noteref" } }, { words(number) }) }))
		elseif mark.discriminator == "citation" then
			local cited = {}
			--: is(cited, List(String))
			for i, one in ipairs(mark.cited) do cited[i] = (one.prefix ~= "" and one.prefix .. " " or "") .. one.key .. (one.suffix ~= "" and " " .. one.suffix or "") end
			return instead(words("[" .. table.concat(cited, "; ") .. "]"))
		elseif mark.discriminator == "formula" then return instead(element("code", {}, { words("[formula: " .. mark.source .. "]") }))
		elseif mark.discriminator == "insertion" then return plain("ins", nil)
		elseif mark.discriminator == "deletion" then return plain("del", nil)
		elseif mark.discriminator == "comment" then return plain("span", " [comment: " .. mark.text .. "]")
		elseif mark.discriminator == "embedded" then return plain("span", " [embedded: " .. mark.address .. "]")
		elseif mark.discriminator == "unknown" then return plain("span", " [" .. mark.description .. "]")
		else return plain("span", nil) end
	end

	local function nodes_of(all)
		--: is(all, List(documents.Block))
		--: returns(List(HtmlNode))
		local out = {}
		--: is(out, List(HtmlNode))
		for _, block in ipairs(all) do
			if block.discriminator == "paragraph" then out[#out + 1] = element("p", {}, inline_nodes(block.text, block.marks, around))
			elseif block.discriminator == "heading" then
				out[#out + 1] = element(("h%d"):format(math.max(1, math.min(6, block.level))), { { "id", id .. "/" .. id_of(names[block] or "") } }, inline_nodes(block.text, block.marks, around))
			elseif block.discriminator == "code" then
				local language = block.language
				out[#out + 1] = element("pre", {}, { element("code", attributes():add("class", language and "language-" .. language:gsub("%s.*$", "")).list, inline_nodes(block.text, block.marks, around, get_code_ranges and get_code_ranges(block))) })
			elseif block.discriminator == "list" then
				local items = {}
				--: is(items, List(HtmlNode))
				for i, item in ipairs(block.items) do
					local inside = nodes_of(item.blocks)
					if item.is_checked ~= nil then
						local box, first = element("input", attributes():add("type", "checkbox"):on("checked", item.is_checked):add("disabled", "").list, {}), inside[1]
						if first and first.discriminator == "element" and first.tag == "p" then table.insert(first.children, 1, box)
						else table.insert(inside, 1, element("p", {}, { box })) end
					end
					items[i] = element("li", attributes():add("data-checked", item.is_checked ~= nil and (item.is_checked and "true" or "false") or nil).list, inside)
				end
				local all_of_it = attributes()
				if block.is_numbered and block.first_number ~= 1 then all_of_it:add("start", ("%d"):format(block.first_number)) end
				out[#out + 1] = element(block.is_numbered and "ol" or "ul", all_of_it.list, items)
			elseif block.discriminator == "quote" then out[#out + 1] = element("blockquote", {}, nodes_of(block.blocks))
			elseif block.discriminator == "group" then
				local is_folded = block.group_role == "details" or block.group_role == "summary"
				out[#out + 1] = element(is_folded and block.group_role or "div", is_folded and {} or { { "title", block.group_role } }, nodes_of(block.blocks))
			elseif block.discriminator == "table" then
				local rows = {}
				--: is(rows, List(HtmlNode))
				for i, row in ipairs(block.rows) do
					local cells = {}
					--: is(cells, List(HtmlNode))
					for k, cell in ipairs(row) do
						local own = attributes()
						if cell.is_heading then own:add("scope", i == 1 and "col" or "row") end
						if cell.columns > 1 then own:add("colspan", ("%d"):format(cell.columns)) end
						if cell.rows > 1 then own:add("rowspan", ("%d"):format(cell.rows)) end
						-- An attribute "style" would be refused by the Content-Security-Policy of lua/web/server.lua.
						if cell.align then own:add("data-align", cell.align) end
						cells[k] = element(cell.is_heading and "th" or "td", own.list, nodes_of(cell.blocks))
					end
					rows[i] = element("tr", {}, cells)
				end
				out[#out + 1] = element("table", {}, { element("tbody", {}, rows) })
			elseif block.discriminator == "line" then out[#out + 1] = element("hr", {}, {})
			else out[#out + 1] = element("p", {}, { words("[" .. block.description .. "]") }) end
		end
		return out
	end

	local out, items, i = nodes_of(blocks), {}, 1
	--: is(items, List(HtmlNode))
	-- A note can have notes.
	while notes[i] do
		local note, number = notes[i], ("%d"):format(i)
		if not note then break end
		local inside = nodes_of(note.blocks)
		local back, last = element("a", { { "href", "#" .. id .. "//note-back-" .. number }, { "role", "doc-backlink" }, { "aria-label", "Back to the text" } }, { words("↩") }), inside[#inside]
		if last and last.discriminator == "element" and last.tag == "p" then
			local ends = last.children
			ends[#ends + 1] = words(" ")
			ends[#ends + 1] = back
		else inside[#inside + 1] = element("p", {}, { back }) end
		items[#items + 1] = element("li", { { "id", id .. "//note-" .. number } }, inside)
		i = i + 1
	end
	if #items > 0 then out[#out + 1] = element("div", { { "role", "doc-endnotes" } }, { element("ol", {}, items) }) end
	return out
end

local function row_of(on, el, id, index)
	--: is(on, Writing)
	--: is(el, things.Table)
	--: is(id, String)
	--: is(index, Number)
	--: returns(HtmlNode)
	local cells, list, states, before = {}, el.list, el.row_states, on.before
	--: is(cells, List(HtmlNode))
	local own = before .. id_of(el.key) .. "/" .. id_of(id)
	-- Tab gets to the active row, not to each link in all of them.
	on.is_in_list = list ~= nil
	for i, cell in ipairs(el.row(id, on.options.is_unseen or false)) do
		local inside = cell.page_element
		on.before = own .. "/" .. id_of(cell.style_rule.name or "") .. "/"
		cells[i] = element("td", attributes():add("class", class(cell.style_rule, cell.states)).list, inside and on.thing(on, inside) or { words(cell.text or "") })
	end
	on.before, on.is_in_list = before, false
	local all = attributes():add("id", own):add("class", class(el.row_look, states and states(id))):add("aria-rowindex", ("%d"):format(index + 1)):add("draggable", el.can_drag and "true" or nil)
	if list then
		local level = list.list_options.level
		if level then
			local at, is_open = level(id)
			if at then all:add("aria-level", ("%d"):format(at.level)):add("aria-posinset", ("%d"):format(at.index)):add("aria-setsize", ("%d"):format(at.count)) end
			if is_open ~= nil then all:add("aria-expanded", is_open and "true" or "false") end
		end
		all:add("aria-selected", list.list_options.choice:is_key_selected(id) and "true" or "false"):add("tabindex", list.list_options.choice.active == id and "0" or "-1")
	end
	return element("tr", all.list, cells, { discriminator = "row", table = el, id = id, id_prefix = before })
end

local function table_of(on, el)
	--: is(on, Writing)
	--: is(el, things.Table)
	--: returns(List(HtmlNode))
	local heads, rows, count, list = {}, {}, el.source.count(), el.list
	--: is(heads, List(HtmlNode))
	--: is(rows, List(HtmlNode))
	for i, column in ipairs(el.columns) do heads[i] = element("th", { { "scope", "col" } }, { words(column.name) }) end
	local own, reached, from, to = on.before .. id_of(el.key), false, on.options.rows(el)
	for i = from, math.min(count, to) do
		local id = el.source.key_at(i)
		if id then
			rows[#rows + 1] = row_of(on, el, id, i)
			reached = reached or list ~= nil and list.list_options.choice.active == id
		end
	end
	local all = attributes():add("id", own):add("class", class(el.style_rule, el.states)):add("role", list and (list.list_options.level and "treegrid" or "grid") or nil):add("aria-label", el.name)
		:add("aria-multiselectable", list and "true" or nil):add("aria-rowcount", ("%d"):format(count + 1))
	local keys = shortcuts(el.keys)
	-- Tab moves to the active row, or to the whole table if that row isn't in the page.
	all:add("aria-keyshortcuts", keys ~= "" and keys or nil):add("tabindex", list and (reached and "-1" or "0") or nil)
	return with_menu(on, element("table", all.list, { element("thead", {}, { element("tr", {}, heads) }), element("tbody", {}, rows) }, { discriminator = "thing", page_element = el, id_prefix = on.before }),
		el.menu, el.name, own)
end

-- before: the prefix of their ids.
local function all_of(on, children, before)
	--: is(on, Writing)
	--: is(children, List(things.PageElement))
	--: is(before, String)
	--: returns(List(HtmlNode))
	local out, outer = {}, on.before
	--: is(out, List(HtmlNode))
	on.before = before
	for _, child in ipairs(children) do
		for _, piece in ipairs(on.thing(on, child)) do out[#out + 1] = piece end
	end
	on.before = outer
	return out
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
	--: is(el, things.Choose)
	--: is(id, String)
	--: returns(HtmlNode)
	local source, children, all = el.source, {}, attributes():add("id", id):add("class", class(el.style_rule, el.states))
	--: is(children, List(HtmlNode))
	if things.is_spread(el, on.look) then
		for i = 1, source.count() do
			local key = source.key_at(i)
			if key then children[#children + 1] = check_of(attributes(), nil, source.name(key), key == el.value, el.off, id, key, { discriminator = "one", choice_element = el, key = key }, nil) end
		end
		return element("fieldset", all:add("role", "radiogroup"):add("aria-label", el.label):on("disabled", el.off).list, children, { discriminator = "thing", page_element = el, id_prefix = on.before })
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
	return element("select", all:add("aria-label", el.label):on("disabled", el.off).list, children, { discriminator = "thing", page_element = el, id_prefix = on.before })
end

local function thing(on, el)
	--: is(on, Writing)
	--: is(el, things.PageElement)
	--: returns(List(HtmlNode))
	local id = on.before .. id_of(el.key)
	local all, from = attributes():add("id", id):add("class", class(el.style_rule, el.states)), { discriminator = "thing", page_element = el, id_prefix = on.before }
	--: is(from, ElementOrigin)
	if el.discriminator == "heading" then return { element(("h%d"):format(math.max(1, math.min(6, el.heading_level or 1))), all.list, { words(el.text) }, from) }
	elseif el.discriminator == "text" then
		local done = el.done
		if done then
			all:add("role", "progressbar"):add("aria-label", el.label):add("aria-valuenow", ("%d"):format(math.floor(done * 100))):add("aria-valuetext", el.text)
		else all:add("role", el.live) end
		return { element(el.letters == "fixed" and "pre" or "p", all.list, { words(el.text) }, from) }
	elseif el.discriminator == "picture" then return { picture_of(on, el.picture, all, el.label, from) }
	elseif el.discriminator == "link" then
		if not things.is_address(el.target_url) then error("a link can't lead to " .. el.target_url, 0) end
		return { element("a", all:add("tabindex", on.is_in_list and "-1" or nil):add("href", el.target_url):add("aria-label", el.label ~= el.text and el.label or nil).list, written_on(on, el.text, el.picture, false), from) }
	elseif el.discriminator == "button" then
		local keys, items, opens, closes = shortcuts(el.keys), el.menu, el.opens, el.closes
		all:add("type", "button"):add("tabindex", on.is_in_list and "-1" or nil):on("disabled", el.is_disabled):add("aria-label", el.label ~= el.text and el.label or nil):add("title", el.text == "" and el.label or nil):add("aria-keyshortcuts", keys ~= "" and keys or nil)
		if items then all:add("aria-haspopup", "menu"):add("popovertarget", "menu:" .. id)
		elseif opens then all:add("command", "show-modal"):add("commandfor", dialog_id(on.options, opens))
		elseif closes then all:add("command", "close"):add("commandfor", dialog_id(on.options, closes)) end
		return with_menu(on, element("button", all.list, written_on(on, el.text, el.picture, items ~= nil), from), items, el.label or el.text, id)
	elseif el.discriminator == "range" then
		-- With 100 for all of it, an arrow key goes 1 further in every browser.
		all:add("type", "range"):add("tabindex", on.is_in_list and "-1" or nil):add("min", "0"):add("max", "100"):add("step", "any"):add("value", ("%d"):format(math.floor(el.value * 100)))
		-- Its waveform: ui.styles clips the track with --wave and colors it up to --at.
		local wave = el.waveform
		if wave and wave.columns then all:add("data-wave", "1"):add("style", "--at: " .. math.floor(el.value * 1000 + 0.5) / 10 .. "%; --wave: " .. M.wave_shape(wave)) end
		return { element("input", all:add("aria-label", el.label):add("aria-valuetext", el.text):on("disabled", el.off).list, {}, from) }
	elseif el.discriminator == "meter" then
		-- ui.styles fills it up to --at.
		local share = math.max(0, math.min(1, el.value))
		all:add("role", "meter"):add("aria-label", el.label):add("aria-valuemin", "0"):add("aria-valuemax", "100"):add("aria-valuenow", ("%d"):format(math.floor(share * 100 + 0.5))):add("aria-valuetext", el.text)
		return { element("span", all:add("style", "--at: " .. math.floor(share * 1000 + 0.5) / 10 .. "%").list, {}, from) }
	elseif el.discriminator == "field" then return { field_of(on, el, id) }
	elseif el.discriminator == "check" then
		local states = {}
		--: is(states, List(String))
		if el.checked_state == "mixed" then states[1] = "mixed" end
		for _, state in ipairs(el.states or {}) do states[#states + 1] = state end
		return { check_of(attributes():add("id", id):add("class", class(el.style_rule, states)), states, el.text, el.checked_state == "true", el.off, nil, nil, from, el.label) }
	elseif el.discriminator == "one_of" then return { choose_of(on, el, id) }
	elseif el.discriminator == "unfold" then
		local children = { element("summary", {}, { element("span", {}, { words(el.text) }) }) }
		--: is(children, List(HtmlNode))
		local outer = on.before
		on.before = id .. "/"
		for _, piece in ipairs(on.thing(on, el.inside)) do children[#children + 1] = piece end
		on.before = outer
		return { element("details", all:on("open", el.open).list, children, from) }
	elseif el.discriminator == "group" then
		local menu, before = el.menu, id .. "/"
		if el.key == "" then
			if menu then error("a group with a menu needs a key", 0) end
			all, before = attributes():add("class", class(el.style_rule, el.states)), on.before
		end
		return with_menu(on, element(el.is_navigation and "nav" or "div", all:add("role", (el.label or menu) and not el.is_navigation and "group" or nil):add("aria-label", el.label):add("tabindex", menu and "0" or nil).list,
			all_of(on, el.children, before), from), menu, el.label or "", id)
	elseif el.discriminator == "plane" then return { plane_of(on, el, all, from, id) }
	elseif el.discriminator == "document" then
		local documents, is_drawn, is_written = on.options.documents, on.options.is_drawn, on.options.is_written
		-- One without a label is a picture of what is named beside it.
		if is_written and is_written(el.document) and el.label == "" then return { element("div", all:add("role", "document"):add("aria-hidden", "true").list, {}, from) } end
		if is_written and is_written(el.document) then return { element("div", all:add("role", "document"):add("aria-label", el.label):add("tabindex", "0").list, {}, from) } end
		if is_drawn and is_drawn(el.document) then return { element("canvas", all:add("role", "img"):add("aria-label", el.label):add("tabindex", "0").list, {}, from) } end
		if not documents then error("nobody has said where the document " .. el.document .. " is", 0) end
		if el.style_rule then error("the document " .. el.document .. " looks as it says itself, not as a look does", 0) end
		local address = documents(el.document)
		-- A different server could return anything.
		if address:find("^[/\\][/\\]") or address:find("^[%w+.-]*:") or address:find("[%z\1-\32]") then error("a document has to be on the same server, not at " .. address, 0) end
		-- The sandbox prevents any scripts in it from running.
		return { element("iframe", all:add("src", address):add("title", el.label):add("sandbox", "allow-same-origin"):add("referrerpolicy", "no-referrer").list, {}, from) }
	elseif el.discriminator == "formatted_text" then
		local own = class(el.style_rule, el.states)
		return { element("div", { { "id", id }, { "class", own and "formatted_text " .. own or "formatted_text" } }, M.formatted_text_nodes(el.content_blocks, id, function(name, label, title) return picture_of(on, name, attributes():add("title", title), label, nil) end, on.options.get_code_ranges), from) }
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
	--: is(el, things.Table)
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
	local out = { element("header", {}, all_of(on, page.top, before)), element(before == "" and "main" or "section", {}, all_of(on, { page.main }, before .. "main:")) }
	--: is(out, List(HtmlNode))
	local side = things.side_of(page)
	if side then out[#out + 1] = element("aside", {}, all_of(on, { side }, before .. "side:")) end
	for _, one in ipairs(page.dialogs or {}) do
		out[#out + 1] = element("dialog", attributes():add("id", dialog_id(o, one.key)):add("class", class(one.style_rule, one.states)):add("aria-label", one.name):on("open", one.open).list,
			all_of(on, one.children, dialog_id(o, one.key) .. "/"), { discriminator = "dialog", dialog = one })
	end
	local asks = on.asks
	if asks then asks:add("autofocus", "") end
	return out
end

return M
