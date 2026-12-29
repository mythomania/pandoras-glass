-- The structure of TIFF (6.0), which EXIF uses as well: lists of tags (IFDs) that point to their values by offset. What the tags mean is in exif_tags.
--
--   open(bytes, is_file) -> Tiff. is_file: this is a TIFF file, in which every list of the main chain is an image. In EXIF, the second one is the thumbnail
--     Raises an error if this isn't TIFF. Errors further inside are listed in `problems`, and what could be read until then is there
--   find(tiff, list, number) -> the Tag of that number in the first list with that name, or nil
--   numbers(tiff, tag) -> its values. A fraction with a denominator of 0 is 0
--   fractions(tiff, tag) -> numerators and denominators in turn, for the kinds that have them
--   text(tiff, tag) -> its bytes, up to the first zero byte if it's of the kind "text"
--   without(tiff, drops, is_blank) -> patches (metadata.bytes) that remove the tags for which drops(list, tag) is true, and overwrite their values with zeros. Tags of lists that are
--     dropped as a whole count, too. All other offsets stay valid. Raises an error if a value is shared with something that is kept
--   orientation(way) -> EXIF with nothing but this orientation
local bytes = require("picture.metadata.bytes")

local M = {}

local number, part, write = bytes.number, bytes.part, bytes.write

--: Tag = { number = Number, kind = Number, count = Number, size = Number, at = Number, entry_at = Number }
-- name: "Image", "Exif", "GPS", "Interoperability", "Thumbnail", or "Page 2" and so on. at: of its number of tags. from: the tag that points to it, or nil if it's in the main chain
--: List_ = { name = String, at = Number, end_at = Number, tags = List(Tag), from = Optional(Tag) }
--: Tiff = { bytes = String, is_little = Boolean, lists = List(List_), problems = List(String) }

M.ORIENTATION = 274

-- Bytes for each value, by kind: 1 to 12 in TIFF, and 13 for the offset of a list.
local SIZES = { 1, 1, 2, 4, 8, 1, 1, 2, 4, 8, 4, 8, 4 }
local TEXT, FRACTION, SIGNED_FRACTION = 2, 5, 10
local SIGNED = { [6] = 1, [8] = 2, [9] = 4, [10] = 4 } --: is(SIGNED, Map(Number, Number))
local MOST_LISTS, MOST_TAGS, MOST_VALUES = 64, 1000, 65536
local INSIDE = { [34665] = "Exif", [34853] = "GPS", [40965] = "Interoperability", [330] = "Other image" } --: is(INSIDE, Map(Number, String))
-- Where the data of an image or thumbnail is, and how long it is: strips, tiles and JPEG.
local DATA = { { 273, 279 }, { 324, 325 }, { 513, 514 } }

