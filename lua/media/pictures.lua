-- What a picture looks like, as a value: a color at every place of a plane, at every time. Nothing here paints: media.painting does, with whichever painter.
-- docs/making.md says why, and exactly what each operation means.
--
--   Lengths are in px of the picture itself: painted twice as large, all are twice as long. x goes to the right, y down. `Value` (media.values): can change
--   with time. `mixing`: whether light is mixed, nil for that, or the numbers of sRGB. Colors are numbers of sRGB from 0 to 1.
--
--   Without a picture in it:
--     "given": source: a PictureSource: something that has pixels
--     "color": everywhere the same
--     "gradient": "linear" from one place to the other and as there beyond them, or "radial" around the first, up to the distance of the other. stops: at: from 0 to 1, in
--       their order
--     "noise": gray and opaque, each pixel for itself normally distributed, in numbers of sRGB, cut off at 0 and 1. seed: the same painter paints the same again
--     "text": one line. baseline_px: where the letters stand, left_px: where the first begins. font: the content of a TrueType or OpenType file
--     "SVG": content: the file. Its own edges are stretched to width_px and height_px
--   With one:
--     "framed": only what is in this frame, and nothing where there was nothing
--     "moved", "flipped"
--     "turned": around the middle of its frame, which grows to have all of it
--     "resized": from its frame to this size. This makes pixels of it. kernel: nil for "lanczos3"; "nearest": each new pixel is the old one that its middle is in
--     "blurred": by a Gaussian. edges: what is assumed beyond the frame: nil or "go on": the color at the edge; "transparent"
--     "sharpened": by amount times its difference to the blurred one
--     "recolored": brightness, contrast and saturation: 1 leaves it, in this order, as in CSS's filter()
--     "faded": the opacity times this
--     "in time": what the picture is at from_seconds is now at 0, and it goes on `speed` times as fast; 0: it stands still, below 0: backwards
--   With several:
--     "laid": above over below, by "normal" (nil), "multiply", "screen" or "add"
--     "mixed": from, and by a share of to instead. mask: the share is multiplied by how light and opaque this is
--     "sequence": one after the other, each beginning at its 0. seconds: nil: it has no end. Before the first and after the last there's nothing
--     "calculated": each number by a formula (media.formulas), and what is beyond 0 and 1 cut off. opacity: nil for that of the first
--   The frame of what has several is that of the first that has one, in the order above. What has none goes on for ever, and has to be framed to be painted.
--
--   PictureSource: width_px, height_px. seconds: how long, or nil if it stands still or nobody knows. read(at_seconds, told(Image))
--
--   pictures.frame_of(picture) -> its Frame, or nil if it goes on for ever. A frame that moves: as it is at 0
--   pictures.frame_at(picture, at_seconds)
--   pictures.simplified(picture) -> what a "gradient", "sharpened", "recolored" or "faded" one is made of. Others are the same
--   pictures.crossfaded(first, first_seconds, second, fade_seconds) -> a Picture: first for first_seconds, during the last fade_seconds of which the second
--     comes in, which begins with that
--   pictures.changed_only(picture, changed, mask, from_seconds, to_seconds): the changed one only where the mask is light, or everywhere if nil, and only then
--   pictures.problem_of(picture) -> what makes no sense in it, or nil
local formulas = require("media.formulas")
local images = require("media.images")
local results = require("results")
local values = require("media.values")

local M = {}

--: local Value = values.Value
--: local Frame = images.Frame
--: Mixing = OneOf("light", "sRGB")
--: Kernel = OneOf("lanczos3", "triangle", "nearest")
--: Blend = OneOf("normal", "multiply", "screen", "add")
--: PictureSource = { width_px = Number, height_px = Number, seconds = Optional(Number), read = results.ReadOnly(Function({ Number, results.Told(images.Image) }, { results.Running })) }
--: Font = { content = results.Content(String) }
--: Stop = { at = Number, color = images.Color }

