-- The only file that uses the FFI for checked code, and the only one of lua/bind that no type checker reads: its values are
-- C's, which have no types (docs/c.md, section 6). A mistake here can corrupt memory. So it only has what can't be done
-- without them, and decides nothing: core.lua says when, and tests/bind attacks both.
--
-- raw(outside) -> what core.lua calls Raw, with its types. outside: see core.lua
--
-- What everything here relies on:
--   * Lua code can't see a cell or an address: they are in fields that no type mentions.
--   * An address is read from its object inside of the call that passes it to C. LuaJIT can free an object as soon as
--     nothing mentions it any more, even if its address is in a local.
return function(outside)
	local ffi, uncompiled = outside.ffi, outside.uncompiled
	local cast, C_string, copy = ffi.cast, ffi.string, ffi.copy
	local floor, tonumber, type = math.floor, tonumber, type
	local refuse = outside.require("bind.checks").refuse

	ffi.cdef([[
		int bind_memfd_create(const char *name, unsigned int flags) __asm__("memfd_create");
		int bind_fcntl(int fd, int command, ...) __asm__("fcntl");
		int bind_close(int fd) __asm__("close");
		int *bind_errno(void) __asm__("__errno_location");
		void *bind_memmove(void *to, const void *from, size_t n) __asm__("memmove");
		int bind_open(const char *path, int flags, ...) __asm__("open");
		long bind_read(int fd, void *bytes, size_t n) __asm__("read");
		long bind_sendfile(int to, int from, long *offset, size_t n) __asm__("sendfile");
		void *bind_mmap(void *address, size_t n, int protection, int flags, int fd, long offset) __asm__("mmap");
		int bind_munmap(void *address, size_t n) __asm__("munmap");
		typedef struct { const char *path; const uint8_t *base; const char *name; void *address; } bind_place;
		int bind_dladdr(const void *address, bind_place *place) __asm__("dladdr");
	]])
	local C = ffi.C

	-- What the texts of wrappers.lua are given as `core`. errno: where C has it, for the thread that runs Lua. LuaJIT
	-- doesn't compile ffi.errno(0).
	local tools = { none = {}, errno = C.bind_errno(), last_errno = ffi.errno }
	-- handles: holds neither its keys nor its values
	local raw = { tools = tools, uncompiled = uncompiled, handles = setmetatable({}, { __mode = "kv" }) }
	-- give() -> functions by name. In checked code, a table of any functions has no type, but a function that returns one has.
	function raw.add_tools(give)
		for name, value in pairs(give()) do
			tools[name] = value
		end
	end

	-- Addresses --------------------------------------------------------------------------------------------------------

	function raw.number_of(pointer)
		return type(pointer) == "number" and pointer or tonumber(cast("uintptr_t", pointer))
	end

	local one_byte = ffi.typeof("char[1]")
	-- Something that is collected together with the object that has it, and calls f then.
	function raw.guard(f)
		return ffi.gc(one_byte(), f)
	end
	function raw.unguard(guard)
		ffi.gc(guard, nil)
	end

	function raw.copy(memory, address, count)
		copy(memory.p, address, count)
	end
	function raw.clear(memory, count)
		ffi.fill(memory.p, count)
	end
	-- What the struct at an address says in one of its fields.
	function raw.field(layout, address, name)
		return tonumber(cast(layout.pointer, address)[name])
	end
	function raw.string_of(address, count)
		return C_string(address, count)
	end
	-- A place in a memory, in bytes from the start of an element.
	function raw.place(memory, index, offset)
		return cast("char *", memory.p + index) + offset
	end
	function raw.put(place, text, room)
		ffi.fill(place, room)
		copy(place, text, #text)
	end

	-- A text of C's, or nil.
	function tools.string_at(address)
		if address ~= nil then
			return C_string(address)
		end
	end

	-- Keeps something alive as long as a cell.
	function raw.anchor(cell, value)
		cell.anchor = value
	end

	-- Memory -----------------------------------------------------------------------------------------------------------

	local NO_LINKS = {}
	-- base: keeps the bytes alive.
	local function new_memory(layout, p, size, base, store)
		return setmetatable({ layout = layout, p = p, length = size, base = base, store = store, links = layout.links and {} or NO_LINKS },
			layout.class)
	end

	-- One that C gave the address of.
	function raw.memory_at(layout, address, size, base, store)
		return new_memory(layout, cast(layout.pointer, address), size, base, store)
	end
	-- A new one, all zeros.
	function raw.new_memory(layout, size, store)
		-- One more, so that the address of an empty one is ours too.
		local base = layout.array(size + 1)
		store.anchor = base
		return new_memory(layout, cast(layout.pointer, base), size, base, store)
	end
	-- One struct that has another size in bytes than its declaration.
	function raw.new_whole(layout, extent, store)
		local base = ffi.new("uint8_t[?]", math.max(extent, layout.size))
		store.anchor = base
		return new_memory(layout, cast(layout.pointer, base), 1, base, store)
	end
	-- What an array of these is in C, if it isn't one: words of 64 bits, as many as words(size) says.
	function raw.set_array(layout, words)
		layout.array = function(size)
			return ffi.new("uint64_t[?]", words(size))
		end
	end

	-- What memory of all layouts has.
	local function add_common(class, layout)
		class.__index = class
		function class:size()
			return self.length
		end
		if layout.links or layout.records then
			return
		end
		function class:part(from, count)
			from, count = tools.range(self, from, count)
			-- `base` is the whole, so that this lives as long, with its guard.
			return new_memory(layout, self.p + from, count, self, self.store)
		end
		function class:copy(to, source, from, count)
			if type(source) ~= "table" or source.layout ~= layout then
				refuse(layout.name, "another one", source)
			end
			from, count = tools.range(source, from, count)
			to = tools.range(self, to, count)
			tools.writable(self)
			-- They may overlap.
			C.bind_memmove(self.p + to, source.p + from, count * layout.size)
		end
	end

	-- Those of numbers.
	local function add_plain(class, layout, bytes)
		local exact = layout.wide and tools.exact
		function class:get(i)
			if not (i >= 0 and i < self.length) then
				tools.out_of_range(self, i)
			end
			return self.p[i]
		end
		if exact then
			function class:get(i)
				if not (i >= 0 and i < self.length) then
					tools.out_of_range(self, i)
				end
				return exact(self.p[i])
			end
		end
		function class:set(i, v)
			if self.store.count ~= 0 then
				tools.writable(self)
			end
			if not (i >= 0 and i < self.length) then
				tools.out_of_range(self, i)
			end
			self.p[i] = v
		end
		-- `count` elements from `from`, all to the same number.
		function class:fill(from, count, v)
			from, count = tools.range(self, from, count)
			tools.writable(self)
			local p = self.p
			for i = from, from + count - 1 do
				p[i] = v
			end
		end
		function class:bytes()
			return new_memory(bytes, cast(bytes.pointer, self.p), self.length * layout.size, self, self.store)
		end
		if layout == bytes then
			function class:text(from, count)
				from, count = tools.range(self, from, count)
				return C_string(self.p + from, count)
			end
			-- As a part, but its type in memory.lua is that of what can only be read, which can be a part of either.
			class.view = class.part
			function class:put(to, text)
				if type(text) ~= "string" then
					refuse("put", "a String", text)
				end
				to = tools.range(self, to, #text)
				tools.writable(self)
				copy(self.p + to, text, #text)
			end
		end
	end

	-- A number of 64 bits, which C may give and a Number can't tell from its neighbors.
	local EXACT = 2 ^ 53 - 1
	function tools.exact(value)
		local result = tonumber(value)
		if not (result <= EXACT and result >= -EXACT) then
			error("C gave " .. tostring(value) .. ", which is too large for a Number", 3)
		end
		return result
	end

	-- The memories of plain numbers, which all libraries share.
	local plain = {}
	raw.plain = plain
	for name, element in pairs({ Bytes = "uint8_t", Int16s = "int16_t", UInt16s = "uint16_t", Int32s = "int32_t",
		UInt32s = "uint32_t", Int64s = "int64_t", UInt64s = "uint64_t", Floats = "float", Doubles = "double" }) do
		plain[name] = { name = name, size = ffi.sizeof(element), wide = element:find("64") ~= nil, class = {},
			array = ffi.typeof(element .. "[?]"), pointer = ffi.typeof(element .. " *") }
		add_common(plain[name].class, plain[name])
	end
	for _, layout in pairs(plain) do
		add_plain(layout.class, layout, plain.Bytes)
	end
	-- `count` numbers of 32 bits from the start of a memory, for records.lua.
	function raw.words(memory, count, store)
		return new_memory(plain.Int32s, cast(plain.Int32s.pointer, memory.p), count, memory, store)
	end
	function raw.view(text, store)
		return new_memory(plain.Bytes, cast(plain.Bytes.pointer, text), #text, text, store)
	end
	-- The methods of memory for a struct with handles after it.
	function raw.add_records(layout, set_handles, get_handles)
		layout.class.set_handles, layout.class.get_handles = set_handles, get_handles
	end
	-- A descriptor is its own address.
	function raw.address(number)
		return number
	end

	-- What the texts of wrappers.lua call with values of several types ------------------------------------------------

	-- Their arguments, without those that are nil.
	function tools.list(...)
		local list = {}
		for index = 1, select("#", ...) do
			list[#list + 1] = (select(index, ...))
		end
		return list
	end
	-- What goes into a field with an address or a handle.
	function tools.put_link(label, memory, index, link, value, library)
		if link.how == "handle" then
			return raw.core.put_handle(label, memory, index, link, value, library)
		end
		return raw.core.put_memory(label, memory, index, link, value, library)
	end
	function tools.get_link(memory, index, link)
		local own = memory.links[floor(index)]
		return own and (link.how == "handle" and own.handles or own.memories)[link.name]
	end
	-- given: { memory, is_written, reads, ... }: three for each, the first false if there is none
	function tools.separate(label, given)
		local list = {}
		for index = 1, #given, 3 do
			if given[index] then
				list[#list + 1] = { memory = given[index], is_written = given[index + 1], reads = given[index + 2] }
			end
		end
		return raw.core.separate(label, list)
	end
	-- What a call is given: cells, handles, memories, and texts, which have none.
	local function sorted(given)
		local own, handles, memories = {}, {}, {}
		for _, value in ipairs(given) do
			if type(value) ~= "string" then
				local list = value.keeps and own or value.layout and memories or handles
				list[#list + 1] = value
			end
		end
		return own, handles, memories
	end

	-- Calls that call back ---------------------------------------------------------------------------------------------

	-- Calls C while callbacks may be called.
	local function call_back(library, f, given, ...)
		local call = raw.core.begin(library, given, sorted(given))
		local result = f(...)
		local number = ffi.errno()
		raw.core.finish(call)
		ffi.errno(number)
		return result
	end
	uncompiled(call_back)
	-- What to call in place of a C function that may call back: LuaJIT's compiled code can't be. given: a list of what C is
	-- given
	function tools.calling(library, f, given)
		return function(...)
			return call_back(library, f, given, ...)
		end
	end

	-- The address of a function for C that calls f through `convert`, or nil if there's no room for more.
	function raw.callback(library, type_, f, convert, answer)
		local function called(...)
			local call, shown = raw.core.enter()
			if not call then
				return answer
			end
			local ok, result = pcall(convert, f, shown, ...)
			raw.core.leave(call, shown, not ok, result)
			if ok then
				return result
			end
			return answer
		end
		uncompiled(called, true)
		-- LuaJIT has room for some hundred.
		local ok, pointer = pcall(cast, library.type(type_), called)
		return ok and pointer or nil
	end
	function raw.free_callback(pointer)
		pointer:free()
	end

	-- Files ------------------------------------------------------------------------------------------------------------

	-- Eight bytes at a time. before: what came out for those before these
	local function mix(before, words, count)
		local value = before
		for index = 0, count - 1 do
			value = bit.bxor(value, words[index]) * 0x9E3779B97F4A7C15ULL
			value = bit.bxor(value, bit.rshift(value, 32))
		end
		return value
	end

	local START, READ_AND_CLOEXEC = 0xCBF29CE484222325ULL, 0x80000
	local ROOM = 65536
	local room = ffi.new("uint64_t[?]", ROOM / 8)
	local uint64 = ffi.typeof("uint64_t")

	function raw.digest(path)
		local fd = C.bind_open(path, READ_AND_CLOEXEC)
		if fd < 0 then
			return ""
		end
		local value, size, filled = START, 0, 0
		repeat
			local count = tonumber(C.bind_read(fd, cast("char *", room) + filled, ROOM - filled))
			filled = filled + math.max(count, 0)
			if filled == ROOM or count <= 0 then
				ffi.fill(cast("char *", room) + filled, -filled % 8)
				value = mix(value, room, math.ceil(filled / 8))
				size, filled = size + filled, 0
			end
		until count <= 0
		C.bind_close(fd)
		room[0] = uint64(size)
		return bit.tohex(mix(value, room, 1), 16)
	end

	-- A program that could write to a library that is loaded would write our code. So it's loaded from a file that is only
	-- in memory, and sealed.
	function raw.open(path, name)
		local CLOEXEC_AND_SEALING, ADD_SEALS, ALL_SEALS = 3, 1033, 15
		local READ, PRIVATE = 1, 2
		local from = C.bind_open(path, READ_AND_CLOEXEC)
		if from < 0 then
			return nil
		end
		local fd = C.bind_memfd_create(name, CLOEXEC_AND_SEALING)
		local size, count = 0, 0
		repeat
			count = fd < 0 and -1 or tonumber(C.bind_sendfile(fd, from, nil, 2 ^ 30))
			size = size + math.max(count, 0)
		until count <= 0
		C.bind_close(from)
		if count < 0 or C.bind_fcntl(fd, ADD_SEALS, cast("int", ALL_SEALS)) ~= 0 then
			C.bind_close(fd)
			error("the library " .. name .. " can't be copied to protected memory", 0)
		end
		local file = {}
		-- Runs f with the address of the content.
		local function with_content(f)
			local content = size > 0 and C.bind_mmap(nil, size, READ, PRIVATE, fd, 0)
			if not content or cast("intptr_t", content) == -1 then
				return ""
			end
			local result = f(content)
			C.bind_munmap(content, size)
			return result
		end
		-- The last bytes of a library that aren't eight are left out. They are in its table of sections.
		file.digest = with_content(function(content)
			return bit.tohex(mix(START, cast("const uint64_t *", content), floor(size / 8)), 16)
		end)
		function file.bytes()
			return with_content(function(content)
				return C_string(content, size)
			end)
		end
		function file.close()
			C.bind_close(fd)
			fd = -1
		end
		function file.load()
			local ok, loaded = pcall(ffi.load, "/proc/self/fd/" .. fd)
			file.close()
			if not ok then
				error("the library " .. name .. " can't be loaded: " .. tostring(loaded), 0)
			end
			return loaded
		end
		return file
	end

	-- Bytes of the C library as it is in memory, from its start. nil if nobody knows where that is.
	function raw.libc_image()
		local place = ffi.new("bind_place")
		if C.bind_dladdr(cast("const void *", C.bind_memmove), place) == 0 then
			return nil
		end
		return function(from, count)
			return C_string(place.base + from, count)
		end
	end

	-- Libraries --------------------------------------------------------------------------------------------------------

	-- What the texts of wrappers.lua are given as `library`, still empty. loaded: of file.load, or nil for what is in the
	-- process. number: another one for each
	function raw.new_library(loaded, number)
		local prefix = "bind" .. number .. "_"
		loaded = loaded or C
		return { kinds = {}, layouts = {}, endings = {}, empties = {}, callbacks = {}, callback_count = 0, through_count = 0, texts = {},
			declare = function(text)
				ffi.cdef((text:gsub("@", prefix)))
			end,
			-- "@name" as LuaJIT's type of that name; other names are C's own.
			type = function(name)
				return ffi.typeof((name:gsub("@", prefix)))
			end,
			find = function(name)
				return loaded[prefix .. name]
			end }
	end
	function raw.empty(library, name)
		return library.find(name)()
	end

	-- The layout that a text of wrappers.lua describes.
	function raw.layout(name, text, library)
		local layout = outside.compile(text, "=" .. name)(tools, library)
		local own_type = layout.type
		layout.array = ffi.typeof("$[?]", own_type)
		layout.pointer = ffi.typeof("$ *", own_type)
		if ffi.sizeof(own_type) ~= layout.size then
			error("LuaJIT gives " .. name .. " " .. ffi.sizeof(own_type) .. " bytes, and not " .. layout.size, 0)
		end
		for field, offset in pairs(layout.offsets) do
			if ffi.offsetof(own_type, field) ~= offset then
				error("LuaJIT puts " .. field .. " of " .. name .. " in another place than " .. offset, 0)
			end
		end
		add_common(layout.class, layout)
		return layout
	end

	-- The wrapper that a text describes. Compiling one takes a tenth of a millisecond, and a program seldom calls all it
	-- could, so that waits for the first call, before which `started` is called.
	function raw.wrapper(name, text, library, started)
		local wrapper
		return function(...)
			if not wrapper then
				started()
				wrapper = outside.compile(text, "=" .. name)(tools, library)
			end
			return wrapper(...)
		end
	end

	-- What bind/memory.lua says. make(layout, size), view(text): core.lua's
	function raw.memories(make, view)
		local memory = { view = view }
		for name, layout in pairs(plain) do
			memory[name] = function(size)
				return make(layout, size)
			end
		end
		function memory.words(text)
			local words = make(plain.UInt32s, floor(#text / 4))
			copy(words.p, text, words.length * 4)
			return words
		end
		return memory
	end

	-- What is made at run time has no types in the files that make it. These three use it ------------------------------

	-- What a function without parameters returns, such as the version of a library.
	function raw.result_of(call)
		return call()
	end
	-- is_channel(descriptor) -> whether it's of a pipe or a socket. loaded: the C library, as core.load gives it
	function raw.channel_test(loaded, constants)
		local stat, buffer = loaded.calls.stat, loaded.new.stat(1)
		return function(number)
			if not stat("/proc/self/fd/" .. ("%d"):format(number), buffer) then
				return false
			end
			local kind = bit.band(buffer:get_st_mode(0), constants.S_IFMT)
			return kind == constants.S_IFIFO or kind == constants.S_IFSOCK
		end
	end
	-- One table with functions, `new`, and constants, which constant_of(name) gives when they are first used.
	function raw.all(library_name, functions, new, constant_of)
		functions.new = new
		return setmetatable(functions, { __index = function(_, name)
			local value = constant_of(name)
			if not value then
				error("nothing in " .. library_name .. " is called " .. tostring(name), 2)
			end
			functions[name] = value
			return value
		end })
	end

	return raw
end
