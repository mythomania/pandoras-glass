-- Reads the duration, frame size, frame rate and codecs from the container of a video or sound file, without a decoder and from a few parts
-- of the file.
-- - Video: Matroska and WebM (RFC 9559), MP4 and QuickTime (ISO/IEC 14496-12).
-- - Sound: MP3, FLAC, Ogg with Vorbis or Opus, and WAV. This reads at most 256 KiB at the start, 64 KiB after a tag and 64 KiB at the end,
-- and 256 KiB more in 32 places for an MP3 with a variable bit rate that doesn't state its duration.
--
-- A WebM that a browser or a screen recorder wrote during recording has no duration in its header. In that case, the duration is the end of
-- the last block of the last cluster, which is searched from the end of the file.
local file_search = require("files.file_search")
local files = require("files.file")
local file_categories = require("files.file_categories")
local search_property = require("search.property")
local results = require("results")

local M = {}

-- Fields are nil if the file doesn't state them. `container_name` is "WebM", "Matroska", "MP4", "QuickTime", "MP3", "FLAC", "Ogg" or "WAV".
-- The size is the displayed size, after the rotation and with the pixel aspect ratio applied. The codecs are those of the first track of
-- each type, with their common names ("H.264").
--: ContainerMetadata = { container_name = String, duration_seconds = Optional(Number), width_px = Optional(Number), height_px = Optional(Number), frames_per_second = Optional(Number), video_codec = Optional(String), audio_codec = Optional(String) }
-- Receives a position, a number of bytes and a callback. The callback receives the bytes, fewer at the end of the file and "" if they can't
-- be read. It may be called immediately.
--: ReadFileBytes = Function({ Number, Number, Function({ String }, {}) }, {})
-- A line for the user.
--: MetadataLine = { label = String, text = String }

-- Sizes in bytes. The tracks of a Matroska file are in the first HEAD_BYTES. Its last cluster is searched in the last TAIL_BYTES, then in
-- the last LONG_TAIL_BYTES. MAX_MOOV_BYTES limits the description of an MP4 file.
local HEAD_BYTES, TAIL_BYTES, LONG_TAIL_BYTES, MAX_MOOV_BYTES = 2 ^ 18, 2 ^ 20, 2 ^ 23, 2 ^ 24
-- The maximum number of top-level boxes that are read in an MP4 file.
local MAX_TOP_LEVEL_BOXES = 64

local floor, max = math.floor, math.max

-- Returns the unsigned integer of `byte_count` bytes at `position`, or nil if they aren't there.
local function read_big_endian(data, position, byte_count)
	--: is(data, String); is(position, Number); is(byte_count, Number)
	--: returns(Optional(Number))
	if position < 1 or position + byte_count - 1 > #data then return nil end
	local value = 0
	for i = position, position + byte_count - 1 do value = value * 256 + (data:byte(i) or 0) end
	return value
end

-- Returns the big-endian IEEE 754 number of 4 or 8 bytes.
local function read_float(data, position, byte_count)
	--: is(data, String); is(position, Number); is(byte_count, Number)
	--: returns(Optional(Number))
	local bits = read_big_endian(data, position, byte_count)
	if not bits or byte_count ~= 4 and byte_count ~= 8 then return nil end
	local exponent_bits, fraction_bits = byte_count == 4 and 8 or 11, byte_count == 4 and 23 or 52
	local sign = bits >= 2 ^ (byte_count * 8 - 1) and -1 or 1
	local unsigned_bits = bits % 2 ^ (byte_count * 8 - 1)
	local exponent, fraction = floor(unsigned_bits / 2 ^ fraction_bits), unsigned_bits % 2 ^ fraction_bits
	local bias = 2 ^ (exponent_bits - 1) - 1
	if exponent == 2 ^ exponent_bits - 1 then return nil end
	if exponent == 0 then return sign * fraction * 2 ^ (1 - bias - fraction_bits) end
	return sign * (1 + fraction / 2 ^ fraction_bits) * 2 ^ (exponent - bias)
end

-- Matroska -----------------------------------------------------------------------------------------------------------------

local SEGMENT, SEEK_HEAD, INFO, TRACKS, CLUSTER, CUES, TAGS, CHAPTERS, ATTACHMENTS = 0x18538067, 0x114D9B74, 0x1549A966, 0x1654AE6B, 0x1F43B675, 0x1C53BB6B, 0x1254C367, 0x1043A770, 0x1941A469
local TOP_LEVEL_IDS = { [SEEK_HEAD] = true, [INFO] = true, [TRACKS] = true, [CLUSTER] = true, [CUES] = true, [TAGS] = true, [CHAPTERS] = true, [ATTACHMENTS] = true } --: is(TOP_LEVEL_IDS, Set(Number))
local CLUSTER_ID = "\31\67\182\117"

local MATROSKA_CODECS = { V_VP8 = "VP8", V_VP9 = "VP9", V_AV1 = "AV1", ["V_MPEG4/ISO/AVC"] = "H.264", ["V_MPEGH/ISO/HEVC"] = "H.265", ["V_MPEG4/ISO/ASP"] = "MPEG-4", V_MPEG2 = "MPEG-2", V_THEORA = "Theora", V_FFV1 = "FFV1", V_MJPEG = "Motion JPEG",
	V_UNCOMPRESSED = "Uncompressed", A_OPUS = "Opus", A_VORBIS = "Vorbis", A_AAC = "AAC", A_FLAC = "FLAC", ["A_MPEG/L3"] = "MP3", ["A_MPEG/L2"] = "MP2", A_AC3 = "AC-3", A_EAC3 = "E-AC-3", A_DTS = "DTS", A_TRUEHD = "TrueHD", A_ALAC = "ALAC",
	["A_PCM/INT/LIT"] = "PCM", ["A_PCM/INT/BIG"] = "PCM", ["A_PCM/FLOAT/IEEE"] = "PCM" } --: is(MATROSKA_CODECS, Map(String, String))

-- Returns the ID, the content size (nil if it extends to the end of its parent) and the content position of an element, or nil if there is
-- none.
local function read_element(data, position)
	--: is(data, String); is(position, Number)
	--: returns(Optional(Number), Optional(Number), Optional(Number))
	local first_byte = data:byte(position)
	if not first_byte or first_byte < 16 then return nil, nil, nil end
	local id_byte_count = first_byte >= 128 and 1 or first_byte >= 64 and 2 or first_byte >= 32 and 3 or 4
	local id, size_first_byte = read_big_endian(data, position, id_byte_count), data:byte(position + id_byte_count)
	if not id or not size_first_byte or size_first_byte == 0 then return nil, nil, nil end
	local size_byte_count, length_marker = 1, 128
	while size_first_byte < length_marker do size_byte_count, length_marker = size_byte_count + 1, length_marker / 2 end
	local size_with_marker = read_big_endian(data, position + id_byte_count, size_byte_count)
	if not size_with_marker then return nil, nil, nil end
	local size = size_with_marker - length_marker * 256 ^ (size_byte_count - 1) --: is(size, Optional(Number))
	if size == 2 ^ (7 * size_byte_count) - 1 then size = nil end
	return id, size, position + id_byte_count + size_byte_count
