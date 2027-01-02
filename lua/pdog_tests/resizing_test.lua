-- How wide and high a picture gets (image.resizing), and the pixels that it then has (image.resized_image, through image.image_cropper).
local crop_files = require("image.image_cropper")
local flattened_reading = require("image.flattened_reading")
local pictures = require("image.image_reader")
local png_chunks = require("draw.png_chunk")
local png_encoders = require("draw.png_encoder")
local readings = require("image.metadata.image_metadata")
local resizing = require("image.resizing")
local support = ...
local eq, memory = support.eq, support.memory
local T = {}

local function exactly(n) return { at_least = n, at_most = n } end
local function made(wanted, w, h)
	local plan, why = resizing.create_resize_plan(wanted, w, h)
	return plan and ("%dx%d"):format(plan.result_width, plan.result_height) or why
end

function T.one_side_and_the_other_follows()
	eq(made({ width_limits = exactly(1000) }, 4000, 3000), "1000x750")
	eq(made({ height_limits = exactly(1500) }, 400, 300), "2000x1500")
	eq(made({ longer_side_limits = { at_most = 2000 } }, 3000, 4000), "1500x2000")
	eq(made({ shorter_side_limits = { at_least = 600 } }, 400, 300), "800x600")
	eq(made({ scale_percent = 50 }, 401, 301), "201x151")
	eq(made({ width_limits = { at_least = 800, at_most = 1600 } }, 1000, 10), "1000x10")
	eq(made({ width_limits = { at_least = 800, at_most = 1600 } }, 3200, 20), "1600x10")
	eq(made({ width_limits = { at_most = 10 } }, 10000, 1), "10x1")
	eq(made({ scale_percent = 200, longer_side_limits = { at_most = 1000 } }, 700, 700), "1000x1000")
end

function T.what_does_not_fit_is_decided_by_nobody_else()
	local both = { width_limits = exactly(800), height_limits = exactly(600) }
	eq(made(both, 4000, 3000), "800x600")
	-- Within half a pixel.
	eq(made(both, 4000, 3001), "800x600")
	eq(made(both, 3000, 3000), "It doesn't fit the width and height in its proportions.")
	local function plan(misfit) return assert(resizing.create_resize_plan({ width_limits = exactly(800), height_limits = exactly(600), when_misfit = misfit }, 3000, 3000)) end
	local cut, border, stretch = plan("cut"), plan("border"), plan("stretch")
	eq(cut.scaled_width, 800) eq(cut.scaled_height, 800)
	eq(border.scaled_width, 600) eq(border.scaled_height, 600)
	eq(stretch.scaled_width, 800) eq(stretch.scaled_height, 600)
	for _, one in ipairs({ cut, border, stretch }) do eq(one.result_width .. "x" .. one.result_height, "800x600") end
	eq(made({ width_limits = { at_least = 2000 }, longer_side_limits = { at_most = 1000 }, when_misfit = "cut" }, 40, 30), "The limits for its width and height contradict each other.")
	assert(made({ scale_percent = 1e6 }, 4000, 3000):find("too large", 1, true))
end

-- Whatever is wanted: the result is within the limits, and in proportion where nothing had to give.
function T.random_wishes_hold()
	local seed = 1
	local function random(n)
		seed = (seed * 16807) % 2147483647
		return seed % n + 1
	end
	local function limits()
		if random(3) > 1 then return nil end
		local a, b = random(900), random(900)
		if random(3) == 1 then b = a end
		local low, high = math.min(a, b), math.max(a, b)
		return { at_least = random(3) > 1 and low or nil, at_most = random(3) > 1 and high or nil }
	end
	local planned = 0
	for _ = 1, 20000 do
		local w, h = random(1000), random(1000)
		local wanted = { width_limits = limits(), height_limits = limits(), longer_side_limits = limits(), shorter_side_limits = limits(), when_misfit = ({ "cut", "border", "stretch" })[random(4)] }
		local plan = resizing.create_resize_plan(wanted, w, h)
		if plan then
			planned = planned + 1
			local rw, rh = plan.result_width, plan.result_height
			local function holds(limit, value) assert(not limit or value >= (limit.at_least or 0) and value <= (limit.at_most or value), "a limit doesn't hold") end
			holds(wanted.width_limits, rw)
			holds(wanted.height_limits, rh)
			holds(wanted.longer_side_limits, w >= h and rw or rh)
			holds(wanted.shorter_side_limits, w >= h and rh or rw)
			if plan.used_misfit ~= "stretch" then
				local by_w, by_h = plan.scaled_width / w, plan.scaled_height / h
				assert(math.abs(by_w * h - by_h * h) <= 1 + 1e-6 or math.abs(by_w * w - by_h * w) <= 1 + 1e-6, "not in proportion")
			end
			if plan.used_misfit == "cut" then assert(plan.scaled_width >= rw and plan.scaled_height >= rh) end
			if plan.used_misfit == "border" then assert(plan.scaled_width <= rw and plan.scaled_height <= rh) end
			if plan.used_misfit then assert(resizing.can_require_other_proportions(wanted), "said to fit always") end
		end
	end
	assert(planned > 10000, planned)
