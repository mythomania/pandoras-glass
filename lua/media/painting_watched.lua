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
--: TextStep = { is = "text", frame = images.Frame, text = watching.Content, font = pictures_watched.Font, size_px = Number, color = images.Color, left_px = Number, baseline_px = Number }
--: SvgStep = { is = "SVG", frame = images.Frame, content = watching.Content }
--: BlurredStep = { is = "blurred", frame = images.Frame, image = images_watched.Image, standard_deviation_px = Number, mixing = pictures.Mixing }
--: ResizedStep = { is = "resized", frame = images.Frame, image = images_watched.Image, kernel = painting.Smooth, mixing = pictures.Mixing }
--: MovedStep = { is = "moved", frame = images.Frame, image = images_watched.Image, degrees_clockwise = Number, around_x_px = Number, around_y_px = Number, right_px = Number, down_px = Number, mixing = pictures.Mixing }
--: CalculatedStep = { is = "calculated", frame = images.Frame, images = List(images_watched.Image), px_per_unit = Number, red = formulas.Formula, green = formulas.Formula, blue = formulas.Formula, opacity = formulas.Formula, mixing = pictures.Mixing }
--: MixedStep = { is = "mixed", frame = images.Frame, from = images_watched.Image, to = images_watched.Image, share = Number, mask = Optional(images_watched.Image), mixing = pictures.Mixing }
--: LaidStep = { is = "laid", frame = images.Frame, below = images_watched.Image, above = images_watched.Image, blend = pictures.Blend, mixing = pictures.Mixing }
--: Step = OneOf(painting.NoiseStep, TextStep, SvgStep, BlurredStep, ResizedStep, MovedStep, CalculatedStep, MixedStep, LaidStep)
--: Painter_why_not = { does = "painting.Painter.why_not", on = painting.Painter, given = Step, answer = Optional(watching.Answer(Optional(String))) }
--: Painter_paint = { does = "painting.Painter.paint", on = painting.Painter, given = Step, result = Optional(results.Result(images_watched.Image)) }
--: Call = OneOf(Painter_why_not, Painter_paint, pictures_watched.Call)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Painter = Optional(Function({ painting.Painter }, {})), PictureSource = Optional(Function({ pictures.PictureSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Painter_originals = weak_map() --: is(Painter_originals, Map(painting.Painter, painting.Painter))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function values_watcher(watcher)
	--: is(watcher, Watcher)
	return {  }
end
--: is_function(values_watcher, { Watcher }, { values_watched.Watcher })

local function formulas_watcher(watcher)
	--: is(watcher, Watcher)
	return {  }
end
--: is_function(formulas_watcher, { Watcher }, { formulas_watched.Watcher })
local function kind_formulas_Formula(watcher)
	--: is(watcher, Watcher)
	return formulas_watched.kinds.Formula(formulas_watcher(watcher))
end

local function images_watcher(watcher)
	--: is(watcher, Watcher)
	return { keeps_content = watcher.keeps_content }
end
--: is_function(images_watcher, { Watcher }, { images_watched.Watcher })
local function kind_images_Frame(watcher)
	--: is(watcher, Watcher)
	return images_watched.kinds.Frame(images_watcher(watcher))
end
local function kind_images_Image(watcher)
	--: is(watcher, Watcher)
	return images_watched.kinds.Image(images_watcher(watcher))
end
local function kind_images_Color(watcher)
	--: is(watcher, Watcher)
	return images_watched.kinds.Color(images_watcher(watcher))
end

local function pictures_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(pictures_watcher, { Watcher }, { pictures_watched.Watcher })
local function pictures_visitor(visitor)
	--: is(visitor, Visitor)
	return { PictureSource = visitor.PictureSource }
end
--: is_function(pictures_visitor, { Visitor }, { pictures_watched.Visitor })
local function kind_pictures_Mixing(watcher)
	--: is(watcher, Watcher)
	return pictures_watched.kinds.Mixing(pictures_watcher(watcher))
end
local function kind_pictures_Blend(watcher)
	--: is(watcher, Watcher)
	return pictures_watched.kinds.Blend(pictures_watcher(watcher))
end
local function kind_pictures_Font(watcher)
	--: is(watcher, Watcher)
	return pictures_watched.kinds.Font(pictures_watcher(watcher))
end

function kinds.NoiseStep(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.NoiseStep, { Watcher }, { watching.Kind(painting.NoiseStep, painting.NoiseStep) })
function texts.NoiseStep(value)
	--: is(value, painting.NoiseStep)
	return watching.fields("NoiseStep", watching.field("frame", images_watched.texts.Frame(value.frame)) .. watching.field("seed", watching.number_text(value.seed)) .. watching.field("mean", watching.number_text(value.mean)) .. watching.field("standard_deviation", watching.number_text(value.standard_deviation)))
end

function kinds.TextStep(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, painting.TextStep)
		local own = { is = "text", frame = value.frame, text = watching.content(keeps(watcher, "TextStep.text")).note(value.text), font = kind_pictures_Font(watcher).note(value.font), size_px = value.size_px, color = value.color, left_px = value.left_px, baseline_px = value.baseline_px } --: is(own, TextStep)
		return own
	end
	--: is_function(note, { painting.TextStep }, { TextStep })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.TextStep, { Watcher }, { watching.Kind(painting.TextStep, TextStep) })
function texts.TextStep(value)
	--: is(value, TextStep)
	return watching.fields("TextStep", watching.field("frame", images_watched.texts.Frame(value.frame)) .. watching.field("text", watching.content_text(value.text)) .. watching.field("font", pictures_watched.texts.Font(value.font)) .. watching.field("size_px", watching.number_text(value.size_px)) .. watching.field("color", images_watched.texts.Color(value.color)) .. watching.field("left_px", watching.number_text(value.left_px)) .. watching.field("baseline_px", watching.number_text(value.baseline_px)))
end

function kinds.SvgStep(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, painting.SvgStep)
		local own = { is = "SVG", frame = value.frame, content = watching.content(keeps(watcher, "SvgStep.content")).note(value.content) } --: is(own, SvgStep)
		return own
	end
	--: is_function(note, { painting.SvgStep }, { SvgStep })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.SvgStep, { Watcher }, { watching.Kind(painting.SvgStep, SvgStep) })
function texts.SvgStep(value)
	--: is(value, SvgStep)
	return watching.fields("SvgStep", watching.field("frame", images_watched.texts.Frame(value.frame)) .. watching.field("content", watching.content_text(value.content)))
end

function kinds.BlurredStep(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, painting.BlurredStep)
		local own = { is = "blurred", frame = value.frame, image = kind_images_Image(watcher).note(value.image), standard_deviation_px = value.standard_deviation_px, mixing = value.mixing } --: is(own, BlurredStep)
		return own
	end
	--: is_function(note, { painting.BlurredStep }, { BlurredStep })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.BlurredStep, { Watcher }, { watching.Kind(painting.BlurredStep, BlurredStep) })
