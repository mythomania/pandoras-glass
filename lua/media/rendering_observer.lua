-- From lua/media/rendering.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local rendering = require("media.rendering")
local results = require("results")
local call_observer = require("call_observer")
local animated_values = require("media.animated_values")
local animated_values_observer = require("media.animated_values_observer")
local formulas = require("media.formulas")
local formulas_observer = require("media.formulas_observer")
local pixel_buffer = require("media.pixel_buffer")
local pixel_buffer_observer = require("media.pixel_buffer_observer")
local images = require("media.images")
local images_observer = require("media.images_observer")

--: Place = OneOf("Font.content", "Image.values", "Svg.content", "SvgStep.content", "Text.text", "TextStep.text")
--: TextStep = { discriminator = "text", frame = pixel_buffer.Frame, text = call_observer.ObservedContent, font = images_observer.Font, size_px = Number, color = pixel_buffer.Color, left_px = Number, baseline_px = Number }
--: SvgStep = { discriminator = "SVG", frame = pixel_buffer.Frame, content = call_observer.ObservedContent }
--: BlurredStep = { discriminator = "blurred", frame = pixel_buffer.Frame, image = pixel_buffer_observer.Image, standard_deviation_px = Number, mixing = images.Mixing }
--: ResizedStep = { discriminator = "resized", frame = pixel_buffer.Frame, image = pixel_buffer_observer.Image, kernel = rendering.Smooth, mixing = images.Mixing }
--: MovedStep = { discriminator = "moved", frame = pixel_buffer.Frame, image = pixel_buffer_observer.Image, degrees_clockwise = Number, around_x_px = Number, around_y_px = Number, right_px = Number, down_px = Number, mixing = images.Mixing }
--: CalculatedStep = { discriminator = "calculated", frame = pixel_buffer.Frame, images = List(pixel_buffer_observer.Image), px_per_unit = Number, red = formulas.Formula, green = formulas.Formula, blue = formulas.Formula, opacity = formulas.Formula, mixing = images.Mixing }
--: MixedStep = { discriminator = "mixed", frame = pixel_buffer.Frame, from = pixel_buffer_observer.Image, to = pixel_buffer_observer.Image, share = Number, mask = Optional(pixel_buffer_observer.Image), mixing = images.Mixing }
--: LaidStep = { discriminator = "laid", frame = pixel_buffer.Frame, below = pixel_buffer_observer.Image, above = pixel_buffer_observer.Image, blend = images.Blend, mixing = images.Mixing }
--: Step = OneOf(rendering.NoiseStep, TextStep, SvgStep, BlurredStep, ResizedStep, MovedStep, CalculatedStep, MixedStep, LaidStep)
--: Painter_why_not = { does = "rendering.Painter.why_not", on = rendering.Painter, given = Step, answer = Optional(call_observer.ReturnValue(Optional(String))) }
--: Painter_paint = { does = "rendering.Painter.paint", on = rendering.Painter, given = Step, result = Optional(results.Result(pixel_buffer_observer.Image)) }
--: Call = OneOf(Painter_why_not, Painter_paint, images_observer.Call)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Painter = Optional(Function({ rendering.Painter }, {})), PictureSource = Optional(Function({ images.PictureSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Painter_originals = weak_map() --: is(Painter_originals, Map(rendering.Painter, rendering.Painter))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function animated_values_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(animated_values_observer.Watcher)
	return {  }
end

local function formulas_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(formulas_observer.Watcher)
	return {  }
end
local function kind_formulas_Formula(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.Formula, formulas.Formula))
	return formulas_observer.kinds.Formula(formulas_watcher(watcher))
end

local function pixel_buffer_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(pixel_buffer_observer.Watcher)
	return { keeps_content = watcher.keeps_content }
end
local function kind_pixel_buffer_Frame(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.Frame, pixel_buffer.Frame))
	return pixel_buffer_observer.kinds.Frame(pixel_buffer_watcher(watcher))
end
local function kind_pixel_buffer_Image(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.Image, pixel_buffer_observer.Image))
	return pixel_buffer_observer.kinds.Image(pixel_buffer_watcher(watcher))
end
local function kind_pixel_buffer_Color(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.Color, pixel_buffer.Color))
	return pixel_buffer_observer.kinds.Color(pixel_buffer_watcher(watcher))
end

local function images_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(images_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function images_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(images_observer.Visitor)
	return { PictureSource = visitor.PictureSource }
end
local function kind_images_Mixing(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Mixing, images.Mixing))
	return images_observer.kinds.Mixing(images_watcher(watcher))
end
local function kind_images_Blend(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Blend, images.Blend))
	return images_observer.kinds.Blend(images_watcher(watcher))
