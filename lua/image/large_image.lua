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
local display_list = require("draw.list")
local resampled_image = require("draw.resampled_image")
local resampling = require("draw.resampling")
local image_reader = require("image.image")
local tiled_images = require("image.tiled_image")
local mipmap_tiles = require("image.mipmap_tiles")
local timers = require("ui.timer")

local M = {}

local max, min = math.max, math.min

-- For the tiles of all pictures (bytes).
local MAX_CACHED_TILE_BYTES = 2 ^ 28
-- Browsers show the pictures of an animation that are meant to be seen for up to 10 ms for 100 ms, and many files are made for that: Firefox in image/FrameTimeout.h, Chromium in
-- platform/graphics/deferred_image_decoder.cc.
local MIN_FRAME_DURATION_MS, REPLACED_FRAME_DURATION_MS = 10, 100
-- The next pictures are fetched for this long ahead (ms), but no more than this many bytes of them, and at least one.
local PREFETCH_MS, MAX_PREFETCHED_BYTES = 300, 2 ^ 25
-- An animation that is later than this (ms) goes on from where it is instead of catching up. It wasn't seen meanwhile, or this computer is too slow for it.
local MAX_CATCH_UP_MS = 1000

-- What a Source's `read` gives back: cancel() makes that nobody hears of it any more. For a Source that isn't a file's picture, such as a spectrogram.
--: CancelableRequest = { cancel = Method({}, {}) }
--: extends(image_reader.Request, CancelableRequest)
--: ImageSource = { width = Number, height = Number, frame_count = Number, has_alpha = Boolean, finest_mipmap_level = Number, read = Method({ image_reader.ImageReadOptions, image_reader.ImageReadCallback }, { CancelableRequest }) }
--: extends(image_reader.OpenImage, ImageSource)
--: extends(controls.Box, mipmap_tiles.Box)
--: PlaceholderReader = Function({ Function({ Optional(image_reader.Image) }, {}) }, {})
--: extends(image_reader.Image, resampled_image.Image)
--: CropOrigin = { uncropped_source = ImageSource, cropped_rectangle = image_reader.ImageRectangle }

local tile_cache = tiled_images.create_tile_cache(MAX_CACHED_TILE_BYTES)

local LargeImageView = {}
LargeImageView.__index = LargeImageView

-- shown: all that show it now. first: what is seen before anything else is there.
--: SharedTiles = { shared_tiled_image = tiled_images.TiledImage(image_reader.Image), viewing_images = List(LargeImageView), placeholder_image = Optional(image_reader.Image) }
local shared_tiles_by_source = weak_map() --: is(shared_tiles_by_source, Map(ImageSource, SharedTiles))
local crop_origins = weak_map() --: is(crop_origins, Map(ImageSource, CropOrigin))
local placeholder_readers = weak_map() --: is(placeholder_readers, Map(ImageSource, PlaceholderReader))

function M.set_placeholder_reader(image_source, read_placeholder)
	--: is(image_source, ImageSource)
	--: is(read_placeholder, PlaceholderReader)
	--: returns()
	placeholder_readers[image_source] = read_placeholder
end

function M.register_cropped_source(source, uncropped_source, crop_rectangle)
	--: is(source, ImageSource)
	--: is(uncropped_source, ImageSource)
	--: is(crop_rectangle, image_reader.ImageRectangle)
	--: returns()
	crop_origins[source] = { uncropped_source = uncropped_source, cropped_rectangle = crop_rectangle }
end

local function get_shared_tiles(image_source)
	--: is(image_source, ImageSource)
	--: returns(SharedTiles)
	local existing_tiles = shared_tiles_by_source[image_source]
	if existing_tiles then return existing_tiles end
	local viewing_images = {} --: is(viewing_images, List(LargeImageView))
	local tile_source = { width = image_source.width, height = image_source.height, frame_count = image_source.frame_count, has_alpha = image_source.has_alpha, finest_mipmap_level = image_source.finest_mipmap_level, release_image = function() end,
		get_tile_byte_count = function(tile)
			local tile_placement = mipmap_tiles.get_tile_placement(image_source.width, image_source.height, tile)
			return tile_placement.tile_width_px * tile_placement.tile_height_px * 4
		end, fetch_tile = function(tile, callback)
			local tile_placement = mipmap_tiles.get_tile_placement(image_source.width, image_source.height, tile)
			local read_options = { frame_number = tile.frame_number, should_average_pixels = true, output_size = { width = tile_placement.tile_width_px, height = tile_placement.tile_height_px },
				crop_rectangle = { x = tile_placement.x, y = tile_placement.y, width = min(tile_placement.w, image_source.width - tile_placement.x), height = min(tile_placement.h, image_source.height - tile_placement.y) } }
			--: is(read_options, image_reader.ImageReadOptions)
			local read_request = image_source:read(read_options, function(image, error_message)
				for _, viewing_image in ipairs(viewing_images) do viewing_image.error_message = error_message end
				callback(image, error_message)
			end)
			return function() read_request:cancel() end
		end }
	--: is(tile_source, tiled_images.TileSource(image_reader.Image))
	local shared_tiles = { shared_tiled_image = tiled_images.create_tiled_image({ source = tile_source, tile_cache = tile_cache, max_concurrent_fetches = 1 }), viewing_images = viewing_images, placeholder_image = nil }
	--: is(shared_tiles, SharedTiles)
	shared_tiles_by_source[image_source] = shared_tiles
	local read_placeholder = placeholder_readers[image_source]
	if read_placeholder then
		read_placeholder(function(image)
			if not image then return end
			-- Another program may have put something around it, or made it of another picture. Its sides are whole pixels, so they are off by up to one.
			if math.abs(image.w * image_source.height - image.h * image_source.width) > max(image_source.width, image_source.height) then return end
			shared_tiles.placeholder_image = image
			shared_tiles.shared_tiled_image.changes:record_change("")
		end)
	end
	return shared_tiles