function texts.BlurredStep(value)
	--: is(value, BlurredStep)
	return watching.fields("BlurredStep", watching.field("frame", images_watched.texts.Frame(value.frame)) .. watching.field("image", images_watched.texts.Image(value.image)) .. watching.field("standard_deviation_px", watching.number_text(value.standard_deviation_px)) .. watching.field("mixing", pictures_watched.texts.Mixing(value.mixing)))
end

function kinds.Smooth(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Smooth, { Watcher }, { watching.Kind(painting.Smooth, painting.Smooth) })
function texts.Smooth(value)
	--: is(value, painting.Smooth)
	return watching.quoted(value)
end

function kinds.ResizedStep(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, painting.ResizedStep)
		local own = { is = "resized", frame = value.frame, image = kind_images_Image(watcher).note(value.image), kernel = value.kernel, mixing = value.mixing } --: is(own, ResizedStep)
		return own
	end
	--: is_function(note, { painting.ResizedStep }, { ResizedStep })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.ResizedStep, { Watcher }, { watching.Kind(painting.ResizedStep, ResizedStep) })
function texts.ResizedStep(value)
	--: is(value, ResizedStep)
	return watching.fields("ResizedStep", watching.field("frame", images_watched.texts.Frame(value.frame)) .. watching.field("image", images_watched.texts.Image(value.image)) .. watching.field("kernel", texts.Smooth(value.kernel)) .. watching.field("mixing", pictures_watched.texts.Mixing(value.mixing)))
end

