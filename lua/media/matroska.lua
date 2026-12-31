-- Writes uncompressed images and samples as a Matroska stream (RFC 9559), for programs that read it while it is written.
local M = {}

-- width_px, height_px: nil if there are no images. channels, samples_per_second: nil if there is no sound. bits_per_channel: 8 or 16.
-- frames_per_second: the last image is shown for the duration of one frame. The others are shown until the next one.
--: MatroskaTracks = { width_px = Optional(Number), height_px = Optional(Number), frames_per_second = Optional(Number), bits_per_channel = Number, samples_per_second = Optional(Number), channels = Optional(Number) }

local floor = math.floor
-- Precise enough to tell samples apart.
local TIMESTAMP_UNIT_NS = 1000

local function encode_unsigned_integer(value)
	--: is(value, Number)
	--: returns(String)
	local bytes = "" --: is(bytes, String)
	repeat
		bytes = string.char(value % 256) .. bytes
		value = floor(value / 256)
	until value == 0
	return bytes
end
-- Sizes are always encoded with 8 bytes, the first of which contains the length marker.
local function encode_element(id, content)
	--: is(id, String)
	--: is(content, String)
	--: returns(String)
	local remaining_size, bytes = #content, {}
	--: is(bytes, List(String))
	for i = 7, 1, -1 do
		bytes[i] = string.char(remaining_size % 256)
		remaining_size = floor(remaining_size / 256)
	end
	return id .. "\1" .. table.concat(bytes) .. content
end

-- IEEE 754 binary64, big-endian. Only for positive numbers.
local function encode_double(value)
	--: is(value, Number)
	--: returns(String)
	local fraction, exponent = math.frexp(value)
	local mantissa = (fraction * 2 - 1) * 2 ^ 52
	local sign_and_exponent = (exponent + 1022) * 16 + floor(mantissa / 2 ^ 48)
	local parts = { string.char(floor(sign_and_exponent / 256), sign_and_exponent % 256) } --: is(parts, List(String))
	for i = 5, 0, -1 do parts[#parts + 1] = string.char(floor(mantissa / 256 ^ i) % 256) end
	return table.concat(parts)
end

-- Returns the start of the stream.
function M.encode_header(tracks)
	--: is(tracks, MatroskaTracks)
	--: returns(String)
	local width, height, samples_per_second, channels = tracks.width_px, tracks.height_px, tracks.samples_per_second, tracks.channels
	local track_entries = {} --: is(track_entries, List(String))
	local function add_track(track_number, track_type, codec_id, track_settings)
		--: is(track_number, Number); is(track_type, Number); is(codec_id, String); is(track_settings, String)
		--: returns()
		track_entries[#track_entries + 1] = encode_element("\174", encode_element("\215", encode_unsigned_integer(track_number)) .. encode_element("\115\197", encode_unsigned_integer(track_number)) .. encode_element("\131", encode_unsigned_integer(track_type)) .. encode_element("\156", encode_unsigned_integer(0)) .. encode_element("\134", codec_id) .. track_settings)
	end
	if width and height then add_track(1, 1, "V_UNCOMPRESSED", encode_element("\35\227\131", encode_unsigned_integer(floor(1e9 / (tracks.frames_per_second or 1) + 0.5))) .. encode_element("\224", encode_element("\176", encode_unsigned_integer(width)) .. encode_element("\186", encode_unsigned_integer(height)) .. encode_element("\46\181\36", tracks.bits_per_channel == 16 and "RBA\64" or "RGBA"))) end
	if samples_per_second and channels then add_track(2, 2, "A_PCM/FLOAT/IEEE", encode_element("\225", encode_element("\181", encode_double(samples_per_second)) .. encode_element("\159", encode_unsigned_integer(channels)) .. encode_element("\98\100", encode_unsigned_integer(32)))) end
	return encode_element("\26\69\223\163", encode_element("\66\130", "matroska") .. encode_element("\66\135", encode_unsigned_integer(4)) .. encode_element("\66\133", encode_unsigned_integer(2)))
		-- The segment has an unknown size, because it's written while the media arrives.
		.. "\24\83\128\103\1\255\255\255\255\255\255\255" .. encode_element("\21\73\169\102", encode_element("\42\215\177", encode_unsigned_integer(TIMESTAMP_UNIT_NS))) .. encode_element("\22\84\174\107", table.concat(track_entries))
end

local function encode_block(track_number, at_seconds, bytes)
	--: is(track_number, Number); is(at_seconds, Number); is(bytes, String)
	--: returns(String)
	return encode_element("\31\67\182\117", encode_element("\231", encode_unsigned_integer(floor(at_seconds * 1e9 / TIMESTAMP_UNIT_NS + 0.5))) .. encode_element("\163", string.char(128 + track_number) .. "\0\0\128" .. bytes))
end
-- rgba_bytes: red, green, blue and opacity of each pixel.
function M.encode_image(at_seconds, rgba_bytes)
	--: is(at_seconds, Number); is(rgba_bytes, String)
	--: returns(String)
	return encode_block(1, at_seconds, rgba_bytes)
end
-- sample_bytes: 32-bit floats, interleaved.
function M.encode_samples(at_seconds, sample_bytes)
	--: is(at_seconds, Number); is(sample_bytes, String)
	--: returns(String)
	return encode_block(2, at_seconds, sample_bytes)
end

return M
