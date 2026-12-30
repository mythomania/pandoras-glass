-- From lua/media/pictures.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local pictures = require("media.pictures")
local results = require("results")
local watching = require("watching")
local values = require("media.values")
local values_watched = require("media.values_watched")
local formulas = require("media.formulas")
local formulas_watched = require("media.formulas_watched")
local images = require("media.images")
local images_watched = require("media.images_watched")

--: Place = OneOf("Font.content", "Image.values", "Svg.content", "Text.text")
--: Font = { content = watching.Content }
--: Text = { discriminator = "text", text = watching.Content, font = Font, size_px = Number, color = images.Color, left_px = Number, baseline_px = Number }
--: Svg = { discriminator = "SVG", content = watching.Content, width_px = Number, height_px = Number }
--: Framed = { discriminator = "framed", picture = Picture, left_px = values.Value, top_px = values.Value, width_px = values.Value, height_px = values.Value }
--: Moved = { discriminator = "moved", picture = Picture, right_px = values.Value, down_px = values.Value, mixing = Optional(pictures.Mixing) }
--: Flipped = { discriminator = "flipped", picture = Picture, exchanged = OneOf("left and right", "top and bottom") }
--: Turned = { discriminator = "turned", picture = Picture, degrees_clockwise = values.Value, mixing = Optional(pictures.Mixing) }
--: Resized = { discriminator = "resized", picture = Picture, width_px = Number, height_px = Number, kernel = Optional(pictures.Kernel), mixing = Optional(pictures.Mixing) }
--: Blurred = { discriminator = "blurred", picture = Picture, standard_deviation_px = values.Value, edges = Optional(OneOf("go on", "transparent")), mixing = Optional(pictures.Mixing) }
--: Sharpened = { discriminator = "sharpened", picture = Picture, standard_deviation_px = values.Value, amount = values.Value, mixing = Optional(pictures.Mixing) }
--: Recolored = { discriminator = "recolored", picture = Picture, brightness = values.Value, contrast = values.Value, saturation = values.Value, mixing = Optional(pictures.Mixing) }
--: Faded = { discriminator = "faded", picture = Picture, opacity = values.Value }
--: InTime = { discriminator = "in time", picture = Picture, from_seconds = Number, speed = Number }
--: Laid = { discriminator = "laid", below = Picture, above = Picture, blend = Optional(pictures.Blend), mixing = Optional(pictures.Mixing) }
--: Mixed = { discriminator = "mixed", from = Picture, to = Picture, share = values.Value, mask = Optional(Picture), mixing = Optional(pictures.Mixing) }
--: Part = { picture = Picture, seconds = Optional(Number) }
--: Sequence = { discriminator = "sequence", parts = List(Part) }
--: Calculated = { discriminator = "calculated", pictures = List(Picture), red = formulas.Formula, green = formulas.Formula, blue = formulas.Formula, opacity = Optional(formulas.Formula), mixing = Optional(pictures.Mixing) }
--: Picture = OneOf(pictures.Given, pictures.Plain, pictures.Gradient, pictures.Noise, Text, Svg, Framed, Moved, Flipped, Turned, Resized, Blurred, Sharpened, Recolored, Faded, InTime, Laid, Mixed, Sequence, Calculated)
--: Call = { does = "pictures.PictureSource.read", on = pictures.PictureSource, given = Number, result = Optional(results.Result(images_watched.Image)) }
--: Watcher = { began = watching.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { PictureSource = Optional(Function({ pictures.PictureSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local PictureSource_originals = weak_map() --: is(PictureSource_originals, Map(pictures.PictureSource, pictures.PictureSource))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function values_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(values_watched.Watcher)
	return {  }
end
local function kind_values_Value(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(values.Value, values.Value))
	return values_watched.kinds.Value(values_watcher(watcher))
end

local function formulas_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(formulas_watched.Watcher)
	return {  }
end
local function kind_formulas_Formula(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(formulas.Formula, formulas.Formula))
	return formulas_watched.kinds.Formula(formulas_watcher(watcher))
end

local function images_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(images_watched.Watcher)
	return { keeps_content = watcher.keeps_content }
end
local function kind_images_Image(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(images.Image, images_watched.Image))
	return images_watched.kinds.Image(images_watcher(watcher))
end
local function kind_images_Color(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(images.Color, images.Color))
	return images_watched.kinds.Color(images_watcher(watcher))
end

function kinds.Mixing(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(pictures.Mixing, pictures.Mixing))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Mixing(value)
	--: is(value, pictures.Mixing)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Kernel(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(pictures.Kernel, pictures.Kernel))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Kernel(value)
	--: is(value, pictures.Kernel)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Blend(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(pictures.Blend, pictures.Blend))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Blend(value)
	--: is(value, pictures.Blend)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.PictureSource(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.PictureSource, pictures.PictureSource))
	local function unwrap(value)
		--: is(value, pictures.PictureSource)
		--: returns(pictures.PictureSource)
		return PictureSource_originals[value] or value
	end
	local function wrap(value)
		--: is(value, pictures.PictureSource)
		--: returns(pictures.PictureSource)
		local own_read = value.read
		local kept = {} --: is(kept, List(pictures.PictureSource))
		local function on() return kept[1] or value end
		local wrapped = {
			width_px = value.width_px,
			height_px = value.height_px,
			seconds = value.seconds,
			read = function(given, told)
			local given_noted = watching.number.create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_read(watching.number.unwrap(given), own_told) end, kind_images_Image(watcher), watcher.began, function(result)
				local call = { does = "pictures.PictureSource.read", on = on(), given = given_noted, result = result } --: is(call, Call)
				return call
			end)(told)
		end,
		} --: is(wrapped, pictures.PictureSource)
		kept[1] = wrapped
		PictureSource_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.PictureSource(value)
	--: is(value, pictures.PictureSource)
	--: returns(String)
	return watching.fields("PictureSource", watching.field("width_px", watching.number_text(value.width_px)) .. watching.field("height_px", watching.number_text(value.height_px)) .. watching.field("seconds", watching.optional_text(watching.number_text)(value.seconds)))
end
function walks.PictureSource(value, visitor)
	--: is(value, pictures.PictureSource)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.PictureSource
	if take then take(value) end
end

function kinds.Font(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Font, Font))
	local function create_observed_value(value)
		--: is(value, pictures.Font)
		--: returns(Font)
		local own = { content = watching.content(keeps(watcher, "Font.content")).create_observed_value(value.content) } --: is(own, Font)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Font(value)
	--: is(value, Font)
	--: returns(String)
	return watching.fields("Font", watching.field("content", watching.content_text(value.content)))
end

function kinds.Stop(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(pictures.Stop, pictures.Stop))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Stop(value)
	--: is(value, pictures.Stop)
	--: returns(String)
	return watching.fields("Stop", watching.field("at", watching.number_text(value.at)) .. watching.field("color", images_watched.texts.Color(value.color)))
end

function kinds.Given(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Given, pictures.Given))
	local function unwrap(value)
		--: is(value, pictures.Given)
		--: returns(pictures.Given)
		return { discriminator = "given", source = kinds.PictureSource(watcher).unwrap(value.source) }
	end
	local function wrap(value)
		--: is(value, pictures.Given)
		--: returns(pictures.Given)
		return {
			discriminator = "given",
			source = kinds.PictureSource(watcher).wrap(value.source),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Given(value)
	--: is(value, pictures.Given)
	--: returns(String)
	return watching.fields("Given", watching.field("source", texts.PictureSource(value.source)))
end
function walks.Given(value, visitor)
	--: is(value, pictures.Given)
	--: is(visitor, Visitor)
	--: returns()
	walks.PictureSource(value.source, visitor)
end

function kinds.Plain(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(pictures.Plain, pictures.Plain))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Plain(value)
	--: is(value, pictures.Plain)
	--: returns(String)
	return watching.fields("Plain", watching.field("color", images_watched.texts.Color(value.color)))
end

function kinds.Gradient(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(pictures.Gradient, pictures.Gradient))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Gradient(value)
	--: is(value, pictures.Gradient)
	--: returns(String)
	return watching.fields("Gradient", watching.field("shape", watching.quoted(value.shape)) .. watching.field("from_x_px", values_watched.texts.Value(value.from_x_px)) .. watching.field("from_y_px", values_watched.texts.Value(value.from_y_px)) .. watching.field("to_x_px", values_watched.texts.Value(value.to_x_px)) .. watching.field("to_y_px", values_watched.texts.Value(value.to_y_px)) .. watching.field("stops", watching.list_text(texts.Stop)(value.stops)) .. watching.field("mixing", watching.optional_text(texts.Mixing)(value.mixing)))
end

function kinds.Noise(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(pictures.Noise, pictures.Noise))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Noise(value)
	--: is(value, pictures.Noise)
	--: returns(String)
	return watching.fields("Noise", watching.field("seed", watching.number_text(value.seed)) .. watching.field("mean", watching.number_text(value.mean)) .. watching.field("standard_deviation", watching.number_text(value.standard_deviation)))
end

function kinds.Text(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Text, Text))
	local function create_observed_value(value)
		--: is(value, pictures.Text)
		--: returns(Text)
		local own = { discriminator = "text", text = watching.content(keeps(watcher, "Text.text")).create_observed_value(value.text), font = kinds.Font(watcher).create_observed_value(value.font), size_px = value.size_px, color = value.color, left_px = value.left_px, baseline_px = value.baseline_px } --: is(own, Text)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Text(value)
	--: is(value, Text)
	--: returns(String)
	return watching.fields("Text", watching.field("text", watching.content_text(value.text)) .. watching.field("font", texts.Font(value.font)) .. watching.field("size_px", watching.number_text(value.size_px)) .. watching.field("color", images_watched.texts.Color(value.color)) .. watching.field("left_px", watching.number_text(value.left_px)) .. watching.field("baseline_px", watching.number_text(value.baseline_px)))
end

function kinds.Svg(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Svg, Svg))
	local function create_observed_value(value)
		--: is(value, pictures.Svg)
		--: returns(Svg)
		local own = { discriminator = "SVG", content = watching.content(keeps(watcher, "Svg.content")).create_observed_value(value.content), width_px = value.width_px, height_px = value.height_px } --: is(own, Svg)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Svg(value)
	--: is(value, Svg)
	--: returns(String)
	return watching.fields("Svg", watching.field("content", watching.content_text(value.content)) .. watching.field("width_px", watching.number_text(value.width_px)) .. watching.field("height_px", watching.number_text(value.height_px)))
