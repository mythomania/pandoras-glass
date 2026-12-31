-- A picture that is read as it is seen, so that also one much larger than the screen is as sharp as it can be, and takes no more room than what is seen of it: in the tiles
-- of its steps (image.tiled_image). What is there already stands in its place until the rest comes. For what ui.window_renderer calls `large`.
--
--   larges.new(picture, timers) -> large; picture: a image.image Picture, which its owner closes, or anything that is read like one, such as a part of one
--     (image.cropped_reader); timers: ui.timer's, for one that moves. All that show the same picture at a time share its tiles
--   large:draw(list, w, h, seen, scale): as ui.window_renderer's Large. What is missing is asked for when the list is drawn
--   large.scaling: how it's made larger and smaller (draw.resampling), or nil
--   large.why: what went wrong when it was read last, or nil. changes: "" when there is something else to see
--   large:stop(): nobody wants to see it any more
--   larges.say_first(picture, begin): begin(told) gets a small one of the whole, such as what is kept of it (image.previews): told(image or nil), once. That is seen until something of the
--     picture itself is there. It's asked when somebody shows it
--   larges.say_part(source, picture, part): it's this part of that one, so it has the same tiles
local controls = require("ui.control")
local display = require("draw.list")
local scaled = require("draw.resampled_image")
local scalings = require("draw.resampling")
local pictures = require("image.image")
local steppeds = require("image.tiled_image")
local steps = require("image.mipmap_tiles")
local timers = require("ui.timer")

local M = {}

local max, min = math.max, math.min

-- For the tiles of all pictures (bytes).
local MOST = 2 ^ 28
-- Browsers show the pictures of an animation that are meant to be seen for up to 10 ms for 100 ms, and many files are made for that: Firefox in image/FrameTimeout.h, Chromium in
-- platform/graphics/deferred_image_decoder.cc.
local TOO_SHORT, INSTEAD = 10, 100
-- The next pictures are fetched for this long ahead (ms), but no more than this many bytes of them, and at least one.
local AHEAD, MOST_AHEAD = 300, 2 ^ 25
-- An animation that is later than this (ms) goes on from where it is instead of catching up. It wasn't seen meanwhile, or this computer is too slow for it.
local LOST = 1000

-- What a Source's `read` gives back: cancel() makes that nobody hears of it any more. For a Source that isn't a file's picture, such as a spectrogram.
--: CancelableRequest = { cancel = Method({}, {}) }
--: extends(pictures.Request, CancelableRequest)
--: ImageSource = { width = Number, height = Number, frame_count = Number, has_alpha = Boolean, finest_mipmap_level = Number, read = Method({ pictures.ImageReadOptions, pictures.ImageReadCallback }, { CancelableRequest }) }
--: extends(pictures.Picture, ImageSource)
--: extends(controls.Box, steps.Box)
--: PlaceholderReader = Function({ Function({ Optional(pictures.Image) }, {}) }, {})
--: extends(pictures.Image, scaled.Image)
--: CropOrigin = { uncropped_source = ImageSource, cropped_rectangle = pictures.ImageRectangle }

local room = steppeds.create_tile_cache(MOST)

local Large = {}
Large.__index = Large

-- shown: all that show it now. first: what is seen before anything else is there.
--: SharedTiles = { shared_tiled_image = steppeds.TiledImage(pictures.Image), viewing_images = List(Large), placeholder_image = Optional(pictures.Image) }
local shares = weak_map() --: is(shares, Map(ImageSource, SharedTiles))
local within = weak_map() --: is(within, Map(ImageSource, CropOrigin))
local firsts = weak_map() --: is(firsts, Map(ImageSource, PlaceholderReader))

function M.set_placeholder_reader(picture, begin)
	--: is(picture, ImageSource)
	--: is(begin, PlaceholderReader)
	--: returns()
	firsts[picture] = begin
end

function M.register_cropped_source(source, picture, part)
	--: is(source, ImageSource)
	--: is(picture, ImageSource)
	--: is(part, pictures.ImageRectangle)
	--: returns()
	within[source] = { uncropped_source = picture, cropped_rectangle = part }
end

