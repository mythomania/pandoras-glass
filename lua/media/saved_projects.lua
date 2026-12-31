-- Films, pictures and sounds as values, written as text (JSON) to be read and changed later. What is written is how they're made, not what they look like. docs/making.md
--
--   saved.write(film, names) -> text, or nil and why. names: what things that were given are called, as they aren't in the text: picture(source), sound(source), texts(texts), font(font) -> a name
--     that finds them again, or nil. Anything that the caller can find again by it is good, such as the place of a file
--   saved.read(text, things) -> a Film, or nil and why. things: the same the other way round: picture(name), sound(name), texts(name), font(name) -> what it is, or nil
--   A picture or a sound alone is a film with nothing else. A picture that is in it twice is written twice, and painted twice then
--   The text can be from strangers: only values of media.videos come out, that make sense (films.problem_of). How long it takes to paint them nobody checks
local films = require("media.videos")
local formulas = require("media.formulas")
local images = require("media.pixel_buffer")
local json = require("web.json")
local pictures = require("media.images")
local sounds = require("media.sounds")
local values = require("media.animated_values")

local M = {}

--: local Json = json.Json
--: Fields = Map(String, Json)
--: local Picture = pictures.Picture
--: local Sound = sounds.Sound
--: local Formula = formulas.Formula
--: Names = { picture = Function({ pictures.PictureSource }, { Optional(String) }), sound = Function({ sounds.SoundSource }, { Optional(String) }), texts = Function({ films.GivenTexts }, { Optional(String) }), font = Function({ pictures.Font }, { Optional(String) }) }
--: Things = { picture = Function({ String }, { Optional(pictures.PictureSource) }), sound = Function({ String }, { Optional(sounds.SoundSource) }), texts = Function({ String }, { Optional(films.GivenTexts) }), font = Function({ String }, { Optional(pictures.Font) }) }

-- Goes up when something is written that those before would take for something else.
local VERSION = 1
local DEEPEST = 400

-- Writing ---------------------------------------------------------------------

local function object(is, fields)
	--: is(is, String)
	--: is(fields, Fields)
	--: returns(Json)
	fields.is = is
	return { discriminator = "object", fields = fields }
end
local function list_of(all, write)
	--: is(all, List(T))
	--: is(write, Function({ T }, { Json }))
	--: returns(Json)
	local items = {} --: is(items, List(Json))
	for i, one in ipairs(all) do items[i] = write(one) end
	return { discriminator = "list", items = items }
end

local function moving(value)
	--: is(value, values.Moving)
	--: returns(Json)
	return object("moving", { points = list_of(value.points, function(point)
		--: is(point, values.Point)
		return { discriminator = "object", fields = { at_seconds = point.at_seconds, value = point.value, to_next = point.to_next } }
	end) })
end
local function written_value(value)
	--: is(value, values.Value)
	--: returns(Json)
	if type(value) == "number" then return value end
	return moving(value)
end
local function written_color(color)
	--: is(color, images.Color)
	--: returns(Json)
	return { discriminator = "object", fields = { red = color.red, green = color.green, blue = color.blue, opacity = color.opacity } }
end

local function written_formula(formula)
	--: is(formula, Formula)
	--: returns(Json)
	if type(formula) == "number" then return formula
	elseif formula.discriminator == "moving" then return moving(formula)
	elseif formula.discriminator == "color of" then return object("color of", { picture = formula.picture, channel = formula.channel })
	elseif formula.discriminator == "x px" or formula.discriminator == "y px" or formula.discriminator == "seconds" then return object(formula.discriminator, {})
	elseif formula.discriminator == "sum" or formula.discriminator == "product" or formula.discriminator == "least" or formula.discriminator == "greatest" then return object(formula.discriminator, { of = list_of(formula.of, written_formula) })
	elseif formula.discriminator == "difference" or formula.discriminator == "quotient" then return object(formula.discriminator, { a = written_formula(formula.a), b = written_formula(formula.b) })
	elseif formula.discriminator == "power" then return object("power", { base = written_formula(formula.base), exponent = written_formula(formula.exponent) })
	elseif formula.discriminator == "sine" then return object("sine", { of_radians = written_formula(formula.of_radians) })
	else return object("if less", { a = written_formula(formula.a), b = written_formula(formula.b), then_ = written_formula(formula.then_), otherwise = written_formula(formula.otherwise) }) end