end

function kinds.Framed(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Framed, Framed))
	local function create_observed_value(value)
		--: is(value, pictures.Framed)
		--: returns(Framed)
		local own = { discriminator = "framed", picture = kinds.Picture(watcher).create_observed_value(value.picture), left_px = value.left_px, top_px = value.top_px, width_px = value.width_px, height_px = value.height_px } --: is(own, Framed)
		return own
	end
	local function unwrap(value)
		--: is(value, pictures.Framed)
		--: returns(pictures.Framed)
		return { discriminator = "framed", picture = kinds.Picture(watcher).unwrap(value.picture), left_px = value.left_px, top_px = value.top_px, width_px = value.width_px, height_px = value.height_px }
	end
	local function wrap(value)
		--: is(value, pictures.Framed)
		--: returns(pictures.Framed)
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
	return watching.fields("Framed", watching.field("picture", texts.Picture(value.picture)) .. watching.field("left_px", values_watched.texts.Value(value.left_px)) .. watching.field("top_px", values_watched.texts.Value(value.top_px)) .. watching.field("width_px", values_watched.texts.Value(value.width_px)) .. watching.field("height_px", values_watched.texts.Value(value.height_px)))
end
function walks.Framed(value, visitor)
	--: is(value, Framed)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.picture, visitor)