local function share_of(picture)
	--: is(picture, ImageSource)
	--: returns(SharedTiles)
	local known = shares[picture]
	if known then return known end
	local shown = {} --: is(shown, List(Large))
	local source = { width = picture.width, height = picture.height, frame_count = picture.frame_count, has_alpha = picture.has_alpha, finest_mipmap_level = picture.finest_mipmap_level, release_image = function() end,
		get_tile_byte_count = function(tile)
			local at = steps.get_tile_placement(picture.width, picture.height, tile)
			return at.tile_width_px * at.tile_height_px * 4
		end, fetch_tile = function(tile, done)
			local at = steps.get_tile_placement(picture.width, picture.height, tile)
			local wanted = { frame_number = tile.frame_number, should_average_pixels = true, output_size = { width = at.tile_width_px, height = at.tile_height_px },
				crop_rectangle = { x = at.x, y = at.y, width = min(at.w, picture.width - at.x), height = min(at.h, picture.height - at.y) } }
			--: is(wanted, pictures.ImageReadOptions)
			local request = picture:read(wanted, function(image, error_message)
				for _, large in ipairs(shown) do large.error_message = error_message end
				done(image, error_message)
			end)
			return function() request:cancel() end
		end }
	--: is(source, steppeds.TileSource(pictures.Image))
	local new = { shared_tiled_image = steppeds.new({ source = source, tile_cache = room, max_concurrent_fetches = 1 }), viewing_images = shown, placeholder_image = nil }
	--: is(new, SharedTiles)
	shares[picture] = new
	local begin = firsts[picture]
	if begin then
		begin(function(image)
			if not image then return end
			-- Another program may have put something around it, or made it of another picture. Its sides are whole pixels, so they are off by up to one.
			if math.abs(image.w * picture.height - image.h * picture.width) > max(picture.width, picture.height) then return end
			new.placeholder_image = image
			new.shared_tiled_image.changes:record_change("")
		end)
	end
	return new
end

