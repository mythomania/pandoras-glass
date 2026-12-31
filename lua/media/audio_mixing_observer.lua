-- From lua/media/audio_mixing.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local audio_mixing = require("media.audio_mixing")
local results = require("results")
local call_observer = require("call_observer")
local animated_values = require("media.animated_values")
local animated_values_observer = require("media.animated_values_observer")
local sounds = require("media.sounds")
local sounds_observer = require("media.sounds_observer")

--: LouderStep = { discriminator = "louder", samples = sounds_observer.Samples, first = Number, times = animated_values.Value }
--: MixedStep = { discriminator = "mixed", all = List(sounds_observer.Samples) }
--: FilteredStep = { discriminator = "filtered", samples = sounds_observer.Samples, kept = sounds.Kept, hz = Number }
--: RearrangedStep = { discriminator = "rearranged", samples = sounds_observer.Samples, channels = List(List(Number)) }
--: ResampledStep = { discriminator = "resampled", samples = sounds_observer.Samples, samples_per_second = Number, count = Number, from = Number, step = Number }
--: StretchedStep = { discriminator = "stretched", samples = sounds_observer.Samples, speed = Number, count = Number }
--: Step = OneOf(audio_mixing.ToneStep, audio_mixing.NoiseStep, LouderStep, MixedStep, FilteredStep, RearrangedStep, ResampledStep, StretchedStep)
--: Mixer_why_not = { does = "audio_mixing.Mixer.why_not", on = audio_mixing.Mixer, given = Step, answer = Optional(call_observer.ReturnValue(Optional(String))) }
--: Mixer_mix = { does = "audio_mixing.Mixer.mix", on = audio_mixing.Mixer, given = Step, result = Optional(results.Result(sounds_observer.Samples)) }
--: Call = OneOf(Mixer_why_not, Mixer_mix, sounds_observer.Call)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ "Samples.values" }, { Boolean })) }
--: Visitor = { Mixer = Optional(Function({ audio_mixing.Mixer }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Mixer_originals = weak_map() --: is(Mixer_originals, Map(audio_mixing.Mixer, audio_mixing.Mixer))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, "Samples.values")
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

local function sounds_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(sounds_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function sounds_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(sounds_observer.Visitor)
	return { SoundSource = visitor.SoundSource }
end
local function kind_sounds_Samples(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.Samples, sounds_observer.Samples))
	return sounds_observer.kinds.Samples(sounds_watcher(watcher))
end
local function kind_sounds_Kept(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.Kept, sounds.Kept))
	return sounds_observer.kinds.Kept(sounds_watcher(watcher))
end

function kinds.ToneStep(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(audio_mixing.ToneStep, audio_mixing.ToneStep))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ToneStep(value)
	--: is(value, audio_mixing.ToneStep)
	--: returns(String)
	return call_observer.format_record("ToneStep", call_observer.format_field("samples_per_second", call_observer.text_from_number(value.samples_per_second)) .. call_observer.format_field("first", call_observer.text_from_number(value.first)) .. call_observer.format_field("count", call_observer.text_from_number(value.count)) .. call_observer.format_field("hz", call_observer.text_from_number(value.hz)))
end

function kinds.NoiseStep(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(audio_mixing.NoiseStep, audio_mixing.NoiseStep))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.NoiseStep(value)
	--: is(value, audio_mixing.NoiseStep)
	--: returns(String)
	return call_observer.format_record("NoiseStep", call_observer.format_field("samples_per_second", call_observer.text_from_number(value.samples_per_second)) .. call_observer.format_field("count", call_observer.text_from_number(value.count)) .. call_observer.format_field("seed", call_observer.text_from_number(value.seed)) .. call_observer.format_field("standard_deviation", call_observer.text_from_number(value.standard_deviation)))
end

function kinds.LouderStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(audio_mixing.LouderStep, LouderStep))
	local function create_observed_value(value)
		--: is(value, audio_mixing.LouderStep)
		--: returns(LouderStep)
		local own = { discriminator = "louder", samples = kind_sounds_Samples(watcher).create_observed_value(value.samples), first = value.first, times = value.times } --: is(own, LouderStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.LouderStep(value)
	--: is(value, LouderStep)
	--: returns(String)
	return call_observer.format_record("LouderStep", call_observer.format_field("samples", sounds_observer.texts.Samples(value.samples)) .. call_observer.format_field("first", call_observer.text_from_number(value.first)) .. call_observer.format_field("times", animated_values_observer.texts.Value(value.times)))
end

function kinds.MixedStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(audio_mixing.MixedStep, MixedStep))
	local function create_observed_value(value)
		--: is(value, audio_mixing.MixedStep)
		--: returns(MixedStep)
		local own = { discriminator = "mixed", all = call_observer.create_list_wrapper(kind_sounds_Samples(watcher)).create_observed_value(value.all) } --: is(own, MixedStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.MixedStep(value)
	--: is(value, MixedStep)
	--: returns(String)
	return call_observer.format_record("MixedStep", call_observer.format_field("all", call_observer.create_list_formatter(sounds_observer.texts.Samples)(value.all)))
end

function kinds.FilteredStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(audio_mixing.FilteredStep, FilteredStep))
	local function create_observed_value(value)
		--: is(value, audio_mixing.FilteredStep)
		--: returns(FilteredStep)
		local own = { discriminator = "filtered", samples = kind_sounds_Samples(watcher).create_observed_value(value.samples), kept = value.kept, hz = value.hz } --: is(own, FilteredStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.FilteredStep(value)
	--: is(value, FilteredStep)
	--: returns(String)
	return call_observer.format_record("FilteredStep", call_observer.format_field("samples", sounds_observer.texts.Samples(value.samples)) .. call_observer.format_field("kept", sounds_observer.texts.Kept(value.kept)) .. call_observer.format_field("hz", call_observer.text_from_number(value.hz)))
end

function kinds.RearrangedStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(audio_mixing.RearrangedStep, RearrangedStep))
	local function create_observed_value(value)
		--: is(value, audio_mixing.RearrangedStep)
		--: returns(RearrangedStep)
		local own = { discriminator = "rearranged", samples = kind_sounds_Samples(watcher).create_observed_value(value.samples), channels = value.channels } --: is(own, RearrangedStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.RearrangedStep(value)
	--: is(value, RearrangedStep)
	--: returns(String)
	return call_observer.format_record("RearrangedStep", call_observer.format_field("samples", sounds_observer.texts.Samples(value.samples)) .. call_observer.format_field("channels", call_observer.create_list_formatter(call_observer.create_list_formatter(call_observer.text_from_number))(value.channels)))
end

function kinds.ResampledStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(audio_mixing.ResampledStep, ResampledStep))
	local function create_observed_value(value)
		--: is(value, audio_mixing.ResampledStep)
		--: returns(ResampledStep)
		local own = { discriminator = "resampled", samples = kind_sounds_Samples(watcher).create_observed_value(value.samples), samples_per_second = value.samples_per_second, count = value.count, from = value.from, step = value.step } --: is(own, ResampledStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.ResampledStep(value)
	--: is(value, ResampledStep)
	--: returns(String)
	return call_observer.format_record("ResampledStep", call_observer.format_field("samples", sounds_observer.texts.Samples(value.samples)) .. call_observer.format_field("samples_per_second", call_observer.text_from_number(value.samples_per_second)) .. call_observer.format_field("count", call_observer.text_from_number(value.count)) .. call_observer.format_field("from", call_observer.text_from_number(value.from)) .. call_observer.format_field("step", call_observer.text_from_number(value.step)))
end

function kinds.StretchedStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(audio_mixing.StretchedStep, StretchedStep))
	local function create_observed_value(value)
		--: is(value, audio_mixing.StretchedStep)
		--: returns(StretchedStep)
		local own = { discriminator = "stretched", samples = kind_sounds_Samples(watcher).create_observed_value(value.samples), speed = value.speed, count = value.count } --: is(own, StretchedStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.StretchedStep(value)
	--: is(value, StretchedStep)
	--: returns(String)
	return call_observer.format_record("StretchedStep", call_observer.format_field("samples", sounds_observer.texts.Samples(value.samples)) .. call_observer.format_field("speed", call_observer.text_from_number(value.speed)) .. call_observer.format_field("count", call_observer.text_from_number(value.count)))
end

function kinds.Step(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(audio_mixing.Step, Step))
	local function create_observed_value(value)
		--: is(value, audio_mixing.Step)
		--: returns(Step)
		if value.discriminator == "tone" then return kinds.ToneStep(watcher).create_observed_value(value)
		elseif value.discriminator == "noise" then return kinds.NoiseStep(watcher).create_observed_value(value)
		elseif value.discriminator == "louder" then return kinds.LouderStep(watcher).create_observed_value(value)
		elseif value.discriminator == "mixed" then return kinds.MixedStep(watcher).create_observed_value(value)
		elseif value.discriminator == "filtered" then return kinds.FilteredStep(watcher).create_observed_value(value)
		elseif value.discriminator == "rearranged" then return kinds.RearrangedStep(watcher).create_observed_value(value)
		elseif value.discriminator == "resampled" then return kinds.ResampledStep(watcher).create_observed_value(value)
		else return kinds.StretchedStep(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Step(value)
	--: is(value, Step)
	--: returns(String)
		if value.discriminator == "tone" then return texts.ToneStep(value)
		elseif value.discriminator == "noise" then return texts.NoiseStep(value)
		elseif value.discriminator == "louder" then return texts.LouderStep(value)
		elseif value.discriminator == "mixed" then return texts.MixedStep(value)
		elseif value.discriminator == "filtered" then return texts.FilteredStep(value)
		elseif value.discriminator == "rearranged" then return texts.RearrangedStep(value)
		elseif value.discriminator == "resampled" then return texts.ResampledStep(value)
		else return texts.StretchedStep(value) end
end

function kinds.Mixer(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(audio_mixing.Mixer, audio_mixing.Mixer))
	local function unwrap(value)
		--: is(value, audio_mixing.Mixer)
		--: returns(audio_mixing.Mixer)
		return Mixer_originals[value] or value
	end
	local function wrap(value)
		--: is(value, audio_mixing.Mixer)
		--: returns(audio_mixing.Mixer)
		local own_why_not = value.why_not
		local own_mix = value.mix
		local kept = {} --: is(kept, List(audio_mixing.Mixer))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			most_off = value.most_off,
			why_not = function(given)
			local given_noted = kinds.Step(watcher).create_observed_value(given)
			return call_observer.wrap_sync_function(function() return own_why_not(kinds.Step(watcher).unwrap(given)) end, call_observer.create_optional_wrapper(call_observer.text_wrapper), watcher.began, function(answer)
				local call = { does = "audio_mixing.Mixer.why_not", on = on(), given = given_noted, answer = answer } --: is(call, Mixer_why_not)
				return call
			end)()
		end,
			mix = function(given, told)
			local given_noted = kinds.Step(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_mix(kinds.Step(watcher).unwrap(given), own_told) end, kind_sounds_Samples(watcher), watcher.began, function(result)
				local call = { does = "audio_mixing.Mixer.mix", on = on(), given = given_noted, result = result } --: is(call, Mixer_mix)
				return call
			end)(told)
		end,
		} --: is(wrapped, audio_mixing.Mixer)
		kept[1] = wrapped
		Mixer_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Mixer(value)
	--: is(value, audio_mixing.Mixer)
	--: returns(String)
	return call_observer.format_record("Mixer", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("most_off", call_observer.text_from_number(value.most_off)))
end
function walks.Mixer(value, visitor)
	--: is(value, audio_mixing.Mixer)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Mixer
	if take then take(value) end
end

function M.Mixer(value, watcher)
	--: is(value, audio_mixing.Mixer)
	--: is(watcher, Watcher)
	--: returns(audio_mixing.Mixer)
	return kinds.Mixer(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "sounds.SoundSource.read" then
		sounds_observer.visit(call, sounds_visitor(visitor))
	elseif call.does == "audio_mixing.Mixer.why_not" then
		walks.Mixer(call.on, visitor)
	else
		walks.Mixer(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "sounds.SoundSource.read" then
		return sounds_observer.to_text(call)
	elseif call.does == "audio_mixing.Mixer.why_not" then
		return texts.Mixer(call.on) .. ": why_not" .. "(" .. texts.Step(call.given) .. ")" .. call_observer.create_return_value_formatter(call_observer.create_optional_formatter(call_observer.quote_text))(call.answer)
	else
		return texts.Mixer(call.on) .. ": mix(" .. texts.Step(call.given) .. ")" .. call_observer.create_result_formatter(sounds_observer.texts.Samples)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