end

local function written_picture(picture, names, fail)
	--: is(picture, Picture)
	--: is(names, Names)
	--: is(fail, Function({ String }, {}))
	--: returns(Json)
	local function inside(one)
		--: is(one, Picture)
		--: returns(Json)
		return written_picture(one, names, fail)
	end
	local value, fields = written_value, {}
	--: is(fields, Fields)
	if picture.discriminator == "given" then
		local name = names.picture(picture.source)
		if name then fields.name = name else fail("nobody has a name for one of its pictures") end
		return object("given", fields)
	elseif picture.discriminator == "color" then return object("color", { color = written_color(picture.color) })
	elseif picture.discriminator == "noise" then return object("noise", { seed = picture.seed, mean = picture.mean, standard_deviation = picture.standard_deviation })
	elseif picture.discriminator == "text" then
		local name = names.font(picture.font)
		if name then fields.font = name else fail("nobody has a name for one of its fonts") end
		fields.text, fields.size_px, fields.color, fields.left_px, fields.baseline_px = picture.text, picture.size_px, written_color(picture.color), picture.left_px, picture.baseline_px
		return object("text", fields)
	elseif picture.discriminator == "SVG" then return object("SVG", { content = picture.content, width_px = picture.width_px, height_px = picture.height_px })
	elseif picture.discriminator == "framed" then return object("framed", { picture = inside(picture.picture), left_px = value(picture.left_px), top_px = value(picture.top_px), width_px = value(picture.width_px), height_px = value(picture.height_px) })
	elseif picture.discriminator == "flipped" then return object("flipped", { picture = inside(picture.picture), exchanged = picture.exchanged })
	elseif picture.discriminator == "faded" then return object("faded", { picture = inside(picture.picture), opacity = value(picture.opacity) })
	elseif picture.discriminator == "in time" then return object("in time", { picture = inside(picture.picture), from_seconds = picture.from_seconds, speed = picture.speed })
	elseif picture.discriminator == "sequence" then return object("sequence", { parts = list_of(picture.parts, function(part)
		--: is(part, pictures.Part)
		local own = { picture = inside(part.picture) } --: is(own, Fields)
		if part.seconds then own.seconds = part.seconds end
		return { discriminator = "object", fields = own }
	end) }) end
	-- All others can say how they are mixed.
	if picture.mixing then fields.mixing = picture.mixing end
	if picture.discriminator == "gradient" then
		fields.shape, fields.from_x_px, fields.from_y_px, fields.to_x_px, fields.to_y_px = picture.shape, value(picture.from_x_px), value(picture.from_y_px), value(picture.to_x_px), value(picture.to_y_px)
		fields.stops = list_of(picture.stops, function(stop)
			--: is(stop, pictures.Stop)
			return { discriminator = "object", fields = { at = stop.at, color = written_color(stop.color) } }
		end)
	elseif picture.discriminator == "moved" then fields.picture, fields.right_px, fields.down_px = inside(picture.picture), value(picture.right_px), value(picture.down_px)
	elseif picture.discriminator == "turned" then fields.picture, fields.degrees_clockwise = inside(picture.picture), value(picture.degrees_clockwise)
	elseif picture.discriminator == "resized" then
		fields.picture, fields.width_px, fields.height_px = inside(picture.picture), picture.width_px, picture.height_px
		if picture.kernel then fields.kernel = picture.kernel end
	elseif picture.discriminator == "blurred" then
		fields.picture, fields.standard_deviation_px = inside(picture.picture), value(picture.standard_deviation_px)
		if picture.edges then fields.edges = picture.edges end
	elseif picture.discriminator == "sharpened" then fields.picture, fields.standard_deviation_px, fields.amount = inside(picture.picture), value(picture.standard_deviation_px), value(picture.amount)
	elseif picture.discriminator == "recolored" then fields.picture, fields.brightness, fields.contrast, fields.saturation = inside(picture.picture), value(picture.brightness), value(picture.contrast), value(picture.saturation)
	elseif picture.discriminator == "laid" then
		fields.below, fields.above = inside(picture.below), inside(picture.above)
		if picture.blend then fields.blend = picture.blend end
	elseif picture.discriminator == "mixed" then
		fields.from, fields.to, fields.share = inside(picture.from), inside(picture.to), value(picture.share)
		local mask = picture.mask
		if mask then fields.mask = inside(mask) end
	else
		fields.pictures, fields.red, fields.green, fields.blue = list_of(picture.pictures, inside), written_formula(picture.red), written_formula(picture.green), written_formula(picture.blue)
		local opacity = picture.opacity
		if opacity then fields.opacity = written_formula(opacity) end
	end
	return object(picture.discriminator, fields)
