-- Metadata in GIF (89a): comments and extensions of applications.
--
--   read(bytes, found), without(bytes, way): as a Container (metadata.containers)
local bytes = require("image.metadata.bytes")
local founds = require("image.metadata.metadata_blocks")

local M = {}

local number = bytes.number
local EXTENSION, IMAGE, TRAILER = 0x21, 0x2C, 0x3B
local COMMENT, APPLICATION = 0xFE, 0xFF
-- How often it repeats, and its color profile.
local NEEDED = { ["NETSCAPE2.0"] = true, ["ANIMEXTS1.0"] = true, ICCRGBG1012 = true } --: is(NEEDED, Set(String))
-- After an XMP packet, which isn't divided into blocks, come 256 bytes that lead any reader of blocks to the end.
local AFTER_XMP = 258

-- kind: an extension's label, or 0 for what isn't one. data: where its blocks begin.
--: Part = { kind = Number, at = Number, data = Number, to = Number }

local function parts_of(s, failed)
	--: is(s, String); is(failed, Optional(Function({ String }, {})))
	--: returns(List(Part), Number)
	local parts = {} --: is(parts, List(Part))
	local flags = number(s, 11, 1, true)
	local at = 14 + (flags >= 128 and 3 * 2 ^ (flags % 8 + 1) or 0)
	parts[1] = { kind = 0, at = 1, data = 1, to = at - 1 }
	local function after_blocks(from)
		--: is(from, Number)
		--: returns(Number)
		while true do
			local size = number(s, from, 1, true)
			from = from + 1 + size
			if size == 0 then return from end
		end
	end
	local worked, error_message = pcall(function()
		while true do
			local kind = number(s, at, 1, true)
			if kind == TRAILER then
				parts[#parts + 1] = { kind = 0, at = at, data = at, to = at }
				at = at + 1
				return
			elseif kind == EXTENSION then
				local to = after_blocks(at + 2)
				parts[#parts + 1] = { kind = number(s, at + 1, 1, true), at = at, data = at + 2, to = to - 1 }
				at = to
			elseif kind == IMAGE then
				local own = number(s, at + 9, 1, true)
				local to = after_blocks(at + 10 + (own >= 128 and 3 * 2 ^ (own % 8 + 1) or 0) + 1)
				parts[#parts + 1] = { kind = 0, at = at, data = at, to = to - 1 }
				at = to
			else error("there is something unknown in it", 0) end
		end
	end)
	if not worked then
		if not failed then error(error_message, 0) end
		failed(error_message)
		at = #s + 1
	end
	return parts, at
end

local function joined(s, position)
	--: is(s, String); is(position, Number)
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	while true do
		local size = number(s, position, 1, true)
		if size == 0 then return table.concat(parts) end
		parts[#parts + 1] = s:sub(position + 1, position + size)
		position = position + 1 + size
	end
end

function M.read(s, found)
	--: is(s, String); is(found, founds.Found)
	--: returns()
	found.width, found.height = number(s, 7, 2, true), number(s, 9, 2, true)
	local all, ends = parts_of(s, function(error_message) founds.fail(found, "File", error_message) end)
	for _, part in ipairs(all) do
		if part.kind == COMMENT then founds.add_block(found, "text", "Comment", bytes.text(joined(s, part.data)))
		elseif part.kind == APPLICATION then
			local name = s:sub(part.data + 1, part.data + 11)
			if name == "XMP DataXMP" then founds.add_block(found, "xmp", "XMP", s:sub(part.data + 12, part.to - AFTER_XMP))
			elseif name == "ICCRGBG1012" then founds.add_block(found, "icc", "Color profile", joined(s, part.data + 12))
			elseif not NEEDED[name] then founds.add_block(found, "other", "Extension " .. bytes.text((name:gsub("%c", "?"))), s:sub(part.data, part.to)) end
		end
	end
	if ends <= #s then founds.add_block(found, "other", "Data after the image", s:sub(ends)) end
end

function M.remove_metadata(s)
	--: is(s, String)
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	for _, part in ipairs((parts_of(s, nil))) do
		if part.kind == COMMENT or part.kind == APPLICATION and not NEEDED[s:sub(part.data + 1, part.data + 11)] then continue end
		parts[#parts + 1] = s:sub(part.at, part.to)
	end
	return table.concat(parts)
end

return M