--: Given = { is = "given", source = PictureSource }
--: Plain = { is = "color", color = images.Color }
--: Gradient = { is = "gradient", shape = OneOf("linear", "radial"), from_x_px = Value, from_y_px = Value, to_x_px = Value, to_y_px = Value, stops = List(Stop), mixing = Optional(Mixing) }
--: Noise = { is = "noise", seed = Number, mean = Number, standard_deviation = Number }
--: Text = { is = "text", text = results.Content(String), font = Font, size_px = Number, color = images.Color, left_px = Number, baseline_px = Number }
--: Svg = { is = "SVG", content = results.Content(String), width_px = Number, height_px = Number }
--: Framed = { is = "framed", picture = Picture, left_px = Value, top_px = Value, width_px = Value, height_px = Value }
--: Moved = { is = "moved", picture = Picture, right_px = Value, down_px = Value, mixing = Optional(Mixing) }
--: Flipped = { is = "flipped", picture = Picture, exchanged = OneOf("left and right", "top and bottom") }
--: Turned = { is = "turned", picture = Picture, degrees_clockwise = Value, mixing = Optional(Mixing) }
--: Resized = { is = "resized", picture = Picture, width_px = Number, height_px = Number, kernel = Optional(Kernel), mixing = Optional(Mixing) }
--: Blurred = { is = "blurred", picture = Picture, standard_deviation_px = Value, edges = Optional(OneOf("go on", "transparent")), mixing = Optional(Mixing) }
--: Sharpened = { is = "sharpened", picture = Picture, standard_deviation_px = Value, amount = Value, mixing = Optional(Mixing) }
--: Recolored = { is = "recolored", picture = Picture, brightness = Value, contrast = Value, saturation = Value, mixing = Optional(Mixing) }
--: Faded = { is = "faded", picture = Picture, opacity = Value }
--: InTime = { is = "in time", picture = Picture, from_seconds = Number, speed = Number }
--: Laid = { is = "laid", below = Picture, above = Picture, blend = Optional(Blend), mixing = Optional(Mixing) }
--: Mixed = { is = "mixed", from = Picture, to = Picture, share = Value, mask = Optional(Picture), mixing = Optional(Mixing) }
--: Part = { picture = Picture, seconds = Optional(Number) }
--: Sequence = { is = "sequence", parts = List(Part) }
--: Calculated = { is = "calculated", pictures = List(Picture), red = formulas.Formula, green = formulas.Formula, blue = formulas.Formula, opacity = Optional(formulas.Formula), mixing = Optional(Mixing) }
--: Picture = OneOf(Given, Plain, Gradient, Noise, Text, Svg, Framed, Moved, Flipped, Turned, Resized, Blurred, Sharpened, Recolored, Faded, InTime, Laid, Mixed, Sequence, Calculated)
--: local Formula = formulas.Formula

-- The box around what has been turned.
function M.turned_frame(frame, degrees)
	--: is(frame, Frame)
	--: is(degrees, Number)
	local quarters = degrees / 90
	local cos, sin = math.abs(math.cos(math.rad(degrees))), math.abs(math.sin(math.rad(degrees)))
	-- Without what sine and cosine are off by.
	if quarters % 1 == 0 then cos, sin = quarters % 2 == 0 and 1 or 0, quarters % 2 == 0 and 0 or 1 end
	local width, height = frame.width_px * cos + frame.height_px * sin, frame.width_px * sin + frame.height_px * cos
	return { left_px = frame.left_px + (frame.width_px - width) / 2, top_px = frame.top_px + (frame.height_px - height) / 2, width_px = width, height_px = height }
end
--: is_function(M.turned_frame, { Frame, Number }, { Frame })

