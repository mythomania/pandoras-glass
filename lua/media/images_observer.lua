-- From lua/media/images.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local images = require("media.images")
local results = require("results")
local call_observer = require("call_observer")
local animated_values = require("media.animated_values")
local animated_values_observer = require("media.animated_values_observer")
local formulas = require("media.formulas")
local formulas_observer = require("media.formulas_observer")
local pixel_buffer = require("media.pixel_buffer")
local pixel_buffer_observer = require("media.pixel_buffer_observer")

--: Place = OneOf("Font.content", "Image.values", "Svg.content", "Text.text")
--: Font = { content = call_observer.ObservedContent }
--: Text = { discriminator = "text", text = call_observer.ObservedContent, font = Font, size_px = Number, color = pixel_buffer.Color, left_px = Number, baseline_px = Number }
--: Svg = { discriminator = "SVG", content = call_observer.ObservedContent, width_px = Number, height_px = Number }
--: Framed = { discriminator = "framed", picture = Picture, left_px = animated_values.Value, top_px = animated_values.Value, width_px = animated_values.Value, height_px = animated_values.Value }
--: Moved = { discriminator = "moved", picture = Picture, right_px = animated_values.Value, down_px = animated_values.Value, mixing = Optional(images.Mixing) }
--: Flipped = { discriminator = "flipped", picture = Picture, exchanged = OneOf("left and right", "top and bottom") }
--: Turned = { discriminator = "turned", picture = Picture, degrees_clockwise = animated_values.Value, mixing = Optional(images.Mixing) }
--: Resized = { discriminator = "resized", picture = Picture, width_px = Number, height_px = Number, kernel = Optional(images.Kernel), mixing = Optional(images.Mixing) }
--: Blurred = { discriminator = "blurred", picture = Picture, standard_deviation_px = animated_values.Value, edges = Optional(OneOf("go on", "transparent")), mixing = Optional(images.Mixing) }
--: Sharpened = { discriminator = "sharpened", picture = Picture, standard_deviation_px = animated_values.Value, amount = animated_values.Value, mixing = Optional(images.Mixing) }
--: Recolored = { discriminator = "recolored", picture = Picture, brightness = animated_values.Value, contrast = animated_values.Value, saturation = animated_values.Value, mixing = Optional(images.Mixing) }
--: Faded = { discriminator = "faded", picture = Picture, opacity = animated_values.Value }
--: InTime = { discriminator = "in time", picture = Picture, from_seconds = Number, speed = Number }
--: Laid = { discriminator = "laid", below = Picture, above = Picture, blend = Optional(images.Blend), mixing = Optional(images.Mixing) }
--: Mixed = { discriminator = "mixed", from = Picture, to = Picture, share = animated_values.Value, mask = Optional(Picture), mixing = Optional(images.Mixing) }
--: Part = { picture = Picture, seconds = Optional(Number) }
--: Sequence = { discriminator = "sequence", parts = List(Part) }
--: Calculated = { discriminator = "calculated", pictures = List(Picture), red = formulas.Formula, green = formulas.Formula, blue = formulas.Formula, opacity = Optional(formulas.Formula), mixing = Optional(images.Mixing) }
--: Picture = OneOf(images.Given, images.Plain, images.Gradient, images.Noise, Text, Svg, Framed, Moved, Flipped, Turned, Resized, Blurred, Sharpened, Recolored, Faded, InTime, Laid, Mixed, Sequence, Calculated)
--: Call = { does = "images.PictureSource.read", on = images.PictureSource, given = Number, result = Optional(results.Result(pixel_buffer_observer.Image)) }
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { PictureSource = Optional(Function({ images.PictureSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local PictureSource_originals = weak_map() --: is(PictureSource_originals, Map(images.PictureSource, images.PictureSource))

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
local function kind_animated_values_Value(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(animated_values.Value, animated_values.Value))
	return animated_values_observer.kinds.Value(animated_values_watcher(watcher))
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

function kinds.Mixing(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(images.Mixing, images.Mixing))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Mixing(value)
	--: is(value, images.Mixing)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Kernel(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(images.Kernel, images.Kernel))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Kernel(value)
	--: is(value, images.Kernel)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Blend(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(images.Blend, images.Blend))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Blend(value)
	--: is(value, images.Blend)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.PictureSource(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.PictureSource, images.PictureSource))
	local function unwrap(value)
		--: is(value, images.PictureSource)
		--: returns(images.PictureSource)
		return PictureSource_originals[value] or value
	end
	local function wrap(value)
		--: is(value, images.PictureSource)
		--: returns(images.PictureSource)
		local own_read = value.read
		local kept = {} --: is(kept, List(images.PictureSource))
		local function on() return kept[1] or value end
		local wrapped = {
			width_px = value.width_px,
			height_px = value.height_px,
			seconds = value.seconds,
			read = function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_read(call_observer.number_wrapper.unwrap(given), own_told) end, kind_pixel_buffer_Image(watcher), watcher.began, function(result)
				local call = { does = "images.PictureSource.read", on = on(), given = given_noted, result = result } --: is(call, Call)
				return call
			end)(told)
		end,
		} --: is(wrapped, images.PictureSource)
		kept[1] = wrapped
		PictureSource_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.PictureSource(value)
	--: is(value, images.PictureSource)
	--: returns(String)
	return call_observer.format_record("PictureSource", call_observer.format_field("width_px", call_observer.text_from_number(value.width_px)) .. call_observer.format_field("height_px", call_observer.text_from_number(value.height_px)) .. call_observer.format_field("seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.seconds)))
end
function walks.PictureSource(value, visitor)
	--: is(value, images.PictureSource)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.PictureSource
	if take then take(value) end
end

function kinds.Font(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Font, Font))
	local function create_observed_value(value)
		--: is(value, images.Font)
		--: returns(Font)
		local own = { content = call_observer.create_content_wrapper(keeps(watcher, "Font.content")).create_observed_value(value.content) } --: is(own, Font)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Font(value)
	--: is(value, Font)
	--: returns(String)
	return call_observer.format_record("Font", call_observer.format_field("content", call_observer.text_from_content(value.content)))
end

function kinds.Stop(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(images.Stop, images.Stop))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Stop(value)
	--: is(value, images.Stop)
	--: returns(String)
	return call_observer.format_record("Stop", call_observer.format_field("at", call_observer.text_from_number(value.at)) .. call_observer.format_field("color", pixel_buffer_observer.texts.Color(value.color)))
end

function kinds.Given(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Given, images.Given))
	local function unwrap(value)
		--: is(value, images.Given)
		--: returns(images.Given)
		return { discriminator = "given", source = kinds.PictureSource(watcher).unwrap(value.source) }
	end
	local function wrap(value)
		--: is(value, images.Given)
		--: returns(images.Given)
		return {
			discriminator = "given",
			source = kinds.PictureSource(watcher).wrap(value.source),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Given(value)
	--: is(value, images.Given)
	--: returns(String)
	return call_observer.format_record("Given", call_observer.format_field("source", texts.PictureSource(value.source)))
end
function walks.Given(value, visitor)
	--: is(value, images.Given)
	--: is(visitor, Visitor)
	--: returns()
	walks.PictureSource(value.source, visitor)
end

function kinds.Plain(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(images.Plain, images.Plain))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Plain(value)
	--: is(value, images.Plain)
	--: returns(String)
	return call_observer.format_record("Plain", call_observer.format_field("color", pixel_buffer_observer.texts.Color(value.color)))
end

function kinds.Gradient(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(images.Gradient, images.Gradient))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Gradient(value)
	--: is(value, images.Gradient)
	--: returns(String)
	return call_observer.format_record("Gradient", call_observer.format_field("shape", call_observer.quote_text(value.shape)) .. call_observer.format_field("from_x_px", animated_values_observer.texts.Value(value.from_x_px)) .. call_observer.format_field("from_y_px", animated_values_observer.texts.Value(value.from_y_px)) .. call_observer.format_field("to_x_px", animated_values_observer.texts.Value(value.to_x_px)) .. call_observer.format_field("to_y_px", animated_values_observer.texts.Value(value.to_y_px)) .. call_observer.format_field("stops", call_observer.create_list_formatter(texts.Stop)(value.stops)) .. call_observer.format_field("mixing", call_observer.create_optional_formatter(texts.Mixing)(value.mixing)))
end

function kinds.Noise(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(images.Noise, images.Noise))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Noise(value)
	--: is(value, images.Noise)
	--: returns(String)
	return call_observer.format_record("Noise", call_observer.format_field("seed", call_observer.text_from_number(value.seed)) .. call_observer.format_field("mean", call_observer.text_from_number(value.mean)) .. call_observer.format_field("standard_deviation", call_observer.text_from_number(value.standard_deviation)))
end

function kinds.Text(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Text, Text))
	local function create_observed_value(value)
		--: is(value, images.Text)
		--: returns(Text)
		local own = { discriminator = "text", text = call_observer.create_content_wrapper(keeps(watcher, "Text.text")).create_observed_value(value.text), font = kinds.Font(watcher).create_observed_value(value.font), size_px = value.size_px, color = value.color, left_px = value.left_px, baseline_px = value.baseline_px } --: is(own, Text)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Text(value)
	--: is(value, Text)
	--: returns(String)
	return call_observer.format_record("Text", call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("font", texts.Font(value.font)) .. call_observer.format_field("size_px", call_observer.text_from_number(value.size_px)) .. call_observer.format_field("color", pixel_buffer_observer.texts.Color(value.color)) .. call_observer.format_field("left_px", call_observer.text_from_number(value.left_px)) .. call_observer.format_field("baseline_px", call_observer.text_from_number(value.baseline_px)))
end

function kinds.Svg(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Svg, Svg))
	local function create_observed_value(value)
		--: is(value, images.Svg)
		--: returns(Svg)
		local own = { discriminator = "SVG", content = call_observer.create_content_wrapper(keeps(watcher, "Svg.content")).create_observed_value(value.content), width_px = value.width_px, height_px = value.height_px } --: is(own, Svg)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Svg(value)
	--: is(value, Svg)
	--: returns(String)
	return call_observer.format_record("Svg", call_observer.format_field("content", call_observer.text_from_content(value.content)) .. call_observer.format_field("width_px", call_observer.text_from_number(value.width_px)) .. call_observer.format_field("height_px", call_observer.text_from_number(value.height_px)))
end

function kinds.Framed(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Framed, Framed))
	local function create_observed_value(value)
		--: is(value, images.Framed)
		--: returns(Framed)
		local own = { discriminator = "framed", picture = kinds.Picture(watcher).create_observed_value(value.picture), left_px = value.left_px, top_px = value.top_px, width_px = value.width_px, height_px = value.height_px } --: is(own, Framed)
		return own
	end
	local function unwrap(value)
		--: is(value, images.Framed)
		--: returns(images.Framed)
		return { discriminator = "framed", picture = kinds.Picture(watcher).unwrap(value.picture), left_px = value.left_px, top_px = value.top_px, width_px = value.width_px, height_px = value.height_px }
	end
	local function wrap(value)
		--: is(value, images.Framed)
		--: returns(images.Framed)
		return {
			discriminator = "framed",
			picture = kinds.Picture(watcher).wrap(value.picture),
			left_px = value.left_px,
			top_px = value.top_px,
			width_px = value.width_px,
			height_px = value.height_px,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Framed(value)
	--: is(value, Framed)
	--: returns(String)
	return call_observer.format_record("Framed", call_observer.format_field("picture", texts.Picture(value.picture)) .. call_observer.format_field("left_px", animated_values_observer.texts.Value(value.left_px)) .. call_observer.format_field("top_px", animated_values_observer.texts.Value(value.top_px)) .. call_observer.format_field("width_px", animated_values_observer.texts.Value(value.width_px)) .. call_observer.format_field("height_px", animated_values_observer.texts.Value(value.height_px)))
end
function walks.Framed(value, visitor)
	--: is(value, Framed)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.picture, visitor)
