-- A document that is shown: what there is to see of it, what is selected in it and what was searched for. It is the same for a window (pages.window) and for a web page (pages.framed), and says `changes`.
--
--   viewing.new(options) -> Viewing
--     options.fonts: pages.fonts'. options.math_families: with letters for formulas
--     options.look: how a Document looks (from_document.Look), for the light or dark look; asked for again after viewing:restyle()
--     options.is_dark(): whether the dark look is wanted; a page of HTML is asked for that one
--     options.load: gets what a page asks for. nil: nothing is loaded, and viewing:unloaded() says what was asked for. It is never asked for scripts, frames, sound or video
--     options.picture: reads the bytes of a picture. nil: none is shown
--     options.colored: how code is built (from_document)
--     options.follow(address): somebody pressed a link that leads out of the document. Only http:, https:, mailto: and addresses without a scheme get there
--   viewing:show(source): something else, or the same after it has changed: what was seen stays where it was, as long as it's still there, and so does what is selected.
--     source: { is = "page", html } or { is = "document", document }
--   viewing:fit(w, h, screen_w, screen_h, density): how much room there is. Whoever shows it says so before it asks for anything
--   viewing:keys() -> the pieces that it consists of, one below the other, each with a name that it keeps as long as it says the same. viewing:index_of(key) -> index, is_there
--   viewing:piece(key) -> Piece, laid out for the room that there is; its y begins at the end of the piece before
--   viewing:draw(key, list): draws it
--   viewing:point(key, x, y) -> Point: the letter there, or the one next to it. viewing:link_at(key, x, y) -> Lead, or nil
--   viewing:select(from, to), viewing:select_word(point), viewing:select_block(point), viewing:select_all(), viewing:unselect(); viewing:selected() -> the text, "" if nothing is
--   viewing:beside(point, how) -> Point: one letter or line further. viewing:key_with(number) -> the key of the piece that a text is in. viewing:has_text(key)
--   viewing:find(wanted, ignores_case) -> how many there are. viewing:next(by) -> the key of the piece with the next one, or nil; it is selected then. "" ends it
--   viewing:go(name) -> the key of the piece in which the element with this id is, or nil
--   viewing:press(lead): what a link or a summary does; the key of a piece to go to, if it leads there
--   viewing:outside() -> outside.Report. viewing:missing() -> a line for people on what isn't shown as it is meant to be, or nil
--   viewing:unloaded() -> what was asked for and not loaded
--   viewing:html() -> all of it as a page for pages.framed or a web engine, with how it looks in it
local boxes = require("pages.boxes")
local changes = require("things.changes")
local documents = require("documents.document")
local fonts = require("pages.fonts")
local formulas = require("pages.formulas")
local from_document = require("pages.from_document")
local hash = require("web.hash")
local html = require("pages.html")
local inline = require("pages.inline")
local laid = require("pages.laid")
local laying = require("pages.formulas.laid")
local lists = require("draw.list")
local media = require("pages.media")
local outside = require("pages.outside")
local paint = require("pages.paint")
local paints = require("draw.paint")
local placed = require("pages.placed")
local properties = require("pages.properties")
local results = require("results")
local segment = require("unicode.segment")
local styles = require("pages.styles")
local syntax = require("documents.syntax")
local tree = require("pages.tree")
local utf8 = require("unicode.utf8")

local M = {}

local floor, max, min, huge = math.floor, math.max, math.min, math.huge

--: local Element = tree.Element
--: local Placed = placed.Placed
--: PageSource = { is = "page", html = results.Content(String) }
--: DocumentSource = { is = "document", document = documents.Document }
--: Source = OneOf(PageSource, DocumentSource)
--: Loaded = { content = results.Content(String) }
--: Load = Function({ outside.Wanted, results.Told(results.Content(String)) }, { results.Running })
--: ReadPicture = Function({ String, results.Told(paints.Image) }, { results.Running })
--: Options = { fonts = fonts.Fonts, math_families = List(String), look = Function({}, { from_document.Look }), is_dark = Function({}, { Boolean }), load = Optional(Load), picture = Optional(ReadPicture), colored = Function({ documents.Code }, { Optional(syntax.Node) }), follow = Function({ String }, {}) }
-- text: its number on the page. byte: in it.
--: Point = { text = Number, byte = Number }
-- Something in a page that can be pressed. to: where it leads, nil for the summary of a <details>. rects: where it's seen in its piece. name: for those who can't see it.
--: Lead = { element = Element, to = Optional(String), name = String, rects = List(inline.Rect), is_open = Optional(Boolean) }
-- What of a piece is to be said: role as in ARIA. level: of a heading.
--: Said = { role = String, name = String }
-- h: with the room above it. wide: how far what's in it reaches, which can be further than the room. leads: in their order. said: what it is for those who can't see it.
--: Piece = { h = Number, wide = Number, above = Number, body = Placed, behind = List(Placed), number = Number, leads = List(Lead), said = Said, from = Number, to = Number }
--: Room = { w = Number, h = Number, screen_w = Number, screen_h = Number, density = Number }
--: Found = { text = Number, from = Number, to = Number }
-- image: nil while it is on its way, or if there is none.
--: Held = { image = Optional(paints.Image) }

