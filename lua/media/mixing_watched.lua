-- From lua/media/mixing.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local mixing = require("media.mixing")
local results = require("results")
local watching = require("watching")
local values = require("media.values")
local values_watched = require("media.values_watched")
local sounds = require("media.sounds")
local sounds_watched = require("media.sounds_watched")

--: LouderStep = { is = "louder", samples = sounds_watched.Samples, first = Number, times = values.Value }
--: MixedStep = { is = "mixed", all = List(sounds_watched.Samples) }
--: FilteredStep = { is = "filtered", samples = sounds_watched.Samples, kept = sounds.Kept, hz = Number }
--: RearrangedStep = { is = "rearranged", samples = sounds_watched.Samples, channels = List(List(Number)) }
--: ResampledStep = { is = "resampled", samples = sounds_watched.Samples, samples_per_second = Number, count = Number, from = Number, step = Number }
--: StretchedStep = { is = "stretched", samples = sounds_watched.Samples, speed = Number, count = Number }
--: Step = OneOf(mixing.ToneStep, mixing.NoiseStep, LouderStep, MixedStep, FilteredStep, RearrangedStep, ResampledStep, StretchedStep)
--: Mixer_why_not = { does = "mixing.Mixer.why_not", on = mixing.Mixer, given = Step, answer = Optional(watching.Answer(Optional(String))) }
--: Mixer_mix = { does = "mixing.Mixer.mix", on = mixing.Mixer, given = Step, result = Optional(results.Result(sounds_watched.Samples)) }
--: Call = OneOf(Mixer_why_not, Mixer_mix, sounds_watched.Call)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ "Samples.values" }, { Boolean })) }
--: Visitor = { Mixer = Optional(Function({ mixing.Mixer }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Mixer_originals = weak_map() --: is(Mixer_originals, Map(mixing.Mixer, mixing.Mixer))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, "Samples.values")
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function values_watcher(watcher)
	--: is(watcher, Watcher)
	return {  }
end
--: is_function(values_watcher, { Watcher }, { values_watched.Watcher })
local function kind_values_Value(watcher)
	--: is(watcher, Watcher)
	return values_watched.kinds.Value(values_watcher(watcher))
end

local function sounds_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(sounds_watcher, { Watcher }, { sounds_watched.Watcher })
local function sounds_visitor(visitor)
	--: is(visitor, Visitor)
	return { SoundSource = visitor.SoundSource }
end
--: is_function(sounds_visitor, { Visitor }, { sounds_watched.Visitor })
local function kind_sounds_Samples(watcher)
	--: is(watcher, Watcher)
	return sounds_watched.kinds.Samples(sounds_watcher(watcher))
end
local function kind_sounds_Kept(watcher)
	--: is(watcher, Watcher)
	return sounds_watched.kinds.Kept(sounds_watcher(watcher))
end

function kinds.ToneStep(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.ToneStep, { Watcher }, { watching.Kind(mixing.ToneStep, mixing.ToneStep) })
function texts.ToneStep(value)
	--: is(value, mixing.ToneStep)
	return watching.fields("ToneStep", watching.field("samples_per_second", watching.number_text(value.samples_per_second)) .. watching.field("first", watching.number_text(value.first)) .. watching.field("count", watching.number_text(value.count)) .. watching.field("hz", watching.number_text(value.hz)))
end

function kinds.NoiseStep(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.NoiseStep, { Watcher }, { watching.Kind(mixing.NoiseStep, mixing.NoiseStep) })
function texts.NoiseStep(value)
	--: is(value, mixing.NoiseStep)
	return watching.fields("NoiseStep", watching.field("samples_per_second", watching.number_text(value.samples_per_second)) .. watching.field("count", watching.number_text(value.count)) .. watching.field("seed", watching.number_text(value.seed)) .. watching.field("standard_deviation", watching.number_text(value.standard_deviation)))
end

function kinds.LouderStep(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, mixing.LouderStep)
		local own = { is = "louder", samples = kind_sounds_Samples(watcher).note(value.samples), first = value.first, times = value.times } --: is(own, LouderStep)
		return own
	end
	--: is_function(note, { mixing.LouderStep }, { LouderStep })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.LouderStep, { Watcher }, { watching.Kind(mixing.LouderStep, LouderStep) })
function texts.LouderStep(value)
	--: is(value, LouderStep)
	return watching.fields("LouderStep", watching.field("samples", sounds_watched.texts.Samples(value.samples)) .. watching.field("first", watching.number_text(value.first)) .. watching.field("times", values_watched.texts.Value(value.times)))
end

function kinds.MixedStep(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, mixing.MixedStep)
		local own = { is = "mixed", all = watching.list(kind_sounds_Samples(watcher)).note(value.all) } --: is(own, MixedStep)
		return own
	end
	--: is_function(note, { mixing.MixedStep }, { MixedStep })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.MixedStep, { Watcher }, { watching.Kind(mixing.MixedStep, MixedStep) })