end

function kinds.Moved(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Moved, Moved))
	local function create_observed_value(value)
		--: is(value, images.Moved)
		--: returns(Moved)
		local own = { discriminator = "moved", picture = kinds.Picture(watcher).create_observed_value(value.picture), right_px = value.right_px, down_px = value.down_px, mixing = value.mixing } --: is(own, Moved)
		return own
	end
	local function unwrap(value)
		--: is(value, images.Moved)
		--: returns(images.Moved)
		return { discriminator = "moved", picture = kinds.Picture(watcher).unwrap(value.picture), right_px = value.right_px, down_px = value.down_px, mixing = value.mixing }
	end
	local function wrap(value)
		--: is(value, images.Moved)
		--: returns(images.Moved)
		return {
			discriminator = "moved",
			picture = kinds.Picture(watcher).wrap(value.picture),
			right_px = value.right_px,
			down_px = value.down_px,
			mixing = value.mixing,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Moved(value)
	--: is(value, Moved)
	--: returns(String)
	return call_observer.format_record("Moved", call_observer.format_field("picture", texts.Picture(value.picture)) .. call_observer.format_field("right_px", animated_values_observer.texts.Value(value.right_px)) .. call_observer.format_field("down_px", animated_values_observer.texts.Value(value.down_px)) .. call_observer.format_field("mixing", call_observer.create_optional_formatter(texts.Mixing)(value.mixing)))
end
function walks.Moved(value, visitor)
	--: is(value, Moved)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.picture, visitor)
