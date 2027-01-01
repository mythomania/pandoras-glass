-- Saves video compositions as JSON and reads them again. It contains the operations, not the rendered result. docs/making.md
--
-- The names in the JSON are part of the file format. They stay as they are when names in the code change.
local videos = require("media.videos")
local formulas = require("media.formulas")
local pixel_buffer = require("media.pixel_buffer")
local json = require("web.json")
local images = require("media.images")
local sounds = require("media.sounds")
local animated_values = require("media.animated_values")

local M = {}

--: local Json = json.Json
--: Fields = Map(String, Json)
--: local ImageComposition = images.ImageComposition
--: local SoundComposition = sounds.SoundComposition
--: local Formula = formulas.Formula
-- Return a name by which SourceFinders finds the source again, such as its path, or nil if it can't be saved.
--: SourceNames = { get_image_name = Function({ images.MediaImageSource }, { Optional(String) }), get_sound_name = Function({ sounds.SoundSource }, { Optional(String) }), get_subtitles_name = Function({ videos.SubtitleSource }, { Optional(String) }), get_font_name = Function({ images.FontContent }, { Optional(String) }) }
-- Return the source with this name, or nil if there is none.
--: SourceFinders = { find_image = Function({ String }, { Optional(images.MediaImageSource) }), find_sound = Function({ String }, { Optional(sounds.SoundSource) }), find_subtitles = Function({ String }, { Optional(videos.SubtitleSource) }), find_font = Function({ String }, { Optional(images.FontContent) }) }

-- Increase it when something is written that earlier versions would misunderstand.
local FORMAT_VERSION = 1
local MAX_JSON_DEPTH = 400

-- Writing ---------------------------------------------------------------------

-- The words in the file that differ from the names in the code.
local SAVED_NAMES = {
	source = "given", keyframes = "moving", channel = "color of", minimum = "least", maximum = "greatest", cropped = "framed", translated = "moved", rotated = "turned", ["color adjusted"] = "recolored", translucent = "faded",
	retimed = "in time", overlaid = "laid", amplified = "louder", ["time-stretched"] = "stretched", ["channels mapped"] = "rearranged", horizontal = "left and right", vertical = "top and bottom", extend = "go on",
	["low-pass"] = "lower", ["high-pass"] = "higher",
} --: is(SAVED_NAMES, Map(String, String))
local SAVED_INTERPOLATIONS = { linear = "straight", smoothstep = "smooth", hold = "held" } --: is(SAVED_INTERPOLATIONS, Map(String, String))
local function get_saved_name(name)
	--: is(name, String)
	--: returns(String)
	return SAVED_NAMES[name] or name
end

local function create_object(saved_name, fields)
	--: is(saved_name, String)
	--: is(fields, Fields)
	--: returns(Json)
	fields.is = saved_name
	return { discriminator = "object", fields = fields }
end
local function create_list(values, serialize_item)
	--: is(values, List(T))
	--: is(serialize_item, Function({ T }, { Json }))
	--: returns(Json)
	local items = {} --: is(items, List(Json))
	for i, value in ipairs(values) do items[i] = serialize_item(value) end
	return { discriminator = "list", items = items }
end

local function serialize_keyframes(value)
	--: is(value, animated_values.KeyframeAnimation)
	--: returns(Json)
	return create_object("moving", { points = create_list(value.keyframes, function(keyframe)
		--: is(keyframe, animated_values.Keyframe)
		return { discriminator = "object", fields = { at_seconds = keyframe.at_seconds, value = keyframe.value, to_next = SAVED_INTERPOLATIONS[keyframe.interpolation] } }
	end) })
end
local function serialize_number(value)
	--: is(value, animated_values.AnimatedNumber)
	--: returns(Json)
	if type(value) == "number" then return value end
	return serialize_keyframes(value)
end
local function serialize_color(color)
	--: is(color, pixel_buffer.RgbaColor)
	--: returns(Json)
	return { discriminator = "object", fields = { red = color.red, green = color.green, blue = color.blue, opacity = color.opacity } }
end

local function serialize_formula(formula)
	--: is(formula, Formula)
	--: returns(Json)
	if type(formula) == "number" then return formula
	elseif formula.discriminator == "keyframes" then return serialize_keyframes(formula)
	elseif formula.discriminator == "channel" then return create_object("color of", { picture = formula.input_number, channel = formula.channel })
	elseif formula.discriminator == "x px" or formula.discriminator == "y px" or formula.discriminator == "seconds" then return create_object(get_saved_name(formula.discriminator), {})
	elseif formula.discriminator == "sum" or formula.discriminator == "product" or formula.discriminator == "minimum" or formula.discriminator == "maximum" then return create_object(get_saved_name(formula.discriminator), { of = create_list(formula.operands, serialize_formula) })
	elseif formula.discriminator == "difference" then return create_object("difference", { a = serialize_formula(formula.minuend), b = serialize_formula(formula.subtrahend) })
	elseif formula.discriminator == "quotient" then return create_object("quotient", { a = serialize_formula(formula.dividend), b = serialize_formula(formula.divisor) })
	elseif formula.discriminator == "power" then return create_object("power", { base = serialize_formula(formula.base), exponent = serialize_formula(formula.exponent) })
	elseif formula.discriminator == "sine" then return create_object("sine", { of_radians = serialize_formula(formula.angle_radians) })
	else return create_object("if less", { a = serialize_formula(formula.left), b = serialize_formula(formula.right), then_ = serialize_formula(formula.value_if_less), otherwise = serialize_formula(formula.value_otherwise) }) end