function texts.MixedStep(value)
	--: is(value, MixedStep)
	return watching.fields("MixedStep", watching.field("all", watching.list_text(sounds_watched.texts.Samples)(value.all)))
end

function kinds.FilteredStep(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, mixing.FilteredStep)
		local own = { is = "filtered", samples = kind_sounds_Samples(watcher).note(value.samples), kept = value.kept, hz = value.hz } --: is(own, FilteredStep)
		return own
	end
	--: is_function(note, { mixing.FilteredStep }, { FilteredStep })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.FilteredStep, { Watcher }, { watching.Kind(mixing.FilteredStep, FilteredStep) })
function texts.FilteredStep(value)
	--: is(value, FilteredStep)
	return watching.fields("FilteredStep", watching.field("samples", sounds_watched.texts.Samples(value.samples)) .. watching.field("kept", sounds_watched.texts.Kept(value.kept)) .. watching.field("hz", watching.number_text(value.hz)))
end

function kinds.RearrangedStep(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, mixing.RearrangedStep)
		local own = { is = "rearranged", samples = kind_sounds_Samples(watcher).note(value.samples), channels = value.channels } --: is(own, RearrangedStep)
		return own
	end
	--: is_function(note, { mixing.RearrangedStep }, { RearrangedStep })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.RearrangedStep, { Watcher }, { watching.Kind(mixing.RearrangedStep, RearrangedStep) })
function texts.RearrangedStep(value)
	--: is(value, RearrangedStep)
	return watching.fields("RearrangedStep", watching.field("samples", sounds_watched.texts.Samples(value.samples)) .. watching.field("channels", watching.list_text(watching.list_text(watching.number_text))(value.channels)))
end

function kinds.ResampledStep(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, mixing.ResampledStep)
		local own = { is = "resampled", samples = kind_sounds_Samples(watcher).note(value.samples), samples_per_second = value.samples_per_second, count = value.count, from = value.from, step = value.step } --: is(own, ResampledStep)
		return own
	end
	--: is_function(note, { mixing.ResampledStep }, { ResampledStep })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.ResampledStep, { Watcher }, { watching.Kind(mixing.ResampledStep, ResampledStep) })
function texts.ResampledStep(value)
	--: is(value, ResampledStep)
	return watching.fields("ResampledStep", watching.field("samples", sounds_watched.texts.Samples(value.samples)) .. watching.field("samples_per_second", watching.number_text(value.samples_per_second)) .. watching.field("count", watching.number_text(value.count)) .. watching.field("from", watching.number_text(value.from)) .. watching.field("step", watching.number_text(value.step)))
end

function kinds.StretchedStep(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, mixing.StretchedStep)
		local own = { is = "stretched", samples = kind_sounds_Samples(watcher).note(value.samples), speed = value.speed, count = value.count } --: is(own, StretchedStep)
		return own
	end
	--: is_function(note, { mixing.StretchedStep }, { StretchedStep })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.StretchedStep, { Watcher }, { watching.Kind(mixing.StretchedStep, StretchedStep) })
function texts.StretchedStep(value)
	--: is(value, StretchedStep)
	return watching.fields("StretchedStep", watching.field("samples", sounds_watched.texts.Samples(value.samples)) .. watching.field("speed", watching.number_text(value.speed)) .. watching.field("count", watching.number_text(value.count)))
end