end

function kinds.Moved(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Moved, Moved))
	local function create_observed_value(value)
		--: is(value, pictures.Moved)
		--: returns(Moved)
		local own = { discriminator = "moved", picture = kinds.Picture(watcher).create_observed_value(value.picture), right_px = value.right_px, down_px = value.down_px, mixing = value.mixing } --: is(own, Moved)
		return own
	end
	local function unwrap(value)
		--: is(value, pictures.Moved)
		--: returns(pictures.Moved)
		return { discriminator = "moved", picture = kinds.Picture(watcher).unwrap(value.picture), right_px = value.right_px, down_px = value.down_px, mixing = value.mixing }
	end
	local function wrap(value)
		--: is(value, pictures.Moved)
		--: returns(pictures.Moved)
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
	return watching.fields("Moved", watching.field("picture", texts.Picture(value.picture)) .. watching.field("right_px", values_watched.texts.Value(value.right_px)) .. watching.field("down_px", values_watched.texts.Value(value.down_px)) .. watching.field("mixing", watching.optional_text(texts.Mixing)(value.mixing)))
end
function walks.Moved(value, visitor)
	--: is(value, Moved)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.picture, visitor)
end

function kinds.Flipped(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Flipped, Flipped))
	local function create_observed_value(value)
		--: is(value, pictures.Flipped)
		--: returns(Flipped)
		local own = { discriminator = "flipped", picture = kinds.Picture(watcher).create_observed_value(value.picture), exchanged = value.exchanged } --: is(own, Flipped)
		return own
	end
	local function unwrap(value)
		--: is(value, pictures.Flipped)
		--: returns(pictures.Flipped)
		return { discriminator = "flipped", picture = kinds.Picture(watcher).unwrap(value.picture), exchanged = value.exchanged }
	end
	local function wrap(value)
		--: is(value, pictures.Flipped)
		--: returns(pictures.Flipped)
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
	return watching.fields("Flipped", watching.field("picture", texts.Picture(value.picture)) .. watching.field("exchanged", watching.quoted(value.exchanged)))