function M.frame_at(picture, at)
	--: is(picture, Picture)
	--: is(at, Number)
	if picture.is == "given" then return { left_px = 0, top_px = 0, width_px = picture.source.width_px, height_px = picture.source.height_px }
	elseif picture.is == "color" or picture.is == "gradient" or picture.is == "noise" or picture.is == "text" then return nil
	elseif picture.is == "SVG" then return { left_px = 0, top_px = 0, width_px = picture.width_px, height_px = picture.height_px }
	elseif picture.is == "framed" then return { left_px = values.at(picture.left_px, at), top_px = values.at(picture.top_px, at), width_px = values.at(picture.width_px, at), height_px = values.at(picture.height_px, at) }
	elseif picture.is == "in time" then return M.frame_at(picture.picture, picture.from_seconds + at * picture.speed)
	elseif picture.is == "laid" then return M.frame_at(picture.below, at) or M.frame_at(picture.above, at)
	elseif picture.is == "mixed" then return M.frame_at(picture.from, at) or M.frame_at(picture.to, at)
	elseif picture.is == "sequence" then
		local begin = 0
		for _, part in ipairs(picture.parts) do
			local frame = M.frame_at(part.picture, math.max(0, at - begin))
			if frame then return frame end
			begin = begin + (part.seconds or 0)
		end
		return nil
	elseif picture.is == "calculated" then
		for _, one in ipairs(picture.pictures) do
			local frame = M.frame_at(one, at)
			if frame then return frame end
		end
		return nil
	end
	local frame = M.frame_at(picture.picture, at)
	if not frame then return nil end
	if picture.is == "moved" then return { left_px = frame.left_px + values.at(picture.right_px, at), top_px = frame.top_px + values.at(picture.down_px, at), width_px = frame.width_px, height_px = frame.height_px }
	elseif picture.is == "resized" then return { left_px = frame.left_px * picture.width_px / frame.width_px, top_px = frame.top_px * picture.height_px / frame.height_px, width_px = picture.width_px, height_px = picture.height_px }
	elseif picture.is == "turned" then return M.turned_frame(frame, values.at(picture.degrees_clockwise, at))
	else return frame end
end
--: is_function(M.frame_at, { Picture, Number }, { Optional(Frame) })
function M.frame_of(picture)
	--: is(picture, Picture)
	return M.frame_at(picture, 0)
end
--: is_function(M.frame_of, { Picture }, { Optional(Frame) })

local function color_of(picture, channel) return { is = "color of", picture = picture, channel = channel } end
--: is_function(color_of, { Number, formulas.Channel }, { Formula })
local function sum(list) return { is = "sum", of = list } end
--: is_function(sum, { List(Formula) }, { Formula })
local function product(list) return { is = "product", of = list } end
--: is_function(product, { List(Formula) }, { Formula })
local function difference(a, b) return { is = "difference", a = a, b = b } end
--: is_function(difference, { Formula, Formula }, { Formula })
local function quotient(a, b) return { is = "quotient", a = a, b = b } end
--: is_function(quotient, { Formula, Formula }, { Formula })

local function gradient(picture)
	--: is(picture, Gradient)
	local x, y = { is = "x px" }, { is = "y px" } --: is(x, Formula)
	--: is(y, Formula)
	local right, down = difference(picture.to_x_px, picture.from_x_px), difference(picture.to_y_px, picture.from_y_px)
	local far = sum({ product({ right, right }), product({ down, down }) })
	local own_x, own_y = difference(x, picture.from_x_px), difference(y, picture.from_y_px)
	local along = 0
	--: is(along, Formula)
	if picture.shape == "linear" then along = quotient(sum({ product({ own_x, right }), product({ own_y, down }) }), far)
	else along = { is = "power", base = quotient(sum({ product({ own_x, own_x }), product({ own_y, own_y }) }), far), exponent = 0.5 } end
	local mixing = picture.mixing
	-- Between two stops, colors times opacity are mixed, as everywhere.
	local function channel(of)
		--: is(of, Function({ images.Color }, { Number }))
		local first = picture.stops[1]
		local all = first and of(first.color) or 0 --: is(all, Formula)
		for i = 2, #picture.stops do
			local a, b = picture.stops[i - 1], picture.stops[i]
			if a and b then
				local share = quotient(difference(along, a.at), b.at - a.at)
				all = { is = "if less", a = along, b = a.at, then_ = all, otherwise = { is = "if less", a = along, b = b.at, then_ = sum({ of(a.color), product({ share, of(b.color) - of(a.color) }) }), otherwise = of(b.color) } }
			end
		end
		return all
	end
	--: is_function(channel, { Function({ images.Color }, { Number }) }, { Formula })
	local function one(of)
		--: is(of, Function({ images.Color }, { Number }))
		return quotient(channel(function(color) return (mixing == "sRGB" and of(color) or images.light(of(color))) * color.opacity end), channel(function(color) return color.opacity end))
	end
	--: is_function(one, { Function({ images.Color }, { Number }) }, { Formula })
	local none = {} --: is(none, List(Picture))
	return { is = "calculated", pictures = none, red = one(function(color) return color.red end), green = one(function(color) return color.green end), blue = one(function(color) return color.blue end), opacity = channel(function(color) return color.opacity end), mixing = mixing }
