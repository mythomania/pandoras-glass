-- A document that is shown: what there is to see of it, what is selected in it and what was searched for. It is the same where we draw it
-- (pages.document_element) and in a web page (pages.sandboxed_iframe), and says `changes`.
--
--   viewing.new(options) -> Viewing
--     options.fonts: pages.fonts'. options.math_families: with letters for formulas
--     options.look: how a Document looks (from_document.Look), for the light or dark look; asked for again after viewing:restyle()
--     options.is_dark(): whether the dark look is wanted; a page of HTML is asked for that one
--     options.load: gets what a page asks for. nil: nothing is loaded, and viewing:unloaded() says what was asked for. It is never asked
--     for scripts, frames, sound or video
--     options.picture: reads the bytes of a picture. nil: none is shown
--     options.image(address, told): reads the picture at an address itself, instead of `load` and `picture`. nil: these two do. What is in
--     the document itself is always read by these
--     options.colored: how code is built (from_document)
--     options.highlight: colors for code beyond that, asked for when a piece of code is drawn first; nil: none. marks(code, told): tells
--     what stands where in it (writing.syntax_highlighter), once or never. color(name): of
--       a mark with this name, nil: as the text
--     options.halo(): around all letters, or nil. options.is_clear: a page without a background of its own has none, instead of a white one
--     options.instead: links instead of pictures (from_document); nil: none
--     options.follow(address): somebody pressed a link that leads out of the document. Only http:, https:, mailto: and addresses without a
--   scheme get there viewing:show(source, is_newer): something else, or if is_newer, the same after it has changed. What was seen stays
--     where it was, as long as it's still there, and so does what is selected; in a newer one also what was unfolded, and the pictures,
--     until they have been read again
--     source: { discriminator = "page", html } or { discriminator = "document", document }
--   viewing:fit(w, h, screen_w, screen_h, density): how much room there is. Whoever shows it says so before it asks for anything
--   viewing:keys() -> the pieces that it consists of, one below the other, each with a name that it keeps as long as it says the same.
--   viewing:index_of(key) -> index, is_there viewing:piece(key) -> Piece, laid out for the room that there is; its y begins at the end of
--   the piece before viewing:draw(key, list): draws it
--   viewing:point(key, x, y) -> Point: the letter there, or the one next to it. viewing:link_at(key, x, y) -> Lead, or nil
--   viewing:select(from, to), viewing:select_word(point), viewing:select_block(point), viewing:select_all(), viewing:unselect();
--   viewing:selected() -> the text, "" if nothing is viewing:beside(point, how) -> Point: one letter or line further.
--   viewing:key_with(number) -> the key of the piece that a text is in. viewing:has_text(key) viewing:find(wanted, ignores_case): from now
--     on this is marked; "" ends it. viewing:find_more() -> whether that was all: looks through some more of the texts, as all of a book
--   can take longer than a frame. After the document has changed it begins anew viewing:found_now() -> count, at, is_done: how many by now,
--   and which of them is selected, or nil viewing:begins(), viewing:has_found_from(point), viewing:around_found(at): where what is selected
--   begins, whether one is known from there on, what is written around one of them viewing:next(by, from) -> the key of the piece with the
--     one that is so many further, round the end, or nil; it is selected then. by 0: the first from `from` on, a Point. Otherwise `from` is
--   where to begin if nothing is selected viewing:go(name) -> the key of the piece in which the element with this id is, or nil.
--   viewing:headings() -> those of the page with an id, in their order viewing:block_at(key) -> the block of the document that this piece
--   shows, or the next one after it that has a text; nil: none, or this is a page viewing:press(lead): what a link or a summary does; the
--   key of a piece to go to, if it leads there viewing:outside() -> outside.Report. viewing:missing() -> a line for people on what isn't
--   shown as it is meant to be, or nil viewing:unloaded() -> what was asked for and not loaded
--   viewing:html() -> all of it as a page for pages.sandboxed_iframe or a web engine, with how it looks in it
local boxes = require("pages.box_tree")
local changes = require("object_store.change_tracking")
local colorers = require("writing.syntax_highlighter")
local documents = require("documents.document")
local fonts = require("pages.fonts")
local formulas = require("pages.formulas")
local from_document = require("pages.from_document")
local hash = require("web.hash")
local html = require("pages.html")
local inline = require("pages.inline_formatting")
local laid = require("pages.page_layout")
local laying = require("pages.formulas.formula_layout")
local lists = require("draw.display_list")
local media = require("pages.media")
local outside = require("pages.unsupported_features")
local paint = require("pages.page_painter")
local pixel_images = require("draw.pixel_image")
local placed = require("pages.box_fragments")
local properties = require("pages.properties")
local results = require("results")
local segment = require("unicode.segmentation")
local styles = require("pages.styles")
local syntax = require("documents.syntax")
local tree = require("pages.dom_tree")
local utf8 = require("unicode.utf8")

local M = {}

local floor, max, min, huge = math.floor, math.max, math.min, math.huge

