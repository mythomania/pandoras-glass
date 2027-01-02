-- Plays the sounds of a sound pack when keys are pressed and released. Sounds can overlap.
--
--   typed_sounds.new(output, pack, decoded_pack, random_integer) -> KeySoundPlayer
--     output: audio_io.sound_output.SoundOutput. pack: mechvibes_pack.KeySoundPack. decoded_pack: decoded_sounds.DecodedSounds
--     random_integer(count) -> random integer from 1 to count
--   KeySoundPlayer:
--     press_key(w3c_code) -> whether a sound is played. Ignored if the key is already down
--     release_key(w3c_code)
--     release_keys_silently(): marks all keys as released without playing sounds, for example when the window loses the keyboard focus
--     is_key_down(w3c_code)
--     stop_all_sounds()
--     output_error_message() -> why the sound output doesn't work at the moment, or nil
--
-- The variant of a key is random, but never the same twice in a row. With four or more variants, the last two aren't repeated. Same behavior as in Mechvibes (KeyPlayback.event in src/libs/audio/key_playback.rs).
local decoded_sounds = require("key_sounds.decoded_sounds")
local mechvibes_pack = require("key_sounds.mechvibes_pack")
local sound_outputs = require("audio_io.sound_output")

local M = {}

--: KeySoundPlayer = {
--:   press_key = Function({ String }, { Boolean }),
--:   release_key = Function({ String }, {}),
--:   release_keys_silently = Function({}, {}),
--:   is_key_down = Function({ String }, { Boolean }),
--:   stop_all_sounds = Function({}, {}),
--:   output_error_message = Function({}, { Optional(String) }),
--: }
--: RecentVariants = {
--:   last_variant_index = Number,
--:   previous_variant_index = Number,
--: }

-- If this many sounds are playing, a new one stops the oldest.
M.MAX_SIMULTANEOUS_SOUNDS = 32

function M.new(output, pack, decoded_pack, random_integer)
	--: is(output, sound_outputs.SoundOutput); is(pack, mechvibes_pack.KeySoundPack); is(decoded_pack, decoded_sounds.DecodedSounds); is(random_integer, Function({ Number }, { Number }))
	--: returns(KeySoundPlayer)
	local playing_sounds, pressed_variants, recent_variants = {}, {}, {} --: is(playing_sounds, List(sound_outputs.Playback)); is(pressed_variants, Map(String, Number)); is(recent_variants, Map(String, RecentVariants))
	-- The maximum of the output is 1. Higher volumes are already applied to the samples (key_sounds.decoded_sounds).
	local volume = math.min(1, pack.recommended_volume)

	local function play(audio_path, segment)
		--: is(audio_path, String); is(segment, Optional(mechvibes_pack.AudioSegment))
		--: returns(Boolean)
		local decoded_sound = segment and decoded_pack.find_sound(audio_path, segment)
		if not decoded_sound then return false end
		local still_playing = {} --: is(still_playing, List(sound_outputs.Playback))
		for _, playing_sound in ipairs(playing_sounds) do if not playing_sound.has_ended then still_playing[#still_playing + 1] = playing_sound end end
		if #still_playing >= M.MAX_SIMULTANEOUS_SOUNDS then
			local oldest_sound = table.remove(still_playing, 1)
			if oldest_sound then oldest_sound:stop() end
		end
		local samples, channel_count = decoded_sound.interleaved_samples, decoded_sound.channel_count
		still_playing[#still_playing + 1] = output:play({ samples_per_second = decoded_sound.sample_rate, channels = channel_count, sample_count = decoded_sound.sample_count, read_samples = function(start_frame, frame_count) return samples:subarray(start_frame * channel_count, frame_count * channel_count) end }, { volume = volume, start_sample = 0 })
		playing_sounds = still_playing
		return true
	end

	local function choose_variant(w3c_code, variant_count)
		--: is(w3c_code, String); is(variant_count, Number)
		--: returns(Number)
		local recent_choice = recent_variants[w3c_code]
		local variant_index = 1
		if variant_count > 1 and not recent_choice then variant_index = random_integer(variant_count) elseif variant_count > 1 and recent_choice then
			local last_index, previous_index = recent_choice.last_variant_index, recent_choice.previous_variant_index
			if variant_count >= 4 and previous_index > 0 and last_index ~= previous_index then
				variant_index = random_integer(variant_count - 2)
				if variant_index >= math.min(last_index, previous_index) then variant_index = variant_index + 1 end
				if variant_index >= math.max(last_index, previous_index) then variant_index = variant_index + 1 end
			else
				variant_index = random_integer(variant_count - 1)
				if variant_index >= last_index then variant_index = variant_index + 1 end
			end
		end
		recent_variants[w3c_code] = { last_variant_index = variant_index, previous_variant_index = recent_choice and recent_choice.last_variant_index or 0 }
		return variant_index
	end

	local player = { press_key = function(w3c_code)
		local key_sound = pack.key_sounds_by_code[w3c_code]
		if pressed_variants[w3c_code] then return false end
		local variant_index = key_sound and choose_variant(w3c_code, #key_sound.sound_variants) or 0
		pressed_variants[w3c_code] = variant_index
		local variant = key_sound and key_sound.sound_variants[variant_index]
		return key_sound ~= nil and variant ~= nil and play(key_sound.audio_path, variant.press_segment)
	end, release_key = function(w3c_code)
		local key_sound, variant_index = pack.key_sounds_by_code[w3c_code], pressed_variants[w3c_code]
		pressed_variants[w3c_code] = nil
		local variant = key_sound and variant_index and key_sound.sound_variants[variant_index]
		if key_sound and variant then play(key_sound.audio_path, variant.release_segment) end
	end, release_keys_silently = function() pressed_variants = {} end, is_key_down = function(w3c_code) return pressed_variants[w3c_code] ~= nil end, stop_all_sounds = function()
		for _, playing_sound in ipairs(playing_sounds) do playing_sound:stop() end
		playing_sounds = {}
	end, output_error_message = function() return output.error_message end } --: is(player, KeySoundPlayer)
	return player
end

return M