end

-- Calls the callback with the ID, content position and content size of each element in the range. An incomplete element ends the loop.
local function for_each_element(data, first_position, last_position, callback)
	--: is(data, String); is(first_position, Number); is(last_position, Number); is(callback, Function({ Number, Number, Number }, {}))
	--: returns()
	local position = first_position
	while position <= last_position do
		local id, size, content_position = read_element(data, position)
		if not id or not size or not content_position or content_position + size - 1 > last_position then return end
		callback(id, content_position, size)
		position = content_position + size
	end
end

--: MatroskaTrack = { number = Number, is_video = Boolean, is_audio = Boolean, codec = String, frame_duration_ns = Optional(Number), width = Optional(Number), height = Optional(Number), display_width = Optional(Number), display_height = Optional(Number) }
--: MatroskaHeader = { timestamp_scale_ns = Number, duration_ticks = Optional(Number), tracks = List(MatroskaTrack), first_cluster_ticks = Optional(Number), has_info = Boolean, has_tracks = Boolean, element_positions = Map(Number, Number), segment_data_position = Number, is_webm = Boolean }

local function read_tracks(data, first_position, last_position, matroska_header)
	--: is(data, String); is(first_position, Number); is(last_position, Number); is(matroska_header, MatroskaHeader)
	--: returns()
	matroska_header.has_tracks = true
	for_each_element(data, first_position, last_position, function(id, track_position, track_size)
		if id ~= 0xAE then return end
		local track = { number = 0, is_video = false, is_audio = false, codec = "" } --: is(track, MatroskaTrack)
		for_each_element(data, track_position, track_position + track_size - 1, function(field_id, field_position, field_size)
			if field_id == 0xD7 then track.number = read_big_endian(data, field_position, field_size) or 0
			elseif field_id == 0x83 then
				local track_type = read_big_endian(data, field_position, field_size)
				track.is_video, track.is_audio = track_type == 1, track_type == 2
			elseif field_id == 0x86 then track.codec = data:sub(field_position, field_position + field_size - 1):gsub("%z+$", "")
			elseif field_id == 0x23E383 then track.frame_duration_ns = read_big_endian(data, field_position, field_size)
			elseif field_id == 0xE0 then
				for_each_element(data, field_position, field_position + field_size - 1, function(video_field_id, value_position, value_size)
					local value = read_big_endian(data, value_position, value_size)
					if video_field_id == 0xB0 then track.width = value elseif video_field_id == 0xBA then track.height = value elseif video_field_id == 0x54B0 then track.display_width = value elseif video_field_id == 0x54BA then track.display_height = value end
				end)
			end
		end)
		matroska_header.tracks[#matroska_header.tracks + 1] = track
	end)
end

local function read_info(data, first_position, last_position, matroska_header)
	--: is(data, String); is(first_position, Number); is(last_position, Number); is(matroska_header, MatroskaHeader)
	--: returns()
	matroska_header.has_info = true
	for_each_element(data, first_position, last_position, function(id, position, size)
		if id == 0x2AD7B1 then matroska_header.timestamp_scale_ns = read_big_endian(data, position, size) or matroska_header.timestamp_scale_ns elseif id == 0x4489 then matroska_header.duration_ticks = read_float(data, position, size) end
	end)
end

-- Parses what is before the first cluster. Returns nil if it isn't Matroska.
local function parse_matroska_header(data)
	--: is(data, String)
	--: returns(Optional(MatroskaHeader))
	local id, size, position = read_element(data, 1)
	if id ~= 0x1A45DFA3 or not size or not position then return nil end
	local matroska_header = { timestamp_scale_ns = 1e6, tracks = {}, has_info = false, has_tracks = false, element_positions = {}, segment_data_position = 0, is_webm = false } --: is(matroska_header, MatroskaHeader)
	for_each_element(data, position, position + size - 1, function(field_id, field_position, field_size)
		if field_id == 0x4282 then matroska_header.is_webm = data:sub(field_position, field_position + field_size - 1):gsub("%z+$", "") == "webm" end
	end)
	local segment_id, _, segment_position = read_element(data, position + size)
	if segment_id ~= SEGMENT or not segment_position then return nil end
	matroska_header.segment_data_position = segment_position - 1
	position = segment_position
	while position <= #data do
		local element_id, content_size, content_position = read_element(data, position)
		if not element_id or not content_position then break end
		if element_id == CLUSTER then
			-- A cluster starts with its timestamp.
			local field_id, field_size, field_position = read_element(data, content_position)
			if field_id == 0xE7 and field_size and field_position then matroska_header.first_cluster_ticks = read_big_endian(data, field_position, field_size) end
			break
		end
		if not content_size or content_position + content_size - 1 > #data then break end
		if element_id == INFO then read_info(data, content_position, content_position + content_size - 1, matroska_header)
		elseif element_id == TRACKS then read_tracks(data, content_position, content_position + content_size - 1, matroska_header)
		elseif element_id == SEEK_HEAD then
			for_each_element(data, content_position, content_position + content_size - 1, function(seek_id, seek_position, seek_size)
				if seek_id ~= 0x4DBB then return end
				local target_id, target_offset = nil, nil --: is(target_id, Optional(Number)); is(target_offset, Optional(Number))
				for_each_element(data, seek_position, seek_position + seek_size - 1, function(field_id, field_position, field_size)
					if field_id == 0x53AB then target_id = read_big_endian(data, field_position, field_size) elseif field_id == 0x53AC then target_offset = read_big_endian(data, field_position, field_size) end
				end)
				if target_id and target_offset then matroska_header.element_positions[target_id] = matroska_header.segment_data_position + target_offset end
			end)
		end
		position = content_position + content_size
	end
	return matroska_header
end

-- Returns the end of the last block in the cluster at this position. Returns nil if there is no cluster that extends to the end of `data`
-- or to the next top-level element. `block_ticks_by_track` is the duration of a block of each track.
local function find_cluster_end_ticks(data, cluster_position, block_ticks_by_track)
	--: is(data, String); is(cluster_position, Number); is(block_ticks_by_track, Map(Number, Number))
	--: returns(Optional(Number))
	local id, size, content_position = read_element(data, cluster_position)
	if id ~= CLUSTER or not content_position then return nil end
	local last_position, cluster_ticks, end_ticks = size and content_position + size - 1 or #data, nil, nil --: is(cluster_ticks, Optional(Number)); is(end_ticks, Optional(Number))
	local function add_block(block_position, length_ticks)
		--: is(block_position, Number); is(length_ticks, Optional(Number))
		--: returns()
		local track_number_byte = data:byte(block_position)
		local relative_ticks = read_big_endian(data, block_position + 1, 2)
		if not track_number_byte or track_number_byte < 128 or not relative_ticks or not cluster_ticks then return end
		if relative_ticks >= 32768 then relative_ticks = relative_ticks - 65536 end
		end_ticks = max(end_ticks or 0, cluster_ticks + relative_ticks + (length_ticks or block_ticks_by_track[track_number_byte - 128] or 0))
	end
	local position = content_position
	while position <= last_position and position <= #data do
		local element_id, content_size, element_position = read_element(data, position)
		if not element_id or not element_position then return nil end
		if TOP_LEVEL_IDS[element_id] then break end
		-- A recording that was interrupted ends inside its last block.
		if not content_size then return nil end
		if element_id == 0xE7 then cluster_ticks = read_big_endian(data, element_position, content_size)
		elseif element_id == 0xA3 then add_block(element_position, nil)
		elseif element_id == 0xA0 and element_position + content_size - 1 <= #data then
			local block_position, duration_ticks = nil, nil --: is(block_position, Optional(Number)); is(duration_ticks, Optional(Number))
			for_each_element(data, element_position, element_position + content_size - 1, function(field_id, field_position, field_size)
				if field_id == 0xA1 then block_position = field_position elseif field_id == 0x9B then duration_ticks = read_big_endian(data, field_position, field_size) end
			end)
			if block_position then add_block(block_position, duration_ticks) end
		elseif element_id ~= 0xA0 and element_id ~= 0xAB and element_id ~= 0xA7 and element_id ~= 0x5854 and element_id ~= 0xEC and element_id ~= 0xBF then return nil end
		position = element_position + content_size
	end
	return end_ticks
end

local function find_end_ticks(tail, block_ticks_by_track)
	--: is(tail, String); is(block_ticks_by_track, Map(Number, Number))
	--: returns(Optional(Number))
	local cluster_positions, search_position = {}, 1 --: is(cluster_positions, List(Number))
	while true do
		local cluster_position = tail:find(CLUSTER_ID, search_position, true)
		if not cluster_position then break end
		cluster_positions[#cluster_positions + 1] = cluster_position
		search_position = cluster_position + 1
	end
	-- The bytes of the ID can also occur in encoded data, so the first position counts that reads as a complete cluster.
	for i = #cluster_positions, 1, -1 do
		local end_ticks = find_cluster_end_ticks(tail, cluster_positions[i] or 1, block_ticks_by_track)
		if end_ticks then return end_ticks end
	end
	return nil
end

local function read_matroska(file_size, read_bytes, head_bytes, callback)
	--: is(file_size, Number); is(read_bytes, ReadFileBytes); is(head_bytes, String); is(callback, Function({ Optional(ContainerMetadata) }, {}))
	--: returns()
	local parsed_header = parse_matroska_header(head_bytes)
	if not parsed_header then return callback(nil) end
	local matroska_header = parsed_header
	local function finish(duration_ticks)
		--: is(duration_ticks, Optional(Number))
		--: returns()
		local metadata = { container_name = matroska_header.is_webm and "WebM" or "Matroska" } --: is(metadata, ContainerMetadata)
		if duration_ticks and duration_ticks > 0 then metadata.duration_seconds = duration_ticks * matroska_header.timestamp_scale_ns / 1e9 end
		for _, track in ipairs(matroska_header.tracks) do
			local codec_name = MATROSKA_CODECS[track.codec] or track.codec:gsub("^[VA]_", "")
			if track.is_video and not metadata.video_codec then
				metadata.video_codec = codec_name
				local width_px, height_px = track.width, track.height
				if width_px and height_px and width_px > 0 and height_px > 0 then
					local display_width, display_height = track.display_width or width_px, track.display_height or height_px
					-- The displayed frame has the stored height and the stated aspect ratio.
					metadata.width_px, metadata.height_px = floor(height_px * display_width / max(1, display_height) + 0.5), height_px
				end
				local frame_duration_ns = track.frame_duration_ns
				if frame_duration_ns and frame_duration_ns > 0 then metadata.frames_per_second = 1e9 / frame_duration_ns end
			elseif track.is_audio and not metadata.audio_codec then metadata.audio_codec = codec_name end
		end
		callback(metadata)
	end
	local function find_duration()
		--: returns()
		if matroska_header.duration_ticks then return finish(matroska_header.duration_ticks) end
		local block_ticks_by_track = {} --: is(block_ticks_by_track, Map(Number, Number))
		for _, track in ipairs(matroska_header.tracks) do
			local frame_duration_ns = track.frame_duration_ns
			if frame_duration_ns then block_ticks_by_track[track.number] = frame_duration_ns / matroska_header.timestamp_scale_ns end
		end
		local function search_tail(tail_size, try_again)
			--: is(tail_size, Number); is(try_again, Optional(Function({}, {})))
			--: returns()
			local tail_position = max(0, file_size - tail_size)
			read_bytes(tail_position, file_size - tail_position, function(tail_bytes)
				local end_ticks = find_end_ticks(tail_bytes, block_ticks_by_track)
				if end_ticks then return finish(end_ticks - (matroska_header.first_cluster_ticks or 0)) end
				if try_again and tail_position > 0 then return try_again() end
				finish(nil)
			end)
		end
		search_tail(TAIL_BYTES, function() search_tail(LONG_TAIL_BYTES, nil) end)
	end
	-- Files that were written in one go can have these elements after the clusters.
	local function read_missing_element(id, parse_element, on_finished)
		--: is(id, Number); is(parse_element, Function({ String, Number, Number, MatroskaHeader }, {})); is(on_finished, Function({}, {}))
		--: returns()
		local element_position = matroska_header.element_positions[id]
		if not element_position or element_position >= file_size then return on_finished() end
		read_bytes(element_position, math.min(HEAD_BYTES, file_size - element_position), function(element_bytes)
			local found_id, content_size, content_position = read_element(element_bytes, 1)
			if found_id == id and content_size and content_position and content_position + content_size - 1 <= #element_bytes then parse_element(element_bytes, content_position, content_position + content_size - 1, matroska_header) end
			on_finished()
		end)
	end
	local function read_missing_tracks()
		--: returns()
		if matroska_header.has_tracks then find_duration() else read_missing_element(TRACKS, read_tracks, find_duration) end
	end
	if matroska_header.has_info then read_missing_tracks() else read_missing_element(INFO, read_info, read_missing_tracks) end
end

-- MP4 ----------------------------------------------------------------------------------------------------------------------

local MP4_CODECS = { avc1 = "H.264", avc3 = "H.264", hvc1 = "H.265", hev1 = "H.265", av01 = "AV1", vp09 = "VP9", vp08 = "VP8", mp4v = "MPEG-4", jpeg = "Motion JPEG", mjpa = "Motion JPEG", apch = "ProRes", apcn = "ProRes", apcs = "ProRes",
	apco = "ProRes", ap4h = "ProRes", ap4x = "ProRes", mp4a = "AAC", Opus = "Opus", ["ac-3"] = "AC-3", ["ec-3"] = "E-AC-3", alac = "ALAC", fLaC = "FLAC", [".mp3"] = "MP3", sowt = "PCM", twos = "PCM", lpcm = "PCM", ipcm = "PCM", fpcm = "PCM" } --: is(MP4_CODECS, Map(String, String))
local TOP_LEVEL_BOX_TYPES = { ftyp = true, moov = true, mdat = true, free = true, skip = true, wide = true, pnot = true, styp = true } --: is(TOP_LEVEL_BOX_TYPES, Set(String))

-- Calls the callback with the type, first position and last position of the content of each box in the range.
local function for_each_box(data, first_position, last_position, callback)
	--: is(data, String); is(first_position, Number); is(last_position, Number); is(callback, Function({ String, Number, Number }, {}))
	--: returns()
	local position = first_position
	while position + 7 <= last_position do
		local box_size, header_size = read_big_endian(data, position, 4) or 0, 8
		if box_size == 1 then box_size, header_size = read_big_endian(data, position + 8, 8) or 0, 16 elseif box_size == 0 then box_size = last_position - position + 1 end
		if box_size < header_size or position + box_size - 1 > last_position then return end
		callback(data:sub(position + 4, position + 7), position + header_size, position + box_size - 1)
		position = position + box_size
	end
end

-- Reads an mvhd or mdhd box whose content starts at this position.
local function read_time_scale_and_duration(data, position)
	--: is(data, String); is(position, Number)
	--: returns(Optional(Number), Optional(Number))
	if data:byte(position) == 1 then return read_big_endian(data, position + 20, 4), read_big_endian(data, position + 24, 8) end
	local duration = read_big_endian(data, position + 16, 4)
	-- If all bits are set, the duration is unknown.
	if duration == 2 ^ 32 - 1 then duration = nil end
	return read_big_endian(data, position + 12, 4), duration
end

local function parse_moov(moov_bytes, is_quicktime)
	--: is(moov_bytes, String); is(is_quicktime, Boolean)
	--: returns(ContainerMetadata)
	local metadata = { container_name = is_quicktime and "QuickTime" or "MP4" } --: is(metadata, ContainerMetadata)
	-- `movie_time_scale` is in ticks per second. It applies to the duration of the fragments.
	local longest_track_seconds, movie_time_scale, fragments_duration = nil, nil, nil --: is(longest_track_seconds, Optional(Number)); is(movie_time_scale, Optional(Number)); is(fragments_duration, Optional(Number))
	for_each_box(moov_bytes, 1, #moov_bytes, function(box_type, position, last_position)
		if box_type == "mvhd" then
			local time_scale, duration = read_time_scale_and_duration(moov_bytes, position)
			movie_time_scale = time_scale
			if time_scale and time_scale > 0 and duration and duration > 0 then metadata.duration_seconds = duration / time_scale end
		elseif box_type == "mvex" then
			for_each_box(moov_bytes, position, last_position, function(child_type, child_position)
				if child_type ~= "mehd" then return end
				local duration = moov_bytes:byte(child_position) == 1 and read_big_endian(moov_bytes, child_position + 4, 8) or read_big_endian(moov_bytes, child_position + 4, 4)
				if duration and duration > 0 then fragments_duration = duration end
			end)
		elseif box_type == "trak" then
			local width_px, height_px, is_rotated_by_quarter, handler_type, codec, track_seconds, sample_count = nil, nil, false, "", nil, nil, 0
			--: is(width_px, Optional(Number)); is(height_px, Optional(Number)); is(codec, Optional(String)); is(track_seconds, Optional(Number))
			for_each_box(moov_bytes, position, last_position, function(child_type, child_position, child_end)
				if child_type == "tkhd" then
					local version_1_offset = moov_bytes:byte(child_position) == 1 and 12 or 0
					-- If the first number of the matrix is 0, the video is rotated by 90 or 270 degrees.
					is_rotated_by_quarter = read_big_endian(moov_bytes, child_position + 40 + version_1_offset, 4) == 0
					width_px, height_px = (read_big_endian(moov_bytes, child_position + 76 + version_1_offset, 4) or 0) / 65536, (read_big_endian(moov_bytes, child_position + 80 + version_1_offset, 4) or 0) / 65536
				elseif child_type == "mdia" then
					for_each_box(moov_bytes, child_position, child_end, function(media_box_type, media_box_position, media_box_end)
						if media_box_type == "mdhd" then
							local time_scale, duration = read_time_scale_and_duration(moov_bytes, media_box_position)
							if time_scale and time_scale > 0 and duration and duration > 0 then track_seconds = duration / time_scale end
						elseif media_box_type == "hdlr" then handler_type = moov_bytes:sub(media_box_position + 8, media_box_position + 11)
						elseif media_box_type == "minf" then
							for_each_box(moov_bytes, media_box_position, media_box_end, function(information_box_type, information_box_position, information_box_end)
								if information_box_type ~= "stbl" then return end
								for_each_box(moov_bytes, information_box_position, information_box_end, function(table_type, table_position, table_end)
									if table_type == "stsd" and table_position + 15 <= table_end then
										local sample_format = moov_bytes:sub(table_position + 12, table_position + 15)
										codec = MP4_CODECS[sample_format] or sample_format:gsub("%s+$", "")
									elseif table_type == "stts" then
										for i = 0, (read_big_endian(moov_bytes, table_position + 4, 4) or 0) - 1 do
											local count = read_big_endian(moov_bytes, table_position + 8 + i * 8, 4)
											if not count then break end
											sample_count = sample_count + count
										end
									end
								end)
							end)
						end
					end)
				end
			end)
			if track_seconds then longest_track_seconds = max(longest_track_seconds or 0, track_seconds) end
			if handler_type == "vide" and not metadata.video_codec then
				metadata.video_codec = codec
				local display_width, display_height = width_px, height_px
				if display_width and display_height and display_width > 0 and display_height > 0 then
					if is_rotated_by_quarter then display_width, display_height = display_height, display_width end
					metadata.width_px, metadata.height_px = floor(display_width + 0.5), floor(display_height + 0.5)
				end
				if track_seconds and sample_count > 1 then metadata.frames_per_second = sample_count / track_seconds end
			elseif handler_type == "soun" and not metadata.audio_codec then metadata.audio_codec = codec end
		end
	end)
	metadata.duration_seconds = metadata.duration_seconds or fragments_duration and movie_time_scale and movie_time_scale > 0 and fragments_duration / movie_time_scale or longest_track_seconds
	return metadata
end

local function read_mp4(file_size, read_bytes, head_bytes, callback)
	--: is(file_size, Number); is(read_bytes, ReadFileBytes); is(head_bytes, String); is(callback, Function({ Optional(ContainerMetadata) }, {}))
	--: returns()
	local is_quicktime = head_bytes:sub(5, 8) ~= "ftyp" or head_bytes:sub(9, 12) == "qt  "
	local box_count = 0
	local function read_next(position)
		--: is(position, Number)
		--: returns()
		box_count = box_count + 1
		if position + 8 > file_size or box_count > MAX_TOP_LEVEL_BOXES then return callback(nil) end
		read_bytes(position, 16, function(header_bytes)
			local box_size, header_size = read_big_endian(header_bytes, 1, 4) or 0, 8
			if box_size == 1 then box_size, header_size = read_big_endian(header_bytes, 9, 8) or 0, 16 elseif box_size == 0 then box_size = file_size - position end
			if box_size < header_size then return callback(nil) end
			if header_bytes:sub(5, 8) ~= "moov" then return read_next(position + box_size) end
			if box_size - header_size > MAX_MOOV_BYTES then return callback(nil) end
			read_bytes(position + header_size, box_size - header_size, function(moov_bytes)
				if #moov_bytes < box_size - header_size then return callback(nil) end
				callback(parse_moov(moov_bytes, is_quicktime))
			end)
		end)
	end
	read_next(0)
end

-- Sound alone ----------------------------------------------------------------------------------------------------------------

-- Sizes in bytes. SOUND_HEAD_BYTES are read at the start of the sound, after a tag. The last page of an Ogg file is searched in the last
-- OGG_TAIL_BYTES. MAX_WAV_CHUNKS limits the chunks of a WAV file.
local SOUND_HEAD_BYTES, OGG_TAIL_BYTES, MAX_WAV_CHUNKS = 2 ^ 16, 2 ^ 16, 64
-- These apply to an MP3 file that doesn't state its duration. PROBE_BYTES are read at each probe and contain a few frames (a frame has at
-- most 1441 bytes). BIT_RATE_PROBES probes check whether the bit rate changes. If it does, MAX_DURATION_PROBES probes measure the duration.
local PROBE_BYTES, BIT_RATE_PROBES, MAX_DURATION_PROBES = 2 ^ 13, 3, 32

-- Returns the unsigned integer of `byte_count` bytes at `position`, or nil if they aren't there.
local function read_little_endian(data, position, byte_count)
	--: is(data, String); is(position, Number); is(byte_count, Number)
	--: returns(Optional(Number))
	if position < 1 or position + byte_count - 1 > #data then return nil end
	local value = 0
	for i = position + byte_count - 1, position, -1 do value = value * 256 + (data:byte(i) or 0) end
	return value
end

-- Returns the size of the ID3v2 tag at the start of `data`, or 0 (id3.org, "ID3v2 header" of ID3v2.4).
local function get_id3_tag_size(data)
	--: is(data, String)
	--: returns(Number)
	if data:sub(1, 3) ~= "ID3" or #data < 10 then return 0 end
	local tag_size = 0
	for i = 7, 10 do
		local size_byte = data:byte(i) or 128
		if size_byte >= 128 then return 0 end
		tag_size = tag_size * 128 + size_byte
	end
	local has_footer = floor((data:byte(6) or 0) / 16) % 2 == 1
	return 10 + tag_size + (has_footer and 10 or 0)
end

-- FLAC (RFC 9639) starts with the STREAMINFO block, which has the sample rate and the number of samples.
local function parse_flac(data)
	--: is(data, String)
	--: returns(Optional(ContainerMetadata))
	local block_type, rate_high, rate_low, mixed_byte, sample_count_low = data:byte(5), read_big_endian(data, 19, 2), data:byte(21), data:byte(22), read_big_endian(data, 23, 4)
	if data:sub(1, 4) ~= "fLaC" or not block_type or block_type % 128 ~= 0 or not rate_high or not rate_low or not mixed_byte or not sample_count_low then return nil end
	local metadata = { container_name = "FLAC", audio_codec = "FLAC" } --: is(metadata, ContainerMetadata)
	local samples_per_second, sample_count = rate_high * 16 + floor(rate_low / 16), mixed_byte % 16 * 2 ^ 32 + sample_count_low
	-- 0 means that the encoder didn't know the number of samples.
	if samples_per_second > 0 and sample_count > 0 then metadata.duration_seconds = sample_count / samples_per_second end
	return metadata
end

-- The duration of a WAV file is the size of the "data" chunk divided by the bytes per second in the "fmt " chunk. RF64, the variant for
-- more than 4 GB, isn't supported.
local function read_wav(file_size, read_bytes, callback)
	--: is(file_size, Number); is(read_bytes, ReadFileBytes); is(callback, Function({ Optional(ContainerMetadata) }, {}))
	--: returns()
	local bytes_per_second, format_code, chunk_count = nil, nil, 0 --: is(bytes_per_second, Optional(Number)); is(format_code, Optional(Number))
	local function read_next(position)
		--: is(position, Number)
		--: returns()
		chunk_count = chunk_count + 1
		if position + 8 > file_size or chunk_count > MAX_WAV_CHUNKS then return callback(nil) end
		read_bytes(position, 24, function(header_bytes)
			local chunk_id, chunk_size = header_bytes:sub(1, 4), read_little_endian(header_bytes, 5, 4)
			if not chunk_size then return callback(nil) end
			if chunk_id == "fmt " then format_code, bytes_per_second = read_little_endian(header_bytes, 9, 2), read_little_endian(header_bytes, 17, 4)
			elseif chunk_id == "data" then
				-- 1 is integer PCM, 3 is floating point. 0xFFFE means that the format follows later, and it's nearly always one of these
				-- two.
				local metadata = { container_name = "WAV", audio_codec = (format_code == 1 or format_code == 3 or format_code == 0xFFFE) and "PCM" or nil } --: is(metadata, ContainerMetadata)
				-- If a recorder was interrupted, the size is 0 or has all bits set. In that case, the sound is the rest of the file.
				if chunk_size == 0 or position + 8 + chunk_size > file_size then chunk_size = file_size - position - 8 end
				if bytes_per_second and bytes_per_second > 0 then metadata.duration_seconds = chunk_size / bytes_per_second end
				return callback(metadata)
			end
			read_next(position + 8 + chunk_size + chunk_size % 2)
		end)
	end
	read_next(12)
end

-- The first page of an Ogg file (RFC 3533) states the codec, Vorbis or Opus (RFC 7845), and the sample rate. The last page of the same
-- stream states the number of samples up to its end. If a file has several streams in sequence, such as a recording of internet radio, the
-- last page belongs to another stream and the duration stays unknown.
local function read_ogg(file_size, read_bytes, head_bytes, callback)
	--: is(file_size, Number); is(read_bytes, ReadFileBytes); is(head_bytes, String); is(callback, Function({ Optional(ContainerMetadata) }, {}))
	--: returns()
	local segment_count, stream_serial_number = head_bytes:byte(27), head_bytes:sub(15, 18)
	if not segment_count then return callback(nil) end
	local first_packet = head_bytes:sub(28 + segment_count, 28 + segment_count + 31)
	local metadata, found_samples_per_second, skipped_samples = { container_name = "Ogg" }, nil, 0 --: is(metadata, ContainerMetadata); is(found_samples_per_second, Optional(Number)); is(skipped_samples, Number)
	if first_packet:sub(1, 7) == "\1vorbis" then metadata.audio_codec, found_samples_per_second = "Vorbis", read_little_endian(first_packet, 13, 4)
	-- Opus positions are always counted at 48 kHz, and the first samples aren't played.
	elseif first_packet:sub(1, 8) == "OpusHead" then metadata.audio_codec, found_samples_per_second, skipped_samples = "Opus", 48000, read_little_endian(first_packet, 11, 2) or 0
	else return callback(nil) end
	local samples_per_second = found_samples_per_second
	if not samples_per_second or samples_per_second <= 0 then return callback(metadata) end
	local tail_position = max(0, file_size - OGG_TAIL_BYTES)
	read_bytes(tail_position, file_size - tail_position, function(tail_bytes)
		local search_position, last_sample_position = 1, nil --: is(last_sample_position, Optional(Number))
		while true do
			local page_position = tail_bytes:find("OggS", search_position, true)
			if not page_position then break end
			local sample_position = read_little_endian(tail_bytes, page_position + 6, 8)
			-- If all bits are set, no packet ends on this page.
			if sample_position and tail_bytes:sub(page_position + 14, page_position + 17) == stream_serial_number and tail_bytes:sub(page_position + 6, page_position + 13) ~= ("\255"):rep(8) then last_sample_position = sample_position end
			search_position = page_position + 4
		end
		if last_sample_position and last_sample_position > skipped_samples then metadata.duration_seconds = (last_sample_position - skipped_samples) / samples_per_second end
		callback(metadata)
	end)
end

-- Kilobits per second by the index in the header of an MP3 frame (ISO/IEC 11172-3 and 13818-3): MPEG-1 layers 1, 2 and 3, MPEG-2 and 2.5
-- layer 1, and MPEG-2 and 2.5 layers 2 and 3.
local KILOBITS_PER_SECOND = { { 32, 64, 96, 128, 160, 192, 224, 256, 288, 320, 352, 384, 416, 448 }, { 32, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 384 }, { 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320 },
	{ 32, 48, 56, 64, 80, 96, 112, 128, 144, 160, 176, 192, 224, 256 }, { 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160 } } --: is(KILOBITS_PER_SECOND, List(List(Number)))
local SAMPLE_RATES = { 44100, 48000, 32000 } --: is(SAMPLE_RATES, List(Number))
-- `xing_header_offset` is where a Xing header would be, counted from the first byte of the frame (0-based).
--: Mp3Frame = {
--:   byte_count = Number,
--:   sample_count = Number,
--:   samples_per_second = Number,
--:   layer = Number,
--:   kilobits_per_second = Number,
--:   xing_header_offset = Number,
--: }

-- Returns the frame whose header is at this position, or nil if there is none.
local function parse_mp3_header(data, position)
	--: is(data, String); is(position, Number)
	--: returns(Optional(Mp3Frame))
	local first_byte, second_byte, third_byte, fourth_byte = data:byte(position), data:byte(position + 1), data:byte(position + 2), data:byte(position + 3)
	if not first_byte or not second_byte or not third_byte or not fourth_byte or first_byte ~= 255 or second_byte < 224 then return nil end
	-- 3 is MPEG-1, 2 is MPEG-2, 0 is MPEG-2.5.
	local version, layer = floor(second_byte / 8) % 4, 4 - floor(second_byte / 2) % 4
	local bit_index, sample_rate_index, padding = floor(third_byte / 16), floor(third_byte / 4) % 4, floor(third_byte / 2) % 2
	if version == 1 or layer == 4 or bit_index == 0 or bit_index == 15 or sample_rate_index == 3 then return nil end
	local is_mpeg_1 = version == 3
	local kilobits_per_second = (KILOBITS_PER_SECOND[is_mpeg_1 and layer or layer == 1 and 4 or 5] or {})[bit_index]
	local samples_per_second = (SAMPLE_RATES[sample_rate_index + 1] or 0) / (is_mpeg_1 and 1 or version == 2 and 2 or 4)
	if not kilobits_per_second or samples_per_second <= 0 then return nil end
	local sample_count = layer == 1 and 384 or (layer == 2 or is_mpeg_1) and 1152 or 576
	local byte_count = layer == 1 and (floor(12000 * kilobits_per_second / samples_per_second) + padding) * 4 or floor(sample_count / 8 * 1000 * kilobits_per_second / samples_per_second) + padding
	local is_mono = floor(fourth_byte / 64) == 3
	local mp3_frame = { byte_count = byte_count, sample_count = sample_count, samples_per_second = samples_per_second, layer = layer, kilobits_per_second = kilobits_per_second, xing_header_offset = 4 + (is_mpeg_1 and (is_mono and 17 or 32) or is_mono and 9 or 17) } --: is(mp3_frame, Mp3Frame)
	return mp3_frame
end

-- Measures the frames that follow each other, starting at the first position with three in a row whose first one matches `reference_frame`.
-- A header only has 4 bytes, which can also occur in encoded data. Returns the bytes, the seconds, and the bit rate in kbit/s if it's the
-- same for all, or 0. Returns zeros if there are no frames.
local function measure_consecutive_frames(data, reference_frame)
	--: is(data, String); is(reference_frame, Mp3Frame)
	--: returns(Number, Number, Number)
	local position = data:find("\255", 1, true)
	while position and position + 3 <= #data do
		local first_frame = parse_mp3_header(data, position)
		local second_frame = first_frame and first_frame.samples_per_second == reference_frame.samples_per_second and first_frame.layer == reference_frame.layer and parse_mp3_header(data, position + first_frame.byte_count)
		if first_frame and second_frame and parse_mp3_header(data, position + first_frame.byte_count + second_frame.byte_count) then break end
		position = data:find("\255", position + 1, true)
	end
	local byte_count, duration_seconds, common_kilobits = 0, 0, nil --: is(common_kilobits, Optional(Number))
	while position do
		local mp3_frame = parse_mp3_header(data, position)
		if not mp3_frame or position + mp3_frame.byte_count - 1 > #data then break end
		if common_kilobits and common_kilobits ~= mp3_frame.kilobits_per_second then common_kilobits = 0 end
		byte_count, duration_seconds, position, common_kilobits = byte_count + mp3_frame.byte_count, duration_seconds + mp3_frame.sample_count / mp3_frame.samples_per_second, position + mp3_frame.byte_count, common_kilobits or mp3_frame.kilobits_per_second
	end
	return byte_count, duration_seconds, common_kilobits or 0
end

-- `part_position` is where `part_bytes` are in the file. The duration comes from the number of frames in a Xing, Info or VBRI header, which
-- is exact.
-- Most files with a constant bit rate have no such header. If the frames in `part_bytes` and at BIT_RATE_PROBES other positions have the
-- same bit rate, the duration is the file size divided by that rate, exact to one frame.
-- Otherwise the file is divided into MAX_DURATION_PROBES spans of equal size. The bit rate of a span is measured in its first PROBE_BYTES.
-- This reads 256 KiB for any file size. The result is as inaccurate as those frames differ from the rest of their span.
local function read_mp3(file_size, read_bytes, part_position, part_bytes, callback)
	--: is(file_size, Number); is(read_bytes, ReadFileBytes); is(part_position, Number); is(part_bytes, String); is(callback, Function({ Optional(ContainerMetadata) }, {}))
	--: returns()
	local position, found_frame = 1, nil --: is(found_frame, Optional(Mp3Frame))
	while position + 3 <= #part_bytes do
		local candidate_frame = parse_mp3_header(part_bytes, position)
		-- Encoded data can look like a header, so the next header has to follow where this frame ends, unless the file ends there.
		if candidate_frame and (parse_mp3_header(part_bytes, position + candidate_frame.byte_count) or part_position + position - 1 + candidate_frame.byte_count >= file_size) then found_frame = candidate_frame break end
		position = part_bytes:find("\255", position + 1, true) or #part_bytes
	end
	local first_frame = found_frame
	if not first_frame then return callback(nil) end
	local metadata = { container_name = "MP3", audio_codec = first_frame.layer == 3 and "MP3" or first_frame.layer == 2 and "MP2" or "MP1" } --: is(metadata, ContainerMetadata)
	local tag_position = position + first_frame.xing_header_offset
	local tag_name, frame_count = part_bytes:sub(tag_position, tag_position + 3), nil --: is(frame_count, Optional(Number))
	if (tag_name == "Xing" or tag_name == "Info") and (read_big_endian(part_bytes, tag_position + 4, 4) or 0) % 2 == 1 then frame_count = read_big_endian(part_bytes, tag_position + 8, 4)
	elseif part_bytes:sub(position + 36, position + 39) == "VBRI" then frame_count = read_big_endian(part_bytes, position + 50, 4) end
	if frame_count and frame_count > 0 then
		metadata.duration_seconds = frame_count * first_frame.sample_count / first_frame.samples_per_second
		return callback(metadata)
	end
	local sound_position = part_position + position - 1
	read_bytes(max(0, file_size - 128), 128, function(tail_bytes)
		-- The last 128 bytes are an ID3v1 tag.
		local sound_size = file_size - sound_position - (tail_bytes:sub(1, 3) == "TAG" and 128 or 0)
		if sound_size <= 0 then return callback(metadata) end
		local measured_bytes, measured_seconds, common_kilobits = measure_consecutive_frames(part_bytes:sub(position), first_frame)
		if measured_bytes == 0 then measured_bytes, measured_seconds, common_kilobits = first_frame.byte_count, first_frame.sample_count / first_frame.samples_per_second, first_frame.kilobits_per_second end
		local function estimate_from_probes()
			local probe_count = max(1, math.min(MAX_DURATION_PROBES, floor(sound_size / PROBE_BYTES)))
			local span_bytes, seconds_per_byte_sum, counted_probes = sound_size / probe_count, 0, 0
			local function read_probe(probe_number)
				--: is(probe_number, Number)
				--: returns()
				if probe_number > probe_count then
					-- A span without frames, such as a tag in the middle of the file, counts as the average of the others.
					metadata.duration_seconds = counted_probes > 0 and sound_size * seconds_per_byte_sum / counted_probes or sound_size * measured_seconds / measured_bytes
					return callback(metadata)
				end
				read_bytes(sound_position + floor((probe_number - 1) * span_bytes), PROBE_BYTES, function(probe_bytes)
					local frames_size, frames_seconds = measure_consecutive_frames(probe_bytes, first_frame)
					if frames_size > 0 then seconds_per_byte_sum, counted_probes = seconds_per_byte_sum + frames_seconds / frames_size, counted_probes + 1 end
					read_probe(probe_number + 1)
				end)
			end
			read_probe(1)
		end
		local function check_bit_rate(probe_number)
			--: is(probe_number, Number)
			--: returns()
			if common_kilobits == 0 then return estimate_from_probes() end
			if probe_number > BIT_RATE_PROBES then
				metadata.duration_seconds = sound_size * measured_seconds / measured_bytes
				return callback(metadata)
			end
			read_bytes(sound_position + floor(sound_size * probe_number / (BIT_RATE_PROBES + 1)), PROBE_BYTES, function(probe_bytes)
				local frames_size, _, probe_kilobits = measure_consecutive_frames(probe_bytes, first_frame)
				if frames_size > 0 and probe_kilobits ~= common_kilobits then common_kilobits = 0 end
				check_bit_rate(probe_number + 1)
			end)
		end
		check_bit_rate(1)
	end)
end

-- Reads a file that starts with an ID3v2 tag, which can contain an image of any size. The sound follows after the tag.
local function read_id3_tagged(file_size, read_bytes, head_bytes, callback)
	--: is(file_size, Number); is(read_bytes, ReadFileBytes); is(head_bytes, String); is(callback, Function({ Optional(ContainerMetadata) }, {}))
	--: returns()
	local tag_size = get_id3_tag_size(head_bytes)
	if tag_size == 0 or tag_size >= file_size then return callback(nil) end
	read_bytes(tag_size, math.min(SOUND_HEAD_BYTES, file_size - tag_size), function(part_bytes)
		if part_bytes:sub(1, 4) == "fLaC" then return callback(parse_flac(part_bytes)) end
		read_mp3(file_size, read_bytes, tag_size, part_bytes, callback)
	end)
end

-- All formats --------------------------------------------------------------------------------------------------------------------

-- Reads the metadata. The callback receives nil if the format isn't supported or the file is damaged.
function M.read_metadata(file_size, read_bytes, callback)
	--: is(file_size, Number); is(read_bytes, ReadFileBytes); is(callback, Function({ Optional(ContainerMetadata) }, {}))
	--: returns()
	if file_size < 16 then return callback(nil) end
	read_bytes(0, math.min(file_size, HEAD_BYTES), function(head_bytes)
		if head_bytes:sub(1, 4) == "\26\69\223\163" then return read_matroska(file_size, read_bytes, head_bytes, callback) end
		if TOP_LEVEL_BOX_TYPES[head_bytes:sub(5, 8)] then return read_mp4(file_size, read_bytes, head_bytes, callback) end
		if head_bytes:sub(1, 4) == "fLaC" then return callback(parse_flac(head_bytes)) end
		if head_bytes:sub(1, 4) == "RIFF" and head_bytes:sub(9, 12) == "WAVE" then return read_wav(file_size, read_bytes, callback) end
		if head_bytes:sub(1, 4) == "OggS" then return read_ogg(file_size, read_bytes, head_bytes, callback) end
		if head_bytes:sub(1, 3) == "ID3" then return read_id3_tagged(file_size, read_bytes, head_bytes, callback) end
		if head_bytes:byte(1) == 255 then return read_mp3(file_size, read_bytes, 0, head_bytes:sub(1, SOUND_HEAD_BYTES), callback) end
		callback(nil)
	end)
end

-- Returns the metadata of a complete file, or nil.
function M.metadata_from_bytes(bytes)
	--: is(bytes, String)
	--: returns(Optional(ContainerMetadata))
	local metadata = nil --: is(metadata, Optional(ContainerMetadata))
	M.read_metadata(#bytes, function(position, byte_count, return_bytes) return_bytes(bytes:sub(position + 1, position + byte_count)) end, function(found_metadata) metadata = found_metadata end)
	return metadata
end

-- Reads the metadata of an open file. The callback receives nil for an unsupported format. A failure to read is passed on.
function M.read_file_metadata(file, callback)
	--: is(file, files.File); is(callback, results.ResultCallback(Optional(ContainerMetadata)))
	--: returns(results.Operation)
	local operation_sequence, file_size, is_over = results.create_operation_sequence(), file.size_bytes, false
	if not file_size then
		callback(results.success(nil))
		return operation_sequence.operation
	end
	M.read_metadata(file_size, function(position, byte_count, return_bytes)
		if is_over then return end
		operation_sequence.set_current_operation(file.read_part({ from_byte = position, byte_count = byte_count }, function(part_result)
			if part_result.discriminator == "done" then return return_bytes(part_result.value) end
			is_over = true
			if part_result.discriminator == "failed" then return callback(results.success(nil)) end
			callback(part_result)
		end))
	end, function(metadata) if not is_over then callback(results.success(metadata)) end end)
	return operation_sequence.operation
end

-- Returns the average bit rate of the whole file, or nil without a duration.
function M.calculate_bits_per_second(metadata, file_size)
	--: is(metadata, ContainerMetadata); is(file_size, Optional(Number))
	--: returns(Optional(Number))
	local duration_seconds = metadata.duration_seconds
	return file_size and duration_seconds and duration_seconds > 0 and file_size * 8 / duration_seconds or nil
end

-- Returns the properties by which files can be searched (search.property).
function M.list_search_properties(metadata, file_size)
	--: is(metadata, ContainerMetadata); is(file_size, Optional(Number))
	--: returns(List(search_property.Property))
	local properties = {} --: is(properties, List(search_property.Property))
	local function add_number(name, value)
		--: is(name, String); is(value, Optional(Number))
		--: returns()
		if value then properties[#properties + 1] = { discriminator = "number", name = name, number = value } end
	end
	local function add_text(name, value)
		--: is(name, String); is(value, Optional(String))
		--: returns()
		if value then properties[#properties + 1] = { discriminator = "text", name = name, text = value } end
	end
	add_number("length_seconds", metadata.duration_seconds)
	add_number("width_px", metadata.width_px)
	add_number("height_px", metadata.height_px)
	add_number("frames_per_second", metadata.frames_per_second)
	add_number("bit_rate_bits_per_second", M.calculate_bits_per_second(metadata, file_size))
	add_text("video_codec", metadata.video_codec)
	add_text("audio_codec", metadata.audio_codec)
	return properties
end

-- Returns a reader for files.file_search. It reads the properties of files whose names are those of video or sound files, and `fallback`
-- reads the others.
function M.create_property_reader(fallback)
	--: is(fallback, file_search.PropertyReader)
	--: returns(file_search.PropertyReader)
	local function read_properties(file, name, callback)
		--: is(file, files.File); is(name, Optional(String)); is(callback, results.ResultCallback(Optional(List(search_property.Property))))
		local category_id = name and file_categories.category_id_from_file_name(name) or ""
		if category_id ~= "video" and category_id ~= "audio" then return fallback.read_properties(file, name, callback) end
		return M.read_file_metadata(file, function(metadata_result)
			-- If reading fails, the file can still be found by its name.
			if metadata_result.discriminator == "failed" then return callback(results.success(nil)) end
			if metadata_result.discriminator ~= "done" then return callback(metadata_result) end
			local metadata = metadata_result.value
			callback(results.success(metadata and M.list_search_properties(metadata, file.size_bytes) or nil))
		end)
	end
	--: is(read_properties, file_search.ReadPropertiesFunction)
	-- This has to change when `read` returns something else for the same file.
	local property_reader = { reader_version = fallback.reader_version .. ", film 3", read_properties = read_properties } --: is(property_reader, file_search.PropertyReader)
	return property_reader
end

-- Returns "1:02:03" or "2:03".
function M.format_duration(seconds)
	--: is(seconds, Number)
	--: returns(String)
	local whole_seconds = floor(max(0, seconds) + 0.5)
	local hours, minutes = floor(whole_seconds / 3600), floor(whole_seconds / 60) % 60
	if hours > 0 then return ("%d:%02d:%02d"):format(hours, minutes, whole_seconds % 60) end
	return ("%d:%02d"):format(minutes, whole_seconds % 60)
end

-- Returns "29.97", "30" or "23.976".
local function format_rate(frames_per_second)
	--: is(frames_per_second, Number)
	--: returns(String)
	local text = ("%.3f"):format(frames_per_second):gsub("0+$", ""):gsub("%.$", "")
	return text
end

function M.format_bit_rate(bits_per_second)
	--: is(bits_per_second, Number)
	--: returns(String)
	if bits_per_second >= 1e6 then return ("%.1f Mbit/s"):format(bits_per_second / 1e6) end
	return ("%d kbit/s"):format(floor(bits_per_second / 1e3 + 0.5))
end

function M.format_frame_rate(frames_per_second)
	--: is(frames_per_second, Number)
	--: returns(String)
	return format_rate(frames_per_second) .. " fps"
end

-- Returns the known values with labels for the user.
function M.list_metadata_lines(metadata, file_size)
	--: is(metadata, ContainerMetadata); is(file_size, Optional(Number))
	--: returns(List(MetadataLine))
	local metadata_lines = {} --: is(metadata_lines, List(MetadataLine))
	local function add_line(label, text)
		--: is(label, String); is(text, Optional(String))
		--: returns()
		if text then metadata_lines[#metadata_lines + 1] = { label = label, text = text } end
	end
	local duration_seconds, width_px, height_px, frames_per_second, bits_per_second = metadata.duration_seconds, metadata.width_px, metadata.height_px, metadata.frames_per_second, M.calculate_bits_per_second(metadata, file_size)
	add_line("Length", duration_seconds and M.format_duration(duration_seconds) or nil)
	add_line("Dimensions", width_px and height_px and width_px .. " × " .. height_px or nil)
	add_line("Frame rate", frames_per_second and M.format_frame_rate(frames_per_second) or nil)
	add_line("Video codec", metadata.video_codec)
	add_line("Audio codec", metadata.audio_codec)
	add_line("Bit rate", bits_per_second and M.format_bit_rate(bits_per_second) or nil)
	add_line("Container", metadata.container_name)
	return metadata_lines
end

return M