function M.open(s, is_file)
	--: is(s, String); is(is_file, Boolean)
	local order = s:sub(1, 4)
	if order ~= "II*\0" and order ~= "MM\0*" then error(order:find("^II%+") or order:find("^MM%z%+") and "BigTIFF isn't supported" or "it has no TIFF header", 0) end
	local is_little = order == "II*\0"
	local tiff = { bytes = s, is_little = is_little, lists = {}, problems = {} } --: is(tiff, Tiff)
	local seen = {} --: is(seen, Set(Number))
	local function read_list(at, name, from)
		--: is(at, Number); is(name, String); is(from, Optional(Tag))
		-- Damaged and malicious files can have circles.
		if seen[at] or #tiff.lists >= MOST_LISTS then return 0 end
		seen[at] = true
		local count = number(s, at, 2, is_little)
		if count > MOST_TAGS then error("too many tags", 0) end
		local new = { name = name, at = at, end_at = at + 2 + count * 12, tags = {}, from = from } --: is(new, List_)
		local lists, place = tiff.lists, #tiff.lists + 1
		lists[place] = new
		local list = lists[place]
		for i = 0, count - 1 do
			local entry_at = at + 2 + i * 12
			local kind, amount = number(s, entry_at + 2, 2, is_little), number(s, entry_at + 4, 4, is_little)
			local size = (SIZES[kind] or 0) * amount
			local tag = { number = number(s, entry_at, 2, is_little), kind = kind, count = amount, size = size, at = entry_at + 8, entry_at = entry_at } --: is(tag, Tag)
			if size > 4 then tag.at = number(s, entry_at + 8, 4, is_little) + 1 end
			if tag.at + size - 1 > #s then tiff.problems[#tiff.problems + 1] = "Tag " .. tag.number .. " (" .. name .. "): its value is out of bounds" else list.tags[#list.tags + 1] = tag end
		end
		for _, tag in ipairs(list.tags) do
			local inside = INSIDE[tag.number]
			if inside and (tag.kind == 4 or tag.kind == 13) then
				for i = 0, math.min(tag.count, MOST_LISTS) - 1 do
					local why = nil --: is(why, Optional(String))
					local _, trouble = attempt(function() return read_list(number(s, tag.at + i * 4, 4, is_little) + 1, inside, tag) end)
					why = trouble
					if why then tiff.problems[#tiff.problems + 1] = inside .. ": " .. why end
				end
			end
		end
		return list.end_at + 3 <= #s and number(s, list.end_at, 4, is_little) or 0
	end
	--: is_function(read_list, { Number, String, Optional(Tag) }, { Number })
	local at, count = number(s, 5, 4, is_little), 1
	while at > 0 and count <= MOST_LISTS do
		local here, name = at + 1, count == 1 and "Image" or not is_file and "Thumbnail" or "Page " .. count
		local next_, why = attempt(function() return read_list(here, name, nil) end)
		if why then tiff.problems[#tiff.problems + 1] = name .. ": " .. why end
		at, count = next_ or 0, count + 1
	end
	return tiff
end
--: is_function(M.open, { String, Boolean }, { Tiff })

function M.find(tiff, name, wanted)
	--: is(tiff, Tiff); is(name, String); is(wanted, Number)
	for _, list in ipairs(tiff.lists) do
		if list.name == name then
			for _, tag in ipairs(list.tags) do if tag.number == wanted then return tag end end
			return nil
		end
	end
	return nil
end
--: is_function(M.find, { Tiff, String, Number }, { Optional(Tag) })

function M.fractions(tiff, tag)
	--: is(tiff, Tiff); is(tag, Tag)
	local out, step, signed = {}, tag.kind == FRACTION and 4 or tag.kind == SIGNED_FRACTION and 4 or SIZES[tag.kind] or 1, SIGNED[tag.kind]
	--: is(out, List(Number))
	for i = 0, math.min(math.floor(tag.size / step), MOST_VALUES) - 1 do
		local value = number(tiff.bytes, tag.at + i * step, step, tiff.is_little)
		if signed and value >= 2 ^ (signed * 8 - 1) then value = value - 2 ^ (signed * 8) end
		out[i + 1] = value
	end
	return out
end
--: is_function(M.fractions, { Tiff, Tag }, { List(Number) })

local function float(value, exponent_bits, fraction_bits)
	--: is(value, Number); is(exponent_bits, Number); is(fraction_bits, Number)
	local fraction = value % 2 ^ fraction_bits
	local exponent = math.floor(value / 2 ^ fraction_bits) % 2 ^ exponent_bits
	local sign, bias = value >= 2 ^ (exponent_bits + fraction_bits) and -1 or 1, 2 ^ (exponent_bits - 1) - 1
	if exponent == 2 ^ exponent_bits - 1 then return 0 end
	if exponent == 0 then return sign * fraction * 2 ^ (1 - bias - fraction_bits) end
	return sign * (1 + fraction / 2 ^ fraction_bits) * 2 ^ (exponent - bias)
end

function M.numbers(tiff, tag)
	--: is(tiff, Tiff); is(tag, Tag)
	local all = {} --: is(all, List(Number))
	-- A double has more digits than one number can hold as an integer, so it's read in halves.
	if tag.kind == 12 then
		for i = 0, math.min(tag.count, MOST_VALUES) - 1 do
			local high_at, low_at = tag.at + i * 8 + (tiff.is_little and 4 or 0), tag.at + i * 8 + (tiff.is_little and 0 or 4)
			local high, low = number(tiff.bytes, high_at, 4, tiff.is_little), number(tiff.bytes, low_at, 4, tiff.is_little)
			local sign, exponent = high >= 2 ^ 31 and -1 or 1, math.floor(high / 2 ^ 20) % 2048
			all[i + 1] = (exponent == 0 or exponent == 2047) and 0 or sign * (1 + (high % 2 ^ 20 * 2 ^ 32 + low) / 2 ^ 52) * 2 ^ (exponent - 1023)
		end
		return all
	end
	all = M.fractions(tiff, tag)
	if tag.kind == 11 then
		for i, one in ipairs(all) do all[i] = float(one, 8, 23) end
	elseif tag.kind == FRACTION or tag.kind == SIGNED_FRACTION then
		local out = {} --: is(out, List(Number))
		for i = 1, #all - 1, 2 do
			local over, under = all[i] or 0, all[i + 1] or 0
			out[#out + 1] = under == 0 and 0 or over / under
		end
		return out
	end
	return all
end
--: is_function(M.numbers, { Tiff, Tag }, { List(Number) })

function M.text(tiff, tag)
	--: is(tiff, Tiff); is(tag, Tag)
	local s = part(tiff.bytes, tag.at, tag.size)
	return tag.kind == TEXT and (s:match("^%Z*") or "") or s
end
--: is_function(M.text, { Tiff, Tag }, { String })

--: Range = { from = Number, to = Number }

function M.without(tiff, drops)
	--: is(tiff, Tiff); is(drops, Function({ List_, Tag }, { Boolean }))
	local s, is_little, patches, gone, kept = tiff.bytes, tiff.is_little, {}, {}, {}
	--: is(patches, List(bytes.Patch)); is(gone, List(Range)); is(kept, List(Range))
	local dropped = {} --: is(dropped, Set(Tag))
	local function add(ranges, from, size)
		--: is(ranges, List(Range)); is(from, Number); is(size, Number)
		if size > 0 and from >= 1 and from + size - 1 <= #s then ranges[#ranges + 1] = { from = from, to = from + size - 1 } end
	end
	-- What follows each list in the main chain, once lists without any tag left are taken out of it.
	local empty, next_of, last = {}, {}, nil --: is(empty, Set(List_)); is(next_of, Map(List_, String)); is(last, Optional(List_))
	for i, list in ipairs(tiff.lists) do
		if list.from then continue end
		local is_empty = i > 1
		for _, tag in ipairs(list.tags) do is_empty = is_empty and drops(list, tag) end
		local after = s:sub(list.end_at, list.end_at + 3)
		if is_empty then empty[list] = true else last = list end
		if last then next_of[last] = after end
	end
	for _, list in ipairs(tiff.lists) do
		local from, left = list.from, {} --: is(left, List(String))
		local is_gone = empty[list] == true or from ~= nil and dropped[from] == true
		for _, tag in ipairs(list.tags) do
			if is_gone or drops(list, tag) then
				dropped[tag] = true
				if tag.size > 4 then add(gone, tag.at, tag.size) end
			else
				left[#left + 1] = part(s, tag.entry_at, 12)
				if tag.size > 4 then add(kept, tag.at, tag.size) end
			end
		end
		for _, pair in ipairs(DATA) do
			local where, sizes = nil, nil --: is(where, Optional(Tag)); is(sizes, Optional(Tag))
			for _, tag in ipairs(list.tags) do if tag.number == pair[1] then where = tag elseif tag.number == pair[2] then sizes = tag end end
			if where and sizes then
				local all, lengths = M.fractions(tiff, where), M.fractions(tiff, sizes)
				for i, one in ipairs(all) do add(dropped[where] and gone or kept, one + 1, lengths[i] or 0) end
			end
		end
		local size = list.end_at - list.at
		if is_gone then add(gone, list.at, size + 4) else
			add(kept, list.at, size)
			local new = write(#left, 2, is_little) .. table.concat(left)
			local before = s:sub(list.end_at, list.end_at + 3)
			local after = next_of[list] or before
			if #new < size or after ~= before then
				new = new .. after
				patches[#patches + 1] = { at = list.at, bytes = new .. ("\0"):rep(size + #after - #new) }
			end
		end
	end
	local function by_place(a, b)
		--: is(a, Range); is(b, Range)
		return a.from < b.from
	end
	table.sort(gone, by_place)
	table.sort(kept, by_place)
	local next_kept, most = 1, 0
	for _, one in ipairs(gone) do
		while kept[next_kept] and kept[next_kept].from <= one.to do
			most = math.max(most, kept[next_kept].to)
			next_kept = next_kept + 1
		end
		if most >= one.from then error("metadata and image data overlap", 0) end
		patches[#patches + 1] = { at = one.from, bytes = ("\0"):rep(one.to - one.from + 1) }
	end
	return patches
end
--: is_function(M.without, { Tiff, Function({ List_, Tag }, { Boolean }) }, { List(bytes.Patch) })

function M.orientation(way)
	--: is(way, Number)
	return "MM\0*\0\0\0\8\0\1" .. write(M.ORIENTATION, 2, false) .. "\0\3\0\0\0\1" .. write(way, 2, false) .. "\0\0\0\0\0\0"
end
--: is_function(M.orientation, { Number }, { String })

return M