function kinds.MovedStep(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, painting.MovedStep)
		local own = { is = "moved", frame = value.frame, image = kind_images_Image(watcher).note(value.image), degrees_clockwise = value.degrees_clockwise, around_x_px = value.around_x_px, around_y_px = value.around_y_px, right_px = value.right_px, down_px = value.down_px, mixing = value.mixing } --: is(own, MovedStep)
		return own
	end
	--: is_function(note, { painting.MovedStep }, { MovedStep })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.MovedStep, { Watcher }, { watching.Kind(painting.MovedStep, MovedStep) })
function texts.MovedStep(value)
	--: is(value, MovedStep)
	return watching.fields("MovedStep", watching.field("frame", images_watched.texts.Frame(value.frame)) .. watching.field("image", images_watched.texts.Image(value.image)) .. watching.field("degrees_clockwise", watching.number_text(value.degrees_clockwise)) .. watching.field("around_x_px", watching.number_text(value.around_x_px)) .. watching.field("around_y_px", watching.number_text(value.around_y_px)) .. watching.field("right_px", watching.number_text(value.right_px)) .. watching.field("down_px", watching.number_text(value.down_px)) .. watching.field("mixing", pictures_watched.texts.Mixing(value.mixing)))
end

function kinds.CalculatedStep(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, painting.CalculatedStep)
		local own = { is = "calculated", frame = value.frame, images = watching.list(kind_images_Image(watcher)).note(value.images), px_per_unit = value.px_per_unit, red = value.red, green = value.green, blue = value.blue, opacity = value.opacity, mixing = value.mixing } --: is(own, CalculatedStep)
		return own
	end
	--: is_function(note, { painting.CalculatedStep }, { CalculatedStep })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.CalculatedStep, { Watcher }, { watching.Kind(painting.CalculatedStep, CalculatedStep) })
function texts.CalculatedStep(value)
	--: is(value, CalculatedStep)
	return watching.fields("CalculatedStep", watching.field("frame", images_watched.texts.Frame(value.frame)) .. watching.field("images", watching.list_text(images_watched.texts.Image)(value.images)) .. watching.field("px_per_unit", watching.number_text(value.px_per_unit)) .. watching.field("red", formulas_watched.texts.Formula(value.red)) .. watching.field("green", formulas_watched.texts.Formula(value.green)) .. watching.field("blue", formulas_watched.texts.Formula(value.blue)) .. watching.field("opacity", formulas_watched.texts.Formula(value.opacity)) .. watching.field("mixing", pictures_watched.texts.Mixing(value.mixing)))
end

function kinds.MixedStep(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, painting.MixedStep)
		local own = { is = "mixed", frame = value.frame, from = kind_images_Image(watcher).note(value.from), to = kind_images_Image(watcher).note(value.to), share = value.share, mask = watching.optional(kind_images_Image(watcher)).note(value.mask), mixing = value.mixing } --: is(own, MixedStep)
		return own
	end
	--: is_function(note, { painting.MixedStep }, { MixedStep })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.MixedStep, { Watcher }, { watching.Kind(painting.MixedStep, MixedStep) })
function texts.MixedStep(value)
	--: is(value, MixedStep)
	return watching.fields("MixedStep", watching.field("frame", images_watched.texts.Frame(value.frame)) .. watching.field("from", images_watched.texts.Image(value.from)) .. watching.field("to", images_watched.texts.Image(value.to)) .. watching.field("share", watching.number_text(value.share)) .. watching.field("mask", watching.optional_text(images_watched.texts.Image)(value.mask)) .. watching.field("mixing", pictures_watched.texts.Mixing(value.mixing)))
end

function kinds.LaidStep(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, painting.LaidStep)
		local own = { is = "laid", frame = value.frame, below = kind_images_Image(watcher).note(value.below), above = kind_images_Image(watcher).note(value.above), blend = value.blend, mixing = value.mixing } --: is(own, LaidStep)
		return own
	end
	--: is_function(note, { painting.LaidStep }, { LaidStep })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.LaidStep, { Watcher }, { watching.Kind(painting.LaidStep, LaidStep) })
function texts.LaidStep(value)
	--: is(value, LaidStep)
	return watching.fields("LaidStep", watching.field("frame", images_watched.texts.Frame(value.frame)) .. watching.field("below", images_watched.texts.Image(value.below)) .. watching.field("above", images_watched.texts.Image(value.above)) .. watching.field("blend", pictures_watched.texts.Blend(value.blend)) .. watching.field("mixing", pictures_watched.texts.Mixing(value.mixing)))