--: local Element = tree.Element
--: local Placed = placed.BoxFragment
--: PageSource = { discriminator = "page", html = results.Content(String) }
--: DocumentSource = { discriminator = "document", document = documents.Document }
--: Source = OneOf(PageSource, DocumentSource)
--: Loaded = { content = results.Content(String) }
--: Load = Function({ outside.RequestedResource, results.ResultCallback(results.Content(String)) }, { results.Operation })
--: ReadPicture = Function({ String, results.ResultCallback(pixel_images.PixelImage) }, { results.Operation })
--: Highlight = { marks = Function({ documents.Code, Function({ List(colorers.HighlightedRange) }, {}) }, {}), color = Function({ String }, { Optional(Number) }) }
--: Heading = { level = Number, name = String, id = String }
--: Options = { fonts = fonts.Fonts, math_families = List(String), get_document_style = Function({}, { from_document.DocumentStyle }), is_dark = Function({}, { Boolean }), load = Optional(Load), picture = Optional(ReadPicture), image = Optional(ReadPicture), highlight = Optional(Highlight), get_text_halo = Optional(Function({}, { Optional(lists.Halo) })), is_clear = Optional(Boolean), colored = Function({ documents.Code }, { Optional(syntax.Node) }), follow = Function({ String }, {}), instead = Optional(from_document.GetImageReplacement) }
-- text: its number on the page. byte: in it.
--: Point = { text = Number, byte = Number }
-- Something in a page that can be pressed. to: where it leads, nil for the summary of a <details>. rects: where it's seen in its piece.
-- name: for those who can't see it.
--: Lead = { element = Element, to = Optional(String), name = String, rects = List(inline.Rectangle), is_open = Optional(Boolean) }
-- What of a piece is to be said: role as in ARIA. level: of a heading.
--: Said = { role = String, name = String }
-- h: with the room above it. wide: how far what's in it reaches, which can be further than the room. leads: in their order. said: what it
-- is for those who can't see it.
--: Piece = { h = Number, wide = Number, space_above = Number, body = Placed, behind = List(Placed), number = Number, leads = List(Lead), said = Said, from = Number, to = Number }
--: Room = { w = Number, h = Number, screen_w = Number, screen_h = Number, density = Number }
--: Found = { text = Number, from = Number, to = Number }
-- image, bytes: nil while they are on their way, or if there are none.
--: Held = { image = Optional(pixel_images.PixelImage), bytes = Optional(String) }

local SELECTED, FOUND = 0x663584E4, 0x66F5C211

local Viewing = {}
Viewing.__index = Viewing

--: Laid = { styling = styles.Styling, boxed = boxes.BoxTree, layer = laid.PageLayout, flow = laid.Flow, keys = List(String), index = Map(String, Number), canvas = Number, bare = Optional(Element), marked_w = List(Number), w = Number }

function M.new(options)
	--: is(options, Options)
	--: returns(Viewing)
	local page = { root = tree.create_element("html", {}, -1), quirks_mode = "no" }
	--: is(page, tree.Page)
	local texts, pieces, held, former, sheets_held, opened, waiting, old, found, found_in = {}, {}, {}, {}, {}, {}, {}, {}, {}, {}
	--: is(texts, Map(Number, String)); is(pieces, Map(String, Piece)); is(held, Map(String, Held)); is(former, Map(String, Held)); is(sheets_held, Map(String, String)); is(opened, Map(Element, Boolean)); is(waiting, List(results.Operation)); is(old, List(String)); is(found, List(Found)); is(found_in, Map(Number, List(Found)))
	local room = { w = 600, h = 400, screen_w = 600, screen_h = 400, density = 1 }
	--: is(room, Room)
	local sources, tints = {}, {} --: is(sources, Map(Element, documents.Block)); is(tints, Map(documents.Code, List(paint.TextColorRange)))
	local self = setmetatable({ sources = sources, tints = tints, options = options, page = page, sheets = styles.load(page, {}), sheet = "", changes = changes.new(), texts = texts, pieces = pieces, held = held, former = former, sheets_held = sheets_held, opened = opened, pending_operations = waiting, old = old, found = found, found_in = found_in, looked = 0,
		room = room, laid = nil, formula = nil, source = nil, from = nil, to = nil, version = 0, report = nil, wanted = "", ignores_case = true }, Viewing)
	--: is(self.formula, Optional(Function({ Element, properties.Style }, { laying.Laid }))); is(self.laid, Optional(Laid)); is(self.source, Optional(Source)); is(self.from, Optional(Point)); is(self.to, Optional(Point)); is(self.report, Optional(outside.Report))
	return self
end

local function wrote(self)
	--: is(self, Viewing)
	--: returns()
	self.version = self.version + 1
	self.changes:record_change("")
end

-- What the page asks for ---------------------------------------------------------------------------------------------------------

-- The bytes that are in an address itself (RFC 2397); nil: there are none.
local function bytes_of(address)
	--: is(address, String)
	--: returns(Optional(String))
	local head, rest = address:match("^%s*[dD][aA][tT][aA]:([^,]*),(.*)$")
	if not head or not rest then return nil end
	rest = rest:gsub("%%(%x%x)", function(code) return string.char(tonumber(code, 16) or 0) end)
	if head:lower():find(";%s*base64%s*$") then return hash.bytes_from_base64((rest:gsub("%s+", ""))) end
	return rest
end

