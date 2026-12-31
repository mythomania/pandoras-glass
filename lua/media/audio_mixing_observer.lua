-- From lua/media/audio_mixing.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local audio_mixing = require("media.audio_mixing")
local results = require("results")
local call_observer = require("call_observer")
local animated_values = require("media.animated_values")
local animated_values_observer = require("media.animated_values_observer")
local sounds = require("media.sounds")
local sounds_observer = require("media.sounds_observer")

--: AmplificationStep = { discriminator = "amplified", samples = sounds_observer.SoundSamples, first_sample = Number, gain = animated_values.AnimatedNumber }
--: SoundMixStep = { discriminator = "mixed", inputs = List(sounds_observer.SoundSamples) }
--: FilterStep = { discriminator = "filtered", samples = sounds_observer.SoundSamples, filter_type = sounds.FilterType, cutoff_hz = Number }
--: ChannelMappingStep = { discriminator = "channels mapped", samples = sounds_observer.SoundSamples, channel_gains = List(List(Number)) }
--: ResamplingStep = { discriminator = "resampled", samples = sounds_observer.SoundSamples, samples_per_second = Number, sample_count = Number, input_start = Number, input_increment = Number }
--: TimeStretchStep = { discriminator = "time-stretched", samples = sounds_observer.SoundSamples, speed = Number, sample_count = Number }
--: MixingStep = OneOf(audio_mixing.ToneStep, audio_mixing.SoundNoiseStep, AmplificationStep, SoundMixStep, FilterStep, ChannelMappingStep, ResamplingStep, TimeStretchStep)
--: StepMixer_find_unsupported_reason = { does = "audio_mixing.StepMixer.find_unsupported_reason", on = audio_mixing.StepMixer, given = MixingStep, answer = Optional(call_observer.ReturnValue(Optional(String))) }
--: StepMixer_mix_step = { does = "audio_mixing.StepMixer.mix_step", on = audio_mixing.StepMixer, given = MixingStep, result = Optional(results.Result(sounds_observer.SoundSamples)) }
--: Call = OneOf(StepMixer_find_unsupported_reason, StepMixer_mix_step, sounds_observer.Call)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ "SoundSamples.interleaved_samples" }, { Boolean })) }
--: Visitor = { StepMixer = Optional(Function({ audio_mixing.StepMixer }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local StepMixer_originals = weak_map() --: is(StepMixer_originals, Map(audio_mixing.StepMixer, audio_mixing.StepMixer))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, "SoundSamples.interleaved_samples")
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
local function kind_sounds_SoundSamples(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.SoundSamples, sounds_observer.SoundSamples))
	return sounds_observer.kinds.SoundSamples(sounds_watcher(watcher))
end
local function kind_sounds_FilterType(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.FilterType, sounds.FilterType))
	return sounds_observer.kinds.FilterType(sounds_watcher(watcher))
end

function kinds.ToneStep(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(audio_mixing.ToneStep, audio_mixing.ToneStep))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ToneStep(value)
	--: is(value, audio_mixing.ToneStep)
	--: returns(String)
	return call_observer.format_record("ToneStep", call_observer.format_field("samples_per_second", call_observer.text_from_number(value.samples_per_second)) .. call_observer.format_field("first_sample", call_observer.text_from_number(value.first_sample)) .. call_observer.format_field("sample_count", call_observer.text_from_number(value.sample_count)) .. call_observer.format_field("frequency_hz", call_observer.text_from_number(value.frequency_hz)))
end

function kinds.SoundNoiseStep(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(audio_mixing.SoundNoiseStep, audio_mixing.SoundNoiseStep))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.SoundNoiseStep(value)
	--: is(value, audio_mixing.SoundNoiseStep)
	--: returns(String)
	return call_observer.format_record("SoundNoiseStep", call_observer.format_field("samples_per_second", call_observer.text_from_number(value.samples_per_second)) .. call_observer.format_field("sample_count", call_observer.text_from_number(value.sample_count)) .. call_observer.format_field("seed", call_observer.text_from_number(value.seed)) .. call_observer.format_field("standard_deviation", call_observer.text_from_number(value.standard_deviation)))
end

