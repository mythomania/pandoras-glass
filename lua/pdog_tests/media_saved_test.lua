-- Films, pictures and sounds written as text and read again.
local saved = require("media.saved_projects")
local support = ...
local eq = support.eq

local T = {}

-- Whether both have the same in them. What was given has to be the very same.
local function same(a, b, where)
	if type(a) ~= "table" or type(b) ~= "table" or a.read_image or a.read_samples or a.read_lines then
		if a ~= b then error(("%s: %s and not %s"):format(where, tostring(a), tostring(b)), 0) end
		return
	end
	for name, value in pairs(a) do same(value, b[name], where .. "." .. tostring(name)) end
	for name in pairs(b) do if a[name] == nil then error(where .. "." .. tostring(name) .. " is new", 0) end end
end

local function read() return { stop = function() end } end
local GIVEN = { image = { width_px = 4, height_px = 4, read_image = read }, sound = { channels = 2, samples_per_second = 8000, duration_seconds = 5, read_samples = read }, subtitles = { discriminator = "source", read_lines = read }, font = { content = "a font" } }
local function names_of(given)
	local names, things = {}, {}
	for what, thing in pairs(given) do
		names["get_" .. what .. "_name"] = function(one) return one == thing and "the " .. what or nil end
		things["find_" .. what] = function(name) return name == "the " .. what and thing or nil end
	end
	return names, things
end
local NAMES, THINGS = names_of(GIVEN)

local MOVING = { discriminator = "keyframes", keyframes = { { at_seconds = 0, value = 0.1, interpolation = "linear" }, { at_seconds = 1, value = 0.30000000000000004, interpolation = "smoothstep" }, { at_seconds = 2, value = 1, interpolation = "hold" } } }
local RED = { red = 1, green = 0, blue = 0.25, opacity = 0.5 }
local PLAIN = { discriminator = "color", color = RED }
local FRAMED = { discriminator = "cropped", input = PLAIN, left_px = 0, top_px = MOVING, width_px = 10, height_px = 5 }
-- One of each, with and without what can be left out.
local PICTURES = { { discriminator = "source", source = GIVEN.image }, PLAIN, FRAMED,
	{ discriminator = "gradient", shape = "linear", start_x_px = 0, start_y_px = MOVING, end_x_px = 5, end_y_px = 1, stops = { { offset = 0, color = RED }, { offset = 1, color = RED } } }, { discriminator = "gradient", shape = "radial", start_x_px = 0, start_y_px = 1, end_x_px = 5, end_y_px = 1, stops = { { offset = 0, color = RED }, { offset = 1, color = RED } }, mixing_space = "sRGB" },
	{ discriminator = "noise", seed = 7, mean = 0.5, standard_deviation = 0.1 }, { discriminator = "text", text = "\195\164 \"\\", font = GIVEN.font, size_px = 12, color = RED, left_px = 1, baseline_px = 9 }, { discriminator = "SVG", content = "<svg/>", width_px = 3, height_px = 4 },
	{ discriminator = "translated", input = FRAMED, x_offset_px = 1.5, y_offset_px = MOVING, mixing_space = "linear" }, { discriminator = "flipped", input = FRAMED, direction = "horizontal" }, { discriminator = "flipped", input = FRAMED, direction = "vertical" }, { discriminator = "rotated", input = FRAMED, degrees_clockwise = 12 },
	{ discriminator = "resized", input = FRAMED, width_px = 5, height_px = 5 }, { discriminator = "resized", input = FRAMED, width_px = 5, height_px = 5, kernel = "lanczos3", mixing_space = "sRGB" }, { discriminator = "resized", input = FRAMED, width_px = 5, height_px = 5, kernel = "triangle" }, { discriminator = "resized", input = FRAMED, width_px = 5, height_px = 5, kernel = "nearest" },
	{ discriminator = "blurred", input = FRAMED, standard_deviation_px = 4 }, { discriminator = "blurred", input = FRAMED, standard_deviation_px = 4, edge_mode = "extend" }, { discriminator = "blurred", input = FRAMED, standard_deviation_px = 4, edge_mode = "transparent" }, { discriminator = "sharpened", input = FRAMED, standard_deviation_px = 4, amount = 0.5 },
	{ discriminator = "color adjusted", input = FRAMED, brightness = 1, contrast = 2, saturation = MOVING }, { discriminator = "translucent", input = FRAMED, opacity_factor = MOVING }, { discriminator = "retimed", input = FRAMED, start_seconds = 1, speed = -1 },
	{ discriminator = "overlaid", below = FRAMED, above = PLAIN }, { discriminator = "overlaid", below = FRAMED, above = PLAIN, blend_mode = "normal" }, { discriminator = "overlaid", below = FRAMED, above = PLAIN, blend_mode = "multiply" }, { discriminator = "overlaid", below = FRAMED, above = PLAIN, blend_mode = "screen" }, { discriminator = "overlaid", below = FRAMED, above = PLAIN, blend_mode = "add" },
	{ discriminator = "mixed", from = FRAMED, to = PLAIN, share = MOVING }, { discriminator = "mixed", from = FRAMED, to = PLAIN, share = 0.5, mask = PLAIN },
	{ discriminator = "calculated", inputs = { FRAMED, PLAIN }, red = { discriminator = "sum", operands = { { discriminator = "channel", input_number = 1, channel = "red" }, { discriminator = "x px" }, MOVING } }, green = { discriminator = "if less", left = { discriminator = "y px" }, right = 3, value_if_less = { discriminator = "sine", angle_radians = { discriminator = "seconds" } }, value_otherwise = { discriminator = "power", base = 2, exponent = 0.5 } },
		blue = { discriminator = "difference", minuend = { discriminator = "quotient", dividend = 1, divisor = 2 }, subtrahend = { discriminator = "product", operands = { 1, { discriminator = "channel", input_number = 2, channel = "opacity" } } } } },
	{ discriminator = "calculated", inputs = { FRAMED }, red = { discriminator = "minimum", operands = { 1, 2 } }, green = { discriminator = "maximum", operands = { 1, 2 } }, blue = { discriminator = "channel", input_number = 1, channel = "blue" }, opacity = { discriminator = "channel", input_number = 1, channel = "green" } } }
