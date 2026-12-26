-- Metadata in the lowest bits of an image's pixels ("stealth pnginfo"), as an extension of sd-webui and NovelAI write it: column by column, from the top left, either 1 bit in the alpha of each pixel, or 3 bits in red, green and blue.
-- First come 15 bytes that say which of these it is and whether the content is compressed with gzip, then its length in bits as 32 bits, then the content. The highest bit of each byte comes first.
--
--   read(picture, inflate, told): told(hidden, why): hidden is nil if there is nothing. why: what is there can't be read
--   Hidden: text (UTF-8). is_alpha. bits: how many there are, with those before the content
--   size_of(picture) -> width and height as stored in the file, as `clear` counts pixels
--   clear(px, w, h, way, hidden): clears the bits in a whole image (0xAARRGGBB, not premultiplied), w x h as it's seen
local bit = require("bit")
local bytes = require("picture.metadata.bytes")
local finish = require("picture.finish")
local founds = require("picture.metadata.found")
local memories = require("bind.memory")
local pictures = require("picture.picture")

local band, ceil, floor, max, min, rshift = bit.band, math.ceil, math.floor, math.max, math.min, bit.rshift

local M = {}

--: Hidden = { text = String, is_alpha = Boolean, bits = Number }
--: Way = { is_alpha = Boolean, is_packed = Boolean }

local WAYS = {
	stealth_pnginfo = { is_alpha = true, is_packed = false }, stealth_pngcomp = { is_alpha = true, is_packed = true },
	stealth_rgbinfo = { is_alpha = false, is_packed = false }, stealth_rgbcomp = { is_alpha = false, is_packed = true },
} --: is(WAYS, Map(String, Way))
local SIGNATURE = 15
local HEAD_BITS = (SIGNATURE + 4) * 8

local function size_of(picture)
	--: is(picture, pictures.Picture)
	local turned = (picture.way or 1) > 4
	return turned and picture.height or picture.width, turned and picture.width or picture.height
end
--: is_function(size_of, { pictures.Picture }, { Number, Number })
M.size_of = size_of

-- The part of the seen image that these columns of the stored one are in.
local function part_of(picture, columns)
	--: is(picture, pictures.Picture); is(columns, Number)
	local w, h = size_of(picture)
	local first, right, down = finish.spread(picture.way or 1, w, h)
	local last, wide = first + (columns - 1) * right + (h - 1) * down, picture.width
	local x, y, to_x, to_y = first % wide, floor(first / wide), last % wide, floor(last / wide)
	return { x = min(x, to_x), y = min(y, to_y), width = math.abs(to_x - x) + 1, height = math.abs(to_y - y) + 1 }
end
--: is_function(part_of, { pictures.Picture, Number }, { pictures.Part })

-- count bytes from so many bits on, of an image that has the first `columns` columns as they're stored.
local function bytes_at(image, way, columns, high, is_alpha, from, count)
	--: is(image, pictures.Image); is(way, Number); is(columns, Number); is(high, Number); is(is_alpha, Boolean); is(from, Number); is(count, Number)
	local px, out = image.px, {} --: is(out, List(String))
	local first, right, down = finish.spread(way, columns, high)
	for i = 0, count - 1 do
		local value = 0
		for k = from + i * 8, from + i * 8 + 7 do
			local pixel = is_alpha and k or floor(k / 3)
			local v = px:get(first + floor(pixel / high) * right + pixel % high * down)
			value = value * 2 + band(rshift(v, is_alpha and 24 or 16 - k % 3 * 8), 1)
		end
		out[i + 1] = string.char(value)
	end
	return table.concat(out)
end
--: is_function(bytes_at, { pictures.Image, Number, Number, Number, Boolean, Number, Number }, { String })

function M.read(picture, inflate, told)
	--: is(picture, pictures.Picture); is(inflate, bytes.Inflate); is(told, Function({ Optional(Hidden), Optional(String) }, {}))
	local w, h = size_of(picture)
	local stored = picture.way or 1
	local function columns_for(bits, is_alpha)
		--: is(bits, Number); is(is_alpha, Boolean)
		return ceil((is_alpha and bits or ceil(bits / 3)) / h)
	end
	--: is_function(columns_for, { Number, Boolean }, { Number })
	local function read(columns, done)
		--: is(columns, Number); is(done, Function({ pictures.Image }, {}))
		local part = part_of(picture, columns)
		local wanted = { part = part, size = { width = part.width, height = part.height }, is_stored = true } --: is(wanted, pictures.Wanted)
		picture:read(wanted, function(image, why)
			if image then done(image) else told(nil, why or "the image can't be decoded") end
		end)
	end
	local head = min(w, columns_for(HEAD_BITS, true))
	if w * h * 3 < HEAD_BITS then return told(nil, nil) end
	read(head, function(image)
		local way, is_alpha = nil, true --: is(way, Optional(Way))
		for _, one in ipairs({ true, false }) do
			if not way and (not one or picture.has_alpha) and columns_for(HEAD_BITS, one) <= head and (one and w * h or w * h * 3) >= HEAD_BITS then
				local found = WAYS[bytes_at(image, stored, head, h, one, 0, SIGNATURE)]
				if found and found.is_alpha == one then way, is_alpha = found, one end
			end
		end
		if not way then return told(nil, nil) end
		local packed = way.is_packed
		local bits = bytes.number(bytes_at(image, stored, head, h, is_alpha, SIGNATURE * 8, 4), 1, 4, false)
		local all = HEAD_BITS + bits
		if bits % 8 ~= 0 or bits / 8 > founds.MOST_TEXT or all > w * h * (is_alpha and 1 or 3) then return told(nil, "its length can't be right") end
		read(max(1, columns_for(all, is_alpha)), function(whole)
			local text, why = attempt(function()
				local content = bytes_at(whole, stored, columns_for(all, is_alpha), h, is_alpha, HEAD_BITS, bits / 8)
				return bytes.text(packed and inflate(content, founds.MOST_TEXT) or content)
			end)
			told(text and { text = text, is_alpha = is_alpha, bits = all } or nil, why)
		end)
	end)
end
--: is_function(M.read, { pictures.Picture, bytes.Inflate, Function({ Optional(Hidden), Optional(String) }, {}) }, {})

function M.clear(px, w, h, way, hidden)
	--: is(px, memories.UInt32s); is(w, Number); is(h, Number); is(way, Number); is(hidden, Hidden)
	local wide, high = way > 4 and h or w, way > 4 and w or h
	local first, right, down = finish.spread(way, wide, high)
	local count = hidden.is_alpha and wide * high or min(wide * high, ceil(hidden.bits / 3))
	for i = 0, count - 1 do
		local at = first + floor(i / high) * right + i % high * down
		local v = px:get(at)
		if hidden.is_alpha then
			local a = floor(v / 2 ^ 24)
			-- What was opaque or transparent before the bits were written is so again.
			a = a >= 254 and 255 or a <= 1 and 0 or a - a % 2
			px:set(at, a * 2 ^ 24 + v % 2 ^ 24)
		else
			px:set(at, v - v % 2 - (floor(v / 256) % 2) * 256 - (floor(v / 65536) % 2) * 65536)
		end
	end
end
--: is_function(M.clear, { memories.UInt32s, Number, Number, Number, Hidden }, {})

return M