end

local function written_sound(sound, names, fail)
	--: is(sound, Sound)
	--: is(names, Names)
	--: is(fail, Function({ String }, {}))
	--: returns(Json)
	local function inside(one)
		--: is(one, Sound)
		--: returns(Json)
		return written_sound(one, names, fail)
	end
	local fields = {} --: is(fields, Fields)
	if sound.discriminator == "given" then
		local name = names.sound(sound.source)
		if name then fields.name = name else fail("nobody has a name for one of its sounds") end
	elseif sound.discriminator == "silence" then return object("silence", fields)
	elseif sound.discriminator == "tone" then fields.hz = sound.hz
	elseif sound.discriminator == "noise" then fields.seed, fields.standard_deviation = sound.seed, sound.standard_deviation
	elseif sound.discriminator == "louder" then fields.sound, fields.times = inside(sound.sound), written_value(sound.times)
	elseif sound.discriminator == "mixed" then fields.sounds = list_of(sound.sounds, inside)
	elseif sound.discriminator == "filtered" then fields.sound, fields.kept, fields.hz = inside(sound.sound), sound.kept, sound.hz
	elseif sound.discriminator == "in time" then
		fields.sound, fields.from_seconds = inside(sound.sound), sound.from_seconds
		if sound.speed then fields.speed = sound.speed end
	elseif sound.discriminator == "stretched" then fields.sound, fields.speed = inside(sound.sound), sound.speed
	elseif sound.discriminator == "sequence" then fields.parts = list_of(sound.parts, function(part)
		--: is(part, sounds.Part)
		local own = { sound = inside(part.sound) } --: is(own, Fields)
		if part.seconds then own.seconds = part.seconds end
		return { discriminator = "object", fields = own }
	end)
	else
		fields.sound = inside(sound.sound)
		fields.channels = list_of(sound.channels, function(row)
			--: is(row, List(Number))
			return list_of(row, function(one) return one end)
		end)
	end
	return object(sound.discriminator, fields)
end

local function written_texts(texts, names, fail)
	--: is(texts, films.Texts)
	--: is(names, Names)
	--: is(fail, Function({ String }, {}))
	--: returns(Json)
	local fields = {} --: is(fields, Fields)
	if texts.discriminator == "given" then
		local name = names.texts(texts)
		if name then fields.name = name else fail("nobody has a name for one of its subtitles") end
	elseif texts.discriminator == "lines" then fields.lines = list_of(texts.lines, function(line)
		--: is(line, films.Line)
		local own = { at_seconds = line.at_seconds, text = line.text } --: is(own, Fields)
		if line.seconds then own.seconds = line.seconds end
		return { discriminator = "object", fields = own }
	end)
	elseif texts.discriminator == "in time" then fields.texts, fields.from_seconds = written_texts(texts.texts, names, fail), texts.from_seconds
	else fields.parts = list_of(texts.parts, function(part)
		--: is(part, films.TextsPart)
		return { discriminator = "object", fields = { texts = written_texts(part.texts, names, fail), seconds = part.seconds } }
	end) end
	return object(texts.discriminator, fields)