end

function kinds.Step(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, painting.Step)
		if value.is == "noise" then return kinds.NoiseStep(watcher).note(value)
		elseif value.is == "text" then return kinds.TextStep(watcher).note(value)
		elseif value.is == "SVG" then return kinds.SvgStep(watcher).note(value)
		elseif value.is == "blurred" then return kinds.BlurredStep(watcher).note(value)
		elseif value.is == "resized" then return kinds.ResizedStep(watcher).note(value)
		elseif value.is == "moved" then return kinds.MovedStep(watcher).note(value)
		elseif value.is == "calculated" then return kinds.CalculatedStep(watcher).note(value)
		elseif value.is == "mixed" then return kinds.MixedStep(watcher).note(value)
		else return kinds.LaidStep(watcher).note(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Step, { Watcher }, { watching.Kind(painting.Step, Step) })
function texts.Step(value)
	--: is(value, Step)
		if value.is == "noise" then return texts.NoiseStep(value)
		elseif value.is == "text" then return texts.TextStep(value)
		elseif value.is == "SVG" then return texts.SvgStep(value)
		elseif value.is == "blurred" then return texts.BlurredStep(value)
		elseif value.is == "resized" then return texts.ResizedStep(value)
		elseif value.is == "moved" then return texts.MovedStep(value)
		elseif value.is == "calculated" then return texts.CalculatedStep(value)
		elseif value.is == "mixed" then return texts.MixedStep(value)
		else return texts.LaidStep(value) end
end

function kinds.Painter(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, painting.Painter)
		return Painter_originals[value] or value
	end
	--: is_function(unwrap, { painting.Painter }, { painting.Painter })
	local function wrap(value)
		--: is(value, painting.Painter)
		local own_why_not = value.why_not
		local own_paint = value.paint
		local kept = {} --: is(kept, List(painting.Painter))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			most_off = value.most_off,
			why_not = function(given)
			local given_noted = kinds.Step(watcher).note(given)
			return watching.answered(function() return own_why_not(kinds.Step(watcher).unwrap(given)) end, watching.optional(watching.text), watcher.began, function(answer)
				local call = { does = "painting.Painter.why_not", on = on(), given = given_noted, answer = answer } --: is(call, Painter_why_not)
				return call
			end)()
		end,
			paint = function(given, told)
			local given_noted = kinds.Step(watcher).note(given)
			return watching.called(function(own_told) return own_paint(kinds.Step(watcher).unwrap(given), own_told) end, kind_images_Image(watcher), watcher.began, function(result)
				local call = { does = "painting.Painter.paint", on = on(), given = given_noted, result = result } --: is(call, Painter_paint)
				return call
			end)(told)
		end,
		} --: is(wrapped, painting.Painter)
		kept[1] = wrapped
		Painter_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { painting.Painter }, { painting.Painter })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Painter, { Watcher }, { watching.Kind(painting.Painter, painting.Painter) })
function texts.Painter(value)
	--: is(value, painting.Painter)
	return watching.fields("Painter", watching.field("name", watching.quoted(value.name)) .. watching.field("most_off", watching.number_text(value.most_off)))
end
function walks.Painter(value, visitor)
	--: is(value, painting.Painter)
	--: is(visitor, Visitor)
	local take = visitor.Painter
	if take then take(value) end
end

function M.Painter(value, watcher)
	--: is(value, painting.Painter)
	--: is(watcher, Watcher)
	return kinds.Painter(watcher).wrap(value)
end
--: is_function(M.Painter, { painting.Painter, Watcher }, { painting.Painter })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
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
	if call.does == "pictures.PictureSource.read" then
		return pictures_watched.to_text(call)
	elseif call.does == "painting.Painter.why_not" then
		return texts.Painter(call.on) .. ": why_not" .. "(" .. texts.Step(call.given) .. ")" .. watching.answer_text(watching.optional_text(watching.quoted))(call.answer)
	else
		return texts.Painter(call.on) .. ": paint(" .. texts.Step(call.given) .. ")" .. watching.result_text(images_watched.texts.Image)(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
