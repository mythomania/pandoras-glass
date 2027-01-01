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

--: Place = OneOf("FontContent.content", "RgbaImage.rgba_values", "SvgImage.content", "SvgStep.content", "TextImage.text", "TextStep.text")
--: TextStep = { discriminator = "text", bounds = pixel_buffer.ImageBounds, text = call_observer.ObservedContent, font = images_observer.FontContent, size_px = Number, color = pixel_buffer.RgbaColor, left_px = Number, baseline_px = Number }
--: SvgStep = { discriminator = "SVG", bounds = pixel_buffer.ImageBounds, content = call_observer.ObservedContent }
--: BlurStep = { discriminator = "blurred", bounds = pixel_buffer.ImageBounds, image = pixel_buffer_observer.RgbaImage, standard_deviation_px = Number, mixing_space = images.MixingSpace }
--: ResizeStep = { discriminator = "resized", bounds = pixel_buffer.ImageBounds, image = pixel_buffer_observer.RgbaImage, kernel = rendering.SmoothResizingKernel, mixing_space = images.MixingSpace }
--: TransformStep = { discriminator = "transformed", bounds = pixel_buffer.ImageBounds, image = pixel_buffer_observer.RgbaImage, degrees_clockwise = Number, center_x_px = Number, center_y_px = Number, x_offset_px = Number, y_offset_px = Number, mixing_space = images.MixingSpace }
--: CalculationStep = { discriminator = "calculated", bounds = pixel_buffer.ImageBounds, images = List(pixel_buffer_observer.RgbaImage), scale = Number, red = formulas.Formula, green = formulas.Formula, blue = formulas.Formula, opacity = formulas.Formula, mixing_space = images.MixingSpace }
--: ImageMixStep = { discriminator = "mixed", bounds = pixel_buffer.ImageBounds, from = pixel_buffer_observer.RgbaImage, to = pixel_buffer_observer.RgbaImage, share = Number, mask = Optional(pixel_buffer_observer.RgbaImage), mixing_space = images.MixingSpace }
--: OverlayStep = { discriminator = "overlaid", bounds = pixel_buffer.ImageBounds, below = pixel_buffer_observer.RgbaImage, above = pixel_buffer_observer.RgbaImage, blend_mode = images.ImageBlendMode, mixing_space = images.MixingSpace }
--: RenderingStep = OneOf(rendering.NoiseStep, TextStep, SvgStep, BlurStep, ResizeStep, TransformStep, CalculationStep, ImageMixStep, OverlayStep)
--: StepRenderer_find_unsupported_reason = { does = "rendering.StepRenderer.find_unsupported_reason", on = rendering.StepRenderer, given = RenderingStep, answer = Optional(call_observer.ReturnValue(Optional(String))) }
--: StepRenderer_render_step = { does = "rendering.StepRenderer.render_step", on = rendering.StepRenderer, given = RenderingStep, result = Optional(results.Result(pixel_buffer_observer.RgbaImage)) }
--: Call = OneOf(StepRenderer_find_unsupported_reason, StepRenderer_render_step, images_observer.Call)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { StepRenderer = Optional(Function({ rendering.StepRenderer }, {})), MediaImageSource = Optional(Function({ images.MediaImageSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local StepRenderer_originals = weak_map() --: is(StepRenderer_originals, Map(rendering.StepRenderer, rendering.StepRenderer))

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
local function kind_pixel_buffer_ImageBounds(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.ImageBounds, pixel_buffer.ImageBounds))
	return pixel_buffer_observer.kinds.ImageBounds(pixel_buffer_watcher(watcher))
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

local function images_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(images_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function images_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(images_observer.Visitor)
	return { MediaImageSource = visitor.MediaImageSource }
end
local function kind_images_MixingSpace(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.MixingSpace, images.MixingSpace))
	return images_observer.kinds.MixingSpace(images_watcher(watcher))
end
local function kind_images_ImageBlendMode(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.ImageBlendMode, images.ImageBlendMode))
	return images_observer.kinds.ImageBlendMode(images_watcher(watcher))
end
local function kind_images_FontContent(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.FontContent, images_observer.FontContent))
	return images_observer.kinds.FontContent(images_watcher(watcher))
end

function kinds.NoiseStep(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.NoiseStep, rendering.NoiseStep))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.NoiseStep(value)
	--: is(value, rendering.NoiseStep)
	--: returns(String)
	return call_observer.format_record("NoiseStep", call_observer.format_field("bounds", pixel_buffer_observer.texts.ImageBounds(value.bounds)) .. call_observer.format_field("seed", call_observer.text_from_number(value.seed)) .. call_observer.format_field("mean", call_observer.text_from_number(value.mean)) .. call_observer.format_field("standard_deviation", call_observer.text_from_number(value.standard_deviation)))
end

