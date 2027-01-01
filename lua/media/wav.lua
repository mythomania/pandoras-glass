-- Writes, cuts and joins WAV files without other programs. Samples are 32-bit floats. Files are limited to 4 GB, which is six hours in
-- stereo.
local videos = require("media.videos")
local files = require("files.file")
local memories = require("bind.memory")
local audio_mixing = require("media.audio_mixing")
local file_destinations = require("media.file_destinations")
local recording = require("media.recording")
local results = require("results")
local saving = require("media.saving")
local sounds = require("media.sounds")

local floor, max, min = math.floor, math.max, math.min

local M = {}

--: WavSaverOptions = { event_loop = results.EventLoop, memory = memories.Memory, mixer = audio_mixing.StepMixer }
-- format_chunk: the content of the "fmt " chunk. bytes_per_frame: of all channels together. first_byte: where the samples start.
--: WavContent = { format_chunk = String, samples_per_second = Number, bytes_per_frame = Number, first_byte = Number, sample_count = Number }

local WAV_FORMAT = { name = "WAV", file_extension = "wav", has_images = false, has_opacity = false, max_sound_tracks = 1, has_subtitles = false, has_chapters = false, has_cover = false, supports_lossless = true, supports_lossy = false, bits_per_channel = 0, bits_per_sample = 32 } --: is(WAV_FORMAT, saving.VideoFormat)
-- Multimedia Programming Interface and Data Specifications 1.0, "INFO List Chunk".
local INFO_CHUNK_IDS = { title = "INAM", artist = "IART", comment = "ICMT", date = "ICRD", genre = "IGNR", copyright = "ICOP", album = "IPRD" } --: is(INFO_CHUNK_IDS, Map(String, String))
local SECONDS_PER_CHUNK, BYTES_PER_CHUNK = 5, 2 ^ 22

local function encode_integer(value, byte_count)
	--: is(value, Number)
	--: is(byte_count, Number)
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	for range_index = 1, byte_count do
		parts[range_index] = string.char(value % 256)
		value = floor(value / 256)
	end
	return table.concat(parts)
end
local function decode_integer(text, position, byte_count)
	--: is(text, String)
	--: is(position, Number)
	--: is(byte_count, Number)
	--: returns(Number)
	local value = 0
	for range_index = byte_count - 1, 0, -1 do value = value * 256 + (text:byte(position + range_index) or 0) end
	return value