end
local function kind_images_Font(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Font, images_observer.Font))
	return images_observer.kinds.Font(images_watcher(watcher))
end

function kinds.NoiseStep(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.NoiseStep, rendering.NoiseStep))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.NoiseStep(value)
	--: is(value, rendering.NoiseStep)
	--: returns(String)
	return call_observer.format_record("NoiseStep", call_observer.format_field("frame", pixel_buffer_observer.texts.Frame(value.frame)) .. call_observer.format_field("seed", call_observer.text_from_number(value.seed)) .. call_observer.format_field("mean", call_observer.text_from_number(value.mean)) .. call_observer.format_field("standard_deviation", call_observer.text_from_number(value.standard_deviation)))
end

function kinds.TextStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.TextStep, TextStep))
	local function create_observed_value(value)
		--: is(value, rendering.TextStep)
		--: returns(TextStep)
		local own = { discriminator = "text", frame = value.frame, text = call_observer.create_content_wrapper(keeps(watcher, "TextStep.text")).create_observed_value(value.text), font = kind_images_Font(watcher).create_observed_value(value.font), size_px = value.size_px, color = value.color, left_px = value.left_px, baseline_px = value.baseline_px } --: is(own, TextStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TextStep(value)
	--: is(value, TextStep)
	--: returns(String)
	return call_observer.format_record("TextStep", call_observer.format_field("frame", pixel_buffer_observer.texts.Frame(value.frame)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("font", images_observer.texts.Font(value.font)) .. call_observer.format_field("size_px", call_observer.text_from_number(value.size_px)) .. call_observer.format_field("color", pixel_buffer_observer.texts.Color(value.color)) .. call_observer.format_field("left_px", call_observer.text_from_number(value.left_px)) .. call_observer.format_field("baseline_px", call_observer.text_from_number(value.baseline_px)))
end

function kinds.SvgStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.SvgStep, SvgStep))
	local function create_observed_value(value)
		--: is(value, rendering.SvgStep)
		--: returns(SvgStep)
		local own = { discriminator = "SVG", frame = value.frame, content = call_observer.create_content_wrapper(keeps(watcher, "SvgStep.content")).create_observed_value(value.content) } --: is(own, SvgStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.SvgStep(value)
	--: is(value, SvgStep)
	--: returns(String)
	return call_observer.format_record("SvgStep", call_observer.format_field("frame", pixel_buffer_observer.texts.Frame(value.frame)) .. call_observer.format_field("content", call_observer.text_from_content(value.content)))
end

function kinds.BlurredStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.BlurredStep, BlurredStep))
	local function create_observed_value(value)
		--: is(value, rendering.BlurredStep)
		--: returns(BlurredStep)
		local own = { discriminator = "blurred", frame = value.frame, image = kind_pixel_buffer_Image(watcher).create_observed_value(value.image), standard_deviation_px = value.standard_deviation_px, mixing = value.mixing } --: is(own, BlurredStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.BlurredStep(value)
	--: is(value, BlurredStep)
	--: returns(String)
	return call_observer.format_record("BlurredStep", call_observer.format_field("frame", pixel_buffer_observer.texts.Frame(value.frame)) .. call_observer.format_field("image", pixel_buffer_observer.texts.Image(value.image)) .. call_observer.format_field("standard_deviation_px", call_observer.text_from_number(value.standard_deviation_px)) .. call_observer.format_field("mixing", images_observer.texts.Mixing(value.mixing)))
end

function kinds.Smooth(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.Smooth, rendering.Smooth))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Smooth(value)
	--: is(value, rendering.Smooth)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.ResizedStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.ResizedStep, ResizedStep))
	local function create_observed_value(value)
		--: is(value, rendering.ResizedStep)
		--: returns(ResizedStep)
		local own = { discriminator = "resized", frame = value.frame, image = kind_pixel_buffer_Image(watcher).create_observed_value(value.image), kernel = value.kernel, mixing = value.mixing } --: is(own, ResizedStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.ResizedStep(value)
	--: is(value, ResizedStep)
	--: returns(String)
	return call_observer.format_record("ResizedStep", call_observer.format_field("frame", pixel_buffer_observer.texts.Frame(value.frame)) .. call_observer.format_field("image", pixel_buffer_observer.texts.Image(value.image)) .. call_observer.format_field("kernel", texts.Smooth(value.kernel)) .. call_observer.format_field("mixing", images_observer.texts.Mixing(value.mixing)))
end

function kinds.MovedStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.MovedStep, MovedStep))
	local function create_observed_value(value)
		--: is(value, rendering.MovedStep)
		--: returns(MovedStep)
		local own = { discriminator = "moved", frame = value.frame, image = kind_pixel_buffer_Image(watcher).create_observed_value(value.image), degrees_clockwise = value.degrees_clockwise, around_x_px = value.around_x_px, around_y_px = value.around_y_px, right_px = value.right_px, down_px = value.down_px, mixing = value.mixing } --: is(own, MovedStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.MovedStep(value)
	--: is(value, MovedStep)
	--: returns(String)
	return call_observer.format_record("MovedStep", call_observer.format_field("frame", pixel_buffer_observer.texts.Frame(value.frame)) .. call_observer.format_field("image", pixel_buffer_observer.texts.Image(value.image)) .. call_observer.format_field("degrees_clockwise", call_observer.text_from_number(value.degrees_clockwise)) .. call_observer.format_field("around_x_px", call_observer.text_from_number(value.around_x_px)) .. call_observer.format_field("around_y_px", call_observer.text_from_number(value.around_y_px)) .. call_observer.format_field("right_px", call_observer.text_from_number(value.right_px)) .. call_observer.format_field("down_px", call_observer.text_from_number(value.down_px)) .. call_observer.format_field("mixing", images_observer.texts.Mixing(value.mixing)))
end

function kinds.CalculatedStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.CalculatedStep, CalculatedStep))
	local function create_observed_value(value)
		--: is(value, rendering.CalculatedStep)
		--: returns(CalculatedStep)
		local own = { discriminator = "calculated", frame = value.frame, images = call_observer.create_list_wrapper(kind_pixel_buffer_Image(watcher)).create_observed_value(value.images), px_per_unit = value.px_per_unit, red = value.red, green = value.green, blue = value.blue, opacity = value.opacity, mixing = value.mixing } --: is(own, CalculatedStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.CalculatedStep(value)
	--: is(value, CalculatedStep)
	--: returns(String)
	return call_observer.format_record("CalculatedStep", call_observer.format_field("frame", pixel_buffer_observer.texts.Frame(value.frame)) .. call_observer.format_field("images", call_observer.create_list_formatter(pixel_buffer_observer.texts.Image)(value.images)) .. call_observer.format_field("px_per_unit", call_observer.text_from_number(value.px_per_unit)) .. call_observer.format_field("red", formulas_observer.texts.Formula(value.red)) .. call_observer.format_field("green", formulas_observer.texts.Formula(value.green)) .. call_observer.format_field("blue", formulas_observer.texts.Formula(value.blue)) .. call_observer.format_field("opacity", formulas_observer.texts.Formula(value.opacity)) .. call_observer.format_field("mixing", images_observer.texts.Mixing(value.mixing)))
end

function kinds.MixedStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.MixedStep, MixedStep))
	local function create_observed_value(value)
		--: is(value, rendering.MixedStep)
		--: returns(MixedStep)
		local own = { discriminator = "mixed", frame = value.frame, from = kind_pixel_buffer_Image(watcher).create_observed_value(value.from), to = kind_pixel_buffer_Image(watcher).create_observed_value(value.to), share = value.share, mask = call_observer.create_optional_wrapper(kind_pixel_buffer_Image(watcher)).create_observed_value(value.mask), mixing = value.mixing } --: is(own, MixedStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.MixedStep(value)
	--: is(value, MixedStep)
	--: returns(String)
	return call_observer.format_record("MixedStep", call_observer.format_field("frame", pixel_buffer_observer.texts.Frame(value.frame)) .. call_observer.format_field("from", pixel_buffer_observer.texts.Image(value.from)) .. call_observer.format_field("to", pixel_buffer_observer.texts.Image(value.to)) .. call_observer.format_field("share", call_observer.text_from_number(value.share)) .. call_observer.format_field("mask", call_observer.create_optional_formatter(pixel_buffer_observer.texts.Image)(value.mask)) .. call_observer.format_field("mixing", images_observer.texts.Mixing(value.mixing)))
end

function kinds.LaidStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.LaidStep, LaidStep))
	local function create_observed_value(value)
		--: is(value, rendering.LaidStep)
		--: returns(LaidStep)
		local own = { discriminator = "laid", frame = value.frame, below = kind_pixel_buffer_Image(watcher).create_observed_value(value.below), above = kind_pixel_buffer_Image(watcher).create_observed_value(value.above), blend = value.blend, mixing = value.mixing } --: is(own, LaidStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.LaidStep(value)
	--: is(value, LaidStep)
	--: returns(String)
	return call_observer.format_record("LaidStep", call_observer.format_field("frame", pixel_buffer_observer.texts.Frame(value.frame)) .. call_observer.format_field("below", pixel_buffer_observer.texts.Image(value.below)) .. call_observer.format_field("above", pixel_buffer_observer.texts.Image(value.above)) .. call_observer.format_field("blend", images_observer.texts.Blend(value.blend)) .. call_observer.format_field("mixing", images_observer.texts.Mixing(value.mixing)))
end

function kinds.Step(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.Step, Step))
	local function create_observed_value(value)
		--: is(value, rendering.Step)
		--: returns(Step)
		if value.discriminator == "noise" then return kinds.NoiseStep(watcher).create_observed_value(value)
		elseif value.discriminator == "text" then return kinds.TextStep(watcher).create_observed_value(value)
		elseif value.discriminator == "SVG" then return kinds.SvgStep(watcher).create_observed_value(value)
		elseif value.discriminator == "blurred" then return kinds.BlurredStep(watcher).create_observed_value(value)
		elseif value.discriminator == "resized" then return kinds.ResizedStep(watcher).create_observed_value(value)
		elseif value.discriminator == "moved" then return kinds.MovedStep(watcher).create_observed_value(value)
		elseif value.discriminator == "calculated" then return kinds.CalculatedStep(watcher).create_observed_value(value)
		elseif value.discriminator == "mixed" then return kinds.MixedStep(watcher).create_observed_value(value)
		else return kinds.LaidStep(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Step(value)
	--: is(value, Step)
	--: returns(String)
		if value.discriminator == "noise" then return texts.NoiseStep(value)
		elseif value.discriminator == "text" then return texts.TextStep(value)
		elseif value.discriminator == "SVG" then return texts.SvgStep(value)
		elseif value.discriminator == "blurred" then return texts.BlurredStep(value)
		elseif value.discriminator == "resized" then return texts.ResizedStep(value)
		elseif value.discriminator == "moved" then return texts.MovedStep(value)
		elseif value.discriminator == "calculated" then return texts.CalculatedStep(value)
		elseif value.discriminator == "mixed" then return texts.MixedStep(value)
		else return texts.LaidStep(value) end
end

function kinds.Painter(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.Painter, rendering.Painter))
	local function unwrap(value)
		--: is(value, rendering.Painter)
		--: returns(rendering.Painter)
		return Painter_originals[value] or value
	end
	local function wrap(value)
		--: is(value, rendering.Painter)
		--: returns(rendering.Painter)
		local own_why_not = value.why_not
		local own_paint = value.paint
		local kept = {} --: is(kept, List(rendering.Painter))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			most_off = value.most_off,
			why_not = function(given)
			local given_noted = kinds.Step(watcher).create_observed_value(given)
			return call_observer.wrap_sync_function(function() return own_why_not(kinds.Step(watcher).unwrap(given)) end, call_observer.create_optional_wrapper(call_observer.text_wrapper), watcher.began, function(answer)
				local call = { does = "rendering.Painter.why_not", on = on(), given = given_noted, answer = answer } --: is(call, Painter_why_not)
				return call
			end)()
		end,
			paint = function(given, told)
			local given_noted = kinds.Step(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_paint(kinds.Step(watcher).unwrap(given), own_told) end, kind_pixel_buffer_Image(watcher), watcher.began, function(result)
				local call = { does = "rendering.Painter.paint", on = on(), given = given_noted, result = result } --: is(call, Painter_paint)
				return call
			end)(told)
		end,
		} --: is(wrapped, rendering.Painter)
		kept[1] = wrapped
		Painter_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Painter(value)
	--: is(value, rendering.Painter)
	--: returns(String)
	return call_observer.format_record("Painter", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("most_off", call_observer.text_from_number(value.most_off)))
end
function walks.Painter(value, visitor)
	--: is(value, rendering.Painter)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Painter
	if take then take(value) end
end

function M.Painter(value, watcher)
	--: is(value, rendering.Painter)
	--: is(watcher, Watcher)
	--: returns(rendering.Painter)
	return kinds.Painter(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "images.PictureSource.read" then
		images_observer.visit(call, images_visitor(visitor))
	elseif call.does == "rendering.Painter.why_not" then
		walks.Painter(call.on, visitor)
	else
		walks.Painter(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "images.PictureSource.read" then
		return images_observer.to_text(call)
	elseif call.does == "rendering.Painter.why_not" then
		return texts.Painter(call.on) .. ": why_not" .. "(" .. texts.Step(call.given) .. ")" .. call_observer.create_return_value_formatter(call_observer.create_optional_formatter(call_observer.quote_text))(call.answer)
	else
		return texts.Painter(call.on) .. ": paint(" .. texts.Step(call.given) .. ")" .. call_observer.create_result_formatter(pixel_buffer_observer.texts.Image)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