local SELECTED, FOUND = 0x663584E4, 0x66F5C211

local Viewing = {}
Viewing.__index = Viewing

--: Laid = { styling = styles.Styling, boxed = boxes.Tree, layer = laid.Layer, flow = laid.Flow, keys = List(String), index = Map(String, Number), canvas = Number, bare = Optional(Element), marked_w = List(Number), w = Number }

function M.new(options)
	--: is(options, Options)
	local page = { root = tree.element("html", {}, -1), quirks = "no" }
	--: is(page, tree.Page)
	local texts, pieces, held, sheets_held, opened, waiting, old, found = {}, {}, {}, {}, {}, {}, {}, {}
	--: is(texts, Map(Number, String)); is(pieces, Map(String, Piece)); is(held, Map(String, Held)); is(sheets_held, Map(String, String)); is(opened, Map(Element, Boolean)); is(waiting, List(results.Running)); is(old, List(String)); is(found, List(Found))
	local room = { w = 600, h = 400, screen_w = 600, screen_h = 400, density = 1 }
	--: is(room, Room)
	local self = setmetatable({ options = options, page = page, sheets = styles.open(page, {}), sheet = "", changes = changes.new(), texts = texts, pieces = pieces, held = held, sheets_held = sheets_held, opened = opened, waiting = waiting, old = old, found = found, at = 0,
		room = room, laid = nil, formula = nil, source = nil, from = nil, to = nil, version = 0, report = nil, wanted = "", ignores_case = true }, Viewing)
	--: is(self.formula, Optional(Function({ Element, properties.Style }, { laying.Laid }))); is(self.laid, Optional(Laid)); is(self.source, Optional(Source)); is(self.from, Optional(Point)); is(self.to, Optional(Point)); is(self.report, Optional(outside.Report))
	return self
end

local function wrote(self)
	--: is(self, Viewing)
	self.version = self.version + 1
	self.changes:wrote("")
end

-- What the page asks for ---------------------------------------------------------------------------------------------------------

-- The bytes that are in an address itself (RFC 2397); nil: there are none.
local function bytes_of(address)
	--: is(address, String)
	local head, rest = address:match("^%s*[dD][aA][tT][aA]:([^,]*),(.*)$")
	if not head or not rest then return nil end
	rest = rest:gsub("%%(%x%x)", function(code) return string.char(tonumber(code, 16) or 0) end)
	if head:lower():find(";%s*base64%s*$") then return hash.from_base64((rest:gsub("%s+", ""))) end
	return rest
end
--: is_function(bytes_of, { String }, { Optional(String) })