end

local function serialize_image(composition, source_names, on_error)
	--: is(composition, ImageComposition)
	--: is(source_names, SourceNames)
	--: is(on_error, Function({ String }, {}))
	--: returns(Json)
	local function serialize_input(input)
		--: is(input, ImageComposition)
		--: returns(Json)
		return serialize_image(input, source_names, on_error)
	end
	local serialize_animated_number, fields = serialize_number, {}
	--: is(fields, Fields)
	if composition.discriminator == "source" then
		local name = source_names.get_image_name(composition.source)
		if name then fields.name = name else on_error("nobody has a name for one of its pictures") end
		return create_object("given", fields)
	elseif composition.discriminator == "color" then return create_object("color", { color = serialize_color(composition.color) })
	elseif composition.discriminator == "noise" then return create_object("noise", { seed = composition.seed, mean = composition.mean, standard_deviation = composition.standard_deviation })
	elseif composition.discriminator == "text" then
		local name = source_names.get_font_name(composition.font)
		if name then fields.font = name else on_error("nobody has a name for one of its fonts") end
		fields.text, fields.size_px, fields.color, fields.left_px, fields.baseline_px = composition.text, composition.size_px, serialize_color(composition.color), composition.left_px, composition.baseline_px
		return create_object("text", fields)
	elseif composition.discriminator == "SVG" then return create_object("SVG", { content = composition.content, width_px = composition.width_px, height_px = composition.height_px })
	elseif composition.discriminator == "cropped" then return create_object("framed", { picture = serialize_input(composition.input), left_px = serialize_animated_number(composition.left_px), top_px = serialize_animated_number(composition.top_px), width_px = serialize_animated_number(composition.width_px), height_px = serialize_animated_number(composition.height_px) })
	elseif composition.discriminator == "flipped" then return create_object("flipped", { picture = serialize_input(composition.input), exchanged = get_saved_name(composition.direction) })
	elseif composition.discriminator == "translucent" then return create_object("faded", { picture = serialize_input(composition.input), opacity = serialize_animated_number(composition.opacity_factor) })
	elseif composition.discriminator == "retimed" then return create_object("in time", { picture = serialize_input(composition.input), from_seconds = composition.start_seconds, speed = composition.speed })
	elseif composition.discriminator == "sequence" then return create_object("sequence", { parts = create_list(composition.parts, function(part)
		--: is(part, images.ImageSequencePart)
		local part_fields = { picture = serialize_input(part.input) } --: is(part_fields, Fields)
		if part.duration_seconds then part_fields.seconds = part.duration_seconds end
		return { discriminator = "object", fields = part_fields }
	end) }) end
	-- All other operations have a mixing space.
	if composition.mixing_space then fields.mixing = composition.mixing_space == "linear" and "light" or "sRGB" end
	if composition.discriminator == "gradient" then
		fields.shape, fields.from_x_px, fields.from_y_px, fields.to_x_px, fields.to_y_px = composition.shape, serialize_animated_number(composition.start_x_px), serialize_animated_number(composition.start_y_px), serialize_animated_number(composition.end_x_px), serialize_animated_number(composition.end_y_px)
		fields.stops = create_list(composition.stops, function(stop)
			--: is(stop, images.ColorStop)
			return { discriminator = "object", fields = { at = stop.offset, color = serialize_color(stop.color) } }
		end)
	elseif composition.discriminator == "translated" then fields.picture, fields.right_px, fields.down_px = serialize_input(composition.input), serialize_animated_number(composition.x_offset_px), serialize_animated_number(composition.y_offset_px)
	elseif composition.discriminator == "rotated" then fields.picture, fields.degrees_clockwise = serialize_input(composition.input), serialize_animated_number(composition.degrees_clockwise)
	elseif composition.discriminator == "resized" then
		fields.picture, fields.width_px, fields.height_px = serialize_input(composition.input), composition.width_px, composition.height_px
		if composition.kernel then fields.kernel = composition.kernel end
	elseif composition.discriminator == "blurred" then
		fields.picture, fields.standard_deviation_px = serialize_input(composition.input), serialize_animated_number(composition.standard_deviation_px)
		if composition.edge_mode then fields.edges = get_saved_name(composition.edge_mode) end
	elseif composition.discriminator == "sharpened" then fields.picture, fields.standard_deviation_px, fields.amount = serialize_input(composition.input), serialize_animated_number(composition.standard_deviation_px), serialize_animated_number(composition.amount)
	elseif composition.discriminator == "color adjusted" then fields.picture, fields.brightness, fields.contrast, fields.saturation = serialize_input(composition.input), serialize_animated_number(composition.brightness), serialize_animated_number(composition.contrast), serialize_animated_number(composition.saturation)
	elseif composition.discriminator == "overlaid" then
		fields.below, fields.above = serialize_input(composition.below), serialize_input(composition.above)
		if composition.blend_mode then fields.blend = composition.blend_mode end
	elseif composition.discriminator == "mixed" then
		fields.from, fields.to, fields.share = serialize_input(composition.from), serialize_input(composition.to), serialize_animated_number(composition.share)
		local mask = composition.mask
		if mask then fields.mask = serialize_input(mask) end
	else
		fields.pictures, fields.red, fields.green, fields.blue = create_list(composition.inputs, serialize_input), serialize_formula(composition.red), serialize_formula(composition.green), serialize_formula(composition.blue)
		local opacity = composition.opacity
		if opacity then fields.opacity = serialize_formula(opacity) end
	end
	return create_object(get_saved_name(composition.discriminator), fields)
