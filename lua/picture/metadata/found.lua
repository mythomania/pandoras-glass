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
local bytes_ = require("picture.metadata.bytes")

local M = {}

--: Block = { kind = String, name = String, bytes = String, size = Number }
--: Problem = { what = String, why = String }
-- is_lossless: the pixels are those that were saved, so there can be data in their lowest bits. bits: for each color, if known
--: Found = { format = String, width = Optional(Number), height = Optional(Number), bits = Optional(Number), is_lossless = Boolean, is_animated = Boolean, blocks = List(Block), problems = List(Problem) }

-- For a whole file: how many blocks, and how many bytes of decompressed text.
M.MOST_BLOCKS, M.MOST_TEXT = 5000, 16 * 2 ^ 20

function M.new(format)
	--: is(format, String)
	return { format = format, width = nil, height = nil, bits = nil, is_lossless = false, is_animated = false, blocks = {}, problems = {} }
end
--: is_function(M.new, { String }, { Found })

function M.add(found, kind, name, bytes)
	--: is(found, Found); is(kind, String); is(name, String); is(bytes, String)
	if #found.blocks >= M.MOST_BLOCKS then error("it has too many parts", 0) end
	if kind == "iptc" then bytes = bytes:gsub("%z+$", "") end
	-- Some programs write the same metadata in two places, or the same comment for every frame of a GIF.
	for _, one in ipairs((kind == "iptc" or kind == "xmp" or kind == "exif" or kind == "text") and found.blocks or {}) do if one.kind == kind and one.bytes == bytes and (kind ~= "text" or one.name == name) then return end end
	found.blocks[#found.blocks + 1] = { kind = kind, name = name, bytes = kind == "other" and "" or bytes, size = #bytes }
end
--: is_function(M.add, { Found, String, String, String }, {})

function M.fail(found, what, why)
	--: is(found, Found); is(what, String); is(why, String)
	if #found.problems < 100 then found.problems[#found.problems + 1] = { what = what, why = why } end
end
--: is_function(M.fail, { Found, String, String }, {})

function M.attempt_part(found, what, f)
	--: is(found, Found); is(what, String); is(f, Function({}, {}))
	local ok, why = attempt(function()
		f()
		return true
	end)
	if not ok then M.fail(found, what, why or "") end
end
--: is_function(M.attempt_part, { Found, String, Function({}, {}) }, {})

local IPTC = 0x0404
local RESOURCES = { [0x0409] = "Thumbnail (Photoshop)", [0x040C] = "Thumbnail (Photoshop)" } --: is(RESOURCES, Map(Number, String))

function M.resources(found, s)
	--: is(found, Found); is(s, String)
	local at = 1
	while at + 11 <= #s and s:sub(at, at + 3) == "8BIM" do
		local id, name = bytes_.number(s, at + 4, 2, false), bytes_.number(s, at + 6, 1, false)
		-- The name with its length, and the data, are padded to an even size.
		local size_at = at + 6 + name + 1 + (name + 1) % 2
		local size = bytes_.number(s, size_at, 4, false)
		local data = bytes_.part(s, size_at + 4, size)
		if id == IPTC then M.add(found, "iptc", "IPTC", data) else M.add(found, "other", RESOURCES[id] or ("Photoshop resource %d"):format(id), data) end
		at = size_at + 4 + size + size % 2
	end
end
--: is_function(M.resources, { Found, String }, {})

function M.profile(found, name, value)
	--: is(found, Found); is(name, String); is(value, String)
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
	if exif then M.add(found, "exif", "EXIF", exif)
	elseif xmp then M.add(found, "xmp", "XMP", xmp)
	elseif name == "exif" then M.add(found, "exif", "EXIF", data)
	elseif name == "xmp" then M.add(found, "xmp", "XMP", data)
	elseif name == "iptc" or name == "8bim" then
		if data:sub(1, 4) == "8BIM" then M.resources(found, data) else M.add(found, "iptc", "IPTC", data) end
	elseif name == "icc" or name == "icm" then M.add(found, "icc", "Color profile", data)
	else M.add(found, "other", "Raw profile type " .. name, data) end
end
--: is_function(M.profile, { Found, String, String }, {})

function M.raw_profile(name, bytes)
	--: is(name, String); is(bytes, String)
	local digits = bytes:gsub(".", function(one)
		--: is(one, String)
		return ("%02x"):format(one:byte() or 0)
	end)
	local lines = digits:gsub(("."):rep(72), "%0\n")
	return "\n" .. name .. "\n" .. ("%8d"):format(#bytes) .. "\n" .. lines .. "\n"
end
--: is_function(M.raw_profile, { String, String }, { String })

return M