-- Asks once; heard gets the bytes, if they ever come.
local function ask(self, address, what, heard)
	--: is(self, Viewing); is(address, String); is(what, OneOf("picture", "style")); is(heard, Function({ String }, {}))
	--: returns()
	local load, source = self.options.load, self.source
	local own = bytes_of(address)
	if own then return heard(own) end
	local function told(result)
		--: is(result, results.Result(results.Content(String)))
		-- What was asked for by something that isn't shown any more is nobody's.
		if result.discriminator == "done" then if self.source == source then heard(result.value) end else end
	end
	--: is(told, results.ResultCallback(results.Content(String)))
	local wish = { url = address, resource_type = what }
	--: is(wish, outside.RequestedResource)
	if source and what == "picture" then
		local read = nil
		--: is(read, Optional(Function({ documents.Picture, results.ResultCallback(results.Content(String)) }, { results.Operation })))
		if source.discriminator == "document" then read = source.document.read_picture else end
		if read then
			local picture = { discriminator = "picture", from_byte = 0, to_byte = 0, address = address, title = nil }
			--: is(picture, documents.Picture)
			self.pending_operations[#self.pending_operations + 1] = read(picture, function(result)
				--: is(result, results.Result(results.Content(String)))
				if result.discriminator == "done" then told(result) else
					if load and self.source == source then self.pending_operations[#self.pending_operations + 1] = load(wish, told) end
				end
			end)
			return
		end
	end
	if load then self.pending_operations[#self.pending_operations + 1] = load(wish, told) end
end

local function image_of(self, element)
	--: is(self, Viewing); is(element, Element)
	--: returns(Optional(pixel_images.PixelImage))
	local address, read = element.attributes.src or "", self.options.picture
	local known = self.held[address]
	if known then return known.image end
	-- Until it has arrived, the one of the version before, so that nothing jumps.
	local before = self.former[address]
	local own = { image = before and before.image, bytes = before and before.bytes }
	--: is(own, Held)
	self.held[address] = own
	local function shows(image)
		--: is(image, pixel_images.PixelImage)
		--: returns()
		if self.held[address] ~= own then return end
		own.image = image
		self.laid, self.pieces = nil, {}
		wrote(self)
	end
	local direct = self.options.image
	if direct and address ~= "" and not address:find("^%s*[dD][aA][tT][aA]:") then
		self.pending_operations[#self.pending_operations + 1] = direct(address, function(result)
			--: is(result, results.Result(pixel_images.PixelImage))
			if result.discriminator == "done" then shows(result.value) else end
		end)
	elseif address ~= "" then
		ask(self, address, "picture", function(bytes)
			if self.held[address] ~= own then return end
			own.bytes = bytes
			if not read then return wrote(self) end
			self.pending_operations[#self.pending_operations + 1] = read(bytes, function(result)
				--: is(result, results.Result(pixel_images.PixelImage))
				if result.discriminator == "done" then shows(result.value) else end
			end)
		end)
	end
	return own.image
end

-- Laying out ---------------------------------------------------------------------------------------------------------------------

local function setting_of(self)
	--: is(self, Viewing)
	--: returns(media.MediaEnvironment)
	local room, own = self.room, self.options.fonts
	local function zero(families)
		--: is(families, List(String))
		--: returns(Number)
		return own.find_font(families, 400, false).get_metrics(1000).zero_width / 1000
	end
	local setting = { viewport_width = room.w, viewport_height = room.h, screen_width = room.screen_w, screen_height = room.screen_h, device_pixel_ratio = room.density, prefers_dark = self.options.is_dark(), default_font_size = 16, get_zero_width_ratio = zero }
	--: is(setting, media.MediaEnvironment)
	return setting
end

local function reopen(self)
	--: is(self, Viewing)
	--: returns()
	local own = { self.sheet }
	--: is(own, List(String))
	self.sheets = styles.load(self.page, { additional_sheets = self.sheet ~= "" and own or nil, find_style_sheet = function(address)
		return self.sheets_held[address]
	end })
	self.laid, self.pieces, self.report = nil, {}, nil
end

-- A number for what a piece says, as its name must not be as long as itself.
local function sum_of(text)
	--: is(text, String)
	--: returns(String)
	local a, b = 5381, 52711
	for i = 1, #text do
		local one = text:byte(i) or 0
		a, b = (a * 33 + one) % 4294967296, (b * 31 + one) % 4294967291
	end
	return ("%x%x"):format(a, b)
end

local function text_of(self, number)
	--: is(self, Viewing); is(number, Number)
	--: returns(String)
	local known, own = self.texts[number], self.laid
	if known then return known end
	local made = own and number <= #own.boxed.text_blocks and own.layer.get_formatting_context(number).text or ""
	self.texts[number] = made
	return made
end

local function lay(self)
	--: is(self, Viewing)
	--: returns(Laid)
	local room, known = self.room, self.laid
	if known then
		if known.w == room.w then return known end
		-- Another width, with the same rules: only the lines are others.
		local is_other = false
		for _, w in ipairs(known.marked_w) do is_other = is_other or (known.w < w) ~= (room.w < w) end
		if not is_other then
			known.flow, known.w = known.layer.layout_flow(room.w, room.h), room.w
			self.pieces = {}
			return known
		end
	end
	local setting = setting_of(self)
	local styling = styles.create_styling(self.sheets, setting)
	local boxed = boxes.create(self.page, styling, { is_details_open = function(element)
		--: is(element, Element)
		local own = self.opened[element]
		if own == nil then return element.attributes.open ~= nil end
		return own
	end })
	local formulas_made = weak_map()
	--: is(formulas_made, Map(Element, laying.Laid))
	local function formula(element, style)
		--: is(element, Element); is(style, properties.Style)
		--: returns(laying.Laid)
		local made = formulas_made[element]
		if not made then
			made = formulas.laid(element, { size = style.font_size, fonts = function(weight, is_italic)
				--: is(weight, Number); is(is_italic, Boolean)
				return self.options.fonts.find_font(self.options.math_families, weight, is_italic).font_list
			end })
			formulas_made[element] = made
		end
		return made
	end
	local layer = laid.create(boxed, { fonts = self.options.fonts, has_quirky_line_height = self.page.quirks_mode ~= "no", is_quirks_mode = self.page.quirks_mode == "quirks", get_formula_layout = formula, get_natural_size = function(element)
		--: is(element, Element)
		local image = image_of(self, element)
		if not image then return nil end
		local size = { image.width, image.height }
		--: is(size, laid.NaturalSize)
		return size
	end })
	local flow = layer.layout_flow(room.w, room.h)
	local color, bare = paint.find_canvas_background(self.page, styling)
	local own = { styling = styling, boxed = boxed, layer = layer, flow = flow, keys = {}, index = {}, canvas = color, bare = bare, marked_w = styles.list_width_breakpoints(self.sheets, setting), w = room.w }
	--: is(own, Laid)
	local counts = {}
	--: is(counts, Map(String, Number))
	for i, leaf in ipairs(flow.leaves) do
		local parts = { leaf.element and leaf.element.name or "" }
		--: is(parts, List(String))
		-- As it's written, which is there without looking at how lines can be broken.
		for number = leaf.first_text_block_index, leaf.last_text_block_index do
			local text = boxed.text_blocks[number]
			for _, piece in ipairs(text and text.content.items or {}) do if piece.discriminator == "text" then parts[#parts + 1] = piece.text else end end
			parts[#parts + 1] = "\n"
		end
		local name = sum_of(table.concat(parts))
		local count = (counts[name] or 0) + 1
		counts[name] = count
		-- Those that say the same are told apart by their order.
		if count > 1 then name = name .. "." .. count end
		own.keys[i], own.index[name] = name, i
	end
	self.laid, self.texts, self.pieces, self.formula = own, {}, {}, formula
	return own
end

function Viewing:fit(w, h, screen_w, screen_h, density)
	--: is(w, Number); is(h, Number); is(screen_w, Number); is(screen_h, Number); is(density, Number)
	--: returns()
	local room = self.room
	if w == room.w and h == room.h and density == room.density and screen_w == room.screen_w and screen_h == room.screen_h then return end
	local new = { w = w, h = h, screen_w = screen_w, screen_h = screen_h, density = density }
	--: is(new, Room)
	self.room = new
	-- Heights only count where a page asks for them, and then it's laid out anew.
	if density ~= room.density or h ~= room.h then self.laid = nil end
	self.pieces = {}
	-- Whoever shows a piece has it as it was in the other room: whether it's too wide, and what is in it.
	self.changes:record_change("")
end

function Viewing:restyle()
	local source = self.source
	if source then self:set_source(source) end
end

local function unfolding(self)
	--: is(self, Viewing)
	--: returns(List(Element))
	local out = {}
	--: is(out, List(Element))
	for _, element in ipairs(tree.list_descendant_elements(self.page.root)) do if element.name == "details" then out[#out + 1] = element end end
	return out
end

function Viewing:set_source(source, is_newer)
	--: is(source, Source); is(is_newer, Optional(Boolean))
	--: returns()
	local before, from, to = self.laid, self.from, self.to
	-- Where the ends of what is selected were, by what they are in.
	--: Kept = { key = String, nth = Number, byte = Number, text = String }
	local function keep(point)
		--: is(point, Optional(Point))
		--: returns(Optional(Kept))
		if not point or not before then return nil end
		for i, leaf in ipairs(before.flow.leaves) do
			if point.text >= leaf.first_text_block_index and point.text <= leaf.last_text_block_index then return { key = before.keys[i] or "", nth = point.text - leaf.first_text_block_index, byte = point.byte, text = text_of(self, point.text) } end
		end
		return nil
	end
	local kept_from, kept_to = keep(from), keep(to)
	for _, one in ipairs(self.pending_operations) do one.cancel() end
	self.pending_operations, self.old = {}, before and before.keys or {}
	local is_same = self.source == source
	self.source, self.from, self.to = source, nil, nil
	if not is_same then self.former, self.held, self.sheets_held = is_newer and self.held or {}, {}, {} else
		-- Those that were still being read were stopped above, so they are asked for again.
		for address, one in pairs(self.held) do if not one.image and not one.bytes then self.held[address] = nil end end
	end
	-- What somebody has opened or closed: by how many of them are before it, as the elements will be others.
	local opened = {}
	--: is(opened, Map(Number, Boolean))
	if is_same or is_newer then for i, one in ipairs(unfolding(self)) do opened[i] = self.opened[one] end end
	self.opened = {}
	local sources = {} --: is(sources, Map(Element, documents.Block))
	if source.discriminator == "page" then self.page, self.sheet = html.parse_page(source.html), ""
	else
		self.page, sources = from_document.page(source.document, { colored = self.options.colored, instead = self.options.instead })
		self.sheet = from_document.sheet(self.options.get_document_style())
	end
	self.sources, self.tints = sources, {}
	for i, one in ipairs(unfolding(self)) do
		local is_open = opened[i]
		self.opened[one] = is_open
		if is_open ~= nil then one.attributes.open = is_open and "" or nil end
	end
	reopen(self)
	for _, address in ipairs(self.sheets.missing_urls) do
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
			--: returns(Optional(Point))
			local leaf = after.flow.leaves[after.index[one.key] or 0]
			local number = leaf and leaf.first_text_block_index + one.nth or 0
			if not leaf or number > leaf.last_text_block_index or text_of(self, number) ~= one.text then return nil end
			return { text = number, byte = one.byte }
		end
		local first, last = back(kept_from), back(kept_to)
		if first and last then self.from, self.to = first, last end
	end
	if self.wanted ~= "" then self:find(self.wanted, self.ignores_case) end
	wrote(self)
end

-- What is shown now, as it was given.
function Viewing:now()
	--: returns(Optional(Source))
	self.changes:read("")
	return self.source
end

-- Its pieces ---------------------------------------------------------------------------------------------------------------------

function Viewing:keys()
	self.changes:read("")
	return lay(self).keys
end

function Viewing:index_of(key)
	--: is(key, String)
	--: returns(Number, Boolean)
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

-- All texts in it, with where they are.
--: Shown = { number = Number, laid = inline.InlineLayout, x = Number, y = Number, w = Number, h = Number }
local function shown_in(one, x, y, out, is_whole)
	--: is(one, Placed); is(x, Number); is(y, Number); is(out, List(Shown)); is(is_whole, Boolean)
	--: returns()
	x, y = x + one.x, y + one.y
	local content = one.content
	if content and content.discriminator == "inline" then
		local cx, cy = x + one.content_x, y + one.content_y
		if content.text_block_index > 0 or is_whole then out[#out + 1] = { number = content.text_block_index, laid = content.inline_layout, x = cx, y = cy, w = max(one.content_width, content.inline_layout.content_width), h = content.inline_layout.height } end
		for bit, inner in pairs(content.fragments_by_atomic_inline) do shown_in(inner, cx + bit.x, cy + bit.y, out, is_whole) end
	else end
	for _, child in ipairs(one.children) do shown_in(child, x, y, out, is_whole) end
end

-- How far everything in it reaches. A box that would have a scroll bar of its own is made as wide as what's in it, as the whole piece is
-- moved from side to side.
local function extent(one, x)
	--: is(one, Placed); is(x, Number)
	--: returns(Number)
	x = x + one.x
	local right, content, style = x + one.width, one.content, one.style
	local scrolls = one.clips_overflow and style ~= nil and style.overflow_x == "auto"
	if one.clips_overflow and not scrolls then return right end
	local reach = 0
	if content and content.discriminator == "inline" then reach = x + one.content_x + content.inline_layout.content_width else end
	for _, child in ipairs(one.children) do reach = max(reach, extent(child, x)) end
	if not scrolls or not style then return max(right, reach) end
	local after = placed.resolve_length(style.padding_right, one.width) + placed.get_used_border_width(style.border_right)
	if reach + after > right + 0.5 then
		right = reach + after
		one.width = right - x
	end
	return right
end

local HEADINGS = { h1 = "heading", h2 = "heading", h3 = "heading", h4 = "heading", h5 = "heading", h6 = "heading", table = "table", blockquote = "blockquote", pre = "code", hr = "separator", img = "img", math = "math" }
--: is(HEADINGS, Map(String, String))

-- The nearest around an element that can be pressed.
local function lead_of(element)
	--: is(element, Optional(Element))
	--: returns(Optional(Element))
	local at = element
	while at do
		if at.name == "a" and at.attributes.href or at.name == "summary" and at.parent and at.parent.name == "details" then return at end
		at = at.parent
	end
	return nil
end

local OBJECT = "\239\191\188"
-- A part of a text, with what is said instead of a picture or a formula in it. Of a picture only to who can't see it.
local function readable(self, number, from, to, has_pictures)
	--: is(self, Viewing); is(number, Number); is(from, Number); is(to, Number); is(has_pictures, Boolean)
	--: returns(String)
	local text, own = text_of(self, number), lay(self).boxed.text_blocks[number]
	local labels, nth = {}, 0
	--: is(labels, List(String))
	if own and text:find(OBJECT, 1, true) then
		for _, piece in ipairs(own.content.items) do
			if piece.discriminator == "atomic_inline" then
				local what, label = piece.box.content, ""
				local element = piece.element
				local written = element and element.attributes["data-written"]
				-- A placeholder is copied as it is written.
				if written then label = written elseif what.discriminator == "replaced" then if what.replaced_kind == "formula" or has_pictures and what.replaced_kind == "picture" then label = what.label end else end
				labels[#labels + 1] = label
			else end
		end
		local _, before = text:sub(1, from):gsub(OBJECT, "")
		nth = before
	end
	return (inline.remove_control_characters(text:sub(from + 1, to)):gsub(OBJECT, function()
		nth = nth + 1
		return labels[nth] or ""
	end))
end

function Viewing:get_block_layout(key)
	--: is(key, String)
	--: returns(Optional(Piece))
	self.changes:read("")
	local own = lay(self)
	local known = self.pieces[key]
	if known then return known end
	local number = own.index[key] or 0
	local leaf = own.flow.leaves[number]
	if not leaf then return nil end
	local body = leaf.layout()
	local h = leaf.space_above + body.y + body.height + (number == #own.flow.leaves and own.flow.space_below or 0)
	local all, leads, by_element = {}, {}, {}
	--: is(all, List(Shown)); is(leads, List(Lead)); is(by_element, Map(Element, Lead))
	shown_in(body, 0, leaf.space_above, all, false)
	table.sort(all, function(a, b)
		--: is(a, Shown); is(b, Shown)
		return a.number < b.number
	end)
	local function add(element, rect)
		--: is(element, Optional(Element)); is(rect, inline.Rectangle)
		--: returns()
		local around = lead_of(element)
		if not around then return end
		local known = by_element[around]
		local lead = known
		if not lead then
			local is_link, details = around.name == "a", around.parent
			local is_open = nil
			--: is(is_open, Optional(Boolean))
			if not is_link and details then
				is_open = self.opened[details]
				if is_open == nil then is_open = details.attributes.open ~= nil end
			end
			lead = { element = around, to = is_link and around.attributes.href or nil, name = inline.remove_control_characters(tree.get_text_content(around)):gsub("%s+", " "):match("^%s*(.-)%s*$") or "", rects = {}, is_open = is_open }
			--: is(lead, Lead)
		end
		lead.rects[#lead.rects + 1] = rect
		if not known then by_element[around], leads[#leads + 1] = lead, lead end
	end
	for _, one in ipairs(all) do
		for _, line in ipairs(one.laid.lines) do
			for _, bit in ipairs(line.text_fragments) do
				local metrics = bit.font.get_metrics(bit.font_size)
				add(bit.element, { x = one.x + bit.x, y = one.y + bit.baseline - metrics.ascent, width = bit.width, height = metrics.ascent + metrics.descent })
			end
			for _, bit in ipairs(line.atomic_fragments) do add(bit.element, { x = one.x + bit.x, y = one.y + bit.y, width = bit.width, height = bit.height }) end
		end
	end
	-- What it is: the nearest around it that says so.
	local first_text = own.boxed.text_blocks[leaf.first_text_block_index]
	local role, at = "paragraph", leaf.element or first_text and leaf.last_text_block_index >= leaf.first_text_block_index and first_text.box.element or nil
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
	for one = leaf.first_text_block_index, leaf.last_text_block_index do parts[#parts + 1] = readable(self, one, 0, #text_of(self, one), true) end
	if #parts == 0 then
		local content = body.content
		if content and content.discriminator == "replaced" then parts[1] = content.label else end
	end
	local said = { role = role, name = table.concat(parts, "\n") }
	--: is(said, Said)
	-- Whole pixels, so that a piece looks the same wherever it has been scrolled to.
	h = max(0, floor(h + 0.5))
	local made = { h = h, wide = extent(body, 0), space_above = leaf.space_above, body = body, behind = laid.layout_container_backgrounds(own.flow, number, body.y + body.height), number = number, leads = leads, said = said, from = leaf.first_text_block_index, to = leaf.last_text_block_index }
	--: is(made, Piece)
	self.pieces[key] = made
	return made
end

-- From the first to the last.
local function ordered(a, b)
	--: is(a, Point); is(b, Point)
	--: returns(Point, Point)
	if b.text < a.text or b.text == a.text and b.byte < a.byte then return b, a end
	return a, b
end

local function ranges(self, number)
	--: is(self, Viewing); is(number, Number)
	--: returns(List(paint.Highlight))
	local out, from, to = {}, self.from, self.to
	--: is(out, List(paint.Highlight))
	if self.wanted ~= "" then
		for _, one in ipairs(self.found_in[number] or {}) do out[#out + 1] = { start_byte = one.from, end_byte = one.to, background_color = FOUND, text_color = nil } end
	end
	if from and to then
		from, to = ordered(from, to)
		if number >= from.text and number <= to.text then
			local first, last = number == from.text and from.byte or 0, number == to.text and to.byte or #text_of(self, number)
			if last > first then out[#out + 1] = { start_byte = first, end_byte = last, background_color = SELECTED, text_color = nil } end
		end
	end
	return out
end

-- The colors of code; asks for them if nobody has yet.
local function tints_of(self, number)
	--: is(self, Viewing); is(number, Number)
	--: returns(Optional(List(paint.TextColorRange)))
	local by, own = self.options.highlight, lay(self).boxed.text_blocks[number]
	if not by or not own then return nil end
	local at = own.box.element
	while at and at.name ~= "pre" do at = at.parent end
	local block = at and self.sources[at]
	if not block then return nil end
	if block.discriminator ~= "code" then return nil else end
	local code, known = block, self.tints[block]
	if known then return known end
	self.tints[code] = {}
	by.marks(code, function(marks)
		--: is(marks, List(colorers.HighlightedRange))
		if not self.tints[code] then return end
		local out = {} --: is(out, List(paint.TextColorRange))
		for _, one in ipairs(marks) do
			local color = by.color(one.name)
			if color then out[#out + 1] = { start_byte = one.from_byte, end_byte = one.to_byte, color = color } end
		end
		self.tints[code] = out
		wrote(self)
	end)
	return nil
end

function Viewing:draw(key, list, is_behind, is_body)
	--: is(key, String); is(list, lists.DisplayList); is(is_behind, Boolean); is(is_body, Boolean)
	--: returns()
	local one, own, formula = self:get_block_layout(key), lay(self), self.formula
	if not one or not formula then return end
	local options = { get_image = function(element) return image_of(self, element) end, get_formula_layout = formula, get_highlights = function(number) return ranges(self, number) end, get_text_colors = function(number) return tints_of(self, number) end, text_halo = self.options.get_text_halo and self.options.get_text_halo() or nil, element_without_background = own.bare }
	--: is(options, paint.Options)
	if is_behind then for _, around in ipairs(one.behind) do paint.paint(list, around, 0, one.space_above, options) end end
	if is_body then paint.paint(list, one.body, 0, one.space_above, options) end
end

-- The color behind all of it: white if the page says nothing, as in browsers.
function Viewing:canvas()
	self.changes:read("")
	local color = lay(self).canvas
	return color >= 0x1000000 and color or self.options.is_clear and 0 or 0xFFFFFFFF
end

-- What of a piece looks different from before, as numbers.
function Viewing:stamp(key)
	--: is(key, String)
	--: returns(List(Number))
	self.changes:read("")
	self.changes:read("selection")
	local one, from, to = self:get_block_layout(key), self.from, self.to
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

-- Pointing and selecting ----------------------------------------------------------------------------------------------------------

function Viewing:point(key, x, y)
	--: is(key, String); is(x, Number); is(y, Number)
	--: returns(Optional(Point))
	local one = self:get_block_layout(key)
	if not one then return nil end
	local all, best, nearest = {}, nil, huge
	--: is(all, List(Shown)); is(best, Optional(Shown))
	shown_in(one.body, 0, one.space_above, all, false)
	for _, own in ipairs(all) do
		local dy, dx = max(own.y - y, y - own.y - own.h, 0), max(own.x - x, x - own.x - own.w, 0)
		local far = dy * 1000 + dx
		if far < nearest then best, nearest = own, far end
	end
	if not best then return nil end
	return { text = best.number, byte = inline.find_byte_at_point(best.laid, x - best.x, y - best.y) }
end

function Viewing:link_at(key, x, y)
	--: is(key, String); is(x, Number); is(y, Number)
	--: returns(Optional(Lead))
	local one = self:get_block_layout(key)
	for _, lead in ipairs(one and one.leads or {}) do
		for _, rect in ipairs(lead.rects) do if x >= rect.x and x < rect.x + rect.width and y >= rect.y and y < rect.y + rect.height then return lead end end
	end
	return nil
end

function Viewing:select(from, to)
	--: is(from, Optional(Point)); is(to, Optional(Point))
	--: returns()
	self.from, self.to = from, to
	self.changes:record_change("selection")
end

function Viewing:unselect() if self.from then self:select(nil, nil) end end

function Viewing:select_word(point)
	--: is(point, Point)
	--: returns()
	local text = text_of(self, point.text)
	local cps, offsets = utf8.decode_lossy(text)
	local ends, from = segment.find_word_boundaries(cps), 0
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
	--: returns()
	self:select({ text = point.text, byte = 0 }, { text = point.text, byte = #text_of(self, point.text) })
end

function Viewing:select_all()
	local count = #lay(self).boxed.text_blocks
	if count > 0 then self:select({ text = 1, byte = 0 }, { text = count, byte = #text_of(self, count) }) end
end

local ROWS = { td = true, th = true }
--: is(ROWS, Set(String))
-- The cell that a text is in, and its row.
local function cell_of(self, number)
	--: is(self, Viewing); is(number, Number)
	--: returns(Optional(Element), Optional(Element))
	local own = lay(self).boxed.text_blocks[number]
	local at = own and own.box.element
	while at do
		if ROWS[at.name] then return at, at.parent end
		at = at.parent
	end
	return nil, nil
end

function Viewing:selected()
	--: returns(String)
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

-- Searching and going -----------------------------------------------------------------------------------------------------------

-- So many texts at once: some milliseconds, also if a common letter is wanted.
local TEXTS = 64

function Viewing:find(wanted, ignores_case)
	--: is(wanted, String); is(ignores_case, Boolean)
	--: returns()
	local by_text = {}
	--: is(by_text, Map(Number, List(Found)))
	self.wanted, self.ignores_case, self.found, self.found_in, self.looked = wanted, ignores_case, {}, by_text, 0
	wrote(self)
end

function Viewing:find_more()
	local all, blocks, numbers = lay(self).boxed.text_blocks, {}, {}
	--: is(blocks, List(documents.Block)); is(numbers, Map(documents.TextBlock, Number))
	if self.wanted == "" or self.looked >= #all then return true end
	local last, before = min(self.looked + TEXTS, #all), #self.found
	for number = self.looked + 1, last do
		local block = { discriminator = "paragraph", text = text_of(self, number), marks = {} }
		--: is(block, documents.Paragraph)
		blocks[#blocks + 1], numbers[block] = block, number
	end
	for _, one in ipairs(documents.find_text(blocks, self.wanted, self.ignores_case)) do
		local number = numbers[one.block] or 0
		local place, own = { text = number, from = one.from_byte, to = one.to_byte }, self.found_in[number] or {}
		--: is(place, Found)
		self.found[#self.found + 1], own[#own + 1], self.found_in[number] = place, place, own
	end
	self.looked = last
	if #self.found > before or last == #all then wrote(self) end
	return last == #all
end

-- How much is said on each side of what was found (bytes).
local AROUND = 40

-- What is written around it, in whole words.
function Viewing:around_found(at)
	--: is(at, Number)
	--: returns(String)
	local one = self.found[at]
	if not one then return "" end
	local text = text_of(self, one.text)
	local from, to = one.from, one.to
	if from <= AROUND then from = 0 else from = (text:find("%s", from - AROUND + 1) or from + 1) - 1 end
	from = min(from, one.from)
	if #text - to <= AROUND then to = #text else while to > one.to - 1 and to < #text and to < one.to + AROUND and text:find("%s", to + 1) do
		local space = text:find("%s", to + 1) or #text
		if space - 1 > one.to + AROUND then break end
		to = space
	end end
	return (readable(self, one.text, from, to, true):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

-- Whether one is known that begins there or after it.
function Viewing:has_found_from(point)
	--: is(point, Point)
	--: returns(Boolean)
	local last = self.found[#self.found]
	return last ~= nil and (last.text > point.text or last.text == point.text and last.from >= point.byte)
end

-- The first that begins there or after it, which can be one more than there are.
local function first_from(self, point)
	--: is(self, Viewing); is(point, Point)
	--: returns(Number)
	local low, high = 1, #self.found + 1
	while low < high do
		local middle = floor((low + high) / 2)
		local one = self.found[middle]
		if one and (one.text < point.text or one.text == point.text and one.from < point.byte) then low = middle + 1 else high = middle end
	end
	return low
end

-- Where what is selected begins.
function Viewing:begins()
	--: returns(Optional(Point))
	local from, to = self.from, self.to
	if not from or not to then return nil end
	return (ordered(from, to))
end

-- Which one is selected.
local function selected_one(self)
	--: is(self, Viewing)
	--: returns(Optional(Number))
	local from, to = self.from, self.to
	if not from or not to then return nil end
	from, to = ordered(from, to)
	local at = first_from(self, from)
	local one = self.found[at]
	return one and one.text == from.text and one.from == from.byte and to.text == one.text and to.byte == one.to and at or nil
end

function Viewing:found_now()
	--: returns(Number, Optional(Number), Boolean)
	self.changes:read("")
	self.changes:read("selection")
	return #self.found, selected_one(self), self.wanted == "" or self.looked >= #lay(self).boxed.text_blocks
end

local function key_with(self, number)
	--: is(self, Viewing); is(number, Number)
	--: returns(Optional(String))
	local own = lay(self)
	for i, leaf in ipairs(own.flow.leaves) do if number >= leaf.first_text_block_index and number <= leaf.last_text_block_index then return own.keys[i] end end
	return nil
end

function Viewing:key_with(number)
	--: is(number, Number)
	--: returns(Optional(String))
	return key_with(self, number)
end

function Viewing:has_text(key)
	--: is(key, String)
	--: returns(Boolean)
	local own = lay(self)
	local leaf = own.flow.leaves[own.index[key] or 0]
	return leaf ~= nil and leaf.last_text_block_index >= leaf.first_text_block_index
end

-- Where a text is in its piece.
local function shown_text(self, number)
	--: is(self, Viewing); is(number, Number)
	--: returns(Optional(Shown))
	local key = key_with(self, number)
	local one = key and self:get_block_layout(key)
	if not one then return nil end
	local all = {}
	--: is(all, List(Shown))
	shown_in(one.body, 0, one.space_above, all, false)
	for _, own in ipairs(all) do if own.number == number then return own end end
	return nil
end

-- The place one letter "before" or "after" this one, in the line "above" or "below", or at the "first" or "last" of its line; nil: there is
-- none.
function Viewing:beside(point, how)
	--: is(point, Point); is(how, String)
	--: returns(Optional(Point))
	local count = #lay(self).boxed.text_blocks
	local text = text_of(self, point.text)
	if how == "before" or how == "after" then
		local cps, offsets = utf8.decode_lossy(text)
		local ends, at = segment.find_grapheme_cluster_boundaries(cps), 0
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
	for i, line in ipairs(lines) do if line.start_byte <= point.byte then at = i end end
	local line = lines[at]
	if not line then return nil end
	if how == "first" then return { text = point.text, byte = line.start_byte } elseif how == "last" then return { text = point.text, byte = line.end_byte } end
	local rects = inline.get_range_rectangles(own.laid, max(line.start_byte, min(point.byte, line.end_byte - 1)), max(line.start_byte, min(point.byte, line.end_byte - 1)) + 1)
	local rect = rects[1]
	local x = rect and own.x + (point.byte >= line.end_byte and rect.x + rect.width or rect.x) or own.x
	local next_line = lines[at + (how == "below" and 1 or -1)]
	if next_line then return { text = point.text, byte = inline.find_byte_at_point(own.laid, x - own.x, next_line.top + next_line.height / 2) } end
	local other = point.text + (how == "below" and 1 or -1)
	local there = other >= 1 and other <= count and shown_text(self, other) or nil
	if not there then return nil end
	local edge = there.laid.lines[how == "below" and 1 or #there.laid.lines]
	return { text = other, byte = edge and inline.find_byte_at_point(there.laid, x - there.x, edge.top + edge.height / 2) or 0 }
end

function Viewing:next(by, from)
	--: is(by, Number); is(from, Optional(Point))
	--: returns(Optional(String))
	local count, own, own_end = #self.found, self.from, self.to
	if count == 0 then return nil end
	if own and own_end and (by ~= 0 or not from) then from = (ordered(own, own_end)) end
	local at = selected_one(self)
	if at and by ~= 0 then at = at + by
	else
		at = first_from(self, from or { text = 1, byte = 0 })
		if by > 0 then at = at + by - 1 else at = at + by end
	end
	local one = self.found[(at - 1) % count + 1]
	if not one then return nil end
	self:select({ text = one.text, byte = one.from }, { text = one.text, byte = one.to })
	return key_with(self, one.text)
end

function Viewing:go(name)
	--: is(name, String)
	--: returns(Optional(String))
	local wanted = nil
	--: is(wanted, Optional(Element))
	for _, element in ipairs(tree.list_descendant_elements(self.page.root)) do if not wanted and (element.attributes.id == name or element.name == "a" and element.attributes.name == name) then wanted = element end end
	if not wanted then return nil end
	local own = lay(self)
	-- The first text in it, or after it.
	local order, at = {}, 0
	--: is(order, Map(Element, Number))
	for i, element in ipairs(tree.list_descendant_elements(self.page.root)) do order[element] = i end
	local from = order[wanted] or 0
	for i, leaf in ipairs(own.flow.leaves) do
		local last = leaf.element and order[leaf.element] or 0
		for number = leaf.first_text_block_index, leaf.last_text_block_index do
			local text = own.boxed.text_blocks[number]
			for _, piece in ipairs(text and text.content.items or {}) do
				local element = nil
				--: is(element, Optional(Element))
				if piece.discriminator == "text" then element = piece.element elseif piece.discriminator == "box_start" then element = piece.element elseif piece.discriminator == "atomic_inline" then element = piece.element else end
				last = max(last, element and order[element] or 0)
			end
		end
		if last >= from then return own.keys[i] end
		at = i
	end
	return own.keys[at]
end

function Viewing:headings()
	--: returns(List(Heading))
	local out = {} --: is(out, List(Heading))
	for _, element in ipairs(tree.list_descendant_elements(self.page.root)) do
		local level, id = element.name:match("^h([1-6])$"), element.attributes.id
		if level and id then out[#out + 1] = { level = tonumber(level) or 1, name = inline.remove_control_characters(tree.get_text_content(element)), id = id } end
	end
	return out
end

function Viewing:block_at(key)
	--: is(key, String)
	--: returns(Optional(documents.TextBlock))
	local own = lay(self)
	for i = own.index[key] or 1, #own.flow.leaves do
		local leaf = own.flow.leaves[i]
		local first = leaf and own.boxed.text_blocks[leaf.first_text_block_index]
		local at = leaf and (leaf.element or first and leaf.last_text_block_index >= leaf.first_text_block_index and first.box.element) or nil
		while at do
			local block = self.sources[at]
			if block and (block.discriminator == "paragraph" or block.discriminator == "heading" or block.discriminator == "code") then return block else end
			at = at.parent
		end
	end
	return nil
end

function Viewing:press(lead)
	--: is(lead, Lead)
	--: returns(Optional(String))
	local to = lead.to
	if not to then
		local details = lead.element.parent
		if details then
			self.opened[details] = not lead.is_open
			-- So that its style follows, such as the sign before the summary.
			details.attributes.open = not lead.is_open and "" or nil
			self.old, self.laid, self.pieces = lay(self).keys, nil, {}
			-- There are other texts now.
			self:find(self.wanted, self.ignores_case)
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

-- What isn't there ----------------------------------------------------------------------------------------------------------------

function Viewing:outside()
	--: returns(outside.Report)
	self.changes:read("")
	local known = self.report
	if not known then
		known = outside.find(self.page, self.sheets, { environment = setting_of(self), checks_all_widths = true, checks_both_color_schemes = true })
		self.report = known
	end
	return known
end

function Viewing:missing() return outside.summarize(self:outside()) end

function Viewing:unloaded()
	--: returns(List(outside.RequestedResource))
	local out = {}
	--: is(out, List(outside.RequestedResource))
	for _, one in ipairs(self:outside().requested_resources) do
		local held = self.held[one.url]
		local is_here = one.resource_type == "picture" and held ~= nil and held.image ~= nil or one.resource_type == "style" and self.sheets_held[one.url] ~= nil
		if not is_here then out[#out + 1] = one end
	end
	return out
end

local KINDS = { ["\137PNG"] = "png", ["\255\216\255"] = "jpeg", ["GIF8"] = "gif", ["RIFF"] = "webp", ["BM"] = "bmp" }
--: is(KINDS, Map(String, String))
-- An address that has the bytes in it. What isn't one of these kinds isn't given to a browser: SVG could ask for more.
local function as_address(bytes)
	--: is(bytes, String)
	--: returns(Optional(String))
	for start, kind in pairs(KINDS) do if bytes:sub(1, #start) == start then return "data:image/" .. kind .. ";base64," .. hash.base64_from_bytes(bytes) end end
	if bytes:sub(5, 12) == "ftypavif" then return "data:image/avif;base64," .. hash.base64_from_bytes(bytes) end
	return nil
end

function Viewing:html()
	--: returns(tree.Page)
	self.changes:read("")
	-- A tree of its own, as whoever gets it changes it.
	local own, source = { root = tree.create_element("html", {}, -1), quirks_mode = "no" }, self.source
	--: is(own, tree.Page)
	if source then
		if source.discriminator == "page" then own = html.parse_page(source.html) else own = from_document.page(source.document, { colored = self.options.colored, instead = self.options.instead }) end
	end
	local head = nil
	--: is(head, Optional(Element))
	for _, element in ipairs(tree.list_descendant_elements(own.root)) do
		local attributes = element.attributes
		if element.name == "head" then head = head or element
		elseif element.name == "img" then
			image_of(self, element)
			local held = self.held[attributes.src or ""]
			local bytes = held and held.bytes
			local address = bytes and as_address(bytes)
			if address then attributes.src = address end
		elseif element.name == "link" then
			local text = self.sheets_held[attributes.href or ""]
			local parent = element.parent
			if text and parent then
				local style = tree.create_element("style", { media = attributes.media or "all" }, -1)
				-- Nothing in it can end the element early.
				tree.append_child(style, tree.create_text((text:gsub("<", "\\3c "))))
				tree.insert_before(parent, style, element)
				tree.remove_node(element)
			end
		end
	end
	if self.sheet ~= "" and head then
		local style = tree.create_element("style", {}, -1)
		tree.append_child(style, tree.create_text(self.sheet))
		tree.append_child(head, style)
	end
	return own
end

M.Viewing = Viewing

return M
