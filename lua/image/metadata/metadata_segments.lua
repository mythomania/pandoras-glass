-- Reads the parts of an image file that contain metadata, without the pixels, which are most of it. For searching, where many files are read.
--
--   in_parts(file, told) -> a Running. told(bytes): a shorter file in the same format, which a Container (metadata.containers) can read, but no decoder. nil: another format, too large, or damaged at the beginning
--     It has the size of the image where the format says it before the pixels (PNG, JPEG, WebP). Previews and data after the image can be missing. A troubled read is told as it is
local files = require("files.file")
local in_jpeg = require("image.metadata.in_jpeg")
local in_png = require("image.metadata.in_png")
local bytes = require("image.metadata.bytes")
local recognizing = require("media.format_detection")
local results = require("results")

-- Bytes. WINDOW: read at once, as most metadata is at the beginning or the end. MOST: of metadata. MOST_WHOLE: other formats have it anywhere, so files up to this size are read whole.
local WINDOW, MOST, MOST_WHOLE = 2 ^ 16, 2 ^ 24, 2 ^ 25
-- How many parts of a file are looked at.
local MOST_PARTS = 5000

--: Need = Function({ Number, Number, Function({ String }, {}) }, {})
--: End = Function({ Optional(String) }, {})

-- The position in `s`, which ends with the file, after the last IDAT; or nil. Compressed data can contain "IDAT" by chance, so the chunks from there on have to lead to IEND.
local function after_pixels(s)
	--: is(s, String)
	--: returns(Optional(Number))
	local last, position = nil, 1 --: is(last, Optional(Number))
	while true do
		local found = s:find("IDAT", position, true) or s:find("fdAT", position, true)
		if not found then return last end
		if found > 4 then
			local all, ends = in_png.chunks(s, found - 4, function() end)
			local final = all[#all]
			if final and final.chunk_type == "IEND" and ends <= #s + 1 then
				last = found - 4
				for _, one in ipairs(all) do if one.chunk_type == "IDAT" or one.chunk_type == "fdAT" then last = one.at + 12 + one.size end end
				return last
			end
		end
		position = found + 1
	end
end

-- Positions are counted from 0 here.

local function png(size, need, finish)
	--: is(size, Number); is(need, Need); is(finish, End)
	--: returns()
	local parts, kept, count, is_tail_tried = { in_png.BEGINS }, 0, 0, false --: is(parts, List(String))
	local function go(at)
		--: is(at, Number)
		--: returns()
		count = count + 1
		if at + 12 > size or count > MOST_PARTS then return finish(table.concat(parts)) end
		return need(at, 8, function(head)
			local length, kind = bytes.number(head, 1, 4, false), head:sub(5, 8)
			if kind == "IEND" then return finish(table.concat(parts)) end
			if kind == "IDAT" or kind == "fdAT" then
				if is_tail_tried or size - at <= 2 * WINDOW then return go(at + 12 + length) end
				is_tail_tried = true
				return need(size - WINDOW, WINDOW, function(tail)
					local from = after_pixels(tail)
					return go(from and size - WINDOW + from - 1 or at + 12 + length)
				end)
			end
			kept = kept + length
			if kept > MOST or at + 12 + length > size then return finish(table.concat(parts)) end
			return need(at, 12 + length, function(chunk)
				parts[#parts + 1] = chunk
				return go(at + 12 + length)
			end)
		end)
	end
	return go(8)
end

local function jpeg(size, need, finish)
	--: is(size, Number); is(need, Need); is(finish, End)
	--: returns()
	local parts, kept, count = { "\255\216" }, 0, 0 --: is(parts, List(String))
	local function done() return finish(table.concat(parts) .. "\255\217") end
	local function go(at)
		--: is(at, Number)
		--: returns()
		count = count + 1
		if at + 4 > size or count > MOST_PARTS then return done() end
		return need(at, 4, function(head)
			local marker, length = head:byte(2) or 0, bytes.number(head, 3, 2, false)
			if head:byte(1) ~= 0xFF then return done() end
			if marker == 0xFF then return go(at + 1) end
			-- SOS, or EOI. All segments with metadata come before the image data.
			if marker == 0xDA or marker == 0xD9 or length < 2 or at + 2 + length > size then return done() end
			-- EXIF and XMP, Photoshop resources with IPTC, comments, and the frame's head, which has the size.
			if marker ~= 0xE1 and marker ~= 0xED and marker ~= 0xFE and not in_jpeg.is_frame(marker) then return go(at + 2 + length) end
			kept = kept + length
			if kept > MOST then return done() end
			return need(at, 2 + length, function(segment)
				parts[#parts + 1] = segment
				return go(at + 2 + length)
			end)
		end)
	end
	return go(2)
end

-- Of the chunks with pixels, how many bytes at their beginning say the size (RFC 9649, 2.5 to 2.7): all of VP8X; of VP8 the frame tag, the start code and both sizes
-- (RFC 6386, 9.1); of VP8L the signature and 4 bytes with both sizes.
local WEBP_SIZED = { VP8X = 10, ["VP8 "] = 10, VP8L = 5 } --: is(WEBP_SIZED, Map(String, Number))

local function webp(size, need, finish)
	--: is(size, Number); is(need, Need); is(finish, End)
	--: returns()
	local parts, kept, count = {}, 0, 0 --: is(parts, List(String))
	local function done()
		local all = table.concat(parts)
		return finish("RIFF" .. bytes.write(#all + 4, 4, true) .. "WEBP" .. all)
	end
	local function go(at)
		--: is(at, Number)
		--: returns()
		count = count + 1
		if at + 8 > size or count > MOST_PARTS then return done() end
		return need(at, 8, function(head)
			local kind, length = head:sub(1, 4), bytes.number(head, 5, 4, true)
			local whole = 8 + length + length % 2
			local sized = WEBP_SIZED[kind]
			if sized then
				-- A chunk of only those bytes: what reads the size looks at no more.
				local count = math.min(sized, length)
				if at + 8 + count > size then return done() end
				return need(at + 8, count, function(begins)
					parts[#parts + 1] = kind .. bytes.write(count, 4, true) .. begins .. (count % 2 == 1 and "\0" or "")
					return go(at + whole)
				end)
			end
			if kind ~= "EXIF" and kind ~= "XMP " and kind ~= "PNGC" then return go(at + whole) end
			kept = kept + length
			if kept > MOST or at + 8 + length > size then return done() end
			return need(at, math.min(whole, size - at), function(chunk)
				parts[#parts + 1] = chunk
				return go(at + whole)
			end)
		end)
	end
	return go(12)
end

return function(file, callback)
	--: is(file, files.File); is(callback, results.ResultCallback(Optional(results.Content(String))))
	local steps, size, from, window, is_over = results.create_operation_sequence(), file.size_bytes or 0, 0, "", false
	local function finish(all)
		--: is(all, Optional(String))
		if is_over then return end
		is_over = true
		callback(results.success(all))
	end
	--: is(finish, End)
	local function need(position, count, next_)
		--: is(position, Number); is(count, Number); is(next_, Function({ String }, {}))
		if is_over then return end
		if position >= from and position + count <= from + #window then return next_(window:sub(position - from + 1, position - from + count)) end
		steps.set_current_operation(file.read_part({ from_byte = position, count_bytes = math.min(math.max(count, WINDOW), size - position) }, function(part)
			if is_over then return end
			if part.discriminator ~= "done" then
				is_over = true
				return callback(part)
			end
			if #part.value < count then return finish(nil) end
			from, window = position, part.value
			return next_(window:sub(1, count))
		end))
	end
	--: is(need, Need)
	if size < 64 then
		finish(nil)
		return steps.operation
	end
	need(0, 64, function(begins)
		local format = recognizing.picture(begins)
		if format == "PNG" then return png(size, need, finish) end
		if format == "JPEG" then return jpeg(size, need, finish) end
		if format == "WEBP" then return webp(size, need, finish) end
		if not format or size > MOST_WHOLE then return finish(nil) end
		return need(0, size, finish)
	end)
	return steps.operation
end