end

local function serialize_sound(sound, source_names, on_error)
	--: is(sound, SoundComposition)
	--: is(source_names, SourceNames)
	--: is(on_error, Function({ String }, {}))
	--: returns(Json)
	local function serialize_input(input)
		--: is(input, SoundComposition)
		--: returns(Json)
		return serialize_sound(input, source_names, on_error)
	end
	local fields = {} --: is(fields, Fields)
	if sound.discriminator == "source" then
		local name = source_names.get_sound_name(sound.source)
		if name then fields.name = name else on_error("nobody has a name for one of its sounds") end
	elseif sound.discriminator == "silence" then return create_object("silence", fields)
	elseif sound.discriminator == "tone" then fields.hz = sound.frequency_hz
	elseif sound.discriminator == "noise" then fields.seed, fields.standard_deviation = sound.seed, sound.standard_deviation
	elseif sound.discriminator == "amplified" then fields.sound, fields.times = serialize_input(sound.input), serialize_number(sound.gain)
	elseif sound.discriminator == "mixed" then fields.sounds = create_list(sound.inputs, serialize_input)
	elseif sound.discriminator == "filtered" then fields.sound, fields.kept, fields.hz = serialize_input(sound.input), get_saved_name(sound.filter_type), sound.cutoff_hz
	elseif sound.discriminator == "retimed" then
		fields.sound, fields.from_seconds = serialize_input(sound.input), sound.start_seconds
		fields.speed = sound.speed
	elseif sound.discriminator == "time-stretched" then fields.sound, fields.speed = serialize_input(sound.input), sound.speed
	elseif sound.discriminator == "sequence" then fields.parts = create_list(sound.parts, function(part)
		--: is(part, sounds.SoundSequencePart)
		local part_fields = { sound = serialize_input(part.input) } --: is(part_fields, Fields)
		if part.duration_seconds then part_fields.seconds = part.duration_seconds end
		return { discriminator = "object", fields = part_fields }
	end)
	else
		fields.sound = serialize_input(sound.input)
		fields.channels = create_list(sound.channel_gains, function(gains)
			--: is(gains, List(Number))
			return create_list(gains, function(input) return input end)
		end)
	end
	return create_object(get_saved_name(sound.discriminator), fields)
end

local function serialize_subtitles(composition, source_names, on_error)
	--: is(composition, videos.SubtitleComposition)
	--: is(source_names, SourceNames)
	--: is(on_error, Function({ String }, {}))
	--: returns(Json)
	local fields = {} --: is(fields, Fields)
	if composition.discriminator == "source" then
		local name = source_names.get_subtitles_name(composition)
		if name then fields.name = name else on_error("nobody has a name for one of its subtitles") end
	elseif composition.discriminator == "lines" then fields.lines = create_list(composition.lines, function(line)
		--: is(line, videos.SubtitleLine)
		local line_fields = { at_seconds = line.start_seconds, text = line.text } --: is(line_fields, Fields)
		if line.duration_seconds then line_fields.seconds = line.duration_seconds end
		return { discriminator = "object", fields = line_fields }
	end)
	elseif composition.discriminator == "retimed" then fields.texts, fields.from_seconds = serialize_subtitles(composition.input, source_names, on_error), composition.start_seconds
	else fields.parts = create_list(composition.parts, function(part)
		--: is(part, videos.SubtitleSequencePart)
		return { discriminator = "object", fields = { texts = serialize_subtitles(part.input, source_names, on_error), seconds = part.duration_seconds } }
	end) end
	return create_object(get_saved_name(composition.discriminator), fields)
