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
local byte_functions = require("image.metadata.bytes")

local M = {}

local read_unsigned_integer, read_byte_range, bytes_from_unsigned_integer = byte_functions.read_unsigned_integer, byte_functions.read_byte_range, byte_functions.bytes_from_unsigned_integer

--: TiffTag = { tag_number = Number, field_type = Number, value_count = Number, byte_count = Number, value_position = Number, entry_position = Number }
-- name: "Image", "Exif", "GPS", "Interoperability", "Thumbnail", or "Page 2" and so on. at: of its number of tags. from: the tag that points to it, or nil if it's in the main chain
--: TiffDirectory = { name = String, directory_position = Number, entries_end_position = Number, tags = List(TiffTag), pointing_tag = Optional(TiffTag) }
--: Tiff = { bytes = String, is_little_endian = Boolean, directories = List(TiffDirectory), structure_errors = List(String) }

M.ORIENTATION_TAG = 274

-- Bytes for each value, by kind: 1 to 12 in TIFF, and 13 for the offset of a list.
local FIELD_TYPE_SIZES = { 1, 1, 2, 4, 8, 1, 1, 2, 4, 8, 4, 8, 4 }
local ASCII, RATIONAL, SRATIONAL = 2, 5, 10
local SIGNED_VALUE_SIZES = { [6] = 1, [8] = 2, [9] = 4, [10] = 4 } --: is(SIGNED_VALUE_SIZES, Map(Number, Number))
local MAX_DIRECTORIES, MAX_TAGS, MAX_VALUES = 64, 1000, 65536
local CHILD_DIRECTORY_NAMES = { [34665] = "Exif", [34853] = "GPS", [40965] = "Interoperability", [330] = "Other image" } --: is(CHILD_DIRECTORY_NAMES, Map(Number, String))
-- Where the data of an image or thumbnail is, and how long it is: strips, tiles and JPEG.
local IMAGE_DATA_TAGS = { { 273, 279 }, { 324, 325 }, { 513, 514 } }

