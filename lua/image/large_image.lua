-- Draws an image at the resolution at which it's visible, so that images much larger than the screen are sharp but only need memory for the
-- visible tiles (image.tiled_image). Shows tiles of other levels until the right ones are loaded. ui.window_renderer draws it as `large`.
local image_orientation = require("image.orientation")
local controls = require("ui.control")
local display_list = require("draw.display_list")
local pixel_images = require("draw.pixel_image")
local resampled_image = require("draw.resampled_image")
local resampling = require("draw.resampling")
local image_reader = require("image.image_reader")
local tiled_images = require("image.tiled_image")
local mipmap_tiles = require("image.mipmap_tiles")
local timers = require("ui.timer")

local M = {}

local max, min = math.max, math.min

-- For the tiles of all images together.
local MAX_CACHED_TILE_BYTES = 2 ^ 28
-- Browsers show animation frames with a duration of up to 10 ms for 100 ms, and many files rely on that. See image/FrameTimeout.h in
-- Firefox and platform/graphics/deferred_image_decoder.cc in Chromium.
local MIN_FRAME_DURATION_MS, REPLACED_FRAME_DURATION_MS = 10, 100
-- How far ahead (ms) the next frames are fetched, and how many bytes of them at most. At least one frame is fetched.
local PREFETCH_MS, MAX_PREFETCHED_BYTES = 300, 2 ^ 25
-- An animation with a longer delay than this continues from its current frame instead of skipping frames. Either it wasn't visible, or this
-- computer is too slow for it.
local MAX_CATCH_UP_MS = 1000

-- The result of ImageSource.read. After cancel(), the callback isn't called.
--: CancelableRequest = { cancel = Method({}, {}) }
--: extends(image_reader.Request, CancelableRequest)
-- An image that can be read in parts: an open image file, a part of one (image.cropped_reader), or a generated image such as a spectrogram.
--: ImageSource = { width = Number, height = Number, frame_count = Number, has_alpha = Boolean, finest_mipmap_level = Number, read = Method({ image_reader.ImageReadOptions, image_reader.ImageReadCallback }, { CancelableRequest }) }
--: extends(image_reader.OpenImage, ImageSource)
-- Calls callback(image) once with a small version of the whole image, such as a cached preview, or with nil.
--: PlaceholderReader = Function({ Function({ Optional(image_reader.Image) }, {}) }, {})
--: extends(image_reader.Image, pixel_images.PixelImage)
--: CropOrigin = { uncropped_source = ImageSource, cropped_rectangle = image_orientation.ImageRectangle }

local tile_cache = tiled_images.create_tile_cache(MAX_CACHED_TILE_BYTES)

local LargeImageView = {}
LargeImageView.__index = LargeImageView

-- viewing_images: All views of the same source. placeholder_image: Shown until the first tile is loaded.
--: SharedTiles = { shared_tiled_image = tiled_images.TiledImage(image_reader.Image), viewing_images = List(LargeImageView), placeholder_image = Optional(image_reader.Image) }
local shared_tiles_by_source = weak_map() --: is(shared_tiles_by_source, Map(ImageSource, SharedTiles))
local crop_origins = weak_map() --: is(crop_origins, Map(ImageSource, CropOrigin))
local placeholder_readers = weak_map() --: is(placeholder_readers, Map(ImageSource, PlaceholderReader))

-- set_placeholder_reader(image_source, read_placeholder): Sets how to get a small version of the image, which is shown until its first tile
-- is loaded. Called when the image is shown for the first time.
function M.set_placeholder_reader(image_source, read_placeholder)
	--: is(image_source, ImageSource)
	--: is(read_placeholder, PlaceholderReader)
	--: returns()
	placeholder_readers[image_source] = read_placeholder
end

