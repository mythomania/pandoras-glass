-- Shows a PDF file (pdf.pdf) as an element (ui.elements): its pages one below the other. Only what is seen is drawn, always for the pixels that it has on the screen, so it's sharp at any zoom.
--
--   view.new({ document, kept, name, screen, follow, copy, said }) -> a View. kept: ui.persistent_state's, for where it's scrolled to and for time. name(): what it's called. screen(): its size in logical pixels, and
--     its density. follow(address): a link was pressed. copy(offered): to the clipboard. said(why): a page can't be shown
--   View, which ui.window_renderer takes as it is:
--     create_element(key), scroll_bar_state, searchable_content. ask(): it wants the keyboard. changes: "" when the page or the zoom changes
--     zoom(by): multiplies the scale; nil: as wide as the window again. scale(), set_scale(scale): logical pixels per point; nil: as wide as the window
--     page() -> the one that is read. go(page, y): scrolls there. y: how far down on it, from 0 to 1. follow_target(target): goes there
--     select_all(). close()
-- One thing at a time is asked of the document while something is seen that isn't there yet: the tiles first, then the links, and then the letters, which are needed for selecting.
local arrange = require("ui.layout_functions")
local bars = require("ui.bar")
local changes = require("object_store.change_tracking")
local controls = require("ui.control")
local documents = require("documents.document")
local elements = require("ui.elements")
local kept_of = require("ui.persistent_state")
local letters = require("pdf.pdf_text")
local lists = require("draw.display_list")
local pdfs = require("pdf.pdf")
local pixel_images = require("draw.pixel_image")
local places = require("ui.scroll_position")
local searching = require("ui.search")
local selections = require("window.data_exchange")
local timers = require("ui.timer")

local M = {}

local ceil, floor, huge, max, min = math.ceil, math.floor, math.huge, math.max, math.min

-- Logical pixels: between the pages, and beside them.
local GAP, MARGIN = 12, 12
-- The largest tile, in device pixels each way. PDFium goes through all of a page for each, so they are rather large.
local TILE = 1024
local LEAST_SCALE, MOST_SCALE = 0.05, 64
-- Bytes: what the tiles may take besides those that are seen.
local MOST_TILES = 2 ^ 26
-- How many pages keep their letters besides those that are seen.
local MOST_LETTERED = 64
-- How often it scrolls on while something is dragged beyond its edge (ms), and how much of that way at once.
local STEP_MS, STEP_PART = 30, 0.2
-- So much is said on each side of what was found (bytes).
local AROUND = 40
-- Logical pixels per arrow key to the side.
local ACROSS = 60
local SELECTED, FOUND, EDGE = 0x663584E4, 0x66F5C211, 0x30000000

--: Screen = { w = Number, h = Number, density = Number }
--: Options = { document = pdfs.Document, ui_state = kept_of.UiState, name = Function({}, { String }), screen = Function({}, { Screen }), follow = Function({ String }, {}), copy = Function({ selections.DataSource }, {}), show_message = Function({ String }, {}) }
--: is_data_type(Options)
-- The tiles of a page at one size, by their number, row by row from 0.
--: Layer = { w = Number, h = Number, tiles = Map(Number, pixel_images.PixelImage), used = Number }
--: Wanted = { layer = Layer, first = Number, last = Number, top = Number, bottom = Number }
--: Spot = { x = Number, y = Number, w = Number, h = Number }
--: Lettered = { letters = pdfs.Letters, used = Number, text = Optional(String), of = List(Number) }
-- letter: how many letters are before it.
--: Point = { page = Number, letter = Number }
--: Range = { from = Number, to = Number }
--: Match = { page = Number, nth = Number, said = String }
--: Drawn = { layers = List(Layer), wanted = Optional(Wanted), links = Optional(List(pdfs.Link)), is_bad = Boolean, stamp = Number }

local View = {}
View.__index = View

local function key_of(page)
	--: is(page, Number)
	--: returns(String)
	return ("%d"):format(page)
end
local function page_of(key)
	--: is(key, String)
	--: returns(Number)
	return tonumber(key) or 1
end

local searched