end

function T.read_and_written()
	local wanted = { width_limits = exactly(800), shorter_side_limits = { at_most = 500 }, scale_percent = 150, when_misfit = "border" }
	eq(resizing.label_from_dimensions(wanted), "150%, width 800 px, shorter side at most 500 px, white border")
	eq(resizing.label_from_dimensions(assert(resizing.dimensions_from_json(resizing.json_from_dimensions(wanted)))), resizing.label_from_dimensions(wanted))
	eq(resizing.dimensions_from_json({ discriminator = "object", fields = { misfit = "cut" } }), nil)
end

-- Pixels ---------------------------------------------------------------------

local function fail(why) error(why, 0) end
local sockets, _, pair = support.connections(fail)
local idle, other_end = pair()
local its = pictures.create_image_reader({ files = support.files, memory = memory, root = support.root, event_loop = sockets, now_ms = support.now_ms, start_process = (support.locked(sockets, fail)) })
local chunk = png_chunks.create_encoder(memory).encode_chunk
local reading = readings.create_metadata_reader({ memory = memory, open = its.open_image, create_png_chunk = chunk, flattened_image_reader = flattened_reading.create_flattened_image_reader({ now_ms = support.now_ms, schedule = sockets.schedule, now_unix_seconds = function() return 0 end, memory = memory }) })
local image_cropper = crop_files.create_image_cropper({ memory = memory, metadata_reader = reading, now_ms = support.now_ms, schedule = sockets.schedule, get_jpeg_quality = function() return 97 end, image_encoder = nil })
local function wait(ask)
	local value, why, is_done
	ask(function(...)
		value, why = ...
		is_done = true
	end)
	local give_up = support.now_ms() + 60000
	while not is_done do
		assert(other_end.fd and support.now_ms() < give_up, "nothing happens")
		idle:receive(16, 20)
	end
	return value, why
end
local function test_file(name) return assert(support.files.read_file(support.root .. "/data/tests/picture/" .. name)) end
local function resized(bytes, dimensions, format, more)
	local picture = assert(wait(function(done) its.open_image({ bytes = bytes }, done) end))
	local wanted = { source_image = picture, source_bytes = bytes, crop_rectangle = { x = 0, y = 0, width = picture.width, height = picture.height }, output_format = format, should_remove_hidden_data = false, part_dimensions = dimensions }
	for key, value in pairs(more or {}) do wanted[key] = value end
	local new = assert(wait(function(done) image_cropper.crop_image(wanted, done) end))
	picture:close()
	local again = assert(wait(function(done) its.open_image({ bytes = new.bytes }, done) end))
	local image = assert(wait(function(done) again:read({ should_keep_stored_colors = true }, done) end))
	return image, new, again
end
local function near(image, x, y, wanted, most)
	local v = image.pixels:get(y * image.width + x)
	local got = { math.floor(v / 2 ^ 24), math.floor(v / 65536) % 256, math.floor(v / 256) % 256, v % 256 }
	for i = 1, 4 do if math.abs(got[i] - wanted[i]) > most then error(("%d, %d: %s, not %s"):format(x, y, table.concat(got, " "), table.concat(wanted, " ")), 2) end end
end
local R, G, B, W = { 255, 200, 30, 40 }, { 255, 30, 180, 60 }, { 255, 40, 60, 210 }, { 255, 240, 240, 230 }

