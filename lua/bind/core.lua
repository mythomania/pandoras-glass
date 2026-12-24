-- The only file that uses the FFI for checked code: memory, callbacks, and the loading of libraries. It is on trust: a
-- mistake here can corrupt memory, and no type checker sees it. docs/c.md, "What the rules assume", says what it has to
-- keep true, and tests/bind attacks it. What needs no FFI is in checked files: which things live how long (cells.lua),
-- plain values (checks.lua), and the text of the wrappers, which call C with the functions below (wrappers.lua).
--
-- core(outside) -> { load, view, count, open, digest, libc_build, is_in_use }. outside:
--   ffi; uncompiled(f): makes LuaJIT run f in its interpreter; compile(source, name) -> a function; require(name)
-- load(library, file, name, is_channel) -> { calls = { [name] = function }, new = { [layout] = function(n) } }.
--   library: what wrappers.lua makes of a plan; file: from `open`, or nil for what the process has already; name: for
--   messages; is_channel(number) -> whether that descriptor is a pipe or a socket
-- open(path, name) -> a file of a library, copied to where nobody can change it, or nil if there is none: { digest,
--   bytes() -> what is in it, close() }
-- digest(path) -> 16 characters that nearly always differ if the content of a file does, or "" if there is none. It
--   finds mistakes; somebody who wants to can make two files with the same
-- libc_build() -> the build id of the C library that this process runs with, or ""
-- view(s) -> the bytes of a String, to read
-- count() -> how many C objects there are that somebody has or keeps, for tests
-- is_in_use: whether any C function was called by a wrapper
--
-- What everything here relies on:
--   * Lua code can't see a cell or an address: they are in fields that no type mentions.
--   * An address is read from its object inside of the call that passes it to C. LuaJIT can free an object as soon as
--     nothing mentions it any more, even if its address is in a local.
local NONE = {}
-- Calls of C inside of callbacks inside of calls. LuaJIT has a limit of its own, whose error would go through C.
local DEEPEST = 30
-- The largest integer up to which a Number tells each from the next.
local EXACT = 2 ^ 53 - 1

