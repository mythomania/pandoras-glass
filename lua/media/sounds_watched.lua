-- From lua/media/sounds.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local sounds = require("media.sounds")
local results = require("results")
local watching = require("watching")
local values = require("media.values")
local values_watched = require("media.values_watched")
local memories = require("bind.memory")
local function bytes_of_Floats(values)
	--: is(values, memories.Floats)
	return values:bytes()
end

--: Samples = { samples_per_second = Number, channels = Number, count = Number, values = watching.Content }
--: Call = { does = "sounds.SoundSource.read", on = sounds.SoundSource, given = sounds.Stretch, result = Optional(results.Result(Samples)) }
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ "Samples.values" }, { Boolean })) }
--: Visitor = { SoundSource = Optional(Function({ sounds.SoundSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local SoundSource_originals = weak_map() --: is(SoundSource_originals, Map(sounds.SoundSource, sounds.SoundSource))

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

function kinds.Samples(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, sounds.Samples)
		local own = { samples_per_second = value.samples_per_second, channels = value.channels, count = value.count, values = watching.content_in_memory(keeps(watcher, "Samples.values"), bytes_of_Floats).note(value.values) } --: is(own, Samples)
		return own
	end
	--: is_function(note, { sounds.Samples }, { Samples })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Samples, { Watcher }, { watching.Kind(sounds.Samples, Samples) })
function texts.Samples(value)
	--: is(value, Samples)
	return watching.fields("Samples", watching.field("samples_per_second", watching.number_text(value.samples_per_second)) .. watching.field("channels", watching.number_text(value.channels)) .. watching.field("count", watching.number_text(value.count)) .. watching.field("values", watching.content_text(value.values)))
end

function kinds.Stretch(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Stretch, { Watcher }, { watching.Kind(sounds.Stretch, sounds.Stretch) })
function texts.Stretch(value)
	--: is(value, sounds.Stretch)
	return watching.fields("Stretch", watching.field("first", watching.number_text(value.first)) .. watching.field("count", watching.number_text(value.count)))
end

function kinds.SoundSource(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, sounds.SoundSource)
		return SoundSource_originals[value] or value
	end
	--: is_function(unwrap, { sounds.SoundSource }, { sounds.SoundSource })
	local function wrap(value)
		--: is(value, sounds.SoundSource)
		local own_read = value.read
		local kept = {} --: is(kept, List(sounds.SoundSource))
		local function on() return kept[1] or value end
		local wrapped = {
			channels = value.channels,
			samples_per_second = value.samples_per_second,
			seconds = value.seconds,
			read = function(given, told)
			local given_noted = kinds.Stretch(watcher).note(given)
			return watching.called(function(own_told) return own_read(kinds.Stretch(watcher).unwrap(given), own_told) end, kinds.Samples(watcher), watcher.began, function(result)
				local call = { does = "sounds.SoundSource.read", on = on(), given = given_noted, result = result } --: is(call, Call)
				return call
			end)(told)
		end,
		} --: is(wrapped, sounds.SoundSource)
		kept[1] = wrapped
		SoundSource_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { sounds.SoundSource }, { sounds.SoundSource })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.SoundSource, { Watcher }, { watching.Kind(sounds.SoundSource, sounds.SoundSource) })
function texts.SoundSource(value)
	--: is(value, sounds.SoundSource)
	return watching.fields("SoundSource", watching.field("channels", watching.number_text(value.channels)) .. watching.field("samples_per_second", watching.number_text(value.samples_per_second)) .. watching.field("seconds", watching.optional_text(watching.number_text)(value.seconds)))
end
function walks.SoundSource(value, visitor)
	--: is(value, sounds.SoundSource)
	--: is(visitor, Visitor)
	local take = visitor.SoundSource
	if take then take(value) end
end

function kinds.Given(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, sounds.Given)
		return { is = "given", source = kinds.SoundSource(watcher).unwrap(value.source) }
	end
	--: is_function(unwrap, { sounds.Given }, { sounds.Given })
	local function wrap(value)
		--: is(value, sounds.Given)
		return {
			is = "given",
			source = kinds.SoundSource(watcher).wrap(value.source),
		}
	end
	--: is_function(wrap, { sounds.Given }, { sounds.Given })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Given, { Watcher }, { watching.Kind(sounds.Given, sounds.Given) })
function texts.Given(value)
	--: is(value, sounds.Given)
	return watching.fields("Given", watching.field("source", texts.SoundSource(value.source)))
end
function walks.Given(value, visitor)
	--: is(value, sounds.Given)
	--: is(visitor, Visitor)
	walks.SoundSource(value.source, visitor)
