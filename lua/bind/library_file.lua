-- Reads the headers of a library file, to refuse a wrong one before any of its code runs.
--
-- library_file.read(bytes) -> a File, or nil and why not
-- library_file.check(file, platform, provided, symbols) -> nil, or why it can't be used. provided: the names of the
--   libraries that the process has; symbols: the functions that it must have
--
-- ELF-64, little-endian: https://refspecs.linuxfoundation.org/elf/gabi4+/contents.html
-- PE32+: https://learn.microsoft.com/en-us/windows/win32/debug/pe-format
--
--: File = { system = String, machine = Number, name = String, needs = List(String), symbols = Map(String, Boolean), build = String }
--   system: "linux" or "windows". name: its own, such as "libz.so.1". build: the linker's build id in hexadecimal, or ""
local library_file = {}

local MACHINES = { ["linux-x86_64"] = 62, ["linux-aarch64"] = 183, ["windows-x86_64"] = 0x8664 }
local NAMES = { [62] = "x86_64", [183] = "aarch64", [3] = "x86, 32 bits", [40] = "arm, 32 bits", [243] = "RISC-V",
	[0x8664] = "x86_64", [0xAA64] = "aarch64", [0x14c] = "x86, 32 bits" }
-- Types of sections and entries.
local DYNAMIC, SYMBOLS, NOTE = 6, 11, 7
local NEEDED, NAME = 1, 14
-- The two digits of each byte.
local HEXADECIMAL = {}
for code = 0, 255 do
	HEXADECIMAL[string.char(code)] = ("%02x"):format(code)
end

local Reader = {}
Reader.__index = Reader

-- size: 1 to 8 bytes. Reading outside of the file returns 0, which isn't valid anywhere it matters.
function Reader:number(at, size)
	--: is(at, Number); is(size, Number)
	--: returns(Number)
	local value = 0
	for index = size - 1, 0, -1 do
		value = value * 256 + (self.bytes:byte(at + index + 1) or 0)
	end
	return value
end

function Reader:text(at)
	--: is(at, Number)
	--: returns(String)
	return self.bytes:match("^[^%z]*", at + 1) or ""
end

-- A library for Windows. header: where "PE" is
function Reader:pe(header)
	--: is(header, Number)
	local size = #self.bytes
	local file = { system = "windows", machine = self:number(header + 4, 2), name = "", needs = {}, symbols = {}, build = "" }
	--: is(file, File)
	local optional = header + 24
	if self:number(optional, 2) ~= 0x20b then
		return nil, "it isn't a library for a 64-bit machine"
	end
	local sections, count = optional + self:number(header + 20, 2), self:number(header + 6, 2)
	-- Converts an address relative to the start of the loaded library to an offset in the file. Sections are placed differently when it's loaded.
	local function place(address)
		--: is(address, Number)
		--: returns(Number)
		for index = 0, count - 1 do
			local at = sections + index * 40
			local start, length, from = self:number(at + 12, 4), self:number(at + 16, 4), self:number(at + 20, 4)
			if address >= start and address < start + length then
				return from + address - start
			end
		end
		return size
	end
	local exports, imports = self:number(optional + 112, 4), self:number(optional + 120, 4)
	if exports ~= 0 then
		local at = place(exports)
		local names = place(self:number(at + 32, 4))
		file.name = self:text(place(self:number(at + 12, 4)))
		for index = 0, math.min(self:number(at + 24, 4), 65536) - 1 do
			file.symbols[self:text(place(self:number(names + 4 * index, 4)))] = true
		end
	end
	local at = imports ~= 0 and place(imports) or size
	while self:number(at + 12, 4) ~= 0 do
		file.needs[#file.needs + 1] = self:text(place(self:number(at + 12, 4))):lower()
		at = at + 20
	end
	return file, nil
end

function library_file.read(bytes)
	--: is(bytes, String)
	if bytes:sub(1, 2) == "MZ" then
		local reader = setmetatable({ bytes = bytes }, Reader)
		local header = reader:number(60, 4)
		if bytes:sub(header + 1, header + 4) == "PE\0\0" then
			return reader:pe(header)
		end
	end
	if bytes:sub(1, 6) ~= "\127ELF\2\1" then
		return nil, "it isn't a library for a 64-bit machine"
	end
	local reader = setmetatable({ bytes = bytes }, Reader)
	local file = { system = "linux", machine = reader:number(18, 2), name = "", needs = {}, symbols = {}, build = "" }
	--: is(file, File)
	local sections, count, size = reader:number(40, 8), reader:number(60, 2), reader:number(58, 2)
	if sections == 0 or count == 0 or sections + count * size > #bytes then
		return nil, "it's incomplete"
	end
	for index = 0, count - 1 do
		local at = sections + index * size
		local kind, start, length = reader:number(at + 4, 4), reader:number(at + 24, 8), reader:number(at + 32, 8)
		if start + length > #bytes and kind ~= 8 then
			return nil, "it's incomplete"
		end
		local texts = reader:number(sections + reader:number(at + 40, 4) * size + 24, 8)
		if kind == DYNAMIC then
			for entry = start, start + length - 16, 16 do
				local tag, value = reader:number(entry, 8), reader:number(entry + 8, 8)
				if tag == NEEDED then
					file.needs[#file.needs + 1] = reader:text(texts + value)
				elseif tag == NAME then
					file.name = reader:text(texts + value)
				elseif tag == 0 then
					break
				end
			end
		elseif kind == SYMBOLS then
			for entry = start, start + length - 24, 24 do
				-- A function or object that is defined in this file and exported.
				if reader:number(entry + 6, 2) ~= 0 and reader:number(entry + 4, 1) >= 16 then
					file.symbols[reader:text(texts + reader:number(entry, 4))] = true
				end
			end
		elseif kind == NOTE and reader:text(start + 12) == "GNU" and reader:number(start + 8, 4) == 3 then
			local id = bytes:sub(start + 17, start + 16 + reader:number(start + 4, 4))
			file.build = id:gsub(".", HEXADECIMAL)
		end
	end
	return file, nil
end

function library_file.find_incompatibility(file, platform, provided, symbols)
	--: is(file, File); is(platform, String); is(provided, Map(String, Boolean)); is(symbols, List(String))
	--: returns(Optional(String))
	local system, architecture = platform:match("^(%a+)%-(.*)$")
	if file.system ~= system then
		return "it is built for " .. file.system .. ", and this is " .. (system or "")
	elseif file.machine ~= MACHINES[platform] then
		return "it is built for " .. (NAMES[file.machine] or "another machine") .. ", and this is " .. (architecture or "")
	end
	for _, name in ipairs(file.needs) do
		if not provided[name] then
			if name:find("^libc%.so%.6$") or name:find("^ld%-linux") then
				return "it needs " .. name .. ", and this LuaJIT is built for musl"
			end
			return "it needs " .. name .. ", which isn't there"
		end
	end
	for _, name in ipairs(symbols) do
		if not file.symbols[name] then
			return "it doesn't have " .. name .. ", which the header declares"
		end
	end
	return nil
end

return library_file