function kinds.AmplificationStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(audio_mixing.AmplificationStep, AmplificationStep))
	local function create_observed_value(value)
		--: is(value, audio_mixing.AmplificationStep)
		--: returns(AmplificationStep)
		local own = { discriminator = "amplified", samples = kind_sounds_SoundSamples(watcher).create_observed_value(value.samples), first_sample = value.first_sample, gain = value.gain } --: is(own, AmplificationStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.AmplificationStep(value)
	--: is(value, AmplificationStep)
	--: returns(String)
	return call_observer.format_record("AmplificationStep", call_observer.format_field("samples", sounds_observer.texts.SoundSamples(value.samples)) .. call_observer.format_field("first_sample", call_observer.text_from_number(value.first_sample)) .. call_observer.format_field("gain", animated_values_observer.texts.AnimatedNumber(value.gain)))
end

function kinds.SoundMixStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(audio_mixing.SoundMixStep, SoundMixStep))
	local function create_observed_value(value)
		--: is(value, audio_mixing.SoundMixStep)
		--: returns(SoundMixStep)
		local own = { discriminator = "mixed", inputs = call_observer.create_list_wrapper(kind_sounds_SoundSamples(watcher)).create_observed_value(value.inputs) } --: is(own, SoundMixStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.SoundMixStep(value)
	--: is(value, SoundMixStep)
	--: returns(String)
	return call_observer.format_record("SoundMixStep", call_observer.format_field("inputs", call_observer.create_list_formatter(sounds_observer.texts.SoundSamples)(value.inputs)))
end

function kinds.FilterStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(audio_mixing.FilterStep, FilterStep))
	local function create_observed_value(value)
		--: is(value, audio_mixing.FilterStep)
		--: returns(FilterStep)
		local own = { discriminator = "filtered", samples = kind_sounds_SoundSamples(watcher).create_observed_value(value.samples), filter_type = value.filter_type, cutoff_hz = value.cutoff_hz } --: is(own, FilterStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.FilterStep(value)
	--: is(value, FilterStep)
	--: returns(String)
	return call_observer.format_record("FilterStep", call_observer.format_field("samples", sounds_observer.texts.SoundSamples(value.samples)) .. call_observer.format_field("filter_type", sounds_observer.texts.FilterType(value.filter_type)) .. call_observer.format_field("cutoff_hz", call_observer.text_from_number(value.cutoff_hz)))
end

function kinds.ChannelMappingStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(audio_mixing.ChannelMappingStep, ChannelMappingStep))
	local function create_observed_value(value)
		--: is(value, audio_mixing.ChannelMappingStep)
		--: returns(ChannelMappingStep)
		local own = { discriminator = "channels mapped", samples = kind_sounds_SoundSamples(watcher).create_observed_value(value.samples), channel_gains = value.channel_gains } --: is(own, ChannelMappingStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.ChannelMappingStep(value)
	--: is(value, ChannelMappingStep)
	--: returns(String)
	return call_observer.format_record("ChannelMappingStep", call_observer.format_field("samples", sounds_observer.texts.SoundSamples(value.samples)) .. call_observer.format_field("channel_gains", call_observer.create_list_formatter(call_observer.create_list_formatter(call_observer.text_from_number))(value.channel_gains)))
end

function kinds.ResamplingStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(audio_mixing.ResamplingStep, ResamplingStep))
	local function create_observed_value(value)
		--: is(value, audio_mixing.ResamplingStep)
		--: returns(ResamplingStep)
		local own = { discriminator = "resampled", samples = kind_sounds_SoundSamples(watcher).create_observed_value(value.samples), samples_per_second = value.samples_per_second, sample_count = value.sample_count, input_start = value.input_start, input_increment = value.input_increment } --: is(own, ResamplingStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.ResamplingStep(value)
	--: is(value, ResamplingStep)
	--: returns(String)
	return call_observer.format_record("ResamplingStep", call_observer.format_field("samples", sounds_observer.texts.SoundSamples(value.samples)) .. call_observer.format_field("samples_per_second", call_observer.text_from_number(value.samples_per_second)) .. call_observer.format_field("sample_count", call_observer.text_from_number(value.sample_count)) .. call_observer.format_field("input_start", call_observer.text_from_number(value.input_start)) .. call_observer.format_field("input_increment", call_observer.text_from_number(value.input_increment)))
end

function kinds.TimeStretchStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(audio_mixing.TimeStretchStep, TimeStretchStep))
	local function create_observed_value(value)
		--: is(value, audio_mixing.TimeStretchStep)
		--: returns(TimeStretchStep)
		local own = { discriminator = "time-stretched", samples = kind_sounds_SoundSamples(watcher).create_observed_value(value.samples), speed = value.speed, sample_count = value.sample_count } --: is(own, TimeStretchStep)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TimeStretchStep(value)
	--: is(value, TimeStretchStep)
	--: returns(String)
	return call_observer.format_record("TimeStretchStep", call_observer.format_field("samples", sounds_observer.texts.SoundSamples(value.samples)) .. call_observer.format_field("speed", call_observer.text_from_number(value.speed)) .. call_observer.format_field("sample_count", call_observer.text_from_number(value.sample_count)))
end