end

function M.write(film, names)
	--: is(film, films.Film)
	--: is(names, Names)
	--: returns(Optional(String), Optional(String))
	local problem = films.problem_of(film)
	local function fail(why)
		--: is(why, String)
		--: returns()
		problem = problem or why
	end
	if problem then return nil, problem end
	local function track(what, own, language, title)
		--: is(what, String)
		--: is(own, Json)
		--: is(language, Optional(String))
		--: is(title, Optional(String))
		--: returns(Json)
		local fields = {} --: is(fields, Fields)
		fields[what] = own
		if language then fields.language = language end
		if title then fields.title = title end
		return { discriminator = "object", fields = fields }
	end
	local about = {} --: is(about, Fields)
	for name, value in pairs(film.about) do about[name] = value end
	local fields = { version = VERSION, seconds = film.seconds, about = { discriminator = "object", fields = about },
		sounds = list_of(film.sounds, function(one) return track("sound", written_sound(one.sound, names, fail), one.language, one.title) end),
		subtitles = list_of(film.subtitles, function(one) return track("texts", written_texts(one.texts, names, fail), one.language, one.title) end),
		chapters = list_of(film.chapters, function(one) return { discriminator = "object", fields = { at_seconds = one.at_seconds, title = one.title } } end) } --: is(fields, Fields)
	local picture, cover = film.picture, film.cover
	if picture then fields.picture = written_picture(picture, names, fail) end
	if cover then fields.cover = written_picture(cover, names, fail) end
	if film.pictures_per_second then fields.pictures_per_second = film.pictures_per_second end
	if problem then return nil, problem end
	return json.serialize(object("film", fields)), nil
end

-- Reading ---------------------------------------------------------------------

-- What's wrong is noted, and something harmless is given instead, so that all goes on; nobody gets that then.
--: Reader = { things = Things, fail = Function({ String }, {}) }

local function fields_of(reader, value)
	--: is(reader, Reader)
	--: is(value, Optional(Json))
	--: returns(Fields)
	if type(value) == "table" and value.discriminator == "object" then return value.fields end
	reader.fail("something is missing")
	local none = {} --: is(none, Fields)
	return none
end
local function items_of(reader, value)
	--: is(reader, Reader)
	--: is(value, Optional(Json))
	--: returns(List(Json))
	if type(value) == "table" and value.discriminator == "list" then return value.items end
	reader.fail("a list is missing")
	local none = {} --: is(none, List(Json))
	return none
end
local function number(reader, value)
	--: is(reader, Reader)
	--: is(value, Optional(Json))
	--: returns(Number)
	if type(value) == "number" then return value end
	reader.fail("a number is missing")
	return 1
end
local function maybe_number(reader, value)
	--: is(reader, Reader)
	--: is(value, Optional(Json))
	--: returns(Optional(Number))
	if value == nil then return nil end
	return number(reader, value)
end
local function text(reader, value)
	--: is(reader, Reader)
	--: is(value, Optional(Json))
	--: returns(String)
	if type(value) == "string" then return value end
	reader.fail("a text is missing")
	return ""
end
local function maybe_text(reader, value)
	--: is(reader, Reader)
	--: is(value, Optional(Json))
	--: returns(Optional(String))
	if value == nil then return nil end
	return text(reader, value)
end
local function word(reader, value)
	--: is(reader, Reader)
	--: is(value, Optional(Json))
	--: returns()
	reader.fail("what is " .. (type(value) == "string" and value or "missing") .. " isn't known here")
end

local function mixing(reader, value)
	--: is(reader, Reader)
	--: is(value, Optional(Json))
	--: returns(Optional(pictures.Mixing))
	if value == nil then return nil elseif value == "light" then return "light" elseif value == "sRGB" then return "sRGB" end
	word(reader, value)
	return nil