function M.parse_tiff(s, is_tiff_file)
	--: is(s, String); is(is_tiff_file, Boolean)
	--: returns(Tiff)
	local signature = s:sub(1, 4)
	if signature ~= "II*\0" and signature ~= "MM\0*" then error((signature:find("^II%+") or signature:find("^MM%z%+")) and "BigTIFF isn't supported" or "it has no TIFF header", 0) end
	local is_little_endian = signature == "II*\0"
	local tiff = { bytes = s, is_little_endian = is_little_endian, directories = {}, structure_errors = {} } --: is(tiff, Tiff)
	local visited_positions = {} --: is(visited_positions, Set(Number))
	local function read_directory(directory_position, name, pointing_tag)
		--: is(directory_position, Number); is(name, String); is(pointing_tag, Optional(TiffTag))
		--: returns(Number)
		-- Damaged and malicious files can have circles.
		if visited_positions[directory_position] or #tiff.directories >= MAX_DIRECTORIES then return 0 end
		visited_positions[directory_position] = true
		local tag_count = read_unsigned_integer(s, directory_position, 2, is_little_endian)
		if tag_count > MAX_TAGS then error("too many tags", 0) end
		local new_directory = { name = name, directory_position = directory_position, entries_end_position = directory_position + 2 + tag_count * 12, tags = {}, pointing_tag = pointing_tag } --: is(new_directory, TiffDirectory)
		local directories, directory_index = tiff.directories, #tiff.directories + 1
		directories[directory_index] = new_directory
		local directory = directories[directory_index]
		for i = 0, tag_count - 1 do
			local entry_position = directory_position + 2 + i * 12
			local field_type, value_count = read_unsigned_integer(s, entry_position + 2, 2, is_little_endian), read_unsigned_integer(s, entry_position + 4, 4, is_little_endian)
			local byte_count = (FIELD_TYPE_SIZES[field_type] or 0) * value_count
			local tag = { tag_number = read_unsigned_integer(s, entry_position, 2, is_little_endian), field_type = field_type, value_count = value_count, byte_count = byte_count, value_position = entry_position + 8, entry_position = entry_position } --: is(tag, TiffTag)
			if byte_count > 4 then tag.value_position = read_unsigned_integer(s, entry_position + 8, 4, is_little_endian) + 1 end
			if tag.value_position + byte_count - 1 > #s then tiff.structure_errors[#tiff.structure_errors + 1] = "Tag " .. tag.tag_number .. " (" .. name .. "): its value is out of bounds" else directory.tags[#directory.tags + 1] = tag end
		end
		for _, tag in ipairs(directory.tags) do
			local child_name = CHILD_DIRECTORY_NAMES[tag.tag_number]
			if child_name and (tag.field_type == 4 or tag.field_type == 13) then
				for i = 0, math.min(tag.value_count, MAX_DIRECTORIES) - 1 do
					local why = nil --: is(why, Optional(String))
					local worked, error_message = pcall(function() read_directory(read_unsigned_integer(s, tag.value_position + i * 4, 4, is_little_endian) + 1, child_name, tag) end)
					if not worked then
						why = error_message
						tiff.structure_errors[#tiff.structure_errors + 1] = child_name .. ": " .. error_message
					end
				end
			end
		end
		return directory.entries_end_position + 3 <= #s and read_unsigned_integer(s, directory.entries_end_position, 4, is_little_endian) or 0
	end
	local next_offset, directory_index = read_unsigned_integer(s, 5, 4, is_little_endian), 1
	while next_offset > 0 and directory_index <= MAX_DIRECTORIES do
		local directory_position, name = next_offset + 1, directory_index == 1 and "Image" or not is_tiff_file and "Thumbnail" or "Page " .. directory_index
		local worked, next_ = pcall(function() return read_directory(directory_position, name, nil) end)
		if not worked then tiff.structure_errors[#tiff.structure_errors + 1] = name .. ": " .. next_ end
		next_offset, directory_index = worked and next_ or 0, directory_index + 1
	end
	return tiff
end

function M.find_tag(tiff, directory_name, tag_number)
	--: is(tiff, Tiff); is(directory_name, String); is(tag_number, Number)
	--: returns(Optional(TiffTag))
	for _, directory in ipairs(tiff.directories) do
		if directory.name == directory_name then
			for _, tag in ipairs(directory.tags) do if tag.tag_number == tag_number then return tag end end
			return nil
		end
	end
	return nil
end

function M.read_integers(tiff, tag)
	--: is(tiff, Tiff); is(tag, TiffTag)
	--: returns(List(Number))
	local integers, integer_size, signed_size = {}, tag.field_type == RATIONAL and 4 or tag.field_type == SRATIONAL and 4 or FIELD_TYPE_SIZES[tag.field_type] or 1, SIGNED_VALUE_SIZES[tag.field_type]
	--: is(integers, List(Number))
	for i = 0, math.min(math.floor(tag.byte_count / integer_size), MAX_VALUES) - 1 do
		local value = read_unsigned_integer(tiff.bytes, tag.value_position + i * integer_size, integer_size, tiff.is_little_endian)
		if signed_size and value >= 2 ^ (signed_size * 8 - 1) then value = value - 2 ^ (signed_size * 8) end
		integers[i + 1] = value
	end
	return integers
end

local function float_from_bits(bits, exponent_bits, fraction_bits)
	--: is(bits, Number); is(exponent_bits, Number); is(fraction_bits, Number)
	--: returns(Number)
	local fraction = bits % 2 ^ fraction_bits
	local exponent = math.floor(bits / 2 ^ fraction_bits) % 2 ^ exponent_bits
	local sign, bias = bits >= 2 ^ (exponent_bits + fraction_bits) and -1 or 1, 2 ^ (exponent_bits - 1) - 1
	if exponent == 2 ^ exponent_bits - 1 then return 0 end
	if exponent == 0 then return sign * fraction * 2 ^ (1 - bias - fraction_bits) end
	return sign * (1 + fraction / 2 ^ fraction_bits) * 2 ^ (exponent - bias)
end

function M.read_numbers(tiff, tag)
	--: is(tiff, Tiff); is(tag, TiffTag)
	--: returns(List(Number))
	local values = {} --: is(values, List(Number))
	-- A double has more digits than one number can hold as an integer, so it's read in halves.
	if tag.field_type == 12 then
		for i = 0, math.min(tag.value_count, MAX_VALUES) - 1 do
			local high_position, low_position = tag.value_position + i * 8 + (tiff.is_little_endian and 4 or 0), tag.value_position + i * 8 + (tiff.is_little_endian and 0 or 4)
			local high, low = read_unsigned_integer(tiff.bytes, high_position, 4, tiff.is_little_endian), read_unsigned_integer(tiff.bytes, low_position, 4, tiff.is_little_endian)
			local sign, exponent = high >= 2 ^ 31 and -1 or 1, math.floor(high / 2 ^ 20) % 2048
			values[i + 1] = (exponent == 0 or exponent == 2047) and 0 or sign * (1 + (high % 2 ^ 20 * 2 ^ 32 + low) / 2 ^ 52) * 2 ^ (exponent - 1023)
		end
		return values
	end
	values = M.read_integers(tiff, tag)
	if tag.field_type == 11 then
		for i, bits in ipairs(values) do values[i] = float_from_bits(bits, 8, 23) end
	elseif tag.field_type == RATIONAL or tag.field_type == SRATIONAL then
		local quotients = {} --: is(quotients, List(Number))
		for i = 1, #values - 1, 2 do
			local numerator, denominator = values[i] or 0, values[i + 1] or 0
			quotients[#quotients + 1] = denominator == 0 and 0 or numerator / denominator
		end
		return quotients
	end
	return values
end

function M.read_text(tiff, tag)
	--: is(tiff, Tiff); is(tag, TiffTag)
	--: returns(String)
	local s = read_byte_range(tiff.bytes, tag.value_position, tag.byte_count)
	return tag.field_type == ASCII and (s:match("^%Z*") or "") or s
end

--: ByteRange = { start_position = Number, end_position = Number }

function M.create_removal_patches(tiff, should_remove)
	--: is(tiff, Tiff); is(should_remove, Function({ TiffDirectory, TiffTag }, { Boolean }))
	--: returns(List(byte_functions.BytePatch))
	local s, is_little_endian, patches, removed_ranges, kept_ranges = tiff.bytes, tiff.is_little_endian, {}, {}, {}
	--: is(patches, List(byte_functions.BytePatch)); is(removed_ranges, List(ByteRange)); is(kept_ranges, List(ByteRange))
	local removed_tags = {} --: is(removed_tags, Set(TiffTag))
	local function add_range(ranges, start_position, byte_count)
		--: is(ranges, List(ByteRange)); is(start_position, Number); is(byte_count, Number)
		--: returns()
		if byte_count > 0 and start_position >= 1 and start_position + byte_count - 1 <= #s then ranges[#ranges + 1] = { start_position = start_position, end_position = start_position + byte_count - 1 } end
	end
	-- What follows each list in the main chain, once lists without any tag left are taken out of it.
	local empty_directories, next_offsets, last_kept_directory = {}, {}, nil --: is(empty_directories, Set(TiffDirectory)); is(next_offsets, Map(TiffDirectory, String)); is(last_kept_directory, Optional(TiffDirectory))
	for i, directory in ipairs(tiff.directories) do
		if directory.pointing_tag then continue end
		local is_empty = i > 1
		for _, tag in ipairs(directory.tags) do is_empty = is_empty and should_remove(directory, tag) end
		local next_offset = s:sub(directory.entries_end_position, directory.entries_end_position + 3)
		if is_empty then empty_directories[directory] = true else last_kept_directory = directory end
		if last_kept_directory then next_offsets[last_kept_directory] = next_offset end
	end
	for _, directory in ipairs(tiff.directories) do
		local pointing_tag, kept_entries = directory.pointing_tag, {} --: is(kept_entries, List(String))
		local is_removed = empty_directories[directory] == true or pointing_tag ~= nil and removed_tags[pointing_tag] == true
		for _, tag in ipairs(directory.tags) do
			if is_removed or should_remove(directory, tag) then
				removed_tags[tag] = true
				if tag.byte_count > 4 then add_range(removed_ranges, tag.value_position, tag.byte_count) end
			else
				kept_entries[#kept_entries + 1] = read_byte_range(s, tag.entry_position, 12)
				if tag.byte_count > 4 then add_range(kept_ranges, tag.value_position, tag.byte_count) end
			end
		end
		for _, pair in ipairs(IMAGE_DATA_TAGS) do
			local offsets_tag, lengths_tag = nil, nil --: is(offsets_tag, Optional(TiffTag)); is(lengths_tag, Optional(TiffTag))
			for _, tag in ipairs(directory.tags) do if tag.tag_number == pair[1] then offsets_tag = tag elseif tag.tag_number == pair[2] then lengths_tag = tag end end
			if offsets_tag and lengths_tag then
				local offsets, lengths = M.read_integers(tiff, offsets_tag), M.read_integers(tiff, lengths_tag)
				for i, offset in ipairs(offsets) do add_range(removed_tags[offsets_tag] and removed_ranges or kept_ranges, offset + 1, lengths[i] or 0) end
			end
		end
		local directory_size = directory.entries_end_position - directory.directory_position
		if is_removed then add_range(removed_ranges, directory.directory_position, directory_size + 4) else
			add_range(kept_ranges, directory.directory_position, directory_size)
			local new_bytes = bytes_from_unsigned_integer(#kept_entries, 2, is_little_endian) .. table.concat(kept_entries)
			local old_next_offset = s:sub(directory.entries_end_position, directory.entries_end_position + 3)
			local new_next_offset = next_offsets[directory] or old_next_offset
			if #new_bytes < directory_size or new_next_offset ~= old_next_offset then
				new_bytes = new_bytes .. new_next_offset
				patches[#patches + 1] = { start_position = directory.directory_position, replacement_bytes = new_bytes .. ("\0"):rep(directory_size + #new_next_offset - #new_bytes) }
			end
		end
	end
	local function is_before(a, b)
		--: is(a, ByteRange); is(b, ByteRange)
		--: returns(Boolean)
		return a.start_position < b.start_position
	end
	table.sort(removed_ranges, is_before)
	table.sort(kept_ranges, is_before)
	local next_kept, max_kept_end_position = 1, 0
	for _, range in ipairs(removed_ranges) do
		while kept_ranges[next_kept] and kept_ranges[next_kept].start_position <= range.end_position do
			max_kept_end_position = math.max(max_kept_end_position, kept_ranges[next_kept].end_position)
			next_kept = next_kept + 1
		end
		if max_kept_end_position >= range.start_position then error("metadata and image data overlap", 0) end
		patches[#patches + 1] = { start_position = range.start_position, replacement_bytes = ("\0"):rep(range.end_position - range.start_position + 1) }
	end
	return patches
end

function M.create_orientation_exif(orientation)
	--: is(orientation, Number)
	--: returns(String)
	return "MM\0*\0\0\0\8\0\1" .. bytes_from_unsigned_integer(M.ORIENTATION_TAG, 2, false) .. "\0\3\0\0\0\1" .. bytes_from_unsigned_integer(orientation, 2, false) .. "\0\0\0\0\0\0"
end

return M
