-- The pixels of a picture that fills something as ui.object_fit says: all of it at once, unlike image.large_image, as it's repeated or cut into parts.
--
--   filled.new(picture, wanted) -> filled; picture: a image.image Picture, which its owner closes, or anything that is read like one
--     memory. part: of the picture; nil: all of it. over(area): the pixels of what is drawn over it, premultiplied; nil: nothing. mode: of ui.object_fit. is_named_nine: its outermost pixels are marks (image.nine_patch)
--     timers: for an animation; nil: only its first picture is shown
--   filled.image(): nil until it's there. width, height: how large it is at its own size, which can be more than the pixels of the image. insets: what the marks say, or nil
--   filled.changes: "" when there is another image. filled.why: why there is none. filled.stop(): nobody wants to see it any more
local changes = require("object_store.change_tracking")
local memories = require("bind.memory")
local nine_patch = require("image.nine_patch")
local paints = require("draw.gradients_and_images")
local pictures = require("image.image")
local timers = require("ui.timer")

local M = {}

local floor, max, min, sqrt = math.floor, math.max, math.min, math.sqrt

-- The most pixels that it has. A larger one is read smaller: it's seen as a whole, on a screen that has fewer.
local MOST = 2 ^ 24
-- As in image.large_image, in ms.
local TOO_SHORT, INSTEAD = 10, 100

--: Source = { width = Number, height = Number, frame_count = Number, read = Method({ pictures.ImageReadOptions, pictures.ImageReadCallback }, { pictures.Request }) }
--: extends(pictures.Picture, Source)
--: extends(pictures.Image, paints.Image)
--: RenderOverlay = Function({ pictures.ImageRectangle }, { memories.UInt32s })
--: Wanted = { memory = memories.Memory, crop_rectangle = Optional(pictures.ImageRectangle), render_overlay = Optional(RenderOverlay), mode = String, is_named_nine = Boolean, timers = Optional(timers.Timers) }
--: BackgroundImage = { changes = changes.Changes, image = Function({}, { Optional(paints.Image) }), width = Number, height = Number, insets = Optional(List(Number)), error_message = Optional(String), release = Function({}, {}) }

-- Premultiplied, one over the other.
local function mix(under, over)
	--: is(under, Number); is(over, Number)
	--: returns(Number)
	local clear, out = 255 - floor(over / 2 ^ 24), 0
	for k = 0, 3 do out = out + min(255, floor(over / 256 ^ k) % 256 + floor((floor(under / 256 ^ k) % 256 * clear + 127) / 255)) * 256 ^ k end
	return out
end

local function without_marks(memory, image)
	--: is(memory, memories.Memory); is(image, paints.Image)
	--: returns(paints.Image)
	local w, h = image.w - 2, image.h - 2
	local px = memory.UInt32s(w * h)
	for y = 0, h - 1 do for x = 0, w - 1 do px:set(y * w + x, image.px:get((y + 1) * image.w + x + 1)) end end
	return { px = px, w = w, h = h }
end

local function mirrored(memory, image)
	--: is(memory, memories.Memory); is(image, paints.Image)
	--: returns(paints.Image)
	local w, h = image.w * 2, image.h * 2
	local px = memory.UInt32s(w * h)
	for y = 0, image.h - 1 do
		for x = 0, image.w - 1 do
			local one = image.px:get(y * image.w + x)
			px:set(y * w + x, one) px:set(y * w + w - 1 - x, one)
			px:set((h - 1 - y) * w + x, one) px:set((h - 1 - y) * w + w - 1 - x, one)
		end
	end
	return { px = px, w = w, h = h }
end

function M.new(picture, wanted)
	--: is(picture, Source); is(wanted, Wanted)
	--: returns(BackgroundImage)
	local part, memory, over, is_mirrored = wanted.crop_rectangle or { x = 0, y = 0, width = picture.width, height = picture.height }, wanted.memory, wanted.render_overlay, wanted.mode == "mirrored_tile"
	--: is(part, pictures.ImageRectangle)
	local image, number, is_over, request, timer, ends = nil, 0, false, nil, nil, nil
	--: is(image, Optional(paints.Image)); is(number, Number); is(is_over, Boolean); is(request, Optional(pictures.Request)); is(timer, Optional(timers.Timer)); is(ends, Optional(Number))
	local most = is_mirrored and MOST / 4 or MOST
	-- Marks are single pixels, and what is drawn over it has one for each of the picture.
	local by = (wanted.is_named_nine or over) and 1 or min(1, sqrt(most / (part.width * part.height)))
	local background_image = { changes = changes.new(), image = function() return nil end, width = part.width, height = part.height, insets = nil, error_message = nil, release = function() end } --: is(background_image, BackgroundImage)
	local go_on = nil --: is(go_on, Optional(Function({}, {})))
	background_image.image = function()
		background_image.changes:read("")
		-- An animation only goes on while somebody draws it.
		local next_one = go_on
		go_on = nil
		if next_one and not is_over then next_one() end
		return image
	end
	background_image.release = function()
		if is_over then return end
		is_over = true
		local asked, waits, all = request, timer, wanted.timers
		if asked then asked:cancel() end
		if waits and all then all:cancel_timer(waits) end
	end
	local function read()
		local options = { frame_number = number, crop_rectangle = part, output_size = { width = max(1, floor(part.width * by + 0.5)), height = max(1, floor(part.height * by + 0.5)) }, should_average_pixels = true } --: is(options, pictures.ImageReadOptions)
		request = picture:read(options, function(got, error_message)
			request = nil
			if is_over then return end
			if not got then
				background_image.error_message = error_message
				return background_image.changes:record_change("")
			end
			local now = got --: is(now, paints.Image)
			if over then
				local drawn, px = over(part), memory.UInt32s(got.w * got.h)
				for i = 0, got.w * got.h - 1 do
					local one = drawn:get(i)
					px:set(i, one < 2 ^ 24 and got.px:get(i) or mix(got.px:get(i), one))
				end
				now = { px = px, w = got.w, h = got.h }
			end
			if wanted.is_named_nine then
				local marked = now
				local insets = nine_patch.insets(function(x, y) return marked.px:get(y * marked.w + x) == 0xff000000 end, marked.w, marked.h)
				if insets then
					now = without_marks(memory, marked)
					background_image.insets, background_image.width, background_image.height = insets, part.width - 2, part.height - 2
				end
			end
			if is_mirrored then now = mirrored(memory, now) end
			image = now
			local all, ms = wanted.timers, (got.frame_duration_seconds or 0) * 1000
			if all and picture.frame_count > 1 then go_on = function()
				-- What comes late doesn't delay all after it, unless it wasn't seen meanwhile.
				local next_at = max(all.last_run_at_ms, (ends or all.last_run_at_ms) + (ms <= TOO_SHORT and INSTEAD or ms))
				ends = next_at
				timer = all:schedule_at(next_at, function()
					timer, number = nil, (number + 1) % picture.frame_count
					read()
				end)
			end end
			background_image.changes:record_change("")
		end)
	end
	read()
	return background_image
end

return M
