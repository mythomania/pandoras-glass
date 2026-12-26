-- Films, pictures and sounds written as text and read again.
local results = require("results")
local saved = require("media.saved")
local support = ...
local eq = support.eq

local T = {}

-- Whether both have the same in them. What was given has to be the very same.
local function same(a, b, where)
	if type(a) ~= "table" or type(b) ~= "table" or a.read or b.read then
		if a ~= b then error(("%s: %s and not %s"):format(where, tostring(a), tostring(b)), 0) end
		return
	end
	for name, value in pairs(a) do same(value, b[name], where .. "." .. tostring(name)) end
	for name in pairs(b) do if a[name] == nil then error(where .. "." .. tostring(name) .. " is new", 0) end end
end

local function read() return { stop = function() end } end
local GIVEN = { picture = { width_px = 4, height_px = 4, read = read }, sound = { channels = 2, samples_per_second = 8000, seconds = 5, read = read }, texts = { is = "given", read = read }, font = { content = "a font" } }
local function names_of(given)
	local names, things = {}, {}
	for what, thing in pairs(given) do
		names[what] = function(one) return one == thing and "the " .. what or nil end
		things[what] = function(name) return name == "the " .. what and thing or nil end
	end
	return names, things
end
local NAMES, THINGS = names_of(GIVEN)

local MOVING = { is = "moving", points = { { at_seconds = 0, value = 0.1, to_next = "straight" }, { at_seconds = 1, value = 0.30000000000000004, to_next = "smooth" }, { at_seconds = 2, value = 1, to_next = "held" } } }
local RED = { red = 1, green = 0, blue = 0.25, opacity = 0.5 }
local PLAIN = { is = "color", color = RED }
local FRAMED = { is = "framed", picture = PLAIN, left_px = 0, top_px = MOVING, width_px = 10, height_px = 5 }
-- One of each, with and without what can be left out.
local PICTURES = { { is = "given", source = GIVEN.picture }, PLAIN, FRAMED,
	{ is = "gradient", shape = "linear", from_x_px = 0, from_y_px = MOVING, to_x_px = 5, to_y_px = 1, stops = { { at = 0, color = RED }, { at = 1, color = RED } } }, { is = "gradient", shape = "radial", from_x_px = 0, from_y_px = 1, to_x_px = 5, to_y_px = 1, stops = { { at = 0, color = RED }, { at = 1, color = RED } }, mixing = "sRGB" },
	{ is = "noise", seed = 7, mean = 0.5, standard_deviation = 0.1 }, { is = "text", text = "\195\164 \"\\", font = GIVEN.font, size_px = 12, color = RED, left_px = 1, baseline_px = 9 }, { is = "SVG", content = "<svg/>", width_px = 3, height_px = 4 },
	{ is = "moved", picture = FRAMED, right_px = 1.5, down_px = MOVING, mixing = "light" }, { is = "flipped", picture = FRAMED, exchanged = "left and right" }, { is = "flipped", picture = FRAMED, exchanged = "top and bottom" }, { is = "turned", picture = FRAMED, degrees_clockwise = 12 },
	{ is = "resized", picture = FRAMED, width_px = 5, height_px = 5 }, { is = "resized", picture = FRAMED, width_px = 5, height_px = 5, kernel = "lanczos3", mixing = "sRGB" }, { is = "resized", picture = FRAMED, width_px = 5, height_px = 5, kernel = "triangle" }, { is = "resized", picture = FRAMED, width_px = 5, height_px = 5, kernel = "nearest" },
	{ is = "blurred", picture = FRAMED, standard_deviation_px = 4 }, { is = "blurred", picture = FRAMED, standard_deviation_px = 4, edges = "go on" }, { is = "blurred", picture = FRAMED, standard_deviation_px = 4, edges = "transparent" }, { is = "sharpened", picture = FRAMED, standard_deviation_px = 4, amount = 0.5 },
	{ is = "recolored", picture = FRAMED, brightness = 1, contrast = 2, saturation = MOVING }, { is = "faded", picture = FRAMED, opacity = MOVING }, { is = "in time", picture = FRAMED, from_seconds = 1, speed = -1 },
	{ is = "laid", below = FRAMED, above = PLAIN }, { is = "laid", below = FRAMED, above = PLAIN, blend = "normal" }, { is = "laid", below = FRAMED, above = PLAIN, blend = "multiply" }, { is = "laid", below = FRAMED, above = PLAIN, blend = "screen" }, { is = "laid", below = FRAMED, above = PLAIN, blend = "add" },
	{ is = "mixed", from = FRAMED, to = PLAIN, share = MOVING }, { is = "mixed", from = FRAMED, to = PLAIN, share = 0.5, mask = PLAIN },
	{ is = "calculated", pictures = { FRAMED, PLAIN }, red = { is = "sum", of = { { is = "color of", picture = 1, channel = "red" }, { is = "x px" }, MOVING } }, green = { is = "if less", a = { is = "y px" }, b = 3, then_ = { is = "sine", of_radians = { is = "seconds" } }, otherwise = { is = "power", base = 2, exponent = 0.5 } },
		blue = { is = "difference", a = { is = "quotient", a = 1, b = 2 }, b = { is = "product", of = { 1, { is = "color of", picture = 2, channel = "opacity" } } } } },
	{ is = "calculated", pictures = { FRAMED }, red = { is = "least", of = { 1, 2 } }, green = { is = "greatest", of = { 1, 2 } }, blue = { is = "color of", picture = 1, channel = "blue" }, opacity = { is = "color of", picture = 1, channel = "green" } } }