end

function kinds.Silence(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Silence, { Watcher }, { watching.Kind(sounds.Silence, sounds.Silence) })
function texts.Silence(_)
	--: is(_, sounds.Silence)
	return "Silence"
end

function kinds.Tone(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Tone, { Watcher }, { watching.Kind(sounds.Tone, sounds.Tone) })
function texts.Tone(value)
	--: is(value, sounds.Tone)
	return watching.fields("Tone", watching.field("hz", watching.number_text(value.hz)))
end

function kinds.Noise(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Noise, { Watcher }, { watching.Kind(sounds.Noise, sounds.Noise) })
function texts.Noise(value)
	--: is(value, sounds.Noise)
	return watching.fields("Noise", watching.field("seed", watching.number_text(value.seed)) .. watching.field("standard_deviation", watching.number_text(value.standard_deviation)))
end

function kinds.Louder(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, sounds.Louder)
		return { is = "louder", sound = kinds.Sound(watcher).unwrap(value.sound), times = value.times }
	end
	--: is_function(unwrap, { sounds.Louder }, { sounds.Louder })
	local function wrap(value)
		--: is(value, sounds.Louder)
		return {
			is = "louder",
			sound = kinds.Sound(watcher).wrap(value.sound),
			times = value.times,
		}
	end
	--: is_function(wrap, { sounds.Louder }, { sounds.Louder })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Louder, { Watcher }, { watching.Kind(sounds.Louder, sounds.Louder) })
function texts.Louder(value)
	--: is(value, sounds.Louder)
	return watching.fields("Louder", watching.field("sound", texts.Sound(value.sound)) .. watching.field("times", values_watched.texts.Value(value.times)))
end
function walks.Louder(value, visitor)
	--: is(value, sounds.Louder)
	--: is(visitor, Visitor)
	walks.Sound(value.sound, visitor)
end

function kinds.Mixed(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, sounds.Mixed)
		return { is = "mixed", sounds = watching.list(kinds.Sound(watcher)).unwrap(value.sounds) }
	end
	--: is_function(unwrap, { sounds.Mixed }, { sounds.Mixed })
	local function wrap(value)
		--: is(value, sounds.Mixed)
		return {
			is = "mixed",
			sounds = watching.list(kinds.Sound(watcher)).wrap(value.sounds),
		}
	end
	--: is_function(wrap, { sounds.Mixed }, { sounds.Mixed })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Mixed, { Watcher }, { watching.Kind(sounds.Mixed, sounds.Mixed) })
function texts.Mixed(value)
	--: is(value, sounds.Mixed)
	return watching.fields("Mixed", watching.field("sounds", watching.list_text(texts.Sound)(value.sounds)))
end
function walks.Mixed(value, visitor)
	--: is(value, sounds.Mixed)
	--: is(visitor, Visitor)
	watching.walk_list(walks.Sound)(value.sounds, visitor)
end

function kinds.Kept(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Kept, { Watcher }, { watching.Kind(sounds.Kept, sounds.Kept) })
function texts.Kept(value)
	--: is(value, sounds.Kept)
	return watching.quoted(value)
end

function kinds.Filtered(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, sounds.Filtered)
		return { is = "filtered", sound = kinds.Sound(watcher).unwrap(value.sound), kept = value.kept, hz = value.hz }
	end
	--: is_function(unwrap, { sounds.Filtered }, { sounds.Filtered })
	local function wrap(value)
		--: is(value, sounds.Filtered)
		return {
			is = "filtered",
			sound = kinds.Sound(watcher).wrap(value.sound),
			kept = value.kept,
			hz = value.hz,
		}
	end
	--: is_function(wrap, { sounds.Filtered }, { sounds.Filtered })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Filtered, { Watcher }, { watching.Kind(sounds.Filtered, sounds.Filtered) })
function texts.Filtered(value)
	--: is(value, sounds.Filtered)
	return watching.fields("Filtered", watching.field("sound", texts.Sound(value.sound)) .. watching.field("kept", texts.Kept(value.kept)) .. watching.field("hz", watching.number_text(value.hz)))
end
function walks.Filtered(value, visitor)
	--: is(value, sounds.Filtered)
	--: is(visitor, Visitor)
	walks.Sound(value.sound, visitor)
end