end
function walks.Flipped(value, visitor)
	--: is(value, Flipped)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.picture, visitor)
end

function kinds.Turned(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Turned, Turned))
	local function create_observed_value(value)
		--: is(value, pictures.Turned)
		--: returns(Turned)
		local own = { discriminator = "turned", picture = kinds.Picture(watcher).create_observed_value(value.picture), degrees_clockwise = value.degrees_clockwise, mixing = value.mixing } --: is(own, Turned)
		return own
	end
	local function unwrap(value)
		--: is(value, pictures.Turned)
		--: returns(pictures.Turned)
		return { discriminator = "turned", picture = kinds.Picture(watcher).unwrap(value.picture), degrees_clockwise = value.degrees_clockwise, mixing = value.mixing }
	end
	local function wrap(value)
		--: is(value, pictures.Turned)
		--: returns(pictures.Turned)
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
	return watching.fields("Turned", watching.field("picture", texts.Picture(value.picture)) .. watching.field("degrees_clockwise", values_watched.texts.Value(value.degrees_clockwise)) .. watching.field("mixing", watching.optional_text(texts.Mixing)(value.mixing)))
end
function walks.Turned(value, visitor)
	--: is(value, Turned)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.picture, visitor)
end

function kinds.Resized(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Resized, Resized))
	local function create_observed_value(value)
		--: is(value, pictures.Resized)
		--: returns(Resized)
		local own = { discriminator = "resized", picture = kinds.Picture(watcher).create_observed_value(value.picture), width_px = value.width_px, height_px = value.height_px, kernel = value.kernel, mixing = value.mixing } --: is(own, Resized)
		return own
	end
	local function unwrap(value)
		--: is(value, pictures.Resized)
		--: returns(pictures.Resized)
		return { discriminator = "resized", picture = kinds.Picture(watcher).unwrap(value.picture), width_px = value.width_px, height_px = value.height_px, kernel = value.kernel, mixing = value.mixing }
	end
	local function wrap(value)
		--: is(value, pictures.Resized)
		--: returns(pictures.Resized)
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
	return watching.fields("Resized", watching.field("picture", texts.Picture(value.picture)) .. watching.field("width_px", watching.number_text(value.width_px)) .. watching.field("height_px", watching.number_text(value.height_px)) .. watching.field("kernel", watching.optional_text(texts.Kernel)(value.kernel)) .. watching.field("mixing", watching.optional_text(texts.Mixing)(value.mixing)))
end
function walks.Resized(value, visitor)
	--: is(value, Resized)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.picture, visitor)
end

function kinds.Blurred(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Blurred, Blurred))
	local function create_observed_value(value)
		--: is(value, pictures.Blurred)
		--: returns(Blurred)
		local own = { discriminator = "blurred", picture = kinds.Picture(watcher).create_observed_value(value.picture), standard_deviation_px = value.standard_deviation_px, edges = value.edges, mixing = value.mixing } --: is(own, Blurred)
		return own
	end
	local function unwrap(value)
		--: is(value, pictures.Blurred)
		--: returns(pictures.Blurred)
		return { discriminator = "blurred", picture = kinds.Picture(watcher).unwrap(value.picture), standard_deviation_px = value.standard_deviation_px, edges = value.edges, mixing = value.mixing }
	end
	local function wrap(value)
		--: is(value, pictures.Blurred)
		--: returns(pictures.Blurred)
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
	return watching.fields("Blurred", watching.field("picture", texts.Picture(value.picture)) .. watching.field("standard_deviation_px", values_watched.texts.Value(value.standard_deviation_px)) .. watching.field("edges", watching.optional_text(watching.quoted)(value.edges)) .. watching.field("mixing", watching.optional_text(texts.Mixing)(value.mixing)))
