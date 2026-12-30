-- From lua/media/painting.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local painting = require("media.painting")
local results = require("results")
local watching = require("watching")
local values = require("media.values")
local values_watched = require("media.values_watched")
local formulas = require("media.formulas")
local formulas_watched = require("media.formulas_watched")
local images = require("media.images")
local images_watched = require("media.images_watched")
local pictures = require("media.pictures")
local pictures_watched = require("media.pictures_watched")

--: Place = OneOf("Font.content", "Image.values", "Svg.content", "SvgStep.content", "Text.text", "TextStep.text")
--: TextStep = { discriminator = "text", frame = images.Frame, text = watching.Content, font = pictures_watched.Font, size_px = Number, color = images.Color, left_px = Number, baseline_px = Number }
--: SvgStep = { discriminator = "SVG", frame = images.Frame, content = watching.Content }
--: BlurredStep = { discriminator = "blurred", frame = images.Frame, image = images_watched.Image, standard_deviation_px = Number, mixing = pictures.Mixing }
--: ResizedStep = { discriminator = "resized", frame = images.Frame, image = images_watched.Image, kernel = painting.Smooth, mixing = pictures.Mixing }
--: MovedStep = { discriminator = "moved", frame = images.Frame, image = images_watched.Image, degrees_clockwise = Number, around_x_px = Number, around_y_px = Number, right_px = Number, down_px = Number, mixing = pictures.Mixing }
--: CalculatedStep = { discriminator = "calculated", frame = images.Frame, images = List(images_watched.Image), px_per_unit = Number, red = formulas.Formula, green = formulas.Formula, blue = formulas.Formula, opacity = formulas.Formula, mixing = pictures.Mixing }
--: MixedStep = { discriminator = "mixed", frame = images.Frame, from = images_watched.Image, to = images_watched.Image, share = Number, mask = Optional(images_watched.Image), mixing = pictures.Mixing }
--: LaidStep = { discriminator = "laid", frame = images.Frame, below = images_watched.Image, above = images_watched.Image, blend = pictures.Blend, mixing = pictures.Mixing }
--: Step = OneOf(painting.NoiseStep, TextStep, SvgStep, BlurredStep, ResizedStep, MovedStep, CalculatedStep, MixedStep, LaidStep)
--: Painter_why_not = { does = "painting.Painter.why_not", on = painting.Painter, given = Step, answer = Optional(watching.ReturnValue(Optional(String))) }
--: Painter_paint = { does = "painting.Painter.paint", on = painting.Painter, given = Step, result = Optional(results.Result(images_watched.Image)) }
--: Call = OneOf(Painter_why_not, Painter_paint, pictures_watched.Call)
--: Watcher = { began = watching.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Painter = Optional(Function({ painting.Painter }, {})), PictureSource = Optional(Function({ pictures.PictureSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Painter_originals = weak_map() --: is(Painter_originals, Map(painting.Painter, painting.Painter))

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
local function kind_images_Frame(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(images.Frame, images.Frame))
	return images_watched.kinds.Frame(images_watcher(watcher))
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

local function pictures_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(pictures_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function pictures_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(pictures_watched.Visitor)
	return { PictureSource = visitor.PictureSource }
end
local function kind_pictures_Mixing(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Mixing, pictures.Mixing))
	return pictures_watched.kinds.Mixing(pictures_watcher(watcher))
end
local function kind_pictures_Blend(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Blend, pictures.Blend))
	return pictures_watched.kinds.Blend(pictures_watcher(watcher))
end
local function kind_pictures_Font(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Font, pictures_watched.Font))
	return pictures_watched.kinds.Font(pictures_watcher(watcher))
end

function kinds.NoiseStep(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(painting.NoiseStep, painting.NoiseStep))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.NoiseStep(value)
	--: is(value, painting.NoiseStep)
	--: returns(String)
	return watching.fields("NoiseStep", watching.field("frame", images_watched.texts.Frame(value.frame)) .. watching.field("seed", watching.number_text(value.seed)) .. watching.field("mean", watching.number_text(value.mean)) .. watching.field("standard_deviation", watching.number_text(value.standard_deviation)))
end

function kinds.TextStep(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(painting.TextStep, TextStep))
	local function create_observed_value(value)
		--: is(value, painting.TextStep)
		--: returns(TextStep)
		local own = { discriminator = "text", frame = value.frame, text = watching.content(keeps(watcher, "TextStep.text")).create_observed_value(value.text), font = kind_pictures_Font(watcher).create_observed_value(value.font), size_px = value.size_px, color = value.color, left_px = value.left_px, baseline_px = value.baseline_px } --: is(own, TextStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TextStep(value)
	--: is(value, TextStep)
	--: returns(String)
	return watching.fields("TextStep", watching.field("frame", images_watched.texts.Frame(value.frame)) .. watching.field("text", watching.content_text(value.text)) .. watching.field("font", pictures_watched.texts.Font(value.font)) .. watching.field("size_px", watching.number_text(value.size_px)) .. watching.field("color", images_watched.texts.Color(value.color)) .. watching.field("left_px", watching.number_text(value.left_px)) .. watching.field("baseline_px", watching.number_text(value.baseline_px)))
end

function kinds.SvgStep(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(painting.SvgStep, SvgStep))
	local function create_observed_value(value)
		--: is(value, painting.SvgStep)
		--: returns(SvgStep)
		local own = { discriminator = "SVG", frame = value.frame, content = watching.content(keeps(watcher, "SvgStep.content")).create_observed_value(value.content) } --: is(own, SvgStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.SvgStep(value)
	--: is(value, SvgStep)
	--: returns(String)
	return watching.fields("SvgStep", watching.field("frame", images_watched.texts.Frame(value.frame)) .. watching.field("content", watching.content_text(value.content)))
end

function kinds.BlurredStep(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(painting.BlurredStep, BlurredStep))
	local function create_observed_value(value)
		--: is(value, painting.BlurredStep)
		--: returns(BlurredStep)
		local own = { discriminator = "blurred", frame = value.frame, image = kind_images_Image(watcher).create_observed_value(value.image), standard_deviation_px = value.standard_deviation_px, mixing = value.mixing } --: is(own, BlurredStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.BlurredStep(value)
	--: is(value, BlurredStep)
	--: returns(String)
	return watching.fields("BlurredStep", watching.field("frame", images_watched.texts.Frame(value.frame)) .. watching.field("image", images_watched.texts.Image(value.image)) .. watching.field("standard_deviation_px", watching.number_text(value.standard_deviation_px)) .. watching.field("mixing", pictures_watched.texts.Mixing(value.mixing)))
end

function kinds.Smooth(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(painting.Smooth, painting.Smooth))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Smooth(value)
	--: is(value, painting.Smooth)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.ResizedStep(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(painting.ResizedStep, ResizedStep))
	local function create_observed_value(value)
		--: is(value, painting.ResizedStep)
		--: returns(ResizedStep)
		local own = { discriminator = "resized", frame = value.frame, image = kind_images_Image(watcher).create_observed_value(value.image), kernel = value.kernel, mixing = value.mixing } --: is(own, ResizedStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.ResizedStep(value)
	--: is(value, ResizedStep)
	--: returns(String)
	return watching.fields("ResizedStep", watching.field("frame", images_watched.texts.Frame(value.frame)) .. watching.field("image", images_watched.texts.Image(value.image)) .. watching.field("kernel", texts.Smooth(value.kernel)) .. watching.field("mixing", pictures_watched.texts.Mixing(value.mixing)))
end

function kinds.MovedStep(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(painting.MovedStep, MovedStep))
	local function create_observed_value(value)
		--: is(value, painting.MovedStep)
		--: returns(MovedStep)
		local own = { discriminator = "moved", frame = value.frame, image = kind_images_Image(watcher).create_observed_value(value.image), degrees_clockwise = value.degrees_clockwise, around_x_px = value.around_x_px, around_y_px = value.around_y_px, right_px = value.right_px, down_px = value.down_px, mixing = value.mixing } --: is(own, MovedStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.MovedStep(value)
	--: is(value, MovedStep)
	--: returns(String)
	return watching.fields("MovedStep", watching.field("frame", images_watched.texts.Frame(value.frame)) .. watching.field("image", images_watched.texts.Image(value.image)) .. watching.field("degrees_clockwise", watching.number_text(value.degrees_clockwise)) .. watching.field("around_x_px", watching.number_text(value.around_x_px)) .. watching.field("around_y_px", watching.number_text(value.around_y_px)) .. watching.field("right_px", watching.number_text(value.right_px)) .. watching.field("down_px", watching.number_text(value.down_px)) .. watching.field("mixing", pictures_watched.texts.Mixing(value.mixing)))
end

function kinds.CalculatedStep(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(painting.CalculatedStep, CalculatedStep))
	local function create_observed_value(value)
		--: is(value, painting.CalculatedStep)
		--: returns(CalculatedStep)
		local own = { discriminator = "calculated", frame = value.frame, images = watching.list(kind_images_Image(watcher)).create_observed_value(value.images), px_per_unit = value.px_per_unit, red = value.red, green = value.green, blue = value.blue, opacity = value.opacity, mixing = value.mixing } --: is(own, CalculatedStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.CalculatedStep(value)
	--: is(value, CalculatedStep)
	--: returns(String)
	return watching.fields("CalculatedStep", watching.field("frame", images_watched.texts.Frame(value.frame)) .. watching.field("images", watching.list_text(images_watched.texts.Image)(value.images)) .. watching.field("px_per_unit", watching.number_text(value.px_per_unit)) .. watching.field("red", formulas_watched.texts.Formula(value.red)) .. watching.field("green", formulas_watched.texts.Formula(value.green)) .. watching.field("blue", formulas_watched.texts.Formula(value.blue)) .. watching.field("opacity", formulas_watched.texts.Formula(value.opacity)) .. watching.field("mixing", pictures_watched.texts.Mixing(value.mixing)))
end

function kinds.MixedStep(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(painting.MixedStep, MixedStep))
	local function create_observed_value(value)
		--: is(value, painting.MixedStep)
		--: returns(MixedStep)
		local own = { discriminator = "mixed", frame = value.frame, from = kind_images_Image(watcher).create_observed_value(value.from), to = kind_images_Image(watcher).create_observed_value(value.to), share = value.share, mask = watching.optional(kind_images_Image(watcher)).create_observed_value(value.mask), mixing = value.mixing } --: is(own, MixedStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.MixedStep(value)
	--: is(value, MixedStep)
	--: returns(String)
	return watching.fields("MixedStep", watching.field("frame", images_watched.texts.Frame(value.frame)) .. watching.field("from", images_watched.texts.Image(value.from)) .. watching.field("to", images_watched.texts.Image(value.to)) .. watching.field("share", watching.number_text(value.share)) .. watching.field("mask", watching.optional_text(images_watched.texts.Image)(value.mask)) .. watching.field("mixing", pictures_watched.texts.Mixing(value.mixing)))
end

function kinds.LaidStep(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(painting.LaidStep, LaidStep))
	local function create_observed_value(value)
		--: is(value, painting.LaidStep)
		--: returns(LaidStep)
		local own = { discriminator = "laid", frame = value.frame, below = kind_images_Image(watcher).create_observed_value(value.below), above = kind_images_Image(watcher).create_observed_value(value.above), blend = value.blend, mixing = value.mixing } --: is(own, LaidStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.LaidStep(value)
	--: is(value, LaidStep)
	--: returns(String)
	return watching.fields("LaidStep", watching.field("frame", images_watched.texts.Frame(value.frame)) .. watching.field("below", images_watched.texts.Image(value.below)) .. watching.field("above", images_watched.texts.Image(value.above)) .. watching.field("blend", pictures_watched.texts.Blend(value.blend)) .. watching.field("mixing", pictures_watched.texts.Mixing(value.mixing)))
end

function kinds.Step(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(painting.Step, Step))
	local function create_observed_value(value)
		--: is(value, painting.Step)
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
	--: returns(watching.ValueWrapper(painting.Painter, painting.Painter))
	local function unwrap(value)
		--: is(value, painting.Painter)
		--: returns(painting.Painter)
		return Painter_originals[value] or value
	end
	local function wrap(value)
		--: is(value, painting.Painter)
		--: returns(painting.Painter)
		local own_why_not = value.why_not
		local own_paint = value.paint
		local kept = {} --: is(kept, List(painting.Painter))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			most_off = value.most_off,
			why_not = function(given)
			local given_noted = kinds.Step(watcher).create_observed_value(given)
			return watching.wrap_sync_function(function() return own_why_not(kinds.Step(watcher).unwrap(given)) end, watching.optional(watching.text), watcher.began, function(answer)
				local call = { does = "painting.Painter.why_not", on = on(), given = given_noted, answer = answer } --: is(call, Painter_why_not)
				return call
			end)()
		end,
			paint = function(given, told)
			local given_noted = kinds.Step(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_paint(kinds.Step(watcher).unwrap(given), own_told) end, kind_images_Image(watcher), watcher.began, function(result)
				local call = { does = "painting.Painter.paint", on = on(), given = given_noted, result = result } --: is(call, Painter_paint)
				return call
			end)(told)
		end,
		} --: is(wrapped, painting.Painter)
		kept[1] = wrapped
		Painter_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Painter(value)
	--: is(value, painting.Painter)
	--: returns(String)
	return watching.fields("Painter", watching.field("name", watching.quoted(value.name)) .. watching.field("most_off", watching.number_text(value.most_off)))
end
function walks.Painter(value, visitor)
	--: is(value, painting.Painter)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Painter
	if take then take(value) end
end

function M.Painter(value, watcher)
	--: is(value, painting.Painter)
	--: is(watcher, Watcher)
	--: returns(painting.Painter)
	return kinds.Painter(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "pictures.PictureSource.read" then
		pictures_watched.visit(call, pictures_visitor(visitor))
	elseif call.does == "painting.Painter.why_not" then
		walks.Painter(call.on, visitor)
	else
		walks.Painter(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "pictures.PictureSource.read" then
		return pictures_watched.to_text(call)
	elseif call.does == "painting.Painter.why_not" then
		return texts.Painter(call.on) .. ": why_not" .. "(" .. texts.Step(call.given) .. ")" .. watching.answer_text(watching.optional_text(watching.quoted))(call.answer)
	else
		return texts.Painter(call.on) .. ": paint(" .. texts.Step(call.given) .. ")" .. watching.result_text(images_watched.texts.Image)(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