function M.new(picture, all)
	--: is(picture, ImageSource)
	--: is(all, timers.Timers)
	--: returns(Large)
	local whole, part, inside = picture, { x = 0, y = 0, width = picture.width, height = picture.height }, within[picture]
	--: is(part, pictures.ImageRectangle)
	if inside then whole, part = inside.uncropped_source, inside.cropped_rectangle end
	local shared = share_of(whole)
	local large = setmetatable({ part = part, whole = whole, timers = all, viewer = steppeds.create_view({ tiled_image = shared.shared_tiled_image, get_pixels_per_screen_pixel = function() return 1 end, is_remote = false }),
		shared = shared, timer = nil, frame_number = 0, frame_end_ms = nil, frame_durations_seconds = nil, bytes = 0, error_message = nil, scaling = nil, changes = shared.shared_tiled_image.changes, steps = nil }, Large)
	--: is(large.timer, Optional(timers.Timer))
	-- ends: when the time of the picture is over, on the clock of the timers; nil: nothing has played yet. bytes: of what is seen of one picture
	--: is(large.frame_end_ms, Optional(Number))
	--: is(large.frame_durations_seconds, Optional(List(Number)))
	--: is(large.error_message, Optional(String))
	--: is(large.scaling, Optional(scalings.Scaling))
	--: is(large.steps, Optional(scaled.ImagePyramid))
	local of = shared.shared_tiled_image
	-- What draws it asks here, so it's also known then whether the next of several can come.
	local as = { is_animated = whole.frame_count > 1, width = of.width, height = of.height, last_level = of.coarsest_mipmap_level, changes = of.changes, tile = of.find_tile, request_visible_tiles = function(visible_box, scale, number, is_moving)
		local pieces, is_all = large.viewer.select_tiles(visible_box, scale, number, is_moving, large:ahead())
		local parts = {}
		--: is(parts, List(scaled.TileImage))
		large.bytes = 0
		for index, piece in ipairs(pieces) do
			large.bytes = large.bytes + piece.image.w * piece.image.h * 4
			parts[index] = { tile = piece.tile, image = piece.image, tile_placement = piece.tile_placement, box = piece.box }
		end
		local first = pieces[1]
		if first then large.frame_durations_seconds = first.image.frame_durations_seconds end
		if is_all then large:go_on() end
		return parts, is_all
	end }
	--: is(as, scaled.ImagePyramid)
	large.steps = as
	shared.viewing_images[#shared.viewing_images + 1] = large
	return large
end

function Large:draw(list, w, h, visible_box, scale)
	--: is(list, display.DisplayList)
	--: is(w, Number)
	--: is(h, Number)
	--: is(visible_box, controls.Box)
	--: is(scale, Number)
	--: returns()
	local part, whole, of = self.part, self.whole, self.steps
	if not of or w <= 0 or h <= 0 or visible_box.w <= 0 or visible_box.h <= 0 then return end
	-- How many of the picture's pixels there are for a logical one.
	local across, down = part.width / w, part.height / h
	local x0, y0, x1, y1 = max(0, visible_box.x * across), max(0, visible_box.y * down), min(part.width, (visible_box.x + visible_box.w) * across), min(part.height, (visible_box.y + visible_box.h) * down)
	local box = { x = part.x + x0, y = part.y + y0, w = x1 - x0, h = y1 - y0 }
	-- Until the first tile is there. Not below one, since transparent parts would show both.
	local before = self.shared.placeholder_image
	if before then list:shape({ x = 0, y = 0, w = w, h = h }, { discriminator = "picture", image = before, x = -part.x / across, y = -part.y / down, w = whole.width / across, h = whole.height / down }) end
	--: is(box, steps.Box)
	list:shape({ x = 0, y = 0, w = w, h = h }, { discriminator = "steps", image_pyramid = of, number = self.frame_number, x = -part.x / across, y = -part.y / down, w = whole.width / across, h = whole.height / down,
		visible_source_box = box, scaling = self.scaling })
end

-- How long one of the pictures is seen (ms).
function Large:length(number)
	--: is(number, Number)
	--: returns(Number)
	local lengths = self.frame_durations_seconds
	local ms = (lengths and lengths[number + 1] or 0) * 1000
	return ms <= TOO_SHORT and INSTEAD or ms
end

-- How many of the next pictures are fetched now.
function Large:ahead()
	--: returns(Number)
	local count, ms = 0, 0
	if not self.frame_durations_seconds or self.bytes == 0 then return 0 end
	while count < self.whole.frame_count - 1 and (count == 0 or ms < AHEAD and (count + 1) * self.bytes <= MOST_AHEAD) do
		count = count + 1
		ms = ms + self:length((self.frame_number + count) % self.whole.frame_count)
	end
	return count
end

-- Goes on to the picture whose time it is. The times are on a clock that began with the first picture, so one that was late doesn't delay those after it, and those whose time has
-- passed are left out.
local function advance(large)
	--: is(large, Large)
	--: returns()
	local now = large.timers.last_run_at_ms
	local ends = large.frame_end_ms or now
	if now - ends > LOST then ends = now end
	repeat
		large.frame_number = (large.frame_number + 1) % large.whole.frame_count
		ends = ends + large:length(large.frame_number)
	until ends > now
	large.timer, large.frame_end_ms = nil, ends
	large.changes:record_change("")
end

-- Called when all of the current picture is drawn, so nothing goes on while the window can't be seen.
function Large:go_on()
	if self.whole.frame_count < 2 or self.timer or not self.frame_durations_seconds then return end
	local ends = self.frame_end_ms
	local function run() advance(self) end
	self.timer = ends and self.timers:schedule_at(ends, run) or self.timers:schedule_after(self:length(self.frame_number), run)
end

function Large:release()
	local shared, timer = self.shared, self.timer
	if timer then self.timers:cancel_timer(timer) end
	self.timer = nil
	self.viewer.release()
	for i = #shared.viewing_images, 1, -1 do
		if shared.viewing_images[i] == self then
			table.remove(shared.viewing_images, i)
			if #shared.viewing_images == 0 then
				shared.shared_tiled_image.release()
				-- It has the picture, so nothing else would ever let go of both.
				shares[self.whole] = nil
			end
		end
	end
end

M.Large = Large

return M
