-- Font files (TrueType, OpenType, collections), read a table or a part of
-- one at a time.
--
--   font_file.faces(file) -> the faces of an open file: for each its tables,
--     { [tag] = Table }. Empty for a file of another kind.
--
-- A file can change while it is open. What was read doesn't, and each read
-- stands for itself.
local memory = require("bind.memory")

local M = {}

--: local View = memory.View
-- bytes(from, count): fewer at the end of the file, nil when it can't be read.
--: File = { bytes = Method({ Number, Number }, { Optional(View), Optional(String) }),
--:     size = Method({}, { Optional(Number), Optional(String) }), close = Method({}, {}) }

-- The number of `size` bytes at offset o, or nil when v ends before.
local function number(v, o, size)
	--: is(v, View)
	if o < 0 or o + size > v:size() then return nil end
	local value = 0
	for i = o, o + size - 1 do value = value * 256 + v:get(i) end
	return value
end
M.number = number

local Table = {}
Table.__index = Table

-- Bytes [from, from + count) of the table, or nil unless it has them all.
function Table:part(from, count)
	if from < 0 or count < 0 or from + count > self.size then return nil end
	local bytes = (self.file:bytes(self.at + from, count))
	return bytes and bytes:size() == count and bytes or nil
end

-- The whole table, read once, or what there is of it.
function Table:all()
	local all = self.whole or (self.file:bytes(self.at, self.size))
	self.whole = all
	return all
end

local function new_table(file, at, size)
	return setmetatable({ file = file, at = at, size = size, whole = nil }, Table)
end
--: is_function(new_table, { File, Number, Number }, { Table })

--: Tables = Map(String, Table)

-- Where the faces start.
local function face_offsets(file)
	--: is(file, File)
	local head = file:bytes(0, 12)
	if not head or head:size() < 12 then return {} end
	local tag = head:text(0, 4)
	if tag == "\0\1\0\0" or tag == "OTTO" or tag == "true" then return { 0 } end
	local n = tag == "ttcf" and number(head, 8, 4)
	if not n or n >= 10000 then return {} end
	local starts = file:bytes(12, 4 * n)
	local offsets = {}
	for i = 1, n do
		local offset = starts and number(starts, 4 * i - 4, 4)
		if not offset then return {} end
		offsets[i] = offset
	end
	return offsets
end

function M.faces(file)
	--: is(file, File)
	local file_size = file:size() or 0
	local faces, shared = {}, {}
	--: is(faces, List(Tables))
	--: is(shared, Map(String, Table))
	for i, start in ipairs(face_offsets(file)) do
		local head = file:bytes(start, 12)
		local n = head and number(head, 4, 2) or 0
		local directory = file:bytes(start + 12, 16 * n)
		local tables = {}
		for k = 0, n - 1 do
			local at, size = directory and number(directory, 16 * k + 8, 4), directory and number(directory, 16 * k + 12, 4)
			if directory and at and size then
				local tag = directory:text(16 * k, 4)
				-- A damaged directory can name sizes that there is no memory for.
				size = math.max(0, math.min(size, file_size - at))
				-- The faces of a collection have most tables in common.
				local place = at .. ":" .. size
				local t = shared[place] or new_table(file, at, size)
				shared[place] = t
				tables[tag] = tables[tag] or t
			end
		end
		faces[i] = tables
	end
	return faces
end

local function u16(v) return string.char(math.floor(v / 256) % 256, v % 256) end
local function u32(v) return u16(math.floor(v / 65536)) .. u16(v % 65536) end

-- The tables of a font, whose directory starts at `start` in the file. at_of: where the content of each table is that is in the file already; contents and at: what follows the directories, and where the next one comes.
local function directory_of(tables, at_of, contents, at)
	--: is(tables, Map(String, String)); is(at_of, Map(String, Number)); is(contents, List(String)); is(at, Number)
	local tags = {}
	for tag in pairs(tables) do tags[#tags + 1] = tag end
	table.sort(tags)
	local directory = {} --: is(directory, List(String))
	for i, tag in ipairs(tags) do
		local bytes = tables[tag] or ""
		local own = at_of[bytes]
		if not own then
			own = at
			at_of[bytes] = at
			contents[#contents + 1] = bytes .. ("\0"):rep(-#bytes % 4)
			at = at + #bytes + -#bytes % 4
		end
		-- HarfBuzz doesn't look at the checksum.
		directory[i] = tag .. u32(0) .. u32(own) .. u32(#bytes)
	end
	return "\0\1\0\0" .. u16(#tags) .. ("\0"):rep(6) .. table.concat(directory), at
end
--: is_function(directory_of, { Map(String, String), Map(String, Number), List(String), Number }, { String, Number })

local function size_of(tables)
	--: is(tables, Map(String, String))
	local size = 12
	for _ in pairs(tables) do size = size + 16 end
	return size
end
--: is_function(size_of, { Map(String, String) }, { Number })

-- A font file of some tables.
function M.join(tables)
	--: is(tables, Map(String, String))
	local contents = {} --: is(contents, List(String))
	local directory = directory_of(tables, {}, contents, size_of(tables))
	return directory .. table.concat(contents)
end
--: is_function(M.join, { Map(String, String) }, { String })

-- A collection of fonts, each its tables. Equal tables are there once.
function M.collect(fonts)
	--: is(fonts, List(Map(String, String)))
	local start, at_of, contents, starts, directories = 12 + 4 * #fonts, {}, {}, {}, {} --: is(at_of, Map(String, Number)); is(contents, List(String)); is(starts, List(String)); is(directories, List(String))
	local at = start
	for _, tables in ipairs(fonts) do at = at + size_of(tables) end
	for i, tables in ipairs(fonts) do
		starts[i] = u32(start)
		directories[i], at = directory_of(tables, at_of, contents, at)
		start = start + size_of(tables)
	end
	return "ttcf" .. u32(65536) .. u32(#fonts) .. table.concat(starts) .. table.concat(directories) .. table.concat(contents)
end
--: is_function(M.collect, { List(Map(String, String)) }, { String })

return M