function M.new(options)
	--: is(options, Options)
	--: returns(View)
	local spots, drawn, lettered, waiting, draws, arranges, texts, found = {}, {}, {}, {}, {}, {}, {}, {}
	--: is(spots, Map(Number, Spot)); is(drawn, Map(Number, Drawn)); is(lettered, Map(Number, Lettered)); is(waiting, Map(Number, List(Function({}, {})))); is(draws, Map(String, elements.DrawFunction)); is(arranges, Map(String, elements.LayoutManager)); is(texts, List(String)); is(found, List(Match))
	local self = setmetatable({ options = options, document = options.document, scroll_bar_state = bars.new(), has_fixed_size = false, changes = changes.create_change_log(), spots = spots, drawn = drawn, lettered = lettered, waiting = waiting, draws = draws,
		arranges = arranges, texts = texts, found = found, wanted = "", looked = 0, looking = false, seeks = nil, origin = nil, own_scale = nil, w = 0, h = 0, wide = 0, clock = 0, is_busy = false, is_due = false, is_closed = false,
		from = nil, to = nil, start = nil, timer = nil, asks = false, own = nil, is = nil, searchable_content = nil, marks = 0, sizes = 0 }, View)
	--: is(self.own_scale, Optional(Number)); is(self.from, Optional(Point)); is(self.to, Optional(Point)); is(self.start, Optional(Point)); is(self.timer, Optional(timers.Timer)); is(self.own, Optional(elements.Element)); is(self.is, Optional(controls.ControlProperties)); is(self.searchable_content, Optional(searching.SearchableContent)); is(self.origin, Optional(Point)); is(self.seeks, Optional(Point)); is(self.has_fixed_size, Optional(Boolean))
	local place = options.ui_state:get_scroll_position("pdf")
	if not place.item_key and place.item_index == 1 and place.item_offset_px == 0 then place:set_scroll_anchor({ item_key = nil, item_index = 1, item_offset_px = MARGIN, horizontal_offset_px = nil }) end
	self.searchable_content = searched(self)
	self.document.set_change_callback(function()
		self.sizes = self.sizes + 1
		-- The targets are other ones after the reader had to be started anew.
		for _, one in pairs(self.drawn) do one.links = nil end
		self.changes:record_change("sizes")
		self:refill()
	end)
	return self
end

local function place_of(self)
	--: is(self, View)
	--: returns(places.ScrollPosition)
	return self.options.ui_state:get_scroll_position("pdf")
end

function View:refill() place_of(self).changes:record_change("") end

local function page_drawn(self, page)
	--: is(self, View); is(page, Number)
	--: returns(Drawn)
	local own = self.drawn[page]
	if not own then
		own = { layers = {}, wanted = nil, links = nil, is_bad = false, stamp = 0 } --: is(own, Drawn)
		self.drawn[page] = own
	end
	return own
end

local function wrote_page(self, page)
	--: is(self, View); is(page, Number)
	--: returns()
	local own = page_drawn(self, page)
	own.stamp = own.stamp + 1
	self.changes:record_change("page " .. key_of(page))
end
local function wrote_marks(self)
	--: is(self, View)
	--: returns()
	self.marks = self.marks + 1
	self.changes:record_change("marks")
end

-- Sizes ---------------------------------------------------------------------------------------------------------------------------

-- Without a scale of its own, each page is as wide as the window, so that one wide drawing doesn't make the others small.
local function scale_of(self, page)
	--: is(self, View); is(page, Number)
	--: returns(Number)
	local scale = self.own_scale
	if scale then return scale end
	local w = self.document.size(page)
	return max(LEAST_SCALE, min(MOST_SCALE, max(1, self.w - 2 * MARGIN) / w))
end
-- That of the page that is read.
function View:scale() return scale_of(self, self:page()) end

local function size_of(self, page)
	--: is(self, View); is(page, Number)
	--: returns(Number, Number)
	local w, h = self.document.size(page)
	local scale = scale_of(self, page)
	return max(1, floor(w * scale + 0.5)), max(1, floor(h * scale + 0.5))
end

function View:page()
	local place = place_of(self)
	place.changes:record_read("")
	self.changes:record_read("sizes")
	-- The one that a line a third below the top goes through.
	for page, spot in pairs(self.spots) do if spot.y <= self.h / 3 and spot.y + spot.h + GAP > self.h / 3 then return page end end
	return max(1, min(self.document.count, place.item_key and page_of(place.item_key) or place.item_index))
end

local function move(self, page, offset, x)
	--: is(self, View); is(page, Number); is(offset, Number); is(x, Optional(Number))
	--: returns()
	local place = place_of(self)
	place:set_scroll_anchor({ item_key = key_of(page), item_index = page, item_offset_px = offset, horizontal_offset_px = x or place.horizontal_offset_px })
	place.changes:record_change("")
	self.changes:record_change("")
end

local function zoom_at(self, by, x, y)
	--: is(self, View); is(by, Number); is(x, Number); is(y, Number)
	--: returns()
	local best, spot = nil, nil --: is(best, Optional(Number)); is(spot, Optional(Spot))
	for page, one in pairs(self.spots) do if not spot or max(one.y - y, y - one.y - one.h, 0) < max(spot.y - y, y - spot.y - spot.h, 0) then best, spot = page, one end end
	local before = scale_of(self, best or self:page())
	local scale = max(LEAST_SCALE, min(MOST_SCALE, before * by))
	if scale == before then return end
	self.own_scale = scale
	if not best or not spot then return self:refill() end
	-- The point of the page that is at x, y stays there.
	local w, h = size_of(self, best)
	local left, top = x - (x - spot.x) / spot.w * w, y - (y - spot.y) / spot.h * h
	local widest = w + 2 * MARGIN
	for page in pairs(self.spots) do widest = max(widest, (size_of(self, page)) + 2 * MARGIN) end
	local wide = max(self.w, widest)
	move(self, best, top, max(self.w - wide, min(0, left - floor((wide - w) / 2))))
end