end
function walks.Blurred(value, visitor)
	--: is(value, Blurred)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.picture, visitor)
end

function kinds.Sharpened(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Sharpened, Sharpened))
	local function create_observed_value(value)
		--: is(value, pictures.Sharpened)
		--: returns(Sharpened)
		local own = { discriminator = "sharpened", picture = kinds.Picture(watcher).create_observed_value(value.picture), standard_deviation_px = value.standard_deviation_px, amount = value.amount, mixing = value.mixing } --: is(own, Sharpened)
		return own
	end
	local function unwrap(value)
		--: is(value, pictures.Sharpened)
		--: returns(pictures.Sharpened)
		return { discriminator = "sharpened", picture = kinds.Picture(watcher).unwrap(value.picture), standard_deviation_px = value.standard_deviation_px, amount = value.amount, mixing = value.mixing }
	end
	local function wrap(value)
		--: is(value, pictures.Sharpened)
		--: returns(pictures.Sharpened)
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
	return watching.fields("Sharpened", watching.field("picture", texts.Picture(value.picture)) .. watching.field("standard_deviation_px", values_watched.texts.Value(value.standard_deviation_px)) .. watching.field("amount", values_watched.texts.Value(value.amount)) .. watching.field("mixing", watching.optional_text(texts.Mixing)(value.mixing)))
end
function walks.Sharpened(value, visitor)
	--: is(value, Sharpened)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.picture, visitor)
end

function kinds.Recolored(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Recolored, Recolored))
	local function create_observed_value(value)
		--: is(value, pictures.Recolored)
		--: returns(Recolored)
		local own = { discriminator = "recolored", picture = kinds.Picture(watcher).create_observed_value(value.picture), brightness = value.brightness, contrast = value.contrast, saturation = value.saturation, mixing = value.mixing } --: is(own, Recolored)
		return own
	end
	local function unwrap(value)
		--: is(value, pictures.Recolored)
		--: returns(pictures.Recolored)
		return { discriminator = "recolored", picture = kinds.Picture(watcher).unwrap(value.picture), brightness = value.brightness, contrast = value.contrast, saturation = value.saturation, mixing = value.mixing }
	end
	local function wrap(value)
		--: is(value, pictures.Recolored)
		--: returns(pictures.Recolored)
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
	return watching.fields("Recolored", watching.field("picture", texts.Picture(value.picture)) .. watching.field("brightness", values_watched.texts.Value(value.brightness)) .. watching.field("contrast", values_watched.texts.Value(value.contrast)) .. watching.field("saturation", values_watched.texts.Value(value.saturation)) .. watching.field("mixing", watching.optional_text(texts.Mixing)(value.mixing)))
end
function walks.Recolored(value, visitor)
	--: is(value, Recolored)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.picture, visitor)
end

function kinds.Faded(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Faded, Faded))
	local function create_observed_value(value)
		--: is(value, pictures.Faded)
		--: returns(Faded)
		local own = { discriminator = "faded", picture = kinds.Picture(watcher).create_observed_value(value.picture), opacity = value.opacity } --: is(own, Faded)
		return own
	end
	local function unwrap(value)
		--: is(value, pictures.Faded)
		--: returns(pictures.Faded)
		return { discriminator = "faded", picture = kinds.Picture(watcher).unwrap(value.picture), opacity = value.opacity }
	end
	local function wrap(value)
		--: is(value, pictures.Faded)
		--: returns(pictures.Faded)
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
	return watching.fields("Faded", watching.field("picture", texts.Picture(value.picture)) .. watching.field("opacity", values_watched.texts.Value(value.opacity)))
end
function walks.Faded(value, visitor)
	--: is(value, Faded)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.picture, visitor)
end