end

function M.create_view(image_source, timer_queue)
	--: is(image_source, ImageSource)
	--: is(timer_queue, timers.Timers)
	--: returns(LargeImageView)
	local uncropped_source, crop_rectangle, crop_origin = image_source, { x = 0, y = 0, width = image_source.width, height = image_source.height }, crop_origins[image_source]
	--: is(crop_rectangle, image_reader.ImageRectangle)
	if crop_origin then uncropped_source, crop_rectangle = crop_origin.uncropped_source, crop_origin.cropped_rectangle end
	local shared_tiles = get_shared_tiles(uncropped_source)
	local large_image = setmetatable({ part = crop_rectangle, whole = uncropped_source, timers = timer_queue, viewer = tiled_images.create_view({ tiled_image = shared_tiles.shared_tiled_image, get_pixels_per_screen_pixel = function() return 1 end, is_remote = false }),
		shared = shared_tiles, timer = nil, frame_number = 0, frame_end_ms = nil, frame_durations_seconds = nil, bytes = 0, error_message = nil, scaling = nil, changes = shared_tiles.shared_tiled_image.changes, steps = nil }, LargeImageView)
	--: is(large_image.timer, Optional(timers.Timer))
	-- ends: when the time of the picture is over, on the clock of the timers; nil: nothing has played yet. bytes: of what is seen of one picture
	--: is(large_image.frame_end_ms, Optional(Number))
	--: is(large_image.frame_durations_seconds, Optional(List(Number)))
	--: is(large_image.error_message, Optional(String))
	--: is(large_image.scaling, Optional(resampling.Scaling))
	--: is(large_image.steps, Optional(resampled_image.ImagePyramid))
	local tiled_image = shared_tiles.shared_tiled_image
	-- What draws it asks here, so it's also known then whether the next of several can come.
	local image_pyramid = { is_animated = uncropped_source.frame_count > 1, width = tiled_image.width, height = tiled_image.height, last_level = tiled_image.coarsest_mipmap_level, changes = tiled_image.changes, tile = tiled_image.find_tile, request_visible_tiles = function(visible_box, scale, frame_number, is_moving)
		local visible_tiles, is_complete = large_image.viewer.select_tiles(visible_box, scale, frame_number, is_moving, large_image:count_frames_to_prefetch())
		local tile_images = {}
		--: is(tile_images, List(resampled_image.TileImage))
		large_image.bytes = 0
		for index, visible_tile in ipairs(visible_tiles) do
			large_image.bytes = large_image.bytes + visible_tile.image.w * visible_tile.image.h * 4
			tile_images[index] = { tile = visible_tile.tile, image = visible_tile.image, tile_placement = visible_tile.tile_placement, box = visible_tile.box }
		end
		local first_tile = visible_tiles[1]
		if first_tile then large_image.frame_durations_seconds = first_tile.image.frame_durations_seconds end
		if is_complete then large_image:schedule_next_frame() end
		return tile_images, is_complete
	end }
	--: is(image_pyramid, resampled_image.ImagePyramid)
	large_image.steps = image_pyramid
	shared_tiles.viewing_images[#shared_tiles.viewing_images + 1] = large_image
	return large_image
end

function LargeImageView:draw(drawing_list, w, h, visible_box, scale)
	--: is(drawing_list, display_list.DisplayList)
	--: is(w, Number)
	--: is(h, Number)
	--: is(visible_box, controls.Box)
	--: is(scale, Number)
	--: returns()
	local crop_rectangle, uncropped_source, image_pyramid = self.part, self.whole, self.steps
	if not image_pyramid or w <= 0 or h <= 0 or visible_box.w <= 0 or visible_box.h <= 0 then return end
	-- How many of the picture's pixels there are for a logical one.
	local source_px_per_x, source_px_per_y = crop_rectangle.width / w, crop_rectangle.height / h
	local left, top, right, bottom = max(0, visible_box.x * source_px_per_x), max(0, visible_box.y * source_px_per_y), min(crop_rectangle.width, (visible_box.x + visible_box.w) * source_px_per_x), min(crop_rectangle.height, (visible_box.y + visible_box.h) * source_px_per_y)
	local visible_source_box = { x = crop_rectangle.x + left, y = crop_rectangle.y + top, w = right - left, h = bottom - top }
	-- Until the first tile is there. Not below one, since transparent parts would show both.
	local placeholder_image = self.shared.placeholder_image
	if placeholder_image then drawing_list:shape({ x = 0, y = 0, w = w, h = h }, { discriminator = "picture", image = placeholder_image, x = -crop_rectangle.x / source_px_per_x, y = -crop_rectangle.y / source_px_per_y, w = uncropped_source.width / source_px_per_x, h = uncropped_source.height / source_px_per_y }) end
	--: is(visible_source_box, mipmap_tiles.Box)
	drawing_list:shape({ x = 0, y = 0, w = w, h = h }, { discriminator = "steps", image_pyramid = image_pyramid, number = self.frame_number, x = -crop_rectangle.x / source_px_per_x, y = -crop_rectangle.y / source_px_per_y, w = uncropped_source.width / source_px_per_x, h = uncropped_source.height / source_px_per_y,
		visible_source_box = visible_source_box, scaling = self.scaling })
end

-- How long one of the pictures is seen (ms).
function LargeImageView:get_frame_duration_ms(frame_number)
	--: is(frame_number, Number)
	--: returns(Number)
	local frame_durations_seconds = self.frame_durations_seconds
	local duration_ms = (frame_durations_seconds and frame_durations_seconds[frame_number + 1] or 0) * 1000
	return duration_ms <= MIN_FRAME_DURATION_MS and REPLACED_FRAME_DURATION_MS or duration_ms
end

-- How many of the next pictures are fetched now.
function LargeImageView:count_frames_to_prefetch()
	--: returns(Number)
	local frame_count, total_ms = 0, 0
	if not self.frame_durations_seconds or self.bytes == 0 then return 0 end
	while frame_count < self.whole.frame_count - 1 and (frame_count == 0 or total_ms < PREFETCH_MS and (frame_count + 1) * self.bytes <= MAX_PREFETCHED_BYTES) do
		frame_count = frame_count + 1
		total_ms = total_ms + self:get_frame_duration_ms((self.frame_number + frame_count) % self.whole.frame_count)
	end
	return frame_count
end

-- Goes on to the picture whose time it is. The times are on a clock that began with the first picture, so one that was late doesn't delay those after it, and those whose time has
-- passed are left out.
local function show_next_frame(large_image)
	--: is(large_image, LargeImageView)
	--: returns()
	local now_ms = large_image.timers.last_run_at_ms
	local frame_end_ms = large_image.frame_end_ms or now_ms
	if now_ms - frame_end_ms > MAX_CATCH_UP_MS then frame_end_ms = now_ms end
	repeat
		large_image.frame_number = (large_image.frame_number + 1) % large_image.whole.frame_count
		frame_end_ms = frame_end_ms + large_image:get_frame_duration_ms(large_image.frame_number)
	until frame_end_ms > now_ms
	large_image.timer, large_image.frame_end_ms = nil, frame_end_ms
	large_image.changes:record_change("")
end

-- Called when all of the current picture is drawn, so nothing goes on while the window can't be seen.
function LargeImageView:schedule_next_frame()
	if self.whole.frame_count < 2 or self.timer or not self.frame_durations_seconds then return end
	local frame_end_ms = self.frame_end_ms
	local function run_timer() show_next_frame(self) end
	self.timer = frame_end_ms and self.timers:schedule_at(frame_end_ms, run_timer) or self.timers:schedule_after(self:get_frame_duration_ms(self.frame_number), run_timer)
end

function LargeImageView:release()
	local shared_tiles, timer = self.shared, self.timer
	if timer then self.timers:cancel_timer(timer) end
	self.timer = nil
	self.viewer.release()
	for i = #shared_tiles.viewing_images, 1, -1 do
		if shared_tiles.viewing_images[i] == self then
			table.remove(shared_tiles.viewing_images, i)
			if #shared_tiles.viewing_images == 0 then
				shared_tiles.shared_tiled_image.release()
				-- It has the picture, so nothing else would ever let go of both.
				shared_tiles_by_source[self.whole] = nil
			end
		end
	end
end

M.Large = LargeImageView

return M