local TONE = { discriminator = "tone", frequency_hz = 440.5 }
local SOUNDS = { { discriminator = "source", source = GIVEN.sound }, { discriminator = "silence" }, TONE, { discriminator = "noise", seed = 1, standard_deviation = 0.1 }, { discriminator = "amplified", input = TONE, gain = MOVING }, { discriminator = "mixed", inputs = { TONE, TONE } }, { discriminator = "filtered", input = TONE, filter_type = "low-pass", cutoff_hz = 100 }, { discriminator = "filtered", input = TONE, filter_type = "high-pass", cutoff_hz = 100 },
	{ discriminator = "retimed", input = TONE, start_seconds = 1, speed = 1 }, { discriminator = "retimed", input = TONE, start_seconds = 1, speed = 2 }, { discriminator = "time-stretched", input = TONE, speed = 0.5 }, { discriminator = "sequence", parts = { { input = TONE, duration_seconds = 1 }, { input = TONE } } }, { discriminator = "channels mapped", input = TONE, channel_gains = { { 1 }, { 0.5 } } } }

local function film_of()
	local film = { duration_seconds = 100 / 3, frames_per_second = 24000 / 1001, image = { discriminator = "sequence", parts = {} }, cover_image = FRAMED, sound_tracks = {}, chapters = { { start_seconds = 0, title = "A" } }, metadata_tags = { title = "T\195\188r", comment = "" },
		subtitle_tracks = { { subtitles = { discriminator = "lines", lines = { { start_seconds = 1, duration_seconds = 2, text = "a" }, { start_seconds = 4, text = "b\nc" } } }, language = "deu", title = "x" }, { subtitles = { discriminator = "sequence", parts = { { duration_seconds = 4, input = { discriminator = "retimed", start_seconds = 2, input = GIVEN.subtitles } } } } } } }
	for i, one in ipairs(PICTURES) do film.image.parts[i] = { input = one, duration_seconds = 1 } end
	for i, one in ipairs(SOUNDS) do film.sound_tracks[i] = { sound = one, language = i == 1 and "eng" or nil } end
	return film
