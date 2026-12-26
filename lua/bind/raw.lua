-- The only file that uses the FFI for checked code, and the only one of lua/bind that no type checker reads: its values are
-- C's, which have no types (docs/c.md, "Security"). A mistake here can corrupt memory. So it only has what can't be done
-- without them, and decides nothing: core.lua says when, and tests/bind attacks both.
--
-- raw(outside) -> what core.lua calls Raw, with its types. outside: see core.lua
--
-- What everything here relies on:
--   * Lua code can't see a cell or an address: they are in fields that no type mentions.
--   * LuaJIT takes a floating-point number from C as it is, and the bits of some NaNs are how it writes nil, or an address of
--     its own. So none is read from memory before its bits were looked at, and C isn't given one to read. A NaN that C
--     calculates has harmless bits; only what C makes a number of without calculating, as from a file, is C's to check.
--   * An address is read from its object inside of the call that passes it to C. LuaJIT can free an object as soon as
--     nothing mentions it any more, even if its address is in a local.
return function(outside)
	local ffi, uncompiled = outside.ffi, outside.uncompiled
	local cast, C_string, copy = ffi.cast, ffi.string, ffi.copy
	local floor, tonumber, type = math.floor, tonumber, type
	local refuse = outside.require("bind.checks").refuse

	local system = outside.require(ffi.os == "Windows" and "bind.raw_windows" or "bind.raw_linux")(ffi)

	-- What the texts of wrappers.lua are given as `core`.
	local tools = { none = {}, errno = system.errno, last_errno = system.last_errno }
	-- handles: holds neither its keys nor its values
	local raw = { tools = tools, uncompiled = uncompiled, handles = setmetatable({}, { __mode = "kv" }) }
	-- give() -> functions by name. In checked code, a table of any functions has no type, but a function that returns one has.
	function raw.add_tools(give)
		for name, value in pairs(give()) do
			tools[name] = value
		end
	end

	local function weak() return setmetatable({}, { __mode = "k" }) end
	-- What the functions of data/c/kept/vulkan.lua know of the card, by cell. pending: which fences wait for it. sizes: of
	-- memory that wasn't mapped. memories: how many there are. devices: which device each comes from, as a number
	tools.card = { memories = 0, devices = weak(), pending = weak(), sizes = weak() }

	-- The device that all of these come from, as Vulkan wants it: nil for what comes before there is one.
	function tools.card.whose(label, held)
		local whose
		for i = 1, #held do
			local own = tools.card.devices[held[i]]
			if own and whose and own ~= whose then error(label .. ": these come from two devices", 3) end
			whose = own or whose
		end
		return whose
	end
	local count = 0
	function tools.card.belongs(handle, whose)
		if not whose then
			count = count + 1
			whose = count
		end
		tools.card.devices[handle.cell] = whose
		return handle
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

	-- Values that C passes ---------------------------------------------------------------------------------------------

	-- What `library.ids` has, for ids.lua. describe: { name, type, size }; check(value): the library's function
	function raw.id_kind(library, describe, check)
		local own_type = library.type(describe.type)
		local kind = { name = describe.name, owner = library, known = setmetatable({}, { __mode = "v" }), size = describe.size,
			array = ffi.typeof("$[1]", own_type), pointer = ffi.typeof("$ *", own_type), zero = ("\0"):rep(describe.size) }
		function kind.is_there(value)
			local result = check(value)
			return result ~= 0 and result ~= false
		end
		-- Of a struct, [0] gives a reference, which doesn't keep the array alive.
		kind.scratch, kind.zeros = kind.array(), kind.array()
		kind.none = kind.zeros[0]
		return kind
	end
	-- The id in C's memory. It's copied, and the copy lives as long as the id.
	local function id_at(kind, place)
		local address = cast(kind.pointer, place)
		local key = C_string(address, kind.size)
		local known = kind.known[key]
		if known then
			return known, key
		end
		local own = kind.array()
		copy(own, address, kind.size)
		local id = tools.new(kind, key, own[0])
		id.base = own
		return id, key
	end
	tools.id_at = id_at
	-- The same for a value that C passed.
	local function id_of(kind, value)
		kind.scratch[0] = value
		return id_at(kind, kind.scratch)
	end
	tools.id_of = id_of
	-- nil if all of it is 0, and the library says that this isn't one.
	function tools.id_or_nil(kind, value)
		local id, key = id_of(kind, value)
		return (key ~= kind.zero or kind.is_there(id.value)) and id or nil
	end
	-- The id that a field has, or nil if it's all zeros.
	function tools.get_id(kind, place)
		local id, key = id_at(kind, place)
		return key ~= kind.zero and id or nil
	end
	-- Whether a field has the id of something that is there. is_optional: or nothing
	function tools.has_id(kind, place, is_optional)
		local address = cast(kind.pointer, place)
		return is_optional and C_string(address, kind.size) == kind.zero or kind.is_there(address[0])
	end
	function tools.load(pointer, place)
		return cast(pointer, place)[0]
	end
	function tools.load_id(kind, place)
		return cast(kind.pointer, place)[0]
	end
	function tools.store_id(kind, place, id)
		cast(kind.pointer, place)[0] = id and id.value or kind.none
	end

	-- 64 bits as two Numbers.
	local uint64_t = ffi.typeof("uint64_t")
	function tools.low(value)
		return tonumber(cast(uint64_t, value) % 0x100000000ULL)
	end
	function tools.high(value)
		return tonumber(cast(uint64_t, value) / 0x100000000ULL)
	end
	function tools.bits(low, high)
		return cast(uint64_t, high) * 0x100000000ULL + cast(uint64_t, low)
	end
	-- A Number in place of an address that C only hands back.
	function tools.handed(value)
		return cast("void *", cast("uintptr_t", value))
	end
	function tools.handed_back(value)
		return tonumber(cast("uintptr_t", value))
	end

	-- A struct that a callback got in pieces: a list of { offset, type } for them.
	local function put_pieces(address, pieces, ...)
		for index, piece in ipairs(pieces) do
			cast(piece.pointer, address + piece[1])[0] = (select(index, ...))
		end
	end
	function tools.pieces(list)
		for _, piece in ipairs(list) do
			piece.pointer = ffi.typeof(piece[2] .. " *")
		end
		return list
	end
	function tools.id_from(kind, pieces, ...)
		-- The last piece may be smaller than what it's passed in.
		local room = ffi.new("uint8_t[32]")
		put_pieces(cast("uint8_t *", room), pieces, ...)
		return (id_at(kind, room))
	end
	function tools.value_from(layout, pieces, ...)
		local memory = raw.core.allocate(layout, 1)
		put_pieces(cast("uint8_t *", memory.p), pieces, ...)
		return memory
	end
	-- What C returned as a struct.
	function tools.value(layout, value, library)
		local memory = raw.core.allocate(layout, 1)
		memory.p[0] = value
		if layout.links then
			raw.core.fetch(memory, library)
		end
		return memory
	end
	-- An object that is a struct in our own memory.
	function tools.own(type_, value)
		local own = ffi.new(ffi.typeof("$[1]", type_))
		own[0] = value
		return own
	end
	-- The addresses of texts, and NULL after the last. Only good while the list has the texts.
	function tools.text_list(texts)
		local count = 0
		for index in ipairs(texts) do
			count = index
		end
		local list = ffi.new("const char *[?]", count + 1)
		for index = 1, count do
			list[index - 1] = texts[index]
		end
		return list
	end
	-- The address of a text for a field, and that of a field.
	function raw.text_address(text)
		return cast("void *", cast("const char *", text))
	end
	-- An element of a memory of numbers, or a field of one of its structs, once `check` found nothing wrong with them.
	function raw.number_at(memory, index, name)
		local element = memory.p[index]
		return tonumber(name and element[name] or element)
	end
	function raw.is_null(address)
		return address == nil
	end

	raw.string_at = tools.string_at

	-- Where a field of an object is: an access of fields.lua, without its type. Gives nil if an address on the way is NULL.
	local function place_at(path)
		local steps = {}
		for kind, count in path:gmatch("([+#>])(%d*)") do
			steps[#steps + 1] = { kind = kind, count = tonumber(count) }
		end
		return function(object, ...)
			local at, index = cast("uint8_t *", object), 0
			for _, step in ipairs(steps) do
				if step.kind == "+" then
					at = at + step.count
				elseif step.kind == "#" then
					index = index + 1
					at = at + (select(index, ...)) * step.count
				else
					at = cast("uint8_t **", at)[0]
					if at == nil then
						return nil
					end
				end
			end
			return at
		end
	end
	-- access -> read(address of the object, indexes...) -> what the field holds, or where it is if the access has no type.
	-- "int32_t*8=int64_t +64": these 8 numbers, in a list of the larger type
	function tools.reader(access)
		local type, path = access:match("^(.*) (.*)$")
		local find = place_at(path)
		if type == "" then
			return find
		end
		local from, count, to = type:match("^(.-)%*(%d+)=(.*)$")
		if from then
			-- A list of its own for each call, as another one can begin inside of a callback.
			local source, room = ffi.typeof(from .. " *"), ffi.typeof(to .. "[" .. count .. "]")
			return function(object)
				local numbers, copy = cast(source, find(object)), room()
				for index = 0, tonumber(count) - 1 do
					copy[index] = numbers[index]
				end
				return copy
			end
		end
		local pointer = ffi.typeof(type .. " *")
		local read = type == "float" and tools.read_float32 or type == "double" and tools.read_float64
		return function(...)
			local at = find(...)
			if at == nil then
				return nil
			end
			return read and read(at, 0) or cast(pointer, at)[0]
		end
	end
	function tools.writer(access)
		local type, path = access:match("^(.*) (.*)$")
		local find, pointer = place_at(path), ffi.typeof(type .. " *")
		return function(object, value)
			cast(pointer, find(object))[0] = value
		end
	end
	-- For a function that takes the address of an address: the place, and the function that ends an object with it.
	local one_address = ffi.typeof("void *[1]")
	function tools.placed(address)
		return one_address(cast("void *", address))
	end
	-- A text that C made for us, for the function that ends it, which takes it without the `const` that it has for us.
	function tools.unconst(address)
		return cast("void *", address)
	end
	function raw.ending_at(call)
		return function(address)
			call(tools.placed(address))
		end
	end
	-- Runs f, and after(), too, if that raises an error.
	function raw.attempt(f, after)
		local ok, why = pcall(f)
		if not ok then
			after()
			error(why, 0)
		end
	end

	-- Keeps something alive as long as a cell.
	function raw.anchor(cell, value)
		cell.anchor = value
	end

	-- Structs that C only reads or fills during one call ---------------------------------------------------------------

	-- They are in blocks of ours, one after the other, until the next call starts. An address in one of them to another one
	-- keeps nothing alive, so the blocks are kept here instead.
	local BLOCK = 65536
	local blocks, block, used = {}, nil, 0
	function tools.scratch_start()
		blocks, used = { block or ffi.new("uint64_t[?]", BLOCK / 8) }, 0
		block = blocks[1]
	end
	local function room_for(size)
		if size > BLOCK / 4 then
			local own = ffi.new("uint64_t[?]", math.ceil(size / 8))
			blocks[#blocks + 1] = own
			return cast("uint8_t *", own)
		elseif used + size > BLOCK then
			block, used = ffi.new("uint64_t[?]", BLOCK / 8), 0
			blocks[#blocks + 1] = block
		end
		local place = cast("uint8_t *", block) + used
		used = used + math.ceil(size / 8) * 8
		return place
	end
	function tools.struct(library, name)
		local own_type = library.type(name)
		return { size = ffi.sizeof(own_type), pointer = ffi.typeof("$ *", own_type) }
	end
	-- `count` of them, all zeros.
	function tools.scratch(struct, count)
		local place = room_for(struct.size * count)
		ffi.fill(place, struct.size * count)
		return cast(struct.pointer, place)
	end
	-- An address in such a struct, as that of one or more others.
	function tools.structs(struct, address)
		return cast(struct.pointer, address)
	end
	function tools.scratch_text(text)
		local place = room_for(#text + 1)
		copy(place, text, #text + 1)
		return place
	end
	function tools.scratch_bytes(memory)
		local place = room_for(memory.length)
		copy(place, memory.p, memory.length)
		return place
	end

	-- A function of Vulkan's, which gives the addresses of its functions itself, most of them only for an instance. A driver
	-- has a function of its own for that, which it wants to be told first what is spoken with it:
	-- https://github.com/KhronosGroup/Vulkan-Loader/blob/main/docs/LoaderDriverInterface.md. library.root: the instance, or nil
	local DRIVER_INTERFACE = 5
	local function finder(library)
		local is_driver, find = pcall(library.find, "get_from_driver")
		if not is_driver then
			return library.find("get_from_loader")
		end
		local can_agree, agree = pcall(library.find, "agree_on_version")
		if can_agree and agree(ffi.new("uint32_t[1]", DRIVER_INTERFACE)) ~= 0 then
			error("this driver needs another version of Vulkan's loader", 0)
		end
		return find
	end
	function tools.through(library, name, own_type)
		local f
		return function(...)
			if not f then
				library.finder = library.finder or finder(library)
				local address = library.finder(library.root, name)
				if address == nil then
					error("this driver has no " .. name, 0)
				end
				f = cast(own_type, address)
			end
			return f(...)
		end
	end

	-- Floating-point numbers -------------------------------------------------------------------------------------------

	local words_at, float_at, double_at = ffi.typeof("const int32_t *"), ffi.typeof("const float *"), ffi.typeof("const double *")
	local bytes_at, band, NAN = ffi.typeof("const uint8_t *"), bit.band, 0 / 0
	-- LuaJIT's own NaN and the one that processors calculate, 0x7fc00000 or 0xffc00000, are the only ones that C may read.
	local function is_float32(p, i)
		local word = band(cast(words_at, p)[i], 0x7fffffff)
		return word <= 0x7fc00000 and (word <= 0x7f800000 or word == 0x7fc00000)
	end
	local function is_float64(p, i)
		local words = cast(words_at, p)
		local low, high = words[2 * i], band(words[2 * i + 1], 0x7fffffff)
		return high < 0x7ff00000 or low == 0 and (high == 0x7ff00000 or high == 0x7ff80000)
	end
	local function read_float32(p, i)
		return is_float32(p, i) and tonumber(cast(float_at, p)[i]) or NAN
	end
	local function read_float64(p, i)
		return is_float64(p, i) and tonumber(cast(double_at, p)[i]) or NAN
	end
	-- offset: in bytes, from an address
	function tools.is_float32(p, offset) return is_float32(cast(bytes_at, p) + offset, 0) end
	function tools.is_float64(p, offset) return is_float64(cast(bytes_at, p) + offset, 0) end
	function tools.read_float32(p, offset) return read_float32(cast(bytes_at, p) + offset, 0) end
	function tools.read_float64(p, offset) return read_float64(cast(bytes_at, p) + offset, 0) end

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
			system.move(self.p + to, source.p + from, count * layout.size)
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
		local read_float = layout.name == "Floats" and read_float32 or layout.name == "Doubles" and read_float64
		local is_float = layout.name == "Floats" and is_float32 or is_float64
		if read_float then
			function class:get(i)
				if not (i >= 0 and i < self.length) then
					tools.out_of_range(self, i)
				end
				return read_float(self.p, floor(i))
			end
			function layout.check(label, memory)
				for i = 0, memory.length - 1 do
					if not is_float(memory.p, i) then
						error(label .. ": the bits of element " .. i .. " aren't those of a number", 3)
					end
				end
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

	-- A number of 64 bits, which C may give and a Number can't tell from its neighbors. The smallest often stands for none, as
	-- FFmpeg's AV_NOPTS_VALUE does, and those next to it are refused.
	local EXACT, SMALLEST = 2 ^ 53 - 1, cast("int64_t", -2 ^ 63)
	function tools.exact(value)
		local result = tonumber(value)
		if not (result <= EXACT and result >= -EXACT) and not (result == -2 ^ 63 and value == SMALLEST) then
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
	function plain.UInt32s.class:floats()
		return new_memory(plain.Floats, cast(plain.Floats.pointer, self.p), self.length, self, self.store)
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
		if link.how == "string" then
			return raw.core.put_text(label, memory, index, link, value)
		elseif link.how == "callback" then
			return raw.core.put_function(label, memory, index, link, value)
		elseif link.how == "handle" then
			return raw.core.put_handle(label, memory, index, link, value, library)
		end
		return raw.core.put_memory(label, memory, index, link, value, library)
	end
	local OF_LINKS = { string = "texts", callback = "functions", handle = "handles", memory = "memories" }
	function tools.get_link(memory, index, link)
		local own = memory.links[floor(index)]
		return own and own[OF_LINKS[link.how]][link.name]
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
				-- An id leads to nothing here.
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

	local START = 0xCBF29CE484222325ULL
	local ROOM = 65536
	local room = ffi.new("uint64_t[?]", ROOM / 8)
	local uint64 = ffi.typeof("uint64_t")

	function raw.digest(path)
		local read, close = system.open(path)
		if not read then
			return ""
		end
		local value, size, filled = START, 0, 0
		repeat
			local count = read(cast("char *", room) + filled, ROOM - filled)
			filled = filled + count
			if filled == ROOM or count == 0 then
				ffi.fill(cast("char *", room) + filled, -filled % 8)
				value = mix(value, room, math.ceil(filled / 8))
				size, filled = size + filled, 0
			end
		until count == 0
		close()
		room[0] = uint64(size)
		return bit.tohex(mix(value, room, 1), 16)
	end

	function raw.open(path, name)
		local own = system.protect(path, name)
		if not own then
			return nil
		end
		local file = { close = own.close }
		-- The last bytes of a library that aren't eight are left out. They are in its table of sections.
		file.digest = own.with_content(function(content)
			return bit.tohex(mix(START, cast("const uint64_t *", content), floor(own.size / 8)), 16)
		end)
		function file.bytes()
			return own.with_content(function(content)
				return C_string(content, own.size)
			end)
		end
		function file.load()
			local ok, loaded = pcall(own.load)
			own.close()
			if not ok then
				error("the library " .. name .. " can't be loaded: " .. tostring(loaded), 0)
			end
			return loaded
		end
		return file
	end

	-- For core.lua: the bytes of the C library in memory, and what stands for it where it has no build id.
	raw.libc_image, raw.system_build = system.libc_image, system.build or ""

	-- Libraries --------------------------------------------------------------------------------------------------------

	-- What the texts of wrappers.lua are given as `library`, still empty. loaded: of file.load, or nil for what is in the
	-- process. number: another one for each
	function raw.new_library(loaded, number)
		local prefix = "bind" .. number .. "_"
		loaded = loaded or system.library()
		return { kinds = {}, layouts = {}, endings = {}, empties = {}, callbacks = {}, callback_count = 0, through_count = 0, texts = {},
			ids = {}, busy = 0, kept = {}, next_purge = 32, rounds = 0,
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
	raw.channel_test = system.channel_test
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
