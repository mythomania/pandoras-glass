-- Pictures and samples as they come, as a stream of Matroska (RFC 9559), for programs that read it while it is written. Nothing in it is encoded.
--
--   matroska.head({ width_px, height_px, pictures_per_second, bits, samples_per_second, channels }) -> what comes first. width_px or channels: nil if there are no pictures or no sound.
--     bits: 8 or 16 of each color. pictures_per_second: the last picture is seen for one of these; those before it until the next
--   matroska.picture(at_seconds, bytes), matroska.samples(at_seconds, bytes): one after the other. bytes: red, green, blue and opacity of each pixel; samples as floats of 32 bits
local M = {}

--: Tracks = { width_px = Optional(Number), height_px = Optional(Number), pictures_per_second = Optional(Number), bits = Number, samples_per_second = Optional(Number), channels = Optional(Number) }

local floor = math.floor
-- Of the times, in ns: fine enough for each sample to be found again.
local UNIT_NS = 1000

local function whole(value)
	--: is(value, Number)
	local out = "" --: is(out, String)
	repeat
		out = string.char(value % 256) .. out
		value = floor(value / 256)
	until value == 0
	return out
end
--: is_function(whole, { Number }, { String })
-- A size has always 8 bytes here, of which the first says that.
local function element(id, content)
	--: is(id, String)
	--: is(content, String)
	local size, bytes = #content, {}
	--: is(bytes, List(String))
	for i = 7, 1, -1 do
		bytes[i] = string.char(size % 256)
		size = floor(size / 256)
	end
	return id .. "\1" .. table.concat(bytes) .. content
end
--: is_function(element, { String, String }, { String })

-- IEEE 754 with 64 bits, the highest first. Only for what is above 0.
local function double(value)
	--: is(value, Number)
	local fraction, exponent = math.frexp(value)
	local rest = (fraction * 2 - 1) * 2 ^ 52
	local first = (exponent + 1022) * 16 + floor(rest / 2 ^ 48)
	local out = { string.char(floor(first / 256), first % 256) } --: is(out, List(String))
	for i = 5, 0, -1 do out[#out + 1] = string.char(floor(rest / 256 ^ i) % 256) end
	return table.concat(out)
end
--: is_function(double, { Number }, { String })

function M.head(tracks)
	--: is(tracks, Tracks)
	local width, height, rate, channels = tracks.width_px, tracks.height_px, tracks.samples_per_second, tracks.channels
	local entries = {} --: is(entries, List(String))
	local function track(number, kind, codec, more) entries[#entries + 1] = element("\174", element("\215", whole(number)) .. element("\115\197", whole(number)) .. element("\131", whole(kind)) .. element("\156", whole(0)) .. element("\134", codec) .. more) end
	--: is_function(track, { Number, Number, String, String }, {})
	if width and height then track(1, 1, "V_UNCOMPRESSED", element("\35\227\131", whole(floor(1e9 / (tracks.pictures_per_second or 1) + 0.5))) .. element("\224", element("\176", whole(width)) .. element("\186", whole(height)) .. element("\46\181\36", tracks.bits == 16 and "RBA\64" or "RGBA"))) end
	if rate and channels then track(2, 2, "A_PCM/FLOAT/IEEE", element("\225", element("\181", double(rate)) .. element("\159", whole(channels)) .. element("\98\100", whole(32)))) end
	return element("\26\69\223\163", element("\66\130", "matroska") .. element("\66\135", whole(4)) .. element("\66\133", whole(2)))
		-- What it's all in has no size, as nobody knows how much comes.
		.. "\24\83\128\103\1\255\255\255\255\255\255\255" .. element("\21\73\169\102", element("\42\215\177", whole(UNIT_NS))) .. element("\22\84\174\107", table.concat(entries))
end
--: is_function(M.head, { Tracks }, { String })

local function block(number, at_seconds, bytes) return element("\31\67\182\117", element("\231", whole(floor(at_seconds * 1e9 / UNIT_NS + 0.5))) .. element("\163", string.char(128 + number) .. "\0\0\128" .. bytes)) end
--: is_function(block, { Number, Number, String }, { String })
function M.picture(at_seconds, bytes) return block(1, at_seconds, bytes) end
--: is_function(M.picture, { Number, String }, { String })
function M.samples(at_seconds, bytes) return block(2, at_seconds, bytes) end
--: is_function(M.samples, { Number, String }, { String })

return M