end

function kinds.Flipped(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Flipped, Flipped))
	local function create_observed_value(value)
		--: is(value, images.Flipped)
		--: returns(Flipped)
		local own = { discriminator = "flipped", picture = kinds.Picture(watcher).create_observed_value(value.picture), exchanged = value.exchanged } --: is(own, Flipped)
		return own
	end
	local function unwrap(value)
		--: is(value, images.Flipped)
		--: returns(images.Flipped)
		return { discriminator = "flipped", picture = kinds.Picture(watcher).unwrap(value.picture), exchanged = value.exchanged }
	end
	local function wrap(value)
		--: is(value, images.Flipped)
		--: returns(images.Flipped)
		return {
			discriminator = "flipped",
			picture = kinds.Picture(watcher).wrap(value.picture),
			exchanged = value.exchanged,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Flipped(value)
	--: is(value, Flipped)
	--: returns(String)
	return call_observer.format_record("Flipped", call_observer.format_field("picture", texts.Picture(value.picture)) .. call_observer.format_field("exchanged", call_observer.quote_text(value.exchanged)))
end
function walks.Flipped(value, visitor)
	--: is(value, Flipped)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.picture, visitor)
end

function kinds.Turned(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Turned, Turned))
	local function create_observed_value(value)
		--: is(value, images.Turned)
		--: returns(Turned)
		local own = { discriminator = "turned", picture = kinds.Picture(watcher).create_observed_value(value.picture), degrees_clockwise = value.degrees_clockwise, mixing = value.mixing } --: is(own, Turned)
		return own
	end
	local function unwrap(value)
		--: is(value, images.Turned)
		--: returns(images.Turned)
		return { discriminator = "turned", picture = kinds.Picture(watcher).unwrap(value.picture), degrees_clockwise = value.degrees_clockwise, mixing = value.mixing }
	end
	local function wrap(value)
		--: is(value, images.Turned)
		--: returns(images.Turned)
		return {
			discriminator = "turned",
			picture = kinds.Picture(watcher).wrap(value.picture),
			degrees_clockwise = value.degrees_clockwise,
			mixing = value.mixing,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Turned(value)
	--: is(value, Turned)
	--: returns(String)
	return call_observer.format_record("Turned", call_observer.format_field("picture", texts.Picture(value.picture)) .. call_observer.format_field("degrees_clockwise", animated_values_observer.texts.Value(value.degrees_clockwise)) .. call_observer.format_field("mixing", call_observer.create_optional_formatter(texts.Mixing)(value.mixing)))
end
function walks.Turned(value, visitor)
	--: is(value, Turned)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.picture, visitor)