function kinds.Step(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, mixing.Step)
		if value.is == "tone" then return kinds.ToneStep(watcher).note(value)
		elseif value.is == "noise" then return kinds.NoiseStep(watcher).note(value)
		elseif value.is == "louder" then return kinds.LouderStep(watcher).note(value)
		elseif value.is == "mixed" then return kinds.MixedStep(watcher).note(value)
		elseif value.is == "filtered" then return kinds.FilteredStep(watcher).note(value)
		elseif value.is == "rearranged" then return kinds.RearrangedStep(watcher).note(value)
		elseif value.is == "resampled" then return kinds.ResampledStep(watcher).note(value)
		else return kinds.StretchedStep(watcher).note(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Step, { Watcher }, { watching.Kind(mixing.Step, Step) })
function texts.Step(value)
	--: is(value, Step)
		if value.is == "tone" then return texts.ToneStep(value)
		elseif value.is == "noise" then return texts.NoiseStep(value)
		elseif value.is == "louder" then return texts.LouderStep(value)
		elseif value.is == "mixed" then return texts.MixedStep(value)
		elseif value.is == "filtered" then return texts.FilteredStep(value)
		elseif value.is == "rearranged" then return texts.RearrangedStep(value)
		elseif value.is == "resampled" then return texts.ResampledStep(value)
		else return texts.StretchedStep(value) end
end

function kinds.Mixer(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, mixing.Mixer)
		return Mixer_originals[value] or value
	end
	--: is_function(unwrap, { mixing.Mixer }, { mixing.Mixer })
	local function wrap(value)
		--: is(value, mixing.Mixer)
		local own_why_not = value.why_not
		local own_mix = value.mix
		local kept = {} --: is(kept, List(mixing.Mixer))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			most_off = value.most_off,
			why_not = function(given)
			local given_noted = kinds.Step(watcher).note(given)
			return watching.answered(function() return own_why_not(kinds.Step(watcher).unwrap(given)) end, watching.optional(watching.text), watcher.began, function(answer)
				local call = { does = "mixing.Mixer.why_not", on = on(), given = given_noted, answer = answer } --: is(call, Mixer_why_not)
				return call
			end)()
		end,
			mix = function(given, told)
			local given_noted = kinds.Step(watcher).note(given)
			return watching.called(function(own_told) return own_mix(kinds.Step(watcher).unwrap(given), own_told) end, kind_sounds_Samples(watcher), watcher.began, function(result)
				local call = { does = "mixing.Mixer.mix", on = on(), given = given_noted, result = result } --: is(call, Mixer_mix)
				return call
			end)(told)
		end,
		} --: is(wrapped, mixing.Mixer)
		kept[1] = wrapped
		Mixer_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { mixing.Mixer }, { mixing.Mixer })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Mixer, { Watcher }, { watching.Kind(mixing.Mixer, mixing.Mixer) })
function texts.Mixer(value)
	--: is(value, mixing.Mixer)
	return watching.fields("Mixer", watching.field("name", watching.quoted(value.name)) .. watching.field("most_off", watching.number_text(value.most_off)))
end
function walks.Mixer(value, visitor)
	--: is(value, mixing.Mixer)
	--: is(visitor, Visitor)
	local take = visitor.Mixer
	if take then take(value) end
end

function M.Mixer(value, watcher)
	--: is(value, mixing.Mixer)
	--: is(watcher, Watcher)
	return kinds.Mixer(watcher).wrap(value)
end
--: is_function(M.Mixer, { mixing.Mixer, Watcher }, { mixing.Mixer })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "sounds.SoundSource.read" then
		sounds_watched.visit(call, sounds_visitor(visitor))
	elseif call.does == "mixing.Mixer.why_not" then
		walks.Mixer(call.on, visitor)
	else
		walks.Mixer(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "sounds.SoundSource.read" then
		return sounds_watched.to_text(call)
	elseif call.does == "mixing.Mixer.why_not" then
		return texts.Mixer(call.on) .. ": why_not" .. "(" .. texts.Step(call.given) .. ")" .. watching.answer_text(watching.optional_text(watching.quoted))(call.answer)
	else
		return texts.Mixer(call.on) .. ": mix(" .. texts.Step(call.given) .. ")" .. watching.result_text(sounds_watched.texts.Samples)(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
