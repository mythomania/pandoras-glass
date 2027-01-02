-- Decodes all sounds of a sound pack in advance and keeps the samples in memory, so that playing one needs no decoding. Sound packs are untrusted: decoding runs in a sandboxed process (video.video_reader),
-- and files over the size and time limits are skipped with an error message.
--
--   decoded_sounds.decode(tools, pack, on_change) -> DecodedSounds
--     tools: DecodingTools:
--       sound_decoder.open_sound_file: open_film of linux.system. sound_decoder.allocate_floats(count): allocates memory
--       read_pack_file(path_names, callback): reads a file by its path relative to the pack's folder. Fails without reading if it's larger than MAX_FILE_BYTES
--       start_timer(delay_ms, on_timeout) -> a function that cancels the timer
--     pack: mechvibes_pack.KeySoundPack
--     on_change(): called when sounds were decoded or error messages were added
--   DecodedSounds:
--     find_sound(audio_path, segment) -> DecodedSound, or nil if it isn't decoded yet or couldn't be decoded
--     has_decoded_all() -> whether decoding has finished
--     decoding_error_messages() -> list of sentences
--     sample_memory_bytes() -> memory used by all samples
--     stop_decoding()
--   DecodedSound:
--     sample_count: for each channel
--     interleaved_samples: from -1 to 1. Can exceed that range if the pack's recommended_volume is above 1
local films = require("video.video_reader")
local media_source = require("video.media_source")
local mechvibes_pack = require("key_sounds.mechvibes_pack")
local memories = require("bind.memory")
local results = require("results")

local M = {}

--: local AudioSegment = mechvibes_pack.AudioSegment
--: DecodedSound = {
--:   sample_rate = Number,
--:   channel_count = Number,
--:   sample_count = Number,
--:   interleaved_samples = memories.Floats,
--: }
local SoundDecoder = {} --: is_interface(SoundDecoder)
function SoundDecoder.open_sound_file(sound_media_source, on_sound_file_opened)
	--: is(sound_media_source, media_source.MediaSource)
	--: is(on_sound_file_opened, films.VideoOpenedCallback)
	--: returns()
end
function SoundDecoder.allocate_floats(float_count)
	--: is(float_count, Number)
	--: returns(memories.Floats)
end
--: DecodingTools = {
--:   sound_decoder = SoundDecoder,
--:   read_pack_file = Function({ List(String), results.ResultCallback(String) }, {}),
--:   start_timer = Function({ Number, Function({}, {}) }, { Function({}, {}) }),
--: }
--: is_data_type(DecodingTools)
--: DecodedSounds = {
--:   find_sound = Function({ String, AudioSegment }, { Optional(DecodedSound) }),
--:   has_decoded_all = Function({}, { Boolean }),
--:   decoding_error_messages = Function({}, { List(String) }),
--:   sample_memory_bytes = Function({}, { Number }),
--:   stop_decoding = Function({}, {}),
--: }
--: FileToDecode = {
--:   path_to_decode = String,
--:   segments_to_decode = List(AudioSegment),
--: }

M.MAX_FILE_BYTES = 64 * 2 ^ 20
-- For all samples of a pack: about three minutes of stereo at 48 kHz.
M.MAX_SAMPLE_MEMORY_BYTES = 64 * 2 ^ 20
local MAX_SOUND_SECONDS, FILE_TIMEOUT_MS, TOTAL_TIMEOUT_MS = 10, 20000, 60000
-- The channel counts that audio_io.sound_output supports.
local SUPPORTED_CHANNEL_COUNTS = { true, true, [6] = true, [8] = true } --: is(SUPPORTED_CHANNEL_COUNTS, Map(Number, Boolean))
local MAX_SAMPLE_RATE = 192000

local function key_from_segment(segment)
	--: is(segment, AudioSegment)
	--: returns(String)
	return ("%.17g %.17g"):format(segment.segment_start_ms, segment.segment_end_ms or -1)
end