function kinds.InTime(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.InTime, InTime))
	local function create_observed_value(value)
		--: is(value, pictures.InTime)
		--: returns(InTime)
		local own = { discriminator = "in time", picture = kinds.Picture(watcher).create_observed_value(value.picture), from_seconds = value.from_seconds, speed = value.speed } --: is(own, InTime)
		return own
	end
	local function unwrap(value)
		--: is(value, pictures.InTime)
		--: returns(pictures.InTime)
		return { discriminator = "in time", picture = kinds.Picture(watcher).unwrap(value.picture), from_seconds = value.from_seconds, speed = value.speed }
	end
	local function wrap(value)
		--: is(value, pictures.InTime)
		--: returns(pictures.InTime)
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
	return watching.fields("InTime", watching.field("picture", texts.Picture(value.picture)) .. watching.field("from_seconds", watching.number_text(value.from_seconds)) .. watching.field("speed", watching.number_text(value.speed)))
end
function walks.InTime(value, visitor)
	--: is(value, InTime)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.picture, visitor)
end

function kinds.Laid(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Laid, Laid))
	local function create_observed_value(value)
		--: is(value, pictures.Laid)
		--: returns(Laid)
		local own = { discriminator = "laid", below = kinds.Picture(watcher).create_observed_value(value.below), above = kinds.Picture(watcher).create_observed_value(value.above), blend = value.blend, mixing = value.mixing } --: is(own, Laid)
		return own
	end
	local function unwrap(value)
		--: is(value, pictures.Laid)
		--: returns(pictures.Laid)
		return { discriminator = "laid", below = kinds.Picture(watcher).unwrap(value.below), above = kinds.Picture(watcher).unwrap(value.above), blend = value.blend, mixing = value.mixing }
	end
	local function wrap(value)
		--: is(value, pictures.Laid)
		--: returns(pictures.Laid)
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
	return watching.fields("Laid", watching.field("below", texts.Picture(value.below)) .. watching.field("above", texts.Picture(value.above)) .. watching.field("blend", watching.optional_text(texts.Blend)(value.blend)) .. watching.field("mixing", watching.optional_text(texts.Mixing)(value.mixing)))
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
	--: returns(watching.ValueWrapper(pictures.Mixed, Mixed))
	local function create_observed_value(value)
		--: is(value, pictures.Mixed)
		--: returns(Mixed)
		local own = { discriminator = "mixed", from = kinds.Picture(watcher).create_observed_value(value.from), to = kinds.Picture(watcher).create_observed_value(value.to), share = value.share, mask = watching.optional(kinds.Picture(watcher)).create_observed_value(value.mask), mixing = value.mixing } --: is(own, Mixed)
		return own
	end
	local function unwrap(value)
		--: is(value, pictures.Mixed)
		--: returns(pictures.Mixed)
		return { discriminator = "mixed", from = kinds.Picture(watcher).unwrap(value.from), to = kinds.Picture(watcher).unwrap(value.to), share = value.share, mask = watching.optional(kinds.Picture(watcher)).unwrap(value.mask), mixing = value.mixing }
	end
	local function wrap(value)
		--: is(value, pictures.Mixed)
		--: returns(pictures.Mixed)
		return {
			discriminator = "mixed",
			from = kinds.Picture(watcher).wrap(value.from),
			to = kinds.Picture(watcher).wrap(value.to),
			share = value.share,
			mask = watching.optional(kinds.Picture(watcher)).wrap(value.mask),
			mixing = value.mixing,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Mixed(value)
	--: is(value, Mixed)
	--: returns(String)
	return watching.fields("Mixed", watching.field("from", texts.Picture(value.from)) .. watching.field("to", texts.Picture(value.to)) .. watching.field("share", values_watched.texts.Value(value.share)) .. watching.field("mask", watching.optional_text(texts.Picture)(value.mask)) .. watching.field("mixing", watching.optional_text(texts.Mixing)(value.mixing)))
end
function walks.Mixed(value, visitor)
	--: is(value, Mixed)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.from, visitor)
	walks.Picture(value.to, visitor)
	watching.walk_optional(walks.Picture)(value.mask, visitor)
end

