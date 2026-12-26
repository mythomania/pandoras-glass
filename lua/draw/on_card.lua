-- A painter (draw.painter) that writes down for the graphics card what is
-- drawn: which quads, and what each pixel of them is calculated from
-- (gpu.interface). Outlines and what else isn't calculated there comes to it as
-- masks, from the same functions that the processor draws with.
--
--   on_card(memory) -> cards
--   cards:picture(id, w, h): a new one. id: a number of the caller's below
--     FIRST. All of it has to be drawn first
--   cards:let_go(id): it isn't needed any more
--   cards:start(id, w, x0, y0, x1, y1) -> a painter for this part of the
--     picture, which is w wide. The part is cleared and drawn anew
--   cards:read(id, x, y, w, h, at): asks for these pixels of it. at: as
--     gpu.orders has it
--   cards:finish() -> the order for gpu.orders, as Bytes
--
-- Masks and pictures that were used lately stay on the card.
local covers = require("draw.cover")
local harfbuzz = require("text.harfbuzz")
local interface = require("gpu.interface")
local memories = require("bind.memory")
local orders = require("gpu.orders")
local outlines = require("text.outline")
local painters = require("draw.painter")
local paints = require("draw.paint")
local raster = require("draw.raster")

local floor, ceil, min, max, huge = math.floor, math.ceil, math.min, math.max, math.huge

--: local Affine = harfbuzz.Affine
--: local Bytes = memories.Bytes
--: local Floats = memories.Floats
--: local Pixels = memories.UInt32s
--: local As = painters.As
--: local Painter = painters.Painter
--: Page = { id = Number, w = Number, h = Number, shelves = List(Shelf), bottom = Number }
--: Shelf = { y = Number, h = Number, x = Number }
-- Where something lies on the card. used: in which order last
--: Place = { page = Page, x = Number, y = Number, w = Number, h = Number }
-- A picture with a page of its own.
--: Large = { px = Pixels, used = Number }
-- What an item takes besides its records.
--: Taken = { masks = Number, picture = Number, behind = Number, replaces = Boolean }

local M = {}

-- The numbers that callers may give their pictures are below this.
M.FIRST = 256
local PAGE, SMALL = 1024, 128
-- How many pages of one kind there are at most before all are given up, and how
-- many orders a large picture stays that isn't used.
local PAGES, STAYS = 8, 60
local COVERS, PAINTS, ITEM = interface.covers, interface.paints, interface.ITEM

local MODES = {}
--: is(MODES, Map(String, Number))
for index, name in ipairs(interface.modes) do MODES[name] = index end

-- Numbers of 32 bits that grow in number.
local Words = {}
Words.__index = Words

local function new_words(memory, size)
	--: is(memory, memories.Memory)
	local own = memory.UInt32s(size)
	return setmetatable({ memory = memory, own = own, floats = own:floats(), count = 0 }, Words)
end

-- Room for so many more; returns where it begins.
function Words:room(count)
	--: is(count, Number)
	local at = self.count
	self.count = at + count
	if self.count > self.own:size() then
		local larger = self.memory.UInt32s(max(2 * self.own:size(), self.count))
		larger:copy(0, self.own, 0, at)
		self.own, self.floats = larger, larger:floats()
	end
	return at
end

local Cards = {}
Cards.__index = Cards

local Target = {}
Target.__index = Target

function M.new(memory)
	--: is(memory, memories.Memory)
	local masks, pictures, large, tables = weak_map(), weak_map(), {}, weak_map()
	--: is(masks, Map(Bytes, Place))
	--: is(pictures, Map(Pixels, Place))
	--: is(large, Map(Number, Large))
	--: is(tables, Map(paints.Table, Number))
	local pages = { mask = {}, color = {} }
	--: is(pages, Map(String, List(Page)))
	return setmetatable({ memory = memory, paints = paints.new(memory), masks = masks, pictures = pictures, pages = pages, large = large, tables = tables,
		words = new_words(memory, 65536), items = new_words(memory, 256 * ITEM), before = {}, steps = {}, next_id = M.FIRST, order = 1, cover = nil,
		draws = {}, gone = {}, across = 0 }, Cards)
end

function Cards:new_id()
	local id = self.next_id
	self.next_id = id + 1
	return id