end
local function read_moving(reader, fields)
	--: is(reader, Reader)
	--: is(fields, Fields)
	--: returns(values.Moving)
	local points = {} --: is(points, List(values.Point))
	for i, one in ipairs(items_of(reader, fields.points)) do
		local own = fields_of(reader, one)
		local to_next = own.to_next
		local point = { at_seconds = number(reader, own.at_seconds), value = number(reader, own.value), to_next = "held" } --: is(point, values.Point)
		if to_next == "straight" then point.to_next = "straight" elseif to_next == "smooth" then point.to_next = "smooth" elseif to_next ~= "held" then word(reader, to_next) end
		points[i] = point
	end
	return { discriminator = "moving", points = points }
end
local function value_of(reader, value)
	--: is(reader, Reader)
	--: is(value, Optional(Json))
	--: returns(values.Value)
	if type(value) == "number" then return value end
	local fields = fields_of(reader, value)
	if fields.is ~= "moving" then reader.fail("a number is missing") end
	return read_moving(reader, fields)
end
local function color_of(reader, value)
	--: is(reader, Reader)
	--: is(value, Optional(Json))
	--: returns(images.Color)
	local fields = fields_of(reader, value)
	return { red = number(reader, fields.red), green = number(reader, fields.green), blue = number(reader, fields.blue), opacity = number(reader, fields.opacity) }
end

local function formula_of(reader, value)
	--: is(reader, Reader)
	--: is(value, Optional(Json))
	--: returns(Formula)
	if type(value) == "number" then return value end
	local fields = fields_of(reader, value)
	local is = fields.is
	local function part(name)
		--: is(name, String)
		--: returns(Formula)
		return formula_of(reader, fields[name])
	end
	local all = {} --: is(all, List(Formula))
	if is == "sum" or is == "product" or is == "least" or is == "greatest" then for i, one in ipairs(items_of(reader, fields.of)) do all[i] = formula_of(reader, one) end end
	if is == "moving" then return read_moving(reader, fields)
	elseif is == "color of" then
		local channel, own = fields.channel, { discriminator = "color of", picture = number(reader, fields.picture), channel = "red" }
		--: is(own, formulas.ColorOf)
		if channel == "green" then own.channel = "green" elseif channel == "blue" then own.channel = "blue" elseif channel == "opacity" then own.channel = "opacity" elseif channel ~= "red" then word(reader, channel) end
		return own
	elseif is == "x px" then return { discriminator = "x px" }
	elseif is == "y px" then return { discriminator = "y px" }
	elseif is == "seconds" then return { discriminator = "seconds" }
	elseif is == "sum" then return { discriminator = "sum", of = all }
	elseif is == "product" then return { discriminator = "product", of = all }
	elseif is == "least" then return { discriminator = "least", of = all }
	elseif is == "greatest" then return { discriminator = "greatest", of = all }
	elseif is == "difference" then return { discriminator = "difference", a = part("a"), b = part("b") }
	elseif is == "quotient" then return { discriminator = "quotient", a = part("a"), b = part("b") }
	elseif is == "power" then return { discriminator = "power", base = part("base"), exponent = part("exponent") }
	elseif is == "sine" then return { discriminator = "sine", of_radians = part("of_radians") }
	elseif is == "if less" then return { discriminator = "if less", a = part("a"), b = part("b"), then_ = part("then_"), otherwise = part("otherwise") } end
	word(reader, is)
	return 0
end