local function list_files_to_decode(pack)
	--: is(pack, mechvibes_pack.KeySoundPack)
	--: returns(List(FileToDecode))
	local paths, segments_by_path, seen = {}, {}, {} --: is(paths, List(String)); is(segments_by_path, Map(String, List(AudioSegment))); is(seen, Set(String))
	for _, key_sound in pairs(pack.key_sounds_by_code) do
		local path = key_sound.audio_path
		local segments = segments_by_path[path] or {} --: is(segments, List(AudioSegment))
		if not segments_by_path[path] then
			segments_by_path[path], paths[#paths + 1] = segments, path
		end
		local function add_segment(segment)
			--: is(segment, Optional(AudioSegment))
			--: returns()
			local key = segment and path .. "\0" .. key_from_segment(segment)
			if not segment or not key or seen[key] then return end
			seen[key], segments[#segments + 1] = true, segment
		end
		for _, variant in ipairs(key_sound.sound_variants) do
			add_segment(variant.press_segment)
			add_segment(variant.release_segment)
		end
	end
	table.sort(paths)
	local files_to_decode = {} --: is(files_to_decode, List(FileToDecode))
	for i, path in ipairs(paths) do
		local segments = segments_by_path[path] or {}
		-- Sorted by start time, so that the file is decoded sequentially.
		table.sort(segments, function(segment, other_segment) return segment.segment_start_ms < other_segment.segment_start_ms end)
		files_to_decode[i] = { path_to_decode = path, segments_to_decode = segments }
	end
	return files_to_decode
end

function M.decode(tools, pack, on_change)
	--: is(tools, DecodingTools); is(pack, mechvibes_pack.KeySoundPack); is(on_change, Function({}, {}))
	--: returns(DecodedSounds)
	local files_to_decode, error_messages, sounds_by_key = list_files_to_decode(pack), {}, {} --: is(error_messages, List(String)); is(sounds_by_key, Map(String, DecodedSound))
	local used_memory_bytes, is_done, is_stopped, is_timed_out = 0, false, false, false
	local gain = pack.recommended_volume
	local open_film, cancel_file_timer, cancel_total_timer = nil, nil, nil --: is(open_film, Optional(films.OpenVideo)); is(cancel_file_timer, Optional(Function({}, {}))); is(cancel_total_timer, Optional(Function({}, {})))
	local function add_error(path, error_message)
		--: is(path, String); is(error_message, String)
		--: returns()
		error_messages[#error_messages + 1] = "“" .. path:gsub("%c", " "):sub(1, 200) .. "”: " .. (error_message:gsub("%s+", " "):gsub("%.$", "")) .. "."
	end
	local function close_file()
		--: returns()
		local film, cancel_timer = open_film, cancel_file_timer
		open_film, cancel_file_timer = nil, nil
		if film then film:close() end
		if cancel_timer then cancel_timer() end
	end
	local function finish()
		--: returns()
		if is_done or is_stopped then return end
		is_done = true
		close_file()
		local cancel_timer = cancel_total_timer
		if cancel_timer then cancel_timer() end
		on_change()
	end

	local function decode_file(file_index)
		--: is(file_index, Number)
		--: returns()
		local file_to_decode = files_to_decode[file_index]
		if is_stopped or is_done then return end
		if not file_to_decode then return finish() end
		if is_timed_out or used_memory_bytes >= M.MAX_SAMPLE_MEMORY_BYTES then
			local skipped_count = #files_to_decode - file_index + 1
			error_messages[#error_messages + 1] = (is_timed_out and "Decoding timed out" or "Memory limit of " .. M.MAX_SAMPLE_MEMORY_BYTES / 2 ^ 20 .. " MiB reached") .. ": " .. skipped_count .. (skipped_count == 1 and " file" or " files") .. " skipped."
			return finish()
		end
		local path, is_finished = file_to_decode.path_to_decode, false
		local function finish_file(error_message)
			--: is(error_message, Optional(String))
			--: returns()
			if is_finished or is_stopped then return end
			is_finished = true
			if error_message then add_error(path, error_message) end
			close_file()
			on_change()
			decode_file(file_index + 1)
		end
		local names = mechvibes_pack.split_relative_path(path)
		if not names then return finish_file("path outside the sound pack") end
		cancel_file_timer = tools.start_timer(FILE_TIMEOUT_MS, function() finish_file("decoding timed out") end)
		tools.read_pack_file(names, function(result)
			if is_finished or is_stopped then return end
			if result.discriminator ~= "done" then return finish_file(results.error_message_from_result(result)) end
			tools.sound_decoder.open_sound_file({ path = nil, bytes = result.value }, function(film, error_message)
				if is_finished or is_stopped then
					if film then film:close() end
					return
				end
				if not film then return finish_file(error_message or "can't be opened") end
				open_film = film
				local track = film.sound_tracks[1]
				if not track then return finish_file("no audio track") end
				local sample_rate, channel_count = track.samples_per_second, track.channels
				if not SUPPORTED_CHANNEL_COUNTS[channel_count] or not (sample_rate >= 1 and sample_rate <= MAX_SAMPLE_RATE and sample_rate % 1 == 0) then return finish_file("unsupported audio format: " .. channel_count .. (channel_count == 1 and " channel, " or " channels, ") .. sample_rate .. " Hz") end
				local late_segment_count, truncated_segment_count, segments = 0, 0, file_to_decode.segments_to_decode
				local function decode_segment(segment_index)
					--: is(segment_index, Number)
					--: returns()
					local segment = segments[segment_index]
					if not segment then
						if truncated_segment_count > 0 then add_error(path, truncated_segment_count .. (truncated_segment_count == 1 and " sound" or " sounds") .. " longer than " .. MAX_SOUND_SECONDS .. " seconds truncated") end
						return finish_file(late_segment_count > 0 and late_segment_count .. (late_segment_count == 1 and " sound starts" or " sounds start") .. " after the end of the file" or nil)
					end
					-- Rounded down to whole frames, like clipped_frames in key_playback.rs.
					local start_frame = math.floor(segment.segment_start_ms * sample_rate / 1000)
					local end_ms, track_seconds = segment.segment_end_ms, track.duration_seconds
					local max_frame_count = MAX_SOUND_SECONDS * sample_rate
					local segment_frame_count = end_ms and math.floor(end_ms * sample_rate / 1000) - start_frame or track_seconds and math.ceil(track_seconds * sample_rate) - start_frame or max_frame_count
					local requested_frame_count = math.min(segment_frame_count, max_frame_count)
					if requested_frame_count < 1 or start_frame >= 2 ^ 50 or track_seconds and start_frame >= track_seconds * sample_rate then
						late_segment_count = late_segment_count + 1
						return decode_segment(segment_index + 1)
					end
					if track_seconds then requested_frame_count = math.min(requested_frame_count, math.max(1, math.ceil(track_seconds * sample_rate) - start_frame)) end
					if used_memory_bytes + requested_frame_count * channel_count * 4 > M.MAX_SAMPLE_MEMORY_BYTES then
						return finish_file("memory limit of " .. M.MAX_SAMPLE_MEMORY_BYTES / 2 ^ 20 .. " MiB reached, " .. #segments - segment_index + 1 .. (segment_index == #segments and " sound" or " sounds") .. " skipped")
					end
					film:read_samples(1, start_frame, requested_frame_count, function(samples, decoding_error_message)
						if is_finished or is_stopped then return end
						if not samples then return finish_file(decoding_error_message or "can't be decoded") end
						-- The track length is only exact after decoding; samples after the end are silence.
						local measured_seconds = track.is_duration_measured and track.duration_seconds
						local available_frame_count = measured_seconds and math.min(requested_frame_count, math.floor(measured_seconds * sample_rate + 0.5) - start_frame) or requested_frame_count
						if available_frame_count < 1 then late_segment_count = late_segment_count + 1 else
							-- A copy of the available length, so that the longer buffer can be freed.
							local segment_samples = tools.sound_decoder.allocate_floats(available_frame_count * channel_count)
							segment_samples:copy(0, samples, 0, available_frame_count * channel_count)
							if gain > 1 then
								for sample_index = 0, available_frame_count * channel_count - 1 do segment_samples:set(sample_index, segment_samples:get(sample_index) * gain) end
							end
							if segment_frame_count > max_frame_count and available_frame_count == max_frame_count then truncated_segment_count = truncated_segment_count + 1 end
							sounds_by_key[path .. "\0" .. key_from_segment(segment)] = { sample_rate = sample_rate, channel_count = channel_count, sample_count = available_frame_count, interleaved_samples = segment_samples }
							used_memory_bytes = used_memory_bytes + available_frame_count * channel_count * 4
						end
						decode_segment(segment_index + 1)
					end)
				end
				decode_segment(1)
			end)
		end)
	end
	cancel_total_timer = tools.start_timer(TOTAL_TIMEOUT_MS, function() is_timed_out = true end)
	decode_file(1)

	local decoded_pack = { find_sound = function(audio_path, segment) return sounds_by_key[audio_path .. "\0" .. key_from_segment(segment)] end, has_decoded_all = function() return is_done end, decoding_error_messages = function() return error_messages end, sample_memory_bytes = function() return used_memory_bytes end,
		stop_decoding = function()
			is_stopped = true
			close_file()
			local cancel_timer = cancel_total_timer
			if cancel_timer then cancel_timer() end
		end } --: is(decoded_pack, DecodedSounds)
	return decoded_pack
end

M.SoundDecoder = SoundDecoder

return M