end

function kinds.Resized(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Resized, Resized))
	local function create_observed_value(value)
		--: is(value, images.Resized)
		--: returns(Resized)
		local own = { discriminator = "resized", picture = kinds.Picture(watcher).create_observed_value(value.picture), width_px = value.width_px, height_px = value.height_px, kernel = value.kernel, mixing = value.mixing } --: is(own, Resized)
		return own
	end
	local function unwrap(value)
		--: is(value, images.Resized)
		--: returns(images.Resized)
		return { discriminator = "resized", picture = kinds.Picture(watcher).unwrap(value.picture), width_px = value.width_px, height_px = value.height_px, kernel = value.kernel, mixing = value.mixing }
	end
	local function wrap(value)
		--: is(value, images.Resized)
		--: returns(images.Resized)
		return {
			discriminator = "resized",
			picture = kinds.Picture(watcher).wrap(value.picture),
			width_px = value.width_px,
			height_px = value.height_px,
			kernel = value.kernel,
			mixing = value.mixing,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Resized(value)
	--: is(value, Resized)
	--: returns(String)
	return call_observer.format_record("Resized", call_observer.format_field("picture", texts.Picture(value.picture)) .. call_observer.format_field("width_px", call_observer.text_from_number(value.width_px)) .. call_observer.format_field("height_px", call_observer.text_from_number(value.height_px)) .. call_observer.format_field("kernel", call_observer.create_optional_formatter(texts.Kernel)(value.kernel)) .. call_observer.format_field("mixing", call_observer.create_optional_formatter(texts.Mixing)(value.mixing)))
end
function walks.Resized(value, visitor)
	--: is(value, Resized)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.picture, visitor)
end

function kinds.Blurred(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Blurred, Blurred))
	local function create_observed_value(value)
		--: is(value, images.Blurred)
		--: returns(Blurred)
		local own = { discriminator = "blurred", picture = kinds.Picture(watcher).create_observed_value(value.picture), standard_deviation_px = value.standard_deviation_px, edges = value.edges, mixing = value.mixing } --: is(own, Blurred)
		return own
	end
	local function unwrap(value)
		--: is(value, images.Blurred)
		--: returns(images.Blurred)
		return { discriminator = "blurred", picture = kinds.Picture(watcher).unwrap(value.picture), standard_deviation_px = value.standard_deviation_px, edges = value.edges, mixing = value.mixing }
	end
	local function wrap(value)
		--: is(value, images.Blurred)
		--: returns(images.Blurred)
		return {
			discriminator = "blurred",
			picture = kinds.Picture(watcher).wrap(value.picture),
			standard_deviation_px = value.standard_deviation_px,
			edges = value.edges,
			mixing = value.mixing,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Blurred(value)
	--: is(value, Blurred)
	--: returns(String)
	return call_observer.format_record("Blurred", call_observer.format_field("picture", texts.Picture(value.picture)) .. call_observer.format_field("standard_deviation_px", animated_values_observer.texts.Value(value.standard_deviation_px)) .. call_observer.format_field("edges", call_observer.create_optional_formatter(call_observer.quote_text)(value.edges)) .. call_observer.format_field("mixing", call_observer.create_optional_formatter(texts.Mixing)(value.mixing)))
end
function walks.Blurred(value, visitor)
	--: is(value, Blurred)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.picture, visitor)
end

function kinds.Sharpened(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Sharpened, Sharpened))
	local function create_observed_value(value)
		--: is(value, images.Sharpened)
		--: returns(Sharpened)
		local own = { discriminator = "sharpened", picture = kinds.Picture(watcher).create_observed_value(value.picture), standard_deviation_px = value.standard_deviation_px, amount = value.amount, mixing = value.mixing } --: is(own, Sharpened)
		return own
	end
	local function unwrap(value)
		--: is(value, images.Sharpened)
		--: returns(images.Sharpened)
		return { discriminator = "sharpened", picture = kinds.Picture(watcher).unwrap(value.picture), standard_deviation_px = value.standard_deviation_px, amount = value.amount, mixing = value.mixing }
	end
	local function wrap(value)
		--: is(value, images.Sharpened)
		--: returns(images.Sharpened)
		return {
			discriminator = "sharpened",
			picture = kinds.Picture(watcher).wrap(value.picture),
			standard_deviation_px = value.standard_deviation_px,
			amount = value.amount,
			mixing = value.mixing,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Sharpened(value)
	--: is(value, Sharpened)
	--: returns(String)
	return call_observer.format_record("Sharpened", call_observer.format_field("picture", texts.Picture(value.picture)) .. call_observer.format_field("standard_deviation_px", animated_values_observer.texts.Value(value.standard_deviation_px)) .. call_observer.format_field("amount", animated_values_observer.texts.Value(value.amount)) .. call_observer.format_field("mixing", call_observer.create_optional_formatter(texts.Mixing)(value.mixing)))
end
function walks.Sharpened(value, visitor)
	--: is(value, Sharpened)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.picture, visitor)