end

-- Masks and pictures ------------------------------------------------------------------------------------------------

function Cards:new_page(kind, w, h)
	--: is(kind, String)
	--: is(w, Number); is(h, Number)
	local page = { id = self:new_id(), w = w, h = h, shelves = {}, bottom = 0 }
	--: is(page, Page)
	orders.code.picture(self.before, page.id, kind, w, h)
	return page
end

-- A place for w x h pixels in a page, or nil if there's none in it.
local function place_in(page, w, h)
	--: is(page, Page)
	--: is(w, Number); is(h, Number)
	for _, shelf in ipairs(page.shelves) do
		if h <= shelf.h and shelf.h <= 1.5 * h + 4 and shelf.x + w <= page.w then
			shelf.x = shelf.x + w
			return shelf.x - w, shelf.y
		end
	end
	if w > page.w or page.bottom + h > page.h then return nil, 0 end
	page.shelves[#page.shelves + 1] = { y = page.bottom, h = h, x = w }
	page.bottom = page.bottom + h
	return 0, page.bottom - h
end
--: is_function(place_in, { Page, Number, Number }, { Optional(Number), Number })

function Cards:find_place(kind, w, h)
	--: is(kind, String)
	--: is(w, Number); is(h, Number)
	local pages = self.pages[kind] or {}
	if w <= PAGE and h <= PAGE then
		for _, page in ipairs(pages) do
			local x, y = place_in(page, w, h)
			if x then return { page = page, x = x, y = y, w = w, h = h } end
		end
	end
	local alone = w > PAGE or h > PAGE
	local page = self:new_page(kind, alone and w or PAGE, alone and h or PAGE)
	if not alone then
		-- Nothing may be read from it before all of it was written.
		if kind == "mask" then
			orders.code.upload(self.before, page.id, self.words:room(PAGE * PAGE / 4), 0, 0, PAGE, PAGE)
		else
			orders.code.draw(self.before, page.id, 0, 0, PAGE, PAGE, true, 0, 0, 0, {})
		end
	end
	pages[#pages + 1] = page
	local x, y = place_in(page, w, h)
	return { page = page, x = x or 0, y = y, w = w, h = h }
end
--: is_function(Cards.find_place, { Cards, String, Number, Number }, { Place })

-- Where w x h bytes of coverage lie on the card. is_kept: they're the same as long as this memory is there
function Cards:put_mask(alpha, w, h, is_kept)
	--: is(alpha, Bytes)
	--: is(w, Number); is(h, Number); is(is_kept, Boolean)
	local known = is_kept and self.masks[alpha]
	if known then return known end
	local place = self:find_place("mask", w, h)
	local at = self.words:room(ceil(w * h / 4))
	self.words.own:bytes():copy(4 * at, alpha, 0, w * h)
	orders.code.upload(self.before, place.page.id, at, place.x, place.y, w, h)
	if is_kept then self.masks[alpha] = place end
	return place
end
--: is_function(Cards.put_mask, { Cards, Bytes, Number, Number, Boolean }, { Place })

function Cards:put_picture(px, w, h)
	--: is(px, Pixels)
	--: is(w, Number); is(h, Number)
	local known = self.pictures[px]
	if known then
		local own = self.large[known.page.id]
		if own then own.used = self.order end
		return known
	end
	local place = nil
	--: is(place, Optional(Place))
	if w <= SMALL and h <= SMALL then
		place = self:find_place("color", w, h)
	else
		local page = self:new_page("color", w, h)
		local own = { px = px, used = self.order }
		--: is(own, Large)
		self.large[page.id] = own
		place = { page = page, x = 0, y = 0, w = w, h = h }
	end
	local there = place
	local at = self.words:room(w * h)
	self.words.own:copy(at, px, 0, w * h)
	orders.code.upload(self.before, there.page.id, at, there.x, there.y, w, h)
	self.pictures[px] = there
	return there
end
--: is_function(Cards.put_picture, { Cards, Pixels, Number, Number }, { Place })

-- Orders --------------------------------------------------------------------------------------------------------------

-- into_x, into_y: which device pixel is the first of the picture
local function new_target(cards, id, left, top, w, h, into_x, into_y, across, cover)
	--: is(cards, Cards)
	--: is(id, Number); is(left, Number); is(top, Number); is(w, Number); is(h, Number); is(into_x, Number); is(into_y, Number); is(across, Number)
	--: is(cover, covers.Cover)
	local draws = {}
	--: is(draws, List(Number))
	return setmetatable({ cards = cards, id = id, left = left, top = top, into_x = into_x, into_y = into_y, wide = w, high = h, x0 = left, y0 = top, x1 = left + w, y1 = top + h, w = across,
		cover = cover, draws = draws, is_new = true, taken = nil, at = 0, count = 0 }, Target)
end

function Cards:picture(id, w, h)
	--: is(id, Number); is(w, Number); is(h, Number)
	orders.code.picture(self.before, id, "color", w, h)
end

function Cards:let_go(id)
	--: is(id, Number)
	orders.code.gone(self.before, id)
end

function Cards:start(id, w, x0, y0, x1, y1)
	--: is(id, Number); is(w, Number); is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number)
	local cover = self.cover
	if not cover or w > self.across then
		cover = covers.new(self.memory, w)
		self.cover, self.across = cover, w
	end
	local target = new_target(self, id, x0, y0, x1 - x0, y1 - y0, 0, 0, w, cover)
	self.draws[#self.draws + 1] = target
	return target
end

function Cards:read(id, x, y, w, h, at)
	--: is(id, Number); is(x, Number); is(y, Number); is(w, Number); is(h, Number); is(at, Number)
	for _, target in ipairs(self.draws) do target:close() end
	self.draws = {}
	orders.code.read(self.steps, id, x, y, w, h, at)
end

function Cards:finish()
	for _, target in ipairs(self.draws) do target:close() end
	local words, items, steps = self.words, self.items, {}
	--: is(steps, List(Number))
	local at = words:room(items.count)
	words.own:copy(at, items.own, 0, items.count)
	-- What a step of drawing calls the first item is only known now.
	for _, value in ipairs(self.before) do steps[#steps + 1] = value end
	for _, value in ipairs(self.steps) do steps[#steps + 1] = value == huge and at or value end
	for _, id in ipairs(self.gone) do orders.code.gone(steps, id) end
	local order = orders.pack(self.memory, words.own, words.count, steps)
	local memory = self.memory
	self.words, self.items, self.before, self.steps, self.draws, self.gone = new_words(memory, 65536), new_words(memory, 256 * ITEM), {}, {}, {}, {}
	self.tables = weak_map()
	self.order = self.order + 1
	for kind, pages in pairs(self.pages) do
		if #pages > PAGES then
			for _, page in ipairs(pages) do
				orders.code.gone(self.before, page.id)
				for key, place in pairs(self.masks) do
					if place.page == page then self.masks[key] = nil end
				end
				for key, place in pairs(self.pictures) do
					if place.page == page then self.pictures[key] = nil end
				end
			end
			self.pages[kind] = {}
		end
	end
	for id, one in pairs(self.large) do
		if self.order - one.used > STAYS then
			orders.code.gone(self.before, id)
			self.pictures[one.px], self.large[id] = nil, nil
		end
	end
	return order
end
--: is_function(Cards.finish, { Cards }, { Bytes })

-- Records -------------------------------------------------------------------------------------------------------------

function Target:clip(x0, y0, x1, y1)
	self.x0, self.y0 = max(self.left, x0), max(self.top, y0)
	self.x1, self.y1 = min(self.left + self.wide, x1), min(self.top + self.high, y1)
end

-- Writes down what was drawn so far as one step.
function Target:close()
	if self.count > 0 then self:end_draw() end
	if #self.draws == 0 and not self.is_new then return end
	orders.code.draw(self.cards.steps, self.id, self.left - self.into_x, self.top - self.into_y, self.wide, self.high, self.is_new, huge, self.into_x, self.into_y,
		self.draws)
	self.draws, self.is_new, self.taken = {}, false, nil
end

-- Items that take the same things and lie next to each other are drawn at once.
function Target:end_draw()
	local taken, draws = self.taken, self.draws
	if taken then
		local n = #draws
		draws[n + 1], draws[n + 2], draws[n + 3], draws[n + 4], draws[n + 5], draws[n + 6] = self.at, self.count, taken.masks, taken.picture,
			taken.behind, taken.replaces and 1 or 0
	end
	self.count, self.taken = 0, nil
end

-- Adds an item, as far as it lies within the clip. masks, picture, behind: which pictures it needs, or 0
--: Kind = { kind = Number, at = Number }
local NOTHING = { kind = COVERS.none, at = 0 }
--: is(NOTHING, Kind)
function Target:item(x0, y0, x1, y1, cover, hole, nested, paint, color, solid, masks, picture, behind)
	--: is(cover, Kind); is(hole, Kind); is(nested, Boolean); is(paint, Kind)
	--: is(solid, Number); is(masks, Number); is(picture, Number); is(behind, Number)
	x0, y0, x1, y1 = max(x0, self.x0), max(y0, self.y0), min(x1, self.x1), min(y1, self.y1)
	if x0 >= x1 or y0 >= y1 then return end
	local items, replaces = self.cards.items, behind ~= 0
	local at = items:room(ITEM)
	local index, taken = at / ITEM, self.taken
	-- What needs no picture goes with any.
	if taken and self.at + self.count == index and taken.replaces == replaces and (masks == 0 or taken.masks == 0 or masks == taken.masks)
		and (picture == 0 or taken.picture == 0 or picture == taken.picture) and behind == taken.behind then
		if masks ~= 0 then taken.masks = masks end
		if picture ~= 0 then taken.picture = picture end
		self.count = self.count + 1
	else
		self:end_draw()
		self.taken, self.at, self.count = { masks = masks, picture = picture, behind = behind, replaces = replaces }, index, 1
	end
	local own, floats = items.own, items.floats
	floats:set(at, x0) floats:set(at + 1, y0) floats:set(at + 2, x1) floats:set(at + 3, y1)
	own:set(at + 4, cover.kind) own:set(at + 5, cover.at) own:set(at + 6, hole.kind) own:set(at + 7, hole.at) own:set(at + 8, nested and 1 or 0)
	own:set(at + 9, paint.kind) own:set(at + 10, paint.at) own:set(at + 11, color % 2 ^ 32)
	floats:set(at + 12, solid)
end

function Cards:write_floats(list)
	--: is(list, List(Number))
	local at = self.words:room(#list)
	local floats = self.words.floats
	for index, value in ipairs(list) do floats:set(at + index - 1, value) end
	return at
end

-- Records of whole numbers and others: `whole` says which are whole.
function Cards:write(list, whole)
	--: is(list, List(Number))
	--: is(whole, Map(Number, Boolean))
	local at = self.words:room(#list)
	local own, floats = self.words.own, self.words.floats
	for index, value in ipairs(list) do
		if whole[index] then own:set(at + index - 1, value % 2 ^ 32) else floats:set(at + index - 1, value) end
	end
	return at
end

-- A mask that lies at x, y.
function Cards:mask_at(place, x, y)
	--: is(place, Place)
	--: is(x, Number); is(y, Number)
	local at = self.words:room(6)
	local own = self.words.own
	own:set(at, x % 2 ^ 32) own:set(at + 1, y % 2 ^ 32) own:set(at + 2, place.x) own:set(at + 3, place.y) own:set(at + 4, place.w) own:set(at + 5, place.h)
	return { kind = COVERS.mask, at = at }
end
--: is_function(Cards.mask_at, { Cards, Place, Number, Number }, { Kind })

-- What a source covers of the clip, as a mask, and its page; nil if that's nothing.
function Target:rows(source, x0, y0, x1, y1)
	--: is(source, covers.Source)
	x0, y0, x1, y1 = max(x0, self.x0), max(y0, self.y0), min(x1, self.x1), min(y1, self.y1)
	if x0 >= x1 or y0 >= y1 then return nil, 0 end
	local cards, w, h = self.cards, x1 - x0, y1 - y0
	local alpha, out = cards.memory.Bytes(w * h), cards.memory.Doubles(self.w)
	for y = y0, y1 - 1 do
		local a, b, m0, m1, v = source:row(y, out, x0, x1)
		local row = (y - y0) * w - x0
		for x = a, b - 1 do alpha:set(row + x, floor((x >= m0 and x < m1 and v or out:get(x)) * 255 + 0.5)) end
	end
	local place = cards:put_mask(alpha, w, h, false)
	return cards:mask_at(place, x0, y0), place.page.id
end
--: is_function(Target.rows, { Target, covers.Source, Number, Number, Number, Number }, { Optional(Kind), Number })

-- A source without a hole: how the card gets it, and the page of its mask or 0; nil if nothing of it is seen.
function Target:covered(source)
	--: is(source, covers.Source)
	local is, cards = source.is, self.cards
	if is.kind == "box" then
		local b, r = is.at, is.r
		return { kind = COVERS.box, at = cards:write_floats({ b.x0, b.y0, b.x1, b.y1, r.tlx, r.tly, r.trx, r.try, r.brx, r.bry, r.blx, r.bly }) }, 0
	elseif is.kind == "soft" and #is.slices <= interface.MOST_SLICES then
		local list = { #is.slices, is.s }
		--: is(list, List(Number))
		for _, slice in ipairs(is.slices) do
			local n = #list
			list[n + 1], list[n + 2], list[n + 3], list[n + 4] = slice.top, slice.bottom, slice.x0, slice.x1
		end
		return { kind = COVERS.soft, at = cards:write(list, { true }) }, 0
	elseif is.kind == "hole" then
		return self:rows(source, self.x0, self.y0, self.x1, self.y1)
	end
	return self:rows(source, is.at.x0, is.at.y0, is.at.x1, is.at.y1)
end
--: is_function(Target.covered, { Target, covers.Source }, { Optional(Kind), Number })

-- The whole pixels that something of a source is in.
local function extent(source)
	--: is(source, covers.Source)
	local is = source.is
	if is.kind == "hole" then return extent(is.source) end
	return floor(is.at.x0), floor(is.at.y0), ceil(is.at.x1), ceil(is.at.y1)
end
--: is_function(extent, { covers.Source }, { Number, Number, Number, Number })

-- Paints what a source covers.
function Target:through(source, paint, color, solid, picture, behind)
	--: is(source, covers.Source)
	--: is(paint, Kind)
	--: is(color, Number); is(solid, Number); is(picture, Number); is(behind, Number)
	local x0, y0, x1, y1 = extent(source)
	if max(x0, self.x0) >= min(x1, self.x1) or max(y0, self.y0) >= min(y1, self.y1) then return end
	local is = source.is
	local cover, page, hole, nested = nil, 0, NOTHING, false
	--: is(cover, Optional(Kind))
	if is.kind == "hole" then
		local own, first = self:covered(is.source)
		local out, second = self:covered(is.hole)
		if own and out and (first == 0 or second == 0 or first == second) then
			cover, page, hole, nested = own, max(first, second), out, is.nested
		elseif own and not out then
			cover, page = own, first
		else
			-- Both are masks, on different pages.
			cover, page = self:rows(source, x0, y0, x1, y1)
		end
	else
		cover, page = self:covered(source)
	end
	if cover then self:item(x0, y0, x1, y1, cover, hole, nested, paint, color, solid, page, picture, behind) end
end

local PLAIN = { kind = PAINTS.color, at = 0 }
--: is(PLAIN, Kind)

function Target:color(source, color)
	--: is(source, covers.Source)
	--: is(color, Number)
	self:through(source, PLAIN, color, 1, 0, 0)
end

function Target:fill(x, y, w, h, color)
	self:item(floor(x + 0.5), floor(y + 0.5), floor(x + w + 0.5), floor(y + h + 0.5), NOTHING, NOTHING, false, PLAIN, color, 1, 0, 0, 0)
end

local FRAME = { [7] = true, [8] = true }
--: is(FRAME, Map(Number, Boolean))

function Target:round_rect(x, y, w, h, r, fill, bw, border)
	--: is(fill, Optional(Number))
	--: is(border, Optional(Number))
	local at = self.cards:write({ x, y, w, h, max(0, min(r, w / 2, h / 2)), border and bw or 0, fill or 0, border or 0 }, FRAME)
	self:item(floor(x), floor(y), ceil(x + w), ceil(y + h), NOTHING, NOTHING, false, { kind = PAINTS.frame, at = at }, 0, 1, 0, 0, 0)
end

function Target:stroke(points, t, color)
	--: is(points, List(Number))
	local x0, y0, x1, y1, reach = huge, huge, -huge, -huge, t / 2 + 0.5
	for index, value in ipairs(points) do
		if index % 2 == 1 then x0, x1 = min(x0, value), max(x1, value) else y0, y1 = min(y0, value), max(y1, value) end
	end
	if x0 > x1 or y0 > y1 then return end
	x0, y0, x1, y1 = max(self.x0, floor(x0 - reach)), max(self.y0, floor(y0 - reach)), min(self.x1, ceil(x1 + reach)), min(self.y1, ceil(y1 + reach))
	if x0 >= x1 or y0 >= y1 then return end
	local count, cards = floor(#points / 2), self.cards
	if count <= interface.MOST_POINTS then
		local list = { count, t }
		--: is(list, List(Number))
		for index = 1, 2 * count do list[index + 2] = points[index] or 0 end
		local cover = { kind = COVERS.stroke, at = cards:write(list, { true }) }
		--: is(cover, Kind)
		self:item(x0, y0, x1, y1, cover, NOTHING, false, PLAIN, color, 1, 0, 0, 0)
		return
	end
	-- Drawn in white over nothing, its alpha is what it covers.
	local w, h, moved = x1 - x0, y1 - y0, {}
	--: is(moved, List(Number))
	for index, value in ipairs(points) do moved[index] = value - (index % 2 == 1 and x0 or y0) end
	local s, alpha = raster.new(cards.memory, w, h), cards.memory.Bytes(w * h)
	raster.stroke(s, moved, t, 0xffffffff)
	for index = 0, w * h - 1 do alpha:set(index, s.px:get(index) % 256) end
	local place = cards:put_mask(alpha, w, h, false)
	self:item(x0, y0, x1, y1, cards:mask_at(place, x0, y0), NOTHING, false, PLAIN, color, 1, place.page.id, 0, 0)
end

function Target:mask(image, x, y, color)
	--: is(image, outlines.Image)
	--: is(x, Number); is(y, Number); is(color, Number)
	local alpha, w, h = image.alpha, image.w, image.h
	if not alpha or w == 0 or h == 0 then return end
	local place = self.cards:put_mask(alpha, w, h, true)
	self:item(x, y, x + w, y + h, self.cards:mask_at(place, x, y), NOTHING, false, PLAIN, color, 1, place.page.id, 0, 0)
end

local PICTURE = { [7] = true, [8] = true, [9] = true, [10] = true, [11] = true, [27] = true }
--: is(PICTURE, Map(Number, Boolean))

-- Paints.laid as records.
function Cards:laid(laid)
	--: is(laid, paints.Laid)
	local by, image = laid.by, laid.image
	local place = self:put_picture(image.px, image.w, image.h)
	local list = { by.a, by.b, by.c, by.d, by.e, by.f, laid.again and 1 or 0, place.x, place.y, image.w }
	--: is(list, List(Number))
	for _, pieces in ipairs({ laid.across, laid.down }) do
		list[#list + 1] = #pieces
		for index = 1, interface.PIECES do
			local p, n = pieces[index], #list
			if p then
				list[n + 1], list[n + 2], list[n + 3], list[n + 4], list[n + 5] = p.p0, p.p1, p.u0, p.u1, p.times
			else
				list[n + 1], list[n + 2], list[n + 3], list[n + 4], list[n + 5] = 0, 1, 0, 1, 1
			end
		end
	end
	return { kind = PAINTS.picture, at = self:write(list, PICTURE) }, place.page.id
end
--: is_function(Cards.laid, { Cards, paints.Laid }, { Kind, Number })

function Target:image(px, w, h, x, y)
	--: is(px, Pixels)
	--: is(w, Number); is(h, Number); is(x, Number); is(y, Number)
	if w <= 0 or h <= 0 or max(x, self.x0) >= min(x + w, self.x1) or max(y, self.y0) >= min(y + h, self.y1) then return end
	local laid = { kind = "picture", by = { a = 1, b = 0, c = 0, d = 1, e = -x, f = -y }, image = { px = px, w = w, h = h },
		across = { { p0 = 0, p1 = w, u0 = 0, u1 = w, times = 1 } }, down = { { p0 = 0, p1 = h, u0 = 0, u1 = h, times = 1 } }, again = false }
	--: is(laid, paints.Laid)
	local paint, page = self.cards:laid(laid)
	self:item(x, y, x + w, y + h, NOTHING, NOTHING, false, paint, 0, 1, 0, page, 0)
end

-- Where a gradient's colors lie.
function Cards:colors(t)
	--: is(t, paints.Table)
	local known = self.tables[t]
	if known then return known end
	local at = self.words:room(t.size)
	self.words.own:copy(at, t.colors, 0, t.size)
	self.tables[t] = at
	return at
end
--: is_function(Cards.colors, { Cards, paints.Table }, { Number })

local LINEAR, CIRCLES = { true, true, [10] = true }, { true, true, [13] = true }
--: is(LINEAR, Map(Number, Boolean)); is(CIRCLES, Map(Number, Boolean))

function Target:paint(source, paint, by)
	--: is(source, covers.Source)
	--: is(paint, paints.Paint)
	--: is(by, Affine)
	local cards = self.cards
	local plan = cards.paints:plan(paint, by)
	if not plan then return end
	if plan.kind == "picture" then
		local own, page = cards:laid(plan)
		self:through(source, own, 0, 1, page, 0)
		return
	end
	local t = plan.t
	local list = { cards:colors(t), t.size, t.count, t.lo, t.first, t.last }
	--: is(list, List(Number))
	local kind = PAINTS.linear
	if plan.kind == "linear" then
		list[7], list[8], list[9], list[10] = plan.from, plan.dx, plan.dy, plan.repeats and 1 or 0
	else
		local b = plan.by
		list[7], list[8], list[9], list[10], list[11], list[12] = b.a, b.b, b.c, b.d, b.e, b.f
		if plan.kind == "radial" then
			kind, list[13] = PAINTS.radial, plan.repeats and 1 or 0
		else
			kind, list[13] = PAINTS.conic, plan.angle
		end
	end
	self:through(source, { kind = kind, at = cards:write(list, plan.kind == "linear" and LINEAR or plan.kind == "radial" and CIRCLES or { true, true }) }, 0, 1, 0, 0)
end

-- Groups ----------------------------------------------------------------------------------------------------------------

local WHOLE = { true, true, true, true, true }
--: is(WHOLE, Map(Number, Boolean))

function Target:whole(as, contents)
	--: is(as, As)
	--: is(contents, Function({ Painter }, {}))
	local source, cards = as.source, self.cards
	local x0, y0, x1, y1 = self.x0, self.y0, self.x1, self.y1
	if source then
		local a, b, c, d = extent(source)
		x0, y0, x1, y1 = max(x0, a), max(y0, b), min(x1, c), min(y1, d)
		if x0 >= x1 or y0 >= y1 then return end
	end
	local e, f, g, h = self.x0, self.y0, self.x1, self.y1
	self:clip(x0, y0, x1, y1)
	local w, high = x1 - x0, y1 - y0
	local id = cards:new_id()
	local layer = new_target(cards, id, x0, y0, w, high, x0, y0, self.w, self.cover)
	contents(layer)
	if #layer.draws > 0 or layer.count > 0 or not layer.is_new then
		orders.code.picture(cards.before, id, "color", w, high)
		cards.gone[#cards.gone + 1] = id
		layer:close()
		local list, behind, kind = { x0, y0 }, 0, PAINTS.layer
		--: is(list, List(Number))
		if as.blend ~= "normal" then
			self:close()
			behind = cards:new_id()
			orders.code.picture(cards.before, behind, "color", w, high)
			cards.gone[#cards.gone + 1] = behind
			orders.code.copy(cards.steps, self.id, behind, x0 - self.into_x, y0 - self.into_y, w, high, 0, 0)
			list[3], list[4], list[5], kind = x0, y0, MODES[as.blend] or 0, PAINTS.blended
		end
		local paint = { kind = kind, at = cards:write(list, WHOLE) }
		--: is(paint, Kind)
		if source then
			self:through(source, paint, 0, as.solid, id, behind)
		else
			self:item(x0, y0, x1, y1, NOTHING, NOTHING, false, paint, 0, as.solid, 0, id, behind)
		end
	end
	self:clip(e, f, g, h)
end

--: extends(Target, Painter)

return M