end

function T.nothing_is_lost()
	local film = film_of()
	local text = assert(saved.serialize_project(film, NAMES))
	local read_again = assert(saved.parse_project(text, THINGS))
	same(film, read_again, "film")
	eq(read_again.image.parts[1].input.source, GIVEN.image)
	eq(saved.serialize_project(read_again, NAMES), text)
end
-- What each operation is, is written in media.images and media.sounds: none was forgotten above.
function T.every_operation_is_there()
	for path, all in pairs({ ["images"] = PICTURES, ["sounds"] = SOUNDS }) do
		local there = { sequence = true }
		for _, one in ipairs(all) do there[one.discriminator] = true end
		local count = 0
		for is in support.read(support.root .. "/lua/media/" .. path .. ".lua"):gmatch('\n%-%-: %u%w+ = { discriminator = "([^"]+)"') do
			count = count + 1
			assert(there[is], path .. ": " .. is)
		end
		assert(count > 9, count)
	end
end
function T.names_are_needed()
	local names, things = {}, {}
	for what in pairs(GIVEN) do names["get_" .. what .. "_name"], things["find_" .. what] = function() end, function() end end
	for _, film in ipairs({ { image = PICTURES[1] }, { sound_tracks = { { sound = SOUNDS[1] } } }, { subtitle_tracks = { { subtitles = GIVEN.subtitles } } }, { image = { discriminator = "cropped", input = PICTURES[7], left_px = 0, top_px = 0, width_px = 9, height_px = 9 } } }) do
		film.duration_seconds, film.sound_tracks, film.subtitle_tracks, film.chapters, film.metadata_tags = 1, film.sound_tracks or {}, film.subtitle_tracks or {}, {}, {}
		local text, why = saved.serialize_project(film, names)
		eq(text, nil)
		assert(why:find("nobody has a name", 1, true), why)
		local again
		again, why = saved.parse_project(assert(saved.serialize_project(film, NAMES)), things)
		eq(again, nil)
		assert(why:find("can't be found: the ", 1, true), why)
	end
end
function T.what_makes_no_sense_is_refused()
	local text = assert(saved.serialize_project(film_of(), NAMES))
	local function refused(broken) eq((saved.parse_project(broken, THINGS)), nil, broken:sub(1, 80)) end
	refused("") refused("[]") refused("{}") refused('{"is":"film"}') refused(text:sub(1, -2)) refused("\255")
	refused((text:gsub('"version":1', '"version":2')))
	refused((text:gsub('"is":"blurred"', '"is":"burned"')))
	refused((text:gsub('"kept":"lower"', '"kept":"middle"')))
	refused((text:gsub('"edges":"go on"', '"edges":"stop"')))
	refused((text:gsub('"to_next":"held"', '"to_next":1')))
	refused((text:gsub('"speed":0.5', '"speed":0')))
	refused((text:gsub('"hz":440.5', '"hz":"440.5"')))
	-- Each value once left out, or something else instead: never an error, and never a film with a hole.
	local count, at = 0, 1
	while true do
		local from, to = text:find('"[%w_]+":[%d"][^,{}%[%]]*', at)
		if not from then break end
		count, at = count + 1, to + 1
		if count % 7 == 0 then
			local film = saved.parse_project(text:sub(1, from - 1) .. '"nothing":null' .. text:sub(to + 1), THINGS)
			if film then assert(saved.serialize_project(film, NAMES)) end
		end
	end
	assert(count > 200, count)
end
return T