function View:zoom(by)
	--: is(by, Optional(Number))
	--: returns()
	if by then return zoom_at(self, by, self.w / 2, self.h / 2) end
	self:set_scale(nil)
end
function View:set_scale(scale)
	--: is(scale, Optional(Number))
	--: returns()
	local page = self:page()
	local spot, before = self.spots[page], self:scale()
	self.own_scale = scale and max(LEAST_SCALE, min(MOST_SCALE, scale))
	-- Not shown yet: the place is still the one of last time, at this scale.
	if self.w == 0 then return end
	move(self, page, spot and spot.y * self:scale() / before or MARGIN, 0)
end

-- Goes to a place that lies on it, below the edge by `lead`.
local function show(self, page, y, lead)
	--: is(self, View); is(page, Number); is(y, Number); is(lead, Number)
	--: returns()
	page = max(1, min(self.document.count, page))
	local _, h = size_of(self, page)
	move(self, page, lead - y * h, nil)
end
function View:go(page, y)
	--: is(page, Number); is(y, Number)
	--: returns()
	show(self, page, y, MARGIN)
end
function View:follow_target(target)
	--: is(target, pdfs.Target)
	--: returns()
	self.document.target(target, function(page, y) if page then self:go(page, y or 0) end end)
end

-- What is asked of the document ----------------------------------------------------------------------------------------------------

local pump

-- Not while the page is drawn, and once for all that is seen.
local function pump_later(self)
	--: is(self, View)
	--: returns()
	if self.is_due or self.is_busy or self.is_closed then return end
	self.is_due = true
	self.options.ui_state:get_timer_queue():schedule_after(0, function()
		self.is_due = false
		pump(self)
	end)
end

local function used(self)
	--: is(self, View)
	--: returns(Number)
	self.clock = self.clock + 1
	return self.clock
end