end

function kinds.Recolored(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Recolored, Recolored))
	local function create_observed_value(value)
		--: is(value, images.Recolored)
		--: returns(Recolored)
		local own = { discriminator = "recolored", picture = kinds.Picture(watcher).create_observed_value(value.picture), brightness = value.brightness, contrast = value.contrast, saturation = value.saturation, mixing = value.mixing } --: is(own, Recolored)
		return own
	end
	local function unwrap(value)
		--: is(value, images.Recolored)
		--: returns(images.Recolored)
		return { discriminator = "recolored", picture = kinds.Picture(watcher).unwrap(value.picture), brightness = value.brightness, contrast = value.contrast, saturation = value.saturation, mixing = value.mixing }
	end
	local function wrap(value)
		--: is(value, images.Recolored)
		--: returns(images.Recolored)
		return {
			discriminator = "recolored",
			picture = kinds.Picture(watcher).wrap(value.picture),
			brightness = value.brightness,
			contrast = value.contrast,
			saturation = value.saturation,
			mixing = value.mixing,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Recolored(value)
	--: is(value, Recolored)
	--: returns(String)
	return call_observer.format_record("Recolored", call_observer.format_field("picture", texts.Picture(value.picture)) .. call_observer.format_field("brightness", animated_values_observer.texts.Value(value.brightness)) .. call_observer.format_field("contrast", animated_values_observer.texts.Value(value.contrast)) .. call_observer.format_field("saturation", animated_values_observer.texts.Value(value.saturation)) .. call_observer.format_field("mixing", call_observer.create_optional_formatter(texts.Mixing)(value.mixing)))
end
function walks.Recolored(value, visitor)
	--: is(value, Recolored)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.picture, visitor)
end

function kinds.Faded(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Faded, Faded))
	local function create_observed_value(value)
		--: is(value, images.Faded)
		--: returns(Faded)
		local own = { discriminator = "faded", picture = kinds.Picture(watcher).create_observed_value(value.picture), opacity = value.opacity } --: is(own, Faded)
		return own
	end
	local function unwrap(value)
		--: is(value, images.Faded)
		--: returns(images.Faded)
		return { discriminator = "faded", picture = kinds.Picture(watcher).unwrap(value.picture), opacity = value.opacity }
	end
	local function wrap(value)
		--: is(value, images.Faded)
		--: returns(images.Faded)
		return {
			discriminator = "faded",
			picture = kinds.Picture(watcher).wrap(value.picture),
			opacity = value.opacity,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Faded(value)
	--: is(value, Faded)
	--: returns(String)
	return call_observer.format_record("Faded", call_observer.format_field("picture", texts.Picture(value.picture)) .. call_observer.format_field("opacity", animated_values_observer.texts.Value(value.opacity)))
end
function walks.Faded(value, visitor)
	--: is(value, Faded)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.picture, visitor)
end

function kinds.InTime(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.InTime, InTime))
	local function create_observed_value(value)
		--: is(value, images.InTime)
		--: returns(InTime)
		local own = { discriminator = "in time", picture = kinds.Picture(watcher).create_observed_value(value.picture), from_seconds = value.from_seconds, speed = value.speed } --: is(own, InTime)
		return own
	end
	local function unwrap(value)
		--: is(value, images.InTime)
		--: returns(images.InTime)
		return { discriminator = "in time", picture = kinds.Picture(watcher).unwrap(value.picture), from_seconds = value.from_seconds, speed = value.speed }
	end
	local function wrap(value)
		--: is(value, images.InTime)
		--: returns(images.InTime)
		return {
			discriminator = "in time",
			picture = kinds.Picture(watcher).wrap(value.picture),
			from_seconds = value.from_seconds,
			speed = value.speed,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.InTime(value)
	--: is(value, InTime)
	--: returns(String)
	return call_observer.format_record("InTime", call_observer.format_field("picture", texts.Picture(value.picture)) .. call_observer.format_field("from_seconds", call_observer.text_from_number(value.from_seconds)) .. call_observer.format_field("speed", call_observer.text_from_number(value.speed)))
end
function walks.InTime(value, visitor)
	--: is(value, InTime)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.picture, visitor)
end

function kinds.Laid(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Laid, Laid))
	local function create_observed_value(value)
		--: is(value, images.Laid)
		--: returns(Laid)
		local own = { discriminator = "laid", below = kinds.Picture(watcher).create_observed_value(value.below), above = kinds.Picture(watcher).create_observed_value(value.above), blend = value.blend, mixing = value.mixing } --: is(own, Laid)
		return own
	end
	local function unwrap(value)
		--: is(value, images.Laid)
		--: returns(images.Laid)
		return { discriminator = "laid", below = kinds.Picture(watcher).unwrap(value.below), above = kinds.Picture(watcher).unwrap(value.above), blend = value.blend, mixing = value.mixing }
	end
	local function wrap(value)
		--: is(value, images.Laid)
		--: returns(images.Laid)
		return {
			discriminator = "laid",
			below = kinds.Picture(watcher).wrap(value.below),
			above = kinds.Picture(watcher).wrap(value.above),
			blend = value.blend,
			mixing = value.mixing,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Laid(value)
	--: is(value, Laid)
	--: returns(String)
	return call_observer.format_record("Laid", call_observer.format_field("below", texts.Picture(value.below)) .. call_observer.format_field("above", texts.Picture(value.above)) .. call_observer.format_field("blend", call_observer.create_optional_formatter(texts.Blend)(value.blend)) .. call_observer.format_field("mixing", call_observer.create_optional_formatter(texts.Mixing)(value.mixing)))
end
function walks.Laid(value, visitor)
	--: is(value, Laid)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.below, visitor)
	walks.Picture(value.above, visitor)