end
--: is_function(gradient, { Gradient }, { Picture })

local function recolored(picture)
	--: is(picture, Recolored)
	local s = picture.saturation
	local function brought(channel)
		--: is(channel, formulas.Channel)
		return sum({ product({ difference(product({ color_of(1, channel), picture.brightness }), 0.5), picture.contrast }), 0.5 })
	end
	--: is_function(brought, { formulas.Channel }, { Formula })
	-- Filter Effects Level 1, saturate(): gray by these weights, and the difference to it times s.
	local gray = sum({ product({ 0.213, brought("red") }), product({ 0.715, brought("green") }), product({ 0.072, brought("blue") }) })
	local function one(channel)
		--: is(channel, formulas.Channel)
		return sum({ gray, product({ s, difference(brought(channel), gray) }) })
	end
	--: is_function(one, { formulas.Channel }, { Formula })
	return { is = "calculated", pictures = { picture.picture }, red = one("red"), green = one("green"), blue = one("blue"), opacity = nil, mixing = picture.mixing }
end
--: is_function(recolored, { Recolored }, { Picture })

function M.simplified(picture)
	--: is(picture, Picture)
	if picture.is == "gradient" then return gradient(picture)
	elseif picture.is == "recolored" then return recolored(picture)
	elseif picture.is == "sharpened" then
		local amount = picture.amount
		local function one(channel)
			--: is(channel, formulas.Channel)
			return sum({ color_of(1, channel), product({ amount, difference(color_of(1, channel), color_of(2, channel)) }) })
		end
		--: is_function(one, { formulas.Channel }, { Formula })
		local blurred = { is = "blurred", picture = picture.picture, standard_deviation_px = picture.standard_deviation_px, edges = nil, mixing = picture.mixing } --: is(blurred, Picture)
		return { is = "calculated", pictures = { picture.picture, blurred }, red = one("red"), green = one("green"), blue = one("blue"), opacity = nil, mixing = picture.mixing }
	elseif picture.is == "faded" then
		return { is = "calculated", pictures = { picture.picture }, red = color_of(1, "red"), green = color_of(1, "green"), blue = color_of(1, "blue"), opacity = product({ color_of(1, "opacity"), picture.opacity }), mixing = "sRGB" }
	else return picture end
end
--: is_function(M.simplified, { Picture }, { Picture })

function M.crossfaded(first, first_seconds, second, fade_seconds)
	--: is(first, Picture)
	--: is(first_seconds, Number)
	--: is(second, Picture)
	--: is(fade_seconds, Number)
	local alone = first_seconds - fade_seconds
	local rest = { is = "in time", picture = first, from_seconds = alone, speed = 1 } --: is(rest, Picture)
	return { is = "sequence", parts = {
		{ picture = first, seconds = alone },
		{ seconds = nil, picture = { is = "mixed", from = rest, to = second, mask = nil, mixing = nil,
			share = { is = "moving", points = { { at_seconds = 0, value = 0, to_next = "straight" }, { at_seconds = fade_seconds, value = 1, to_next = "straight" } } } } } } }
end
--: is_function(M.crossfaded, { Picture, Number, Picture, Number }, { Picture })

function M.changed_only(picture, changed, mask, from_seconds, to_seconds)
	--: is(picture, Picture)
	--: is(changed, Picture)
	--: is(mask, Optional(Picture))
	return { is = "mixed", from = picture, to = changed, share = values.only(from_seconds, to_seconds), mask = mask, mixing = nil }