return function(outside)
	local ffi, uncompiled = outside.ffi, outside.uncompiled
	local cast, C_string, fill, copy = ffi.cast, ffi.string, ffi.fill, ffi.copy
	local floor, tonumber, type = math.floor, tonumber, type
	local checks, make_records = outside.require("bind.checks"), outside.require("bind.records")
	local refuse = checks.refuse

	local core = {}
	-- The cells of objects by their address.
	local objects = {}
	local cells
	local one_byte = ffi.typeof("char[1]")
	-- Something that is collected together with the object that has it.
	local function guard(cell)
		return ffi.gc(one_byte(), function()
			cells.note_gone(cell)
		end)
	end
	cells = outside.require("bind.cells")({
		guard = guard,
		unguard = function(guard_) ffi.gc(guard_, nil) end,
		handles = setmetatable({}, { __mode = "kv" }),
		number_of = function(pointer)
			return type(pointer) == "number" and pointer or tonumber(cast("uintptr_t", pointer))
		end,
	})
	uncompiled(cells.drop)

	-- What the texts of wrappers.lua are given as `core`.
	local tools = { none = NONE }
	for _, one in ipairs({ checks, cells }) do
		for name, value in pairs(one) do
			tools[name] = value
		end
	end

	-- Memory -----------------------------------------------------------------------------------------------------------

	-- A memory: { layout, store, p, length, base, links?, extent? }. store: its cell; while C has it, or it is read-only, its
	-- count isn't 0. p: the first element. length: in elements. base: keeps the bytes alive.
	-- extent: how many bytes there are, for one struct that isn't as large as its declaration.
	-- links[index][field]: what Lua put into a field that holds an address or a handle

	local function out_of_range(memory, index)
		error("index " .. (type(index) == "number" and ("%.17g"):format(index) or type(index)) .. " in a "
			.. memory.layout.name .. " with a size of " .. ("%d"):format(memory.length), 4)
	end

	function tools.index(memory, index)
		if not (index >= 0 and index < memory.length) then
			out_of_range(memory, index)
		end
	end

	-- An index into an array inside of a struct, which has a fixed length.
	function tools.within(index, count)
		if not (index >= 0 and index < count) then
			error(("index %.17g in an array with a size of %d"):format(index, count), 3)
		end
	end

	function tools.writable(memory)
		if memory.store.count ~= 0 then
			error("this " .. memory.layout.name .. " can only be read" .. (memory.store.pointer and "" or ", as C uses it"), 3)
		end
	end
	local writable = tools.writable

	local function check_range(memory, from, count)
		if not (from >= 0 and count >= 0 and from + count <= memory.length) then
			error(("%.17g elements from %.17g in a %s with a size of %d"):format(count, from, memory.layout.name, memory.length), 3)
		end
		return floor(from), floor(count)
	end

	local function new_memory(layout, p, size, base, store)
		return setmetatable({ layout = layout, p = p, length = size, base = base, store = store, links = layout.links and {} },
			layout.class)
	end

	local function allocate(layout, size)
		if type(size) ~= "number" or not (size >= 0 and size < 2 ^ 31 / layout.size - 1) then
			error("a " .. layout.name .. " can't have a size of " .. tostring(size), 3)
		end
		size = floor(size)
		-- One more, so that the address of an empty one is ours too.
		local base = layout.array(size + 1)
		local store = cells.new()
		store.anchor = base
		local memory = new_memory(layout, cast(layout.pointer, base), size, base, store)
		if layout.start then
			layout.start(memory.p, size)
		end
		return memory
	end

	-- A copy of what C shows us.
	function tools.copied(layout, address, size)
		local memory = allocate(layout, size)
		if memory.length > 0 then
			copy(memory.p, address, memory.length * layout.size)
		end
		return memory
	end

	-- The same for one struct that says its size in bytes itself, which can be less or more than its declaration.
	function tools.copied_whole(layout, address, size_field)
		local extent = tonumber(cast(layout.pointer, address)[size_field])
		if extent < layout.smallest then
			error("C says that its " .. layout.name .. " has " .. extent .. " bytes, which is less than its fields need", 3)
		end
		local base = ffi.new("uint8_t[?]", math.max(extent, layout.size))
		copy(base, address, extent)
		local store = cells.new()
		store.anchor = base
		local memory = new_memory(layout, cast(layout.pointer, base), 1, base, store)
		memory.extent = extent
		return memory
	end

	-- Memory of C's, to read, as long as its owners live.
	function tools.window(layout, address, size, owners)
		local store = cells.new(address)
		for index = 1, #owners do
			if owners[index].is_shown then
				return tools.copied(layout, address, size)
			end
			cells.keep(store, owners[index])
		end
		store.count = store.count + 1
		return new_memory(layout, cast(layout.pointer, address), size, guard(store), store)
	end

	-- What memory of all layouts has.
	local function add_common(class, layout)
		function class:size()
			return self.length
		end
		if layout.links or layout.records then
			return
		end
		function class:part(from, count)
			from, count = check_range(self, from, count)
			-- `base` is the whole, so that this lives as long, with its guard.
			return new_memory(layout, self.p + from, count, self, self.store)
		end
		function class:copy(to, source, from, count)
			if type(source) ~= "table" or source.layout ~= layout then
				refuse(layout.name, "another one", source)
			end
			from, count = check_range(source, from, count)
			to = check_range(self, to, count)
			writable(self)
			-- They may overlap.
			layout.move(self.p + to, source.p + from, count * layout.size)
		end
	end

	-- Those of numbers.
	local function add_plain(class, layout, bytes)
		local exact = layout.wide and tools.exact
		function class:get(i)
			if not (i >= 0 and i < self.length) then
				out_of_range(self, i)
			end
			return self.p[i]
		end
		if exact then
			function class:get(i)
				if not (i >= 0 and i < self.length) then
					out_of_range(self, i)
				end
				return exact(self.p[i])
			end
		end
		function class:set(i, v)
			if self.store.count ~= 0 then
				writable(self)
			end
			if not (i >= 0 and i < self.length) then
				out_of_range(self, i)
			end
			self.p[i] = v
		end
		-- `count` elements from `from`, all to the same number.
		function class:fill(from, count, v)
			from, count = check_range(self, from, count)
			writable(self)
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
				from, count = check_range(self, from, count)
				return C_string(self.p + from, count)
			end
			-- As a part, but its type in memory.lua is that of what can only be read, which can be a part of either.
			class.view = class.part
			function class:put(to, text)
				if type(text) ~= "string" then
					refuse("put", "a String", text)
				end
				to = check_range(self, to, #text)
				writable(self)
				copy(self.p + to, text, #text)
			end
		end
	end

	-- That a parameter is a memory with at least so many elements.
	function tools.memory(label, layout, value, least)
		if type(value) ~= "table" or value.layout ~= layout then
			refuse(label, "a " .. layout.name, value)
		elseif value.length < least then
			error(label .. ": at least " .. least .. " elements expected, not " .. value.length, 3)
		end
	end

	local function add_regions(list, memory, is_written, reads, prefix)
		list[#list + 1] = { from = tonumber(cast("uintptr_t", memory.p)),
			size = memory.layout.records and memory.layout.records.room(memory) or memory.length * memory.layout.size,
			is_written = is_written }
		for index = 0, memory.links and memory.length - 1 or -1 do
			for _, link in ipairs(memory.layout.links) do
				local value = memory.links[index] and memory.links[index][link.name]
				if value and link.how == "memory" then
					local path = prefix .. link.name
					add_regions(list, value, not (link.reads or reads[path]), reads, path .. ".")
				end
			end
		end
	end

	-- That no two memories overlap, if C writes to one of them. given: { memory, is_written, reads, ... }: three for each
	function tools.separate(label, given)
		local list = {}
		for index = 1, #given, 3 do
			if given[index] then
				add_regions(list, given[index], given[index + 1], given[index + 2], "")
			end
		end
		for index, one in ipairs(list) do
			for other = 1, index - 1 do
				local two = list[other]
				if (one.is_written or two.is_written) and one.size > 0 and two.size > 0 and one.from < two.from + two.size
					and two.from < one.from + one.size then
					error(label .. ": C writes to one of two memories that overlap", 3)
				end
			end
		end
	end

	-- A number of 64 bits, which C may give and a Number can't tell from its neighbors.
	function tools.exact(value)
		local result = tonumber(value)
		if not (result <= EXACT and result >= -EXACT) then
			error("C gave " .. tostring(value) .. ", which is too large for a Number", 3)
		end
		return result
	end

	-- A text of C's, or nil.
	function tools.string_at(address)
		if address ~= nil then
			return C_string(address)
		end
	end

	-- A String that C keeps, as a cell.
	function tools.kept_text(text)
		local cell = cells.new()
		cell.anchor = text
		return cell
	end

	-- Structs ----------------------------------------------------------------------------------------------------------

	-- count bytes of a struct, at an offset; is_text: only up to a zero.
	function tools.bytes_at(memory, index, offset, count, is_text)
		local most = memory.extent and math.max(memory.extent - offset, 0) or count
		local whole = C_string(cast("const char *", memory.p + index) + offset, most)
		return is_text and whole:match("^[^%z]*") or whole
	end

	-- Writes a String into a field, with zeros after it.
	function tools.put_bytes(label, memory, index, offset, count, text, is_text)
		-- C needs a zero at the end of a text.
		local most = is_text and count - 1 or count
		if type(text) ~= "string" or #text > most then
			error(label .. ": a String of at most " .. most .. " bytes expected", 3)
		elseif is_text then
			checks.text(label, text)
		end
		local place = cast("char *", memory.p + index) + offset
		fill(place, count)
		copy(place, text, #text)
	end

	-- That a text ends before its field does.
	function tools.ends(label, memory, index, offset, count)
		if not C_string(cast("const char *", memory.p + index) + offset, count):find("%z") then
			error(label .. ": this text has no end, as C wrote it", 3)
		end
	end

	-- What Lua puts into a field with an address or a handle. It gets to C in `connect`.
	function tools.put_link(label, memory, index, link, value, library)
		if value ~= nil and link.how == "handle" then
			cells.handle(label, library.kinds[link.kind], value)
		elseif value ~= nil then
			tools.memory(label, library.layouts[link.memory], value, 0)
		end
		index = floor(index)
		local own = memory.links[index] or {}
		memory.links[index] = own
		own[link.name] = value
	end

	function tools.get_link(memory, index, link)
		local own = memory.links[floor(index)]
		return own and own[link.name]
	end

	-- Puts addresses and lengths into a struct, just before C gets it. is_read: whether C reads it. reads: paths of what C
	-- only reads. Everything that is checked here can have changed since Lua put it there.
	function tools.connect(label, memory, is_read, reads, library, prefix)
		local layout, p = memory.layout, memory.p
		prefix = prefix or ""
		if is_read and layout.check then
			layout.check(label, memory)
		end
		for index = 0, layout.links and memory.length - 1 or -1 do
			for _, link in ipairs(layout.links) do
				local value = memory.links[index] and memory.links[index][link.name]
				local path = prefix .. link.name
				if not value then
					if not link.nullable then
						error(label .. ": " .. path .. " has to be set", 3)
					end
					link.write(p, index, nil, 0)
				elseif link.how == "handle" then
					cells.handle(label .. "." .. path, library.kinds[link.kind], value)
					link.write(p, index, value.cell.pointer)
				else
					local only_reads = link.reads or reads[path] == true
					if not only_reads or value.links then
						writable(value)
					end
					local size = value.length * link.scale
					if value.layout.records then
						size = value.layout.records.prepare(value, only_reads, label)
					else
						tools.connect(label, value, true, reads, library, path .. ".")
					end
					if size > link.most then
						error(label .. ": " .. path .. " is too large", 3)
					end
					link.write(p, index, value.p, size)
				end
			end
		end
	end

	-- Reads the handles that C put behind a struct. has_worked: whether C wrote anything
	function tools.settle(memory, reads, has_worked, prefix)
		for index = 0, memory.links and memory.length - 1 or -1 do
			for _, link in ipairs(memory.layout.links) do
				local value = memory.links[index] and memory.links[index][link.name]
				local path = (prefix or "") .. link.name
				if value and link.how == "memory" and not (link.reads or reads[path]) then
					if value.layout.records then
						value.layout.records.take(value, has_worked and link.length(memory.p, index) or 0)
					else
						tools.settle(value, reads, has_worked, path .. ".")
					end
				end
			end
		end
	end

	-- Calls that call back ---------------------------------------------------------------------------------------------

	-- The calls that run now, the innermost last: { given, failed?, message? }. given: the cells that C may use
	local running = {}
	-- An error of a callback that C called when nothing ran, as when it frees something.
	local stray
	-- The call that ended last, if a callback failed in it. Its wrapper raises that, once it has noted what C did.
	local failed
	function tools.raise()
		local call = failed
		failed = nil
		if call then
			error(call.message, 0)
		end
	end

	-- Fails if there's too little room on the stack for what has to work between C and Lua.
	local function make_room(depth)
		return depth > 0 and make_room(depth - 1) + 1 or 0
	end

	function tools.list(...)
		local list = {}
		for index = 1, select("#", ...) do
			list[#list + 1] = (select(index, ...))
		end
		return list
	end

	-- The cells of what a call was given: handles, memories and what is in them.
	local function add_cells(list, value)
		list[#list + 1] = value.keeps and value or value.cell or value.store
		for _, own in pairs(value.links or NONE) do
			for _, link in pairs(own) do
				add_cells(list, link)
			end
		end
		for _, handle in ipairs(value.handles or NONE) do
			add_cells(list, handle)
		end
	end

	-- Calls C while callbacks may be called.
	local function call_back(library, f, given, ...)
		if #running >= DEEPEST then
			error("too many calls of C inside of callbacks", 3)
		end
		make_room(40)
		cells.sweep()
		failed = nil
		local list = {}
		for _, value in ipairs(given) do
			add_cells(list, value)
		end
		local used = {}
		for index, cell in ipairs(list) do
			used[index] = cell
		end
		for callback in pairs(library.callbacks) do
			used[#used + 1] = callback
		end
		used = cells.enter(used)
		-- What C shows to a callback can need anything that the call was given, or that a callback is connected to.
		local call = { given = used, anchors = given }
		running[#running + 1] = call
		local result = f(...)
		local number = ffi.errno()
		running[#running] = nil
		cells.leave(used)
		failed, stray = call.failed and call or stray, nil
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

	-- A Lua function that C keeps, as a cell. convert(f, shown, ...) calls f with what C's arguments are in Lua, and returns
	-- what C gets. answer: what it gets after an error
	-- is_through: C only calls it in calls that are given what it's connected to
	function tools.callback(library, label, type_, f, convert, answer, is_through)
		if type(f) ~= "function" then
			refuse(label, "a function", f)
		end
		local function called(...)
			local call = running[#running]
			if not call then
				call = {}
				stray = stray or call
			end
			if call.failed then
				return answer
			end
			local shown = { given = call.given or NONE }
			local ok, result = pcall(convert, f, shown, ...)
			cells.hide(shown)
			if ok then
				return result
			end
			call.failed, call.message = true, result
			return answer
		end
		uncompiled(called, true)
		-- LuaJIT has room for some hundred.
		local ok, pointer = pcall(cast, library.type(type_), called)
		if not ok then
			error(label .. ": too many callbacks are kept at once", 3)
		end
		local cell = cells.new(pointer)
		local count = is_through and "through_count" or "callback_count"
		library[count] = library[count] + 1
		cell.leads_back, library.callbacks[cell] = is_through, not is_through or nil
		cell.ending = { symbol = "", call = function()
			library.callbacks[cell], library[count] = nil, library[count] - 1
			pointer:free()
		end }
		return cell
	end

	-- An object that a callback was given.
	function tools.shown(shown, kind, pointer, is_new)
		if pointer ~= nil then
			return cells.show(kind, pointer, is_new, shown.given, shown)
		end
	end

	-- C writes to a descriptor. If it is of a file, that may be one that is loaded, or our own memory.
	local is_channel
	function tools.channel(label, handle)
		local cell = handle.cell
		if not cell.is_writable then
			if not is_channel or not is_channel(cell.pointer) then
				error(label .. ": this " .. handle.kind.name
					.. " can only be read: it's neither new nor a pipe or a socket", 3)
			end
			cell.is_writable = true
		end
	end

	-- One struct with handles after it, see records.lua. Its size is the number of handles that there is room for.
	local function add_records(class, layout, ints, kind, ending)
		local records = make_records(layout.records)
		layout.array = function(size)
			return ffi.new("uint64_t[?]", records.room(size) / 8)
		end
		function layout.records.room(memory)
			return records.room(memory.length)
		end
		local function words_of(memory)
			return new_memory(ints, cast(ints.pointer, memory.p), records.room(memory.length) / 4, memory, cells.new())
		end
		function class:set_handles(list)
			writable(self)
			if #list > self.length then
				out_of_range(self, #list)
			end
			local own = {}
			for index, handle in ipairs(list) do
				cells.handle("set_handles", kind, handle)
				own[index] = handle
			end
			self.handles = own
		end
		function class:get_handles()
			local list = {}
			for index, handle in ipairs(self.handles or NONE) do
				list[index] = handle
			end
			return list
		end
		function layout.records.prepare(memory, is_sent, label)
			fill(memory.p, records.room(memory.length))
			if not is_sent then
				return records.room(memory.length)
			end
			local numbers = {}
			for index, handle in ipairs(memory.handles or NONE) do
				cells.handle(label, kind, handle)
				numbers[index] = handle.cell.pointer
			end
			return records.write(words_of(memory), numbers)
		end
		function layout.records.take(memory, length)
			memory.handles = {}
			for index, number in ipairs(records.read(words_of(memory), math.min(length, records.room(memory.length)))) do
				memory.handles[index] = cells.object(kind, number, ending, false, NONE, NONE)
			end
		end
	end


	-- Libraries --------------------------------------------------------------------------------------------------------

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
	-- Where C has errno, for the thread that runs Lua. LuaJIT doesn't compile ffi.errno(0).
	tools.errno = C.bind_errno()
	tools.last_errno = ffi.errno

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

	function core.digest(path)
		--: is(path, String)
		local fd = C.bind_open(path, READ_AND_CLOEXEC)
		if fd < 0 then
			return ""
		end
		local value, size, filled = START, 0, 0
		repeat
			local count = tonumber(C.bind_read(fd, cast("char *", room) + filled, ROOM - filled))
			filled = filled + math.max(count, 0)
			if filled == ROOM or count <= 0 then
				fill(cast("char *", room) + filled, -filled % 8)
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
	function core.open(path, name)
		--: is(path, String); is(name, String)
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

	-- The build id is in a note that the linker writes: https://refspecs.linuxfoundation.org/elf/gabi4+/ch5.pheader.html
	function core.libc_build()
		local NOTE, BUILD_ID = 4, 3
		local place = ffi.new("bind_place")
		if C.bind_dladdr(cast("const void *", C.bind_memmove), place) == 0 then
			return ""
		end
		local base = place.base
		local function number_at(at, type_)
			return tonumber(cast(type_, base + at)[0])
		end
		local first, step = number_at(32, "const uint64_t *"), number_at(54, "const uint16_t *")
		for index = 0, number_at(56, "const uint16_t *") - 1 do
			local entry = first + index * step
			if number_at(entry, "const uint32_t *") == NOTE then
				local at = number_at(entry + 16, "const uint64_t *")
				local stop = at + number_at(entry + 40, "const uint64_t *")
				while at + 12 <= stop do
					local name, size = number_at(at, "const uint32_t *"), number_at(at + 4, "const uint32_t *")
					local content = at + 12 + math.ceil(name / 4) * 4
					if number_at(at + 8, "const uint32_t *") == BUILD_ID and C_string(base + at + 12, 3) == "GNU" then
						return (C_string(base + content, size):gsub(".", function(one)
							return ("%02x"):format(one:byte())
						end))
					end
					at = content + math.ceil(size / 4) * 4
				end
			end
		end
		return ""
	end

	-- The memories of plain numbers, which all libraries share.
	local plain = {}
	for name, element in pairs({ Bytes = "uint8_t", Int16s = "int16_t", UInt16s = "uint16_t", Int32s = "int32_t",
		UInt32s = "uint32_t", Int64s = "int64_t", UInt64s = "uint64_t", Floats = "float", Doubles = "double" }) do
		local class = {}
		class.__index = class
		plain[name] = { name = name, size = ffi.sizeof(element), wide = element:find("64") ~= nil, class = class,
			array = ffi.typeof(element .. "[?]"), pointer = ffi.typeof(element .. " *"), move = C.bind_memmove }
		add_common(class, plain[name])
	end
	for _, layout in pairs(plain) do
		add_plain(layout.class, layout, plain.Bytes)
	end

	-- Everything that was loaded, by its File, or `C`. LuaJIT unloads a library that nothing mentions, even while its
	-- functions are used, so they stay here.
	local libraries, loads = {}, 0
	core.is_in_use = false

	-- What the texts of wrappers.lua are given as `library`.
	local function new_library(lib)
		loads = loads + 1
		local prefix = "bind" .. loads .. "_"
		local library = { kinds = {}, layouts = {}, endings = {}, empties = {}, callbacks = {}, callback_count = 0, through_count = 0,
			texts = {} }
		for name, layout in pairs(plain) do
			library.layouts[name] = layout
		end
		-- That what is loaded later says the same about a name.
		function library.is_known(name, text)
			local known = library.texts[name]
			if known and known ~= text then
				error("two descriptions of " .. name, 0)
			end
			library.texts[name] = text
			return known ~= nil
		end
		function library.declare(text)
			if not library.is_known(text:match("@[%w_]+"), text) then
				ffi.cdef((text:gsub("@", prefix)))
			end
		end
		-- "@name" as LuaJIT's type of that name; other names are C's own.
		function library.type(name)
			return ffi.typeof((name:gsub("@", prefix)))
		end
		function library.find(name)
			return lib[prefix .. name]
		end
		return library
	end

	local function add_layout(library, name, text)
		if library.is_known("layout " .. name, text) then
			return
		end
		local layout = outside.compile(text, "=" .. name)(tools, library)
		local own_type = layout.type
		layout.array = ffi.typeof("$[?]", own_type)
		layout.pointer = ffi.typeof("$ *", own_type)
		layout.move = C.bind_memmove
		if ffi.sizeof(own_type) ~= layout.size then
			error("LuaJIT gives " .. name .. " " .. ffi.sizeof(own_type) .. " bytes, and not " .. layout.size, 0)
		end
		for field, offset in pairs(layout.offsets) do
			if ffi.offsetof(own_type, field) ~= offset then
				error("LuaJIT puts " .. field .. " of " .. name .. " in another place than " .. offset, 0)
			end
		end
		layout.class.__index = layout.class
		add_common(layout.class, layout)
		if layout.records then
			add_records(layout.class, layout, plain.Int32s, library.kinds[layout.records.kind],
				library.endings[layout.records.ending])
		end
		library.layouts[name] = layout
	end

	function core.load(description, file, name, channel)
		is_channel = is_channel or channel
		local library = libraries[file or C]
		if not library then
			library = new_library(file and file.load() or C)
			libraries[file or C] = library
		end
		for _, text in ipairs(description.declarations) do
			library.declare(text)
		end
		for own_name, kind in pairs(description.kinds) do
			if not library.is_known("kind " .. own_name, tostring(kind.is_number)) then
				-- Objects are told apart by their address alone, whatever library they are from.
				library.kinds[own_name] = { name = own_name, is_number = kind.is_number,
					registry = kind.is_number and {} or objects }
			end
		end
		for symbol, c_name in pairs(description.releases) do
			library.endings[symbol] = library.endings[symbol] or { symbol = symbol, call = library.find(c_name) }
		end
		for own_name, text in pairs(description.layouts) do
			add_layout(library, own_name, text)
		end
		for own_name, c_name in pairs(description.empties) do
			library.empties[own_name] = library.empties[own_name] or library.find(c_name)()
		end
		local result = { calls = {}, new = {} }
		for own_name, layout in pairs(library.layouts) do
			result.new[own_name] = function(size)
				return allocate(layout, size)
			end
		end
		for own_name, text in pairs(description.calls) do
			-- Compiling one takes a tenth of a millisecond, and a program seldom calls all it could.
			local wrapper
			result.calls[own_name] = function(...)
				if not wrapper then
					core.is_in_use = true
					wrapper = outside.compile(text, "=" .. own_name)(tools, library)
				end
				return wrapper(...)
			end
		end
		return result
	end

	function core.view(text)
		if type(text) ~= "string" then
			refuse("view", "a String", text)
		end
		local store = cells.new()
		store.count, store.anchor = 1, text
		return new_memory(plain.Bytes, cast(plain.Bytes.pointer, text), #text, text, store)
	end

	-- What bind/memory.lua says.
	core.memory = { view = core.view }
	for name, layout in pairs(plain) do
		core.memory[name] = function(size)
			return allocate(layout, size)
		end
	end
	function core.memory.words(text)
		local memory = allocate(plain.UInt32s, math.floor(#text / 4))
		copy(memory.p, text, memory.length * 4)
		return memory
	end

	core.count = cells.count
	-- For tests, which look at the calls and at what is alive.
	core.tools = tools
	return core
end