function kinds.MixingStep(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(audio_mixing.MixingStep, MixingStep))
	local function create_observed_value(value)
		--: is(value, audio_mixing.MixingStep)
		--: returns(MixingStep)
		if value.discriminator == "tone" then return kinds.ToneStep(watcher).create_observed_value(value)
		elseif value.discriminator == "noise" then return kinds.SoundNoiseStep(watcher).create_observed_value(value)
		elseif value.discriminator == "amplified" then return kinds.AmplificationStep(watcher).create_observed_value(value)
		elseif value.discriminator == "mixed" then return kinds.SoundMixStep(watcher).create_observed_value(value)
		elseif value.discriminator == "filtered" then return kinds.FilterStep(watcher).create_observed_value(value)
		elseif value.discriminator == "channels mapped" then return kinds.ChannelMappingStep(watcher).create_observed_value(value)
		elseif value.discriminator == "resampled" then return kinds.ResamplingStep(watcher).create_observed_value(value)
		else return kinds.TimeStretchStep(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.MixingStep(value)
	--: is(value, MixingStep)
	--: returns(String)
		if value.discriminator == "tone" then return texts.ToneStep(value)
		elseif value.discriminator == "noise" then return texts.SoundNoiseStep(value)
		elseif value.discriminator == "amplified" then return texts.AmplificationStep(value)
		elseif value.discriminator == "mixed" then return texts.SoundMixStep(value)
		elseif value.discriminator == "filtered" then return texts.FilterStep(value)
		elseif value.discriminator == "channels mapped" then return texts.ChannelMappingStep(value)
		elseif value.discriminator == "resampled" then return texts.ResamplingStep(value)
		else return texts.TimeStretchStep(value) end
end

function kinds.StepMixer(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(audio_mixing.StepMixer, audio_mixing.StepMixer))
	local function unwrap(value)
		--: is(value, audio_mixing.StepMixer)
		--: returns(audio_mixing.StepMixer)
		return StepMixer_originals[value] or value
	end
	local function wrap(value)
		--: is(value, audio_mixing.StepMixer)
		--: returns(audio_mixing.StepMixer)
		local own_find_unsupported_reason = value.find_unsupported_reason
		local own_mix_step = value.mix_step
		local kept = {} --: is(kept, List(audio_mixing.StepMixer))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			max_error = value.max_error,
			find_unsupported_reason = function(given)
			local given_noted = kinds.MixingStep(watcher).create_observed_value(given)
			return call_observer.wrap_sync_function(function() return own_find_unsupported_reason(kinds.MixingStep(watcher).unwrap(given)) end, call_observer.create_optional_wrapper(call_observer.text_wrapper), watcher.began, function(answer)
				local call = { does = "audio_mixing.StepMixer.find_unsupported_reason", on = on(), given = given_noted, answer = answer } --: is(call, StepMixer_find_unsupported_reason)
				return call
			end)()
		end,
			mix_step = function(given, told)
			local given_noted = kinds.MixingStep(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_mix_step(kinds.MixingStep(watcher).unwrap(given), own_told) end, kind_sounds_SoundSamples(watcher), watcher.began, function(result)
				local call = { does = "audio_mixing.StepMixer.mix_step", on = on(), given = given_noted, result = result } --: is(call, StepMixer_mix_step)
				return call
			end)(told)
		end,
		} --: is(wrapped, audio_mixing.StepMixer)
		kept[1] = wrapped
		StepMixer_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.StepMixer(value)
	--: is(value, audio_mixing.StepMixer)
	--: returns(String)
	return call_observer.format_record("StepMixer", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("max_error", call_observer.text_from_number(value.max_error)))
end
function walks.StepMixer(value, visitor)
	--: is(value, audio_mixing.StepMixer)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.StepMixer
	if take then take(value) end
end

function M.StepMixer(value, watcher)
	--: is(value, audio_mixing.StepMixer)
	--: is(watcher, Watcher)
	--: returns(audio_mixing.StepMixer)
	return kinds.StepMixer(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "sounds.SoundSource.read_samples" then
		sounds_observer.visit(call, sounds_visitor(visitor))
	elseif call.does == "audio_mixing.StepMixer.find_unsupported_reason" then
		walks.StepMixer(call.on, visitor)
	else
		walks.StepMixer(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "sounds.SoundSource.read_samples" then
		return sounds_observer.to_text(call)
	elseif call.does == "audio_mixing.StepMixer.find_unsupported_reason" then
		return texts.StepMixer(call.on) .. ": find_unsupported_reason" .. "(" .. texts.MixingStep(call.given) .. ")" .. call_observer.create_return_value_formatter(call_observer.create_optional_formatter(call_observer.quote_text))(call.answer)
	else
		return texts.StepMixer(call.on) .. ": mix_step(" .. texts.MixingStep(call.given) .. ")" .. call_observer.create_result_formatter(sounds_observer.texts.SoundSamples)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