end
--: is_function(M.changed_only, { Picture, Picture, Optional(Picture), Number, Number }, { Picture })

local function first_problem(list)
	--: is(list, List(Value))
	for _, one in ipairs(list) do
		local problem = values.problem_of(one)
		if problem then return problem end
	end
	return nil
end
--: is_function(first_problem, { List(Value) }, { Optional(String) })
local function is_length(number) return number > 0 and number < 2 ^ 20 end
--: is_function(is_length, { Number }, { Boolean })

-- Only of the operation itself, not of what is in it.
local function own_problem(picture)
	--: is(picture, Picture)
	if picture.is == "gradient" then
		local last = -1
		for _, stop in ipairs(picture.stops) do
			if stop.at <= last or stop.at > 1 then return "the stops of a gradient have to go up, from 0 to 1" end
			last = stop.at
		end
		if #picture.stops == 0 then return "a gradient needs a stop" end
		return first_problem({ picture.from_x_px, picture.from_y_px, picture.to_x_px, picture.to_y_px })
	elseif picture.is == "noise" then return picture.standard_deviation < 0 and "a standard deviation can't be below 0" or nil
	elseif picture.is == "text" then
		if picture.text:find("[%z\1-\31]") then return "a text can only be one line" end
		return not is_length(picture.size_px) and "letters need a size" or nil
	elseif picture.is == "SVG" or picture.is == "resized" then return not (is_length(picture.width_px) and is_length(picture.height_px)) and "this needs a width and a height above 0" or nil
	elseif picture.is == "framed" then return first_problem({ picture.left_px, picture.top_px, picture.width_px, picture.height_px })
	elseif picture.is == "moved" then return first_problem({ picture.right_px, picture.down_px })
	elseif picture.is == "turned" then return first_problem({ picture.degrees_clockwise })
	elseif picture.is == "blurred" then return first_problem({ picture.standard_deviation_px })
	elseif picture.is == "sharpened" then return first_problem({ picture.standard_deviation_px, picture.amount })
	elseif picture.is == "recolored" then return first_problem({ picture.brightness, picture.contrast, picture.saturation })
	elseif picture.is == "faded" then return first_problem({ picture.opacity })
	elseif picture.is == "mixed" then return first_problem({ picture.share })
	elseif picture.is == "sequence" then
		for _, part in ipairs(picture.parts) do if not ((part.seconds or 0) >= 0) then return "a part can't take less than no time" end end
		return #picture.parts == 0 and "a sequence needs a part" or nil
	elseif picture.is == "calculated" then
		for _, one in ipairs({ picture.red, picture.green, picture.blue, picture.opacity or 0 }) do
			local problem = formulas.problem_of(one, #picture.pictures, nil)
			if problem then return problem end
		end
		return nil
	else return nil end
end
--: is_function(own_problem, { Picture }, { Optional(String) })

function M.inside(picture)
	--: is(picture, Picture)
	local list = {} --: is(list, List(Picture))
	if picture.is == "given" or picture.is == "color" or picture.is == "gradient" or picture.is == "noise" or picture.is == "text" or picture.is == "SVG" then return list
	elseif picture.is == "laid" then return { picture.below, picture.above }
	elseif picture.is == "mixed" then
		list = { picture.from, picture.to }
		local mask = picture.mask
		if mask then list[3] = mask end
	elseif picture.is == "sequence" then for i, part in ipairs(picture.parts) do list[i] = part.picture end
	elseif picture.is == "calculated" then return picture.pictures
	else return { picture.picture } end
	return list
end
--: is_function(M.inside, { Picture }, { List(Picture) })

function M.problem_of(picture)
	--: is(picture, Picture)
	local problem = own_problem(picture)
	if problem then return problem end
	for _, one in ipairs(M.inside(picture)) do
		problem = M.problem_of(one)
		if problem then return problem end
	end
	return nil
end
--: is_function(M.problem_of, { Picture }, { Optional(String) })

return M