end

-- Returns the JSON, or nil and the error message. An image or sound alone is a video without anything else. A composition that is used
-- twice is saved twice.
function M.serialize_project(video, source_names)
	--: is(video, videos.VideoComposition)
	--: is(source_names, SourceNames)
	--: returns(Optional(String), Optional(String))
	local first_error = videos.find_video_error(video)
	local function on_error(error_message)
		--: is(error_message, String)
		--: returns()
		first_error = first_error or error_message
	end
	if first_error then return nil, first_error end
	local function create_track(field_name, serialized_media, language, title)
		--: is(field_name, String)
		--: is(serialized_media, Json)
		--: is(language, Optional(String))
		--: is(title, Optional(String))
		--: returns(Json)
		local fields = {} --: is(fields, Fields)
		fields[field_name] = serialized_media
		if language then fields.language = language end
		if title then fields.title = title end
		return { discriminator = "object", fields = fields }
	end
	local saved_tags = {} --: is(saved_tags, Fields)
	for name, value in pairs(video.metadata_tags) do saved_tags[name] = value end
	local fields = { version = FORMAT_VERSION, seconds = video.duration_seconds, about = { discriminator = "object", fields = saved_tags },
		sounds = create_list(video.sound_tracks, function(sound_track) return create_track("sound", serialize_sound(sound_track.sound, source_names, on_error), sound_track.language, sound_track.title) end),
		subtitles = create_list(video.subtitle_tracks, function(subtitle_track) return create_track("texts", serialize_subtitles(subtitle_track.subtitles, source_names, on_error), subtitle_track.language, subtitle_track.title) end),
		chapters = create_list(video.chapters, function(chapter) return { discriminator = "object", fields = { at_seconds = chapter.start_seconds, title = chapter.title } } end) } --: is(fields, Fields)
	local image, cover_image = video.image, video.cover_image
	if image then fields.picture = serialize_image(image, source_names, on_error) end
	if cover_image then fields.cover = serialize_image(cover_image, source_names, on_error) end
	if video.frames_per_second then fields.pictures_per_second = video.frames_per_second end
	if first_error then return nil, first_error end
	return json.serialize(create_object("film", fields)), nil
end

-- Reading ---------------------------------------------------------------------

-- on_error: notes an error. Reading then continues with harmless values, and the result is discarded.
--: ProjectReader = { source_finders = SourceFinders, on_error = Function({ String }, {}) }

local function read_object(reader, value)
	--: is(reader, ProjectReader)
	--: is(value, Optional(Json))
	--: returns(Fields)
	if type(value) == "table" and value.discriminator == "object" then return value.fields end
	reader.on_error("something is missing")
	local no_fields = {} --: is(no_fields, Fields)
	return no_fields
end
local function read_list(reader, value)
	--: is(reader, ProjectReader)
	--: is(value, Optional(Json))
	--: returns(List(Json))
	if type(value) == "table" and value.discriminator == "list" then return value.items end
	reader.on_error("a list is missing")
	local no_items = {} --: is(no_items, List(Json))
	return no_items
end
local function read_number(reader, value)
	--: is(reader, ProjectReader)
	--: is(value, Optional(Json))
	--: returns(Number)
	if type(value) == "number" then return value end
	reader.on_error("a number is missing")
	return 1
end
local function read_optional_number(reader, value)
	--: is(reader, ProjectReader)
	--: is(value, Optional(Json))
	--: returns(Optional(Number))
	if value == nil then return nil end
	return read_number(reader, value)
end
local function read_string(reader, value)
	--: is(reader, ProjectReader)
	--: is(value, Optional(Json))
	--: returns(String)
	if type(value) == "string" then return value end
	reader.on_error("a text is missing")
	return ""
end
local function read_optional_string(reader, value)
	--: is(reader, ProjectReader)
	--: is(value, Optional(Json))
	--: returns(Optional(String))
	if value == nil then return nil end
	return read_string(reader, value)
end
local function report_unknown_word(reader, value)
	--: is(reader, ProjectReader)
	--: is(value, Optional(Json))
	--: returns()
	reader.on_error("what is " .. (type(value) == "string" and value or "missing") .. " isn't known here")
end

local function read_mixing_space(reader, value)
	--: is(reader, ProjectReader)
	--: is(value, Optional(Json))
	--: returns(Optional(images.MixingSpace))
	if value == nil then return nil elseif value == "light" then return "linear" elseif value == "sRGB" then return "sRGB" end
	report_unknown_word(reader, value)
	return nil