end

function kinds.Mixed(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Mixed, Mixed))
	local function create_observed_value(value)
		--: is(value, images.Mixed)
		--: returns(Mixed)
		local own = { discriminator = "mixed", from = kinds.Picture(watcher).create_observed_value(value.from), to = kinds.Picture(watcher).create_observed_value(value.to), share = value.share, mask = call_observer.create_optional_wrapper(kinds.Picture(watcher)).create_observed_value(value.mask), mixing = value.mixing } --: is(own, Mixed)
		return own
	end
	local function unwrap(value)
		--: is(value, images.Mixed)
		--: returns(images.Mixed)
		return { discriminator = "mixed", from = kinds.Picture(watcher).unwrap(value.from), to = kinds.Picture(watcher).unwrap(value.to), share = value.share, mask = call_observer.create_optional_wrapper(kinds.Picture(watcher)).unwrap(value.mask), mixing = value.mixing }
	end
	local function wrap(value)
		--: is(value, images.Mixed)
		--: returns(images.Mixed)
		return {
			discriminator = "mixed",
			from = kinds.Picture(watcher).wrap(value.from),
			to = kinds.Picture(watcher).wrap(value.to),
			share = value.share,
			mask = call_observer.create_optional_wrapper(kinds.Picture(watcher)).wrap(value.mask),
			mixing = value.mixing,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Mixed(value)
	--: is(value, Mixed)
	--: returns(String)
	return call_observer.format_record("Mixed", call_observer.format_field("from", texts.Picture(value.from)) .. call_observer.format_field("to", texts.Picture(value.to)) .. call_observer.format_field("share", animated_values_observer.texts.Value(value.share)) .. call_observer.format_field("mask", call_observer.create_optional_formatter(texts.Picture)(value.mask)) .. call_observer.format_field("mixing", call_observer.create_optional_formatter(texts.Mixing)(value.mixing)))
end
function walks.Mixed(value, visitor)
	--: is(value, Mixed)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.from, visitor)
	walks.Picture(value.to, visitor)
	call_observer.walk_optional(walks.Picture)(value.mask, visitor)
end

