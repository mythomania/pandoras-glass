-- Plays the sounds of a pack's keys as they are pressed and let go. Fast typing plays them over each other.
--
--   typed_sounds.new(output, pack, decoded, draw) -> a TypedSounds
--     output: a sounds.sound_output.SoundOutput. pack: a mechvibes_pack.KeySoundPack. decoded: a decoded_sounds.DecodedSounds
--     draw(count) -> a random whole number from 1 to count.
--   TypedSounds:
--     press_key(code_name) -> whether it sounds. One that is down already does nothing. release_key(code_name). forget_keys(): without a sound, as when the window loses the keyboard
--     is_key_down(code_name). silence(): ends all that sounds
--     why_silent(): why nothing can be heard at the moment, or nil
--
-- Of several recordings of a key, none is heard twice in a row, and of four or more none of the last two, as Mechvibes has it (src/libs/audio/key_playback.rs in its repository, KeyPlayback.event).
local decoded_sounds = require("key_sounds.decoded_sounds")
local mechvibes_pack = require("key_sounds.mechvibes_pack")
local sound_outputs = require("sounds.sound_output")

local M = {}

--: TypedSounds = {
--:   press_key = Function({ String }, { Boolean }),
--:   release_key = Function({ String }, {}),
--:   forget_keys = Function({}, {}),
--:   is_key_down = Function({ String }, { Boolean }),
--:   silence = Function({}, {}),
--:   why_silent = Function({}, { Optional(String) }),
--: }
--: RecentTakes = {
--:   last_take = Number,
--:   take_before = Number,
--: }

-- So many sounds at once; another one ends the oldest.
M.MOST_AT_ONCE = 32

function M.new(output, pack, decoded, draw)
	--: is(output, sound_outputs.SoundOutput); is(pack, mechvibes_pack.KeySoundPack); is(decoded, decoded_sounds.DecodedSounds); is(draw, Function({ Number }, { Number }))
	--: returns(TypedSounds)
	local playing, down, recent = {}, {}, {} --: is(playing, List(sound_outputs.Playing)); is(down, Map(String, Number)); is(recent, Map(String, RecentTakes))
	-- The output takes at most 1. What is louder is in the samples already (key_sounds.decoded_sounds).
	local volume = math.min(1, pack.recommended_volume)

	local function play(sound_path, span)
		--: is(sound_path, String); is(span, Optional(mechvibes_pack.SoundSpan))
		--: returns(Boolean)
		local sound = span and decoded.sound_of(sound_path, span)
		if not sound then return false end
		local left = {} --: is(left, List(sound_outputs.Playing))
		for _, one in ipairs(playing) do if not one.is_over then left[#left + 1] = one end end
		if #left >= M.MOST_AT_ONCE then
			local oldest = table.remove(left, 1)
			if oldest then oldest:stop() end
		end
		local samples, channels = sound.all_samples, sound.channel_count
		left[#left + 1] = output:play({ rate = sound.sample_rate, channels = channels, count = sound.sample_count, read = function(from, count) return samples:part(from * channels, count * channels) end }, { volume = volume, from = 0 })
		playing = left
		return true
	end

	local function next_take(code_name, count)
		--: is(code_name, String); is(count, Number)
		--: returns(Number)
		local before = recent[code_name]
		local chosen = 1
		if count > 1 and not before then chosen = draw(count) elseif count > 1 and before then
			local a, b = before.last_take, before.take_before
			if count >= 4 and b > 0 and a ~= b then
				chosen = draw(count - 2)
				if chosen >= math.min(a, b) then chosen = chosen + 1 end
				if chosen >= math.max(a, b) then chosen = chosen + 1 end
			else
				chosen = draw(count - 1)
				if chosen >= a then chosen = chosen + 1 end
			end
		end
		recent[code_name] = { last_take = chosen, take_before = before and before.last_take or 0 }
		return chosen
	end

	local own = { press_key = function(code_name)
		local keyed = pack.sounds_of_keys[code_name]
		if down[code_name] then return false end
		local chosen = keyed and next_take(code_name, #keyed.key_takes) or 0
		down[code_name] = chosen
		local take = keyed and keyed.key_takes[chosen]
		return keyed ~= nil and take ~= nil and play(keyed.sound_path, take.press_span)
	end, release_key = function(code_name)
		local keyed, chosen = pack.sounds_of_keys[code_name], down[code_name]
		down[code_name] = nil
		local take = keyed and chosen and keyed.key_takes[chosen]
		if keyed and take then play(keyed.sound_path, take.release_span) end
	end, forget_keys = function() down = {} end, is_key_down = function(code_name) return down[code_name] ~= nil end, silence = function()
		for _, one in ipairs(playing) do one:stop() end
		playing = {}
	end, why_silent = function() return output.problem end } --: is(own, TypedSounds)
	return own
end

return M
