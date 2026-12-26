-- The painters: the same tests for each impl of media.painting's Painter. What is meant is calculated here, or was calculated by hand; docs/making.md says why it is that.
-- MAGICK, GM, FFMPEG and VIPS_LIBRARY say where the programs and the library are. With MEDIA_MEASURE=1 each fails and says how far off it is.
local images = require("media.images")
local libraries = require("apart.libraries")
local neighbors = require("neighbors")
local painting = require("media.painting")
local pictures = require("media.pictures")
local results = require("results")
local workshops = require("media.workshop")
local support = ...
local memory = support.memory
local MEASURE, measured = support.setting("MEDIA_MEASURE", 0) == 1, {}
local function print(line) measured[#measured + 1] = line end

local IMPLS, CHECKS = {}, {}

function IMPLS.of_our_own(world) return require("media.own_painter")(world.tools, memory, support.hb) end
local function shop(world, name, variable)
	local path, own = world.need(name, variable), world.directory()
	return workshops.new({ tools = world.tools, program = assert(world.shut_in_commands().open(path)), place = world.shut_in_commands().place(own.path, "write"), folder = world.folder(own.path), environment = {} }), own
end
function IMPLS.of_imagemagick(world) return require("media.magick_painter")(shop(world, "magick", "MAGICK"), memory) end

function IMPLS.of_graphicsmagick(world) return require("media.gm_painter")(shop(world, "gm", "GM"), memory) end
function IMPLS.of_ffmpeg(world) return require("media.ffmpeg_painter")(shop(world, "ffmpeg", "FFMPEG"), memory) end

function IMPLS.of_libvips(world)
	local path = support.program("VIPS_LIBRARY", "")
	if not path then support.skip("there is no libvips (VIPS_LIBRARY)") end
	local place = path:match("^(.*)/[^/]+$")
	local sockets = world.sockets
	local library = assert(libraries.libraries({ c = support.libc, memory = memory, architecture = support.architecture, root = assert(support.files.realpath(support.root)), socket = sockets, now_ms = support.now_ms, log = function() end })(
		{ how = "gir", name = "Vips", version = "8.0", path = place .. "/girepository-1.0/Vips-8.0.typelib", directories = { place .. "/girepository-1.0" }, library = path, may = libraries.nothing(), more = {} }))
	local close = world.close
	function world.close()
		library:close()
		close()
	end
	world.run(function() return library:state() ~= "starting" end)
	return require("media.vips_painter")(world.tools, memory, library)
end

local function frame(left, top, width, height) return { left_px = left, top_px = top, width_px = width, height_px = height } end
-- An Image whose pixels are at(x, y) -> red, green, blue, opacity, from 0 to 1. x and y count from the corner.
local function image_of(own, at)
	local image = images.new(memory, own)
	for y = 0, own.height_px - 1 do
		for x = 0, own.width_px - 1 do
			for channel, value in ipairs({ at(x, y) }) do image.values:set((y * own.width_px + x) * 4 + channel - 1, math.floor(value * 65535 + 0.5)) end
		end
	end
	return image
end
local tools
local function given(image)
	return { is = "given", source = { width_px = image.frame.width_px, height_px = image.frame.height_px, seconds = nil, read = function(_, told) return results.later(tools, told, results.done(image)) end } }
end
local function made(width, height, at) return given(image_of(frame(0, 0, width, height), at)) end

local function paint(world, painter, picture, options)
	options, tools = options or {}, world.tools
	return world.value(function(told)
		return painting.paint({ tools = world.tools, memory = memory, painter = painter }, { picture = picture, scale = options.scale or 1, at_seconds = options.at or 0, frame = options.frame }, told)
	end)
end
-- Whether the painter does what `wanted` is. A step that it says it can't do ends the check, if all it has said is true: it refuses then, too.
local function compare(world, painter, name, picture, wanted, options)
	options, tools = options or {}, world.tools
	local refused
	local asked = { name = painter.name, most_off = painter.most_off, why_not = function(step)
		refused = refused or painter.why_not(step)
		return painter.why_not(step)
	end, paint = painter.paint }
	local result = world.ask(function(told)
		return painting.paint({ tools = world.tools, memory = memory, painter = asked }, { picture = picture, scale = options.scale or 1, at_seconds = options.at or 0, frame = options.frame }, told)
	end)
	if refused then
		support.eq(result.is, "failed", name)
		support.eq(result.why, refused, name)
		if MEASURE then print(("%-40s %-16s can't: %s"):format(name, painter.name, refused)) end
		return nil
	end
	if result.is ~= "done" then error(name .. ": " .. result.is .. ": " .. (result.why or ""), 2) end
	local difference = images.difference(result.value, wanted)
	if MEASURE then print(("%-40s %-16s %.3f of 255 at %d, %d, on average %.4f"):format(name, painter.name, difference.largest * 255, difference.at_x, difference.at_y, difference.mean * 255)) end
	-- What is given and calculated here has 16 bits, too.
	local most = (options.most or painter.most_off) + 2 / 65535
	if difference.largest > most and not MEASURE then
		error(("%s: %s is %.2f of 255 off at %d, %d, and may be %.2f"):format(name, painter.name, difference.largest * 255, difference.at_x, difference.at_y, most * 255), 2)
	end
	return result.value
end

-- Something with sharp edges up to the borders, all opacities, and black, white and colors beside each other.
local function pattern(x, y)
	local opacity = y < 24 and 1 or (x % 24) / 23
	if (x + y) % 16 < 8 then return 1, x / 63, 0, opacity end
	return 0.5 + 0.5 * math.sin(x * 0.7 + y * 0.2), 0, y / 47, opacity
end
local function opaque_pattern(x, y)
	local r, g, b = pattern(x, y)
	return r, g, b, 1
end
local PATTERN, OPAQUE = image_of(frame(0, 0, 64, 48), pattern), image_of(frame(0, 0, 64, 48), opaque_pattern)

-- Numbers as they are mixed, colors times opacity.
local function get(image, x, y, mixing)
	local i = (y * image.frame.width_px + x) * 4
	local all, opacity = {}, image.values:get(i + 3) / 65535
	for channel = 0, 2 do
		local value = image.values:get(i + channel) / 65535
		all[channel + 1] = (mixing == "sRGB" and value or images.light(value)) * opacity
	end
	all[4] = opacity
	return all
end
local function cut(value) return math.max(0, math.min(1, value)) end
local function back(all, mixing)
	local opacity, out = cut(all[4]), {}
	for i = 1, 3 do
		local value = opacity > 0 and cut(all[i] / all[4]) or 0
		out[i] = mixing == "sRGB" and value or images.stored(value)
	end
	return out[1], out[2], out[3], opacity
end
-- What each new pixel is: the sum of all weight(x, y, from_x, from_y) times the old ones, which go on beyond the edges. reach: how far weights are looked for.
local function summed(image, own, across, down, mixing)
	local width, height, cache = image.frame.width_px, image.frame.height_px, {}
	for y = 0, height - 1 do
		cache[y] = {}
		for x = 0, own.width_px - 1 do
			local sum = { 0, 0, 0, 0 }
			for from, weight in pairs(across(x)) do
				local one = get(image, math.max(0, math.min(width - 1, from)), y, mixing)
				for i = 1, 4 do sum[i] = sum[i] + weight * one[i] end
			end
			cache[y][x] = sum
		end
	end
	return image_of(own, function(x, y)
		local sum = { 0, 0, 0, 0 }
		for from, weight in pairs(down(y)) do
			local one = cache[math.max(0, math.min(height - 1, from))][x]
			for i = 1, 4 do sum[i] = sum[i] + weight * one[i] end
		end
		return back(sum, mixing)
	end)
end

-- The integral of the Gaussian by adding up 400 narrow strips for each pixel.
local function gaussian(deviation)
	local weights, sum, reach = {}, 0, math.ceil(6 * deviation) + 1
	for i = -reach, reach do
		weights[i] = 0
		for j = 0, 399 do weights[i] = weights[i] + math.exp(-((i - 0.5 + (j + 0.5) / 400) / deviation) ^ 2 / 2) end
		sum = sum + weights[i]
	end
	return function(x)
		local all = {}
		for i = -reach, reach do all[x + i] = weights[i] / sum end
		return all
	end
end
function CHECKS.blurring(world, painter)
	for _, deviation in ipairs({ 0.5, 1.3, 4, 9.5, 20 }) do
		for _, mixing in ipairs({ "light", "sRGB" }) do
			local weights = gaussian(deviation)
			compare(world, painter, ("blur by %s px of %s"):format(deviation, mixing), { is = "blurred", picture = given(PATTERN), standard_deviation_px = deviation, mixing = mixing }, summed(PATTERN, PATTERN.frame, weights, weights, mixing))
		end
	end
end

local function resizing(kernel, from, to)
	local wide, lobes = math.max(1, from / to), kernel == "triangle" and 1 or 3
	local function sinc(x) return x == 0 and 1 or math.sin(math.pi * x) / (math.pi * x) end
	return function(x)
		local all, sum, middle = {}, 0, (x + 0.5) * from / to
		for i = math.floor(middle - lobes * wide) - 1, math.ceil(middle + lobes * wide) + 1 do
			local far = math.abs(i + 0.5 - middle) / wide
			if far < lobes then
				all[i] = kernel == "triangle" and 1 - far or sinc(far) * sinc(far / 3)
				sum = sum + all[i]
			end
		end
		for i, weight in pairs(all) do all[i] = weight / sum end
		return all
	end
end
function CHECKS.resizing(world, painter)
	for _, kernel in ipairs({ "triangle", "lanczos3" }) do
		for _, mixing in ipairs({ "light", "sRGB" }) do
			for _, size in ipairs({ { 20, 15 }, { 25, 19 }, { 16, 32 }, { 150, 113 }, { 100, 20 }, { 1, 1 } }) do
				compare(world, painter, ("%s to %dx%d of %s"):format(kernel, size[1], size[2], mixing), { is = "resized", picture = given(PATTERN), width_px = size[1], height_px = size[2], kernel = kernel, mixing = mixing },
					summed(PATTERN, frame(0, 0, size[1], size[2]), resizing(kernel, 64, size[1]), resizing(kernel, 48, size[2]), mixing))
			end
		end
	end
end

-- Where in the old picture the new pixel is, and there bilinear.
local function moving(image, own, from, mixing)
	local width, height = image.frame.width_px, image.frame.height_px
	return image_of(own, function(x, y)
		local u, v = from(own.left_px + x + 0.5, own.top_px + y + 0.5)
		u, v = u - 0.5, v - 0.5
		local x0, y0, sum = math.floor(u), math.floor(v), { 0, 0, 0, 0 }
		for _, corner in ipairs({ { x0, y0, (x0 + 1 - u) * (y0 + 1 - v) }, { x0 + 1, y0, (u - x0) * (y0 + 1 - v) }, { x0, y0 + 1, (x0 + 1 - u) * (v - y0) }, { x0 + 1, y0 + 1, (u - x0) * (v - y0) } }) do
			if corner[1] >= 0 and corner[1] < width and corner[2] >= 0 and corner[2] < height then
				local one = get(image, corner[1], corner[2], mixing)
				for i = 1, 4 do sum[i] = sum[i] + corner[3] * one[i] end
			end
		end
		return back(sum, mixing)
	end)
end
function CHECKS.moving_and_turning(world, painter)
	for _, mixing in ipairs({ "light", "sRGB" }) do
		compare(world, painter, "moved by 3.25, -1.5 of " .. mixing, { is = "framed", picture = { is = "moved", picture = given(PATTERN), right_px = 3.25, down_px = -1.5, mixing = mixing }, left_px = 0, top_px = -5, width_px = 70, height_px = 50 },
			moving(PATTERN, frame(0, -5, 70, 50), function(x, y) return x - 3.25, y + 1.5 end, mixing))
		for _, degrees in ipairs({ 30, -100.5 }) do
			local cos, sin = math.cos(math.rad(degrees)), math.sin(math.rad(degrees))
			-- The box around the turned corners, to whole px.
			local wide, high = 64 * math.abs(cos) + 48 * math.abs(sin), 64 * math.abs(sin) + 48 * math.abs(cos)
			local left, top = math.floor(32 - wide / 2 + 0.5), math.floor(24 - high / 2 + 0.5)
			local own = frame(left, top, math.floor(32 + wide / 2 + 0.5) - left, math.floor(24 + high / 2 + 0.5) - top)
			compare(world, painter, ("turned by %s of %s"):format(degrees, mixing), { is = "turned", picture = given(PATTERN), degrees_clockwise = degrees, mixing = mixing },
				moving(PATTERN, own, function(x, y) return 32 + (x - 32) * cos + (y - 24) * sin, 24 + (y - 24) * cos - (x - 32) * sin end, mixing))
		end
	end
end

local OTHER = image_of(frame(0, 0, 64, 48), function(x, y) return y / 47, (x % 7) / 6, 0.3, (y % 13) / 12 end)
function CHECKS.laying_over(world, painter)
	local function clip_add(a, b) return math.min(1, a + b) end
	-- W3C, Compositing and Blending Level 1: cs + cb - ... with colors times opacity.
	local formulas = {
		normal = function(a, b, oa) return a + b * (1 - oa) end,
		multiply = function(a, b, oa, ob, is_opacity) return is_opacity and oa + ob - oa * ob or a * b + a * (1 - ob) + b * (1 - oa) end,
		screen = function(a, b) return a + b - a * b end,
		add = function(a, b) return clip_add(a, b) end,
	}
	for _, blend in ipairs({ "normal", "multiply", "screen", "add" }) do
		for _, mixing in ipairs({ "light", "sRGB" }) do
			for name, below in pairs({ see_through = PATTERN, opaque = OPAQUE }) do
				compare(world, painter, ("%s over %s of %s"):format(blend, name, mixing), { is = "laid", below = given(below), above = given(OTHER), blend = blend, mixing = mixing }, image_of(below.frame, function(x, y)
					local a, b, sum = get(OTHER, x, y, mixing), get(below, x, y, mixing), {}
					for i = 1, 4 do sum[i] = formulas[blend](a[i], b[i], a[4], b[4], i == 4) end
					return back(sum, mixing)
				end))
			end
		end
	end
end
function CHECKS.mixing(world, painter)
	for _, mixing in ipairs({ "light", "sRGB" }) do
		for name, mask in pairs({ none = false, a_mask = image_of(frame(0, 0, 64, 48), function(x, y) return x / 63, y / 47, 1, (x + y) % 5 / 4 end) }) do
			compare(world, painter, ("mixed by 0.3, mask: %s, of %s"):format(name, mixing), { is = "mixed", from = given(PATTERN), to = given(OTHER), share = 0.3, mask = mask and given(mask) or nil, mixing = mixing }, image_of(PATTERN.frame, function(x, y)
				local a, b, share, sum = get(PATTERN, x, y, mixing), get(OTHER, x, y, mixing), 0.3, {}
				if mask then
					local m = get(mask, x, y, "sRGB")
					share = share * (0.2126 * m[1] + 0.7152 * m[2] + 0.0722 * m[3])
				end
				for i = 1, 4 do sum[i] = a[i] * (1 - share) + b[i] * share end
				return back(sum, mixing)
			end))
		end
	end
end

local function color_of(picture, channel) return { is = "color of", picture = picture, channel = channel } end
function CHECKS.calculating(world, painter)
	local x, y, r, g, b = { is = "x px" }, { is = "y px" }, color_of(1, "red"), color_of(1, "green"), color_of(2, "blue")
	for _, mixing in ipairs({ "light", "sRGB" }) do
		-- Every kind of formula, with what is negative or would be divided by 0.
		compare(world, painter, "a formula of " .. mixing, { is = "calculated", pictures = { given(PATTERN), given(OTHER) }, mixing = mixing,
			red = { is = "sum", of = { { is = "product", of = { r, 0.5 } }, { is = "quotient", a = x, b = 128 }, -0.05 } },
			green = { is = "if less", a = { is = "difference", a = g, b = 0.4 }, b = 0, then_ = { is = "power", base = b, exponent = 0.5 }, otherwise = { is = "power", base = { is = "difference", a = 0.2, b = g }, exponent = 2 } },
			blue = { is = "greatest", of = { { is = "least", of = { { is = "quotient", a = 1, b = { is = "difference", a = y, b = 10.5 } }, 0.8, 0.9 } }, 0.1 } },
			opacity = { is = "sum", of = { 0.5, { is = "product", of = { 0.5, { is = "sine", of_radians = { is = "product", of = { x, 0.3 } } } } } } } },
			image_of(PATTERN.frame, function(px, py)
				local function number(image, channel)
					local value = image.values:get((py * 64 + px) * 4 + channel) / 65535
					return mixing == "light" and images.light(value) or value
				end
				local far = py + 0.5 - 10.5
				local green = number(PATTERN, 1) - 0.4 < 0 and number(OTHER, 2) ^ 0.5 or 0
				local all = { number(PATTERN, 0) * 0.5 + (px + 0.5) / 128 - 0.05, green, math.max(math.min(far == 0 and 0 or 1 / far, 0.8), 0.1) }
				for i = 1, 3 do all[i] = mixing == "light" and images.stored(cut(all[i])) or cut(all[i]) end
				return all[1], all[2], all[3], 0.5 + 0.5 * math.sin((px + 0.5) * 0.3)
			end))
	end
end

function CHECKS.gradients_and_colors(world, painter)
	local red, clear = { red = 1, green = 0, blue = 0, opacity = 1 }, { red = 0, green = 0, blue = 1, opacity = 0 }
	compare(world, painter, "a gradient", { is = "framed", left_px = -5, top_px = 0, width_px = 50, height_px = 8, picture = { is = "gradient", shape = "linear", from_x_px = 0, from_y_px = 0, to_x_px = 40, to_y_px = 0, stops = { { at = 0, color = red }, { at = 1, color = clear } }, mixing = "sRGB" } },
		-- Red times opacity from 1 to 0, blue is never seen as its opacity is 0.
		image_of(frame(-5, 0, 50, 8), function(x) return 1, 0, 0, cut(1 - (x - 4.5) / 40) end))
	compare(world, painter, "a round one", { is = "framed", left_px = -20, top_px = -20, width_px = 40, height_px = 40, picture = { is = "gradient", shape = "radial", from_x_px = 0, from_y_px = 0, to_x_px = 0, to_y_px = 16, stops = { { at = 0, color = { red = 1, green = 1, blue = 1, opacity = 1 } }, { at = 0.5, color = { red = 0, green = 0, blue = 0, opacity = 1 } } } } },
		image_of(frame(-20, -20, 40, 40), function(x, y)
			local value = images.stored(cut(1 - math.sqrt((x - 19.5) ^ 2 + (y - 19.5) ^ 2) / 8))
			return value, value, value, 1
		end))
	local s = 0.5
	compare(world, painter, "less saturated and brighter", { is = "recolored", picture = given(OPAQUE), brightness = 1.2, contrast = 0.9, saturation = s, mixing = "sRGB" }, image_of(OPAQUE.frame, function(x, y)
		local all = get(OPAQUE, x, y, "sRGB")
		for i = 1, 3 do all[i] = (all[i] * 1.2 - 0.5) * 0.9 + 0.5 end
		local gray = 0.213 * all[1] + 0.715 * all[2] + 0.072 * all[3]
		return cut(gray + s * (all[1] - gray)), cut(gray + s * (all[2] - gray)), cut(gray + s * (all[3] - gray)), 1
	end))
end

function CHECKS.noise(world, painter)
	local function noisy(seed) return { is = "framed", left_px = 1000, top_px = 0, width_px = 200, height_px = 150, picture = { is = "noise", seed = seed, mean = 0.4, standard_deviation = 0.1 } } end
	if painter.why_not({ is = "noise", frame = frame(0, 0, 8, 8), seed = 1, mean = 0.4, standard_deviation = 0.1 }) then return end
	local one, again, other = paint(world, painter, noisy(1)), paint(world, painter, noisy(1)), paint(world, painter, noisy(2))
	support.eq(images.difference(one, again).largest, 0)
	assert(images.difference(one, other).mean > 0.05, "another seed gives the same")
	-- A part of it is the same as that part.
	local part = paint(world, painter, noisy(1), { frame = frame(1010, 10, 40, 40) })
	support.eq(images.difference(part, images.cut(memory, one, part.frame)).largest, 0)
	local sum, squares, beside, below, wide, far, n = 0, 0, 0, 0, 200, 0, 200 * 150
	local function at(x, y) return one.values:get((y * wide + x) * 4) / 65535 - 0.4 end
	for y = 0, 149 do
		for x = 0, 199 do
			local value = at(x, y)
			for channel = 1, 2 do support.eq(one.values:get((y * wide + x) * 4 + channel), one.values:get((y * wide + x) * 4)) end
			sum, squares = sum + value, squares + value * value
			if x > 0 then beside = beside + value * at(x - 1, y) end
			if y > 0 then below = below + value * at(x, y - 1) end
			if math.abs(value) > 0.2 then far = far + 1 end
		end
	end
	-- Four standard deviations of what each of these is for as many numbers that are really independent: 1 of 16000 seeds would be beyond.
	local function near(value, wanted, deviation, what) assert(math.abs(value - wanted) < 4 * deviation, ("%s: %.5f, not %.5f, by %s"):format(what, value, wanted, painter.name)) end
	near(sum / n, 0, 0.1 / math.sqrt(n), "the mean")
	near(squares / n, 0.01, 0.01 * math.sqrt(2 / n), "the variance")
	near(beside / n, 0, 0.01 / math.sqrt(n), "each with the next")
	near(below / n, 0, 0.01 / math.sqrt(n), "each with the one below")
	near(far / n, 0.0455, math.sqrt(0.0455 * 0.9545 / n), "beyond two deviations")
end

local FONT = { content = support.read(support.BUNDLED) }
-- What is wanted is how much of each pixel letters cover: painted 16 times as large, and averaged. Everything may be 0.1 px from where it belongs, which changes what an edge covers by 0.1.
function CHECKS.letters(world, painter)
	local own = require("media.own_painter")(world.tools, memory, support.hb)
	local color = { red = 1, green = 0.5, blue = 0, opacity = 0.8 }
	for _, size in ipairs({ 11, 40.5 }) do
		local text = { is = "text", text = "Ab@%g\\1 AVATAR fi", font = FONT, size_px = size, color = color, left_px = 2.25, baseline_px = 0 }
		local place = frame(0, -math.ceil(size), math.ceil(size * 11), math.ceil(size * 1.4))
		local large = paint(world, own, { is = "framed", picture = text, left_px = 0, top_px = place.top_px, width_px = place.width_px, height_px = place.height_px }, { scale = 16 })
		compare(world, painter, ("letters of %s px"):format(size), { is = "framed", picture = text, left_px = place.left_px, top_px = place.top_px, width_px = place.width_px, height_px = place.height_px }, image_of(place, function(x, y)
			local sum = 0
			for down = 0, 15 do
				for right = 0, 15 do sum = sum + large.values:get(((y * 16 + down) * large.frame.width_px + x * 16 + right) * 4 + 3) end
			end
			return color.red, color.green, color.blue, sum / 256 / 65535
		end), { most = 0.1 * color.opacity })
	end
end
local SQUARES = [[<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 10" width="20" height="10"><rect width="20" height="10" fill="#f00"/><rect x="2.5" y="1" width="10" height="5.25" fill="#00f"/><rect x="15" y="0" width="5" height="10" fill="#0f0" fill-opacity="0.5"/></svg>]]
function CHECKS.drawn_with_SVG(world, painter)
	for _, by in ipairs({ { 1, 1 }, { 4, 4 }, { 2, 6 } }) do
		local function part(from, to, at) return cut(at + 1 - from) - cut(at + 1 - to) end
		compare(world, painter, ("SVG of %dx%d"):format(20 * by[1], 10 * by[2]), { is = "SVG", content = SQUARES, width_px = 20 * by[1], height_px = 10 * by[2] }, image_of(frame(0, 0, 20 * by[1], 10 * by[2]), function(x, y)
			local blue = part(2.5 * by[1], 12.5 * by[1], x) * part(1 * by[2], 6.25 * by[2], y)
			local green = 0.5 * part(15 * by[1], 20 * by[1], x)
			return (1 - blue) * (1 - green), green, blue * (1 - green), 1
		end), { most = 2 / 255 })
	end
end

function CHECKS.stopping(world, painter)
	tools = world.tools
	local running
	local picture = { is = "blurred", picture = { is = "resized", picture = given(PATTERN), width_px = 700, height_px = 500, kernel = "nearest" }, standard_deviation_px = 9, mixing = "sRGB" }
	local result = world.ask(function(told)
		running = painting.paint({ tools = world.tools, memory = memory, painter = painter }, { picture = picture, scale = 1, at_seconds = 0 }, told)
		world.tools.wake(function() running.stop() end, world.tools.now_ms() + 20)
	end)
	support.eq(result.is, "stopped")
	running.stop()
end

function CHECKS.what_needs_no_painter(world, painter)
	local never = { name = "nobody", most_off = 0, why_not = function() return "nobody is asked" end, paint = function() error("nobody is asked") end }
	if painter.name ~= "our own" then return end
	local function same(name, picture, own, at, options)
		support.eq(images.difference(paint(world, never, picture, options), image_of(own, at)).largest, 0, name)
	end
	same("cropped", { is = "framed", picture = given(PATTERN), left_px = 3, top_px = 5, width_px = 10, height_px = 8 }, frame(3, 5, 10, 8), function(x, y) return pattern(x + 3, y + 5) end)
	same("framed larger", { is = "framed", picture = given(OPAQUE), left_px = -2, top_px = 0, width_px = 70, height_px = 48 }, frame(-2, 0, 70, 48), function(x, y)
		if x < 2 or x >= 66 then return 0, 0, 0, 0 end
		return opaque_pattern(x - 2, y)
	end)
	same("moved by whole px", { is = "moved", picture = given(PATTERN), right_px = 2, down_px = -3 }, PATTERN.frame, pattern)
	same("turned right", { is = "turned", picture = given(PATTERN), degrees_clockwise = 90 }, frame(8, -8, 48, 64), function(x, y) return pattern(y, 47 - x) end)
	same("turned left", { is = "turned", picture = given(PATTERN), degrees_clockwise = -90 }, frame(8, -8, 48, 64), function(x, y) return pattern(63 - y, x) end)
	same("on its head", { is = "turned", picture = given(PATTERN), degrees_clockwise = 540 }, PATTERN.frame, function(x, y) return pattern(63 - x, 47 - y) end)
	same("as in a mirror, a part", { is = "flipped", picture = given(PATTERN), exchanged = "left and right" }, frame(10, 3, 20, 20), function(x, y) return pattern(53 - x, y + 3) end, { frame = frame(10, 3, 20, 20) })
	same("upside down", { is = "flipped", picture = given(PATTERN), exchanged = "top and bottom" }, PATTERN.frame, function(x, y) return pattern(x, 47 - y) end)
	same("a color", { is = "framed", picture = { is = "color", color = { red = 1, green = 0.5, blue = 0, opacity = 0.25 } }, left_px = 0, top_px = 0, width_px = 3, height_px = 2 }, frame(0, 0, 3, 2), function() return 1, 0.5, 0, 0.25 end)
	same("each pixel four times", { is = "resized", picture = given(PATTERN), width_px = 128, height_px = 96, kernel = "nearest" }, frame(0, 0, 128, 96), function(x, y) return pattern(math.floor(x / 2), math.floor(y / 2)) end)
	-- One after the other, a jump into one, and nothing after the end. What changes with time is what it is then.
	local green, sequence = { is = "framed", picture = { is = "color", color = { red = 0, green = 1, blue = 0, opacity = 1 } }, left_px = 0, top_px = 0, width_px = 64, height_px = 48 }, nil
	sequence = { is = "sequence", parts = { { picture = given(PATTERN), seconds = 2 }, { picture = green, seconds = 1 } } }
	same("the first", sequence, PATTERN.frame, pattern, { at = 1.99 })
	same("the second", sequence, PATTERN.frame, function() return 0, 1, 0, 1 end, { at = 2 })
	same("after the end", sequence, PATTERN.frame, function() return 0, 0, 0, 0 end, { at = 3 })
	same("backwards", { is = "in time", picture = sequence, from_seconds = 3, speed = -1 }, PATTERN.frame, pattern, { at = 2 })
	local moving = { is = "moving", points = { { at_seconds = 0, value = 0, to_next = "straight" }, { at_seconds = 10, value = 20, to_next = "straight" } } }
	support.eq(paint(world, never, { is = "moved", picture = given(PATTERN), right_px = moving, down_px = 0 }, { at = 4 }).frame.left_px, 8)
	-- Only then, and not at all otherwise.
	local only = pictures.changed_only(given(PATTERN), green, nil, 1, 2)
	same("before", only, PATTERN.frame, pattern, { at = 0.5 })
	same("then", only, PATTERN.frame, function() return 0, 1, 0, 1 end, { at = 1.5 })
	same("after", only, PATTERN.frame, pattern, { at = 2 })
	-- What has no edges can't be painted, and nor can what makes no sense.
	for _, wrong in ipairs({ { is = "color", color = { red = 0, green = 0, blue = 0, opacity = 1 } }, { is = "resized", picture = given(PATTERN), width_px = 0, height_px = 5 }, { is = "sequence", parts = {} },
		{ is = "calculated", pictures = { given(PATTERN) }, red = color_of(2, "red"), green = 0, blue = 0 }, { is = "blurred", picture = given(PATTERN), standard_deviation_px = 0 / 0 } }) do
		support.eq(world.ask(function(told) return painting.paint({ tools = world.tools, memory = memory, painter = painter }, { picture = wrong, scale = 1, at_seconds = 0 }, told) end).is, "failed")
	end
end

if MEASURE then
	for name, check in pairs(CHECKS) do
		CHECKS[name] = function(...)
			measured = {}
			check(...)
			error({ skipped = "measured:\n" .. table.concat(measured, "\n") .. "\n" }, 0)
		end
	end
end

return neighbors.each(support, neighbors.watched(IMPLS, require("media.painting_watched").Painter), CHECKS)