function T.a_jpeg_smaller_larger_cut_and_with_a_border()
	-- 48 x 32: red, green, blue, light gray.
	local four = test_file("four.jpg")
	for _, format in ipairs({ "jpeg", "png" }) do
		local image = resized(four, { width_limits = exactly(24) }, format)
		eq(image.width .. "x" .. image.height, "24x16")
		near(image, 5, 3, R, 12) near(image, 18, 3, G, 12) near(image, 5, 12, B, 12) near(image, 18, 12, W, 12)
		image = resized(four, { scale_percent = 400 }, format)
		eq(image.width .. "x" .. image.height, "192x128")
		near(image, 40, 30, R, 12) near(image, 150, 30, G, 12) near(image, 40, 100, B, 12) near(image, 150, 100, W, 12)
		image = resized(four, { width_limits = exactly(20), height_limits = exactly(40), when_misfit = "border" }, format)
		eq(image.width .. "x" .. image.height, "20x40")
		near(image, 10, 3, { 255, 255, 255, 255 }, 6) near(image, 10, 37, { 255, 255, 255, 255 }, 6)
		near(image, 4, 16, R, 14) near(image, 15, 24, W, 14)
		-- 60 x 40 of which 20 columns in the middle stay.
		image = resized(four, { width_limits = exactly(20), height_limits = exactly(40), when_misfit = "cut" }, format)
		eq(image.width .. "x" .. image.height, "20x40")
		near(image, 2, 5, R, 14) near(image, 17, 5, G, 14) near(image, 2, 34, B, 14)
	end
end

function T.the_same_dimensions_change_nothing()
	local four = test_file("four.jpg")
	local _, new = resized(four, { width_limits = { at_most = 48 } }, "jpeg")
	local _, same = resized(four, nil, "jpeg")
	eq(new.bytes == same.bytes, true)
end

local function png_of(w, h, color)
	local px = memory.UInt32s(w * h)
	for y = 0, h - 1 do for x = 0, w - 1 do px:set(y * w + x, color(x, y)) end end
	return png_encoders(memory).encode_image({ pixels = px, width = w, height = h }, { has_straight_alpha = true })
end

-- What is hidden under transparent pixels must not appear at the edges.
function T.hidden_colors_stay_hidden()
	local image = resized(png_of(64, 64, function(x) return x < 33 and 0xffffffff or 0x00000000 end), { width_limits = exactly(20) }, "png")
	local has_edge = false
	for i = 0, 399 do
		local v = image.pixels:get(i)
		local alpha = math.floor(v / 2 ^ 24)
		if alpha > 0 then eq(v % 2 ^ 24, 0xffffff) end
		has_edge = has_edge or alpha > 0 and alpha < 255
	end
	assert(has_edge)
end

function T.a_plain_color_stays_exactly()
	for _, percent in ipairs({ 17, 50, 133, 730 }) do
		local image = resized(png_of(30, 20, function() return 0xff3399cc end), { scale_percent = percent }, "png")
		for i = 0, image.width * image.height - 1 do eq(image.pixels:get(i), 0xff3399cc) end
	end
end

function T.what_is_drawn_over_it_is_resized_with_it()
	local image = resized(png_of(40, 40, function() return 0xff000000 end), { scale_percent = 50 }, "png", { render_overlay = function(area)
		local px = memory.UInt32s(area.width * area.height)
		for y = 0, area.height - 1 do for x = 0, area.width - 1 do px:set(y * area.width + x, x + area.x < 20 and 0xffff0000 or 0) end end
		return px
	end })
	eq(image.width, 20)
	near(image, 4, 10, { 255, 255, 0, 0 }, 1)
	near(image, 15, 10, { 255, 0, 0, 0 }, 1)
end