function kinds.InTime(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, sounds.InTime)
		return { is = "in time", sound = kinds.Sound(watcher).unwrap(value.sound), from_seconds = value.from_seconds, speed = value.speed }
	end
	--: is_function(unwrap, { sounds.InTime }, { sounds.InTime })
	local function wrap(value)
		--: is(value, sounds.InTime)
		return {
			is = "in time",
			sound = kinds.Sound(watcher).wrap(value.sound),
			from_seconds = value.from_seconds,
			speed = value.speed,
		}
	end
	--: is_function(wrap, { sounds.InTime }, { sounds.InTime })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.InTime, { Watcher }, { watching.Kind(sounds.InTime, sounds.InTime) })
function texts.InTime(value)
	--: is(value, sounds.InTime)
	return watching.fields("InTime", watching.field("sound", texts.Sound(value.sound)) .. watching.field("from_seconds", watching.number_text(value.from_seconds)) .. watching.field("speed", watching.optional_text(watching.number_text)(value.speed)))
end
function walks.InTime(value, visitor)
	--: is(value, sounds.InTime)
	--: is(visitor, Visitor)
	walks.Sound(value.sound, visitor)
end

function kinds.Stretched(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, sounds.Stretched)
		return { is = "stretched", sound = kinds.Sound(watcher).unwrap(value.sound), speed = value.speed }
	end
	--: is_function(unwrap, { sounds.Stretched }, { sounds.Stretched })
	local function wrap(value)
		--: is(value, sounds.Stretched)
		return {
			is = "stretched",
			sound = kinds.Sound(watcher).wrap(value.sound),
			speed = value.speed,
		}
	end
	--: is_function(wrap, { sounds.Stretched }, { sounds.Stretched })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Stretched, { Watcher }, { watching.Kind(sounds.Stretched, sounds.Stretched) })
function texts.Stretched(value)
	--: is(value, sounds.Stretched)
	return watching.fields("Stretched", watching.field("sound", texts.Sound(value.sound)) .. watching.field("speed", watching.number_text(value.speed)))
end
function walks.Stretched(value, visitor)
	--: is(value, sounds.Stretched)
	--: is(visitor, Visitor)
	walks.Sound(value.sound, visitor)
end

function kinds.Part(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, sounds.Part)
		return { sound = kinds.Sound(watcher).unwrap(value.sound), seconds = value.seconds }
	end
	--: is_function(unwrap, { sounds.Part }, { sounds.Part })
	local function wrap(value)
		--: is(value, sounds.Part)
		return {
			sound = kinds.Sound(watcher).wrap(value.sound),
			seconds = value.seconds,
		}
	end
	--: is_function(wrap, { sounds.Part }, { sounds.Part })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Part, { Watcher }, { watching.Kind(sounds.Part, sounds.Part) })
function texts.Part(value)
	--: is(value, sounds.Part)
	return watching.fields("Part", watching.field("sound", texts.Sound(value.sound)) .. watching.field("seconds", watching.optional_text(watching.number_text)(value.seconds)))
end
function walks.Part(value, visitor)
	--: is(value, sounds.Part)
	--: is(visitor, Visitor)
	walks.Sound(value.sound, visitor)
end

function kinds.Sequence(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, sounds.Sequence)
		return { is = "sequence", parts = watching.list(kinds.Part(watcher)).unwrap(value.parts) }
	end
	--: is_function(unwrap, { sounds.Sequence }, { sounds.Sequence })
	local function wrap(value)
		--: is(value, sounds.Sequence)
		return {
			is = "sequence",
			parts = watching.list(kinds.Part(watcher)).wrap(value.parts),
		}
	end
	--: is_function(wrap, { sounds.Sequence }, { sounds.Sequence })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Sequence, { Watcher }, { watching.Kind(sounds.Sequence, sounds.Sequence) })
function texts.Sequence(value)
	--: is(value, sounds.Sequence)
	return watching.fields("Sequence", watching.field("parts", watching.list_text(texts.Part)(value.parts)))
end
function walks.Sequence(value, visitor)
	--: is(value, sounds.Sequence)
	--: is(visitor, Visitor)
	watching.walk_list(walks.Part)(value.parts, visitor)
end

function kinds.Rearranged(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, sounds.Rearranged)
		return { is = "rearranged", sound = kinds.Sound(watcher).unwrap(value.sound), channels = value.channels }
	end
	--: is_function(unwrap, { sounds.Rearranged }, { sounds.Rearranged })
	local function wrap(value)
		--: is(value, sounds.Rearranged)
		return {
			is = "rearranged",
			sound = kinds.Sound(watcher).wrap(value.sound),
			channels = value.channels,
		}
	end
	--: is_function(wrap, { sounds.Rearranged }, { sounds.Rearranged })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Rearranged, { Watcher }, { watching.Kind(sounds.Rearranged, sounds.Rearranged) })
