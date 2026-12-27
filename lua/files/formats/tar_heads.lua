-- The headers of tar archives as they're written: POSIX ustar, with a pax header before what doesn't fit into it (IEEE Std 1003.1-2024, "pax"). For files.formats.tar, which changes
-- archives, and files.packing, which writes new ones.
--
--   heads.new_header(kind, mode, size, seconds) -> a header without names and without its sum. kind: FILE, SAME_FILE, LINK or FOLDER. size above LARGEST is written as 0, and belongs into
--     the record "size" for write_head
--   heads.write_head(header, records, path, leads_to) -> the header with these names and its sum, after a pax header with the records and what of the names doesn't fit into it
--   heads.set(header, from, field) -> the header with this field from that byte on. heads.sum_of(header), heads.summed(header) -> with its sum
--   heads.padding(count) -> what fills content of so many bytes up to whole blocks
--   heads.write_records(records) -> the content of a pax header
local M = {}

M.BLOCK = 512
-- What 11 octal digits can say.
M.LARGEST = 8 ^ 11 - 1
M.FILE, M.SAME_FILE, M.LINK, M.FOLDER = "0", "1", "2", "5"
local BLOCK, LARGEST = M.BLOCK, M.LARGEST

local function set(header, from, field)
	--: is(header, String); is(from, Number); is(field, String)
	return header:sub(1, from) .. field .. header:sub(from + #field + 1)
end
--: is_function(set, { String, Number, String }, { String })
M.set = set
local function sum_of(header)
	--: is(header, String)
	local sum = 8 * 32
	for i = 1, BLOCK do if i <= 148 or i > 156 then sum = sum + (header:byte(i) or 0) end end
	return sum
end
--: is_function(sum_of, { String }, { Number })
M.sum_of = sum_of
local function summed(header) return set(header, 148, ("%06o\0 "):format(sum_of(header))) end
--: is_function(summed, { String }, { String })
M.summed = summed
local function padding(count)
	--: is(count, Number)
	return ("\0"):rep(-count % BLOCK)
end
--: is_function(padding, { Number }, { String })
M.padding = padding

local function write_records(records)
	--: is(records, Map(String, String))
	local names, all = {}, {}
	--: is(names, List(String)); is(all, List(String))
	for name in pairs(records) do names[#names + 1] = name end
	table.sort(names)
	for i, name in ipairs(names) do
		local rest = " " .. name .. "=" .. (records[name] or "") .. "\n"
		-- The length has its own digits in it.
		local count = #rest + 1
		while #tostring(count) + #rest > count do count = count + 1 end
		all[i] = count .. rest
	end
	return table.concat(all)
end
--: is_function(write_records, { Map(String, String) }, { String })
M.write_records = write_records

local function new_header(kind, mode, size, seconds)
	--: is(kind, String); is(mode, Number); is(size, Number); is(seconds, Number)
	return ("\0"):rep(100) .. ("%07o\0"):format(mode) .. ("0000000\0"):rep(2) .. ("%011o\0"):format(size > LARGEST and 0 or size) .. ("%011o\0"):format(seconds) .. (" "):rep(8) .. kind .. ("\0"):rep(100) .. "ustar\0" .. "00" .. ("\0"):rep(247)
end
--: is_function(new_header, { String, Number, Number, Number }, { String })
M.new_header = new_header
-- The header with these names, after a pax header with what doesn't fit into it.
local function write_head(header, own, path, leads_to)
	--: is(header, String)
	--: is(own, Map(String, String))
	--: is(path, String); is(leads_to, Optional(String))
	local records = {}
	--: is(records, Map(String, String))
	for name, value in pairs(own) do if name ~= "path" and name ~= "linkpath" then records[name] = value end end
	if #path > 100 then records.path = path end
	if leads_to and #leads_to > 100 then records.linkpath = leads_to end
	local function field(value)
		--: is(value, String)
		value = value:sub(1, 100)
		return value .. ("\0"):rep(100 - #value)
	end
	header = set(header, 0, field(path))
	header = set(header, 157, field(leads_to or ""))
	-- GNU's own format has other things there, which mean nothing without the name.
	if header:sub(258, 262) == "ustar" and header:sub(263, 263) ~= " " then header = set(header, 345, ("\0"):rep(155)) end
	local before = ""
	if next(records) ~= nil then
		local content = write_records(records)
		local name = path:gsub("/+$", ""):match("[^/]*$") or ""
		local about = set(new_header("x", 420, #content, 0), 0, "PaxHeaders/" .. name:sub(1, 80))
		before = summed(about) .. content .. padding(#content)
	end
	return before .. summed(header)
end
--: is_function(write_head, { String, Map(String, String), String, Optional(String) }, { String })
M.write_head = write_head

return M
