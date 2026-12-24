-- Reads what a library file says about itself, to refuse a wrong one before anything of it runs.
--
-- library_file.read(bytes) -> a File, or nil and why not
-- library_file.check(file, architecture, provided, symbols) -> nil, or why it can't be used. provided: the names of the
--   libraries that the process has; symbols: the functions that are wanted
--
-- ELF-64, little-endian: https://refspecs.linuxfoundation.org/elf/gabi4+/contents.html
--
--: File = { machine = Number, name = String, needs = List(String), symbols = Map(String, Boolean), build = String }
--   name: what it calls itself, as in "libz.so.1". build: the id that the linker gave it, in hexadecimal, or ""
local library_file = {}

local MACHINES = { x86_64 = 62, aarch64 = 183 }
local NAMES = { [62] = "x86_64", [183] = "aarch64", [3] = "x86, 32 bits", [40] = "arm, 32 bits", [243] = "RISC-V" }
-- Kinds of sections and entries.
local DYNAMIC, SYMBOLS, NOTE = 6, 11, 7
local NEEDED, NAME = 1, 14
-- The two digits of each byte.
local HEXADECIMAL = {}
for code = 0, 255 do
	HEXADECIMAL[string.char(code)] = ("%02x"):format(code)
end

local Reader = {}
Reader.__index = Reader

-- size: 1 to 8 bytes. Outside of the file it is 0, which no part of a file that can be used is.
function Reader:number(at, size)
	--: is(at, Number); is(size, Number)
	local value = 0
	for index = size - 1, 0, -1 do
		value = value * 256 + (self.bytes:byte(at + index + 1) or 0)
	end
	return value
end

function Reader:text(at)
	--: is(at, Number)
	return self.bytes:match("^[^%z]*", at + 1) or ""
end

function library_file.read(bytes)
	--: is(bytes, String)
	if bytes:sub(1, 6) ~= "\127ELF\2\1" then
		return nil, "it's no library for a machine with 64 bits"
	end
	local reader = setmetatable({ bytes = bytes }, Reader)
	local file = { machine = reader:number(18, 2), name = "", needs = {}, symbols = {}, build = "" }
	--: is(file, File)
	local sections, count, size = reader:number(40, 8), reader:number(60, 2), reader:number(58, 2)
	if sections == 0 or count == 0 or sections + count * size > #bytes then
		return nil, "it isn't whole"
	end
	for index = 0, count - 1 do
		local at = sections + index * size
		local kind, start, length = reader:number(at + 4, 4), reader:number(at + 24, 8), reader:number(at + 32, 8)
		if start + length > #bytes and kind ~= 8 then
			return nil, "it isn't whole"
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
				-- A function or an object that is in this file, and that others can see.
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

function library_file.check(file, architecture, provided, symbols)
	--: is(file, File); is(architecture, String); is(provided, Map(String, Boolean)); is(symbols, List(String))
	if file.machine ~= MACHINES[architecture] then
		return "it is built for " .. (NAMES[file.machine] or "another machine") .. ", and this is " .. architecture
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
