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

--: Samples = { samples_per_second = Number, channels = Number, count = Number, values = call_observer.Content }
--: Call = { does = "sounds.SoundSource.read", on = sounds.SoundSource, given = sounds.Stretch, result = Optional(results.Result(Samples)) }
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ "Samples.values" }, { Boolean })) }
--: Visitor = { SoundSource = Optional(Function({ sounds.SoundSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local SoundSource_originals = weak_map() --: is(SoundSource_originals, Map(sounds.SoundSource, sounds.SoundSource))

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

function kinds.Samples(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.Samples, Samples))
	local function create_observed_value(value)
		--: is(value, sounds.Samples)
		--: returns(Samples)
		local own = { samples_per_second = value.samples_per_second, channels = value.channels, count = value.count, values = call_observer.content_in_memory(keeps(watcher, "Samples.values"), bytes_of_Floats).create_observed_value(value.values) } --: is(own, Samples)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Samples(value)
	--: is(value, Samples)
	--: returns(String)
	return call_observer.fields("Samples", call_observer.field("samples_per_second", call_observer.number_text(value.samples_per_second)) .. call_observer.field("channels", call_observer.number_text(value.channels)) .. call_observer.field("count", call_observer.number_text(value.count)) .. call_observer.field("values", call_observer.content_text(value.values)))
end

function kinds.Stretch(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.Stretch, sounds.Stretch))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Stretch(value)
	--: is(value, sounds.Stretch)
	--: returns(String)
	return call_observer.fields("Stretch", call_observer.field("first", call_observer.number_text(value.first)) .. call_observer.field("count", call_observer.number_text(value.count)))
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
		local own_read = value.read
		local kept = {} --: is(kept, List(sounds.SoundSource))
		local function on() return kept[1] or value end
		local wrapped = {
			channels = value.channels,
			samples_per_second = value.samples_per_second,
			seconds = value.seconds,
			read = function(given, told)
			local given_noted = kinds.Stretch(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_read(kinds.Stretch(watcher).unwrap(given), own_told) end, kinds.Samples(watcher), watcher.began, function(result)
				local call = { does = "sounds.SoundSource.read", on = on(), given = given_noted, result = result } --: is(call, Call)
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
	return call_observer.fields("SoundSource", call_observer.field("channels", call_observer.number_text(value.channels)) .. call_observer.field("samples_per_second", call_observer.number_text(value.samples_per_second)) .. call_observer.field("seconds", call_observer.optional_text(call_observer.number_text)(value.seconds)))
end
function walks.SoundSource(value, visitor)
	--: is(value, sounds.SoundSource)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.SoundSource
	if take then take(value) end
end

function kinds.Given(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.Given, sounds.Given))
	local function unwrap(value)
		--: is(value, sounds.Given)
		--: returns(sounds.Given)
		return { discriminator = "given", source = kinds.SoundSource(watcher).unwrap(value.source) }
	end
	local function wrap(value)
		--: is(value, sounds.Given)
		--: returns(sounds.Given)
		return {
			discriminator = "given",
			source = kinds.SoundSource(watcher).wrap(value.source),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Given(value)
	--: is(value, sounds.Given)
	--: returns(String)
	return call_observer.fields("Given", call_observer.field("source", texts.SoundSource(value.source)))
end
function walks.Given(value, visitor)
	--: is(value, sounds.Given)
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

function kinds.Tone(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.Tone, sounds.Tone))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Tone(value)
	--: is(value, sounds.Tone)
	--: returns(String)
	return call_observer.fields("Tone", call_observer.field("hz", call_observer.number_text(value.hz)))
end

function kinds.Noise(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.Noise, sounds.Noise))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Noise(value)
	--: is(value, sounds.Noise)
	--: returns(String)
	return call_observer.fields("Noise", call_observer.field("seed", call_observer.number_text(value.seed)) .. call_observer.field("standard_deviation", call_observer.number_text(value.standard_deviation)))
end

function kinds.Louder(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.Louder, sounds.Louder))
	local function unwrap(value)
		--: is(value, sounds.Louder)
		--: returns(sounds.Louder)
		return { discriminator = "louder", sound = kinds.Sound(watcher).unwrap(value.sound), times = value.times }
	end
	local function wrap(value)
		--: is(value, sounds.Louder)
		--: returns(sounds.Louder)
		return {
			discriminator = "louder",
			sound = kinds.Sound(watcher).wrap(value.sound),
			times = value.times,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Louder(value)
	--: is(value, sounds.Louder)
	--: returns(String)
	return call_observer.fields("Louder", call_observer.field("sound", texts.Sound(value.sound)) .. call_observer.field("times", animated_values_observer.texts.Value(value.times)))
end
function walks.Louder(value, visitor)
	--: is(value, sounds.Louder)
	--: is(visitor, Visitor)
	--: returns()
	walks.Sound(value.sound, visitor)
end

function kinds.Mixed(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.Mixed, sounds.Mixed))
	local function unwrap(value)
		--: is(value, sounds.Mixed)
		--: returns(sounds.Mixed)
		return { discriminator = "mixed", sounds = call_observer.list(kinds.Sound(watcher)).unwrap(value.sounds) }
	end
	local function wrap(value)
		--: is(value, sounds.Mixed)
		--: returns(sounds.Mixed)
		return {
			discriminator = "mixed",
			sounds = call_observer.list(kinds.Sound(watcher)).wrap(value.sounds),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Mixed(value)
	--: is(value, sounds.Mixed)
	--: returns(String)
	return call_observer.fields("Mixed", call_observer.field("sounds", call_observer.list_text(texts.Sound)(value.sounds)))
end
function walks.Mixed(value, visitor)
	--: is(value, sounds.Mixed)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_list(walks.Sound)(value.sounds, visitor)
end

function kinds.Kept(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.Kept, sounds.Kept))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Kept(value)
	--: is(value, sounds.Kept)
	--: returns(String)
	return call_observer.quoted(value)
end

function kinds.Filtered(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.Filtered, sounds.Filtered))
	local function unwrap(value)
		--: is(value, sounds.Filtered)
		--: returns(sounds.Filtered)
		return { discriminator = "filtered", sound = kinds.Sound(watcher).unwrap(value.sound), kept = value.kept, hz = value.hz }
	end
	local function wrap(value)
		--: is(value, sounds.Filtered)
		--: returns(sounds.Filtered)
		return {
			discriminator = "filtered",
			sound = kinds.Sound(watcher).wrap(value.sound),
			kept = value.kept,
			hz = value.hz,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Filtered(value)
	--: is(value, sounds.Filtered)
	--: returns(String)
	return call_observer.fields("Filtered", call_observer.field("sound", texts.Sound(value.sound)) .. call_observer.field("kept", texts.Kept(value.kept)) .. call_observer.field("hz", call_observer.number_text(value.hz)))
end
function walks.Filtered(value, visitor)
	--: is(value, sounds.Filtered)
	--: is(visitor, Visitor)
	--: returns()
	walks.Sound(value.sound, visitor)
end

function kinds.InTime(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.InTime, sounds.InTime))
	local function unwrap(value)
		--: is(value, sounds.InTime)
		--: returns(sounds.InTime)
		return { discriminator = "in time", sound = kinds.Sound(watcher).unwrap(value.sound), from_seconds = value.from_seconds, speed = value.speed }
	end
	local function wrap(value)
		--: is(value, sounds.InTime)
		--: returns(sounds.InTime)
		return {
			discriminator = "in time",
			sound = kinds.Sound(watcher).wrap(value.sound),
			from_seconds = value.from_seconds,
			speed = value.speed,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.InTime(value)
	--: is(value, sounds.InTime)
	--: returns(String)
	return call_observer.fields("InTime", call_observer.field("sound", texts.Sound(value.sound)) .. call_observer.field("from_seconds", call_observer.number_text(value.from_seconds)) .. call_observer.field("speed", call_observer.optional_text(call_observer.number_text)(value.speed)))
end
function walks.InTime(value, visitor)
	--: is(value, sounds.InTime)
	--: is(visitor, Visitor)
	--: returns()
	walks.Sound(value.sound, visitor)
end

function kinds.Stretched(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.Stretched, sounds.Stretched))
	local function unwrap(value)
		--: is(value, sounds.Stretched)
		--: returns(sounds.Stretched)
		return { discriminator = "stretched", sound = kinds.Sound(watcher).unwrap(value.sound), speed = value.speed }
	end
	local function wrap(value)
		--: is(value, sounds.Stretched)
		--: returns(sounds.Stretched)
		return {
			discriminator = "stretched",
			sound = kinds.Sound(watcher).wrap(value.sound),
			speed = value.speed,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Stretched(value)
	--: is(value, sounds.Stretched)
	--: returns(String)
	return call_observer.fields("Stretched", call_observer.field("sound", texts.Sound(value.sound)) .. call_observer.field("speed", call_observer.number_text(value.speed)))
end
function walks.Stretched(value, visitor)
	--: is(value, sounds.Stretched)
	--: is(visitor, Visitor)
	--: returns()
	walks.Sound(value.sound, visitor)
end

function kinds.Part(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.Part, sounds.Part))
	local function unwrap(value)
		--: is(value, sounds.Part)
		--: returns(sounds.Part)
		return { sound = kinds.Sound(watcher).unwrap(value.sound), seconds = value.seconds }
	end
	local function wrap(value)
		--: is(value, sounds.Part)
		--: returns(sounds.Part)
		return {
			sound = kinds.Sound(watcher).wrap(value.sound),
			seconds = value.seconds,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Part(value)
	--: is(value, sounds.Part)
	--: returns(String)
	return call_observer.fields("Part", call_observer.field("sound", texts.Sound(value.sound)) .. call_observer.field("seconds", call_observer.optional_text(call_observer.number_text)(value.seconds)))
end
function walks.Part(value, visitor)
	--: is(value, sounds.Part)
	--: is(visitor, Visitor)
	--: returns()
	walks.Sound(value.sound, visitor)
end

function kinds.Sequence(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.Sequence, sounds.Sequence))
	local function unwrap(value)
		--: is(value, sounds.Sequence)
		--: returns(sounds.Sequence)
		return { discriminator = "sequence", parts = call_observer.list(kinds.Part(watcher)).unwrap(value.parts) }
	end
	local function wrap(value)
		--: is(value, sounds.Sequence)
		--: returns(sounds.Sequence)
		return {
			discriminator = "sequence",
			parts = call_observer.list(kinds.Part(watcher)).wrap(value.parts),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Sequence(value)
	--: is(value, sounds.Sequence)
	--: returns(String)
	return call_observer.fields("Sequence", call_observer.field("parts", call_observer.list_text(texts.Part)(value.parts)))
end
function walks.Sequence(value, visitor)
	--: is(value, sounds.Sequence)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_list(walks.Part)(value.parts, visitor)
end

function kinds.Rearranged(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.Rearranged, sounds.Rearranged))
	local function unwrap(value)
		--: is(value, sounds.Rearranged)
		--: returns(sounds.Rearranged)
		return { discriminator = "rearranged", sound = kinds.Sound(watcher).unwrap(value.sound), channels = value.channels }
	end
	local function wrap(value)
		--: is(value, sounds.Rearranged)
		--: returns(sounds.Rearranged)
		return {
			discriminator = "rearranged",
			sound = kinds.Sound(watcher).wrap(value.sound),
			channels = value.channels,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Rearranged(value)
	--: is(value, sounds.Rearranged)
	--: returns(String)
	return call_observer.fields("Rearranged", call_observer.field("sound", texts.Sound(value.sound)) .. call_observer.field("channels", call_observer.list_text(call_observer.list_text(call_observer.number_text))(value.channels)))
end
function walks.Rearranged(value, visitor)
	--: is(value, sounds.Rearranged)
	--: is(visitor, Visitor)
	--: returns()
	walks.Sound(value.sound, visitor)
end

function kinds.Sound(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.Sound, sounds.Sound))
	local function unwrap(value)
		--: is(value, sounds.Sound)
		--: returns(sounds.Sound)
		if value.discriminator == "given" then return kinds.Given(watcher).unwrap(value)
		elseif value.discriminator == "silence" then return kinds.Silence(watcher).unwrap(value)
		elseif value.discriminator == "tone" then return kinds.Tone(watcher).unwrap(value)
		elseif value.discriminator == "noise" then return kinds.Noise(watcher).unwrap(value)
		elseif value.discriminator == "louder" then return kinds.Louder(watcher).unwrap(value)
		elseif value.discriminator == "mixed" then return kinds.Mixed(watcher).unwrap(value)
		elseif value.discriminator == "filtered" then return kinds.Filtered(watcher).unwrap(value)
		elseif value.discriminator == "in time" then return kinds.InTime(watcher).unwrap(value)
		elseif value.discriminator == "stretched" then return kinds.Stretched(watcher).unwrap(value)
		elseif value.discriminator == "sequence" then return kinds.Sequence(watcher).unwrap(value)
		else return kinds.Rearranged(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, sounds.Sound)
		--: returns(sounds.Sound)
		if value.discriminator == "given" then return kinds.Given(watcher).wrap(value)
		elseif value.discriminator == "silence" then return kinds.Silence(watcher).wrap(value)
		elseif value.discriminator == "tone" then return kinds.Tone(watcher).wrap(value)
		elseif value.discriminator == "noise" then return kinds.Noise(watcher).wrap(value)
		elseif value.discriminator == "louder" then return kinds.Louder(watcher).wrap(value)
		elseif value.discriminator == "mixed" then return kinds.Mixed(watcher).wrap(value)
		elseif value.discriminator == "filtered" then return kinds.Filtered(watcher).wrap(value)
		elseif value.discriminator == "in time" then return kinds.InTime(watcher).wrap(value)
		elseif value.discriminator == "stretched" then return kinds.Stretched(watcher).wrap(value)
		elseif value.discriminator == "sequence" then return kinds.Sequence(watcher).wrap(value)
		else return kinds.Rearranged(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Sound(value)
	--: is(value, sounds.Sound)
	--: returns(String)
		if value.discriminator == "given" then return texts.Given(value)
		elseif value.discriminator == "silence" then return texts.Silence(value)
		elseif value.discriminator == "tone" then return texts.Tone(value)
		elseif value.discriminator == "noise" then return texts.Noise(value)
		elseif value.discriminator == "louder" then return texts.Louder(value)
		elseif value.discriminator == "mixed" then return texts.Mixed(value)
		elseif value.discriminator == "filtered" then return texts.Filtered(value)
		elseif value.discriminator == "in time" then return texts.InTime(value)
		elseif value.discriminator == "stretched" then return texts.Stretched(value)
		elseif value.discriminator == "sequence" then return texts.Sequence(value)
		else return texts.Rearranged(value) end
end
function walks.Sound(value, visitor)
	--: is(value, sounds.Sound)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "given" then walks.Given(value, visitor)
		elseif value.discriminator == "silence" then return
		elseif value.discriminator == "tone" then return
		elseif value.discriminator == "noise" then return
		elseif value.discriminator == "louder" then walks.Louder(value, visitor)
		elseif value.discriminator == "mixed" then walks.Mixed(value, visitor)
		elseif value.discriminator == "filtered" then walks.Filtered(value, visitor)
		elseif value.discriminator == "in time" then walks.InTime(value, visitor)
		elseif value.discriminator == "stretched" then walks.Stretched(value, visitor)
		elseif value.discriminator == "sequence" then walks.Sequence(value, visitor)
		else walks.Rearranged(value, visitor) end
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
	return texts.SoundSource(call.on) .. ": read(" .. texts.Stretch(call.given) .. ")" .. call_observer.result_text(texts.Samples)(call.result)
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