-- Asks once; heard gets the bytes, if they ever come.
local function ask(self, address, what, heard)
	--: is(self, Viewing); is(address, String); is(what, OneOf("picture", "style")); is(heard, Function({ String }, {}))
	local load, source = self.options.load, self.source
	local own = bytes_of(address)
	if own then return heard(own) end
	local function told(result)
		--: is(result, results.Result(results.Content(String)))
		-- What was asked for by something that isn't shown any more is nobody's.
		if result.is == "done" then if self.source == source then heard(result.value) end else end
	end
	--: is(told, results.Told(results.Content(String)))
	local wish = { address = address, what = what }
	--: is(wish, outside.Wanted)
	if source and what == "picture" then
		local read = nil
		--: is(read, Optional(Function({ documents.Picture, results.Told(results.Content(String)) }, { results.Running })))
		if source.is == "document" then read = source.document.read_picture else end
		if read then
			local picture = { is = "picture", from_byte = 0, to_byte = 0, address = address, title = nil }
			--: is(picture, documents.Picture)
			self.waiting[#self.waiting + 1] = read(picture, function(result)
				--: is(result, results.Result(results.Content(String)))
				if result.is == "done" then told(result) else
					if load and self.source == source then self.waiting[#self.waiting + 1] = load(wish, told) end
				end
			end)
			return
		end
	end
	if load then self.waiting[#self.waiting + 1] = load(wish, told) end
end
--: is_function(ask, { Viewing, String, OneOf("picture", "style"), Function({ String }, {}) }, {})

local function image_of(self, element)
	--: is(self, Viewing); is(element, Element)
	local address, read = element.attributes.src or "", self.options.picture
	local known = self.held[address]
	if known then return known.image end
	local own = { image = nil }
	--: is(own, Held)
	self.held[address] = own
	if address ~= "" and read then
		ask(self, address, "picture", function(bytes)
			self.waiting[#self.waiting + 1] = read(bytes, function(result)
				--: is(result, results.Result(paints.Image))
				if result.is == "done" then
					if self.held[address] == own then
						own.image = result.value
						self.laid, self.pieces = nil, {}
						wrote(self)
					end
				else end
			end)
		end)
	end
	return own.image
end
--: is_function(image_of, { Viewing, Element }, { Optional(paints.Image) })

-- Laying out ---------------------------------------------------------------------------------------------------------------------

local function setting_of(self)
	--: is(self, Viewing)
	local room, own = self.room, self.options.fonts
	local function zero(families)
		--: is(families, List(String))
		return own.of(families, 400, false).metrics(1000).zero / 1000
	end
	local setting = { w = room.w, h = room.h, screen_w = room.screen_w, screen_h = room.screen_h, density = room.density, is_dark = self.options.is_dark(), text_px = 16, zero = zero }
	--: is(setting, media.Setting)
	return setting
end
--: is_function(setting_of, { Viewing }, { media.Setting })

local function reopen(self)
	--: is(self, Viewing)
	local own = { self.sheet }
	--: is(own, List(String))
	self.sheets = styles.open(self.page, { sheets = self.sheet ~= "" and own or nil, found = function(address)
		return self.sheets_held[address]
	end })
	self.laid, self.pieces, self.report = nil, {}, nil
end

-- A number for what a piece says, as its name must not be as long as itself.
local function sum_of(text)
	--: is(text, String)
	local a, b = 5381, 52711
	for i = 1, #text do
		local one = text:byte(i) or 0
		a, b = (a * 33 + one) % 4294967296, (b * 31 + one) % 4294967291
	end
	return ("%x%x"):format(a, b)
end

local function text_of(self, number)
	--: is(self, Viewing); is(number, Number)
	local known, own = self.texts[number], self.laid
	if known then return known end
	local made = own and number <= #own.boxed.texts and own.layer.text(number).text or ""
	self.texts[number] = made
	return made
end
--: is_function(text_of, { Viewing, Number }, { String })

local function lay(self)
	--: is(self, Viewing)
	local room, known = self.room, self.laid
	if known then
		if known.w == room.w then return known end
		-- Another width, with the same rules: only the lines are others.
		local is_other = false
		for _, w in ipairs(known.marked_w) do is_other = is_other or (known.w < w) ~= (room.w < w) end
		if not is_other then
			known.flow, known.w = known.layer.flow(room.w, room.h), room.w
			self.pieces = {}
			return known
		end
	end
	local setting = setting_of(self)
	local styling = styles.at(self.sheets, setting)
	local boxed = boxes.of(self.page, styling, { is_open = function(element)
		--: is(element, Element)
		local own = self.opened[element]
		if own == nil then return element.attributes.open ~= nil end
		return own
	end })
	local formulas_made = weak_map()
	--: is(formulas_made, Map(Element, laying.Laid))
	local function formula(element, style)
		--: is(element, Element); is(style, properties.Style)
		local made = formulas_made[element]
		if not made then
			made = formulas.laid(element, { size = style.font_size, fonts = function(weight, is_italic)
				--: is(weight, Number); is(is_italic, Boolean)
				return self.options.fonts.of(self.options.math_families, weight, is_italic).list
			end })
			formulas_made[element] = made
		end
		return made
	end
	--: is_function(formula, { Element, properties.Style }, { laying.Laid })
	local layer = laid.new(boxed, { fonts = self.options.fonts, is_old = self.page.quirks ~= "no", formula = formula, picture = function(element)
		--: is(element, Element)
		local image = image_of(self, element)
		if not image then return nil end
		local size = { image.w, image.h }
		--: is(size, laid.Two)
		return size
	end })
	local flow = layer.flow(room.w, room.h)
	local color, bare = paint.canvas(self.page, styling)
	local own = { styling = styling, boxed = boxed, layer = layer, flow = flow, keys = {}, index = {}, canvas = color, bare = bare, marked_w = styles.widths(self.sheets, setting), w = room.w }
	--: is(own, Laid)
	self.laid, self.texts, self.pieces, self.formula = own, {}, {}, formula
	local counts = {}
	--: is(counts, Map(String, Number))
	for i, leaf in ipairs(flow.leaves) do
		local parts = { leaf.element and leaf.element.name or "" }
		--: is(parts, List(String))
		for number = leaf.from, leaf.to do parts[#parts + 1] = text_of(self, number) end
		local name = sum_of(table.concat(parts, "\n"))
		local count = (counts[name] or 0) + 1
		counts[name] = count
		-- Those that say the same are told apart by their order.
		if count > 1 then name = name .. "." .. count end
		own.keys[i], own.index[name] = name, i
	end
	return own
end
--: is_function(lay, { Viewing }, { Laid })

function Viewing:fit(w, h, screen_w, screen_h, density)
	--: is(w, Number); is(h, Number); is(screen_w, Number); is(screen_h, Number); is(density, Number)
	local room = self.room
	if w == room.w and h == room.h and density == room.density and screen_w == room.screen_w and screen_h == room.screen_h then return end
	local new = { w = w, h = h, screen_w = screen_w, screen_h = screen_h, density = density }
	--: is(new, Room)
	self.room = new
	-- Heights only count where a page asks for them, and then it's laid out anew.
	if density ~= room.density or h ~= room.h then self.laid = nil end
	self.pieces = {}
end

function Viewing:restyle()
	local source = self.source
	if source then self:show(source) end
end

function Viewing:show(source)
	--: is(source, Source)
	local before, from, to = self.laid, self.from, self.to
	-- Where the ends of what is selected were, by what they are in.
	--: Kept = { key = String, nth = Number, byte = Number, text = String }
	local function keep(point)
		--: is(point, Optional(Point))
		if not point or not before then return nil end
		for i, leaf in ipairs(before.flow.leaves) do
			if point.text >= leaf.from and point.text <= leaf.to then return { key = before.keys[i] or "", nth = point.text - leaf.from, byte = point.byte, text = text_of(self, point.text) } end
		end
		return nil
	end
	--: is_function(keep, { Optional(Point) }, { Optional(Kept) })
	local kept_from, kept_to = keep(from), keep(to)
	for _, one in ipairs(self.waiting) do one.stop() end
	self.waiting, self.old = {}, before and before.keys or {}
	local is_same = self.source == source
	self.source, self.from, self.to = source, nil, nil
	if not is_same then self.held, self.sheets_held, self.opened = {}, {}, {} end
	if source.is == "page" then self.page, self.sheet = html.read(source.html), ""
	else self.page, self.sheet = from_document.page(source.document, { colored = self.options.colored }), from_document.sheet(self.options.look()) end
	reopen(self)
	for _, address in ipairs(self.sheets.missing) do
		ask(self, address, "style", function(bytes)
			self.sheets_held[address] = bytes
			self.old = self.laid and self.laid.keys or self.old
			reopen(self)
			wrote(self)
		end)
	end
	if kept_from and kept_to then
		local after = lay(self)
		local function back(one)
			--: is(one, Kept)
			local leaf = after.flow.leaves[after.index[one.key] or 0]
			local number = leaf and leaf.from + one.nth or 0
			if not leaf or number > leaf.to or text_of(self, number) ~= one.text then return nil end
			return { text = number, byte = one.byte }
		end
		--: is_function(back, { Kept }, { Optional(Point) })
		local first, last = back(kept_from), back(kept_to)
		if first and last then self.from, self.to = first, last end
	end
	if self.wanted ~= "" then self:find(self.wanted, self.ignores_case) end
	wrote(self)
end

-- Its pieces ---------------------------------------------------------------------------------------------------------------------

function Viewing:keys()
	self.changes:read("")
	return lay(self).keys
end

function Viewing:index_of(key)
	--: is(key, String)
	local own = lay(self)
	local index = own.index[key]
	if index then return index, true end
	-- One that was there before the last change: right after the nearest one before it that is still there.
	local at = 0
	for i, one in ipairs(self.old) do if one == key then at = i end end
	for i = at - 1, 0, -1 do
		local still = own.index[self.old[i] or ""]
		if still or i == 0 then
			-- As far after it as it was, but not beyond the next one that is still there.
			local most = #own.keys
			for k = at + 1, #self.old do
				local after = own.index[self.old[k] or ""]
				if after then
					most = after
					break
				end
			end
			return max(1, min((still or 0) + at - i, most)), false
		end
	end
	return 1, false
end
--: is_function(Viewing.index_of, { Viewing, String }, { Number, Boolean })

-- All texts in it, with where they are.
--: Shown = { number = Number, laid = inline.Laid, x = Number, y = Number, w = Number, h = Number }
local function shown_in(one, x, y, out, is_whole)
	--: is(one, Placed); is(x, Number); is(y, Number); is(out, List(Shown)); is(is_whole, Boolean)
	x, y = x + one.x, y + one.y
	local content = one.content
	if content and content.is == "lines" then
		local cx, cy = x + one.content_x, y + one.content_y
		if content.number > 0 or is_whole then out[#out + 1] = { number = content.number, laid = content.laid, x = cx, y = cy, w = max(one.content_w, content.laid.w), h = content.laid.h } end
		for bit, inner in pairs(content.atoms) do shown_in(inner, cx + bit.x, cy + bit.y, out, is_whole) end
	else end
	for _, child in ipairs(one.children) do shown_in(child, x, y, out, is_whole) end
end
--: is_function(shown_in, { Placed, Number, Number, List(Shown), Boolean }, {})

local function extent(one, x)
	--: is(one, Placed); is(x, Number)
	x = x + one.x
	local right, content = x + one.w, one.content
	if one.is_cut then return right end
	if content and content.is == "lines" then right = max(right, x + one.content_x + content.laid.w) else end
	for _, child in ipairs(one.children) do right = max(right, extent(child, x)) end
	return right
end
--: is_function(extent, { Placed, Number }, { Number })

local HEADINGS = { h1 = "heading", h2 = "heading", h3 = "heading", h4 = "heading", h5 = "heading", h6 = "heading", table = "table", blockquote = "blockquote", pre = "code", hr = "separator", img = "img", math = "math" }
--: is(HEADINGS, Map(String, String))

-- The nearest around an element that can be pressed.
local function lead_of(element)
	--: is(element, Optional(Element))
	local at = element
	while at do
		if at.name == "a" and at.attributes.href or at.name == "summary" and at.parent and at.parent.name == "details" then return at end
		at = at.parent
	end
	return nil
end
--: is_function(lead_of, { Optional(Element) }, { Optional(Element) })

local OBJECT = "\239\191\188"
-- A part of a text, with what is said instead of a picture or a formula in it. Of a picture only to who can't see it.
local function readable(self, number, from, to, has_pictures)
	--: is(self, Viewing); is(number, Number); is(from, Number); is(to, Number); is(has_pictures, Boolean)
	local text, own = text_of(self, number), lay(self).boxed.texts[number]
	local labels, nth = {}, 0
	--: is(labels, List(String))
	if own and text:find(OBJECT, 1, true) then
		for _, piece in ipairs(own.lines.pieces) do
			if piece.is == "atom" then
				local what, label = piece.box.what, ""
				if what.is == "replaced" then if what.kind == "formula" or has_pictures and what.kind == "picture" then label = what.label end else end
				labels[#labels + 1] = label
			else end
		end
		local _, before = text:sub(1, from):gsub(OBJECT, "")
		nth = before
	end
	return (inline.plain(text:sub(from + 1, to)):gsub(OBJECT, function()
		nth = nth + 1
		return labels[nth] or ""
	end))
end
--: is_function(readable, { Viewing, Number, Number, Number, Boolean }, { String })

function Viewing:piece(key)
	--: is(key, String)
	self.changes:read("")
	local own = lay(self)
	local known = self.pieces[key]
	if known then return known end
	local number = own.index[key] or 0
	local leaf = own.flow.leaves[number]
	if not leaf then return nil end
	local body = leaf.lay()
	local h = leaf.above + body.y + body.h + (number == #own.flow.leaves and own.flow.below or 0)
	local all, leads, by_element = {}, {}, {}
	--: is(all, List(Shown)); is(leads, List(Lead)); is(by_element, Map(Element, Lead))
	shown_in(body, 0, leaf.above, all, false)
	table.sort(all, function(a, b)
		--: is(a, Shown); is(b, Shown)
		return a.number < b.number
	end)
	local function add(element, rect)
		--: is(element, Optional(Element)); is(rect, inline.Rect)
		local around = lead_of(element)
		if not around then return end
		local lead = by_element[around]
		if not lead then
			local is_link, details = around.name == "a", around.parent
			local is_open = nil
			--: is(is_open, Optional(Boolean))
			if not is_link and details then
				is_open = self.opened[details]
				if is_open == nil then is_open = details.attributes.open ~= nil end
			end
			lead = { element = around, to = is_link and around.attributes.href or nil, name = inline.plain(tree.words(around)):gsub("%s+", " "):match("^%s*(.-)%s*$") or "", rects = {}, is_open = is_open }
			--: is(lead, Lead)
			by_element[around], leads[#leads + 1] = lead, lead
		end
		lead.rects[#lead.rects + 1] = rect
	end
	for _, one in ipairs(all) do
		for _, line in ipairs(one.laid.lines) do
			for _, bit in ipairs(line.texts) do
				local metrics = bit.font.metrics(bit.size)
				add(bit.element, { x = one.x + bit.x, y = one.y + bit.y - metrics.ascent, w = bit.w, h = metrics.ascent + metrics.descent })
			end
			for _, bit in ipairs(line.atoms) do add(bit.element, { x = one.x + bit.x, y = one.y + bit.y, w = bit.w, h = bit.h }) end
		end
	end
	-- What it is: the nearest around it that says so.
	local first_text = own.boxed.texts[leaf.from]
	local role, at = "paragraph", leaf.element or first_text and leaf.to >= leaf.from and first_text.box.element or nil
	while at do
		local found = HEADINGS[at.name]
		if found then
			role = found
			break
		end
		if at.name == "li" then
			role = "listitem"
			break
		end
		at = at.parent
	end
	local parts = {}
	--: is(parts, List(String))
	for one = leaf.from, leaf.to do parts[#parts + 1] = readable(self, one, 0, #text_of(self, one), true) end
	if #parts == 0 then
		local content = body.content
		if content and content.is == "thing" then parts[1] = content.label else end
	end
	local said = { role = role, name = table.concat(parts, "\n") }
	--: is(said, Said)
	-- Whole pixels, so that a piece looks the same wherever it has been scrolled to.
	h = max(0, floor(h + 0.5))
	local made = { h = h, wide = extent(body, 0), above = leaf.above, body = body, behind = laid.behind(own.flow, number, body.y + body.h), number = number, leads = leads, said = said, from = leaf.from, to = leaf.to }
	--: is(made, Piece)
	self.pieces[key] = made
	return made
end
--: is_function(Viewing.piece, { Viewing, String }, { Optional(Piece) })

-- From the first to the last.
local function ordered(a, b)
	--: is(a, Point); is(b, Point)
	if b.text < a.text or b.text == a.text and b.byte < a.byte then return b, a end
	return a, b
end
--: is_function(ordered, { Point, Point }, { Point, Point })

local function ranges(self, number)
	--: is(self, Viewing); is(number, Number)
	local out, from, to = {}, self.from, self.to
	--: is(out, List(paint.Range))
	if self.wanted ~= "" then
		for _, one in ipairs(self.found) do if one.text == number then out[#out + 1] = { from = one.from, to = one.to, color = FOUND, ink = nil } end end
	end
	if from and to then
		from, to = ordered(from, to)
		if number >= from.text and number <= to.text then
			local first, last = number == from.text and from.byte or 0, number == to.text and to.byte or #text_of(self, number)
			if last > first then out[#out + 1] = { from = first, to = last, color = SELECTED, ink = nil } end
		end
	end
	return out
end
--: is_function(ranges, { Viewing, Number }, { List(paint.Range) })

function Viewing:draw(key, list, is_behind, is_body)
	--: is(key, String); is(list, lists.DisplayList); is(is_behind, Boolean); is(is_body, Boolean)
	local one, own, formula = self:piece(key), lay(self), self.formula
	if not one or not formula then return end
	local options = { picture = function(element) return image_of(self, element) end, formula = formula, look = function(number) return ranges(self, number) end, bare = own.bare }
	--: is(options, paint.Options)
	if is_behind then for _, around in ipairs(one.behind) do paint.into(list, around, 0, one.above, options) end end
	if is_body then paint.into(list, one.body, 0, one.above, options) end
end

-- The color behind all of it: white if the page says nothing, as in browsers.
function Viewing:canvas()
	self.changes:read("")
	local color = lay(self).canvas
	return color >= 0x1000000 and color or 0xFFFFFFFF
end

-- What of a piece looks different from before, as numbers.
function Viewing:stamp(key)
	--: is(key, String)
	self.changes:read("")
	self.changes:read("selection")
	local one, from, to = self:piece(key), self.from, self.to
	if not one then return { 0 } end
	local out = { self.version }
	--: is(out, List(Number))
	if from and to then
		from, to = ordered(from, to)
		if from.text <= one.to and to.text >= one.from then
			out[2], out[3] = from.text >= one.from and from.text or 0, from.text >= one.from and from.byte or 0
			out[4], out[5] = to.text <= one.to and to.text or huge, to.text <= one.to and to.byte or 0
		end
	end
	return out
end
--: is_function(Viewing.stamp, { Viewing, String }, { List(Number) })

-- Pointing and selecting ----------------------------------------------------------------------------------------------------------

function Viewing:point(key, x, y)
	--: is(key, String); is(x, Number); is(y, Number)
	local one = self:piece(key)
	if not one then return nil end
	local all, best, nearest = {}, nil, huge
	--: is(all, List(Shown)); is(best, Optional(Shown))
	shown_in(one.body, 0, one.above, all, false)
	for _, own in ipairs(all) do
		local dy, dx = max(own.y - y, y - own.y - own.h, 0), max(own.x - x, x - own.x - own.w, 0)
		local far = dy * 1000 + dx
		if far < nearest then best, nearest = own, far end
	end
	if not best then return nil end
	return { text = best.number, byte = inline.place(best.laid, x - best.x, y - best.y) }
end
--: is_function(Viewing.point, { Viewing, String, Number, Number }, { Optional(Point) })

function Viewing:link_at(key, x, y)
	--: is(key, String); is(x, Number); is(y, Number)
	local one = self:piece(key)
	for _, lead in ipairs(one and one.leads or {}) do
		for _, rect in ipairs(lead.rects) do if x >= rect.x and x < rect.x + rect.w and y >= rect.y and y < rect.y + rect.h then return lead end end
	end
	return nil
end
--: is_function(Viewing.link_at, { Viewing, String, Number, Number }, { Optional(Lead) })

function Viewing:select(from, to)
	--: is(from, Optional(Point)); is(to, Optional(Point))
	self.from, self.to = from, to
	self.changes:wrote("selection")
end

function Viewing:unselect() if self.from then self:select(nil, nil) end end

function Viewing:select_word(point)
	--: is(point, Point)
	local text = text_of(self, point.text)
	local cps, offsets = utf8.decode(text)
	local ends, from = segment.word_breaks(cps), 0
	for i in ipairs(cps) do
		local after = offsets[i + 1] or #text
		if ends[i] then
			if point.byte < after or after == #text then return self:select({ text = point.text, byte = from }, { text = point.text, byte = after }) end
			from = after
		end
	end
end

function Viewing:select_block(point)
	--: is(point, Point)
	self:select({ text = point.text, byte = 0 }, { text = point.text, byte = #text_of(self, point.text) })
end

function Viewing:select_all()
	local count = #lay(self).boxed.texts
	if count > 0 then self:select({ text = 1, byte = 0 }, { text = count, byte = #text_of(self, count) }) end
end

local ROWS = { td = true, th = true }
--: is(ROWS, Set(String))
-- The cell that a text is in, and its row.
local function cell_of(self, number)
	--: is(self, Viewing); is(number, Number)
	local own = lay(self).boxed.texts[number]
	local at = own and own.box.element
	while at do
		if ROWS[at.name] then return at, at.parent end
		at = at.parent
	end
	return nil, nil
end
--: is_function(cell_of, { Viewing, Number }, { Optional(Element), Optional(Element) })

function Viewing:selected()
	self.changes:read("selection")
	local from, to = self.from, self.to
	if not from or not to then return "" end
	from, to = ordered(from, to)
	local out = {}
	--: is(out, List(String))
	for number = from.text, to.text do
		local part = readable(self, number, number == from.text and from.byte or 0, number == to.text and to.byte or #text_of(self, number), false)
		if number > from.text then
			-- As browsers do it: a tab between two cells of a row.
			local cell, row = cell_of(self, number)
			local before, row_before = cell_of(self, number - 1)
			out[#out + 1] = cell and before and cell ~= before and row == row_before and "\t" or "\n"
		end
		out[#out + 1] = part
	end
	return table.concat(out)
end
--: is_function(Viewing.selected, { Viewing }, { String })

-- Searching and going -----------------------------------------------------------------------------------------------------------

function Viewing:find(wanted, ignores_case)
	--: is(wanted, String); is(ignores_case, Boolean)
	self.wanted, self.ignores_case, self.found, self.at = wanted, ignores_case, {}, 0
	if wanted ~= "" then
		local blocks, numbers = {}, {}
		--: is(blocks, List(documents.Block)); is(numbers, Map(documents.TextBlock, Number))
		for number in ipairs(lay(self).boxed.texts) do
			local block = { is = "paragraph", text = text_of(self, number), marks = {} }
			--: is(block, documents.Paragraph)
			blocks[number], numbers[block] = block, number
		end
		for i, one in ipairs(documents.find(blocks, wanted, ignores_case)) do
			local place = { text = numbers[one.block] or 0, from = one.from_byte, to = one.to_byte }
			--: is(place, Found)
			self.found[i] = place
		end
	end
	wrote(self)
	return #self.found
end

local function key_with(self, number)
	--: is(self, Viewing); is(number, Number)
	local own = lay(self)
	for i, leaf in ipairs(own.flow.leaves) do if number >= leaf.from and number <= leaf.to then return own.keys[i] end end
	return nil
end
--: is_function(key_with, { Viewing, Number }, { Optional(String) })

function Viewing:key_with(number)
	--: is(number, Number)
	return key_with(self, number)
end
--: is_function(Viewing.key_with, { Viewing, Number }, { Optional(String) })

function Viewing:has_text(key)
	--: is(key, String)
	local own = lay(self)
	local leaf = own.flow.leaves[own.index[key] or 0]
	return leaf ~= nil and leaf.to >= leaf.from
end

-- Where a text is in its piece.
local function shown_text(self, number)
	--: is(self, Viewing); is(number, Number)
	local key = key_with(self, number)
	local one = key and self:piece(key)
	if not one then return nil end
	local all = {}
	--: is(all, List(Shown))
	shown_in(one.body, 0, one.above, all, false)
	for _, own in ipairs(all) do if own.number == number then return own end end
	return nil
end
--: is_function(shown_text, { Viewing, Number }, { Optional(Shown) })

-- The place one letter "before" or "after" this one, in the line "above" or "below", or at the "first" or "last" of its line; nil: there is none.
function Viewing:beside(point, how)
	--: is(point, Point); is(how, String)
	local count = #lay(self).boxed.texts
	local text = text_of(self, point.text)
	if how == "before" or how == "after" then
		local cps, offsets = utf8.decode(text)
		local ends, at = segment.grapheme_breaks(cps), 0
		for i in ipairs(cps) do
			local after = offsets[i + 1] or #text
			if ends[i] then
				if how == "after" and after > point.byte then return { text = point.text, byte = after } end
				if how == "before" and after >= point.byte and at < point.byte then return { text = point.text, byte = at } end
				at = after
			end
		end
		local other = point.text + (how == "after" and 1 or -1)
		if other < 1 or other > count then return nil end
		return { text = other, byte = how == "after" and 0 or #text_of(self, other) }
	end
	local own = shown_text(self, point.text)
	local lines = own and own.laid.lines
	if not own or not lines then return nil end
	local at = 1
	for i, line in ipairs(lines) do if line.from <= point.byte then at = i end end
	local line = lines[at]
	if not line then return nil end
	if how == "first" then return { text = point.text, byte = line.from } elseif how == "last" then return { text = point.text, byte = line.to } end
	local rects = inline.rects(own.laid, max(line.from, min(point.byte, line.to - 1)), max(line.from, min(point.byte, line.to - 1)) + 1)
	local rect = rects[1]
	local x = rect and own.x + (point.byte >= line.to and rect.x + rect.w or rect.x) or own.x
	local next_line = lines[at + (how == "below" and 1 or -1)]
	if next_line then return { text = point.text, byte = inline.place(own.laid, x - own.x, next_line.top + next_line.h / 2) } end
	local other = point.text + (how == "below" and 1 or -1)
	local there = other >= 1 and other <= count and shown_text(self, other) or nil
	if not there then return nil end
	local edge = there.laid.lines[how == "below" and 1 or #there.laid.lines]
	return { text = other, byte = edge and inline.place(there.laid, x - there.x, edge.top + edge.h / 2) or 0 }
end
--: is_function(Viewing.beside, { Viewing, Point, String }, { Optional(Point) })

function Viewing:next(by)
	--: is(by, Number)
	local count, from = #self.found, self.from
	if count == 0 then return nil end
	if self.at == 0 and from then
		-- From what is selected on.
		for i, one in ipairs(self.found) do if one.text < from.text or one.text == from.text and one.from < from.byte then self.at = i end end
		if by < 0 then self.at = self.at + 1 end
	elseif self.at == 0 and by < 0 then self.at = 1 end
	self.at = (self.at + by - 1) % count + 1
	local one = self.found[self.at]
	if not one then return nil end
	self:select({ text = one.text, byte = one.from }, { text = one.text, byte = one.to })
	return key_with(self, one.text)
end
--: is_function(Viewing.next, { Viewing, Number }, { Optional(String) })

function Viewing:go(name)
	--: is(name, String)
	local wanted = nil
	--: is(wanted, Optional(Element))
	for _, element in ipairs(tree.all(self.page.root)) do if not wanted and (element.attributes.id == name or element.name == "a" and element.attributes.name == name) then wanted = element end end
	if not wanted then return nil end
	local own = lay(self)
	-- The first text in it, or after it.
	local order, at = {}, 0
	--: is(order, Map(Element, Number))
	for i, element in ipairs(tree.all(self.page.root)) do order[element] = i end
	local from = order[wanted] or 0
	for i, leaf in ipairs(own.flow.leaves) do
		local last = leaf.element and order[leaf.element] or 0
		for number = leaf.from, leaf.to do
			local text = own.boxed.texts[number]
			for _, piece in ipairs(text and text.lines.pieces or {}) do
				local element = nil
				--: is(element, Optional(Element))
				if piece.is == "text" then element = piece.element elseif piece.is == "open" then element = piece.element elseif piece.is == "atom" then element = piece.element else end
				last = max(last, element and order[element] or 0)
			end
		end
		if last >= from then return own.keys[i] end
		at = i
	end
	return own.keys[at]
end
--: is_function(Viewing.go, { Viewing, String }, { Optional(String) })

function Viewing:press(lead)
	--: is(lead, Lead)
	local to = lead.to
	if not to then
		local details = lead.element.parent
		if details then
			self.opened[details] = not lead.is_open
			self.old, self.laid, self.pieces = lay(self).keys, nil, {}
			wrote(self)
		end
		return nil
	end
	to = to:match("^%s*(.-)%s*$") or ""
	if to:sub(1, 1) == "#" then
		return self:go((to:sub(2):gsub("%%(%x%x)", function(code) return string.char(tonumber(code, 16) or 0) end)))
	end
	-- A tab or line in a scheme counts for nothing to browsers, so what has one isn't what it seems to be.
	local scheme = to:gsub("%c", ""):match("^([%a][%w+.-]*):")
	scheme = scheme and scheme:lower()
	if to ~= "" and not to:find("%c") and (not scheme or scheme == "http" or scheme == "https" or scheme == "mailto") then self.options.follow(to) end
	return nil
end
--: is_function(Viewing.press, { Viewing, Lead }, { Optional(String) })

-- What isn't there ----------------------------------------------------------------------------------------------------------------

function Viewing:outside()
	self.changes:read("")
	local known = self.report
	if not known then
		known = outside.of(self.page, self.sheets, { setting = setting_of(self), is_any_width = true, is_any_look = true })
		self.report = known
	end
	return known
end
--: is_function(Viewing.outside, { Viewing }, { outside.Report })

function Viewing:missing() return outside.said(self:outside()) end

function Viewing:unloaded()
	local out = {}
	--: is(out, List(outside.Wanted))
	for _, one in ipairs(self:outside().wanted) do
		local held = self.held[one.address]
		local is_here = one.what == "picture" and held ~= nil and held.image ~= nil or one.what == "style" and self.sheets_held[one.address] ~= nil
		if not is_here then out[#out + 1] = one end
	end
	return out
end
--: is_function(Viewing.unloaded, { Viewing }, { List(outside.Wanted) })

function Viewing:html()
	self.changes:read("")
	if self.sheet == "" then return self.page end
	local page, is_there = from_document.page, false
	local source = self.source
	if not source or source.is ~= "document" then return self.page end
	-- A tree of its own, as whoever gets it changes it.
	local own = page(source.document, { colored = self.options.colored })
	for _, node in ipairs(own.root.nodes) do
		if node.is == "element" and node.name == "head" and not is_there then
			local style = tree.element("style", {}, -1)
			tree.add(style, tree.text(self.sheet))
			tree.add(node, style)
			is_there = true
		else end
	end
	return own
end
--: is_function(Viewing.html, { Viewing }, { tree.Page })

M.Viewing = Viewing

return M