end
local function encode_chunk(chunk_id, content)
	--: is(chunk_id, String); is(content, String)
	--: returns(String)
	return chunk_id .. encode_integer(#content, 4) .. content .. (#content % 2 == 1 and "\0" or "")
end
-- Returns everything that precedes the samples.
local function encode_header(format_chunk, metadata_tags, sample_bytes)
	--: is(format_chunk, String)
	--: is(metadata_tags, videos.MetadataTags)
	--: is(sample_bytes, Number)
	--: returns(String)
	local info_chunks = {} --: is(info_chunks, List(String))
	for name, chunk_id in pairs(INFO_CHUNK_IDS) do
		local value = metadata_tags[name]
		if value then info_chunks[#info_chunks + 1] = encode_chunk(chunk_id, value .. "\0") end
	end
	table.sort(info_chunks)
	local chunks_before_samples = encode_chunk("fmt ", format_chunk) .. (#info_chunks > 0 and encode_chunk("LIST", "INFO" .. table.concat(info_chunks)) or "")
	return "RIFF" .. encode_integer(4 + #chunks_before_samples + 8 + sample_bytes + sample_bytes % 2, 4) .. "WAVE" .. chunks_before_samples .. "data" .. encode_integer(sample_bytes, 4)
end
-- The format tag 3 is WAVE_FORMAT_IEEE_FLOAT.
local function create_format_chunk(channels, samples_per_second)
	--: is(channels, Number); is(samples_per_second, Number)
	--: returns(String)
	return encode_integer(3, 2) .. encode_integer(channels, 2) .. encode_integer(samples_per_second, 4) .. encode_integer(samples_per_second * channels * 4, 4) .. encode_integer(channels * 4, 2) .. encode_integer(32, 2) .. encode_integer(0, 2)
end

-- Returns a saver for sound alone.
function M.create_saver(options)
	--: is(options, WavSaverOptions)
	--: returns(saving.VideoSaver)
	local event_loop, formats = options.event_loop, { WAV_FORMAT }
	--: is(formats, List(saving.VideoFormat))
	return { name = "our own WAV", formats = formats, save_video = function(video_to_save, callback)
		--: is(video_to_save, saving.VideoToSave)
		local video = video_to_save.video
		local error_message, track, samples_per_second = saving.find_saving_error(video_to_save, formats), video.sound_tracks[1], video_to_save.samples_per_second or 48000
		if samples_per_second % 1 ~= 0 then error_message = "a file needs a whole rate" end
		if error_message or not track then return results.deliver_later(event_loop, callback, results.failed(error_message or "there's nothing to save")) end
		local channels = video_to_save.channels or sounds.get_channels(track.sound)
		local total_samples, next_sample = floor(video.duration_seconds * samples_per_second + 0.5), -1
		local sample_bytes, quality = total_samples * channels * 4, video_to_save.quality
		local max_bytes = quality.discriminator == "max size" and quality.max_bytes or math.huge
		if sample_bytes > 2 ^ 32 - 2 ^ 16 or sample_bytes + 60 > max_bytes then return results.deliver_later(event_loop, callback, results.failed("it would be larger than " .. (sample_bytes + 60 > max_bytes and "wanted" or "a WAV file can be"))) end
		local losses, operation_sequence = saving.list_video_losses(video_to_save), results.create_operation_sequence_with_progress()
		for name in pairs(video.metadata_tags) do if not INFO_CHUNK_IDS[name] then losses[#losses + 1] = { lost_item_description = name, reason = "it can't be written into WAV" } end end
		local function finish(result)
			--: is(result, results.Result(files.File))
			if result.discriminator ~= "done" then return callback(result) end
			callback(results.success_with_data_losses(result.value, losses))
		end
		--: is(finish, results.ResultCallback(files.File))
		local header = encode_header(create_format_chunk(channels, samples_per_second), video.metadata_tags, sample_bytes)
		local write_operation = file_destinations.write_file(video_to_save.destination, { size_bytes = #header + sample_bytes }, function(provide_chunk)
			if next_sample < 0 then
				next_sample = 0
				return provide_chunk(header, nil)
			end
			if next_sample >= total_samples then return provide_chunk(nil, nil) end
			local sample_count = min(total_samples - next_sample, SECONDS_PER_CHUNK * samples_per_second)
			operation_sequence.set_current_operation(audio_mixing.mix_sound({ event_loop = event_loop, memory = options.memory, mixer = options.mixer }, { sound = track.sound, samples_per_second = samples_per_second, channels = channels, first_sample = next_sample, sample_count = sample_count }, function(result)
				if result.discriminator ~= "done" then return provide_chunk(nil, result) end
				next_sample = next_sample + sample_count
				operation_sequence.report_progress({ completed_count = next_sample / samples_per_second, total_count = video.duration_seconds, unit = "seconds" })
				provide_chunk(result.value.interleaved_samples:bytes():text(0, sample_count * channels * 4), nil)
			end))
		end, finish)
		return { cancel = function()
			write_operation.cancel()
			operation_sequence.operation.cancel()
		end, subscribe_to_progress = operation_sequence.operation.subscribe_to_progress }
	end }
end

-- Returns a recorder for sound alone. It keeps the current segment in memory.
function M.create_recorder(event_loop, memory)
	--: is(event_loop, results.EventLoop)
	--: is(memory, memories.Memory)
	--: returns(recording.Recorder)
	return { name = "our own WAV", supports_images = false, record = function(recording_options, callback)
		return recording.record_segments(event_loop, memory, recording_options, { file_extension = "wav", supports_images = false, create_writer = function(segment_options)
			local chunks, sample_bytes, sound_format = {}, 0, segment_options.sound_format
			--: is(chunks, List(String))
			return { add_image = function() end, is_full = function() return false end, add_samples = function(samples)
				local encoded_samples = samples.interleaved_samples:bytes():text(0, samples.sample_count * samples.channels * 4)
				chunks[#chunks + 1], sample_bytes = encoded_samples, sample_bytes + #encoded_samples
			end, finish = function(on_finished)
				local no_tags, chunk_count = {}, 0
				--: is(no_tags, videos.MetadataTags)
				if not sound_format then return end
				local header = encode_header(create_format_chunk(sound_format.channels, sound_format.samples_per_second), no_tags, sample_bytes)
				file_destinations.write_file(file_destinations.create_folder_destination(segment_options.destination), { size_bytes = #header + sample_bytes }, function(provide_chunk)
					chunk_count = chunk_count + 1
					if chunk_count == 1 then return provide_chunk(header, nil) end
					local next_chunk = chunks[chunk_count - 1]
					chunks[chunk_count - 1] = ""
					provide_chunk(next_chunk, nil)
				end, on_finished)
			end, discard = function(on_discarded)
				chunks = {}
				results.deliver_later(event_loop, on_discarded, results.success_without_value)
			end }
		end }, callback)
	end }
end

local function find_file_size(operation_sequence, file, on_error, on_success)
	--: is(operation_sequence, results.OperationSequence)
	--: is(file, files.File)
	--: is(on_error, Function({ results.ErrorResult }, {}))
	--: is(on_success, Function({ Number }, {}))
	--: returns()
	operation_sequence.set_current_operation(files.find_file_size(file, function(size_result)
		if size_result.discriminator ~= "done" then return on_error(size_result) end
		on_success(size_result.value)
	end))
end

-- Reads the chunks up to the beginning of the samples.
local function find_samples(operation_sequence, file, on_error, on_success)
	--: is(operation_sequence, results.OperationSequence)
	--: is(file, files.File)
	--: is(on_error, Function({ results.ErrorResult }, {}))
	--: is(on_success, Function({ WavContent }, {}))
	--: returns()
	local offset, format_chunk = 12, nil
	--: is(format_chunk, Optional(String))
	local function read_next_chunk()
		--: returns()
		if operation_sequence.is_canceled() then return on_error({ discriminator = "stopped" }) end
		operation_sequence.set_current_operation(file.read_part({ from_byte = offset, byte_count = 4096 }, function(read_result)
			if read_result.discriminator ~= "done" then return on_error(read_result) end
			local chunk_id, chunk_bytes = read_result.value:sub(1, 4), decode_integer(read_result.value, 5, 4)
			if #read_result.value < 8 then return on_error(results.failed("there are no samples in it")) end
			if chunk_id == "fmt " then format_chunk = read_result.value:sub(9, 8 + chunk_bytes) end
			local found_format_chunk = format_chunk
			if chunk_id == "data" and found_format_chunk then
				local bytes_per_frame = decode_integer(found_format_chunk, 13, 2)
				if bytes_per_frame < 1 then return on_error(results.failed("this WAV file is broken")) end
				-- Programs that write to a stream leave 0 or 0xFFFFFFFF as the size.
				local sample_bytes = chunk_bytes == 0 and math.huge or chunk_bytes
				return find_file_size(operation_sequence, file, on_error, function(file_bytes)
					sample_bytes = min(sample_bytes, file_bytes - offset - 8)
					on_success({ format_chunk = found_format_chunk, samples_per_second = decode_integer(found_format_chunk, 5, 4), bytes_per_frame = bytes_per_frame, first_byte = offset + 8, sample_count = floor(sample_bytes / bytes_per_frame) })
				end)
			end
			offset = offset + 8 + chunk_bytes + chunk_bytes % 2
			read_next_chunk()
		end))
	end
	operation_sequence.set_current_operation(file.read_part({ from_byte = 0, byte_count = 12 }, function(read_result)
		if read_result.discriminator ~= "done" then return on_error(read_result) end
		if read_result.value:sub(1, 4) ~= "RIFF" or read_result.value:sub(9, 12) ~= "WAVE" then return on_error(results.failed("this is no WAV file")) end
		read_next_chunk()
	end))
end

--: FileRange = { file = files.File, first_byte = Number, byte_count = Number }
local function copy_ranges(format_chunk, ranges, destination, callback)
	--: is(format_chunk, String)
	--: is(ranges, List(FileRange))
	--: is(destination, saving.NewFileDestination)
	--: is(callback, results.ResultCallback(files.File))
	--: returns(results.Operation)
	local total_bytes, copied_bytes, range_index, offset, has_written_header, operation_sequence = 0, 0, 1, 0, false, results.create_operation_sequence_with_progress()
	for _, range in ipairs(ranges) do total_bytes = total_bytes + range.byte_count end
	if total_bytes > 2 ^ 32 - 2 ^ 16 then total_bytes = -1 end
	local no_tags = {} --: is(no_tags, videos.MetadataTags)
	local header = encode_header(format_chunk, no_tags, max(total_bytes, 0))
	local write_operation = file_destinations.write_file(destination, { size_bytes = #header + max(total_bytes, 0) }, function(provide_chunk)
		if total_bytes < 0 then return provide_chunk(nil, results.failed("it would be larger than a WAV file can be")) end
		if not has_written_header then
			has_written_header = true
			return provide_chunk(header, nil)
		end
		local range = ranges[range_index]
		while range and offset >= range.byte_count do
			range_index, offset = range_index + 1, 0
			range = ranges[range_index]
		end
		if not range then return provide_chunk(nil, nil) end
		local current = range
		local sample_count = min(BYTES_PER_CHUNK, current.byte_count - offset)
		operation_sequence.set_current_operation(current.file.read_part({ from_byte = current.first_byte + offset, byte_count = sample_count }, function(read_result)
			if read_result.discriminator ~= "done" then return provide_chunk(nil, read_result) end
			if #read_result.value ~= sample_count then return provide_chunk(nil, results.failed("a file is shorter than expected")) end
			offset, copied_bytes = offset + sample_count, copied_bytes + sample_count
			operation_sequence.report_progress({ completed_count = copied_bytes, total_count = total_bytes, unit = "bytes" })
			provide_chunk(read_result.value, nil)
		end))
	end, callback)
	return { cancel = function()
		write_operation.cancel()
		operation_sequence.operation.cancel()
	end, subscribe_to_progress = operation_sequence.operation.subscribe_to_progress }
end

-- Returns a cutter that can cut at every sample.
function M.create_cutter(event_loop)
	--: is(event_loop, results.EventLoop)
	--: returns(saving.VideoCutter)
	local formats = { WAV_FORMAT.name } --: is(formats, List(String))
	local no_losses = {} --: is(no_losses, List(results.DataLoss))
	return { name = "our own WAV", format_names = formats, cut = function(video_cut, callback)
		--: is(video_cut, saving.VideoCut)
		local operation_sequence, file, requested_start_seconds, requested_end_seconds = results.create_operation_sequence(), video_cut.file, video_cut.start_seconds, video_cut.end_seconds
		find_samples(operation_sequence, file, callback, function(wav_content)
			local start_sample = max(0, min(wav_content.sample_count, floor(requested_start_seconds * wav_content.samples_per_second + 1e-6)))
			local end_sample = max(start_sample, min(wav_content.sample_count, math.ceil(requested_end_seconds * wav_content.samples_per_second - 1e-6)))
			if start_sample == end_sample then return callback(results.failed("there's nothing between these times")) end
			operation_sequence.set_current_operation(copy_ranges(wav_content.format_chunk, { { file = file, first_byte = wav_content.first_byte + start_sample * wav_content.bytes_per_frame, byte_count = (end_sample - start_sample) * wav_content.bytes_per_frame } }, video_cut.destination, function(result)
				if result.discriminator ~= "done" then return callback(result) end
				local cut_file = { file = result.value, start_seconds = start_sample / wav_content.samples_per_second, end_seconds = end_sample / wav_content.samples_per_second } --: is(cut_file, saving.CutVideoFile)
				callback(results.success_with_data_losses(cut_file, no_losses))
			end))
		end)
		return operation_sequence.operation
	end, join = function(files_to_join, callback)
		--: is(files_to_join, saving.VideoFilesToJoin)
		local operation_sequence, ranges, common_format_chunk = results.create_operation_sequence(), {}, nil
		--: is(ranges, List(FileRange))
		--: is(common_format_chunk, Optional(String))
		local function find_next()
			--: returns()
			local file, previous_format_chunk = files_to_join.files[#ranges + 1], common_format_chunk
			if file then
				return find_samples(operation_sequence, file, callback, function(wav_content)
					if previous_format_chunk and previous_format_chunk ~= wav_content.format_chunk then return callback(results.failed(("number %d of these has samples of another kind than those before"):format(#ranges + 1))) end
					common_format_chunk = wav_content.format_chunk
					ranges[#ranges + 1] = { file = file, first_byte = wav_content.first_byte, byte_count = wav_content.sample_count * wav_content.bytes_per_frame }
					find_next()
				end)
			end
			operation_sequence.set_current_operation(copy_ranges(previous_format_chunk or "", ranges, files_to_join.destination, function(result)
				if result.discriminator ~= "done" then return callback(result) end
				callback(results.success_with_data_losses(result.value, no_losses))
			end))
		end
		if #files_to_join.files == 0 then return results.deliver_later(event_loop, callback, results.failed("there's nothing to join")) end
		find_next()
		return operation_sequence.operation
	end }
end

return M