-- Lets go of what wasn't seen for the longest time.
local function forget(self)
	--: is(self, View)
	--: returns()
	local screen = self.options.screen()
	local most, bytes, all = max(MOST_TILES, 4 * 4 * screen.w * screen.h * screen.density ^ 2), 0, {} --: is(all, List({ page = Number, layer = Layer, bytes = Number }))
	for page, own in pairs(self.drawn) do
		for _, layer in ipairs(own.layers) do
			local size = 0
			for _, image in pairs(layer.tiles) do size = size + image.width * image.height * 4 end
			bytes = bytes + size
			all[#all + 1] = { page = page, layer = layer, bytes = size }
		end
	end
	if bytes > most then
		table.sort(all, function(a, b) return a.layer.used < b.layer.used end)
		for _, one in ipairs(all) do
			local own = self.drawn[one.page]
			if bytes <= most then break end
			if own and not self.spots[one.page] then
				bytes = bytes - one.bytes
				for i, layer in ipairs(own.layers) do if layer == one.layer then table.remove(own.layers, i) break end end
			end
		end
	end
	local pages, from, to = {}, self.from, self.to --: is(pages, List(Number))
	for page in pairs(self.lettered) do if not self.spots[page] and not (from and to and (page == from.page or page == to.page)) then pages[#pages + 1] = page end end
	if #pages > MOST_LETTERED then
		table.sort(pages, function(a, b)
			local one, other = self.lettered[a], self.lettered[b]
			return (one and one.used or 0) < (other and other.used or 0)
		end)
		for i = 1, #pages - MOST_LETTERED do self.lettered[pages[i] or 0] = nil end
	end
end

-- Calls done() once the letters of this page are there, or can't be.
local function with_letters(self, page, done)
	--: is(self, View); is(page, Number); is(done, Function({}, {}))
	--: returns()
	local own, asked = self.lettered[page], self.waiting[page]
	if own then
		own.used = used(self)
		return done()
	end
	if asked then
		asked[#asked + 1] = done
		return
	end
	local all = { done } --: is(all, List(Function({}, {})))
	self.waiting[page] = all
	self.document.text(page, function(got)
		if self.is_closed then return end
		self.waiting[page] = nil
		local known = { letters = got or self.document.no_letters, used = used(self), text = nil, of = {} } --: is(known, Lettered)
		self.lettered[page] = known
		for _, one in ipairs(all) do one() end
	end)
end

local function tile_box(layer, number)
	--: is(layer, Layer); is(number, Number)
	--: returns(Number, Number, Number, Number)
	local across = ceil(layer.w / TILE)
	local x, y = number % across * TILE, floor(number / across) * TILE
	return x, y, min(TILE, layer.w - x), min(TILE, layer.h - y)
end

-- The next tile that is missing, from the top.
local function missing(wanted)
	--: is(wanted, Wanted)
	--: returns(Optional(Number))
	local layer = wanted.layer
	local across = ceil(layer.w / TILE)
	for row = wanted.top, wanted.bottom do for column = wanted.first, wanted.last do if not layer.tiles[row * across + column] then return row * across + column end end end
	return nil
end

function pump(self)
	--: is(self, View)
	--: returns()
	if self.is_busy or self.is_closed then return end
	local pages = {} --: is(pages, List(Number))
	for page, spot in pairs(self.spots) do if spot.y < self.h and spot.y + spot.h > 0 then pages[#pages + 1] = page end end
	table.sort(pages)
	local function finished()
		--: returns()
		self.is_busy = false
		if not self.is_closed then pump_later(self) end
	end
	for _, page in ipairs(pages) do
		local own = page_drawn(self, page)
		local wanted = own.wanted
		local number = wanted and not own.is_bad and missing(wanted)
		if wanted and number then
			local layer = wanted.layer
			local x, y, w, h = tile_box(layer, number)
			self.is_busy = true
			self.document.tile(page, layer.w, layer.h, x, y, w, h, function(image, why)
				if self.is_closed then return end
				if image then layer.tiles[number] = image else
					own.is_bad = true
					self.options.show_message("Can't show page " .. key_of(page) .. ": " .. (why or "") .. ".")
				end
				forget(self)
				wrote_page(self, page)
				finished()
			end)
			return
		end
	end
	for _, page in ipairs(pages) do
		local own = page_drawn(self, page)
		if not own.links and not own.is_bad then
			self.is_busy = true
			self.document.links(page, function(links)
				if self.is_closed then return end
				own.links = links or {}
				if links and #links > 0 then wrote_page(self, page) end
				finished()
			end)
			return
		end
		if not self.lettered[page] and not own.is_bad then
			self.is_busy = true
			with_letters(self, page, function()
				if self.wanted ~= "" then wrote_page(self, page) end
				finished()
			end)
			return
		end
	end
end

-- Selecting -----------------------------------------------------------------------------------------------------------------------

local function is_before(a, b)
	--: is(a, Point); is(b, Point)
	--: returns(Boolean)
	return a.page < b.page or a.page == b.page and a.letter < b.letter
end

local function selection(self)
	--: is(self, View)
	--: returns(Optional(Point), Optional(Point))
	local from, to = self.from, self.to
	if not from or not to or from.page == to.page and from.letter == to.letter then return nil, nil end
	if is_before(to, from) then return to, from end
	return from, to
end

local function select(self, from, to)
	--: is(self, View); is(from, Optional(Point)); is(to, Optional(Point))
	--: returns()
	self.from, self.to = from, to
	wrote_marks(self)
end

function View:select_all()
	-- Past all letters that a page can have.
	select(self, { page = 1, letter = 0 }, { page = self.document.count, letter = huge })
end

-- The letters of this page that are selected.
local function selected_on(self, page, count)
	--: is(self, View); is(page, Number); is(count, Number)
	--: returns(Number, Number)
	local from, to = selection(self)
	if not from or not to or page < from.page or page > to.page then return 0, 0 end
	return page == from.page and min(count, from.letter) or 0, page == to.page and min(count, to.letter) or count
end

-- What is selected, if all of it is there already.
local function selected(self)
	--: is(self, View)
	--: returns(Optional(String))
	local from, to = selection(self)
	local out = {} --: is(out, List(String))
	if not from or not to then return nil end
	for page = from.page, to.page do
		local own = self.lettered[page]
		if not own then return nil end
		local first, last = selected_on(self, page, #own.letters.codes)
		out[#out + 1] = letters.text(own.letters, first, last)
	end
	return table.concat(out, "\n")
end

-- For the clipboard, which gets it once it's there: the pages in between may never have been seen.
function View:offered()
	--: returns(Optional(selections.DataSource))
	local from, to = selection(self)
	if not from or not to then return nil end
	local ready = selected(self)
	if ready then return selections.create_text_source(ready) end
	local first, last = from, to
	return { media_types = selections.create_text_source("").media_types, media_types_to_store = nil, on_offer_ended = nil, provide_data = function(_, give)
		local out = {} --: is(out, List(String))
		local function next_page(page)
			--: is(page, Number)
			--: returns()
			if page > last.page then return give(table.concat(out, "\n")) end
			-- Not one within the other for thousands of pages.
			local function go_on(at)
				--: is(at, Number)
				--: returns()
				self.options.ui_state:get_timer_queue():schedule_after(0, function() next_page(at) end)
			end
			if (page > first.page or first.letter == 0) and (page < last.page or last.letter == huge) then
				-- Whole pages, whose text is there without where each letter is, which is many times faster.
				return self.document.words(page, function(more)
					local count = min(more and #more or 0, last.page - page + (last.letter == huge and 1 or 0))
					for i = 1, count do out[#out + 1] = letters.clipboard_text_from_page_text(more and more[i] or "") end
					-- A page that can't be read has nothing.
					go_on(page + max(1, count))
				end)
			end
			with_letters(self, page, function()
				local own = self.lettered[page]
				local count = own and #own.letters.codes or 0
				if own then out[#out + 1] = letters.text(own.letters, page == first.page and min(count, first.letter) or 0, page == last.page and min(count, last.letter) or count) end
				forget(self)
				go_on(page + 1)
			end)
		end
		next_page(first.page)
	end }
end

-- The letter at a place of the view.
local function point_at(self, x, y)
	--: is(self, View); is(x, Number); is(y, Number)
	--: returns(Optional(Point), Boolean)
	local best, spot, nearest = nil, nil, huge --: is(best, Optional(Number)); is(spot, Optional(Spot))
	for page, one in pairs(self.spots) do
		local far = max(one.y - y, y - one.y - one.h, 0)
		if far < nearest then best, spot, nearest = page, one, far end
	end
	local own = best and self.lettered[best]
	if not best or not spot or not own then return nil, false end
	local at, is_on = letters.caret_index_at_position(own.letters, (x - spot.x) / spot.w, (y - spot.y) / spot.h, spot.w / spot.h)
	return { page = best, letter = at }, is_on
end

local function drag(self, page, d)
	--: is(self, View); is(page, Number); is(d, controls.DragEvent)
	--: returns()
	local timer = self.timer
	if timer then
		self.options.ui_state:get_timer_queue():cancel_timer(timer)
		self.timer = nil
	end
	if d.device == "touch" then return end
	local spot = self.spots[page]
	local x, y = (spot and spot.x or 0) + d.x, (spot and spot.y or 0) + d.y
	if d.is_start then self.start = point_at(self, x, y) end
	local start = self.start
	if not start then return end
	local function extend()
		local to = point_at(self, x, y)
		if to then select(self, start, to) end
	end
	extend()
	if d.is_end then
		self.start = nil
		return
	end
	-- Beyond the edge it scrolls on, faster the farther away.
	local function go_on()
		local beyond = y < 0 and y or y > self.h and y - self.h or 0
		if beyond == 0 then return end
		local place = place_of(self)
		local at = place:get_scroll_anchor()
		at.item_offset_px = at.item_offset_px - beyond * STEP_PART
		place:set_scroll_anchor(at)
		place.changes:record_change("")
		extend()
		self.timer = self.options.ui_state:get_timer_queue():schedule_after(STEP_MS, go_on)
	end
	if y < 0 or y > self.h then self.timer = self.options.ui_state:get_timer_queue():schedule_after(STEP_MS, go_on) end
end

local function follow(self, link)
	--: is(self, View); is(link, pdfs.Link)
	--: returns()
	if link.address then return self.options.follow(link.address) end
	if link.target then self:follow_target(link.target) end
end

local function press(self, page, p)
	--: is(self, View); is(page, Number); is(p, controls.PressEvent)
	--: returns()
	local spot, own = self.spots[page], self.lettered[page]
	if not spot or not own then return end
	local at, is_on = point_at(self, spot.x + p.x, spot.y + p.y)
	if not at then return end
	local from = self.from
	if p.is_shift_pressed and from then return select(self, from, at) end
	if p.press_count == 1 or not is_on then return select(self, at, at) end
	local first, last = letters.word(own.letters, at.letter)
	if p.press_count > 2 then first, last = letters.line(own.letters, at.letter) end
	select(self, { page = page, letter = first }, { page = page, letter = last })
end

-- What Ctrl+F does with it (ui.search) --------------------------------------------------------------------------------------------

-- What was found on a page, by its letters.
local function found_on(self, page)
	--: is(self, View); is(page, Number)
	--: returns(List(Range))
	local own, out = self.lettered[page], {} --: is(out, List(Range))
	if not own or self.wanted == "" then return out end
	if not own.text then own.text, own.of = letters.searchable(own.letters) end
	local block = { discriminator = "paragraph", text = own.text or "", marks = {} } --: is(block, documents.ParagraphBlock)
	for i, one in ipairs(documents.list_matching_passages({ block }, self.wanted, true)) do
		local range = { from = (own.of[one.start_byte + 1] or 1) - 1, to = own.of[one.end_byte] or 0 } --: is(range, Range)
		out[i] = range
	end
	return out
end

local function show_match(self, match)
	--: is(self, View); is(match, Match)
	--: returns()
	with_letters(self, match.page, function()
		local all, own = found_on(self, match.page), self.lettered[match.page]
		-- The text of all pages is another one than that of the letters, so one can have more than the other.
		local one = all[match.nth] or all[#all]
		if not own or not one then return show(self, match.page, 0, MARGIN) end
		select(self, { page = match.page, letter = one.from }, { page = match.page, letter = one.to })
		local rect, spot = letters.list_covered_rectangles(own.letters, one.from, one.to)[1], self.spots[match.page]
		local top, bottom = rect and rect.top or 0, rect and rect.bottom or 0
		if spot and spot.y + top * spot.h >= 0 and spot.y + bottom * spot.h <= self.h then return end
		show(self, match.page, top, self.h / 3)
	end)
end

-- The selected one, by where it is among all.
local function current(self)
	--: is(self, View)
	--: returns(Optional(Number))
	local from, to = selection(self)
	if not from or not to or from.page ~= to.page then return nil end
	local nth = nil --: is(nth, Optional(Number))
	for i, one in ipairs(found_on(self, from.page)) do if one.from == from.letter and one.to == to.letter then nth = i end end
	if not nth then return nil end
	for i, match in ipairs(self.found) do if match.page == from.page and match.nth == nth then return i end end
	return nil
end

-- The first one after a point: on its own page by the letters, if they are known.
local function first_from(self, point)
	--: is(self, View); is(point, Point)
	--: returns(Optional(Number))
	local nth = 1
	for i, one in ipairs(found_on(self, point.page)) do if one.from < point.letter then nth = i + 1 end end
	for i, match in ipairs(self.found) do if match.page > point.page or match.page == point.page and match.nth >= nth then return i end end
	return nil
end

local function here(self)
	--: is(self, View)
	--: returns(Point)
	local from = selection(self)
	return from or { page = self:page(), letter = 0 }
end

local look

local function look_later(self)
	--: is(self, View)
	--: returns()
	if self.looking or self.is_closed then return end
	self.looking = true
	self.options.ui_state:get_timer_queue():schedule_after(0, function()
		self.looking = false
		look(self)
	end)
end

-- Looks through some more pages, whose text is read as soon as somebody searches, and stays.
function look(self)
	--: is(self, View)
	--: returns()
	local count = self.document.count
	if self.is_closed or self.wanted == "" or self.looked >= count then return end
	local page = self.looked + 1
	local text = self.texts[page]
	if not text then
		self.looking = true
		return self.document.words(page, function(more)
			self.looking = false
			if self.is_closed then return end
			-- A page that can't be read has nothing.
			local all = more and #more > 0 and more or { "" }
			for i, one in ipairs(all) do self.texts[page + i - 1] = letters.plain(one) end
			look_later(self)
		end)
	end
	local last, bytes, before = page, 0, #self.found
	while last <= count and bytes < 2 ^ 17 do
		local own = self.texts[last]
		if not own then break end
		local block = { discriminator = "paragraph", text = own, marks = {} } --: is(block, documents.ParagraphBlock)
		for i, one in ipairs(documents.list_matching_passages({ block }, self.wanted, true)) do
			local from, to = max(1, one.start_byte - AROUND), min(#own, one.end_byte + AROUND)
			-- Whole words, and so no half letters.
			local around = own:sub(from, to)
			if from > 1 then around = around:gsub("^%S*%s", "") end
			if to < #own then around = around:gsub("%s%S*$", "") end
			local match = { page = last, nth = i, said = around } --: is(match, Match)
			self.found[#self.found + 1] = match
		end
		last, bytes = last + 1, bytes + #own
	end
	self.looked = last - 1
	if #self.found > before or self.looked >= count then self.changes:record_change("found") end
	local seeks = self.seeks
	local index = seeks and first_from(self, seeks)
	if seeks and not index and self.looked >= count and #self.found > 0 then index = 1 end
	local match = index and self.found[index]
	if match then
		self.seeks = nil
		show_match(self, match)
	end
	look_later(self)
end

function searched(self)
	--: is(self, View)
	--: returns(searching.SearchableContent)
	return { set_search_text = function(text)
		--: is(text, String)
		-- While somebody types, each letter counts from where they were at the first.
		local origin = text ~= "" and (self.origin or here(self)) or nil
		self.origin, self.seeks = origin, origin
		self.wanted, self.found, self.looked = letters.plain(text), {}, 0
		self.changes:record_change("found")
		wrote_marks(self)
		look_later(self)
	end, move_by_matches = function(by)
		--: is(by, Number)
		self.origin = nil
		local count, at = #self.found, current(self)
		if count == 0 then return end
		if not at then
			local index = first_from(self, here(self)) or 1
			at = by > 0 and index - 1 or index
		end
		local match = self.found[(at + by - 1) % count + 1]
		if match then show_match(self, match) end
	end, get_state = function()
		self.changes:record_read("found")
		self.changes:record_read("marks")
		local at = current(self)
		local match = at and self.found[at]
		return { match_count = #self.found, current_match_index = at, is_complete = self.wanted == "" or self.looked >= self.document.count, current_match_text = match and match.said or "" }
	end }
end

-- Its elements --------------------------------------------------------------------------------------------------------------------

-- The layer for this size, which is the last one then.
local function layer_of(self, own, w, h)
	--: is(self, View); is(own, Drawn); is(w, Number); is(h, Number)
	--: returns(Layer)
	for i, layer in ipairs(own.layers) do
		if layer.w == w and layer.h == h then
			table.remove(own.layers, i)
			own.layers[#own.layers + 1] = layer
			return layer
		end
	end
	local new = { w = w, h = h, tiles = {}, used = 0 } --: is(new, Layer)
	own.layers[#own.layers + 1] = new
	-- Only the last few sizes are of use, to have something to show.
	if #own.layers > 3 then table.remove(own.layers, 1) end
	return new
end

local function draw_tiles(list, layer, w, h, seen)
	--: is(list, lists.DisplayList); is(layer, Layer); is(w, Number); is(h, Number); is(seen, controls.Box)
	--: returns()
	for number, image in pairs(layer.tiles) do
		local x, y, tile_w, tile_h = tile_box(layer, number)
		local at_x, at_y, wide, high = x * w / layer.w, y * h / layer.h, tile_w * w / layer.w, tile_h * h / layer.h
		if at_x < seen.x + seen.width and at_x + wide > seen.x and at_y < seen.y + seen.height and at_y + high > seen.y then list:image(image, at_x, at_y, wide, high, true) end
	end
end

local function draw_page(self, page, list, w, h, status)
	--: is(self, View); is(page, Number); is(list, lists.DisplayList); is(w, Number); is(h, Number); is(status, elements.DrawingStatus)
	--: returns()
	local all = { x = 0, y = 0, width = w, height = h } --: is(all, controls.Box)
	local own, scale, seen = page_drawn(self, page), status.pixels_per_unit or 1, status.visible_box or all
	list:fill(0, 0, w, h, 0xFFFFFFFF)
	local layer = layer_of(self, own, max(1, floor(w * scale + 0.5)), max(1, floor(h * scale + 0.5)))
	layer.used = used(self)
	local function tile(at, most)
		--: is(at, Number); is(most, Number)
		--: returns(Number)
		return max(0, min(ceil(most / TILE) - 1, floor(at * scale / TILE)))
	end
	local wanted = { layer = layer, first = tile(seen.x, layer.w), last = tile(seen.x + seen.width, layer.w), top = tile(seen.y, layer.h), bottom = tile(seen.y + seen.height, layer.h) } --: is(wanted, Wanted)
	own.wanted = wanted
	if missing(wanted) then
		for _, one in ipairs(own.layers) do if one ~= layer then draw_tiles(list, one, w, h, seen) end end
		pump_later(self)
	elseif not own.links or not self.lettered[page] then pump_later(self) end
	draw_tiles(list, layer, w, h, seen)
	local known = self.lettered[page]
	if known then
		local function mark(from, to, color)
			--: is(from, Number); is(to, Number); is(color, Number)
			--: returns()
			for _, one in ipairs(to > from and letters.list_covered_rectangles(known.letters, from, to) or {}) do list:fill(one.left * w, one.top * h, (one.right - one.left) * w, (one.bottom - one.top) * h, color) end
		end
		for _, one in ipairs(found_on(self, page)) do mark(one.from, one.to, FOUND) end
		local from, to = selected_on(self, page, #known.letters.codes)
		mark(from, to, SELECTED)
	end
	list:shape({ x = 0, y = 0, width = w, height = h, corner_radius = 0, border = 1 }, EDGE)
end

local function ring(list, w, h, args, status) if status.is_focused and status.is_focused_by_keyboard then list:shape({ x = -2, y = -2, width = w + 4, height = h + 4, corner_radius = 3, border = 2 }, args[1] or 0xFF3584E4) end end
--: is(ring, elements.DrawFunction)

local function item(self, key)
	--: is(self, View); is(key, String)
	--: returns(elements.Element)
	local page = page_of(key)
	local own = page_drawn(self, page)
	self.changes:record_read("page " .. key)
	self.changes:record_read("marks")
	self.changes:record_read("sizes")
	local draw = self.draws[key]
	if not draw then
		draw = function(list, w, h, _, status) draw_page(self, page, list, w, h, status) end
		--: is(draw, elements.DrawFunction)
		self.draws[key] = draw
	end
	local children = { { discriminator = "drawing", width = 0, height = 0, draw = draw, draw_arguments = { own.stamp, self.marks }, needs_visible_box = true } } --: is(children, List(elements.Element))
	local links = own.links or {}
	for i, link in ipairs(links) do
		children[#children + 1] = { discriminator = "drawing", key = "link " .. i, width = 0, height = 0, draw = ring, draw_arguments = {}, control = { role = "link", name = link.address or "Go to another page", is_focusable = true, cursor_shape = "pointer", press = function(p)
			--: is(p, controls.PressEvent)
			if p.press_count == 1 then follow(self, link) end
		end, on_key = function(e)
			--: is(e, controls.Key)
			if e.key_name ~= "enter" or e.is_ctrl_pressed or e.is_alt_pressed or e.is_super_pressed then return false end
			if not e.is_repeat then follow(self, link) end
			return true
		end } }
	end
	-- Another one for other links, or once its size is known: then it's arranged anew.
	local wide, high = self.document.size(page)
	local name = key .. " " .. wide .. " " .. high .. " " .. (own.links and "l" or "")
	local arranged = self.arranges[name]
	if not arranged then
		arranged = { measure_intrinsic_widths = function() return 0, wide end, place_children = function(items, room)
			--: is(items, elements.LayoutChildren); is(room, elements.AvailableSpace)
			local w = room.width
			local h = max(1, floor(w * high / wide + 0.5))
			for at = 1, items.count do
				local child, link = items.get_child(at), links[at - 1]
				if link then
					child:measure((link.right - link.left) * w, (link.bottom - link.top) * h)
					child:set_position(link.left * w, link.top * h)
				else
					child:measure(w, h)
					child:set_position(0, 0)
				end
			end
			return w, h
		end }
		--: is(arranged, elements.LayoutManager)
		self.arranges[name] = arranged
	end
	return { discriminator = "group", layout_manager = arranged, children = children, control = { role = "group", name = "Page " .. key, cursor_shape = "text", press = function(p) press(self, page, p) end, on_drag = function(d) drag(self, page, d) end } }
end

-- A page in the middle of its row, with the space below it.
local Row = {}
Row.__index = Row
function Row:measure_intrinsic_widths() return self.child:measure_intrinsic_widths() end
function Row:get_min_and_empty_width() return self.child:get_min_and_empty_width() end
function Row:get_content_height() return nil end
function Row:measure(w, _)
	--: is(w, Number); is(_, Optional(Number))
	--: returns(Number, Number)
	self.child:measure(self.spot.w, nil)
	return w, self.spot.h + GAP
end
function Row:set_position(_, y)
	--: is(_, Number); is(y, Number)
	--: returns()
	self.spot.y = y
	self.child:set_position(self.spot.x, y)
end
--: extends(Row, elements.LayoutChild)
local function row(child, spot)
	--: is(child, elements.LayoutChild); is(spot, Spot)
	--: returns(elements.LayoutChild)
	return setmetatable({ child = child, spot = spot }, Row)
end

local COLUMN = arrange.create_scrolling_grid_layout(nil, 0, MARGIN, MARGIN - GAP)

local function fill(self, items, room, index, offset)
	--: is(self, View); is(items, elements.LayoutChildren); is(room, elements.AvailableSpace); is(index, Number); is(offset, Number)
	--: returns(Number, Number)
	self.w, self.h = room.width, room.height or 0
	local spots = {} --: is(spots, Map(Number, Spot))
	-- As wide as the pages near by: how wide the others are makes no difference here.
	local wide = room.width
	for page = max(1, index - 2), min(items.count, index + 8) do wide = max(wide, (size_of(self, page)) + 2 * MARGIN) end
	local x = max(room.width - wide, min(0, room.horizontal_scroll_position or 0))
	room.horizontal_scroll_position, self.wide = x, wide
	local own = { count = items.count, get_child = function(page)
		--: is(page, Number)
		local known = spots[page]
		if not known then
			local w, h = size_of(self, page)
			known = { x = floor((wide - w) / 2) + x, y = huge, w = w, h = h } --: is(known, Spot)
			spots[page] = known
		end
		return row(items.get_child(page), known)
	end } --: is(own, elements.LayoutChildren)
	local first, at = COLUMN.place_visible_items(own, room, index, offset)
	for page, spot in pairs(spots) do if spot.y == huge then spots[page] = nil end end
	self.spots = spots
	return first, at
end

function View:ask()
	self.asks = true
	local is = self.is
	if is then is.is_focus_requested = true end
end

function View:create_element(key)
	--: is(key, String)
	--: returns(elements.Element)
	local known = self.own
	if known then return known end
	local count = self.document.count
	local source = { count_items = function() return count end, find_key_at = key_of, find_index_of = function(name) return page_of(name), true end, get_name = function(name) return "Page " .. name end }
	--: is(source, controls.ItemSource)
	local is = { role = "document", name = self.options.name(), is_focusable = true, is_focus_requested = self.asks }
	--: is(is, controls.ControlProperties)
	is.on_focus_change = function()
		self.asks = false
		is.is_focus_requested = false
	end
	is.zoom_at = function(dy, x, y) zoom_at(self, 1.01 ^ -max(-20, min(20, dy)), x, y) end
	is.get_copied_text = function()
		local ready = selected(self)
		if ready then return ready ~= "" and ready or nil end
		local offered = self:offered()
		if offered then self.options.copy(offered) end
		return nil
	end
	is.on_key = function(e)
		--: is(e, controls.Key)
		--: returns(Boolean)
		if e.is_alt_pressed or e.is_super_pressed then return false end
		if e.is_ctrl_pressed and e.key_name == "a" and not e.is_shift_pressed then
			self:select_all()
			return true
		end
		if e.key_name == "escape" and selection(self) then
			select(self, nil, nil)
			return true
		end
		if (e.key_name == "left" or e.key_name == "right") and not e.is_shift_pressed and self.wide > self.w then
			local place = place_of(self)
			local at = place:get_scroll_anchor()
			at.horizontal_offset_px = max(self.w - self.wide, min(0, (at.horizontal_offset_px or 0) + (e.key_name == "left" and ACROSS or -ACROSS)))
			place:set_scroll_anchor(at)
			place.changes:record_change("")
			return true
		end
		if e.key_name == "home" and not e.is_shift_pressed then
			move(self, 1, MARGIN, nil)
			return true
		elseif e.key_name == "end" and not e.is_shift_pressed then
			move(self, count, -huge, nil)
			return true
		end
		return false
	end
	self.is = is
	local own = { discriminator = "view", key = key, scroll_position = self.options.ui_state:get_scroll_position("pdf"), scroll_bar_state = self.scroll_bar_state, item_source = source, scrolling_layout = { leading_space_px = MARGIN, trailing_space_px = MARGIN, place_visible_items = function(items, room, index, offset) return fill(self, items, room, index, offset) end, find_item_delta_for_key = function() return nil end },
		create_item_element = function(name) return item(self, name) end, control = is }
	--: is(own, elements.ViewElement)
	self.own = own
	return own
end

function View:close()
	self.is_closed = true
	self.document.close()
end

M.View = View

return M
