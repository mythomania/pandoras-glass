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

--: Place = OneOf("FontContent.content", "RgbaImage.rgba_values", "SvgImage.content", "TextImage.text")
--: FontContent = { content = call_observer.ObservedContent }
--: TextImage = { discriminator = "text", text = call_observer.ObservedContent, font = FontContent, size_px = Number, color = pixel_buffer.RgbaColor, left_px = Number, baseline_px = Number }
--: SvgImage = { discriminator = "SVG", content = call_observer.ObservedContent, width_px = Number, height_px = Number }
--: CroppedImage = { discriminator = "cropped", input = ImageComposition, left_px = animated_values.AnimatedNumber, top_px = animated_values.AnimatedNumber, width_px = animated_values.AnimatedNumber, height_px = animated_values.AnimatedNumber }
--: TranslatedImage = { discriminator = "translated", input = ImageComposition, x_offset_px = animated_values.AnimatedNumber, y_offset_px = animated_values.AnimatedNumber, mixing_space = Optional(images.MixingSpace) }
--: FlippedImage = { discriminator = "flipped", input = ImageComposition, direction = OneOf("horizontal", "vertical") }
--: RotatedImage = { discriminator = "rotated", input = ImageComposition, degrees_clockwise = animated_values.AnimatedNumber, mixing_space = Optional(images.MixingSpace) }
--: ResizedImage = { discriminator = "resized", input = ImageComposition, width_px = Number, height_px = Number, kernel = Optional(images.ResizingKernel), mixing_space = Optional(images.MixingSpace) }
--: BlurredImage = { discriminator = "blurred", input = ImageComposition, standard_deviation_px = animated_values.AnimatedNumber, edge_mode = Optional(OneOf("extend", "transparent")), mixing_space = Optional(images.MixingSpace) }
--: SharpenedImage = { discriminator = "sharpened", input = ImageComposition, standard_deviation_px = animated_values.AnimatedNumber, amount = animated_values.AnimatedNumber, mixing_space = Optional(images.MixingSpace) }
--: ColorAdjustedImage = { discriminator = "color adjusted", input = ImageComposition, brightness = animated_values.AnimatedNumber, contrast = animated_values.AnimatedNumber, saturation = animated_values.AnimatedNumber, mixing_space = Optional(images.MixingSpace) }
--: TranslucentImage = { discriminator = "translucent", input = ImageComposition, opacity_factor = animated_values.AnimatedNumber }
--: RetimedImage = { discriminator = "retimed", input = ImageComposition, start_seconds = Number, speed = Number }
--: OverlaidImage = { discriminator = "overlaid", below = ImageComposition, above = ImageComposition, blend_mode = Optional(images.ImageBlendMode), mixing_space = Optional(images.MixingSpace) }
--: MixedImage = { discriminator = "mixed", from = ImageComposition, to = ImageComposition, share = animated_values.AnimatedNumber, mask = Optional(ImageComposition), mixing_space = Optional(images.MixingSpace) }
--: ImageSequencePart = { input = ImageComposition, duration_seconds = Optional(Number) }
--: ImageSequence = { discriminator = "sequence", parts = List(ImageSequencePart) }
--: CalculatedImage = { discriminator = "calculated", inputs = List(ImageComposition), red = formulas.Formula, green = formulas.Formula, blue = formulas.Formula, opacity = Optional(formulas.Formula), mixing_space = Optional(images.MixingSpace) }
--: ImageComposition = OneOf(images.SourcedImage, images.SolidColor, images.ColorGradient, images.NoiseImage, TextImage, SvgImage, CroppedImage, TranslatedImage, FlippedImage, RotatedImage, ResizedImage, BlurredImage, SharpenedImage, ColorAdjustedImage, TranslucentImage, RetimedImage, OverlaidImage, MixedImage, ImageSequence, CalculatedImage)
--: Call = { does = "images.MediaImageSource.read_image", on = images.MediaImageSource, given = Number, result = Optional(results.Result(pixel_buffer_observer.RgbaImage)) }
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { MediaImageSource = Optional(Function({ images.MediaImageSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local MediaImageSource_originals = weak_map() --: is(MediaImageSource_originals, Map(images.MediaImageSource, images.MediaImageSource))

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
local function kind_animated_values_AnimatedNumber(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(animated_values.AnimatedNumber, animated_values.AnimatedNumber))
	return animated_values_observer.kinds.AnimatedNumber(animated_values_watcher(watcher))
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
local function kind_pixel_buffer_RgbaImage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.RgbaImage, pixel_buffer_observer.RgbaImage))
	return pixel_buffer_observer.kinds.RgbaImage(pixel_buffer_watcher(watcher))
end
local function kind_pixel_buffer_RgbaColor(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.RgbaColor, pixel_buffer.RgbaColor))
	return pixel_buffer_observer.kinds.RgbaColor(pixel_buffer_watcher(watcher))
end

function kinds.MixingSpace(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(images.MixingSpace, images.MixingSpace))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.MixingSpace(value)
	--: is(value, images.MixingSpace)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.ResizingKernel(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(images.ResizingKernel, images.ResizingKernel))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ResizingKernel(value)
	--: is(value, images.ResizingKernel)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.ImageBlendMode(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(images.ImageBlendMode, images.ImageBlendMode))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ImageBlendMode(value)
	--: is(value, images.ImageBlendMode)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.MediaImageSource(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.MediaImageSource, images.MediaImageSource))
	local function unwrap(value)
		--: is(value, images.MediaImageSource)
		--: returns(images.MediaImageSource)
		return MediaImageSource_originals[value] or value
	end
	local function wrap(value)
		--: is(value, images.MediaImageSource)
		--: returns(images.MediaImageSource)
		local own_read_image = value.read_image
		local kept = {} --: is(kept, List(images.MediaImageSource))
		local function on() return kept[1] or value end
		local wrapped = {
			width_px = value.width_px,
			height_px = value.height_px,
			duration_seconds = value.duration_seconds,
			read_image = function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_read_image(call_observer.number_wrapper.unwrap(given), own_told) end, kind_pixel_buffer_RgbaImage(watcher), watcher.began, function(result)
				local call = { does = "images.MediaImageSource.read_image", on = on(), given = given_noted, result = result } --: is(call, Call)
				return call
			end)(told)
		end,
		} --: is(wrapped, images.MediaImageSource)
		kept[1] = wrapped
		MediaImageSource_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.MediaImageSource(value)
	--: is(value, images.MediaImageSource)
	--: returns(String)
	return call_observer.format_record("MediaImageSource", call_observer.format_field("width_px", call_observer.text_from_number(value.width_px)) .. call_observer.format_field("height_px", call_observer.text_from_number(value.height_px)) .. call_observer.format_field("duration_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.duration_seconds)))
end
function walks.MediaImageSource(value, visitor)
	--: is(value, images.MediaImageSource)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.MediaImageSource
	if take then take(value) end
end

function kinds.FontContent(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.FontContent, FontContent))
	local function create_observed_value(value)
		--: is(value, images.FontContent)
		--: returns(FontContent)
		local own = { content = call_observer.create_content_wrapper(keeps(watcher, "FontContent.content")).create_observed_value(value.content) } --: is(own, FontContent)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.FontContent(value)
	--: is(value, FontContent)
	--: returns(String)
	return call_observer.format_record("FontContent", call_observer.format_field("content", call_observer.text_from_content(value.content)))
end

function kinds.ColorStop(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(images.ColorStop, images.ColorStop))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ColorStop(value)
	--: is(value, images.ColorStop)
	--: returns(String)
	return call_observer.format_record("ColorStop", call_observer.format_field("offset", call_observer.text_from_number(value.offset)) .. call_observer.format_field("color", pixel_buffer_observer.texts.RgbaColor(value.color)))
end

function kinds.SourcedImage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.SourcedImage, images.SourcedImage))
	local function unwrap(value)
		--: is(value, images.SourcedImage)
		--: returns(images.SourcedImage)
		return { discriminator = "source", source = kinds.MediaImageSource(watcher).unwrap(value.source) }
	end
	local function wrap(value)
		--: is(value, images.SourcedImage)
		--: returns(images.SourcedImage)
		return {
			discriminator = "source",
			source = kinds.MediaImageSource(watcher).wrap(value.source),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SourcedImage(value)
	--: is(value, images.SourcedImage)
	--: returns(String)
	return call_observer.format_record("SourcedImage", call_observer.format_field("source", texts.MediaImageSource(value.source)))
end
function walks.SourcedImage(value, visitor)
	--: is(value, images.SourcedImage)
	--: is(visitor, Visitor)
	--: returns()
	walks.MediaImageSource(value.source, visitor)
end

function kinds.SolidColor(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(images.SolidColor, images.SolidColor))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.SolidColor(value)
	--: is(value, images.SolidColor)
	--: returns(String)
	return call_observer.format_record("SolidColor", call_observer.format_field("color", pixel_buffer_observer.texts.RgbaColor(value.color)))
end

function kinds.ColorGradient(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(images.ColorGradient, images.ColorGradient))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ColorGradient(value)
	--: is(value, images.ColorGradient)
	--: returns(String)
	return call_observer.format_record("ColorGradient", call_observer.format_field("shape", call_observer.quote_text(value.shape)) .. call_observer.format_field("start_x_px", animated_values_observer.texts.AnimatedNumber(value.start_x_px)) .. call_observer.format_field("start_y_px", animated_values_observer.texts.AnimatedNumber(value.start_y_px)) .. call_observer.format_field("end_x_px", animated_values_observer.texts.AnimatedNumber(value.end_x_px)) .. call_observer.format_field("end_y_px", animated_values_observer.texts.AnimatedNumber(value.end_y_px)) .. call_observer.format_field("stops", call_observer.create_list_formatter(texts.ColorStop)(value.stops)) .. call_observer.format_field("mixing_space", call_observer.create_optional_formatter(texts.MixingSpace)(value.mixing_space)))
end

function kinds.NoiseImage(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(images.NoiseImage, images.NoiseImage))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.NoiseImage(value)
	--: is(value, images.NoiseImage)
	--: returns(String)
	return call_observer.format_record("NoiseImage", call_observer.format_field("seed", call_observer.text_from_number(value.seed)) .. call_observer.format_field("mean", call_observer.text_from_number(value.mean)) .. call_observer.format_field("standard_deviation", call_observer.text_from_number(value.standard_deviation)))
end

function kinds.TextImage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.TextImage, TextImage))
	local function create_observed_value(value)
		--: is(value, images.TextImage)
		--: returns(TextImage)
		local own = { discriminator = "text", text = call_observer.create_content_wrapper(keeps(watcher, "TextImage.text")).create_observed_value(value.text), font = kinds.FontContent(watcher).create_observed_value(value.font), size_px = value.size_px, color = value.color, left_px = value.left_px, baseline_px = value.baseline_px } --: is(own, TextImage)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TextImage(value)
	--: is(value, TextImage)
	--: returns(String)
	return call_observer.format_record("TextImage", call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("font", texts.FontContent(value.font)) .. call_observer.format_field("size_px", call_observer.text_from_number(value.size_px)) .. call_observer.format_field("color", pixel_buffer_observer.texts.RgbaColor(value.color)) .. call_observer.format_field("left_px", call_observer.text_from_number(value.left_px)) .. call_observer.format_field("baseline_px", call_observer.text_from_number(value.baseline_px)))