function kinds.Part(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Part, Part))
	local function create_observed_value(value)
		--: is(value, pictures.Part)
		--: returns(Part)
		local own = { picture = kinds.Picture(watcher).create_observed_value(value.picture), seconds = value.seconds } --: is(own, Part)
		return own
	end
	local function unwrap(value)
		--: is(value, pictures.Part)
		--: returns(pictures.Part)
		return { picture = kinds.Picture(watcher).unwrap(value.picture), seconds = value.seconds }
	end
	local function wrap(value)
		--: is(value, pictures.Part)
		--: returns(pictures.Part)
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
	return watching.fields("Part", watching.field("picture", texts.Picture(value.picture)) .. watching.field("seconds", watching.optional_text(watching.number_text)(value.seconds)))
end
function walks.Part(value, visitor)
	--: is(value, Part)
	--: is(visitor, Visitor)
	--: returns()
	walks.Picture(value.picture, visitor)
end

function kinds.Sequence(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Sequence, Sequence))
	local function create_observed_value(value)
		--: is(value, pictures.Sequence)
		--: returns(Sequence)
		local own = { discriminator = "sequence", parts = watching.list(kinds.Part(watcher)).create_observed_value(value.parts) } --: is(own, Sequence)
		return own
	end
	local function unwrap(value)
		--: is(value, pictures.Sequence)
		--: returns(pictures.Sequence)
		return { discriminator = "sequence", parts = watching.list(kinds.Part(watcher)).unwrap(value.parts) }
	end
	local function wrap(value)
		--: is(value, pictures.Sequence)
		--: returns(pictures.Sequence)
		return {
			discriminator = "sequence",
			parts = watching.list(kinds.Part(watcher)).wrap(value.parts),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Sequence(value)
	--: is(value, Sequence)
	--: returns(String)
	return watching.fields("Sequence", watching.field("parts", watching.list_text(texts.Part)(value.parts)))
end
function walks.Sequence(value, visitor)
	--: is(value, Sequence)
	--: is(visitor, Visitor)
	--: returns()
	watching.walk_list(walks.Part)(value.parts, visitor)
end

function kinds.Calculated(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Calculated, Calculated))
	local function create_observed_value(value)
		--: is(value, pictures.Calculated)
		--: returns(Calculated)
		local own = { discriminator = "calculated", pictures = watching.list(kinds.Picture(watcher)).create_observed_value(value.pictures), red = value.red, green = value.green, blue = value.blue, opacity = value.opacity, mixing = value.mixing } --: is(own, Calculated)
		return own
	end
	local function unwrap(value)
		--: is(value, pictures.Calculated)
		--: returns(pictures.Calculated)
		return { discriminator = "calculated", pictures = watching.list(kinds.Picture(watcher)).unwrap(value.pictures), red = value.red, green = value.green, blue = value.blue, opacity = value.opacity, mixing = value.mixing }
	end
	local function wrap(value)
		--: is(value, pictures.Calculated)
		--: returns(pictures.Calculated)
		return {
			discriminator = "calculated",
			pictures = watching.list(kinds.Picture(watcher)).wrap(value.pictures),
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
	return watching.fields("Calculated", watching.field("pictures", watching.list_text(texts.Picture)(value.pictures)) .. watching.field("red", formulas_watched.texts.Formula(value.red)) .. watching.field("green", formulas_watched.texts.Formula(value.green)) .. watching.field("blue", formulas_watched.texts.Formula(value.blue)) .. watching.field("opacity", watching.optional_text(formulas_watched.texts.Formula)(value.opacity)) .. watching.field("mixing", watching.optional_text(texts.Mixing)(value.mixing)))
end
function walks.Calculated(value, visitor)
	--: is(value, Calculated)
	--: is(visitor, Visitor)
	--: returns()
	watching.walk_list(walks.Picture)(value.pictures, visitor)
end

function kinds.Picture(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Picture, Picture))
	local function create_observed_value(value)
		--: is(value, pictures.Picture)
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
		--: is(value, pictures.Picture)
		--: returns(pictures.Picture)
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
		--: is(value, pictures.Picture)
		--: returns(pictures.Picture)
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
	--: is(value, pictures.PictureSource)
	--: is(watcher, Watcher)
	--: returns(pictures.PictureSource)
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
	return texts.PictureSource(call.on) .. ": read(" .. watching.number_text(call.given) .. ")" .. watching.result_text(images_watched.texts.Image)(call.result)
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
