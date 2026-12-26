-- Metadata in GIF (89a): comments and extensions of applications.
--
--   read(bytes, found), without(bytes, way): as a Container (metadata.containers)
local bytes = require("picture.metadata.bytes")
local founds = require("picture.metadata.found")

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
	local out = {} --: is(out, List(Part))
	local flags = number(s, 11, 1, true)
	local at = 14 + (flags >= 128 and 3 * 2 ^ (flags % 8 + 1) or 0)
	out[1] = { kind = 0, at = 1, data = 1, to = at - 1 }
	local function after_blocks(from)
		--: is(from, Number)
		while true do
			local size = number(s, from, 1, true)
			from = from + 1 + size
			if size == 0 then return from end
		end
	end
	--: is_function(after_blocks, { Number }, { Number })
	local _, why = attempt(function()
		while true do
			local kind = number(s, at, 1, true)
			if kind == TRAILER then
				out[#out + 1] = { kind = 0, at = at, data = at, to = at }
				at = at + 1
				return true
			elseif kind == EXTENSION then
				local to = after_blocks(at + 2)
				out[#out + 1] = { kind = number(s, at + 1, 1, true), at = at, data = at + 2, to = to - 1 }
				at = to
			elseif kind == IMAGE then
				local own = number(s, at + 9, 1, true)
				local to = after_blocks(at + 10 + (own >= 128 and 3 * 2 ^ (own % 8 + 1) or 0) + 1)
				out[#out + 1] = { kind = 0, at = at, data = at, to = to - 1 }
				at = to
			else error("there is something unknown in it", 0) end
		end
	end)
	if why then
		if not failed then error(why, 0) end
		failed(why)
		at = #s + 1
	end
	return out, at
end
--: is_function(parts_of, { String, Optional(Function({ String }, {})) }, { List(Part), Number })

local function joined(s, at)
	--: is(s, String); is(at, Number)
	local out = {} --: is(out, List(String))
	while true do
		local size = number(s, at, 1, true)
		if size == 0 then return table.concat(out) end
		out[#out + 1] = s:sub(at + 1, at + size)
		at = at + 1 + size
	end
end
--: is_function(joined, { String, Number }, { String })

function M.read(s, found)
	--: is(s, String); is(found, founds.Found)
	found.width, found.height = number(s, 7, 2, true), number(s, 9, 2, true)
	local all, ends = parts_of(s, function(why) founds.fail(found, "File", why) end)
	for _, one in ipairs(all) do
		if one.kind == COMMENT then founds.add(found, "text", "Comment", bytes.text(joined(s, one.data)))
		elseif one.kind == APPLICATION then
			local name = s:sub(one.data + 1, one.data + 11)
			if name == "XMP DataXMP" then founds.add(found, "xmp", "XMP", s:sub(one.data + 12, one.to - AFTER_XMP))
			elseif name == "ICCRGBG1012" then founds.add(found, "icc", "Color profile", joined(s, one.data + 12))
			elseif not NEEDED[name] then founds.add(found, "other", "Extension " .. bytes.text((name:gsub("%c", "?"))), s:sub(one.data, one.to)) end
		end
	end
	if ends <= #s then founds.add(found, "other", "Data after the image", s:sub(ends)) end
end
--: is_function(M.read, { String, founds.Found }, {})

function M.without(s)
	--: is(s, String)
	local out = {} --: is(out, List(String))
	for _, one in ipairs((parts_of(s, nil))) do
		if one.kind == COMMENT or one.kind == APPLICATION and not NEEDED[s:sub(one.data + 1, one.data + 11)] then continue end
		out[#out + 1] = s:sub(one.at, one.to)
	end
	return table.concat(out)
end
--: is_function(M.without, { String }, { String })

return M