end
local function read_keyframes(reader, fields)
	--: is(reader, ProjectReader)
	--: is(fields, Fields)
	--: returns(animated_values.KeyframeAnimation)
	local keyframes = {} --: is(keyframes, List(animated_values.Keyframe))
	for i, item in ipairs(read_list(reader, fields.points)) do
		local keyframe_fields = read_object(reader, item)
		local saved_interpolation = keyframe_fields.to_next
		local keyframe = { at_seconds = read_number(reader, keyframe_fields.at_seconds), value = read_number(reader, keyframe_fields.value), interpolation = "hold" } --: is(keyframe, animated_values.Keyframe)
		if saved_interpolation == "straight" then keyframe.interpolation = "linear" elseif saved_interpolation == "smooth" then keyframe.interpolation = "smoothstep" elseif saved_interpolation ~= "held" then report_unknown_word(reader, saved_interpolation) end
		keyframes[i] = keyframe
	end
	return { discriminator = "keyframes", keyframes = keyframes }
end
local function read_animated_number(reader, value)
	--: is(reader, ProjectReader)
	--: is(value, Optional(Json))
	--: returns(animated_values.AnimatedNumber)
	if type(value) == "number" then return value end
	local fields = read_object(reader, value)
	if fields.is ~= "moving" then reader.on_error("a number is missing") end
	return read_keyframes(reader, fields)
end
local function read_color(reader, value)
	--: is(reader, ProjectReader)
	--: is(value, Optional(Json))
	--: returns(pixel_buffer.RgbaColor)
	local fields = read_object(reader, value)
	return { red = read_number(reader, fields.red), green = read_number(reader, fields.green), blue = read_number(reader, fields.blue), opacity = read_number(reader, fields.opacity) }
end

local function read_formula(reader, value)
	--: is(reader, ProjectReader)
	--: is(value, Optional(Json))
	--: returns(Formula)
	if type(value) == "number" then return value end
	local fields = read_object(reader, value)
	local saved_name = fields.is
	local function read_operand(name)
		--: is(name, String)
		--: returns(Formula)
		return read_formula(reader, fields[name])
	end
	local operands = {} --: is(operands, List(Formula))
	if saved_name == "sum" or saved_name == "product" or saved_name == "least" or saved_name == "greatest" then for i, item in ipairs(read_list(reader, fields.of)) do operands[i] = read_formula(reader, item) end end
	if saved_name == "moving" then return read_keyframes(reader, fields)
	elseif saved_name == "color of" then
		local channel, channel_value = fields.channel, { discriminator = "channel", input_number = read_number(reader, fields.picture), channel = "red" }
		--: is(channel_value, formulas.ChannelValue)
		if channel == "green" then channel_value.channel = "green" elseif channel == "blue" then channel_value.channel = "blue" elseif channel == "opacity" then channel_value.channel = "opacity" elseif channel ~= "red" then report_unknown_word(reader, channel) end
		return channel_value
	elseif saved_name == "x px" then return { discriminator = "x px" }
	elseif saved_name == "y px" then return { discriminator = "y px" }
	elseif saved_name == "seconds" then return { discriminator = "seconds" }
	elseif saved_name == "sum" then return { discriminator = "sum", operands = operands }
	elseif saved_name == "product" then return { discriminator = "product", operands = operands }
	elseif saved_name == "least" then return { discriminator = "minimum", operands = operands }
	elseif saved_name == "greatest" then return { discriminator = "maximum", operands = operands }
	elseif saved_name == "difference" then return { discriminator = "difference", minuend = read_operand("a"), subtrahend = read_operand("b") }
	elseif saved_name == "quotient" then return { discriminator = "quotient", dividend = read_operand("a"), divisor = read_operand("b") }
	elseif saved_name == "power" then return { discriminator = "power", base = read_operand("base"), exponent = read_operand("exponent") }
	elseif saved_name == "sine" then return { discriminator = "sine", angle_radians = read_operand("of_radians") }
	elseif saved_name == "if less" then return { discriminator = "if less", left = read_operand("a"), right = read_operand("b"), value_if_less = read_operand("then_"), value_otherwise = read_operand("otherwise") } end
	report_unknown_word(reader, saved_name)
	return 0
end