local function picture_of(reader, json_value)
	--: is(reader, Reader)
	--: is(json_value, Optional(Json))
	--: returns(Picture)
	local fields = fields_of(reader, json_value)
	local is, nothing = fields.is, { discriminator = "color", color = { red = 0, green = 0, blue = 0, opacity = 0 } }
	--: is(nothing, Picture)
	local function n(name)
		--: is(name, String)
		--: returns(Number)
		return number(reader, fields[name])
	end
	local function v(name)
		--: is(name, String)
		--: returns(values.Value)
		return value_of(reader, fields[name])
	end
	local function p(name)
		--: is(name, String)
		--: returns(Picture)
		return picture_of(reader, fields[name])
	end
	local mixed = mixing(reader, fields.mixing)
	if is == "given" then
		local source = reader.things.picture(text(reader, fields.name))
		if source then return { discriminator = "given", source = source } end
		reader.fail("one of its pictures can't be found: " .. text(reader, fields.name))
		return nothing
	elseif is == "color" then return { discriminator = "color", color = color_of(reader, fields.color) }
	elseif is == "gradient" then
		local stops = {} --: is(stops, List(pictures.Stop))
		for i, one in ipairs(items_of(reader, fields.stops)) do
			local own = fields_of(reader, one)
			stops[i] = { at = number(reader, own.at), color = color_of(reader, own.color) }
		end
		local own = { discriminator = "gradient", shape = "linear", from_x_px = v("from_x_px"), from_y_px = v("from_y_px"), to_x_px = v("to_x_px"), to_y_px = v("to_y_px"), stops = stops, mixing = mixed } --: is(own, pictures.Gradient)
		if fields.shape == "radial" then own.shape = "radial" elseif fields.shape ~= "linear" then word(reader, fields.shape) end
		return own
	elseif is == "noise" then return { discriminator = "noise", seed = n("seed"), mean = n("mean"), standard_deviation = n("standard_deviation") }
	elseif is == "text" then
		local font = reader.things.font(text(reader, fields.font))
		if not font then
			reader.fail("one of its fonts can't be found: " .. text(reader, fields.font))
			return nothing
		end
		return { discriminator = "text", text = text(reader, fields.text), font = font, size_px = n("size_px"), color = color_of(reader, fields.color), left_px = n("left_px"), baseline_px = n("baseline_px") }
	elseif is == "SVG" then return { discriminator = "SVG", content = text(reader, fields.content), width_px = n("width_px"), height_px = n("height_px") }
	elseif is == "framed" then return { discriminator = "framed", picture = p("picture"), left_px = v("left_px"), top_px = v("top_px"), width_px = v("width_px"), height_px = v("height_px") }
	elseif is == "moved" then return { discriminator = "moved", picture = p("picture"), right_px = v("right_px"), down_px = v("down_px"), mixing = mixed }
	elseif is == "flipped" then
		local own = { discriminator = "flipped", picture = p("picture"), exchanged = "left and right" } --: is(own, pictures.Flipped)
		if fields.exchanged == "top and bottom" then own.exchanged = "top and bottom" elseif fields.exchanged ~= "left and right" then word(reader, fields.exchanged) end
		return own
	elseif is == "turned" then return { discriminator = "turned", picture = p("picture"), degrees_clockwise = v("degrees_clockwise"), mixing = mixed }
	elseif is == "resized" then
		local kernel, own = fields.kernel, { discriminator = "resized", picture = p("picture"), width_px = n("width_px"), height_px = n("height_px"), kernel = nil, mixing = mixed }
		--: is(own, pictures.Resized)
		if kernel == "lanczos3" then own.kernel = "lanczos3" elseif kernel == "triangle" then own.kernel = "triangle" elseif kernel == "nearest" then own.kernel = "nearest" elseif kernel ~= nil then word(reader, kernel) end
		return own
	elseif is == "blurred" then
		local edges, own = fields.edges, { discriminator = "blurred", picture = p("picture"), standard_deviation_px = v("standard_deviation_px"), edges = nil, mixing = mixed }
		--: is(own, pictures.Blurred)
		if edges == "go on" then own.edges = "go on" elseif edges == "transparent" then own.edges = "transparent" elseif edges ~= nil then word(reader, edges) end
		return own
	elseif is == "sharpened" then return { discriminator = "sharpened", picture = p("picture"), standard_deviation_px = v("standard_deviation_px"), amount = v("amount"), mixing = mixed }
	elseif is == "recolored" then return { discriminator = "recolored", picture = p("picture"), brightness = v("brightness"), contrast = v("contrast"), saturation = v("saturation"), mixing = mixed }
	elseif is == "faded" then return { discriminator = "faded", picture = p("picture"), opacity = v("opacity") }
	elseif is == "in time" then return { discriminator = "in time", picture = p("picture"), from_seconds = n("from_seconds"), speed = n("speed") }
	elseif is == "laid" then
		local blend, own = fields.blend, { discriminator = "laid", below = p("below"), above = p("above"), blend = nil, mixing = mixed }
		--: is(own, pictures.Laid)
		if blend == "normal" then own.blend = "normal" elseif blend == "multiply" then own.blend = "multiply" elseif blend == "screen" then own.blend = "screen" elseif blend == "add" then own.blend = "add" elseif blend ~= nil then word(reader, blend) end
		return own
	elseif is == "mixed" then
		local own = { discriminator = "mixed", from = p("from"), to = p("to"), share = v("share"), mask = nil, mixing = mixed } --: is(own, pictures.Mixed)
		if fields.mask ~= nil then own.mask = p("mask") end
		return own
	elseif is == "sequence" then
		local parts = {} --: is(parts, List(pictures.Part))
		for i, one in ipairs(items_of(reader, fields.parts)) do
			local own = fields_of(reader, one)
			parts[i] = { picture = picture_of(reader, own.picture), seconds = maybe_number(reader, own.seconds) }
		end
		return { discriminator = "sequence", parts = parts }
	elseif is == "calculated" then
		local all = {} --: is(all, List(Picture))
		for i, one in ipairs(items_of(reader, fields.pictures)) do all[i] = picture_of(reader, one) end
		local own = { discriminator = "calculated", pictures = all, red = formula_of(reader, fields.red), green = formula_of(reader, fields.green), blue = formula_of(reader, fields.blue), opacity = nil, mixing = mixed } --: is(own, pictures.Calculated)
		if fields.opacity ~= nil then own.opacity = formula_of(reader, fields.opacity) end
		return own
	end
	word(reader, is)
	return nothing