-- register_cropped_source(source, uncropped_source, crop_rectangle): Declares that `source` is a part of another source, so that both share
-- tiles.
function M.register_cropped_source(source, uncropped_source, crop_rectangle)
	--: is(source, ImageSource)
	--: is(uncropped_source, ImageSource)
	--: is(crop_rectangle, image_orientation.ImageRectangle)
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
				crop_rectangle = { x = tile_placement.x, y = tile_placement.y, width = min(tile_placement.width, image_source.width - tile_placement.x), height = min(tile_placement.height, image_source.height - tile_placement.y) } }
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
			-- Another program may have added a border, or made it from another image. The sides are rounded, so the proportions can differ
			-- by up to one pixel.
			if math.abs(image.width * image_source.height - image.height * image_source.width) > max(image_source.width, image_source.height) then return end
			shared_tiles.placeholder_image = image
			shared_tiles.shared_tiled_image.changes:record_change("")
		end)
	end
	return shared_tiles
end

-- create_view(image_source, timer_queue): Returns a LargeImageView. The caller closes the source. All views of the same source share its
-- tiles.
function M.create_view(image_source, timer_queue)
	--: is(image_source, ImageSource)
	--: is(timer_queue, timers.TimerQueue)
	--: returns(LargeImageView)
	local uncropped_source, crop_rectangle, crop_origin = image_source, { x = 0, y = 0, width = image_source.width, height = image_source.height }, crop_origins[image_source]
	--: is(crop_rectangle, image_orientation.ImageRectangle)
	if crop_origin then uncropped_source, crop_rectangle = crop_origin.uncropped_source, crop_origin.cropped_rectangle end
	local shared_tiles = get_shared_tiles(uncropped_source)
	local large_image = setmetatable({ part = crop_rectangle, whole = uncropped_source, timers = timer_queue, viewer = tiled_images.create_view({ tiled_image = shared_tiles.shared_tiled_image, get_pixels_per_screen_pixel = function() return 1 end, is_remote = false }),
		shared = shared_tiles, timer = nil, frame_number = 0, frame_end_ms = nil, frame_durations_seconds = nil, bytes = 0, error_message = nil, scaling = nil, changes = shared_tiles.shared_tiled_image.changes, steps = nil }, LargeImageView)
	--: is(large_image.timer, Optional(timers.Timer))
	-- frame_end_ms: When the current frame ends, on the clock of the timers. nil if nothing has been played yet.
	-- bytes: The size of the visible tiles of one frame.
	-- error_message: The error of the last read, or nil. scaling: The resampling methods (draw.resampling), or nil for the default.
	--: is(large_image.frame_end_ms, Optional(Number))
	--: is(large_image.frame_durations_seconds, Optional(List(Number)))
	--: is(large_image.error_message, Optional(String))
	--: is(large_image.scaling, Optional(resampling.Scaling))
	--: is(large_image.steps, Optional(resampled_image.ImagePyramid))
	local tiled_image = shared_tiles.shared_tiled_image
	-- The renderer requests its tiles here, so this also shows when the next frame of an animation can start.
	local image_pyramid = { is_animated = uncropped_source.frame_count > 1, width = tiled_image.width, height = tiled_image.height, coarsest_level = tiled_image.coarsest_mipmap_level, changes = tiled_image.changes, tile = tiled_image.find_tile, request_visible_tiles = function(visible_box, scale, frame_number, is_moving)
		local visible_tiles, is_complete = large_image.viewer.select_tiles(visible_box, scale, frame_number, is_moving, large_image:count_frames_to_prefetch())
		local tile_images = {}
		--: is(tile_images, List(resampled_image.TileImage))
		large_image.bytes = 0
		for index, visible_tile in ipairs(visible_tiles) do
			large_image.bytes = large_image.bytes + visible_tile.image.width * visible_tile.image.height * 4
			tile_images[index] = { tile = visible_tile.tile, image = visible_tile.image, tile_placement = visible_tile.tile_placement, source_box = visible_tile.box }
		end
		local first_tile = visible_tiles[1]
		if first_tile then large_image.frame_durations_seconds = first_tile.image.frame_durations_seconds end
		if is_complete then
			-- One as large as the image, such as the pixels of a new screenshot, takes long to draw, and all that it stands in for is there.
			local placeholder = shared_tiles.placeholder_image
			if placeholder and placeholder.width == uncropped_source.width then shared_tiles.placeholder_image = nil end
			large_image:schedule_next_frame()
		end
		return tile_images, is_complete
	end }
	--: is(image_pyramid, resampled_image.ImagePyramid)
	large_image.steps = image_pyramid
	shared_tiles.viewing_images[#shared_tiles.viewing_images + 1] = large_image
	return large_image
end

-- draw(drawing_list, w, h, visible_box, scale): Adds the visible part to the list. The tiles are requested when the list is drawn.
function LargeImageView:draw(drawing_list, w, h, visible_box, scale)
	--: is(drawing_list, display_list.DisplayList)
	--: is(w, Number)
	--: is(h, Number)
	--: is(visible_box, controls.Box)
	--: is(scale, Number)
	--: returns()
	local crop_rectangle, uncropped_source, image_pyramid = self.part, self.whole, self.steps
	if not image_pyramid or w <= 0 or h <= 0 or visible_box.width <= 0 or visible_box.height <= 0 then return end
	-- Pixels of the original per logical pixel.
	local source_px_per_x, source_px_per_y = crop_rectangle.width / w, crop_rectangle.height / h
	local left, top, right, bottom = max(0, visible_box.x * source_px_per_x), max(0, visible_box.y * source_px_per_y), min(crop_rectangle.width, (visible_box.x + visible_box.width) * source_px_per_x), min(crop_rectangle.height, (visible_box.y + visible_box.height) * source_px_per_y)
	local visible_source_box = { x = crop_rectangle.x + left, y = crop_rectangle.y + top, width = right - left, height = bottom - top }
	-- The placeholder is only drawn until the first tile is loaded. Below a transparent tile, both would be visible.
	local placeholder_image = self.shared.placeholder_image
	if placeholder_image then drawing_list:shape({ x = 0, y = 0, width = w, height = h }, { discriminator = "image", image = placeholder_image, x = -crop_rectangle.x / source_px_per_x, y = -crop_rectangle.y / source_px_per_y, width = uncropped_source.width / source_px_per_x, height = uncropped_source.height / source_px_per_y }) end
	--: is(visible_source_box, image_orientation.ImageRectangle)
	drawing_list:shape({ x = 0, y = 0, width = w, height = h }, { discriminator = "image_pyramid", image_pyramid = image_pyramid, displayed_frame_number = self.frame_number, x = -crop_rectangle.x / source_px_per_x, y = -crop_rectangle.y / source_px_per_y, width = uncropped_source.width / source_px_per_x, height = uncropped_source.height / source_px_per_y,
		visible_source_box = visible_source_box, scaling = self.scaling })
end

function LargeImageView:get_frame_duration_ms(frame_number)
	--: is(frame_number, Number)
	--: returns(Number)
	local frame_durations_seconds = self.frame_durations_seconds
	local duration_ms = (frame_durations_seconds and frame_durations_seconds[frame_number + 1] or 0) * 1000
	return duration_ms <= MIN_FRAME_DURATION_MS and REPLACED_FRAME_DURATION_MS or duration_ms
end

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

-- Switches to the frame that is due. Due times are counted from the first frame, so a late frame doesn't delay the following ones. Frames
-- whose time has passed are skipped.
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

-- Called when all of the current frame is drawn, so an animation stops while its window isn't visible.
function LargeImageView:schedule_next_frame()
	--: returns()
	if self.whole.frame_count < 2 or self.timer or not self.frame_durations_seconds then return end
	local frame_end_ms = self.frame_end_ms
	local function run_timer() show_next_frame(self) end
	self.timer = frame_end_ms and self.timers:schedule_at(frame_end_ms, run_timer) or self.timers:schedule_after(self:get_frame_duration_ms(self.frame_number), run_timer)
end

function LargeImageView:release()
	--: returns()
	local shared_tiles, timer = self.shared, self.timer
	if timer then self.timers:cancel_timer(timer) end
	self.timer = nil
	self.viewer.release()
	for i = #shared_tiles.viewing_images, 1, -1 do
		if shared_tiles.viewing_images[i] == self then
			table.remove(shared_tiles.viewing_images, i)
			if #shared_tiles.viewing_images == 0 then
				shared_tiles.shared_tiled_image.release()
				-- The value refers to its own key, so the garbage collector would never free the two.
				shared_tiles_by_source[self.whole] = nil
			end
		end
	end
end


return M
