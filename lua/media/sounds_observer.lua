-- From lua/media/sounds.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local sounds = require("media.sounds")
local results = require("results")
local call_observer = require("call_observer")
local animated_values = require("media.animated_values")
local animated_values_observer = require("media.animated_values_observer")
local memories = require("bind.memory")
local function bytes_of_Floats(values)
	--: is(values, memories.Floats)
	--: returns(memories.Bytes)
	return values:bytes()
end

--: SoundSamples = { samples_per_second = Number, channels = Number, sample_count = Number, interleaved_samples = call_observer.ObservedContent }
--: Call = { does = "sounds.SoundSource.read_samples", on = sounds.SoundSource, given = sounds.SampleRange, result = Optional(results.Result(SoundSamples)) }
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ "SoundSamples.interleaved_samples" }, { Boolean })) }
--: Visitor = { SoundSource = Optional(Function({ sounds.SoundSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local SoundSource_originals = weak_map() --: is(SoundSource_originals, Map(sounds.SoundSource, sounds.SoundSource))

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

function kinds.SoundSamples(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.SoundSamples, SoundSamples))
	local function create_observed_value(value)
		--: is(value, sounds.SoundSamples)
		--: returns(SoundSamples)
		local own = { samples_per_second = value.samples_per_second, channels = value.channels, sample_count = value.sample_count, interleaved_samples = call_observer.create_binary_content_wrapper(keeps(watcher, "SoundSamples.interleaved_samples"), bytes_of_Floats).create_observed_value(value.interleaved_samples) } --: is(own, SoundSamples)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.SoundSamples(value)
	--: is(value, SoundSamples)
	--: returns(String)
	return call_observer.format_record("SoundSamples", call_observer.format_field("samples_per_second", call_observer.text_from_number(value.samples_per_second)) .. call_observer.format_field("channels", call_observer.text_from_number(value.channels)) .. call_observer.format_field("sample_count", call_observer.text_from_number(value.sample_count)) .. call_observer.format_field("interleaved_samples", call_observer.text_from_content(value.interleaved_samples)))
end

function kinds.SampleRange(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.SampleRange, sounds.SampleRange))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.SampleRange(value)
	--: is(value, sounds.SampleRange)
	--: returns(String)
	return call_observer.format_record("SampleRange", call_observer.format_field("first_sample", call_observer.text_from_number(value.first_sample)) .. call_observer.format_field("sample_count", call_observer.text_from_number(value.sample_count)))
end

function kinds.SoundSource(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.SoundSource, sounds.SoundSource))
	local function unwrap(value)
		--: is(value, sounds.SoundSource)
		--: returns(sounds.SoundSource)
		return SoundSource_originals[value] or value
	end
	local function wrap(value)
		--: is(value, sounds.SoundSource)
		--: returns(sounds.SoundSource)
		local own_read_samples = value.read_samples
		local kept = {} --: is(kept, List(sounds.SoundSource))
		local function on() return kept[1] or value end
		local wrapped = {
			channels = value.channels,
			samples_per_second = value.samples_per_second,
			duration_seconds = value.duration_seconds,
			read_samples = function(given, told)
			local given_noted = kinds.SampleRange(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_read_samples(kinds.SampleRange(watcher).unwrap(given), own_told) end, kinds.SoundSamples(watcher), watcher.began, function(result)
				local call = { does = "sounds.SoundSource.read_samples", on = on(), given = given_noted, result = result } --: is(call, Call)
				return call
			end)(told)
		end,
		} --: is(wrapped, sounds.SoundSource)
		kept[1] = wrapped
		SoundSource_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SoundSource(value)
	--: is(value, sounds.SoundSource)
	--: returns(String)
	return call_observer.format_record("SoundSource", call_observer.format_field("channels", call_observer.text_from_number(value.channels)) .. call_observer.format_field("samples_per_second", call_observer.text_from_number(value.samples_per_second)) .. call_observer.format_field("duration_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.duration_seconds)))
end
function walks.SoundSource(value, visitor)
	--: is(value, sounds.SoundSource)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.SoundSource
	if take then take(value) end
end

function kinds.SourcedSound(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.SourcedSound, sounds.SourcedSound))
	local function unwrap(value)
		--: is(value, sounds.SourcedSound)
		--: returns(sounds.SourcedSound)
		return { discriminator = "source", source = kinds.SoundSource(watcher).unwrap(value.source) }
	end
	local function wrap(value)
		--: is(value, sounds.SourcedSound)
		--: returns(sounds.SourcedSound)
		return {
			discriminator = "source",
			source = kinds.SoundSource(watcher).wrap(value.source),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SourcedSound(value)
	--: is(value, sounds.SourcedSound)
	--: returns(String)
	return call_observer.format_record("SourcedSound", call_observer.format_field("source", texts.SoundSource(value.source)))
end
function walks.SourcedSound(value, visitor)
	--: is(value, sounds.SourcedSound)
	--: is(visitor, Visitor)
	--: returns()
	walks.SoundSource(value.source, visitor)
end

function kinds.Silence(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.Silence, sounds.Silence))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Silence(_)
	--: is(_, sounds.Silence)
	--: returns(String)
	return "Silence"
end

function kinds.ToneSound(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.ToneSound, sounds.ToneSound))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ToneSound(value)
	--: is(value, sounds.ToneSound)
	--: returns(String)
	return call_observer.format_record("ToneSound", call_observer.format_field("frequency_hz", call_observer.text_from_number(value.frequency_hz)))
end

function kinds.NoiseSound(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.NoiseSound, sounds.NoiseSound))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.NoiseSound(value)
	--: is(value, sounds.NoiseSound)
	--: returns(String)
	return call_observer.format_record("NoiseSound", call_observer.format_field("seed", call_observer.text_from_number(value.seed)) .. call_observer.format_field("standard_deviation", call_observer.text_from_number(value.standard_deviation)))