function T.a_crop_says_its_format_and_refuses_unknown_ones()
	local four = test_file("four.jpg")
	local _, new = resized(four, nil, nil)
	eq(new.format, "jpeg")
	_, new = resized(four, nil, "png")
	eq(new.format, "png")
	local picture = assert(wait(function(done) its.open_image({ bytes = four }, done) end))
	local made, why = wait(function(done) image_cropper.crop_image({ source_image = picture, source_bytes = four, crop_rectangle = { x = 0, y = 0, width = 48, height = 32 }, output_format = "tga", should_remove_hidden_data = false }, done) end)
	eq(made, nil)
	eq(why, "this format can't be written here")
	made, why = wait(function(done) image_cropper.crop_image({ source_image = picture, source_bytes = four, crop_rectangle = { x = 0, y = 0, width = 48, height = 32 }, output_format = "jpeg", quality = { quality_preset = "exact" }, should_remove_hidden_data = false }, done) end)
	eq(made, nil)
	eq(why, "this format can't be written with this quality")
	picture:close()
end

-- An 8x8 CMYK JPEG, whose blocks can't be copied if it has a DNL segment (ITU-T T.81, B.2.5).
local function create_cmyk_jpeg(has_dnl_segment)
	local huffman_table = "\0\1" .. ("\0"):rep(14) .. "\0"
	return "\255\216" .. "\255\238\0\14Adobe\0\100\0\0\0\0\0" .. "\255\219\0\67\0" .. ("\1"):rep(64)
		.. "\255\192\0\20\8\0\8\0\8\4\1\17\0\2\17\0\3\17\0\4\17\0" .. "\255\196\0\20\0" .. huffman_table .. "\255\196\0\20\16" .. huffman_table
		.. "\255\218\0\14\4\1\0\2\0\3\0\4\0\0\63\0" .. "\0\0" .. (has_dnl_segment and "\255\220\0\4\0\8" or "") .. "\255\217"
end

function T.a_cmyk_image_says_that_its_colors_are_converted()
	for _, has_dnl_segment in ipairs({ false, true }) do
		local bytes = create_cmyk_jpeg(has_dnl_segment)
		eq(image_cropper.parse_croppable_jpeg(bytes) ~= nil, not has_dnl_segment)
		local _, new = resized(bytes, nil, "png")
		assert((new.data_loss_message or ""):find("CMYK colors are converted to RGB.", 1, true), ("DNL segment: %s, message: %s"):format(tostring(has_dnl_segment), tostring(new.data_loss_message)))
	end
end

-- The encoder is a stand-in that records what it gets, as the library with the real ones doesn't come with the program.
function T.an_animation_goes_to_the_encoder_frame_by_frame()
	local begun, frames = nil, {}
	local image_encoder = { can_write_format = function() return true end, find_unavailability_reason = function() return nil end, begin_encoding = function(what)
		begun = what
		return { add_frame = function(pixels, duration_ms)
			local offset = (5 * what.width + 5) * 4
			frames[#frames + 1] = ("%d ms: %d %d %d %d"):format(math.floor(duration_ms + 0.5), pixels:get(offset), pixels:get(offset + 1), pixels:get(offset + 2), pixels:get(offset + 3))
			return true
		end, finish = function(callback) callback("the file") end, discard = function() error("it was discarded") end }
	end }
	local own = crop_files.create_image_cropper({ memory = memory, metadata_reader = reading, now_ms = support.now_ms, schedule = sockets.schedule, get_jpeg_quality = function() return nil end, image_encoder = image_encoder })
	local bytes = test_file("anim.gif")
	local picture = assert(wait(function(done) its.open_image({ bytes = bytes }, done) end))
	local new = assert(wait(function(done) own.crop_image({ source_image = picture, source_bytes = bytes, crop_rectangle = { x = 2, y = 0, width = 10, height = 10 }, output_format = "webp", should_remove_hidden_data = false }, done) end))
	picture:close()
	eq(new.bytes, "the file")
	eq(new.format, "webp")
	eq(begun.format .. " " .. begun.width .. "x" .. begun.height, "webp 10x10")
	eq(#frames, 3)
	for i, wanted in ipairs({ { 200, { 255, 255, 0, 0 } }, { 500, { 255, 0, 255, 0 } }, { 1000, { 255, 0, 0, 255 } } }) do
		local duration, r, g, b, a = frames[i]:match("^(%d+) ms: (%d+) (%d+) (%d+) (%d+)$")
		eq(tonumber(duration), wanted[1])
		for k, value in ipairs({ a, r, g, b }) do assert(math.abs(tonumber(value) - wanted[2][k]) <= 3, "frame " .. i .. ": " .. frames[i]) end
	end
end

return T