local function read_image(reader, json_value)
	--: is(reader, ProjectReader)
	--: is(json_value, Optional(Json))
	--: returns(ImageComposition)
	local fields = read_object(reader, json_value)
	local saved_name, transparent_image = fields.is, { discriminator = "color", color = { red = 0, green = 0, blue = 0, opacity = 0 } }
	--: is(transparent_image, ImageComposition)
	local function read_number_field(name)
		--: is(name, String)
		--: returns(Number)
		return read_number(reader, fields[name])
	end
	local function read_animated_field(name)
		--: is(name, String)
		--: returns(animated_values.AnimatedNumber)
		return read_animated_number(reader, fields[name])
	end
	local function read_image_field(name)
		--: is(name, String)
		--: returns(ImageComposition)
		return read_image(reader, fields[name])
	end
	local mixing_space = read_mixing_space(reader, fields.mixing)
	if saved_name == "given" then
		local source = reader.source_finders.find_image(read_string(reader, fields.name))
		if source then return { discriminator = "source", source = source } end
		reader.on_error("one of its pictures can't be found: " .. read_string(reader, fields.name))
		return transparent_image
	elseif saved_name == "color" then return { discriminator = "color", color = read_color(reader, fields.color) }
	elseif saved_name == "gradient" then
		local stops = {} --: is(stops, List(images.ColorStop))
		for i, item in ipairs(read_list(reader, fields.stops)) do
			local item_fields = read_object(reader, item)
			stops[i] = { offset = read_number(reader, item_fields.at), color = read_color(reader, item_fields.color) }
		end
		local color_gradient = { discriminator = "gradient", shape = "linear", start_x_px = read_animated_field("from_x_px"), start_y_px = read_animated_field("from_y_px"), end_x_px = read_animated_field("to_x_px"), end_y_px = read_animated_field("to_y_px"), stops = stops, mixing_space = mixing_space } --: is(color_gradient, images.ColorGradient)
		if fields.shape == "radial" then color_gradient.shape = "radial" elseif fields.shape ~= "linear" then report_unknown_word(reader, fields.shape) end
		return color_gradient
	elseif saved_name == "noise" then return { discriminator = "noise", seed = read_number_field("seed"), mean = read_number_field("mean"), standard_deviation = read_number_field("standard_deviation") }
	elseif saved_name == "text" then
		local font = reader.source_finders.find_font(read_string(reader, fields.font))
		if not font then
			reader.on_error("one of its fonts can't be found: " .. read_string(reader, fields.font))
			return transparent_image
		end
		return { discriminator = "text", text = read_string(reader, fields.text), font = font, size_px = read_number_field("size_px"), color = read_color(reader, fields.color), left_px = read_number_field("left_px"), baseline_px = read_number_field("baseline_px") }
	elseif saved_name == "SVG" then return { discriminator = "SVG", content = read_string(reader, fields.content), width_px = read_number_field("width_px"), height_px = read_number_field("height_px") }
	elseif saved_name == "framed" then return { discriminator = "cropped", input = read_image_field("picture"), left_px = read_animated_field("left_px"), top_px = read_animated_field("top_px"), width_px = read_animated_field("width_px"), height_px = read_animated_field("height_px") }
	elseif saved_name == "moved" then return { discriminator = "translated", input = read_image_field("picture"), x_offset_px = read_animated_field("right_px"), y_offset_px = read_animated_field("down_px"), mixing_space = mixing_space }
	elseif saved_name == "flipped" then
		local flipped_image = { discriminator = "flipped", input = read_image_field("picture"), direction = "horizontal" } --: is(flipped_image, images.FlippedImage)
		if fields.exchanged == "top and bottom" then flipped_image.direction = "vertical" elseif fields.exchanged ~= "left and right" then report_unknown_word(reader, fields.exchanged) end
		return flipped_image
	elseif saved_name == "turned" then return { discriminator = "rotated", input = read_image_field("picture"), degrees_clockwise = read_animated_field("degrees_clockwise"), mixing_space = mixing_space }
	elseif saved_name == "resized" then
		local kernel, resized_image = fields.kernel, { discriminator = "resized", input = read_image_field("picture"), width_px = read_number_field("width_px"), height_px = read_number_field("height_px"), kernel = nil, mixing_space = mixing_space }
		--: is(resized_image, images.ResizedImage)
		if kernel == "lanczos3" then resized_image.kernel = "lanczos3" elseif kernel == "triangle" then resized_image.kernel = "triangle" elseif kernel == "nearest" then resized_image.kernel = "nearest" elseif kernel ~= nil then report_unknown_word(reader, kernel) end
		return resized_image
	elseif saved_name == "blurred" then
		local edge_mode, blurred_image = fields.edges, { discriminator = "blurred", input = read_image_field("picture"), standard_deviation_px = read_animated_field("standard_deviation_px"), edge_mode = nil, mixing_space = mixing_space }
		--: is(blurred_image, images.BlurredImage)
		if edge_mode == "go on" then blurred_image.edge_mode = "extend" elseif edge_mode == "transparent" then blurred_image.edge_mode = "transparent" elseif edge_mode ~= nil then report_unknown_word(reader, edge_mode) end
		return blurred_image
	elseif saved_name == "sharpened" then return { discriminator = "sharpened", input = read_image_field("picture"), standard_deviation_px = read_animated_field("standard_deviation_px"), amount = read_animated_field("amount"), mixing_space = mixing_space }
	elseif saved_name == "recolored" then return { discriminator = "color adjusted", input = read_image_field("picture"), brightness = read_animated_field("brightness"), contrast = read_animated_field("contrast"), saturation = read_animated_field("saturation"), mixing_space = mixing_space }
	elseif saved_name == "faded" then return { discriminator = "translucent", input = read_image_field("picture"), opacity_factor = read_animated_field("opacity") }
	elseif saved_name == "in time" then return { discriminator = "retimed", input = read_image_field("picture"), start_seconds = read_number_field("from_seconds"), speed = read_number_field("speed") }
	elseif saved_name == "laid" then
		local blend_mode, overlaid_image = fields.blend, { discriminator = "overlaid", below = read_image_field("below"), above = read_image_field("above"), blend_mode = nil, mixing_space = mixing_space }
		--: is(overlaid_image, images.OverlaidImage)
		if blend_mode == "normal" then overlaid_image.blend_mode = "normal" elseif blend_mode == "multiply" then overlaid_image.blend_mode = "multiply" elseif blend_mode == "screen" then overlaid_image.blend_mode = "screen" elseif blend_mode == "add" then overlaid_image.blend_mode = "add" elseif blend_mode ~= nil then report_unknown_word(reader, blend_mode) end
		return overlaid_image
	elseif saved_name == "mixed" then
		local mixed_image = { discriminator = "mixed", from = read_image_field("from"), to = read_image_field("to"), share = read_animated_field("share"), mask = nil, mixing_space = mixing_space } --: is(mixed_image, images.MixedImage)
		if fields.mask ~= nil then mixed_image.mask = read_image_field("mask") end
		return mixed_image
	elseif saved_name == "sequence" then
		local parts = {} --: is(parts, List(images.ImageSequencePart))
		for i, item in ipairs(read_list(reader, fields.parts)) do
			local item_fields = read_object(reader, item)
			parts[i] = { input = read_image(reader, item_fields.picture), duration_seconds = read_optional_number(reader, item_fields.seconds) }
		end
		return { discriminator = "sequence", parts = parts }
	elseif saved_name == "calculated" then
		local inputs = {} --: is(inputs, List(ImageComposition))
		for i, item in ipairs(read_list(reader, fields.pictures)) do inputs[i] = read_image(reader, item) end
		local calculated_image = { discriminator = "calculated", inputs = inputs, red = read_formula(reader, fields.red), green = read_formula(reader, fields.green), blue = read_formula(reader, fields.blue), opacity = nil, mixing_space = mixing_space } --: is(calculated_image, images.CalculatedImage)
		if fields.opacity ~= nil then calculated_image.opacity = read_formula(reader, fields.opacity) end
		return calculated_image
	end
	report_unknown_word(reader, saved_name)
	return transparent_image