function kinds.Part(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Part, Part))
	local function create_observed_value(value)
		--: is(value, images.Part)
		--: returns(Part)
		local own = { picture = kinds.Picture(watcher).create_observed_value(value.picture), seconds = value.seconds } --: is(own, Part)
		return own
	end
	local function unwrap(value)
		--: is(value, images.Part)
		--: returns(images.Part)
		return { picture = kinds.Picture(watcher).unwrap(value.picture), seconds = value.seconds }
	end
	local function wrap(value)
		--: is(value, images.Part)
		--: returns(images.Part)
		return {
			picture = kinds.Picture(watcher).wrap(value.picture),
			seconds = value.seconds,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Part(value)
	--: is(value, Part)
	--: returns(String)
	return call_observer.format_record("Part", call_observer.format_field("picture", texts.Picture(value.picture)) .. call_observer.format_field("seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.seconds)))
end
function walks.Part(value, visitor)
	--: is(value, Part)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.picture, visitor)
end

function kinds.Sequence(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Sequence, Sequence))
	local function create_observed_value(value)
		--: is(value, images.Sequence)
		--: returns(Sequence)
		local own = { discriminator = "sequence", parts = call_observer.create_list_wrapper(kinds.Part(watcher)).create_observed_value(value.parts) } --: is(own, Sequence)
		return own
	end
	local function unwrap(value)
		--: is(value, images.Sequence)
		--: returns(images.Sequence)
		return { discriminator = "sequence", parts = call_observer.create_list_wrapper(kinds.Part(watcher)).unwrap(value.parts) }
	end
	local function wrap(value)
		--: is(value, images.Sequence)
		--: returns(images.Sequence)
		return {
			discriminator = "sequence",
			parts = call_observer.create_list_wrapper(kinds.Part(watcher)).wrap(value.parts),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Sequence(value)
	--: is(value, Sequence)
	--: returns(String)
	return call_observer.format_record("Sequence", call_observer.format_field("parts", call_observer.create_list_formatter(texts.Part)(value.parts)))
end
function walks.Sequence(value, visitor)
	--: is(value, Sequence)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_list(walks.Part)(value.parts, visitor)
end

function kinds.Calculated(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Calculated, Calculated))
	local function create_observed_value(value)
		--: is(value, images.Calculated)
		--: returns(Calculated)
		local own = { discriminator = "calculated", pictures = call_observer.create_list_wrapper(kinds.Picture(watcher)).create_observed_value(value.pictures), red = value.red, green = value.green, blue = value.blue, opacity = value.opacity, mixing = value.mixing } --: is(own, Calculated)
		return own
	end
	local function unwrap(value)
		--: is(value, images.Calculated)
		--: returns(images.Calculated)
		return { discriminator = "calculated", pictures = call_observer.create_list_wrapper(kinds.Picture(watcher)).unwrap(value.pictures), red = value.red, green = value.green, blue = value.blue, opacity = value.opacity, mixing = value.mixing }
	end
	local function wrap(value)
		--: is(value, images.Calculated)
		--: returns(images.Calculated)
		return {
			discriminator = "calculated",
			pictures = call_observer.create_list_wrapper(kinds.Picture(watcher)).wrap(value.pictures),
			red = value.red,
			green = value.green,
			blue = value.blue,
			opacity = value.opacity,
			mixing = value.mixing,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Calculated(value)
	--: is(value, Calculated)
	--: returns(String)
	return call_observer.format_record("Calculated", call_observer.format_field("pictures", call_observer.create_list_formatter(texts.Picture)(value.pictures)) .. call_observer.format_field("red", formulas_observer.texts.Formula(value.red)) .. call_observer.format_field("green", formulas_observer.texts.Formula(value.green)) .. call_observer.format_field("blue", formulas_observer.texts.Formula(value.blue)) .. call_observer.format_field("opacity", call_observer.create_optional_formatter(formulas_observer.texts.Formula)(value.opacity)) .. call_observer.format_field("mixing", call_observer.create_optional_formatter(texts.Mixing)(value.mixing)))
end
function walks.Calculated(value, visitor)
	--: is(value, Calculated)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_list(walks.Picture)(value.pictures, visitor)
end

function kinds.Picture(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Picture, Picture))
	local function create_observed_value(value)
		--: is(value, images.Picture)
		--: returns(Picture)
		if value.discriminator == "given" then return kinds.Given(watcher).create_observed_value(value)
		elseif value.discriminator == "color" then return kinds.Plain(watcher).create_observed_value(value)
		elseif value.discriminator == "gradient" then return kinds.Gradient(watcher).create_observed_value(value)
		elseif value.discriminator == "noise" then return kinds.Noise(watcher).create_observed_value(value)
		elseif value.discriminator == "text" then return kinds.Text(watcher).create_observed_value(value)
		elseif value.discriminator == "SVG" then return kinds.Svg(watcher).create_observed_value(value)
		elseif value.discriminator == "framed" then return kinds.Framed(watcher).create_observed_value(value)
		elseif value.discriminator == "moved" then return kinds.Moved(watcher).create_observed_value(value)
		elseif value.discriminator == "flipped" then return kinds.Flipped(watcher).create_observed_value(value)
		elseif value.discriminator == "turned" then return kinds.Turned(watcher).create_observed_value(value)
		elseif value.discriminator == "resized" then return kinds.Resized(watcher).create_observed_value(value)
		elseif value.discriminator == "blurred" then return kinds.Blurred(watcher).create_observed_value(value)
		elseif value.discriminator == "sharpened" then return kinds.Sharpened(watcher).create_observed_value(value)
		elseif value.discriminator == "recolored" then return kinds.Recolored(watcher).create_observed_value(value)
		elseif value.discriminator == "faded" then return kinds.Faded(watcher).create_observed_value(value)
		elseif value.discriminator == "in time" then return kinds.InTime(watcher).create_observed_value(value)
		elseif value.discriminator == "laid" then return kinds.Laid(watcher).create_observed_value(value)
		elseif value.discriminator == "mixed" then return kinds.Mixed(watcher).create_observed_value(value)
		elseif value.discriminator == "sequence" then return kinds.Sequence(watcher).create_observed_value(value)
		else return kinds.Calculated(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, images.Picture)
		--: returns(images.Picture)
		if value.discriminator == "given" then return kinds.Given(watcher).unwrap(value)
		elseif value.discriminator == "color" then return kinds.Plain(watcher).unwrap(value)
		elseif value.discriminator == "gradient" then return kinds.Gradient(watcher).unwrap(value)
		elseif value.discriminator == "noise" then return kinds.Noise(watcher).unwrap(value)
		elseif value.discriminator == "text" then return kinds.Text(watcher).unwrap(value)
		elseif value.discriminator == "SVG" then return kinds.Svg(watcher).unwrap(value)
		elseif value.discriminator == "framed" then return kinds.Framed(watcher).unwrap(value)
		elseif value.discriminator == "moved" then return kinds.Moved(watcher).unwrap(value)
		elseif value.discriminator == "flipped" then return kinds.Flipped(watcher).unwrap(value)
		elseif value.discriminator == "turned" then return kinds.Turned(watcher).unwrap(value)
		elseif value.discriminator == "resized" then return kinds.Resized(watcher).unwrap(value)
		elseif value.discriminator == "blurred" then return kinds.Blurred(watcher).unwrap(value)
		elseif value.discriminator == "sharpened" then return kinds.Sharpened(watcher).unwrap(value)
		elseif value.discriminator == "recolored" then return kinds.Recolored(watcher).unwrap(value)
		elseif value.discriminator == "faded" then return kinds.Faded(watcher).unwrap(value)
		elseif value.discriminator == "in time" then return kinds.InTime(watcher).unwrap(value)
		elseif value.discriminator == "laid" then return kinds.Laid(watcher).unwrap(value)
		elseif value.discriminator == "mixed" then return kinds.Mixed(watcher).unwrap(value)
		elseif value.discriminator == "sequence" then return kinds.Sequence(watcher).unwrap(value)
		else return kinds.Calculated(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, images.Picture)
		--: returns(images.Picture)
		if value.discriminator == "given" then return kinds.Given(watcher).wrap(value)
		elseif value.discriminator == "color" then return kinds.Plain(watcher).wrap(value)
		elseif value.discriminator == "gradient" then return kinds.Gradient(watcher).wrap(value)
		elseif value.discriminator == "noise" then return kinds.Noise(watcher).wrap(value)
		elseif value.discriminator == "text" then return kinds.Text(watcher).wrap(value)
		elseif value.discriminator == "SVG" then return kinds.Svg(watcher).wrap(value)
		elseif value.discriminator == "framed" then return kinds.Framed(watcher).wrap(value)
		elseif value.discriminator == "moved" then return kinds.Moved(watcher).wrap(value)
		elseif value.discriminator == "flipped" then return kinds.Flipped(watcher).wrap(value)
		elseif value.discriminator == "turned" then return kinds.Turned(watcher).wrap(value)
		elseif value.discriminator == "resized" then return kinds.Resized(watcher).wrap(value)
		elseif value.discriminator == "blurred" then return kinds.Blurred(watcher).wrap(value)
		elseif value.discriminator == "sharpened" then return kinds.Sharpened(watcher).wrap(value)
		elseif value.discriminator == "recolored" then return kinds.Recolored(watcher).wrap(value)
		elseif value.discriminator == "faded" then return kinds.Faded(watcher).wrap(value)
		elseif value.discriminator == "in time" then return kinds.InTime(watcher).wrap(value)
		elseif value.discriminator == "laid" then return kinds.Laid(watcher).wrap(value)
		elseif value.discriminator == "mixed" then return kinds.Mixed(watcher).wrap(value)
		elseif value.discriminator == "sequence" then return kinds.Sequence(watcher).wrap(value)
		else return kinds.Calculated(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Picture(value)
	--: is(value, Picture)
	--: returns(String)
		if value.discriminator == "given" then return texts.Given(value)
		elseif value.discriminator == "color" then return texts.Plain(value)
		elseif value.discriminator == "gradient" then return texts.Gradient(value)
		elseif value.discriminator == "noise" then return texts.Noise(value)
		elseif value.discriminator == "text" then return texts.Text(value)
		elseif value.discriminator == "SVG" then return texts.Svg(value)
		elseif value.discriminator == "framed" then return texts.Framed(value)
		elseif value.discriminator == "moved" then return texts.Moved(value)
		elseif value.discriminator == "flipped" then return texts.Flipped(value)
		elseif value.discriminator == "turned" then return texts.Turned(value)
		elseif value.discriminator == "resized" then return texts.Resized(value)
		elseif value.discriminator == "blurred" then return texts.Blurred(value)
		elseif value.discriminator == "sharpened" then return texts.Sharpened(value)
		elseif value.discriminator == "recolored" then return texts.Recolored(value)
		elseif value.discriminator == "faded" then return texts.Faded(value)
		elseif value.discriminator == "in time" then return texts.InTime(value)
		elseif value.discriminator == "laid" then return texts.Laid(value)
		elseif value.discriminator == "mixed" then return texts.Mixed(value)
		elseif value.discriminator == "sequence" then return texts.Sequence(value)
		else return texts.Calculated(value) end
end
function walks.Picture(value, visitor)
	--: is(value, Picture)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "given" then walks.Given(value, visitor)
		elseif value.discriminator == "color" then return
		elseif value.discriminator == "gradient" then return
		elseif value.discriminator == "noise" then return
		elseif value.discriminator == "text" then return
		elseif value.discriminator == "SVG" then return
		elseif value.discriminator == "framed" then walks.Framed(value, visitor)
		elseif value.discriminator == "moved" then walks.Moved(value, visitor)
		elseif value.discriminator == "flipped" then walks.Flipped(value, visitor)
		elseif value.discriminator == "turned" then walks.Turned(value, visitor)
		elseif value.discriminator == "resized" then walks.Resized(value, visitor)
		elseif value.discriminator == "blurred" then walks.Blurred(value, visitor)
		elseif value.discriminator == "sharpened" then walks.Sharpened(value, visitor)
		elseif value.discriminator == "recolored" then walks.Recolored(value, visitor)
		elseif value.discriminator == "faded" then walks.Faded(value, visitor)
		elseif value.discriminator == "in time" then walks.InTime(value, visitor)
		elseif value.discriminator == "laid" then walks.Laid(value, visitor)
		elseif value.discriminator == "mixed" then walks.Mixed(value, visitor)
		elseif value.discriminator == "sequence" then walks.Sequence(value, visitor)
		else walks.Calculated(value, visitor) end
end

function M.PictureSource(value, watcher)
	--: is(value, images.PictureSource)
	--: is(watcher, Watcher)
	--: returns(images.PictureSource)
	return kinds.PictureSource(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	walks.PictureSource(call.on, visitor)
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	return texts.PictureSource(call.on) .. ": read(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(pixel_buffer_observer.texts.Image)(call.result)
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