end

local function sound_of(reader, json_value)
	--: is(reader, Reader)
	--: is(json_value, Optional(Json))
	--: returns(Sound)
	local fields = fields_of(reader, json_value)
	local is, nothing = fields.is, { discriminator = "silence" }
	--: is(nothing, Sound)
	local function s()
		--: returns(Sound)
		return sound_of(reader, fields.sound)
	end
	if is == "given" then
		local source = reader.things.sound(text(reader, fields.name))
		if source then return { discriminator = "given", source = source } end
		reader.fail("one of its sounds can't be found: " .. text(reader, fields.name))
		return nothing
	elseif is == "silence" then return nothing
	elseif is == "tone" then return { discriminator = "tone", hz = number(reader, fields.hz) }
	elseif is == "noise" then return { discriminator = "noise", seed = number(reader, fields.seed), standard_deviation = number(reader, fields.standard_deviation) }
	elseif is == "louder" then return { discriminator = "louder", sound = s(), times = value_of(reader, fields.times) }
	elseif is == "mixed" then
		local all = {} --: is(all, List(Sound))
		for i, one in ipairs(items_of(reader, fields.sounds)) do all[i] = sound_of(reader, one) end
		return { discriminator = "mixed", sounds = all }
	elseif is == "filtered" then
		local own = { discriminator = "filtered", sound = s(), kept = "lower", hz = number(reader, fields.hz) } --: is(own, sounds.Filtered)
		if fields.kept == "higher" then own.kept = "higher" elseif fields.kept ~= "lower" then word(reader, fields.kept) end
		return own
	elseif is == "in time" then return { discriminator = "in time", sound = s(), from_seconds = number(reader, fields.from_seconds), speed = maybe_number(reader, fields.speed) }
	elseif is == "stretched" then return { discriminator = "stretched", sound = s(), speed = number(reader, fields.speed) }
	elseif is == "sequence" then
		local parts = {} --: is(parts, List(sounds.Part))
		for i, one in ipairs(items_of(reader, fields.parts)) do
			local own = fields_of(reader, one)
			parts[i] = { sound = sound_of(reader, own.sound), seconds = maybe_number(reader, own.seconds) }
		end
		return { discriminator = "sequence", parts = parts }
	elseif is == "rearranged" then
		local rows = {} --: is(rows, List(List(Number)))
		for i, one in ipairs(items_of(reader, fields.channels)) do
			local row = {} --: is(row, List(Number))
			for k, share in ipairs(items_of(reader, one)) do row[k] = number(reader, share) end
			rows[i] = row
		end
		return { discriminator = "rearranged", sound = s(), channels = rows }
	end
	word(reader, is)
	return nothing