function kinds.TextStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.TextStep, TextStep))
	local function create_observed_value(value)
		--: is(value, rendering.TextStep)
		--: returns(TextStep)
		local own = { discriminator = "text", bounds = value.bounds, text = call_observer.create_content_wrapper(keeps(watcher, "TextStep.text")).create_observed_value(value.text), font = kind_images_FontContent(watcher).create_observed_value(value.font), size_px = value.size_px, color = value.color, left_px = value.left_px, baseline_px = value.baseline_px } --: is(own, TextStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TextStep(value)
	--: is(value, TextStep)
	--: returns(String)
	return call_observer.format_record("TextStep", call_observer.format_field("bounds", pixel_buffer_observer.texts.ImageBounds(value.bounds)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("font", images_observer.texts.FontContent(value.font)) .. call_observer.format_field("size_px", call_observer.text_from_number(value.size_px)) .. call_observer.format_field("color", pixel_buffer_observer.texts.RgbaColor(value.color)) .. call_observer.format_field("left_px", call_observer.text_from_number(value.left_px)) .. call_observer.format_field("baseline_px", call_observer.text_from_number(value.baseline_px)))
end

function kinds.SvgStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.SvgStep, SvgStep))
	local function create_observed_value(value)
		--: is(value, rendering.SvgStep)
		--: returns(SvgStep)
		local own = { discriminator = "SVG", bounds = value.bounds, content = call_observer.create_content_wrapper(keeps(watcher, "SvgStep.content")).create_observed_value(value.content) } --: is(own, SvgStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.SvgStep(value)
	--: is(value, SvgStep)
	--: returns(String)
	return call_observer.format_record("SvgStep", call_observer.format_field("bounds", pixel_buffer_observer.texts.ImageBounds(value.bounds)) .. call_observer.format_field("content", call_observer.text_from_content(value.content)))
end

function kinds.BlurStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.BlurStep, BlurStep))
	local function create_observed_value(value)
		--: is(value, rendering.BlurStep)
		--: returns(BlurStep)
		local own = { discriminator = "blurred", bounds = value.bounds, image = kind_pixel_buffer_RgbaImage(watcher).create_observed_value(value.image), standard_deviation_px = value.standard_deviation_px, mixing_space = value.mixing_space } --: is(own, BlurStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.BlurStep(value)
	--: is(value, BlurStep)
	--: returns(String)
	return call_observer.format_record("BlurStep", call_observer.format_field("bounds", pixel_buffer_observer.texts.ImageBounds(value.bounds)) .. call_observer.format_field("image", pixel_buffer_observer.texts.RgbaImage(value.image)) .. call_observer.format_field("standard_deviation_px", call_observer.text_from_number(value.standard_deviation_px)) .. call_observer.format_field("mixing_space", images_observer.texts.MixingSpace(value.mixing_space)))
end

function kinds.SmoothResizingKernel(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.SmoothResizingKernel, rendering.SmoothResizingKernel))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.SmoothResizingKernel(value)
	--: is(value, rendering.SmoothResizingKernel)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.ResizeStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.ResizeStep, ResizeStep))
	local function create_observed_value(value)
		--: is(value, rendering.ResizeStep)
		--: returns(ResizeStep)
		local own = { discriminator = "resized", bounds = value.bounds, image = kind_pixel_buffer_RgbaImage(watcher).create_observed_value(value.image), kernel = value.kernel, mixing_space = value.mixing_space } --: is(own, ResizeStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.ResizeStep(value)
	--: is(value, ResizeStep)
	--: returns(String)
	return call_observer.format_record("ResizeStep", call_observer.format_field("bounds", pixel_buffer_observer.texts.ImageBounds(value.bounds)) .. call_observer.format_field("image", pixel_buffer_observer.texts.RgbaImage(value.image)) .. call_observer.format_field("kernel", texts.SmoothResizingKernel(value.kernel)) .. call_observer.format_field("mixing_space", images_observer.texts.MixingSpace(value.mixing_space)))
end

function kinds.TransformStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.TransformStep, TransformStep))
	local function create_observed_value(value)
		--: is(value, rendering.TransformStep)
		--: returns(TransformStep)
		local own = { discriminator = "transformed", bounds = value.bounds, image = kind_pixel_buffer_RgbaImage(watcher).create_observed_value(value.image), degrees_clockwise = value.degrees_clockwise, center_x_px = value.center_x_px, center_y_px = value.center_y_px, x_offset_px = value.x_offset_px, y_offset_px = value.y_offset_px, mixing_space = value.mixing_space } --: is(own, TransformStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TransformStep(value)
	--: is(value, TransformStep)
	--: returns(String)
	return call_observer.format_record("TransformStep", call_observer.format_field("bounds", pixel_buffer_observer.texts.ImageBounds(value.bounds)) .. call_observer.format_field("image", pixel_buffer_observer.texts.RgbaImage(value.image)) .. call_observer.format_field("degrees_clockwise", call_observer.text_from_number(value.degrees_clockwise)) .. call_observer.format_field("center_x_px", call_observer.text_from_number(value.center_x_px)) .. call_observer.format_field("center_y_px", call_observer.text_from_number(value.center_y_px)) .. call_observer.format_field("x_offset_px", call_observer.text_from_number(value.x_offset_px)) .. call_observer.format_field("y_offset_px", call_observer.text_from_number(value.y_offset_px)) .. call_observer.format_field("mixing_space", images_observer.texts.MixingSpace(value.mixing_space)))
end

function kinds.CalculationStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.CalculationStep, CalculationStep))
	local function create_observed_value(value)
		--: is(value, rendering.CalculationStep)
		--: returns(CalculationStep)
		local own = { discriminator = "calculated", bounds = value.bounds, images = call_observer.create_list_wrapper(kind_pixel_buffer_RgbaImage(watcher)).create_observed_value(value.images), scale = value.scale, red = value.red, green = value.green, blue = value.blue, opacity = value.opacity, mixing_space = value.mixing_space } --: is(own, CalculationStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.CalculationStep(value)
	--: is(value, CalculationStep)
	--: returns(String)
	return call_observer.format_record("CalculationStep", call_observer.format_field("bounds", pixel_buffer_observer.texts.ImageBounds(value.bounds)) .. call_observer.format_field("images", call_observer.create_list_formatter(pixel_buffer_observer.texts.RgbaImage)(value.images)) .. call_observer.format_field("scale", call_observer.text_from_number(value.scale)) .. call_observer.format_field("red", formulas_observer.texts.Formula(value.red)) .. call_observer.format_field("green", formulas_observer.texts.Formula(value.green)) .. call_observer.format_field("blue", formulas_observer.texts.Formula(value.blue)) .. call_observer.format_field("opacity", formulas_observer.texts.Formula(value.opacity)) .. call_observer.format_field("mixing_space", images_observer.texts.MixingSpace(value.mixing_space)))
end

function kinds.ImageMixStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.ImageMixStep, ImageMixStep))
	local function create_observed_value(value)
		--: is(value, rendering.ImageMixStep)
		--: returns(ImageMixStep)
		local own = { discriminator = "mixed", bounds = value.bounds, from = kind_pixel_buffer_RgbaImage(watcher).create_observed_value(value.from), to = kind_pixel_buffer_RgbaImage(watcher).create_observed_value(value.to), share = value.share, mask = call_observer.create_optional_wrapper(kind_pixel_buffer_RgbaImage(watcher)).create_observed_value(value.mask), mixing_space = value.mixing_space } --: is(own, ImageMixStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.ImageMixStep(value)
	--: is(value, ImageMixStep)
	--: returns(String)
	return call_observer.format_record("ImageMixStep", call_observer.format_field("bounds", pixel_buffer_observer.texts.ImageBounds(value.bounds)) .. call_observer.format_field("from", pixel_buffer_observer.texts.RgbaImage(value.from)) .. call_observer.format_field("to", pixel_buffer_observer.texts.RgbaImage(value.to)) .. call_observer.format_field("share", call_observer.text_from_number(value.share)) .. call_observer.format_field("mask", call_observer.create_optional_formatter(pixel_buffer_observer.texts.RgbaImage)(value.mask)) .. call_observer.format_field("mixing_space", images_observer.texts.MixingSpace(value.mixing_space)))
end

function kinds.OverlayStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.OverlayStep, OverlayStep))
	local function create_observed_value(value)
		--: is(value, rendering.OverlayStep)
		--: returns(OverlayStep)
		local own = { discriminator = "overlaid", bounds = value.bounds, below = kind_pixel_buffer_RgbaImage(watcher).create_observed_value(value.below), above = kind_pixel_buffer_RgbaImage(watcher).create_observed_value(value.above), blend_mode = value.blend_mode, mixing_space = value.mixing_space } --: is(own, OverlayStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.OverlayStep(value)
	--: is(value, OverlayStep)
	--: returns(String)
	return call_observer.format_record("OverlayStep", call_observer.format_field("bounds", pixel_buffer_observer.texts.ImageBounds(value.bounds)) .. call_observer.format_field("below", pixel_buffer_observer.texts.RgbaImage(value.below)) .. call_observer.format_field("above", pixel_buffer_observer.texts.RgbaImage(value.above)) .. call_observer.format_field("blend_mode", images_observer.texts.ImageBlendMode(value.blend_mode)) .. call_observer.format_field("mixing_space", images_observer.texts.MixingSpace(value.mixing_space)))
end

function kinds.RenderingStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.RenderingStep, RenderingStep))
	local function create_observed_value(value)
		--: is(value, rendering.RenderingStep)
		--: returns(RenderingStep)
		if value.discriminator == "noise" then return kinds.NoiseStep(watcher).create_observed_value(value)
		elseif value.discriminator == "text" then return kinds.TextStep(watcher).create_observed_value(value)
		elseif value.discriminator == "SVG" then return kinds.SvgStep(watcher).create_observed_value(value)
		elseif value.discriminator == "blurred" then return kinds.BlurStep(watcher).create_observed_value(value)
		elseif value.discriminator == "resized" then return kinds.ResizeStep(watcher).create_observed_value(value)
		elseif value.discriminator == "transformed" then return kinds.TransformStep(watcher).create_observed_value(value)
		elseif value.discriminator == "calculated" then return kinds.CalculationStep(watcher).create_observed_value(value)
		elseif value.discriminator == "mixed" then return kinds.ImageMixStep(watcher).create_observed_value(value)
		else return kinds.OverlayStep(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.RenderingStep(value)
	--: is(value, RenderingStep)
	--: returns(String)
		if value.discriminator == "noise" then return texts.NoiseStep(value)
		elseif value.discriminator == "text" then return texts.TextStep(value)
		elseif value.discriminator == "SVG" then return texts.SvgStep(value)
		elseif value.discriminator == "blurred" then return texts.BlurStep(value)
		elseif value.discriminator == "resized" then return texts.ResizeStep(value)
		elseif value.discriminator == "transformed" then return texts.TransformStep(value)
		elseif value.discriminator == "calculated" then return texts.CalculationStep(value)
		elseif value.discriminator == "mixed" then return texts.ImageMixStep(value)
		else return texts.OverlayStep(value) end
end

function kinds.StepRenderer(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(rendering.StepRenderer, rendering.StepRenderer))
	local function unwrap(value)
		--: is(value, rendering.StepRenderer)
		--: returns(rendering.StepRenderer)
		return StepRenderer_originals[value] or value
	end
	local function wrap(value)
		--: is(value, rendering.StepRenderer)
		--: returns(rendering.StepRenderer)
		local own_find_unsupported_reason = value.find_unsupported_reason
		local own_render_step = value.render_step
		local kept = {} --: is(kept, List(rendering.StepRenderer))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			max_error = value.max_error,
			find_unsupported_reason = function(given)
			local given_noted = kinds.RenderingStep(watcher).create_observed_value(given)
			return call_observer.wrap_sync_function(function() return own_find_unsupported_reason(kinds.RenderingStep(watcher).unwrap(given)) end, call_observer.create_optional_wrapper(call_observer.text_wrapper), watcher.began, function(answer)
				local call = { does = "rendering.StepRenderer.find_unsupported_reason", on = on(), given = given_noted, answer = answer } --: is(call, StepRenderer_find_unsupported_reason)
				return call
			end)()
		end,
			render_step = function(given, told)
			local given_noted = kinds.RenderingStep(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_render_step(kinds.RenderingStep(watcher).unwrap(given), own_told) end, kind_pixel_buffer_RgbaImage(watcher), watcher.began, function(result)
				local call = { does = "rendering.StepRenderer.render_step", on = on(), given = given_noted, result = result } --: is(call, StepRenderer_render_step)
				return call
			end)(told)
		end,
		} --: is(wrapped, rendering.StepRenderer)
		kept[1] = wrapped
		StepRenderer_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.StepRenderer(value)
	--: is(value, rendering.StepRenderer)
	--: returns(String)
	return call_observer.format_record("StepRenderer", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("max_error", call_observer.text_from_number(value.max_error)))
end
function walks.StepRenderer(value, visitor)
	--: is(value, rendering.StepRenderer)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.StepRenderer
	if take then take(value) end
end

function M.StepRenderer(value, watcher)
	--: is(value, rendering.StepRenderer)
	--: is(watcher, Watcher)
	--: returns(rendering.StepRenderer)
	return kinds.StepRenderer(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "images.MediaImageSource.read_image" then
		images_observer.visit(call, images_visitor(visitor))
	elseif call.does == "rendering.StepRenderer.find_unsupported_reason" then
		walks.StepRenderer(call.on, visitor)
	else
		walks.StepRenderer(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "images.MediaImageSource.read_image" then
		return images_observer.to_text(call)
	elseif call.does == "rendering.StepRenderer.find_unsupported_reason" then
		return texts.StepRenderer(call.on) .. ": find_unsupported_reason" .. "(" .. texts.RenderingStep(call.given) .. ")" .. call_observer.create_return_value_formatter(call_observer.create_optional_formatter(call_observer.quote_text))(call.answer)
	else
		return texts.StepRenderer(call.on) .. ": render_step(" .. texts.RenderingStep(call.given) .. ")" .. call_observer.create_result_formatter(pixel_buffer_observer.texts.RgbaImage)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