end

function kinds.AmplifiedSound(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.AmplifiedSound, sounds.AmplifiedSound))
	local function unwrap(value)
		--: is(value, sounds.AmplifiedSound)
		--: returns(sounds.AmplifiedSound)
		return { discriminator = "amplified", input = kinds.SoundComposition(watcher).unwrap(value.input), gain = value.gain }
	end
	local function wrap(value)
		--: is(value, sounds.AmplifiedSound)
		--: returns(sounds.AmplifiedSound)
		return {
			discriminator = "amplified",
			input = kinds.SoundComposition(watcher).wrap(value.input),
			gain = value.gain,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.AmplifiedSound(value)
	--: is(value, sounds.AmplifiedSound)
	--: returns(String)
	return call_observer.format_record("AmplifiedSound", call_observer.format_field("input", texts.SoundComposition(value.input)) .. call_observer.format_field("gain", animated_values_observer.texts.AnimatedNumber(value.gain)))
end
function walks.AmplifiedSound(value, visitor)
	--: is(value, sounds.AmplifiedSound)
	--: is(visitor, Visitor)
	--: returns()
	walks.SoundComposition(value.input, visitor)
end

function kinds.MixedSound(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.MixedSound, sounds.MixedSound))
	local function unwrap(value)
		--: is(value, sounds.MixedSound)
		--: returns(sounds.MixedSound)
		return { discriminator = "mixed", inputs = call_observer.create_list_wrapper(kinds.SoundComposition(watcher)).unwrap(value.inputs) }
	end
	local function wrap(value)
		--: is(value, sounds.MixedSound)
		--: returns(sounds.MixedSound)
		return {
			discriminator = "mixed",
			inputs = call_observer.create_list_wrapper(kinds.SoundComposition(watcher)).wrap(value.inputs),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.MixedSound(value)
	--: is(value, sounds.MixedSound)
	--: returns(String)
	return call_observer.format_record("MixedSound", call_observer.format_field("inputs", call_observer.create_list_formatter(texts.SoundComposition)(value.inputs)))
end
function walks.MixedSound(value, visitor)
	--: is(value, sounds.MixedSound)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_list(walks.SoundComposition)(value.inputs, visitor)
end

function kinds.FilterType(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.FilterType, sounds.FilterType))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.FilterType(value)
	--: is(value, sounds.FilterType)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.FilteredSound(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.FilteredSound, sounds.FilteredSound))
	local function unwrap(value)
		--: is(value, sounds.FilteredSound)
		--: returns(sounds.FilteredSound)
		return { discriminator = "filtered", input = kinds.SoundComposition(watcher).unwrap(value.input), filter_type = value.filter_type, cutoff_hz = value.cutoff_hz }
	end
	local function wrap(value)
		--: is(value, sounds.FilteredSound)
		--: returns(sounds.FilteredSound)
		return {
			discriminator = "filtered",
			input = kinds.SoundComposition(watcher).wrap(value.input),
			filter_type = value.filter_type,
			cutoff_hz = value.cutoff_hz,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.FilteredSound(value)
	--: is(value, sounds.FilteredSound)
	--: returns(String)
	return call_observer.format_record("FilteredSound", call_observer.format_field("input", texts.SoundComposition(value.input)) .. call_observer.format_field("filter_type", texts.FilterType(value.filter_type)) .. call_observer.format_field("cutoff_hz", call_observer.text_from_number(value.cutoff_hz)))
end
function walks.FilteredSound(value, visitor)
	--: is(value, sounds.FilteredSound)
	--: is(visitor, Visitor)
	--: returns()
	walks.SoundComposition(value.input, visitor)
end

function kinds.RetimedSound(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.RetimedSound, sounds.RetimedSound))
	local function unwrap(value)
		--: is(value, sounds.RetimedSound)
		--: returns(sounds.RetimedSound)
		return { discriminator = "retimed", input = kinds.SoundComposition(watcher).unwrap(value.input), start_seconds = value.start_seconds, speed = value.speed }
	end
	local function wrap(value)
		--: is(value, sounds.RetimedSound)
		--: returns(sounds.RetimedSound)
		return {
			discriminator = "retimed",
			input = kinds.SoundComposition(watcher).wrap(value.input),
			start_seconds = value.start_seconds,
			speed = value.speed,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.RetimedSound(value)
	--: is(value, sounds.RetimedSound)
	--: returns(String)
	return call_observer.format_record("RetimedSound", call_observer.format_field("input", texts.SoundComposition(value.input)) .. call_observer.format_field("start_seconds", call_observer.text_from_number(value.start_seconds)) .. call_observer.format_field("speed", call_observer.text_from_number(value.speed)))
end
function walks.RetimedSound(value, visitor)
	--: is(value, sounds.RetimedSound)
	--: is(visitor, Visitor)
	--: returns()
	walks.SoundComposition(value.input, visitor)
end

function kinds.TimeStretchedSound(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.TimeStretchedSound, sounds.TimeStretchedSound))
	local function unwrap(value)
		--: is(value, sounds.TimeStretchedSound)
		--: returns(sounds.TimeStretchedSound)
		return { discriminator = "time-stretched", input = kinds.SoundComposition(watcher).unwrap(value.input), speed = value.speed }
	end
	local function wrap(value)
		--: is(value, sounds.TimeStretchedSound)
		--: returns(sounds.TimeStretchedSound)
		return {
			discriminator = "time-stretched",
			input = kinds.SoundComposition(watcher).wrap(value.input),
			speed = value.speed,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.TimeStretchedSound(value)
	--: is(value, sounds.TimeStretchedSound)
	--: returns(String)
	return call_observer.format_record("TimeStretchedSound", call_observer.format_field("input", texts.SoundComposition(value.input)) .. call_observer.format_field("speed", call_observer.text_from_number(value.speed)))
end
function walks.TimeStretchedSound(value, visitor)
	--: is(value, sounds.TimeStretchedSound)
	--: is(visitor, Visitor)
	--: returns()
	walks.SoundComposition(value.input, visitor)
end

function kinds.SoundSequencePart(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.SoundSequencePart, sounds.SoundSequencePart))
	local function unwrap(value)
		--: is(value, sounds.SoundSequencePart)
		--: returns(sounds.SoundSequencePart)
		return { input = kinds.SoundComposition(watcher).unwrap(value.input), duration_seconds = value.duration_seconds }
	end
	local function wrap(value)
		--: is(value, sounds.SoundSequencePart)
		--: returns(sounds.SoundSequencePart)
		return {
			input = kinds.SoundComposition(watcher).wrap(value.input),
			duration_seconds = value.duration_seconds,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SoundSequencePart(value)
	--: is(value, sounds.SoundSequencePart)
	--: returns(String)
	return call_observer.format_record("SoundSequencePart", call_observer.format_field("input", texts.SoundComposition(value.input)) .. call_observer.format_field("duration_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.duration_seconds)))
end
function walks.SoundSequencePart(value, visitor)
	--: is(value, sounds.SoundSequencePart)
	--: is(visitor, Visitor)
	--: returns()
	walks.SoundComposition(value.input, visitor)
end

function kinds.SoundSequence(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.SoundSequence, sounds.SoundSequence))
	local function unwrap(value)
		--: is(value, sounds.SoundSequence)
		--: returns(sounds.SoundSequence)
		return { discriminator = "sequence", parts = call_observer.create_list_wrapper(kinds.SoundSequencePart(watcher)).unwrap(value.parts) }
	end
	local function wrap(value)
		--: is(value, sounds.SoundSequence)
		--: returns(sounds.SoundSequence)
		return {
			discriminator = "sequence",
			parts = call_observer.create_list_wrapper(kinds.SoundSequencePart(watcher)).wrap(value.parts),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SoundSequence(value)
	--: is(value, sounds.SoundSequence)
	--: returns(String)
	return call_observer.format_record("SoundSequence", call_observer.format_field("parts", call_observer.create_list_formatter(texts.SoundSequencePart)(value.parts)))
end
function walks.SoundSequence(value, visitor)
	--: is(value, sounds.SoundSequence)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_list(walks.SoundSequencePart)(value.parts, visitor)
end

function kinds.ChannelMappedSound(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.ChannelMappedSound, sounds.ChannelMappedSound))
	local function unwrap(value)
		--: is(value, sounds.ChannelMappedSound)
		--: returns(sounds.ChannelMappedSound)
		return { discriminator = "channels mapped", input = kinds.SoundComposition(watcher).unwrap(value.input), channel_gains = value.channel_gains }
	end
	local function wrap(value)
		--: is(value, sounds.ChannelMappedSound)
		--: returns(sounds.ChannelMappedSound)
		return {
			discriminator = "channels mapped",
			input = kinds.SoundComposition(watcher).wrap(value.input),
			channel_gains = value.channel_gains,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.ChannelMappedSound(value)
	--: is(value, sounds.ChannelMappedSound)
	--: returns(String)
	return call_observer.format_record("ChannelMappedSound", call_observer.format_field("input", texts.SoundComposition(value.input)) .. call_observer.format_field("channel_gains", call_observer.create_list_formatter(call_observer.create_list_formatter(call_observer.text_from_number))(value.channel_gains)))
end
function walks.ChannelMappedSound(value, visitor)
	--: is(value, sounds.ChannelMappedSound)
	--: is(visitor, Visitor)
	--: returns()
	walks.SoundComposition(value.input, visitor)
end

function kinds.SoundComposition(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.SoundComposition, sounds.SoundComposition))
	local function unwrap(value)
		--: is(value, sounds.SoundComposition)
		--: returns(sounds.SoundComposition)
		if value.discriminator == "source" then return kinds.SourcedSound(watcher).unwrap(value)
		elseif value.discriminator == "silence" then return kinds.Silence(watcher).unwrap(value)
		elseif value.discriminator == "tone" then return kinds.ToneSound(watcher).unwrap(value)
		elseif value.discriminator == "noise" then return kinds.NoiseSound(watcher).unwrap(value)
		elseif value.discriminator == "amplified" then return kinds.AmplifiedSound(watcher).unwrap(value)
		elseif value.discriminator == "mixed" then return kinds.MixedSound(watcher).unwrap(value)
		elseif value.discriminator == "filtered" then return kinds.FilteredSound(watcher).unwrap(value)
		elseif value.discriminator == "retimed" then return kinds.RetimedSound(watcher).unwrap(value)
		elseif value.discriminator == "time-stretched" then return kinds.TimeStretchedSound(watcher).unwrap(value)
		elseif value.discriminator == "sequence" then return kinds.SoundSequence(watcher).unwrap(value)
		else return kinds.ChannelMappedSound(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, sounds.SoundComposition)
		--: returns(sounds.SoundComposition)
		if value.discriminator == "source" then return kinds.SourcedSound(watcher).wrap(value)
		elseif value.discriminator == "silence" then return kinds.Silence(watcher).wrap(value)
		elseif value.discriminator == "tone" then return kinds.ToneSound(watcher).wrap(value)
		elseif value.discriminator == "noise" then return kinds.NoiseSound(watcher).wrap(value)
		elseif value.discriminator == "amplified" then return kinds.AmplifiedSound(watcher).wrap(value)
		elseif value.discriminator == "mixed" then return kinds.MixedSound(watcher).wrap(value)
		elseif value.discriminator == "filtered" then return kinds.FilteredSound(watcher).wrap(value)
		elseif value.discriminator == "retimed" then return kinds.RetimedSound(watcher).wrap(value)
		elseif value.discriminator == "time-stretched" then return kinds.TimeStretchedSound(watcher).wrap(value)
		elseif value.discriminator == "sequence" then return kinds.SoundSequence(watcher).wrap(value)
		else return kinds.ChannelMappedSound(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SoundComposition(value)
	--: is(value, sounds.SoundComposition)
	--: returns(String)
		if value.discriminator == "source" then return texts.SourcedSound(value)
		elseif value.discriminator == "silence" then return texts.Silence(value)
		elseif value.discriminator == "tone" then return texts.ToneSound(value)
		elseif value.discriminator == "noise" then return texts.NoiseSound(value)
		elseif value.discriminator == "amplified" then return texts.AmplifiedSound(value)
		elseif value.discriminator == "mixed" then return texts.MixedSound(value)
		elseif value.discriminator == "filtered" then return texts.FilteredSound(value)
		elseif value.discriminator == "retimed" then return texts.RetimedSound(value)
		elseif value.discriminator == "time-stretched" then return texts.TimeStretchedSound(value)
		elseif value.discriminator == "sequence" then return texts.SoundSequence(value)
		else return texts.ChannelMappedSound(value) end
end
function walks.SoundComposition(value, visitor)
	--: is(value, sounds.SoundComposition)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "source" then walks.SourcedSound(value, visitor)
		elseif value.discriminator == "silence" then return
		elseif value.discriminator == "tone" then return
		elseif value.discriminator == "noise" then return
		elseif value.discriminator == "amplified" then walks.AmplifiedSound(value, visitor)
		elseif value.discriminator == "mixed" then walks.MixedSound(value, visitor)
		elseif value.discriminator == "filtered" then walks.FilteredSound(value, visitor)
		elseif value.discriminator == "retimed" then walks.RetimedSound(value, visitor)
		elseif value.discriminator == "time-stretched" then walks.TimeStretchedSound(value, visitor)
		elseif value.discriminator == "sequence" then walks.SoundSequence(value, visitor)
		else walks.ChannelMappedSound(value, visitor) end
end

function M.SoundSource(value, watcher)
	--: is(value, sounds.SoundSource)
	--: is(watcher, Watcher)
	--: returns(sounds.SoundSource)
	return kinds.SoundSource(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	walks.SoundSource(call.on, visitor)
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	return texts.SoundSource(call.on) .. ": read_samples(" .. texts.SampleRange(call.given) .. ")" .. call_observer.create_result_formatter(texts.SoundSamples)(call.result)
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