end

local function texts_of(reader, json_value)
	--: is(reader, Reader)
	--: is(json_value, Optional(Json))
	--: returns(films.Texts)
	local fields = fields_of(reader, json_value)
	local is, lines = fields.is, {}
	--: is(lines, List(films.Line))
	if is == "given" then
		local own = reader.things.texts(text(reader, fields.name))
		if own then return own end
		reader.fail("one of its subtitles can't be found: " .. text(reader, fields.name))
	elseif is == "lines" then
		for i, one in ipairs(items_of(reader, fields.lines)) do
			local own = fields_of(reader, one)
			lines[i] = { at_seconds = number(reader, own.at_seconds), seconds = maybe_number(reader, own.seconds), text = text(reader, own.text) }
		end
	elseif is == "in time" then return { discriminator = "in time", texts = texts_of(reader, fields.texts), from_seconds = number(reader, fields.from_seconds) }
	elseif is == "sequence" then
		local parts = {} --: is(parts, List(films.TextsPart))
		for i, one in ipairs(items_of(reader, fields.parts)) do
			local own = fields_of(reader, one)
			parts[i] = { texts = texts_of(reader, own.texts), seconds = number(reader, own.seconds) }
		end
		return { discriminator = "sequence", parts = parts }
	else word(reader, is) end
	return { discriminator = "lines", lines = lines }
end

function M.read(content, things)
	--: is(content, String)
	--: is(things, Things)
	--: returns(Optional(films.Film), Optional(String))
	if not json.is_utf8(content) then return nil, "this isn't text" end
	local value, why = json.parse(content, DEEPEST)
	if value == nil then return nil, why end
	local problem = nil
	--: is(problem, Optional(String))
	local reader = { things = things, fail = function(what) problem = problem or what end } --: is(reader, Reader)
	local fields = fields_of(reader, value)
	if fields.is ~= "film" then return nil, "this is no film" end
	if fields.version ~= VERSION then return nil, "this was written by a later version" end
	local film = { seconds = number(reader, fields.seconds), picture = nil, pictures_per_second = maybe_number(reader, fields.pictures_per_second), sounds = {}, subtitles = {}, chapters = {}, about = {}, cover = nil } --: is(film, films.Film)
	if fields.picture ~= nil then film.picture = picture_of(reader, fields.picture) end
	if fields.cover ~= nil then film.cover = picture_of(reader, fields.cover) end
	for i, one in ipairs(items_of(reader, fields.sounds)) do
		local own = fields_of(reader, one)
		film.sounds[i] = { sound = sound_of(reader, own.sound), language = maybe_text(reader, own.language), title = maybe_text(reader, own.title) }
	end
	for i, one in ipairs(items_of(reader, fields.subtitles)) do
		local own = fields_of(reader, one)
		film.subtitles[i] = { texts = texts_of(reader, own.texts), language = maybe_text(reader, own.language), title = maybe_text(reader, own.title) }
	end
	for i, one in ipairs(items_of(reader, fields.chapters)) do
		local own = fields_of(reader, one)
		film.chapters[i] = { at_seconds = number(reader, own.at_seconds), title = text(reader, own.title) }
	end
	for name, one in pairs(fields_of(reader, fields.about)) do film.about[name] = text(reader, one) end
	problem = problem or films.problem_of(film)
	if problem then return nil, problem end
	return film, nil
end

return M