function texts.Rearranged(value)
	--: is(value, sounds.Rearranged)
	return watching.fields("Rearranged", watching.field("sound", texts.Sound(value.sound)) .. watching.field("channels", watching.list_text(watching.list_text(watching.number_text))(value.channels)))
end
function walks.Rearranged(value, visitor)
	--: is(value, sounds.Rearranged)
	--: is(visitor, Visitor)
	walks.Sound(value.sound, visitor)
end

function kinds.Sound(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, sounds.Sound)
		if value.is == "given" then return kinds.Given(watcher).unwrap(value)
		elseif value.is == "silence" then return kinds.Silence(watcher).unwrap(value)
		elseif value.is == "tone" then return kinds.Tone(watcher).unwrap(value)
		elseif value.is == "noise" then return kinds.Noise(watcher).unwrap(value)
		elseif value.is == "louder" then return kinds.Louder(watcher).unwrap(value)
		elseif value.is == "mixed" then return kinds.Mixed(watcher).unwrap(value)
		elseif value.is == "filtered" then return kinds.Filtered(watcher).unwrap(value)
		elseif value.is == "in time" then return kinds.InTime(watcher).unwrap(value)
		elseif value.is == "stretched" then return kinds.Stretched(watcher).unwrap(value)
		elseif value.is == "sequence" then return kinds.Sequence(watcher).unwrap(value)
		else return kinds.Rearranged(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, sounds.Sound)
		if value.is == "given" then return kinds.Given(watcher).wrap(value)
		elseif value.is == "silence" then return kinds.Silence(watcher).wrap(value)
		elseif value.is == "tone" then return kinds.Tone(watcher).wrap(value)
		elseif value.is == "noise" then return kinds.Noise(watcher).wrap(value)
		elseif value.is == "louder" then return kinds.Louder(watcher).wrap(value)
		elseif value.is == "mixed" then return kinds.Mixed(watcher).wrap(value)
		elseif value.is == "filtered" then return kinds.Filtered(watcher).wrap(value)
		elseif value.is == "in time" then return kinds.InTime(watcher).wrap(value)
		elseif value.is == "stretched" then return kinds.Stretched(watcher).wrap(value)
		elseif value.is == "sequence" then return kinds.Sequence(watcher).wrap(value)
		else return kinds.Rearranged(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Sound, { Watcher }, { watching.Kind(sounds.Sound, sounds.Sound) })
function texts.Sound(value)
	--: is(value, sounds.Sound)
		if value.is == "given" then return texts.Given(value)
		elseif value.is == "silence" then return texts.Silence(value)
		elseif value.is == "tone" then return texts.Tone(value)
		elseif value.is == "noise" then return texts.Noise(value)
		elseif value.is == "louder" then return texts.Louder(value)
		elseif value.is == "mixed" then return texts.Mixed(value)
		elseif value.is == "filtered" then return texts.Filtered(value)
		elseif value.is == "in time" then return texts.InTime(value)
		elseif value.is == "stretched" then return texts.Stretched(value)
		elseif value.is == "sequence" then return texts.Sequence(value)
		else return texts.Rearranged(value) end
end
function walks.Sound(value, visitor)
	--: is(value, sounds.Sound)
	--: is(visitor, Visitor)
		if value.is == "given" then walks.Given(value, visitor)
		elseif value.is == "silence" then return
		elseif value.is == "tone" then return
		elseif value.is == "noise" then return
		elseif value.is == "louder" then walks.Louder(value, visitor)
		elseif value.is == "mixed" then walks.Mixed(value, visitor)
		elseif value.is == "filtered" then walks.Filtered(value, visitor)
		elseif value.is == "in time" then walks.InTime(value, visitor)
		elseif value.is == "stretched" then walks.Stretched(value, visitor)
		elseif value.is == "sequence" then walks.Sequence(value, visitor)
		else walks.Rearranged(value, visitor) end
end

function M.SoundSource(value, watcher)
	--: is(value, sounds.SoundSource)
	--: is(watcher, Watcher)
	return kinds.SoundSource(watcher).wrap(value)
end
--: is_function(M.SoundSource, { sounds.SoundSource, Watcher }, { sounds.SoundSource })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	walks.SoundSource(call.on, visitor)
end

function M.to_text(call)
	--: is(call, Call)
	return texts.SoundSource(call.on) .. ": read(" .. texts.Stretch(call.given) .. ")" .. watching.result_text(texts.Samples)(call.result)
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
