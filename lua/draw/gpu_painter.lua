-- A painter (draw.painter) that records a drawing for the graphics card: a list
-- of quads, and the parameters from which their pixels are calculated
-- (gpu.interface). Outlines and other shapes that the card can't calculate are
-- turned into masks, by the same functions that the processor uses.
--
--   on_card(memory) -> cards
--   cards:picture(id, w, h): creates a picture. id: a number below FIRST, chosen by
--     the caller. All of the picture has to be drawn before other uses
--   cards:let_go(id): releases a picture
--   cards:start(id, w, x0, y0, x1, y1, later) -> a painter for this part of the
--     picture, whose width is w. The part is cleared and redrawn. later: receives
--       slow work (draw.resampled_image's Later). A blurrier version is shown until all
--       of it is finished and drawn; nil: everything is done immediately
--   cards:prepare() -> whether the next finish() has something to do: it converts the picture of a film that is likely drawn next (draw.gradients_and_images), so that
--     drawing it later only copies it. Call it after the order that draws the present one
--   cards:read(id, x, y, w, h, at): requests these pixels. at: as in
--     gpu.command_protocol
--   cards:copy(id, into, x, y, w, h): copies these pixels to the same position in
--     another picture
--   cards:finish() -> the order for gpu.command_protocol, as Bytes. They're only valid until the next finish(), which uses their memory again
--
-- Recently used masks and pictures stay on the card. So does the content of
-- movable groups, as records in their own coordinates (a Scene): while a group is
-- moved, turned or zoomed, a frame only contains its new position.
local affines = require("draw.affine")
local bends = require("draw.distortion")
local filters = require("draw.filter")
local changes = require("object_store.change_tracking")
local covers = require("draw.shape_coverage")
local harfbuzz = require("text.harfbuzz")
local interface = require("gpu.interface")
local memories = require("bind.memory")
local orders = require("gpu.command_protocol")
local outlines = require("text.glyph_rasterizer")
local painters = require("draw.painter")
local paints = require("draw.gradients_and_images")
local pixel_images = require("draw.pixel_image")
local planes = require("draw.planes")
local movables = require("draw.movable_group")
local raster = require("draw.raster")
local rewritten = require("draw.changed_pixels")
local scaled = require("draw.resampled_image")
local scalings = require("draw.resampling")
local shapes = require("draw.shape")

local floor, ceil, min, max, huge = math.floor, math.ceil, math.min, math.max, math.huge

--: local Affine = harfbuzz.Affine
--: local Bytes = memories.Bytes
--: local Floats = memories.Floats
--: local Pixels = memories.UInt32s
--: local PixelImage = pixel_images.PixelImage
--: local As = painters.CompositingOptions
--: local Painter = painters.Painter
--: AtlasPage = { id = Number, width = Number, height = Number, shelves = List(AtlasShelf), bottom = Number }
--: AtlasShelf = { y = Number, height = Number, next_x = Number }
-- The position of a mask or picture on the card.
--: AtlasPlacement = { page = AtlasPage, x = Number, y = Number, width = Number, height = Number }
-- A picture with its own page. used: the number of the last order that used it
--: StandaloneImage = { pixels = Pixels, last_used_order = Number }
-- The converted picture of a film. image: its px only identifies the picture on the card. count: from draw.changed_pixels, for the samples that were converted
-- The samples of a film's picture in this order. at: the word that needs their position in bytes; from: which word of the order's pixels they begin at
--: VideoFrameUpload = { offset_word_index = Number, first_pixel_index = Number }
--: ConvertedVideoFrame = { image = PixelImage, change_count = Number }
-- The parameters for drawing a group. id: of its records; items: where in them its items begin; draws: as in orders.code.draw
--: ScenePiece = { id = Number, first_item_offset = Number, draw_words = List(Number) }
-- The recorded part of a movable group, drawn at `place`. x0 to y1: the part, in the group's coordinates. what: identifies the group's contents.
-- layers: the pictures of groups in it. nested: movables in it, with their counts when it was recorded.
-- looked: the Changes of pictures in steps in it, with their versions. stands_in: it has temporary approximations. is_moving: whether it was last drawn while moving. epoch: Cards.epoch when it was recorded
--: RecordedScene = { pieces = List(ScenePiece), content_identity = painters.ContentIdentity, placement = painters.ContentPlacement, x0 = Number, y0 = Number, x1 = Number, y1 = Number, layer_image_ids = List(Number), change_counts_by_movable = Map(movables.MovableTransform, Number), versions_by_change_tracker = Map(changes.Changes, Number), has_approximations = Boolean, is_moving = Boolean, epoch = Number, last_used_order = Number }
-- A group that has stopped moving, and is being recorded for its final position in bands of rows, from top to bottom. The scene from the movement is shown until all bands are finished.
-- made: the finished bands, ROWS rows each
--: PendingScene = { content_identity = painters.ContentIdentity, placement = painters.ContentPlacement, x0 = Number, y0 = Number, x1 = Number, y1 = Number, top = Number, band_count = Number, finished_bands = Map(Number, RecordedScene), last_used_order = Number }
-- What an item needs in addition to its records.
--: DrawResources = { mask_image_id = Number, color_image_id = Number, backdrop_image_id = Number, replaces_destination = Boolean, uses_plain_shader = Boolean }

local M = {}

-- Callers' numbers for pictures must be below this.
M.FIRST_INTERNAL_IMAGE_ID = 4096
local ATLAS_PAGE_SIZE, MAX_ATLAS_IMAGE_SIZE = 1024, 128
-- PAGES: the maximum number of pages per kind; beyond that, all are released. STAYS: for how
-- many orders an unused large picture is kept.
local MAX_PAGES_PER_KIND, MAX_UNUSED_ORDERS = 8, 60
-- The number of rows per mask when coverage is converted to masks.
local MASK_BAND_ROWS = 16
local COVERAGE_KINDS, PAINT_KINDS, WORDS_PER_ITEM, PLAIN_COVERAGE_KINDS, PLAIN_PAINT_KINDS = interface.covers, interface.paints, interface.ITEM, interface.plain_covers, interface.plain_paints
-- Numbers per draw in orders.code.draw.
local WORDS_PER_DRAW = 7
-- ZOOM: a moving scene is reused until its scale differs from the recorded one by more than this factor. MARGIN: how much more than the visible part is recorded on each side, as a fraction of its size.
local MAX_SCALE_RATIO, RECORDED_MARGIN_FRACTION = 2, 0.5
-- The number of rows (device pixels) of a group at rest that are recorded at a time. For a page of turned text, that takes a few ms.
local SCENE_BAND_ROWS = 32

local BLEND_MODE_NUMBERS = {}
--: is(BLEND_MODE_NUMBERS, Map(String, Number))
for index, name in ipairs(interface.modes) do BLEND_MODE_NUMBERS[name] = index end

-- A growing array of 32-bit numbers.
local WordBuffer = {}
WordBuffer.__index = WordBuffer

-- The first sizes of an order's words and items, and the largest that is kept for a later order.
local INITIAL_WORD_COUNT, INITIAL_ITEM_WORD_COUNT, MAX_REUSED_WORD_COUNT = 65536, 256 * WORDS_PER_ITEM, 2 ^ 18

local function create_word_buffer(memory, size)
	--: is(memory, memories.Memory)
	--: returns(WordBuffer)
	local own = memory.UInt32s(size)
	return setmetatable({ memory = memory, own = own, floats = own:floats(), bytes = own:bytes(), count = 0 }, WordBuffer)
end

-- Reserves space for `count` more; returns its position.
function WordBuffer:reserve(count)
	--: is(count, Number)
	--: returns(Number)
	local at = self.count
	self.count = at + count
	if self.count > self.own:size() then
		local larger = self.memory.UInt32s(max(2 * self.own:size(), self.count))
		larger:copy(0, self.own, 0, at)
		self.own, self.floats, self.bytes = larger, larger:floats(), larger:bytes()
	end
	return at
end

-- Begins anew in the same memory, which is all zeros again.
function WordBuffer:reset()
	if self.own:size() > MAX_REUSED_WORD_COUNT then
		local own = self.memory.UInt32s(INITIAL_WORD_COUNT)
		self.own, self.floats, self.bytes = own, own:floats(), own:bytes()
	else
		self.own:fill(0, self.count, 0)
	end
	self.count = 0
end

local GpuPainter = {}
GpuPainter.__index = GpuPainter

local RenderTarget = {}
RenderTarget.__index = RenderTarget

function M.new(memory)
	--: is(memory, memories.Memory)
	--: returns(GpuPainter)
	local masks, pictures, large, tables, taps = weak_map(), weak_map(), {}, weak_map(), weak_map()
	--: is(taps, Map(scalings.Taps, Number))
	--: is(masks, Map(Bytes, AtlasPlacement))
	--: is(pictures, Map(Pixels, AtlasPlacement))
	--: is(large, Map(Number, StandaloneImage))
	--: is(tables, Map(paints.GradientColorTable, Number))
	local pages = { mask = {}, color = {} }
	--: is(pages, Map(String, List(AtlasPage)))
	local scenes, words = {}, create_word_buffer(memory, INITIAL_WORD_COUNT)
	--: is(scenes, Map(movables.MovableTransform, List(RecordedScene)))
	local pending = weak_map() --: is(pending, Map(movables.MovableTransform, PendingScene))
	local counts = weak_map() --: is(counts, Map(Pixels, Number))
	local pixels = {} --: is(pixels, List(Pixels))
	local uploads = {} --: is(uploads, List(Number))
	local samples = {} --: is(samples, List(VideoFrameUpload))
	local converted = weak_map() --: is(converted, Map(Pixels, Map(Number, ConvertedVideoFrame)))
	-- counts: from draw.changed_pixels, for the pixels that are on the card. pixels: what this order uploads after the words, pixels_size in all; uploads: where
	-- `before` has their positions. converted: pictures of films, by their samples and by their size (w * 65536 + h)
	-- words: masks to be copied to pictures, and records that are only for this order. records, items: where records are currently written, for a scene or this order.
	-- sent: the memory of the order before, which is used again for the next one. The two take turns, as finish() returns parts of it that are still to be sent
	-- next_planes: the picture of a film that is likely drawn next, as next_w x next_h pixels. high: of the caller's pictures. whole: those of them that all of has been drawn once
	-- epoch: incremented when something is released that scenes may refer to
	return setmetatable({ memory = memory, scenes = scenes, pending = pending, epoch = 0, reals = memory.Floats(#interface.reals), bits = memory.UInt32s(#interface.reals), paints = paints.new(memory), masks = masks, pictures = pictures, pages = pages, large = large, tables = tables, taps = taps,
		words = words, records = words, items = create_word_buffer(memory, INITIAL_ITEM_WORD_COUNT), sent = { words = create_word_buffer(memory, INITIAL_WORD_COUNT), items = create_word_buffer(memory, INITIAL_ITEM_WORD_COUNT) }, before = {}, steps = {}, counts = counts, pixels = pixels, pixels_size = 0, uploads = uploads, samples = samples, converted = converted, next_id = M.FIRST_INTERNAL_IMAGE_ID, order = 1, cover = nil,
		draws = {}, gone = {}, across = 0, high = {}, whole = {}, next_planes = nil, next_w = 0, next_h = 0 }, GpuPainter)
end

function GpuPainter:create_image_id()
	local id = self.next_id
	self.next_id = id + 1
	return id
end

-- Masks and pictures ------------------------------------------------------------------------------------------------

function GpuPainter:create_page(kind, w, h)
	--: is(kind, String)
	--: is(w, Number); is(h, Number)
	--: returns(AtlasPage)
	local page = { id = self:create_image_id(), width = w, height = h, shelves = {}, bottom = 0 }
	--: is(page, AtlasPage)
	orders.code.picture(self.before, page.id, kind, w, h)
	return page
end

-- The position for w x h pixels in a page, or nil if there's no space.
local function reserve_in_page(page, w, h)
	--: is(page, AtlasPage)
	--: is(w, Number); is(h, Number)
	--: returns(Optional(Number), Number)
	for _, shelf in ipairs(page.shelves) do
		if h <= shelf.height and shelf.height <= 1.5 * h + 4 and shelf.next_x + w <= page.width then
			shelf.next_x = shelf.next_x + w
			return shelf.next_x - w, shelf.y
		end
	end
	if w > page.width or page.bottom + h > page.height then return nil, 0 end
	page.shelves[#page.shelves + 1] = { y = page.bottom, height = h, next_x = w }
	page.bottom = page.bottom + h
	return 0, page.bottom - h
end

function GpuPainter:reserve_placement(kind, w, h)
	--: is(kind, String)
	--: is(w, Number); is(h, Number)
	--: returns(AtlasPlacement)
	local pages = self.pages[kind] or {}
	if w <= ATLAS_PAGE_SIZE and h <= ATLAS_PAGE_SIZE then
		for _, page in ipairs(pages) do
			local x, y = reserve_in_page(page, w, h)
			if x then return { page = page, x = x, y = y, width = w, height = h } end
		end
	end
	local alone = w > ATLAS_PAGE_SIZE or h > ATLAS_PAGE_SIZE
	local page = self:create_page(kind, alone and w or ATLAS_PAGE_SIZE, alone and h or ATLAS_PAGE_SIZE)
	if not alone then
		-- A page must be written completely before anything is read from it.
		if kind == "mask" then
			orders.code.upload(self.before, page.id, self.words:reserve(ATLAS_PAGE_SIZE * ATLAS_PAGE_SIZE / 4), 0, 0, ATLAS_PAGE_SIZE, ATLAS_PAGE_SIZE)
		else
			orders.code.draw(self.before, page.id, 0, 0, ATLAS_PAGE_SIZE, ATLAS_PAGE_SIZE, true, 0, 0, {}, {})
		end
	end
	pages[#pages + 1] = page
	local x, y = reserve_in_page(page, w, h)
	return { page = page, x = x or 0, y = y, width = w, height = h }
end

-- The position of w x h bytes of coverage on the card. is_kept: whether the content of this memory never changes, so that the mask can be cached
function GpuPainter:put_mask(alpha, w, h, is_kept)
	--: is(alpha, Bytes)
	--: is(w, Number); is(h, Number); is(is_kept, Boolean)
	--: returns(AtlasPlacement)
	local known = is_kept and self.masks[alpha]
	if known then return known end
	local place = self:reserve_placement("mask", w, h)
	local at = self.words:reserve(ceil(w * h / 4))
	self.words.bytes:copy(4 * at, alpha, 0, w * h)
	orders.code.upload(self.before, place.page.id, at, place.x, place.y, w, h)
	if is_kept then self.masks[alpha] = place end
	return place
end

function GpuPainter:upload(place, px)
	--: is(place, AtlasPlacement); is(px, Pixels)
	--: returns()
	local size = place.width * place.height
	self.counts[px] = rewritten.get_change_count(px)
	self.uploads[#self.uploads + 1] = #self.before + 3
	self.pixels[#self.pixels + 1] = px:subarray(0, size)
	orders.code.upload(self.before, place.page.id, self.pixels_size, place.x, place.y, place.width, place.height)
	self.pixels_size = self.pixels_size + size
end

function GpuPainter:upload_image(px, w, h)
	--: is(px, Pixels)
	--: is(w, Number); is(h, Number)
	--: returns(AtlasPlacement)
	local known = self.pictures[px]
	if known then
		local own = self.large[known.page.id]
		if own then own.last_used_order = self.order end
		if self.counts[px] ~= rewritten.get_change_count(px) then self:upload(known, px) end
		return known
	end
	local place = nil
	--: is(place, Optional(AtlasPlacement))
	if w <= MAX_ATLAS_IMAGE_SIZE and h <= MAX_ATLAS_IMAGE_SIZE then
		place = self:reserve_placement("color", w, h)
	else
		local page = self:create_page("color", w, h)
		local own = { pixels = px, last_used_order = self.order }
		--: is(own, StandaloneImage)
		self.large[page.id] = own
		place = { page = page, x = 0, y = 0, width = w, height = h }
	end
	local there = place
	self:upload(there, px)
	self.pictures[px] = there
	return there
end

-- Converts a picture of a film on the card to w x h pixels.
function GpuPainter:convert_video_frame(p, w, h)
	--: is(p, planes.VideoFramePlanes); is(w, Number); is(h, Number)
	--: returns(PixelImage)
	local all, count = self.converted[p.sample_data] or {}, rewritten.get_change_count(p.sample_data)
	--: is(all, Map(Number, ConvertedVideoFrame))
	local size = w * 65536 + h
	local known = all[size]
	local place = known and self.pictures[known.image.pixels]
	local is_new = not place
	if not known or not place then
		-- While a window is resized, each size would stay otherwise.
		for other_size, other in pairs(all) do
			local before = self.pictures[other.image.pixels]
			local own = before and self.large[before.page.id]
			if before and own and own.last_used_order < self.order - 1 then
				orders.code.gone(self.before, before.page.id)
				self.large[before.page.id], self.pictures[other.image.pixels], self.epoch = nil, nil, self.epoch + 1
			end
			if not before or not self.pictures[other.image.pixels] then all[other_size] = nil end
		end
		local page, px = self:create_page("color", w, h), self.memory.UInt32s(1)
		local own = { pixels = px, last_used_order = self.order } --: is(own, StandaloneImage)
		local there, image = { page = page, x = 0, y = 0, width = w, height = h }, { pixels = px, width = w, height = h }
		--: is(there, AtlasPlacement); is(image, PixelImage)
		local new = { image = image, change_count = count } --: is(new, ConvertedVideoFrame)
		self.large[page.id], self.pictures[px], self.counts[px] = own, there, 0
		all[size] = new
		place, known = there, all[size]
		self.converted[p.sample_data] = all
	end
	local id = place.page.id
	local own = self.large[id]
	if own then own.last_used_order = self.order end
	if not is_new and known.change_count == count then return known.image end
	known.change_count = count
	local layout, words, matrix = planes.calculate_layout(p), self.words, planes.calculate_rgb_coefficients(p)
	-- As gpu.interface.planes has them. The first one is only known when the order is finished.
	local list = { 0, layout.pitch, layout.at_u, layout.at_v, layout.pitch_color, layout.bytes, p.chroma_sample_stride, p.width, p.height, layout.color_w, layout.color_h, p.shift_x, p.shift_y,
		p.siting_x, p.siting_y, p.clockwise_quarter_turns % 2 == 1 and h or w, p.clockwise_quarter_turns % 2 == 1 and w or h, p.clockwise_quarter_turns }
	--: is(list, List(Number))
	local offset, item = words:reserve(#list + #matrix), words:reserve(WORDS_PER_ITEM)
	for index, value in ipairs(list) do words.own:set(offset + index - 1, value) end
	for index, value in ipairs(matrix) do words.floats:set(offset + #list + index - 1, value) end
	for index = 0, WORDS_PER_ITEM - 1 do words.own:set(item + index, 0) end
	words.floats:set(item + 2, w) words.floats:set(item + 3, h)
	words.own:set(item + 10, offset)
	local sample = { offset_word_index = offset, first_pixel_index = self.pixels_size } --: is(sample, VideoFrameUpload)
	self.samples[#self.samples + 1] = sample
	local size = ceil(layout.size / 4)
	self.pixels[#self.pixels + 1] = p.sample_data:subarray(0, size)
	self.pixels_size = self.pixels_size + size
	local map = { 0, item, 0, 0, w, h }
	--: is(map, List(Number))
	-- The bits of the floats 1 and 0.
	for index, value in ipairs({ 1, 0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 0 }) do map[6 + index] = value * 0x3f800000 end
	orders.code.draw(self.before, id, 0, 0, w, h, is_new, 0, 0, { 0, 1, 0, 0, 0, orders.planes, 1 }, map)
	return known.image
end

function GpuPainter:prepare_next_video_frame()
	--: returns(Boolean)
	local film, before = self.next_planes, #self.before
	if not film then return false end
	self.next_planes = nil
	self:convert_video_frame(film, self.next_w, self.next_h)
	return #self.before > before
end

-- Orders --------------------------------------------------------------------------------------------------------------

-- into_x, into_y: the device pixel at the origin of the picture. all_x0 to all_y1: the whole visible part, including what isn't redrawn now
local function create_render_target(cards, id, left, top, w, h, into_x, into_y, across, cover)
	--: is(cards, GpuPainter)
	--: is(id, Number); is(left, Number); is(top, Number); is(w, Number); is(h, Number); is(into_x, Number); is(into_y, Number); is(across, Number)
	--: is(cover, covers.CoverageFactory)
	--: returns(RenderTarget)
	local draws = {}
	--: is(draws, List(Number))
	local self = setmetatable({ cards = cards, id = id, left = left, top = top, into_x = into_x, into_y = into_y, scene = nil, maps = {}, own_map = nil, wide = w, high = h, x0 = left, y0 = top, x1 = left + w, y1 = top + h, width = across,
		cover = cover, draws = draws, is_new = true, taken = nil, at = 0, count = 0, is_slow_at_distortion = false, is_content_moving = false, is_content_resizing_or_rotating = false, later = nil,
		all_x0 = left, all_y0 = top, all_x1 = left + w, all_y1 = top + h }, RenderTarget)
	--: is(self.maps, List(Number)); is(self.scene, Optional(RecordedScene)); is(self.later, Optional(List(scaled.DeferredRenderTask))); is(self.own_map, Optional(Number))
	return self
end

function GpuPainter:get_coverage_factory(w)
	--: is(w, Number)
	--: returns(covers.CoverageFactory)
	local cover = self.cover
	if not cover or w > self.across then
		cover = covers.new(self.memory, w)
		self.cover, self.across = cover, w
	end
	return cover
end

function GpuPainter:create_image(id, w, h)
	--: is(id, Number); is(w, Number); is(h, Number)
	--: returns()
	self.high[id] = h
	orders.code.picture(self.before, id, "color", w, h)
end

function GpuPainter:release_image(id)
	--: is(id, Number)
	--: returns()
	self.high[id], self.whole[id] = nil, nil
	orders.code.gone(self.before, id)
end

function GpuPainter:begin_drawing(id, w, x0, y0, x1, y1, deferred_tasks)
	--: is(id, Number); is(w, Number); is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number); is(deferred_tasks, Optional(List(scaled.DeferredRenderTask)))
	--: returns(RenderTarget)
	local target = create_render_target(self, id, x0, y0, x1 - x0, y1 - y0, 0, 0, w, self:get_coverage_factory(w))
	target.later = deferred_tasks
	target.all_x0, target.all_y0, target.all_x1, target.all_y1 = 0, 0, w, self.high[id] or y1
	self.draws[#self.draws + 1] = target
	return target
end

function GpuPainter:read_pixels(id, x, y, w, h, at)
	--: is(id, Number); is(x, Number); is(y, Number); is(w, Number); is(h, Number); is(at, Number)
	--: returns()
	for _, target in ipairs(self.draws) do target:end_step() end
	self.draws = {}
	orders.code.read(self.steps, id, x, y, w, h, at)
end

function GpuPainter:copy_pixels(id, into, x, y, w, h)
	--: is(id, Number); is(into, Number); is(x, Number); is(y, Number); is(w, Number); is(h, Number)
	--: returns()
	for _, target in ipairs(self.draws) do target:end_step() end
	self.draws = {}
	orders.code.copy(self.steps, id, into, x, y, w, h, x, y)
end

function GpuPainter:finish_order()
	--: returns(List(Bytes))
	for _, target in ipairs(self.draws) do target:end_step() end
	local words, items, steps = self.words, self.items, {}
	--: is(steps, List(Number))
	local at = words:reserve(items.count)
	words.own:copy(at, items.own, 0, items.count)
	-- A buffer on the card has at least one word, also if only pictures are let go of.
	if words.count == 0 then words:reserve(1) end
	-- The positions of the items and the pixels are only known now.
	for _, index in ipairs(self.uploads) do self.before[index] = (self.before[index] or 0) + words.count end
	for _, sample in ipairs(self.samples) do words.own:set(sample.offset_word_index, 4 * (words.count + sample.first_pixel_index)) end
	for _, value in ipairs(self.before) do steps[#steps + 1] = value end
	for _, value in ipairs(self.steps) do steps[#steps + 1] = value == huge and at or value end
	for _, id in ipairs(self.gone) do orders.code.gone(steps, id) end
	local order = orders.pack(self.memory, words.own, words.count, steps, self.pixels)
	self.uploads, self.samples, self.pixels, self.pixels_size = {}, {}, {}, 0
	local free = self.sent
	free.words:reset()
	free.items:reset()
	self.words, self.records, self.items, self.sent = free.words, free.words, free.items, { words = words, items = items }
	self.before, self.steps, self.draws, self.gone = {}, {}, {}, {}
	self.tables, self.taps = weak_map(), weak_map()
	self.order = self.order + 1
	for kind, pages in pairs(self.pages) do
		if #pages > MAX_PAGES_PER_KIND then
			self.epoch = self.epoch + 1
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
		if self.order - one.last_used_order > MAX_UNUSED_ORDERS then
			orders.code.gone(self.before, id)
			self.pictures[one.pixels], self.large[id] = nil, nil
			self.epoch = self.epoch + 1
		end
	end
	for movable, list in pairs(self.scenes) do
		for index = #list, 1, -1 do
			local scene = list[index]
			if scene and self.order - scene.last_used_order > MAX_UNUSED_ORDERS then
				self:drop_scene(scene)
				table.remove(list, index)
			end
		end
		if #list == 0 then self.scenes[movable] = nil end
	end
	for movable, one in pairs(self.pending) do
		if self.order - one.last_used_order > MAX_UNUSED_ORDERS then self:drop_pending(movable) end
	end
	return order
end

-- Records -------------------------------------------------------------------------------------------------------------

function RenderTarget:clip(x0, y0, x1, y1)
	self.x0, self.y0 = max(self.left, x0), max(self.top, y0)
	self.x1, self.y1 = min(self.left + self.wide, x1), min(self.top + self.high, y1)
end

-- Turns everything recorded so far into a step.
function RenderTarget:end_step()
	if self.count > 0 then self:end_draw() end
	self.own_map = nil
	if #self.draws == 0 and not self.is_new then return end
	orders.code.draw(self.cards.steps, self.id, self.left - self.into_x, self.top - self.into_y, self.wide, self.high, self.is_new, self.into_x, self.into_y,
		self.draws, self.maps)
	-- Only pictures of the caller have a height there.
	if self.is_new and self.left == 0 and self.top == 0 and self.wide == self.width and self.high == self.cards.high[self.id] then self.cards.whole[self.id] = true end
	self.draws, self.maps, self.is_new, self.taken = {}, {}, false, nil
end

-- Puts an opaque picture whose top left corner is at x, y there, only within the clip and x0 to y1. That takes the card much less time than drawing it.
function RenderTarget:copy_image(id, x, y, x0, y0, x1, y1)
	--: is(id, Number); is(x, Number); is(y, Number); is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number)
	--: returns()
	x0, y0, x1, y1 = max(x0, self.x0), max(y0, self.y0), min(x1, self.x1), min(y1, self.y1)
	if x0 >= x1 or y0 >= y1 then return end
	local steps, right, bottom = self.cards.steps, self.left + self.wide, self.top + self.high
	if self.is_new and #self.draws == 0 and self.count == 0 and self.cards.whole[self.id] then
		-- What is copied over needn't be cleared before.
		for _, part in ipairs({ { self.left, self.top, right, y0 }, { self.left, y0, x0, y1 }, { x1, y0, right, y1 }, { self.left, y1, right, bottom } }) do
			local a, b, c, d = part[1] or 0, part[2] or 0, part[3] or 0, part[4] or 0
			if a < c and b < d then orders.code.draw(steps, self.id, a - self.into_x, b - self.into_y, c - a, d - b, true, self.into_x, self.into_y, {}, {}) end
		end
		self.is_new = false
	else
		self:end_step()
	end
	orders.code.copy(steps, id, self.id, x0 - x, y0 - y, x1 - x0, y1 - y0, x0 - self.into_x, y0 - self.into_y)
end

-- Adds a map for draws, and returns its number. records: of a scene, or 0. forth, back: from the pixels of the records to those of the target, and back. It applies within the clip
function RenderTarget:add_transform(records, items, forth, back, unit)
	--: is(records, Number); is(items, Number); is(unit, Number)
	--: is(forth, Affine); is(back, Affine)
	--: returns(Number)
	local maps, bits, reals = self.maps, self.cards.bits, self.cards.reals
	local n = #maps
	maps[n + 1], maps[n + 2] = records, items
	maps[n + 3], maps[n + 4], maps[n + 5], maps[n + 6] = self.x0 - self.into_x, self.y0 - self.into_y, self.x1 - self.into_x, self.y1 - self.into_y
	for index, value in ipairs({ forth.a, forth.b, forth.c, forth.d, forth.e, forth.f, back.a, back.b, back.c, back.d, back.e, back.f, unit }) do reals:set(index - 1, value) end
	-- Copies the bytes instead of sharing one memory, because LuaJIT may reorder reading an integer and writing a float at the same address.
	bits:bytes():copy(0, reals:bytes(), 0, 4 * reals:size())
	for index = 1, reals:size() do maps[n + 6 + index] = bits:get(index - 1) end
	return (n + orders.MAP) / orders.MAP
end

local AS_IT_IS = { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 }
--: is(AS_IT_IS, Affine)

-- Consecutive items that need the same resources are drawn together.
function RenderTarget:end_draw()
	local taken, draws = self.taken, self.draws
	if taken then
		local n, map, scene = #draws, self.own_map, self.scene
		if not map then
			-- The clip was already applied to each item.
			local x0, y0, x1, y1 = self.x0, self.y0, self.x1, self.y1
			self:clip(self.left, self.top, self.left + self.wide, self.top + self.high)
			local piece = scene and scene.pieces[1]
			map = self:add_transform(piece and piece.id or 0, piece and -piece.id - 0.5 or huge, AS_IT_IS, AS_IT_IS, 0)
			self.own_map = map
			self:clip(x0, y0, x1, y1)
		end
		draws[n + 1], draws[n + 2], draws[n + 3], draws[n + 4], draws[n + 5], draws[n + 6], draws[n + 7] = self.at, self.count, taken.masks, taken.picture,
			taken.behind, taken.replaces and orders.replaces or taken.is_plain and orders.plain or orders.source_over, map
	end
	self.count, self.taken = 0, nil
end

-- Adds an item, limited to the clip. masks, picture, behind: the pictures it needs, or 0
--: ShaderRecord = { kind = Number, at = Number }
local NOTHING = { kind = COVERAGE_KINDS.none, at = 0 }
--: is(NOTHING, ShaderRecord)
function RenderTarget:add_item(x0, y0, x1, y1, cover, hole, nested, paint, color, solid, masks, picture, behind)
	--: is(cover, ShaderRecord); is(hole, ShaderRecord); is(nested, Boolean); is(paint, ShaderRecord)
	--: is(solid, Number); is(masks, Number); is(picture, Number); is(behind, Number)
	--: returns()
	x0, y0, x1, y1 = max(x0, self.x0), max(y0, self.y0), min(x1, self.x1), min(y1, self.y1)
	if x0 >= x1 or y0 >= y1 then return end
	local items, replaces = self.cards.items, behind ~= 0
	local is_plain = not replaces and PLAIN_COVERAGE_KINDS[cover.kind] == true and PLAIN_COVERAGE_KINDS[hole.kind] == true and PLAIN_PAINT_KINDS[paint.kind] == true
	local offset = items:reserve(WORDS_PER_ITEM)
	local index, taken = offset / WORDS_PER_ITEM, self.taken
	-- Items that need no picture can be combined with any others.
	if taken and self.at + self.count == index and taken.replaces == replaces and taken.is_plain == is_plain and (masks == 0 or taken.masks == 0 or masks == taken.masks)
		and (picture == 0 or taken.picture == 0 or picture == taken.picture) and behind == taken.behind then
		if masks ~= 0 then taken.masks = masks end
		if picture ~= 0 then taken.picture = picture end
		self.count = self.count + 1
	else
		self:end_draw()
		self.taken, self.at, self.count = { masks = masks, picture = picture, behind = behind, replaces = replaces, is_plain = is_plain }, index, 1
	end
	local own, floats = items.own, items.floats
	floats:set(offset, x0) floats:set(offset + 1, y0) floats:set(offset + 2, x1) floats:set(offset + 3, y1)
	own:set(offset + 4, cover.kind) own:set(offset + 5, cover.at) own:set(offset + 6, hole.kind) own:set(offset + 7, hole.at) own:set(offset + 8, nested and 1 or 0)
	own:set(offset + 9, paint.kind) own:set(offset + 10, paint.at) own:set(offset + 11, color % 2 ^ 32)
	floats:set(offset + 12, solid)
end

function GpuPainter:write_floats(list)
	--: is(list, List(Number))
	--: returns(Number)
	local offset = self.records:reserve(#list)
	local floats = self.records.floats
	for index, value in ipairs(list) do floats:set(offset + index - 1, value) end
	return offset
end

-- Writes numbers as records. whole: which of them are integers; the others are floats.
function GpuPainter:write_record(list, whole)
	--: is(list, List(Number))
	--: is(whole, Map(Number, Boolean))
	--: returns(Number)
	local offset = self.records:reserve(#list)
	local own, floats = self.records.own, self.records.floats
	for index, value in ipairs(list) do
		if whole[index] then own:set(offset + index - 1, value % 2 ^ 32) else floats:set(offset + index - 1, value) end
	end
	return offset
end

-- A mask whose top left corner is at x, y.
function GpuPainter:write_mask_record(place, x, y)
	--: is(place, AtlasPlacement)
	--: is(x, Number); is(y, Number)
	--: returns(ShaderRecord)
	local offset = self.records:reserve(6)
	local own = self.records.own
	own:set(offset, x % 2 ^ 32) own:set(offset + 1, y % 2 ^ 32) own:set(offset + 2, place.x) own:set(offset + 3, place.y) own:set(offset + 4, place.width) own:set(offset + 5, place.height)
	return { kind = COVERAGE_KINDS.mask, at = offset }
end

-- The record of a source without a hole, if the card can calculate it; nil for others.
function GpuPainter:write_coverage_record(source)
	--: is(source, covers.Coverage)
	--: returns(Optional(ShaderRecord))
	local is = source.shape_parameters
	if is.discriminator == "box" then
		local b, r = is.bounds, is.corner_radii
		return { kind = COVERAGE_KINDS.box, at = self:write_floats({ b.x0, b.y0, b.x1, b.y1, r.top_left_x, r.top_left_y, r.top_right_x, r.top_right_y, r.bottom_right_x, r.bottom_right_y, r.bottom_left_x, r.bottom_left_y }) }
	elseif is.discriminator == "soft" and #is.slices <= interface.MOST_SLICES then
		local list = { #is.slices, is.blur_standard_deviation }
		--: is(list, List(Number))
		for _, slice in ipairs(is.slices) do
			local n = #list
			list[n + 1], list[n + 2], list[n + 3], list[n + 4] = slice.top, slice.bottom, slice.x0, slice.x1
		end
		return { kind = COVERAGE_KINDS.soft, at = self:write_record(list, { true }) }
	end
	return nil
end

-- The bounds of a source in whole pixels.
local function calculate_pixel_bounds(source)
	--: is(source, covers.Coverage)
	--: returns(Number, Number, Number, Number)
	local is = source.shape_parameters
	if is.discriminator == "hole" then return calculate_pixel_bounds(is.source) end
	return floor(is.bounds.x0), floor(is.bounds.y0), ceil(is.bounds.x1), ceil(is.bounds.y1)
end

-- Paints what a source covers within pixels x0 to y1 and the clip, using masks. Only the edges get masks, because most of a large shape is covered evenly.
function RenderTarget:paint_with_masks(source, x0, y0, x1, y1, paint, color, solid, picture, behind)
	--: is(source, covers.Coverage)
	--: is(paint, ShaderRecord)
	--: is(solid, Number); is(picture, Number); is(behind, Number)
	--: returns()
	local cards = self.cards
	local out, across = cards.memory.Doubles(self.width), x1 - x0
	local alpha = cards.memory.Bytes(MASK_BAND_ROWS * across)
	local froms, tos = {}, {}
	--: is(froms, List(Number)); is(tos, List(Number))
	-- Paints columns a to b of the band. The rows cover the columns from froms to tos.
	local function put(top, rows, a, b)
		--: is(top, Number); is(rows, Number); is(a, Number); is(b, Number)
		--: returns()
		if a >= b then return end
		local own = cards.memory.Bytes(rows * (b - a))
		for row = 0, rows - 1 do
			local from, to = max(a, froms[row + 1] or b), min(b, tos[row + 1] or a)
			if from < to then own:copy(row * (b - a) + from - a, alpha, row * across + from - x0, to - from) end
		end
		local place = cards:put_mask(own, b - a, rows, false)
		self:add_item(a, top, b, top + rows, cards:write_mask_record(place, a, top), NOTHING, false, paint, color, solid, place.page.id, picture, behind)
	end
	for top = y0, y1 - 1, MASK_BAND_ROWS do
		local rows = min(MASK_BAND_ROWS, y1 - top)
		-- All rows of the band lie within columns first to last, and are identical from middle to after.
		local first, last, middle, after, value = x1, x0, x0, x1, nil
		--: is(value, Optional(Number))
		for row = 0, rows - 1 do
			local a, b, m0, m1, v = source:write_row(top + row, out, x0, x1)
			a, b = max(a, x0), min(b, x1)
			froms[row + 1], tos[row + 1] = a, b
			first, last = min(first, a), max(last, b)
			if a >= b then m0, m1, v = x0, x1, 0 end
			middle, after = max(middle, m0), min(after, m1)
			if value and value ~= v then after = middle end
			value = v
			local offset = row * across - x0
			for x = a, min(b, m0) - 1 do alpha:set(offset + x, floor(out:get(x) * 255 + 0.5)) end
			for x = max(a, m1), b - 1 do alpha:set(offset + x, floor(out:get(x) * 255 + 0.5)) end
			local even_from, even_to = max(a, m0), min(b, m1)
			if even_from < even_to then alpha:fill(offset + even_from, even_to - even_from, floor(v * 255 + 0.5)) end
		end
		if first < last then
			middle, after = max(first, middle), min(last, after)
			if value and after - middle >= MASK_BAND_ROWS then
				put(top, rows, first, middle)
				if value > 0 then self:add_item(middle, top, after, top + rows, NOTHING, NOTHING, false, paint, color, solid * value, 0, picture, behind) end
				put(top, rows, after, last)
			else
				put(top, rows, first, last)
			end
		end
	end
end

-- An item with a hole. What the hole leaves out completely isn't drawn at all: a shadow or an edge around a window would otherwise be calculated for
-- each pixel of the window. Only where pixels are whole ones: a scene can be turned, and then the parts would meet within pixels.
function RenderTarget:paint_around_hole(left_out, x0, y0, x1, y1, cover, hole, nested, paint, color, solid, picture, behind)
	--: is(left_out, covers.Coverage)
	--: is(cover, ShaderRecord); is(hole, ShaderRecord); is(nested, Boolean); is(paint, ShaderRecord)
	--: is(color, Number); is(solid, Number); is(picture, Number); is(behind, Number)
	--: returns()
	local is, a, b, c, d = left_out.shape_parameters, 0, 0, 0, 0
	if is.discriminator == "box" and not self.scene then
		-- Between its round corners it's as wide as the box.
		local at, r = is.bounds, is.corner_radii
		a, b, c, d = max(x0, ceil(at.x0)), max(y0, ceil(at.y0 + max(r.top_left_y, r.top_right_y))), min(x1, floor(at.x1)), min(y1, floor(at.y1 - max(r.bottom_right_y, r.bottom_left_y)))
	else
		-- Rarer, and in scenes: the shader leaves it out.
	end
	if a >= c or b >= d then a, b, c, d = x0, y1, x1, y1 end
	for _, part in ipairs({ { x0, y0, x1, b }, { x0, b, a, d }, { c, b, x1, d }, { x0, d, x1, y1 } }) do
		self:add_item(part[1] or 0, part[2] or 0, part[3] or 0, part[4] or 0, cover, hole, nested, paint, color, solid, 0, picture, behind)
	end
end

function RenderTarget:paint_coverage(source, paint, color, solid, picture, behind)
	--: is(source, covers.Coverage)
	--: is(paint, ShaderRecord)
	--: is(color, Number); is(solid, Number); is(picture, Number); is(behind, Number)
	--: returns()
	local a, b, c, d = calculate_pixel_bounds(source)
	local x0, y0, x1, y1 = max(a, self.x0), max(b, self.y0), min(c, self.x1), min(d, self.y1)
	if x0 >= x1 or y0 >= y1 then return end
	local is, cards = source.shape_parameters, self.cards
	if is.discriminator == "hole" then
		local cover = cards:write_coverage_record(is.source)
		local hole = cover and cards:write_coverage_record(is.hole)
		if cover and hole then return self:paint_around_hole(is.hole, x0, y0, x1, y1, cover, hole, is.is_hole_inside_source, paint, color, solid, picture, behind) end
	else
		local cover = cards:write_coverage_record(source)
		if cover then return self:add_item(x0, y0, x1, y1, cover, NOTHING, false, paint, color, solid, 0, picture, behind) end
	end
	self:paint_with_masks(source, x0, y0, x1, y1, paint, color, solid, picture, behind)
end

local PLAIN = { kind = PAINT_KINDS.color, at = 0 }
--: is(PLAIN, ShaderRecord)

function RenderTarget:fill_coverage_with_color(source, color)
	--: is(source, covers.Coverage)
	--: is(color, Number)
	--: returns()
	self:paint_coverage(source, PLAIN, color, 1, 0, 0)
end

function RenderTarget:fill(x, y, w, h, color)
	self:add_item(floor(x + 0.5), floor(y + 0.5), floor(x + w + 0.5), floor(y + h + 0.5), NOTHING, NOTHING, false, PLAIN, color, 1, 0, 0, 0)
end

local FRAME = { [7] = true, [8] = true }
--: is(FRAME, Map(Number, Boolean))

function RenderTarget:round_rect(x, y, w, h, r, fill, bw, border)
	--: is(fill, Optional(Number))
	--: is(border, Optional(Number))
	--: returns()
	local at = self.cards:write_record({ x, y, w, h, max(0, min(r, w / 2, h / 2)), border and bw or 0, fill or 0, border or 0 }, FRAME)
	self:add_item(floor(x), floor(y), ceil(x + w), ceil(y + h), NOTHING, NOTHING, false, { kind = PAINT_KINDS.frame, at = at }, 0, 1, 0, 0, 0)
end

function RenderTarget:stroke(points, t, color)
	--: is(points, List(Number))
	--: returns()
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
		local cover = { kind = COVERAGE_KINDS.stroke, at = cards:write_record(list, { true }) }
		--: is(cover, ShaderRecord)
		self:add_item(x0, y0, x1, y1, cover, NOTHING, false, PLAIN, color, 1, 0, 0, 0)
		return
	end
	-- Drawn in white on a transparent surface, so the alpha is the coverage.
	local w, h, moved = x1 - x0, y1 - y0, {}
	--: is(moved, List(Number))
	for index, value in ipairs(points) do moved[index] = value - (index % 2 == 1 and x0 or y0) end
	local s, alpha = raster.new(cards.memory, w, h), cards.memory.Bytes(w * h)
	raster.draw_polyline(s, moved, t, 0xffffffff)
	for index = 0, w * h - 1 do alpha:set(index, s.pixels:get(index) % 256) end
	local place = cards:put_mask(alpha, w, h, false)
	self:add_item(x0, y0, x1, y1, cards:write_mask_record(place, x0, y0), NOTHING, false, PLAIN, color, 1, place.page.id, 0, 0)
end

function RenderTarget:mask(image, x, y, color)
	--: is(image, outlines.Image)
	--: is(x, Number); is(y, Number); is(color, Number)
	--: returns()
	local alpha, w, h = image.alpha, image.w, image.h
	if not alpha or w == 0 or h == 0 then return end
	local place = self.cards:put_mask(alpha, w, h, true)
	self:add_item(x, y, x + w, y + h, self.cards:write_mask_record(place, x, y), NOTHING, false, PLAIN, color, 1, place.page.id, 0, 0)
end

local PICTURE = { [7] = true, [8] = true, [9] = true, [10] = true, [11] = true, [27] = true }
--: is(PICTURE, Map(Number, Boolean))

-- Writes the result of Paints.laid as records.
function GpuPainter:write_image_record(laid)
	--: is(laid, paints.ImagePlan)
	--: returns(ShaderRecord, Number)
	local by, image = laid.by, laid.image
	local place = self:upload_image(image.pixels, image.width, image.height)
	local list = { by.a, by.b, by.c, by.d, by.e, by.f, laid.again and 1 or 0, place.x, place.y, image.width }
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
	return { kind = PAINT_KINDS.picture, at = self:write_record(list, PICTURE) }, place.page.id
end

function RenderTarget:image(px, w, h, x, y)
	--: is(px, Pixels)
	--: is(w, Number); is(h, Number); is(x, Number); is(y, Number)
	--: returns()
	if w <= 0 or h <= 0 or max(x, self.x0) >= min(x + w, self.x1) or max(y, self.y0) >= min(y + h, self.y1) then return end
	local laid = { discriminator = "picture", by = { a = 1, b = 0, c = 0, d = 1, e = -x, f = -y }, image = { pixels = px, width = w, height = h },
		across = { { p0 = 0, p1 = w, u0 = 0, u1 = w, times = 1 } }, down = { { p0 = 0, p1 = h, u0 = 0, u1 = h, times = 1 } }, again = false }
	--: is(laid, paints.ImagePlan)
	local paint, page = self.cards:write_image_record(laid)
	self:add_item(x, y, x + w, y + h, NOTHING, NOTHING, false, paint, 0, 1, 0, page, 0)
end

-- The position of a gradient's colors.
function GpuPainter:write_gradient_colors(t)
	--: is(t, paints.GradientColorTable)
	--: returns(Number)
	local known = self.tables[t]
	if known then return known end
	local at = self.records:reserve(t.size)
	self.records.own:copy(at, t.colors, 0, t.size)
	self.tables[t] = at
	return at
end

local LINEAR, CIRCLES = { true, true, [10] = true }, { true, true, [13] = true }
--: is(LINEAR, Map(Number, Boolean)); is(CIRCLES, Map(Number, Boolean))

function GpuPainter:write_kernel_weights(taps)
	--: is(taps, scalings.Taps)
	--: returns(Number)
	local known = self.taps[taps]
	if known then return known end
	local size = taps.weights:size()
	local at = self.records:reserve(size)
	self.records.floats:copy(at, taps.weights, 0, size)
	self.taps[taps] = at
	return at
end

local SCALED = { [14] = true, [15] = true, [16] = true, [17] = true, [18] = true, [19] = true, [20] = true, [21] = true, [22] = true, [23] = true }
--: is(SCALED, Map(Number, Boolean))
-- Larger than any picture. Vulkan leaves the handling of infinity to the card.
local FAR = 1e30

-- All pieces get the same cover. Each pixel belongs to exactly one of them, determined by its center.
function RenderTarget:paint_scaled_image(source, plan)
	--: is(source, covers.Coverage)
	--: is(plan, scaled.ScaledImagePlan)
	--: returns()
	local cards, by, scene = self.cards, plan.device_to_source, self.scene
	if scene and plan.is_approximation then scene.has_approximations = true end
	local x0, y0, x1, y1 = self.x0, self.y0, self.x1, self.y1
	-- Relative to a nearby origin, because floats only have 24 bits of precision.
	local left, top = floor(by.a * x0 + by.c * y0 + by.e), floor(by.b * x0 + by.d * y0 + by.f)
	for _, piece in ipairs(plan.pieces) do
		self:clip(max(x0, piece.a), max(y0, piece.b), min(x1, piece.c), min(y1, piece.d))
		if self.x0 < self.x1 and self.y0 < self.y1 then
			local image, across, down = piece.image, piece.across, piece.down
			local place = cards:upload_image(image.pixels, image.width, image.height)
			local list = { by.a, by.b, by.c, by.d, by.e - left, by.f - top, max(-FAR, piece.x0 - left), max(-FAR, piece.y0 - top), min(FAR, piece.x1 - left), min(FAR, piece.y1 - top),
				piece.x - left, piece.y - top, piece.size, place.x, place.y, image.width, image.height, cards:write_kernel_weights(across), across.tap_count, across.first_tap_offset, cards:write_kernel_weights(down), down.tap_count, down.first_tap_offset }
			--: is(list, List(Number))
			self:paint_coverage(source, { kind = PAINT_KINDS.scaled, at = cards:write_record(list, SCALED) }, 0, 1, place.page.id, 0)
		end
	end
	self:clip(x0, y0, x1, y1)
end

local WHOLE = { true, true, true, true, true }
--: is(WHOLE, Map(Number, Boolean))

local function has_square_corners(r)
	--: is(r, covers.CornerRadii)
	--: returns(Boolean)
	return r.top_left_x == 0 and r.top_left_y == 0 and r.top_right_x == 0 and r.top_right_y == 0 and r.bottom_right_x == 0 and r.bottom_right_y == 0 and r.bottom_left_x == 0 and r.bottom_left_y == 0
end

function RenderTarget:fill_coverage_with_paint(source, paint, by)
	--: is(source, covers.Coverage)
	--: is(paint, paints.Paint)
	--: is(by, Affine)
	--: returns()
	local cards = self.cards
	local scene = self.scene
	if scene and paint.discriminator == "steps" then
		local noted = paint.image_pyramid.changes
		scene.versions_by_change_tracker[noted] = noted.version
	else
		-- Other paints never change.
	end
	local where = { x0 = self.x0, y0 = self.y0, x1 = self.x1, y1 = self.y1, left = self.all_x0, top = self.all_y0, right = self.all_x1, bottom = self.all_y1,
		is_content_moving = self.is_content_moving, is_content_resizing_or_rotating = self.is_content_resizing_or_rotating, deferred_render_tasks = nil }
	--: is(where, scaled.PaintRegion)
	if paint.discriminator == "planes" then
		local film = paint.planes
		local own = cards.paints:plan_planes(paint, by, where, function(w, h) return cards:convert_video_frame(film, w, h) end)
		if not own then return end
		if own.discriminator == "scaled" then return self:paint_scaled_image(source, own) end
		local place, is = cards:upload_image(own.image.pixels, own.image.width, own.image.height), source.shape_parameters
		cards.next_planes, cards.next_w, cards.next_h = paint.next_planes, own.image.width, own.image.height
		if is.discriminator == "box" and not scene and has_square_corners(is.corner_radii) then
			local box = is.bounds
			if box.x0 % 1 == 0 and box.y0 % 1 == 0 and box.x1 % 1 == 0 and box.y1 % 1 == 0 then
				return self:copy_image(place.page.id, own.x, own.y, max(box.x0, own.x), max(box.y0, own.y), min(box.x1, own.x + own.image.width), min(box.y1, own.y + own.image.height))
			end
		else
			-- Its edges are blended with what is there.
		end
		return self:paint_coverage(source, { kind = PAINT_KINDS.layer, at = cards:write_record({ own.x, own.y }, WHOLE) }, 0, 1, place.page.id, 0)
	end
	local plan = cards.paints:plan(paint, by, where)
	if not plan then return end
	if plan.discriminator == "scaled" then return self:paint_scaled_image(source, plan) end
	if plan.discriminator == "picture" then
		local own, page = cards:write_image_record(plan)
		self:paint_coverage(source, own, 0, 1, page, 0)
		return
	end
	local t = plan.t
	local list = { cards:write_gradient_colors(t), t.size, t.count, t.lo, t.first, t.last }
	--: is(list, List(Number))
	local kind = PAINT_KINDS.linear
	if plan.discriminator == "linear" then
		list[7], list[8], list[9], list[10] = plan.from, plan.dx, plan.dy, plan.repeats and 1 or 0
	else
		local b = plan.by
		list[7], list[8], list[9], list[10], list[11], list[12] = b.a, b.b, b.c, b.d, b.e, b.f
		if plan.discriminator == "radial" then
			kind, list[13] = PAINT_KINDS.radial, plan.repeats and 1 or 0
		else
			kind, list[13] = PAINT_KINDS.conic, plan.angle
		end
	end
	self:paint_coverage(source, { kind = kind, at = cards:write_record(list, plan.discriminator == "linear" and LINEAR or plan.discriminator == "radial" and CIRCLES or { true, true }) }, 0, 1, 0, 0)
end

-- Groups ----------------------------------------------------------------------------------------------------------------

function RenderTarget:draw_composited_group(as, contents)
	--: is(as, As)
	--: is(contents, Function({ Painter }, {}))
	--: returns()
	local source, cards = as.clip_coverage, self.cards
	local x0, y0, x1, y1 = self.x0, self.y0, self.x1, self.y1
	if source then
		local a, b, c, d = calculate_pixel_bounds(source)
		x0, y0, x1, y1 = max(x0, a), max(y0, b), min(x1, c), min(y1, d)
		if x0 >= x1 or y0 >= y1 then return end
	end
	local e, f, g, h = self.x0, self.y0, self.x1, self.y1
	self:clip(x0, y0, x1, y1)
	local w, height = x1 - x0, y1 - y0
	local id = cards:create_image_id()
	local layer, scene = create_render_target(cards, id, x0, y0, w, height, x0, y0, self.width, self.cover), self.scene
	layer.scene, layer.is_content_moving, layer.is_content_resizing_or_rotating = scene, self.is_content_moving, self.is_content_resizing_or_rotating
	layer.all_x0, layer.all_y0, layer.all_x1, layer.all_y1 = self.all_x0, self.all_y0, self.all_x1, self.all_y1
	-- Copies the current pixels to another picture.
	local function copy(into)
		--: is(into, Number)
		--: returns()
		orders.code.copy(cards.steps, self.id, into, x0 - self.into_x, y0 - self.into_y, w, height, 0, 0)
	end
	if as.blends_with_backdrop then
		self:end_step()
		orders.code.picture(cards.before, id, "color", w, height)
		copy(id)
		layer.is_new = false
	end
	contents(layer)
	if #layer.draws > 0 or layer.count > 0 or not layer.is_new then
		if not as.blends_with_backdrop then orders.code.picture(cards.before, id, "color", w, height) end
		if scene then scene.layer_image_ids[#scene.layer_image_ids + 1] = id else cards.gone[#cards.gone + 1] = id end
		layer:end_step()
		local list, behind, kind = { x0, y0 }, 0, PAINT_KINDS.layer
		--: is(list, List(Number))
		if as.blends_with_backdrop or as.blend_mode ~= "normal" then
			self:end_step()
			behind = cards:create_image_id()
			orders.code.picture(cards.before, behind, "color", w, height)
			cards.gone[#cards.gone + 1] = behind
			copy(behind)
			list[3], list[4], list[5], kind = x0, y0, BLEND_MODE_NUMBERS[as.blends_with_backdrop and "mixed" or as.blend_mode] or 0, PAINT_KINDS.blended
		end
		local paint = { kind = kind, at = cards:write_record(list, WHOLE) }
		--: is(paint, ShaderRecord)
		if source then
			self:paint_coverage(source, paint, 0, as.opacity, id, behind)
		else
			self:add_item(x0, y0, x1, y1, NOTHING, NOTHING, false, paint, 0, as.opacity, 0, id, behind)
		end
	end
	self:clip(e, f, g, h)
end

local BENT = { true, true, true, true, true, true, [7] = false, [8] = true, [9] = true, [10] = true, [11] = true }
--: is(BENT, Map(Number, Boolean))

function RenderTarget:draw_distorted_group(bend, is_coarse, contents)
	--: is(bend, bends.Distortion); is(is_coarse, Boolean); is(contents, Function({ Painter, bends.DistortionLevel }, {}))
	--: returns()
	local cards, scene, points = self.cards, self.scene, {}
	--: is(points, List(Number))
	for index, u in ipairs(bend.corner_us) do points[2 * index - 1], points[2 * index] = u, bend.corner_vs[index] or 0 end
	local corners, which = cards:write_floats(points), cards.records:reserve(#bend.level_index_by_cell)
	for index, value in ipairs(bend.level_index_by_cell) do cards.records.own:set(which + index - 1, value) end
	for index, level in ipairs(bend.levels) do
		local id, w, h = cards:create_image_id(), level.width, level.height
		local layer = create_render_target(cards, id, 0, 0, w, h, 0, 0, w, cards:get_coverage_factory(w))
		layer.scene, layer.is_content_moving, layer.is_content_resizing_or_rotating = scene, self.is_content_moving, self.is_content_resizing_or_rotating
		contents(layer, level)
		if #layer.draws > 0 or layer.count > 0 or not layer.is_new then
			orders.code.picture(cards.before, id, "color", w, h)
			if scene then scene.layer_image_ids[#scene.layer_image_ids + 1] = id else cards.gone[#cards.gone + 1] = id end
			layer:end_step()
			local at = cards:write_record({ bend.x, bend.y, bend.cell_size, bend.column_count, bend.row_count, index, level.scale, level.x, level.y, corners, which }, BENT)
			self:add_item(level.left, level.top, level.right, level.bottom, NOTHING, NOTHING, false, { kind = PAINT_KINDS.bent, at = at }, 0, 1, 0, id, 0)
		end
	end
end

local PASSED, WITH_NOISE = { true, true, [8] = true, [9] = true, [10] = true }, { true, true, [8] = true, [9] = true, [10] = true, [12] = true, [13] = true }
--: is(PASSED, Map(Number, Boolean)); is(WITH_NOISE, Map(Number, Boolean))

function RenderTarget:draw_filtered_group(plan, x0, y0, x1, y1, contents)
	--: is(plan, filters.FilterPlan); is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number); is(contents, Function({ Painter }, {}))
	--: returns()
	local cards, scene, before = self.cards, self.scene, plan.content_area
	-- A picture for a pass, or for the content, and what draws it.
	local function picture(w, h, target)
		--: is(w, Number); is(h, Number); is(target, RenderTarget)
		--: returns()
		target.scene, target.is_content_moving, target.is_content_resizing_or_rotating = scene, self.is_content_moving, self.is_content_resizing_or_rotating
		orders.code.picture(cards.before, target.id, "color", w, h)
		if scene then scene.layer_image_ids[#scene.layer_image_ids + 1] = target.id else cards.gone[#cards.gone + 1] = target.id end
	end
	local from = create_render_target(cards, cards:create_image_id(), 0, 0, before.width, before.height, 0, 0, before.width, cards:get_coverage_factory(before.width))
	picture(before.width, before.height, from)
	contents(from)
	from:end_step()
	for index, pass in ipairs(plan.passes) do
		local to, edge, is_last = pass.output_area, pass.sampling_bounds, index == #plan.passes
		local left, top = max(0, floor(edge.x0) - before.x), max(0, floor(edge.y0) - before.y)
		local color, noise = is_last and plan.color, is_last and plan.noise
		local list = { before.x, before.y, pass.source_pixels_per_pixel, left, top, max(left, min(before.width, ceil(edge.x1) - before.x) - 1), max(top, min(before.height, ceil(edge.y1) - before.y) - 1), #pass.samples / 3, cards:write_floats(pass.samples),
			color and 1 or noise and 2 or 0, color and color.brightness or noise and noise.peak_to_peak_amplitude or 0, color and color.contrast or noise and plan.noise_origin_x or 0, color and color.saturation or noise and plan.noise_origin_y or 0 }
		--: is(list, List(Number))
		local paint = { kind = PAINT_KINDS.filtered, at = cards:write_record(list, noise and WITH_NOISE or PASSED) } --: is(paint, ShaderRecord)
		if is_last then return self:add_item(x0, y0, x1, y1, NOTHING, NOTHING, false, paint, 0, 1, 0, from.id, 0) end
		local target = create_render_target(cards, cards:create_image_id(), to.x, to.y, to.width, to.height, to.x, to.y, to.width, self.cover)
		picture(to.width, to.height, target)
		target:add_item(to.x, to.y, to.x + to.width, to.y + to.height, NOTHING, NOTHING, false, paint, 0, 1, 0, from.id, 0)
		target:end_step()
		from, before = target, to
	end
end

-- Movable groups --------------------------------------------------------------------------------------------------------

local function calculate_scale(map)
	--: is(map, Affine)
	--: returns(Number)
	return math.sqrt(math.abs(map.a * map.d - map.b * map.c))
end

-- The translation from `from` to `to`, if it's in whole pixels and the only difference; nil otherwise.
local function find_whole_pixel_translation(from, to)
	--: is(from, painters.ContentPlacement); is(to, painters.ContentPlacement)
	--: returns(Optional(Number), Number)
	local a, b, near = from.to_device, to.to_device, 1e-6
	if (from.pixel_alignment == nil) ~= (to.pixel_alignment == nil) or a.a ~= b.a or a.b ~= b.b or a.c ~= b.c or a.d ~= b.d then return nil, 0 end
	local x, y = floor(b.e - a.e + 0.5), floor(b.f - a.f + 0.5)
	if math.abs(b.e - a.e - x) > near or math.abs(b.f - a.f - y) > near then return nil, 0 end
	return x, y
end

function GpuPainter:drop_scene(scene)
	--: is(scene, RecordedScene)
	--: returns()
	for _, id in ipairs(scene.layer_image_ids) do self.gone[#self.gone + 1] = id end
	for _, piece in ipairs(scene.pieces) do self.gone[#self.gone + 1] = piece.id end
end

function GpuPainter:drop_pending(movable)
	--: is(movable, movables.MovableTransform)
	--: returns()
	local one = self.pending[movable]
	if not one then return end
	self.pending[movable] = nil
	for _, scene in pairs(one.finished_bands) do self:drop_scene(scene) end
end

-- Whether everything that a scene refers to is still unchanged.
function GpuPainter:is_scene_current(scene)
	--: is(scene, RecordedScene)
	--: returns(Boolean)
	if scene.epoch ~= self.epoch then return false end
	for nested, count in pairs(scene.change_counts_by_movable) do
		if nested.change_count ~= count then return false end
	end
	for looked, version in pairs(scene.versions_by_change_tracker) do
		if looked.version ~= version then return false end
	end
	return true
end

-- All bands as one scene, or nil if one is missing or outdated.
function GpuPainter:combine_finished_bands(one)
	--: is(one, PendingScene)
	--: returns(Optional(RecordedScene))
	local pieces, layers, nested, looked, stands_in = {}, {}, {}, {}, false
	--: is(pieces, List(ScenePiece)); is(layers, List(Number)); is(nested, Map(movables.MovableTransform, Number)); is(looked, Map(changes.Changes, Number))
	for index = 1, one.band_count do
		local scene = one.finished_bands[index]
		if not scene or not self:is_scene_current(scene) then return nil end
		for _, piece in ipairs(scene.pieces) do pieces[#pieces + 1] = piece end
		for _, id in ipairs(scene.layer_image_ids) do layers[#layers + 1] = id end
		for key, count in pairs(scene.change_counts_by_movable) do nested[key] = count end
		for key, version in pairs(scene.versions_by_change_tracker) do looked[key] = version end
		stands_in = stands_in or scene.has_approximations
	end
	local scene = { pieces = pieces, content_identity = one.content_identity, placement = one.placement, x0 = one.x0, y0 = one.y0, x1 = one.x1, y1 = one.y1, layer_image_ids = layers, change_counts_by_movable = nested, versions_by_change_tracker = looked,
		has_approximations = stands_in, is_moving = false, epoch = self.epoch, last_used_order = self.order }
	--: is(scene, RecordedScene)
	return scene
end

-- Records x0 to y1 of the group, drawn at place. top, bottom: records only these rows of pixels, or nil
function GpuPainter:record_scene(what, place, x0, y0, x1, y1, top, bottom, contents)
	--: is(what, painters.ContentIdentity); is(place, painters.ContentPlacement)
	--: is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number)
	--: is(top, Optional(Number)); is(bottom, Optional(Number))
	--: is(contents, painters.DrawContent)
	--: returns(RecordedScene)
	local new = { id = self:create_image_id(), first_item_offset = 0, draw_words = {} }
	--: is(new, ScenePiece)
	local scene = { pieces = {}, content_identity = what, placement = place, x0 = x0, y0 = y0, x1 = x1, y1 = y1, layer_image_ids = {}, change_counts_by_movable = {}, versions_by_change_tracker = {}, has_approximations = false, is_moving = false, epoch = self.epoch,
		last_used_order = self.order }
	--: is(scene, RecordedScene)
	-- What is drawn into it asks for its number.
	local pieces = scene.pieces
	pieces[1] = new
	local piece = pieces[1]
	local a, b, c, d = affines.transform_bounds(place.to_device, x0, y0, x1, y1)
	a, b, c, d = floor(a) - 1, floor(b) - 1, ceil(c) + 1, ceil(d) + 1
	if top and bottom then b, d = max(b, top), max(min(d, bottom), max(b, top)) end
	local words, records, items, tables, taps = self.words, self.records, self.items, self.tables, self.taps
	self.records, self.items, self.tables, self.taps = create_word_buffer(self.memory, 4096), create_word_buffer(self.memory, 256 * WORDS_PER_ITEM), weak_map(), weak_map()
	local own, own_items = self.records, self.items
	local target = create_render_target(self, 0, a, b, c - a, d - b, a, b, c - a, self:get_coverage_factory(c - a))
	target.scene = scene
	contents(target, place)
	target:end_draw()
	self.records, self.items, self.tables, self.taps = records, items, tables, taps
	piece.draw_words, piece.first_item_offset = target.draws, own.count
	local count = own.count + own_items.count
	if count == 0 then count = 1 end
	local at = words:reserve(count)
	words.own:copy(at, own.own, 0, own.count)
	words.own:copy(at + own.count, own_items.own, 0, own_items.count)
	orders.code.records(self.before, piece.id, at, count)
	-- Groups in it were drawn before the position of its items was known.
	for index, value in ipairs(self.steps) do
		if value == -piece.id - 0.5 then self.steps[index] = piece.first_item_offset end
	end
	return scene
end

-- Whether the scene from the movement should still be shown, because the one at rest isn't finished. Requests the missing bands.
function RenderTarget:request_missing_bands(movable, what, old, rest, x0, y0, x1, y1, contents)
	--: is(movable, movables.MovableTransform); is(what, painters.ContentIdentity); is(old, RecordedScene); is(rest, painters.ContentPlacement)
	--: is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number)
	--: is(contents, painters.DrawContent)
	--: returns(Boolean)
	local cards, later, inverse = self.cards, self.later, affines.invert(rest.to_device)
	if not later or not old.is_moving or not inverse or not cards:is_scene_current(old) then return false end
	local one = cards.pending[movable]
	if not one or one.content_identity ~= what then
		cards:drop_pending(movable)
		-- The whole visible part, not only what is redrawn now.
		local a, b, c, d = affines.transform_bounds(inverse, self.all_x0 - 1, self.all_y0 - 1, self.all_x1 + 1, self.all_y1 + 1)
		a, b, c, d = max(a, x0), max(b, y0), min(c, x1), min(d, y1)
		if a >= c or b >= d or a < old.x0 or b < old.y0 or c > old.x1 or d > old.y1 then return false end
		local _, top, _, bottom = affines.transform_bounds(rest.to_device, a, b, c, d)
		top, bottom = floor(top) - 1, ceil(bottom) + 1
		local new = { content_identity = what, placement = rest, x0 = a, y0 = b, x1 = c, y1 = d, top = top, band_count = ceil((bottom - top) / SCENE_BAND_ROWS), finished_bands = {}, last_used_order = cards.order }
		--: is(new, PendingScene)
		local waiting = cards.pending
		waiting[movable] = new
		one = waiting[movable]
	end
	one.last_used_order = cards.order
	local asked = one
	for index = 1, one.band_count do
		local before = one.finished_bands[index]
		if before and not cards:is_scene_current(before) then
			cards:drop_scene(before)
			one.finished_bands[index] = nil
		end
		if not one.finished_bands[index] then
			local top = one.top + (index - 1) * SCENE_BAND_ROWS
			local rows = { x0 = self.all_x0, y0 = top, x1 = self.all_x1, y1 = top + SCENE_BAND_ROWS, run = function()
				if cards.pending[movable] ~= asked or asked.finished_bands[index] or movable.is_moving then return end
				asked.finished_bands[index] = cards:record_scene(what, asked.placement, asked.x0, asked.y0, asked.x1, asked.y1, top, top + SCENE_BAND_ROWS, contents)
			end }
			--: is(rows, scaled.DeferredRenderTask)
			later[#later + 1] = rows
		end
	end
	return true
end

function RenderTarget:draw_movable_group(movable, what, now, rest, x0, y0, x1, y1, contents)
	--: is(movable, movables.MovableTransform)
	--: is(what, painters.ContentIdentity)
	--: is(now, Affine)
	--: is(rest, Optional(painters.ContentPlacement))
	--: is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number)
	--: is(contents, painters.DrawContent)
	--: returns()
	local cards, outer = self.cards, self.scene
	if outer then
		-- Only the outer group has a scene that is reused while it moves.
		outer.change_counts_by_movable[movable] = movable.change_count
		local place = rest or { to_device = now, pixel_alignment = nil }
		--: is(place, painters.ContentPlacement)
		return contents(self, place)
	end
	local inverse = affines.invert(now)
	if not inverse or self.x0 >= self.x1 or self.y0 >= self.y1 then return end
	local a, b, c, d = affines.transform_bounds(inverse, self.x0 - 1, self.y0 - 1, self.x1 + 1, self.y1 + 1)
	local s0, t0, s1, t1 = max(a, x0), max(b, y0), min(c, x1), min(d, y1)
	if s0 >= s1 or t0 >= t1 then return end
	local list, scene, where = cards.scenes[movable] or {}, nil, 0
	--: is(list, List(RecordedScene)); is(scene, Optional(RecordedScene))
	for index, one in ipairs(list) do
		if one.content_identity == what then scene, where = one, index end
	end
	-- Once all bands of the pending scene are finished, it replaces the current one.
	local pending = cards.pending[movable]
	if pending and pending.content_identity == what then
		local new = rest and find_whole_pixel_translation(pending.placement, rest) and cards:combine_finished_bands(pending)
		if new and scene then
			cards:drop_scene(scene)
			list[where], scene, cards.pending[movable] = new, new, nil
		elseif not rest or not find_whole_pixel_translation(pending.placement, rest) then
			cards:drop_pending(movable)
		end
	end
	local zoom, old = calculate_scale(now), scene
	local is_there, step_x, step_y = false, nil, 0
	--: is(step_x, Optional(Number))
	if old then
		is_there = cards:is_scene_current(old)
		if not movable.is_resizing_or_rotating then is_there = is_there and not old.has_approximations end
		if rest then
			step_x, step_y = find_whole_pixel_translation(old.placement, rest)
			is_there = is_there and step_x ~= nil
		else
			local times = zoom / calculate_scale(old.placement.to_device)
			is_there = is_there and times <= MAX_SCALE_RATIO and times >= 1 / MAX_SCALE_RATIO
		end
	end
	if rest and old and not is_there and self:request_missing_bands(movable, what, old, rest, x0, y0, x1, y1, contents) then
		rest = nil
	elseif not old or not is_there or s0 < old.x0 or t0 < old.y0 or s1 > old.x1 or t1 > old.y1 then
		local place = rest
		--: is(place, Optional(painters.ContentPlacement))
		if rest then
			-- A frame can draw the group several times, for different rectangles.
			if old and is_there then
				s0, t0, s1, t1, place = min(s0, old.x0), min(t0, old.y0), max(s1, old.x1), max(t1, old.y1), old.placement
			end
		else
			local more_x, more_y = RECORDED_MARGIN_FRACTION * (c - a), RECORDED_MARGIN_FRACTION * (d - b)
			s0, t0, s1, t1 = max(s0 - more_x, x0), max(t0 - more_y, y0), min(s1 + more_x, x1), min(t1 + more_y, y1)
			-- Upright, so that cached letters can be used, and near the origin. If the size is the same as before, the subpixel position stays the same.
			local snap = old and is_there and old.placement.pixel_alignment
			local e, f = 0, 0
			if snap then zoom, e, f = snap.scale, snap.origin_x * snap.scale % 1, snap.origin_y * snap.scale % 1 end
			place = shapes.create_aligned_placement((e - floor(zoom * s0)) / zoom, (f - floor(zoom * t0)) / zoom, zoom)
		end
		if not place then return end
		local new = cards:record_scene(what, place, s0, t0, s1, t1, nil, nil, contents)
		cards:drop_pending(movable)
		if old then cards:drop_scene(old) else where = #list + 1 end
		list[where], scene = new, new
		if rest then step_x, step_y = find_whole_pixel_translation(place, rest) end
	end
	cards.scenes[movable] = list
	if not scene then return end
	scene.last_used_order, scene.is_moving = cards.order, not rest
	self:end_draw()
	local forth, unit = AS_IT_IS, 0
	if rest then
		local step = { a = 1, b = 0, c = 0, d = 1, e = step_x or 0, f = step_y }
		--: is(step, Affine)
		forth = step
	else
		local affine = affines.invert(scene.placement.to_device)
		if not affine then return end
		forth, unit = affines.multiply(now, affine), calculate_scale(scene.placement.to_device) / calculate_scale(now)
	end
	local back = affines.invert(forth)
	if not back then return end
	local draws = self.draws
	for _, piece in ipairs(scene.pieces) do
		local map = #piece.draw_words > 0 and self:add_transform(piece.id, piece.first_item_offset, forth, back, unit) or 0
		for index, value in ipairs(piece.draw_words) do
			local field = index % WORDS_PER_DRAW
			if field == 4 then
				local own = cards.large[value]
				if own then own.last_used_order = cards.order end
			end
			draws[#draws + 1] = field == 0 and map or value
		end
	end
end

--: extends(RenderTarget, Painter)

return M
