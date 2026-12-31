-- The metadata that was found in a file, as blocks of the standards that define it, before anybody has looked at what they mean.
--
--   new(format) -> Found
--   add(found, kind, name, bytes): kind: "exif" (as TIFF, without the "Exif" before it), "xmp" (a packet), "iptc" (IIM), "icc", "text" (name: its keyword; bytes: UTF-8), or "other": something that isn't
--     read any further, of which only the size counts
--   fail(found, what, why): a part that can't be read
--   attempt_part(found, what, f): runs f, and lists its error
--   profile(found, name, value): a text "Raw profile type NAME", as ImageMagick writes other metadata into PNG
--   raw_profile(name, bytes) -> the value of such a text
--   resources(found, bytes): the resources of Photoshop, one of which is IPTC
local bytes_ = require("image.metadata.bytes")

local M = {}

--: Block = { kind = String, name = String, bytes = String, size = Number }
--: Problem = { what = String, why = String }
-- is_lossless: the pixels are those that were saved, so there can be data in their lowest bits. bits: for each color, if known
--: Found = { format = String, width = Optional(Number), height = Optional(Number), bits = Optional(Number), is_lossless = Boolean, is_animated = Boolean, blocks = List(Block), problems = List(Problem) }

-- For a whole file: how many blocks, and how many bytes of decompressed text.
M.MOST_BLOCKS, M.MOST_TEXT = 5000, 16 * 2 ^ 20

function M.new(format)
	--: is(format, String)
	--: returns(Found)
	return { format = format, width = nil, height = nil, bits = nil, is_lossless = false, is_animated = false, blocks = {}, problems = {} }
end

function M.add_block(found, kind, name, bytes)
	--: is(found, Found); is(kind, String); is(name, String); is(bytes, String)
	--: returns()
	if #found.blocks >= M.MOST_BLOCKS then error("it has too many parts", 0) end
	if kind == "iptc" then bytes = bytes:gsub("%z+$", "") end
	-- Some programs write the same metadata in two places, or the same comment for every frame of a GIF.
	for _, block in ipairs((kind == "iptc" or kind == "xmp" or kind == "exif" or kind == "text") and found.blocks or {}) do if block.kind == kind and block.bytes == bytes and (kind ~= "text" or block.name == name) then return end end
	found.blocks[#found.blocks + 1] = { kind = kind, name = name, bytes = kind == "other" and "" or bytes, size = #bytes }
end

function M.fail(found, what, error_message)
	--: is(found, Found); is(what, String); is(error_message, String)
	--: returns()
	if #found.problems < 100 then found.problems[#found.problems + 1] = { what = what, why = error_message } end
end

function M.attempt_part(found, what, f)
	--: is(found, Found); is(what, String); is(f, Function({}, {}))
	--: returns()
	local ok, error_message = pcall(function()
		f()
	end)
	if not ok then M.fail(found, what, error_message) end
end

local IPTC = 0x0404
local RESOURCES = { [0x0409] = "Thumbnail (Photoshop)", [0x040C] = "Thumbnail (Photoshop)" } --: is(RESOURCES, Map(Number, String))

function M.resources(found, s)
	--: is(found, Found); is(s, String)
	--: returns()
	local position = 1
	while position + 11 <= #s and s:sub(position, position + 3) == "8BIM" do
		local id, name = bytes_.number(s, position + 4, 2, false), bytes_.number(s, position + 6, 1, false)
		-- The name with its length, and the data, are padded to an even size.
		local size_at = position + 6 + name + 1 + (name + 1) % 2
		local size = bytes_.number(s, size_at, 4, false)
		local data = bytes_.read_byte_range(s, size_at + 4, size)
		if id == IPTC then M.add_block(found, "iptc", "IPTC", data) else M.add_block(found, "other", RESOURCES[id] or ("Photoshop resource %d"):format(id), data) end
		position = size_at + 4 + size + size % 2
	end
end

function M.profile(found, name, value)
	--: is(found, Found); is(name, String); is(value, String)
	--: returns()
	local kind, digits = value:match("^%s*(%S+)%s+%d+%s+(.*)$")
	if not kind or not digits then error("it isn't written as expected", 0) end
	digits = digits:gsub("%s+", "")
	if digits:find("%X") then error("it isn't written as expected", 0) end
	local data = digits:gsub("%x%x", function(one)
		--: is(one, String)
		return string.char(tonumber(one, 16) or 0)
	end)
	-- "APP1" can be EXIF or XMP.
	local exif, xmp = data:match("^Exif%z%z(.*)$"), data:match("^http://ns%.adobe%.com/xap/1%.0/%z(.*)$")
	if exif then M.add_block(found, "exif", "EXIF", exif)
	elseif xmp then M.add_block(found, "xmp", "XMP", xmp)
	elseif name == "exif" then M.add_block(found, "exif", "EXIF", data)
	elseif name == "xmp" then M.add_block(found, "xmp", "XMP", data)
	elseif name == "iptc" or name == "8bim" then
		if data:sub(1, 4) == "8BIM" then M.resources(found, data) else M.add_block(found, "iptc", "IPTC", data) end
	elseif name == "icc" or name == "icm" then M.add_block(found, "icc", "Color profile", data)
	else M.add_block(found, "other", "Raw profile type " .. name, data) end
end

function M.raw_profile(name, bytes)
	--: is(name, String); is(bytes, String)
	--: returns(String)
	local digits = bytes:gsub(".", function(one)
		--: is(one, String)
		return ("%02x"):format(one:byte() or 0)
	end)
	local lines = digits:gsub(("."):rep(72), "%0\n")
	return "\n" .. name .. "\n" .. ("%8d"):format(#bytes) .. "\n" .. lines .. "\n"
end

return M