local TONE = { is = "tone", hz = 440.5 }
local SOUNDS = { { is = "given", source = GIVEN.sound }, { is = "silence" }, TONE, { is = "noise", seed = 1, standard_deviation = 0.1 }, { is = "louder", sound = TONE, times = MOVING }, { is = "mixed", sounds = { TONE, TONE } }, { is = "filtered", sound = TONE, kept = "lower", hz = 100 }, { is = "filtered", sound = TONE, kept = "higher", hz = 100 },
	{ is = "in time", sound = TONE, from_seconds = 1 }, { is = "in time", sound = TONE, from_seconds = 1, speed = 2 }, { is = "stretched", sound = TONE, speed = 0.5 }, { is = "sequence", parts = { { sound = TONE, seconds = 1 }, { sound = TONE } } }, { is = "rearranged", sound = TONE, channels = { { 1 }, { 0.5 } } } }

local function film_of()
	local film = { seconds = 100 / 3, pictures_per_second = 24000 / 1001, picture = { is = "sequence", parts = {} }, cover = FRAMED, sounds = {}, chapters = { { at_seconds = 0, title = "A" } }, about = { title = "T\195\188r", comment = "" },
		subtitles = { { texts = { is = "lines", lines = { { at_seconds = 1, seconds = 2, text = "a" }, { at_seconds = 4, text = "b\nc" } } }, language = "deu", title = "x" }, { texts = { is = "sequence", parts = { { seconds = 4, texts = { is = "in time", from_seconds = 2, texts = GIVEN.texts } } } } } } }
	for i, one in ipairs(PICTURES) do film.picture.parts[i] = { picture = one, seconds = 1 } end
	for i, one in ipairs(SOUNDS) do film.sounds[i] = { sound = one, language = i == 1 and "eng" or nil } end
	return film
end

function T.nothing_is_lost()
	local film = film_of()
	local text = assert(saved.write(film, NAMES))
	local read_again = assert(saved.read(text, THINGS))
	same(film, read_again, "film")
	eq(read_again.picture.parts[1].picture.source, GIVEN.picture)
	eq(saved.write(read_again, NAMES), text)
end
-- What each operation is, is written in media.pictures and media.sounds: none was forgotten above.
function T.every_operation_is_there()
	for path, all in pairs({ ["pictures"] = PICTURES, ["sounds"] = SOUNDS }) do
		local there = { sequence = true }
		for _, one in ipairs(all) do there[one.is] = true end
		local count = 0
		for is in support.read(support.root .. "/lua/media/" .. path .. ".lua"):gmatch('\n%-%-: %u%w+ = { is = "([^"]+)"') do
			count = count + 1
			assert(there[is], path .. ": " .. is)
		end
		assert(count > 9, count)
	end
end
function T.names_are_needed()
	local names, things = {}, {}
	for what in pairs(GIVEN) do names[what], things[what] = function() end, function() end end
	for _, film in ipairs({ { picture = PICTURES[1] }, { sounds = { { sound = SOUNDS[1] } } }, { subtitles = { { texts = GIVEN.texts } } }, { picture = { is = "framed", picture = PICTURES[7], left_px = 0, top_px = 0, width_px = 9, height_px = 9 } } }) do
		film.seconds, film.sounds, film.subtitles, film.chapters, film.about = 1, film.sounds or {}, film.subtitles or {}, {}, {}
		local text, why = saved.write(film, names)
		eq(text, nil)
		assert(why:find("nobody has a name", 1, true), why)
		local again
		again, why = saved.read(assert(saved.write(film, NAMES)), things)
		eq(again, nil)
		assert(why:find("can't be found: the ", 1, true), why)
	end
end
function T.what_makes_no_sense_is_refused()
	local text = assert(saved.write(film_of(), NAMES))
	local function refused(broken) eq((saved.read(broken, THINGS)), nil, broken:sub(1, 80)) end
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
			local film = saved.read(text:sub(1, from - 1) .. '"nothing":null' .. text:sub(to + 1), THINGS)
			if film then assert(saved.write(film, NAMES)) end
		end
	end
	assert(count > 200, count)
end
return T