end

local function read_sound(reader, json_value)
	--: is(reader, ProjectReader)
	--: is(json_value, Optional(Json))
	--: returns(SoundComposition)
	local fields = read_object(reader, json_value)
	local saved_name, silence = fields.is, { discriminator = "silence" }
	--: is(silence, SoundComposition)
	local function read_input()
		--: returns(SoundComposition)
		return read_sound(reader, fields.sound)
	end
	if saved_name == "given" then
		local source = reader.source_finders.find_sound(read_string(reader, fields.name))
		if source then return { discriminator = "source", source = source } end
		reader.on_error("one of its sounds can't be found: " .. read_string(reader, fields.name))
		return silence
	elseif saved_name == "silence" then return silence
	elseif saved_name == "tone" then return { discriminator = "tone", frequency_hz = read_number(reader, fields.hz) }
	elseif saved_name == "noise" then return { discriminator = "noise", seed = read_number(reader, fields.seed), standard_deviation = read_number(reader, fields.standard_deviation) }
	elseif saved_name == "louder" then return { discriminator = "amplified", input = read_input(), gain = read_animated_number(reader, fields.times) }
	elseif saved_name == "mixed" then
		local inputs = {} --: is(inputs, List(SoundComposition))
		for i, item in ipairs(read_list(reader, fields.sounds)) do inputs[i] = read_sound(reader, item) end
		return { discriminator = "mixed", inputs = inputs }
	elseif saved_name == "filtered" then
		local filtered_sound = { discriminator = "filtered", input = read_input(), filter_type = "low-pass", cutoff_hz = read_number(reader, fields.hz) } --: is(filtered_sound, sounds.FilteredSound)
		if fields.kept == "higher" then filtered_sound.filter_type = "high-pass" elseif fields.kept ~= "lower" then report_unknown_word(reader, fields.kept) end
		return filtered_sound
	elseif saved_name == "in time" then return { discriminator = "retimed", input = read_input(), start_seconds = read_number(reader, fields.from_seconds), speed = read_optional_number(reader, fields.speed) or 1 }
	elseif saved_name == "stretched" then return { discriminator = "time-stretched", input = read_input(), speed = read_number(reader, fields.speed) }
	elseif saved_name == "sequence" then
		local parts = {} --: is(parts, List(sounds.SoundSequencePart))
		for i, item in ipairs(read_list(reader, fields.parts)) do
			local part_fields = read_object(reader, item)
			parts[i] = { input = read_sound(reader, part_fields.sound), duration_seconds = read_optional_number(reader, part_fields.seconds) }
		end
		return { discriminator = "sequence", parts = parts }
	elseif saved_name == "rearranged" then
		local channel_gains = {} --: is(channel_gains, List(List(Number)))
		for i, item in ipairs(read_list(reader, fields.channels)) do
			local gains = {} --: is(gains, List(Number))
			for k, gain in ipairs(read_list(reader, item)) do gains[k] = read_number(reader, gain) end
			channel_gains[i] = gains
		end
		return { discriminator = "channels mapped", input = read_input(), channel_gains = channel_gains }
	end
	report_unknown_word(reader, saved_name)
	return silence