end

function kinds.SvgImage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.SvgImage, SvgImage))
	local function create_observed_value(value)
		--: is(value, images.SvgImage)
		--: returns(SvgImage)
		local own = { discriminator = "SVG", content = call_observer.create_content_wrapper(keeps(watcher, "SvgImage.content")).create_observed_value(value.content), width_px = value.width_px, height_px = value.height_px } --: is(own, SvgImage)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.SvgImage(value)
	--: is(value, SvgImage)
	--: returns(String)
	return call_observer.format_record("SvgImage", call_observer.format_field("content", call_observer.text_from_content(value.content)) .. call_observer.format_field("width_px", call_observer.text_from_number(value.width_px)) .. call_observer.format_field("height_px", call_observer.text_from_number(value.height_px)))
end

function kinds.CroppedImage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.CroppedImage, CroppedImage))
	local function create_observed_value(value)
		--: is(value, images.CroppedImage)
		--: returns(CroppedImage)
		local own = { discriminator = "cropped", input = kinds.ImageComposition(watcher).create_observed_value(value.input), left_px = value.left_px, top_px = value.top_px, width_px = value.width_px, height_px = value.height_px } --: is(own, CroppedImage)
		return own
	end
	local function unwrap(value)
		--: is(value, images.CroppedImage)
		--: returns(images.CroppedImage)
		return { discriminator = "cropped", input = kinds.ImageComposition(watcher).unwrap(value.input), left_px = value.left_px, top_px = value.top_px, width_px = value.width_px, height_px = value.height_px }
	end
	local function wrap(value)
		--: is(value, images.CroppedImage)
		--: returns(images.CroppedImage)
		return {
			discriminator = "cropped",
			input = kinds.ImageComposition(watcher).wrap(value.input),
			left_px = value.left_px,
			top_px = value.top_px,
			width_px = value.width_px,
			height_px = value.height_px,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.CroppedImage(value)
	--: is(value, CroppedImage)
	--: returns(String)
	return call_observer.format_record("CroppedImage", call_observer.format_field("input", texts.ImageComposition(value.input)) .. call_observer.format_field("left_px", animated_values_observer.texts.AnimatedNumber(value.left_px)) .. call_observer.format_field("top_px", animated_values_observer.texts.AnimatedNumber(value.top_px)) .. call_observer.format_field("width_px", animated_values_observer.texts.AnimatedNumber(value.width_px)) .. call_observer.format_field("height_px", animated_values_observer.texts.AnimatedNumber(value.height_px)))
end
function walks.CroppedImage(value, visitor)
	--: is(value, CroppedImage)
	--: is(visitor, Visitor)
	--: returns()
	walks.ImageComposition(value.input, visitor)
end

function kinds.TranslatedImage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.TranslatedImage, TranslatedImage))
	local function create_observed_value(value)
		--: is(value, images.TranslatedImage)
		--: returns(TranslatedImage)
		local own = { discriminator = "translated", input = kinds.ImageComposition(watcher).create_observed_value(value.input), x_offset_px = value.x_offset_px, y_offset_px = value.y_offset_px, mixing_space = value.mixing_space } --: is(own, TranslatedImage)
		return own
	end
	local function unwrap(value)
		--: is(value, images.TranslatedImage)
		--: returns(images.TranslatedImage)
		return { discriminator = "translated", input = kinds.ImageComposition(watcher).unwrap(value.input), x_offset_px = value.x_offset_px, y_offset_px = value.y_offset_px, mixing_space = value.mixing_space }
	end
	local function wrap(value)
		--: is(value, images.TranslatedImage)
		--: returns(images.TranslatedImage)
		return {
			discriminator = "translated",
			input = kinds.ImageComposition(watcher).wrap(value.input),
			x_offset_px = value.x_offset_px,
			y_offset_px = value.y_offset_px,
			mixing_space = value.mixing_space,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.TranslatedImage(value)
	--: is(value, TranslatedImage)
	--: returns(String)
	return call_observer.format_record("TranslatedImage", call_observer.format_field("input", texts.ImageComposition(value.input)) .. call_observer.format_field("x_offset_px", animated_values_observer.texts.AnimatedNumber(value.x_offset_px)) .. call_observer.format_field("y_offset_px", animated_values_observer.texts.AnimatedNumber(value.y_offset_px)) .. call_observer.format_field("mixing_space", call_observer.create_optional_formatter(texts.MixingSpace)(value.mixing_space)))
end
function walks.TranslatedImage(value, visitor)
	--: is(value, TranslatedImage)
	--: is(visitor, Visitor)
	--: returns()
	walks.ImageComposition(value.input, visitor)
end

function kinds.FlippedImage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.FlippedImage, FlippedImage))
	local function create_observed_value(value)
		--: is(value, images.FlippedImage)
		--: returns(FlippedImage)
		local own = { discriminator = "flipped", input = kinds.ImageComposition(watcher).create_observed_value(value.input), direction = value.direction } --: is(own, FlippedImage)
		return own
	end
	local function unwrap(value)
		--: is(value, images.FlippedImage)
		--: returns(images.FlippedImage)
		return { discriminator = "flipped", input = kinds.ImageComposition(watcher).unwrap(value.input), direction = value.direction }
	end
	local function wrap(value)
		--: is(value, images.FlippedImage)
		--: returns(images.FlippedImage)
		return {
			discriminator = "flipped",
			input = kinds.ImageComposition(watcher).wrap(value.input),
			direction = value.direction,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.FlippedImage(value)
	--: is(value, FlippedImage)
	--: returns(String)
	return call_observer.format_record("FlippedImage", call_observer.format_field("input", texts.ImageComposition(value.input)) .. call_observer.format_field("direction", call_observer.quote_text(value.direction)))
end
function walks.FlippedImage(value, visitor)
	--: is(value, FlippedImage)
	--: is(visitor, Visitor)
	--: returns()
	walks.ImageComposition(value.input, visitor)
end

function kinds.RotatedImage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.RotatedImage, RotatedImage))
	local function create_observed_value(value)
		--: is(value, images.RotatedImage)
		--: returns(RotatedImage)
		local own = { discriminator = "rotated", input = kinds.ImageComposition(watcher).create_observed_value(value.input), degrees_clockwise = value.degrees_clockwise, mixing_space = value.mixing_space } --: is(own, RotatedImage)
		return own
	end
	local function unwrap(value)
		--: is(value, images.RotatedImage)
		--: returns(images.RotatedImage)
		return { discriminator = "rotated", input = kinds.ImageComposition(watcher).unwrap(value.input), degrees_clockwise = value.degrees_clockwise, mixing_space = value.mixing_space }
	end
	local function wrap(value)
		--: is(value, images.RotatedImage)
		--: returns(images.RotatedImage)
		return {
			discriminator = "rotated",
			input = kinds.ImageComposition(watcher).wrap(value.input),
			degrees_clockwise = value.degrees_clockwise,
			mixing_space = value.mixing_space,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.RotatedImage(value)
	--: is(value, RotatedImage)
	--: returns(String)
	return call_observer.format_record("RotatedImage", call_observer.format_field("input", texts.ImageComposition(value.input)) .. call_observer.format_field("degrees_clockwise", animated_values_observer.texts.AnimatedNumber(value.degrees_clockwise)) .. call_observer.format_field("mixing_space", call_observer.create_optional_formatter(texts.MixingSpace)(value.mixing_space)))
end
function walks.RotatedImage(value, visitor)
	--: is(value, RotatedImage)
	--: is(visitor, Visitor)
	--: returns()
	walks.ImageComposition(value.input, visitor)
end

function kinds.ResizedImage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.ResizedImage, ResizedImage))
	local function create_observed_value(value)
		--: is(value, images.ResizedImage)
		--: returns(ResizedImage)
		local own = { discriminator = "resized", input = kinds.ImageComposition(watcher).create_observed_value(value.input), width_px = value.width_px, height_px = value.height_px, kernel = value.kernel, mixing_space = value.mixing_space } --: is(own, ResizedImage)
		return own
	end
	local function unwrap(value)
		--: is(value, images.ResizedImage)
		--: returns(images.ResizedImage)
		return { discriminator = "resized", input = kinds.ImageComposition(watcher).unwrap(value.input), width_px = value.width_px, height_px = value.height_px, kernel = value.kernel, mixing_space = value.mixing_space }
	end
	local function wrap(value)
		--: is(value, images.ResizedImage)
		--: returns(images.ResizedImage)
		return {
			discriminator = "resized",
			input = kinds.ImageComposition(watcher).wrap(value.input),
			width_px = value.width_px,
			height_px = value.height_px,
			kernel = value.kernel,
			mixing_space = value.mixing_space,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.ResizedImage(value)
	--: is(value, ResizedImage)
	--: returns(String)
	return call_observer.format_record("ResizedImage", call_observer.format_field("input", texts.ImageComposition(value.input)) .. call_observer.format_field("width_px", call_observer.text_from_number(value.width_px)) .. call_observer.format_field("height_px", call_observer.text_from_number(value.height_px)) .. call_observer.format_field("kernel", call_observer.create_optional_formatter(texts.ResizingKernel)(value.kernel)) .. call_observer.format_field("mixing_space", call_observer.create_optional_formatter(texts.MixingSpace)(value.mixing_space)))
end
function walks.ResizedImage(value, visitor)
	--: is(value, ResizedImage)
	--: is(visitor, Visitor)
	--: returns()
	walks.ImageComposition(value.input, visitor)
end

function kinds.BlurredImage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.BlurredImage, BlurredImage))
	local function create_observed_value(value)
		--: is(value, images.BlurredImage)
		--: returns(BlurredImage)
		local own = { discriminator = "blurred", input = kinds.ImageComposition(watcher).create_observed_value(value.input), standard_deviation_px = value.standard_deviation_px, edge_mode = value.edge_mode, mixing_space = value.mixing_space } --: is(own, BlurredImage)
		return own
	end
	local function unwrap(value)
		--: is(value, images.BlurredImage)
		--: returns(images.BlurredImage)
		return { discriminator = "blurred", input = kinds.ImageComposition(watcher).unwrap(value.input), standard_deviation_px = value.standard_deviation_px, edge_mode = value.edge_mode, mixing_space = value.mixing_space }
	end
	local function wrap(value)
		--: is(value, images.BlurredImage)
		--: returns(images.BlurredImage)
		return {
			discriminator = "blurred",
			input = kinds.ImageComposition(watcher).wrap(value.input),
			standard_deviation_px = value.standard_deviation_px,
			edge_mode = value.edge_mode,
			mixing_space = value.mixing_space,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.BlurredImage(value)
	--: is(value, BlurredImage)
	--: returns(String)
	return call_observer.format_record("BlurredImage", call_observer.format_field("input", texts.ImageComposition(value.input)) .. call_observer.format_field("standard_deviation_px", animated_values_observer.texts.AnimatedNumber(value.standard_deviation_px)) .. call_observer.format_field("edge_mode", call_observer.create_optional_formatter(call_observer.quote_text)(value.edge_mode)) .. call_observer.format_field("mixing_space", call_observer.create_optional_formatter(texts.MixingSpace)(value.mixing_space)))
end
function walks.BlurredImage(value, visitor)
	--: is(value, BlurredImage)
	--: is(visitor, Visitor)
	--: returns()
	walks.ImageComposition(value.input, visitor)
end

function kinds.SharpenedImage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.SharpenedImage, SharpenedImage))
	local function create_observed_value(value)
		--: is(value, images.SharpenedImage)
		--: returns(SharpenedImage)
		local own = { discriminator = "sharpened", input = kinds.ImageComposition(watcher).create_observed_value(value.input), standard_deviation_px = value.standard_deviation_px, amount = value.amount, mixing_space = value.mixing_space } --: is(own, SharpenedImage)
		return own
	end
	local function unwrap(value)
		--: is(value, images.SharpenedImage)
		--: returns(images.SharpenedImage)
		return { discriminator = "sharpened", input = kinds.ImageComposition(watcher).unwrap(value.input), standard_deviation_px = value.standard_deviation_px, amount = value.amount, mixing_space = value.mixing_space }
	end
	local function wrap(value)
		--: is(value, images.SharpenedImage)
		--: returns(images.SharpenedImage)
		return {
			discriminator = "sharpened",
			input = kinds.ImageComposition(watcher).wrap(value.input),
			standard_deviation_px = value.standard_deviation_px,
			amount = value.amount,
			mixing_space = value.mixing_space,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.SharpenedImage(value)
	--: is(value, SharpenedImage)
	--: returns(String)
	return call_observer.format_record("SharpenedImage", call_observer.format_field("input", texts.ImageComposition(value.input)) .. call_observer.format_field("standard_deviation_px", animated_values_observer.texts.AnimatedNumber(value.standard_deviation_px)) .. call_observer.format_field("amount", animated_values_observer.texts.AnimatedNumber(value.amount)) .. call_observer.format_field("mixing_space", call_observer.create_optional_formatter(texts.MixingSpace)(value.mixing_space)))
end
function walks.SharpenedImage(value, visitor)
	--: is(value, SharpenedImage)
	--: is(visitor, Visitor)
	--: returns()
	walks.ImageComposition(value.input, visitor)
end

function kinds.ColorAdjustedImage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.ColorAdjustedImage, ColorAdjustedImage))
	local function create_observed_value(value)
		--: is(value, images.ColorAdjustedImage)
		--: returns(ColorAdjustedImage)
		local own = { discriminator = "color adjusted", input = kinds.ImageComposition(watcher).create_observed_value(value.input), brightness = value.brightness, contrast = value.contrast, saturation = value.saturation, mixing_space = value.mixing_space } --: is(own, ColorAdjustedImage)
		return own
	end
	local function unwrap(value)
		--: is(value, images.ColorAdjustedImage)
		--: returns(images.ColorAdjustedImage)
		return { discriminator = "color adjusted", input = kinds.ImageComposition(watcher).unwrap(value.input), brightness = value.brightness, contrast = value.contrast, saturation = value.saturation, mixing_space = value.mixing_space }
	end
	local function wrap(value)
		--: is(value, images.ColorAdjustedImage)
		--: returns(images.ColorAdjustedImage)
		return {
			discriminator = "color adjusted",
			input = kinds.ImageComposition(watcher).wrap(value.input),
			brightness = value.brightness,
			contrast = value.contrast,
			saturation = value.saturation,
			mixing_space = value.mixing_space,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.ColorAdjustedImage(value)
	--: is(value, ColorAdjustedImage)
	--: returns(String)
	return call_observer.format_record("ColorAdjustedImage", call_observer.format_field("input", texts.ImageComposition(value.input)) .. call_observer.format_field("brightness", animated_values_observer.texts.AnimatedNumber(value.brightness)) .. call_observer.format_field("contrast", animated_values_observer.texts.AnimatedNumber(value.contrast)) .. call_observer.format_field("saturation", animated_values_observer.texts.AnimatedNumber(value.saturation)) .. call_observer.format_field("mixing_space", call_observer.create_optional_formatter(texts.MixingSpace)(value.mixing_space)))
end
function walks.ColorAdjustedImage(value, visitor)
	--: is(value, ColorAdjustedImage)
	--: is(visitor, Visitor)
	--: returns()
	walks.ImageComposition(value.input, visitor)
end

function kinds.TranslucentImage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.TranslucentImage, TranslucentImage))
	local function create_observed_value(value)
		--: is(value, images.TranslucentImage)
		--: returns(TranslucentImage)
		local own = { discriminator = "translucent", input = kinds.ImageComposition(watcher).create_observed_value(value.input), opacity_factor = value.opacity_factor } --: is(own, TranslucentImage)
		return own
	end
	local function unwrap(value)
		--: is(value, images.TranslucentImage)
		--: returns(images.TranslucentImage)
		return { discriminator = "translucent", input = kinds.ImageComposition(watcher).unwrap(value.input), opacity_factor = value.opacity_factor }
	end
	local function wrap(value)
		--: is(value, images.TranslucentImage)
		--: returns(images.TranslucentImage)
		return {
			discriminator = "translucent",
			input = kinds.ImageComposition(watcher).wrap(value.input),
			opacity_factor = value.opacity_factor,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.TranslucentImage(value)
	--: is(value, TranslucentImage)
	--: returns(String)
	return call_observer.format_record("TranslucentImage", call_observer.format_field("input", texts.ImageComposition(value.input)) .. call_observer.format_field("opacity_factor", animated_values_observer.texts.AnimatedNumber(value.opacity_factor)))
end
function walks.TranslucentImage(value, visitor)
	--: is(value, TranslucentImage)
	--: is(visitor, Visitor)
	--: returns()
	walks.ImageComposition(value.input, visitor)
end

function kinds.RetimedImage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.RetimedImage, RetimedImage))
	local function create_observed_value(value)
		--: is(value, images.RetimedImage)
		--: returns(RetimedImage)
		local own = { discriminator = "retimed", input = kinds.ImageComposition(watcher).create_observed_value(value.input), start_seconds = value.start_seconds, speed = value.speed } --: is(own, RetimedImage)
		return own
	end
	local function unwrap(value)
		--: is(value, images.RetimedImage)
		--: returns(images.RetimedImage)
		return { discriminator = "retimed", input = kinds.ImageComposition(watcher).unwrap(value.input), start_seconds = value.start_seconds, speed = value.speed }
	end
	local function wrap(value)
		--: is(value, images.RetimedImage)
		--: returns(images.RetimedImage)
		return {
			discriminator = "retimed",
			input = kinds.ImageComposition(watcher).wrap(value.input),
			start_seconds = value.start_seconds,
			speed = value.speed,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.RetimedImage(value)
	--: is(value, RetimedImage)
	--: returns(String)
	return call_observer.format_record("RetimedImage", call_observer.format_field("input", texts.ImageComposition(value.input)) .. call_observer.format_field("start_seconds", call_observer.text_from_number(value.start_seconds)) .. call_observer.format_field("speed", call_observer.text_from_number(value.speed)))
end
function walks.RetimedImage(value, visitor)
	--: is(value, RetimedImage)
	--: is(visitor, Visitor)
	--: returns()
	walks.ImageComposition(value.input, visitor)
end

function kinds.OverlaidImage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.OverlaidImage, OverlaidImage))
	local function create_observed_value(value)
		--: is(value, images.OverlaidImage)
		--: returns(OverlaidImage)
		local own = { discriminator = "overlaid", below = kinds.ImageComposition(watcher).create_observed_value(value.below), above = kinds.ImageComposition(watcher).create_observed_value(value.above), blend_mode = value.blend_mode, mixing_space = value.mixing_space } --: is(own, OverlaidImage)
		return own
	end
	local function unwrap(value)
		--: is(value, images.OverlaidImage)
		--: returns(images.OverlaidImage)
		return { discriminator = "overlaid", below = kinds.ImageComposition(watcher).unwrap(value.below), above = kinds.ImageComposition(watcher).unwrap(value.above), blend_mode = value.blend_mode, mixing_space = value.mixing_space }
	end
	local function wrap(value)
		--: is(value, images.OverlaidImage)
		--: returns(images.OverlaidImage)
		return {
			discriminator = "overlaid",
			below = kinds.ImageComposition(watcher).wrap(value.below),
			above = kinds.ImageComposition(watcher).wrap(value.above),
			blend_mode = value.blend_mode,
			mixing_space = value.mixing_space,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.OverlaidImage(value)
	--: is(value, OverlaidImage)
	--: returns(String)
	return call_observer.format_record("OverlaidImage", call_observer.format_field("below", texts.ImageComposition(value.below)) .. call_observer.format_field("above", texts.ImageComposition(value.above)) .. call_observer.format_field("blend_mode", call_observer.create_optional_formatter(texts.ImageBlendMode)(value.blend_mode)) .. call_observer.format_field("mixing_space", call_observer.create_optional_formatter(texts.MixingSpace)(value.mixing_space)))
end
function walks.OverlaidImage(value, visitor)
	--: is(value, OverlaidImage)
	--: is(visitor, Visitor)
	--: returns()
	walks.ImageComposition(value.below, visitor)
	walks.ImageComposition(value.above, visitor)
end

function kinds.MixedImage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.MixedImage, MixedImage))
	local function create_observed_value(value)
		--: is(value, images.MixedImage)
		--: returns(MixedImage)
		local own = { discriminator = "mixed", from = kinds.ImageComposition(watcher).create_observed_value(value.from), to = kinds.ImageComposition(watcher).create_observed_value(value.to), share = value.share, mask = call_observer.create_optional_wrapper(kinds.ImageComposition(watcher)).create_observed_value(value.mask), mixing_space = value.mixing_space } --: is(own, MixedImage)
		return own
	end
	local function unwrap(value)
		--: is(value, images.MixedImage)
		--: returns(images.MixedImage)
		return { discriminator = "mixed", from = kinds.ImageComposition(watcher).unwrap(value.from), to = kinds.ImageComposition(watcher).unwrap(value.to), share = value.share, mask = call_observer.create_optional_wrapper(kinds.ImageComposition(watcher)).unwrap(value.mask), mixing_space = value.mixing_space }
	end
	local function wrap(value)
		--: is(value, images.MixedImage)
		--: returns(images.MixedImage)
		return {
			discriminator = "mixed",
			from = kinds.ImageComposition(watcher).wrap(value.from),
			to = kinds.ImageComposition(watcher).wrap(value.to),
			share = value.share,
			mask = call_observer.create_optional_wrapper(kinds.ImageComposition(watcher)).wrap(value.mask),
			mixing_space = value.mixing_space,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.MixedImage(value)
	--: is(value, MixedImage)
	--: returns(String)
	return call_observer.format_record("MixedImage", call_observer.format_field("from", texts.ImageComposition(value.from)) .. call_observer.format_field("to", texts.ImageComposition(value.to)) .. call_observer.format_field("share", animated_values_observer.texts.AnimatedNumber(value.share)) .. call_observer.format_field("mask", call_observer.create_optional_formatter(texts.ImageComposition)(value.mask)) .. call_observer.format_field("mixing_space", call_observer.create_optional_formatter(texts.MixingSpace)(value.mixing_space)))
end
function walks.MixedImage(value, visitor)
	--: is(value, MixedImage)
	--: is(visitor, Visitor)
	--: returns()
	walks.ImageComposition(value.from, visitor)
	walks.ImageComposition(value.to, visitor)
	call_observer.walk_optional(walks.ImageComposition)(value.mask, visitor)
end

function kinds.ImageSequencePart(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.ImageSequencePart, ImageSequencePart))
	local function create_observed_value(value)
		--: is(value, images.ImageSequencePart)
		--: returns(ImageSequencePart)
		local own = { input = kinds.ImageComposition(watcher).create_observed_value(value.input), duration_seconds = value.duration_seconds } --: is(own, ImageSequencePart)
		return own
	end
	local function unwrap(value)
		--: is(value, images.ImageSequencePart)
		--: returns(images.ImageSequencePart)
		return { input = kinds.ImageComposition(watcher).unwrap(value.input), duration_seconds = value.duration_seconds }
	end
	local function wrap(value)
		--: is(value, images.ImageSequencePart)
		--: returns(images.ImageSequencePart)
		return {
			input = kinds.ImageComposition(watcher).wrap(value.input),
			duration_seconds = value.duration_seconds,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.ImageSequencePart(value)
	--: is(value, ImageSequencePart)
	--: returns(String)
	return call_observer.format_record("ImageSequencePart", call_observer.format_field("input", texts.ImageComposition(value.input)) .. call_observer.format_field("duration_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.duration_seconds)))
end
function walks.ImageSequencePart(value, visitor)
	--: is(value, ImageSequencePart)
	--: is(visitor, Visitor)
	--: returns()
	walks.ImageComposition(value.input, visitor)
end

function kinds.ImageSequence(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.ImageSequence, ImageSequence))
	local function create_observed_value(value)
		--: is(value, images.ImageSequence)
		--: returns(ImageSequence)
		local own = { discriminator = "sequence", parts = call_observer.create_list_wrapper(kinds.ImageSequencePart(watcher)).create_observed_value(value.parts) } --: is(own, ImageSequence)
		return own
	end
	local function unwrap(value)
		--: is(value, images.ImageSequence)
		--: returns(images.ImageSequence)
		return { discriminator = "sequence", parts = call_observer.create_list_wrapper(kinds.ImageSequencePart(watcher)).unwrap(value.parts) }
	end
	local function wrap(value)
		--: is(value, images.ImageSequence)
		--: returns(images.ImageSequence)
		return {
			discriminator = "sequence",
			parts = call_observer.create_list_wrapper(kinds.ImageSequencePart(watcher)).wrap(value.parts),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.ImageSequence(value)
	--: is(value, ImageSequence)
	--: returns(String)
	return call_observer.format_record("ImageSequence", call_observer.format_field("parts", call_observer.create_list_formatter(texts.ImageSequencePart)(value.parts)))
end
function walks.ImageSequence(value, visitor)
	--: is(value, ImageSequence)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_list(walks.ImageSequencePart)(value.parts, visitor)
end

function kinds.CalculatedImage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.CalculatedImage, CalculatedImage))
	local function create_observed_value(value)
		--: is(value, images.CalculatedImage)
		--: returns(CalculatedImage)
		local own = { discriminator = "calculated", inputs = call_observer.create_list_wrapper(kinds.ImageComposition(watcher)).create_observed_value(value.inputs), red = value.red, green = value.green, blue = value.blue, opacity = value.opacity, mixing_space = value.mixing_space } --: is(own, CalculatedImage)
		return own
	end
	local function unwrap(value)
		--: is(value, images.CalculatedImage)
		--: returns(images.CalculatedImage)
		return { discriminator = "calculated", inputs = call_observer.create_list_wrapper(kinds.ImageComposition(watcher)).unwrap(value.inputs), red = value.red, green = value.green, blue = value.blue, opacity = value.opacity, mixing_space = value.mixing_space }
	end
	local function wrap(value)
		--: is(value, images.CalculatedImage)
		--: returns(images.CalculatedImage)
		return {
			discriminator = "calculated",
			inputs = call_observer.create_list_wrapper(kinds.ImageComposition(watcher)).wrap(value.inputs),
			red = value.red,
			green = value.green,
			blue = value.blue,
			opacity = value.opacity,
			mixing_space = value.mixing_space,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.CalculatedImage(value)
	--: is(value, CalculatedImage)
	--: returns(String)
	return call_observer.format_record("CalculatedImage", call_observer.format_field("inputs", call_observer.create_list_formatter(texts.ImageComposition)(value.inputs)) .. call_observer.format_field("red", formulas_observer.texts.Formula(value.red)) .. call_observer.format_field("green", formulas_observer.texts.Formula(value.green)) .. call_observer.format_field("blue", formulas_observer.texts.Formula(value.blue)) .. call_observer.format_field("opacity", call_observer.create_optional_formatter(formulas_observer.texts.Formula)(value.opacity)) .. call_observer.format_field("mixing_space", call_observer.create_optional_formatter(texts.MixingSpace)(value.mixing_space)))
end
function walks.CalculatedImage(value, visitor)
	--: is(value, CalculatedImage)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_list(walks.ImageComposition)(value.inputs, visitor)
end

function kinds.ImageComposition(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.ImageComposition, ImageComposition))
	local function create_observed_value(value)
		--: is(value, images.ImageComposition)
		--: returns(ImageComposition)
		if value.discriminator == "source" then return kinds.SourcedImage(watcher).create_observed_value(value)
		elseif value.discriminator == "color" then return kinds.SolidColor(watcher).create_observed_value(value)
		elseif value.discriminator == "gradient" then return kinds.ColorGradient(watcher).create_observed_value(value)
		elseif value.discriminator == "noise" then return kinds.NoiseImage(watcher).create_observed_value(value)
		elseif value.discriminator == "text" then return kinds.TextImage(watcher).create_observed_value(value)
		elseif value.discriminator == "SVG" then return kinds.SvgImage(watcher).create_observed_value(value)
		elseif value.discriminator == "cropped" then return kinds.CroppedImage(watcher).create_observed_value(value)
		elseif value.discriminator == "translated" then return kinds.TranslatedImage(watcher).create_observed_value(value)
		elseif value.discriminator == "flipped" then return kinds.FlippedImage(watcher).create_observed_value(value)
		elseif value.discriminator == "rotated" then return kinds.RotatedImage(watcher).create_observed_value(value)
		elseif value.discriminator == "resized" then return kinds.ResizedImage(watcher).create_observed_value(value)
		elseif value.discriminator == "blurred" then return kinds.BlurredImage(watcher).create_observed_value(value)
		elseif value.discriminator == "sharpened" then return kinds.SharpenedImage(watcher).create_observed_value(value)
		elseif value.discriminator == "color adjusted" then return kinds.ColorAdjustedImage(watcher).create_observed_value(value)
		elseif value.discriminator == "translucent" then return kinds.TranslucentImage(watcher).create_observed_value(value)
		elseif value.discriminator == "retimed" then return kinds.RetimedImage(watcher).create_observed_value(value)
		elseif value.discriminator == "overlaid" then return kinds.OverlaidImage(watcher).create_observed_value(value)
		elseif value.discriminator == "mixed" then return kinds.MixedImage(watcher).create_observed_value(value)
		elseif value.discriminator == "sequence" then return kinds.ImageSequence(watcher).create_observed_value(value)
		else return kinds.CalculatedImage(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, images.ImageComposition)
		--: returns(images.ImageComposition)
		if value.discriminator == "source" then return kinds.SourcedImage(watcher).unwrap(value)
		elseif value.discriminator == "color" then return kinds.SolidColor(watcher).unwrap(value)
		elseif value.discriminator == "gradient" then return kinds.ColorGradient(watcher).unwrap(value)
		elseif value.discriminator == "noise" then return kinds.NoiseImage(watcher).unwrap(value)
		elseif value.discriminator == "text" then return kinds.TextImage(watcher).unwrap(value)
		elseif value.discriminator == "SVG" then return kinds.SvgImage(watcher).unwrap(value)
		elseif value.discriminator == "cropped" then return kinds.CroppedImage(watcher).unwrap(value)
		elseif value.discriminator == "translated" then return kinds.TranslatedImage(watcher).unwrap(value)
		elseif value.discriminator == "flipped" then return kinds.FlippedImage(watcher).unwrap(value)
		elseif value.discriminator == "rotated" then return kinds.RotatedImage(watcher).unwrap(value)
		elseif value.discriminator == "resized" then return kinds.ResizedImage(watcher).unwrap(value)
		elseif value.discriminator == "blurred" then return kinds.BlurredImage(watcher).unwrap(value)
		elseif value.discriminator == "sharpened" then return kinds.SharpenedImage(watcher).unwrap(value)
		elseif value.discriminator == "color adjusted" then return kinds.ColorAdjustedImage(watcher).unwrap(value)
		elseif value.discriminator == "translucent" then return kinds.TranslucentImage(watcher).unwrap(value)
		elseif value.discriminator == "retimed" then return kinds.RetimedImage(watcher).unwrap(value)
		elseif value.discriminator == "overlaid" then return kinds.OverlaidImage(watcher).unwrap(value)
		elseif value.discriminator == "mixed" then return kinds.MixedImage(watcher).unwrap(value)
		elseif value.discriminator == "sequence" then return kinds.ImageSequence(watcher).unwrap(value)
		else return kinds.CalculatedImage(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, images.ImageComposition)
		--: returns(images.ImageComposition)
		if value.discriminator == "source" then return kinds.SourcedImage(watcher).wrap(value)
		elseif value.discriminator == "color" then return kinds.SolidColor(watcher).wrap(value)
		elseif value.discriminator == "gradient" then return kinds.ColorGradient(watcher).wrap(value)
		elseif value.discriminator == "noise" then return kinds.NoiseImage(watcher).wrap(value)
		elseif value.discriminator == "text" then return kinds.TextImage(watcher).wrap(value)
		elseif value.discriminator == "SVG" then return kinds.SvgImage(watcher).wrap(value)
		elseif value.discriminator == "cropped" then return kinds.CroppedImage(watcher).wrap(value)
		elseif value.discriminator == "translated" then return kinds.TranslatedImage(watcher).wrap(value)
		elseif value.discriminator == "flipped" then return kinds.FlippedImage(watcher).wrap(value)
		elseif value.discriminator == "rotated" then return kinds.RotatedImage(watcher).wrap(value)
		elseif value.discriminator == "resized" then return kinds.ResizedImage(watcher).wrap(value)
		elseif value.discriminator == "blurred" then return kinds.BlurredImage(watcher).wrap(value)
		elseif value.discriminator == "sharpened" then return kinds.SharpenedImage(watcher).wrap(value)
		elseif value.discriminator == "color adjusted" then return kinds.ColorAdjustedImage(watcher).wrap(value)
		elseif value.discriminator == "translucent" then return kinds.TranslucentImage(watcher).wrap(value)
		elseif value.discriminator == "retimed" then return kinds.RetimedImage(watcher).wrap(value)
		elseif value.discriminator == "overlaid" then return kinds.OverlaidImage(watcher).wrap(value)
		elseif value.discriminator == "mixed" then return kinds.MixedImage(watcher).wrap(value)
		elseif value.discriminator == "sequence" then return kinds.ImageSequence(watcher).wrap(value)
		else return kinds.CalculatedImage(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.ImageComposition(value)
	--: is(value, ImageComposition)
	--: returns(String)
		if value.discriminator == "source" then return texts.SourcedImage(value)
		elseif value.discriminator == "color" then return texts.SolidColor(value)
		elseif value.discriminator == "gradient" then return texts.ColorGradient(value)
		elseif value.discriminator == "noise" then return texts.NoiseImage(value)
		elseif value.discriminator == "text" then return texts.TextImage(value)
		elseif value.discriminator == "SVG" then return texts.SvgImage(value)
		elseif value.discriminator == "cropped" then return texts.CroppedImage(value)
		elseif value.discriminator == "translated" then return texts.TranslatedImage(value)
		elseif value.discriminator == "flipped" then return texts.FlippedImage(value)
		elseif value.discriminator == "rotated" then return texts.RotatedImage(value)
		elseif value.discriminator == "resized" then return texts.ResizedImage(value)
		elseif value.discriminator == "blurred" then return texts.BlurredImage(value)
		elseif value.discriminator == "sharpened" then return texts.SharpenedImage(value)
		elseif value.discriminator == "color adjusted" then return texts.ColorAdjustedImage(value)
		elseif value.discriminator == "translucent" then return texts.TranslucentImage(value)
		elseif value.discriminator == "retimed" then return texts.RetimedImage(value)
		elseif value.discriminator == "overlaid" then return texts.OverlaidImage(value)
		elseif value.discriminator == "mixed" then return texts.MixedImage(value)
		elseif value.discriminator == "sequence" then return texts.ImageSequence(value)
		else return texts.CalculatedImage(value) end
end
function walks.ImageComposition(value, visitor)
	--: is(value, ImageComposition)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "source" then walks.SourcedImage(value, visitor)
		elseif value.discriminator == "color" then return
		elseif value.discriminator == "gradient" then return
		elseif value.discriminator == "noise" then return
		elseif value.discriminator == "text" then return
		elseif value.discriminator == "SVG" then return
		elseif value.discriminator == "cropped" then walks.CroppedImage(value, visitor)
		elseif value.discriminator == "translated" then walks.TranslatedImage(value, visitor)
		elseif value.discriminator == "flipped" then walks.FlippedImage(value, visitor)
		elseif value.discriminator == "rotated" then walks.RotatedImage(value, visitor)
		elseif value.discriminator == "resized" then walks.ResizedImage(value, visitor)
		elseif value.discriminator == "blurred" then walks.BlurredImage(value, visitor)
		elseif value.discriminator == "sharpened" then walks.SharpenedImage(value, visitor)
		elseif value.discriminator == "color adjusted" then walks.ColorAdjustedImage(value, visitor)
		elseif value.discriminator == "translucent" then walks.TranslucentImage(value, visitor)
		elseif value.discriminator == "retimed" then walks.RetimedImage(value, visitor)
		elseif value.discriminator == "overlaid" then walks.OverlaidImage(value, visitor)
		elseif value.discriminator == "mixed" then walks.MixedImage(value, visitor)
		elseif value.discriminator == "sequence" then walks.ImageSequence(value, visitor)
		else walks.CalculatedImage(value, visitor) end
end

function M.MediaImageSource(value, watcher)
	--: is(value, images.MediaImageSource)
	--: is(watcher, Watcher)
	--: returns(images.MediaImageSource)
	return kinds.MediaImageSource(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	walks.MediaImageSource(call.on, visitor)
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	return texts.MediaImageSource(call.on) .. ": read_image(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(pixel_buffer_observer.texts.RgbaImage)(call.result)
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
