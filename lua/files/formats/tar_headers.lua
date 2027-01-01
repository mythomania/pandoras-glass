-- Encodes the headers of tar archives: POSIX ustar, with pax headers for what does not fit (IEEE Std 1003.1-2024, "pax").
local M = {}

M.BLOCK_BYTES = 512
-- The largest number with 11 octal digits. A larger size belongs in the pax record "size".
M.MAX_USTAR_SIZE = 8 ^ 11 - 1
M.FILE_TYPE, M.HARD_LINK_TYPE, M.LINK_TYPE, M.FOLDER_TYPE = "0", "1", "2", "5"
local BLOCK_BYTES, MAX_USTAR_SIZE = M.BLOCK_BYTES, M.MAX_USTAR_SIZE

local function replace_field(header, field_offset, field_bytes)
	--: is(header, String); is(field_offset, Number); is(field_bytes, String)
	--: returns(String)
	return header:sub(1, field_offset) .. field_bytes .. header:sub(field_offset + #field_bytes + 1)
end
M.replace_field = replace_field
local function calculate_checksum(header)
	--: is(header, String)
	--: returns(Number)
	local sum = 8 * 32
	for i = 1, BLOCK_BYTES do if i <= 148 or i > 156 then sum = sum + (header:byte(i) or 0) end end
	return sum
end
M.calculate_checksum = calculate_checksum
local function header_with_checksum(header)
	--: is(header, String)
	--: returns(String)
	return replace_field(header, 148, ("%06o\0 "):format(calculate_checksum(header)))
end
M.header_with_checksum = header_with_checksum
-- Returns what fills the last block after content of this size.
local function create_padding(content_byte_count)
	--: is(content_byte_count, Number)
	--: returns(String)
	return ("\0"):rep(-content_byte_count % BLOCK_BYTES)
end
M.create_padding = create_padding

local function encode_pax_records(records)
	--: is(records, Map(String, String))
	--: returns(String)
	local record_names, encoded_records = {}, {}
	--: is(record_names, List(String)); is(encoded_records, List(String))
	for name in pairs(records) do record_names[#record_names + 1] = name end
	table.sort(record_names)
	for i, name in ipairs(record_names) do
		local record_end = " " .. name .. "=" .. (records[name] or "") .. "\n"
		-- The length includes its own digits.
		local record_byte_count = #record_end + 1
		while #tostring(record_byte_count) + #record_end > record_byte_count do record_byte_count = record_byte_count + 1 end
		encoded_records[i] = record_byte_count .. record_end
	end
	return table.concat(encoded_records)
end
M.encode_pax_records = encode_pax_records

-- Returns a header without names and without a checksum. A size above MAX_USTAR_SIZE is written as 0.
local function create_header(type_flag, mode, size, changed_at_unix_seconds)
	--: is(type_flag, String); is(mode, Number); is(size, Number); is(changed_at_unix_seconds, Number)
	--: returns(String)
	return ("\0"):rep(100) .. ("%07o\0"):format(mode) .. ("0000000\0"):rep(2) .. ("%011o\0"):format(size > MAX_USTAR_SIZE and 0 or size) .. ("%011o\0"):format(changed_at_unix_seconds) .. (" "):rep(8) .. type_flag .. ("\0"):rep(100) .. "ustar\0" .. "00" .. ("\0"):rep(247)
end
M.create_header = create_header
-- Returns the header with these names and its checksum. A pax header with the records, and with names that are too long, comes before it.
local function encode_header(header, extended_records, path, link_target)
	--: is(header, String)
	--: is(extended_records, Map(String, String))
	--: is(path, String); is(link_target, Optional(String))
	--: returns(String)
	local records = {}
	--: is(records, Map(String, String))
	for name, value in pairs(extended_records) do if name ~= "path" and name ~= "linkpath" then records[name] = value end end
	if #path > 100 then records.path = path end
	if link_target and #link_target > 100 then records.linkpath = link_target end
	local function encode_name_field(value)
		--: is(value, String)
		--: returns(String)
		value = value:sub(1, 100)
		return value .. ("\0"):rep(100 - #value)
	end
	header = replace_field(header, 0, encode_name_field(path))
	header = replace_field(header, 157, encode_name_field(link_target or ""))
	-- In the GNU format these bytes are not part of the name.
	if header:sub(258, 262) == "ustar" and header:sub(263, 263) ~= " " then header = replace_field(header, 345, ("\0"):rep(155)) end
	local pax_header = ""
	if next(records) ~= nil then
		local content = encode_pax_records(records)
		local base_name = path:gsub("/+$", ""):match("[^/]*$") or ""
		local unnamed_pax_header = replace_field(create_header("x", 420, #content, 0), 0, "PaxHeaders/" .. base_name:sub(1, 80))
		pax_header = header_with_checksum(unnamed_pax_header) .. content .. create_padding(#content)
	end
	return pax_header .. header_with_checksum(header)
end
M.encode_header = encode_header

return M