end

local function read_subtitles(reader, json_value)
	--: is(reader, ProjectReader)
	--: is(json_value, Optional(Json))
	--: returns(videos.SubtitleComposition)
	local fields = read_object(reader, json_value)
	local saved_name, lines = fields.is, {}
	--: is(lines, List(videos.SubtitleLine))
	if saved_name == "given" then
		local subtitle_source = reader.source_finders.find_subtitles(read_string(reader, fields.name))
		if subtitle_source then return subtitle_source end
		reader.on_error("one of its subtitles can't be found: " .. read_string(reader, fields.name))
	elseif saved_name == "lines" then
		for i, item in ipairs(read_list(reader, fields.lines)) do
			local item_fields = read_object(reader, item)
			lines[i] = { start_seconds = read_number(reader, item_fields.at_seconds), duration_seconds = read_optional_number(reader, item_fields.seconds), text = read_string(reader, item_fields.text) }
		end
	elseif saved_name == "in time" then return { discriminator = "retimed", input = read_subtitles(reader, fields.texts), start_seconds = read_number(reader, fields.from_seconds) }
	elseif saved_name == "sequence" then
		local parts = {} --: is(parts, List(videos.SubtitleSequencePart))
		for i, item in ipairs(read_list(reader, fields.parts)) do
			local item_fields = read_object(reader, item)
			parts[i] = { input = read_subtitles(reader, item_fields.texts), duration_seconds = read_number(reader, item_fields.seconds) }
		end
		return { discriminator = "sequence", parts = parts }
	else report_unknown_word(reader, saved_name) end
	return { discriminator = "lines", lines = lines }
end

-- Returns the video, or nil and the error message. The JSON can be untrusted: the result is always valid (videos.find_video_error), but
-- rendering it can take any amount of time.
function M.parse_project(content, source_finders)
	--: is(content, String)
	--: is(source_finders, SourceFinders)
	--: returns(Optional(videos.VideoComposition), Optional(String))
	if not json.is_utf8(content) then return nil, "this isn't text" end
	local value, parsing_error = json.parse(content, MAX_JSON_DEPTH)
	if value == nil then return nil, parsing_error end
	local first_error = nil
	--: is(first_error, Optional(String))
	local reader = { source_finders = source_finders, on_error = function(message) first_error = first_error or message end } --: is(reader, ProjectReader)
	local fields = read_object(reader, value)
	if fields.is ~= "film" then return nil, "this is no film" end
	if fields.version ~= FORMAT_VERSION then return nil, "this was written by a later version" end
	local video = { duration_seconds = read_number(reader, fields.seconds), image = nil, frames_per_second = read_optional_number(reader, fields.pictures_per_second), sound_tracks = {}, subtitle_tracks = {}, chapters = {}, metadata_tags = {}, cover_image = nil } --: is(video, videos.VideoComposition)
	if fields.picture ~= nil then video.image = read_image(reader, fields.picture) end
	if fields.cover ~= nil then video.cover_image = read_image(reader, fields.cover) end
	for i, item in ipairs(read_list(reader, fields.sounds)) do
		local item_fields = read_object(reader, item)
		video.sound_tracks[i] = { sound = read_sound(reader, item_fields.sound), language = read_optional_string(reader, item_fields.language), title = read_optional_string(reader, item_fields.title) }
	end
	for i, item in ipairs(read_list(reader, fields.subtitles)) do
		local item_fields = read_object(reader, item)
		video.subtitle_tracks[i] = { subtitles = read_subtitles(reader, item_fields.texts), language = read_optional_string(reader, item_fields.language), title = read_optional_string(reader, item_fields.title) }
	end
	for i, item in ipairs(read_list(reader, fields.chapters)) do
		local item_fields = read_object(reader, item)
		video.chapters[i] = { start_seconds = read_number(reader, item_fields.at_seconds), title = read_string(reader, item_fields.title) }
	end
	for name, item in pairs(read_object(reader, fields.about)) do video.metadata_tags[name] = read_string(reader, item) end
	first_error = first_error or videos.find_video_error(video)
	if first_error then return nil, first_error end
	return video, nil
end

return M
