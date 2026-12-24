-- The only file that uses the FFI for checked code: memory, handles, callbacks, and the wrappers that call C. It is on
-- trust: a mistake here can corrupt memory, and no type checker sees it. docs/c.md, sections 2 and 3, says what it has to
-- keep true, and tests/bind attacks it.
--
-- core(outside) -> { load, view, count }. outside:
--   ffi; uncompiled(f): makes LuaJIT run f in its interpreter; compile(source, name) -> a function
-- load(library, code, name, is_channel) -> the library's functions and constructors. library: from derive.lua, see
--   plan.lua; code: the bytes of its file, or nil for what the process has already; name: for messages; is_channel(number)
--   -> whether that descriptor is a pipe or a socket. Returned: { calls = { [name] = function }, new = { [layout] = function(n) } }
-- view(s) -> the bytes of a String, to read
-- count() -> how many C objects there are that somebody has or keeps, for tests
--
-- What everything here relies on:
--   * A CELL stands for one thing that C may use: an object of C's, or memory of ours. It lives while its count isn't 0.
--     Its handle counts for one, and so does each cell that keeps it, and each call that runs with it.
--   * Lua code can't see a cell or an address: they are in fields that no type mentions.
--   * Nothing is freed by a finalizer. Those only note that a handle is gone. LuaJIT runs them in the middle of
--     anything that allocates.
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
	local floor, find, tostring, tonumber, type = math.floor, string.find, tostring, tonumber, type
	local core = {}

	-- Cells ------------------------------------------------------------------------------------------------------------

	-- is_unknown: from a callback, and nothing says what it is. is_temporary: from a callback, and we have no reference.
	-- written: how many things that C keeps may write to this memory.
	-- ready: the C functions that worked with it, by name, of those that others need first.
	-- pointer: what C calls it. keeps: a set of cells. table, key: where it is registered. anchor: the memory, for Lua's
	-- garbage collector. blocked: how many running calls use it, so that nothing else may.
	local function new_cell(pointer, release)
		return { pointer = pointer, release = release, count = 0, blocked = 0, keeps = NONE }
	end

	local living = 0

	local function keep(keeper, kept)
		if keeper == kept then
			return
		end
		if keeper.keeps == NONE then
			keeper.keeps = {}
		end
		if not keeper.keeps[kept] then
			keeper.keeps[kept] = true
			kept.count = kept.count + 1
		end
	end

	-- Takes one off a cell's count. At 0, C frees it, and only then what it kept.
	-- Never compiled, as C may call back when it frees something.
	local function drop(cell)
		local waiting, last = { cell }, 1
		while last > 0 do
			local one = waiting[last]
			waiting[last] = nil
			last = last - 1
			one.count = one.count - 1
			if one.count == 0 then
				if one.registry then
					living = living - 1
					if one.registry[one.key] == one then
						one.registry[one.key] = nil
					end
				end
				if one.release then
					one.release(one.pointer)
				end
				for kept in pairs(one.keeps) do
					last = last + 1
					waiting[last] = kept
				end
				-- Not the anchor: the memory can be given to C again.
				one.keeps = NONE
			end
		end
	end

	uncompiled(drop)

	-- The cells whose handles were collected. Emptied only at the start of calls: their arguments are still mentioned
	-- after that, and nothing that C returned is around yet.
	local gone = {}
	local function sweep()
		while gone[1] do
			local list = gone
			gone = {}
			for index = 1, #list do
				drop(list[index])
			end
		end
	end

	local one_byte = ffi.typeof("char[1]")
	-- Something that is collected together with the object that has it.
	local function guard(cell)
		return ffi.gc(one_byte(), function()
			gone[#gone + 1] = cell
		end)
	end

	-- Errors -----------------------------------------------------------------------------------------------------------

	local function show(value)
		return type(value) == "number" and ("%.17g"):format(value) or type(value) == "string" and "a String" or type(value)
	end

	local function refuse(name, what, value)
		error(name .. ": " .. what .. ", not " .. show(value), 3)
	end

	local function refuse_text(name)
		error(name .. ": a String without zero bytes expected, as C would take the first for its end", 3)
	end

	-- Handles ----------------------------------------------------------------------------------------------------------

	-- The open handle of a cell, if there is one.
	local handles = setmetatable({}, { __mode = "kv" })
	local is_channel

	local Handle = {}
	Handle.__index = Handle

	function Handle:is_open()
		return self.cell ~= nil
	end

	local function new_handle(kind, cell)
		local handle = setmetatable({ kind = kind, cell = cell, guard = guard(cell) }, Handle)
		cell.count = cell.count + 1
		handles[cell] = handle
		return handle
	end

	local function key_of(kind, pointer)
		return kind.is_number and pointer or tonumber(cast("uintptr_t", pointer))
	end

	local function register(kind, cell, key)
		cell.registry, cell.key = kind.registry, key
		kind.registry[key] = cell
		living = living + 1
	end

	-- Whether test(one) holds for a cell, or for any that it keeps, or that those keep.
	local function is_any(cell, test)
		local seen, waiting = { [cell] = true }, { cell }
		while #waiting > 0 do
			local one = table.remove(waiting)
			if test(one) then
				return true
			end
			for kept in pairs(one.keeps) do
				if not seen[kept] then
					seen[kept] = true
					waiting[#waiting + 1] = kept
				end
			end
		end
		return false
	end

	-- The handle of an object that C returned. is_ours: C expects us to end it. needs: cells that have to live as long, the
	-- first `always` even if we have the object already.
	local function made(kind, pointer, is_ours, needs, is_new, always)
		if kind.is_number then
			pointer = tonumber(pointer)
		end
		local key = key_of(kind, pointer)
		local cell = kind.registry[key]
		if cell and kind.is_number then
			-- C gives out a number again only after it was closed. So somebody closed it without us.
			cell.release, cell.is_new = nil, false
			kind.registry[key] = nil
			cell = nil
		end
		if not cell or not (is_ours or cell.release) then
			always = #needs
		end
		local kept = {}
		for index = 1, always do
			local need = needs[index]
			local is_circle = cell and is_any(need, function(one)
				return one == cell
			end)
			if not is_ours and (need.is_temporary or is_circle) then
				-- Its end wouldn't be noticed.
				error("this " .. kind.name .. (is_circle and " was only shown to a callback, and what keeps it can't show it again"
					or " belongs to one that only a callback was shown"), 3)
			elseif not is_circle then
				-- What was kept by something doesn't need that in turn when C gives it back.
				kept[#kept + 1] = need
			end
		end
		if cell and is_ours then
			cell.is_temporary = nil
		end
		if not cell then
			cell = new_cell(pointer, is_ours and kind.release or nil)
			cell.is_new = is_new
			register(kind, cell, key)
		elseif is_ours and kind.release then
			-- The same object with one more reference. The first we have is enough.
			if cell.release then
				kind.release(pointer)
			else
				cell.release = kind.release
			end
		end
		for index = 1, #kept do
			keep(cell, kept[index])
		end
		local handle = handles[cell]
		return handle and handle.cell and handle or new_handle(kind, cell)
	end

	-- Takes the cell out of a handle. What counts for it has to be dropped.
	local function empty(handle)
		local cell = handle.cell
		handle.cell = nil
		ffi.gc(handle.guard, nil)
		if handles[cell] == handle then
			handles[cell] = nil
		end
		return cell
	end

	-- Why a handle can't be used.
	local function unusable(name, handle, kind)
		if type(handle) ~= "table" or handle.kind ~= kind then
			refuse(name, "a " .. kind.name .. " expected", handle)
		elseif not handle.cell then
			error(name .. ": the " .. kind.name .. " is closed", 3)
		elseif handle.cell.is_unknown then
			error(name .. ": nothing says what this " .. kind.name .. " is, so nothing may be called on it", 3)
		end
		error(name .. ": the " .. kind.name .. " is in use by a call that is still running", 3)
	end

	-- C writes to a descriptor. If it is of a file, that may be one that is loaded, or our own memory.
	local function check_channel(name, cell)
		if not is_channel or not is_channel(cell.pointer) then
			error(name .. ": this Descriptor can only be read: it's neither new nor a pipe or a socket", 3)
		end
		cell.is_new = true
	end

	-- Memory -----------------------------------------------------------------------------------------------------------

	-- A memory: { layout, store, p, length, base, links?, extent? }. store: its cell; while C has it, or it is read-only, its
	-- count isn't 0. p: the first element. length: in elements. base: keeps the bytes alive.
	-- extent: how many bytes there are, for one struct that isn't as large as its declaration.
	-- links[i * number of fields with addresses + field]: what Lua put there
	local layouts_by_class = {}

	local function out_of_range(memory, index)
		error("index " .. show(index) .. " in a " .. memory.layout.name .. " with a size of " .. show(memory.length), 3)
	end

	local function cannot_write(memory, index)
		if memory.store.count ~= 0 then
			error("this " .. memory.layout.name .. " can only be read" .. (memory.store.pointer and "" or ", as C uses it"), 3)
		end
		out_of_range(memory, index)
	end

	local function check_range(memory, from, count)
		if not (from >= 0 and count >= 0 and from + count <= memory.length) then
			error(show(count) .. " elements from " .. show(from) .. " in a " .. memory.layout.name .. " with a size of "
				.. show(memory.length), 3)
		end
		return floor(from), floor(count)
	end

	local function new_memory(layout, p, size, base, store)
		return setmetatable({ layout = layout, p = p, length = size, base = base, store = store, links = layout.links and {} },
			layout.class)
	end

	local function allocate(layout, size)
		if not (size >= 0 and size < 2 ^ 31 / layout.size - 1) then
			error("a " .. layout.name .. " can't have a size of " .. show(size), 3)
		end
		size = floor(size)
		-- One more, so that the address of an empty one is ours too.
		local base = layout.array(size + 1)
		local store = new_cell(nil, nil)
		store.anchor = base
		local memory = new_memory(layout, cast(layout.pointer, base), size, base, store)
		if layout.initialize then
			layout.initialize(memory.p, size)
		end
		return memory
	end

	-- A copy of what C shows us.
	local function copied(layout, address, size)
		if address == nil then
			size = 0
		end
		local memory = allocate(layout, size)
		if size > 0 then
			copy(memory.p, address, memory.length * layout.size)
		end
		return memory
	end

	-- The same for one struct that says its size in bytes itself, which can be less or more than its declaration.
	local function copied_whole(layout, address, size_field)
		local extent = tonumber(cast(layout.pointer, address)[size_field])
		if extent < layout.smallest then
			error("C says that its " .. layout.name .. " has " .. extent .. " bytes, which is less than its fields need", 3)
		end
		local base = ffi.new("uint8_t[?]", math.max(extent, layout.size))
		copy(base, address, extent)
		local store = new_cell(nil, nil)
		store.anchor = base
		local memory = new_memory(layout, cast(layout.pointer, base), 1, base, store)
		memory.extent = extent
		return memory
	end

	-- Memory of C's, to read, as long as what it belongs to lives.
	local function window(layout, address, size, needs)
		local store = new_cell(address, nil)
		for index = 1, #needs do
			if needs[index].is_temporary then
				return copied(layout, address, size)
			end
			keep(store, needs[index])
		end
		store.count = store.count + 1
		return new_memory(layout, cast(layout.pointer, address), address == nil and 0 or size, guard(store), store)
	end

	-- What memory of all layouts has.
	local function add_common(class, layout)
		function class:size()
			return self.length
		end
		if layout.links or layout.element == "records" then
			return
		end
		function class:part(from, count)
			from, count = check_range(self, from, count)
			-- `base` is the whole, so that this lives as long, with its guard.
			return new_memory(layout, self.p + from, count, self, self.store)
		end
		function class:copy(to, source, from, count)
			if source.layout ~= layout then
				refuse(layout.name, "another one expected", source)
			end
			from, count = check_range(source, from, count)
			to = check_range(self, to, count)
			if self.store.count ~= 0 then
				cannot_write(self, to)
			end
			-- They may overlap.
			layout.move(self.p + to, source.p + from, count * layout.size)
		end
	end

	-- Those of numbers.
	local function add_plain(class, layout, bytes)
		function class:bytes()
			return new_memory(bytes, cast(bytes.pointer, self.p), self.length * layout.size, self, self.store)
		end
		if layout == bytes then
			function class:text(from, count)
				from, count = check_range(self, from, count)
				return C_string(self.p + from, count)
			end
			function class:put(to, text)
				if type(text) ~= "string" then
					refuse("put", "a String expected", text)
				end
				to = check_range(self, to, #text)
				if self.store.count ~= 0 then
					cannot_write(self, to)
				end
				copy(self.p + to, text, #text)
			end
		end
	end

	-- Code -------------------------------------------------------------------------------------------------------------

	-- Wrappers and the functions of fields are written as Lua and compiled, since LuaJIT turns that into code without
	-- lookups. Only what derive.lua gives goes into the text, and names from C only as strings.
	local function code()
		local writer = { lines = {}, values = {}, names = {} }
		function writer.add(format, ...)
			writer.lines[#writer.lines + 1] = format:format(...)
		end
		-- A name in the text for a value of ours.
		function writer.name(value)
			local name = writer.names[value]
			if not name then
				writer.values[#writer.values + 1] = value
				name = "v" .. #writer.values
				writer.names[value] = name
			end
			return name
		end
		function writer.finish(title)
			local names = {}
			for index = 1, #writer.values do
				names[index] = "v" .. index
			end
			local head = #names > 0 and "local " .. table.concat(names, ", ") .. " = ...\n" or ""
			return outside.compile(head .. table.concat(writer.lines, "\n"), title)(unpack(writer.values))
		end
		return writer
	end

	local function number(value)
		return ("%.17g"):format(value)
	end

	-- The place of a field in C: `["a"]["b"]`.
	local function access(path)
		return (path:gsub("[^.]+", function(part)
			return tonumber(part) and "[" .. part .. "]" or ("[%q]"):format(part)
		end):gsub("%]%.%[", "]["))
	end

	local function set_of(list)
		local set = {}
		for _, value in ipairs(list) do
			set[value] = true
		end
		return set
	end

	-- Raises an error unless `name`, a local, is a number that one of plan.lua's Params or Fields allows.
	local function write_number_check(writer, plan, name, label)
		local report = writer.name(refuse)
		if plan.how == "float" then
			writer.add("if %s(%s) ~= 'number' then %s(%q, 'a number expected', %s) end", writer.name(type), name, report, label,
				name)
			if plan.lo > -math.huge or plan.hi < math.huge then
				writer.add("if not (%s >= %s and %s <= %s) then %s(%q, 'a number from %s to %s expected', %s) end", name,
					number(plan.lo), name, number(plan.hi), report, label, number(plan.lo), number(plan.hi), name)
			end
		elseif plan.how == "choice" then
			writer.add("if not %s[%s] then %s(%q, 'one of the values it allows expected', %s) end",
				writer.name(set_of(plan.values)), name, report, label, name)
		else
			local lo, hi = plan.lo, plan.hi
			if plan.how == "flags" then
				-- What `bit` can tell apart.
				lo, hi = math.max(lo, -2 ^ 31), math.min(hi, 2 ^ 32 - 1)
			end
			writer.add("if not (%s >= %s and %s <= %s and %s %% 1 == 0) then %s(%q, 'a whole number from %s to %s expected', %s) end",
				name, number(lo), name, number(hi), name, report, label, number(lo), number(hi), name)
		end
		if plan.how == "flags" then
			local band, bor = writer.name(bit.band), writer.name(bit.bor)
			writer.add("do local seen = 0")
			for _, mask in ipairs(plan.masks) do
				local own = number(bit.tobit(mask))
				writer.add("if %s(%s, %s) == %s then seen = %s(seen, %s) end", band, name, own, own, bor, own)
			end
			writer.add("local rest = %s(%s, %s(seen))", band, name, writer.name(bit.bnot))
			if #plan.values > 0 then
				writer.add("if not %s[rest] then", writer.name(set_of(plan.values)))
			else
				writer.add("if rest ~= 0 then")
			end
			writer.add("%s(%q, 'only the flags that it allows expected', %s) end", report, label, name)
			if (plan.required or 0) ~= 0 then
				writer.add("if %s(%s, %s) ~= %s then %s(%q, 'flags expected that belong to it', %s) end", band, name,
					number(plan.required), number(plan.required), report, label, name)
			end
			writer.add("end")
		end
	end

	-- A number of 64 bits, which C may give and a Number can't tell from its neighbors.
	local function exact(value)
		local result = tonumber(value)
		if not (result <= EXACT and result >= -EXACT) then
			error("C gave " .. tostring(value) .. ", which is too large for a Number", 3)
		end
		return result
	end

	-- Structs ----------------------------------------------------------------------------------------------------------

	local function text_at(memory, index, offset, count)
		local limit = memory.extent and math.max(memory.extent - offset, 0) or count
		local whole = C_string(cast("const char *", memory.p + index) + offset, limit)
		return whole:match("^[^%z]*")
	end

	-- Writes a String into a field, with zeros after it.
	local function put_text(memory, index, field, text)
		local is_text = field.how == "text"
		-- C needs a zero at the end of a text.
		local most = is_text and field.count - 1 or field.count
		if type(text) ~= "string" or #text > most then
			error("set_" .. field.name .. ": a String of at most " .. most .. " bytes expected", 3)
		elseif is_text and find(text, "\0", 1, true) then
			refuse_text("set_" .. field.name)
		end
		local place = cast("char *", memory.p + index) + field.offset
		fill(place, field.count)
		copy(place, text, #text)
	end

	local function put_link(memory, index, field, number_, value, layouts, kinds)
		if value ~= nil then
			if field.how == "handle" then
				if type(value) ~= "table" or value.kind ~= kinds[field.kind] or not value.cell then
					unusable("set_" .. field.name, value, kinds[field.kind])
				end
			elseif type(value) ~= "table" or value.layout ~= layouts[field.memory] then
				refuse("set_" .. field.name, "a " .. field.memory .. " expected", value)
			end
		end
		memory.links[floor(index) * #memory.layout.links + number_] = value
	end

	local function write_fields(layout, class, layouts, kinds)
		local writer = code()
		local p, bad, bad_write = "self.p", writer.name(out_of_range), writer.name(cannot_write)
		local own = writer.name(class)
		local links = 0
		for _, field in ipairs(layout.fields) do
			local at = "[i]" .. access(field.path)
			local label = "set_" .. field.name
			writer.add("%s[%q] = function(self, i%s)", own, "get_" .. field.name, field.how == "numbers" and ", j" or "")
			writer.add("if not (i >= 0 and i < self.length) then %s(self, i) end", bad)
			local setter
			if field.how == "number" or field.how == "flags" or field.how == "choice" or field.how == "float" then
				writer.add("return %s(%s%s)", writer.name(field.wide and exact or tonumber), p, at)
				if field.can_set then
					setter = function()
						write_number_check(writer, field, "v", label)
						writer.add("%s%s = v", p, at)
					end
				end
			elseif field.how == "boolean" then
				writer.add("local v = %s%s return v ~= 0 and v ~= false", p, at)
			elseif field.how == "numbers" then
				writer.add("if not (j >= 0 and j < %d) then %s(self, j) end", field.count, bad)
				writer.add("return %s(%s%s[j])", writer.name(field.wide and exact or tonumber), p, at)
			elseif field.how == "bytes" then
				writer.add("return %s(%s(%s, self.p + i) + %d, %d)", writer.name(C_string), writer.name(cast),
					writer.name(ffi.typeof("const char *")), field.offset, field.count)
				if field.can_set then
					setter = function()
						writer.add("%s(self, i, %s, v)", writer.name(put_text), writer.name(field))
					end
				end
			elseif field.how == "text" then
				writer.add("return %s(self, i, %d, %d)", writer.name(text_at), field.offset, field.count)
				if field.can_set then
					setter = function()
						writer.add("%s(self, i, %s, v)", writer.name(put_text), writer.name(field))
					end
				end
			elseif field.how == "owner" then
				writer.add("local v = %s%s if v == nil then return nil end", p, at)
				writer.add("return %s(%s, v, false, %s, false, 0)", writer.name(made), writer.name(kinds[field.kind]),
					field.is_static and writer.name(NONE) or "{ self.store }")
			else
				links = links + 1
				local number_ = links
				writer.add("return self.links[%s(i) * %d + %d]", writer.name(floor), #layout.links, number_)
				setter = function()
					writer.add("%s(self, i, %s, %d, v, %s, %s)", writer.name(put_link), writer.name(field), number_,
						writer.name(layouts), writer.name(kinds))
				end
			end
			writer.add("end")
			if setter then
				writer.add("%s[%q] = function(self, i, v)", own, label)
				writer.add("if not (i >= 0 and i < self.length and self.store.count == 0) then %s(self, i) end", bad_write)
				setter()
				writer.add("end")
			end
		end
		writer.finish("=" .. layout.name)
	end

	-- New memory is all zeros, except for fields that can't be 0.
	local function initializer(layout)
		local writer = code()
		writer.add("return function(p, size) for i = 0, size - 1 do")
		local is_needed = false
		for _, field in ipairs(layout.fields) do
			local value = field.how == "choice" and not set_of(field.values)[0] and field.values[1]
				or field.how == "number" and field.can_set and (field.lo > 0 and field.lo or field.hi < 0 and field.hi)
			if value then
				is_needed = true
				writer.add("p[i]%s = %s", access(field.path), number(value))
			end
		end
		writer.add("end end")
		return is_needed and writer.finish("=" .. layout.name) or nil
	end

	-- Puts addresses and lengths into a struct, just before C gets it. reads: paths of what C only reads. Everything that
	-- is checked here can have changed since Lua put it there.
	local settle, connect

	function connect(memory, name, reads, prefix)
		local layout = memory.layout
		for index = 0, memory.length - 1 do
			for number_, field in ipairs(layout.links) do
				local value = memory.links[index * #layout.links + number_]
				local path = prefix .. field.name
				if field.how == "handle" then
					local kind = layout.kinds[field.kind]
					if value and (not value.cell or value.cell.blocked ~= 0) then
						unusable(name, value, kind)
					end
					-- No descriptor is -1, while 0 is one.
					field.write(memory.p, index, value and value.cell.pointer or kind.is_number and -1 or nil)
				elseif not value then
					if not field.nullable then
						error(name .. ": " .. field.name .. " has to be set", 3)
					end
					field.write(memory.p, index, nil)
					field.write_length(memory.p, index, 0)
				else
					local only_reads = field.reads or reads[path]
					if not only_reads and value.store.count ~= 0 then
						cannot_write(value, 0)
					end
					local size = value.length * field.scale
					if value.layout.element == "records" then
						size = value.layout.prepare(value, only_reads, name)
					elseif value.links then
						if value.store.count ~= 0 then
							cannot_write(value, 0)
						end
						connect(value, name, reads, path .. ".")
					end
					if size > field.hi then
						error(name .. ": " .. field.name .. " is too large", 3)
					end
					field.write(memory.p, index, value.p)
					field.write_length(memory.p, index, size)
				end
			end
		end
	end

	-- Reads the handles that C put into a struct. worked: whether C wrote anything
	function settle(memory, reads, prefix, worked)
		for index = 0, memory.length - 1 do
			for number_, field in ipairs(memory.layout.links) do
				local value = memory.links[index * #memory.layout.links + number_]
				local path = prefix .. field.name
				if value and field.how == "memory" and not (field.reads or reads[path]) then
					if value.layout.element == "records" then
						value.layout.take(value, worked and field.read_length(memory.p, index) or 0)
					elseif value.links then
						settle(value, reads, path .. ".", worked)
					end
				end
			end
		end
	end

	-- One struct that says its own size, with handles after it: how descriptors go through a socket. Its size is the
	-- number of handles that there is room for.
	local function add_records(layout, class, kinds)
		local kind = kinds[layout.kind]
		local head, step = math.ceil(layout.size / 8) * 8, layout.handle_size
		local handle_type = ffi.typeof("int32_t *")
		assert(step == 4)
		layout.array = function(size)
			return ffi.new("uint64_t[?]", (head + math.ceil(size * step / 8) * 8) / 8)
		end
		function class:set_handles(list)
			if self.store.count ~= 0 or #list > self.length then
				cannot_write(self, #list)
			end
			local handles_ = {}
			for index, handle in ipairs(list) do
				if type(handle) ~= "table" or handle.kind ~= kind or not handle.cell then
					unusable("set_handles", handle, kind)
				end
				handles_[index] = handle
			end
			self.handles = handles_
		end
		function class:get_handles()
			local list = {}
			for index, handle in ipairs(self.handles or NONE) do
				list[index] = handle
			end
			return list
		end
		-- Writes the struct, and returns its length in bytes.
		function layout.prepare(memory, is_sent, name)
			local room = head + math.ceil(memory.length * step / 8) * 8
			fill(memory.p, room)
			if not is_sent then
				return room
			end
			local list = memory.handles or NONE
			if #list == 0 then
				return 0
			end
			for _, constant in ipairs(layout.constants) do
				memory.p[0][constant.path] = constant.value
			end
			memory.p[0][layout.size_path] = head + #list * step
			local numbers = cast(handle_type, cast("char *", memory.p) + head)
			for index, handle in ipairs(list) do
				if not handle.cell or handle.cell.blocked ~= 0 then
					unusable(name, handle, kind)
				end
				numbers[index - 1] = handle.cell.pointer
			end
			return head + math.ceil(#list * step / 8) * 8
		end
		-- Makes handles of what C wrote into its first `length` bytes.
		function layout.take(memory, length)
			memory.handles = {}
			length = math.min(length, head + math.ceil(memory.length * step / 8) * 8)
			local at = 0
			while at + head <= length do
				local place = cast("char *", memory.p) + at
				local one = cast(layout.pointer, place)[0]
				local size = tonumber(one[layout.size_path])
				if size < head or at + size > length then
					break
				end
				local is_ours = true
				for _, constant in ipairs(layout.constants) do
					is_ours = is_ours and one[constant.path] == constant.value
				end
				for index = 0, is_ours and (size - head) / step - 1 or -1 do
					local received = cast(handle_type, place + head)[index]
					memory.handles[#memory.handles + 1] = made(kind, received, true, NONE, false, 0)
				end
				at = at + math.ceil(size / 8) * 8
			end
		end
	end

	-- Calls that call back ---------------------------------------------------------------------------------------------

	-- The calls that run now, the innermost last: { cells, blocked, anchors, failed?, message? }
	local running = {}
	-- An error of a callback that C called when nothing ran, which no claim allows.
	local stray

	-- Fails if there's too little room on the stack for what has to work between C and Lua.
	local function make_room(depth)
		if depth > 0 then
			return make_room(depth - 1) + 1
		end
		return 0
	end

	-- cells: what the call was given. All of it, and all that it keeps, is blocked and stays alive until `leave`.
	local function enter(cells, anchors)
		if #running >= DEEPEST then
			error("too many calls of C inside of callbacks", 3)
		end
		make_room(40)
		local blocked, seen = {}, {}
		local waiting = {}
		for index = 1, #cells do
			waiting[index] = cells[index]
		end
		while #waiting > 0 do
			local cell = table.remove(waiting)
			if not seen[cell] then
				seen[cell] = true
				blocked[#blocked + 1] = cell
				for kept in pairs(cell.keeps) do
					waiting[#waiting + 1] = kept
				end
			end
		end
		local call = { cells = cells, blocked = blocked, anchors = anchors }
		for index = 1, #blocked do
			blocked[index].blocked = blocked[index].blocked + 1
			blocked[index].count = blocked[index].count + 1
		end
		running[#running + 1] = call
		return call
	end

	local function leave(call)
		running[#running] = nil
		for index = 1, #call.blocked do
			call.blocked[index].blocked = call.blocked[index].blocked - 1
		end
		for index = 1, #call.blocked do
			drop(call.blocked[index])
		end
	end

	-- An object that C gave to a callback. It is the caller's own if we know its address. temporary: the handles that end
	-- with the callback
	local function borrowed(kind, pointer, is_new, needs_arguments, temporary)
		if pointer == nil then
			return nil
		end
		local key = key_of(kind, pointer)
		local cell = kind.registry[key]
		if cell then
			local handle = handles[cell]
			if handle and handle.cell then
				return handle
			end
		else
			cell = new_cell(pointer, nil)
			register(kind, cell, key)
			if not is_new then
				cell.is_unknown, cell.blocked = true, 1
			elseif needs_arguments then
				local cells = running[#running].cells
				for index = 1, #cells do
					keep(cell, cells[index])
				end
			end
		end
		-- Without a reference of ours, C may end it after the callback, or whenever what keeps it ends.
		cell.is_temporary = not cell.release
		local handle = new_handle(kind, cell)
		temporary[#temporary + 1] = handle
		return handle
	end

	-- The function that C calls. get_function() -> the Lua function
	local function trampoline(plan, get_function, layouts, kinds, name)
		local writer = code()
		local names, given, count = {}, {}, #plan.params
		for index = 1, count do
			names[index] = "c" .. index
		end
		local list = table.concat(names, ", ")
		writer.add("local function run(f, temporary%s)", count > 0 and ", " .. list or "")
		for index, param in ipairs(plan.params) do
			local own = names[index]
			if param.how == "number" then
				given[#given + 1] = param.wide and ("%s(%s)"):format(writer.name(exact), own) or own
			elseif param.how == "float" then
				given[#given + 1] = own
			elseif param.how == "boolean" then
				given[#given + 1] = ("(%s ~= 0 and %s ~= false)"):format(own, own)
			elseif param.how == "string" then
				given[#given + 1] = ("(%s ~= nil and %s(%s) or nil)"):format(own, writer.name(C_string), own)
			elseif param.how == "memory" then
				local value = ("%s(%s, %s, %s)"):format(writer.name(copied), writer.name(layouts[param.memory]), own,
					param.of > 0 and "tonumber(" .. names[param.of] .. ")" or "1")
				given[#given + 1] = param.nullable and ("(%s ~= nil and %s or nil)"):format(own, value) or value
			elseif param.how == "handle" then
				given[#given + 1] = ("%s(%s, %s, %s, %s, temporary)"):format(writer.name(borrowed), writer.name(kinds[param.kind]),
					own, tostring(param.is_new), tostring(param.keep == "arguments"))
			end
		end
		writer.add("local r = f(%s)", table.concat(given, ", "))
		if plan.result then
			if plan.result.how == "boolean" then
				writer.add("if %s(r) ~= 'boolean' then %s(%q, 'a Boolean has to be returned', r) end", writer.name(type),
					writer.name(refuse), name)
				writer.add("r = r and 1 or 0")
			else
				writer.add("if %s(r) ~= 'number' then %s(%q, 'a number has to be returned', r) end", writer.name(type),
					writer.name(refuse), name)
				write_number_check(writer, plan.result, "r", name)
			end
			writer.add("return r")
		end
		writer.add("end")
		local answer = plan.result and number(plan.answer) or ""
		local running_, protect, get = writer.name(function()
			return running[#running]
		end), writer.name(pcall), writer.name(get_function)
		writer.add("return function(%s)", list)
		writer.add("local call = %s()", running_)
		writer.add("if not call then %s(%q) return %s end", writer.name(function(label)
			stray = stray or label .. ": C called it when no call was running"
		end), name, answer)
		writer.add("if call.failed then return %s end", answer)
		writer.add("local temporary = {}")
		writer.add("local ok, r = %s(run, %s(), temporary%s)", protect, get, count > 0 and ", " .. list or "")
		writer.add("%s(temporary)", writer.name(function(temporary)
			for index = 1, #temporary do
				local cell = temporary[index].cell
				if cell then
					cell.is_temporary = nil
					drop(empty(temporary[index]))
				end
			end
		end))
		writer.add("if ok then return %s end", plan.result and "r" or "")
		writer.add("call.failed, call.message = true, r")
		writer.add("return %s", answer)
		writer.add("end")
		local made_function = writer.finish("=" .. name)
		uncompiled(made_function, true)
		return made_function
	end

	-- One that C keeps, as a cell.
	local function kept_callback(plan, type_, f, layouts, kinds, name)
		if type(f) ~= "function" then
			refuse(name, "a function expected", f)
		end
		-- LuaJIT has room for some hundred.
		local ok, pointer = pcall(cast, type_, trampoline(plan, function()
			return f
		end, layouts, kinds, name))
		if not ok then
			error(name .. ": too many callbacks are kept at once", 3)
		end
		return new_cell(pointer, function()
			pointer:free()
		end)
	end

	-- Calls ------------------------------------------------------------------------------------------------------------

	local function overlap(name, a, b)
		if a and b and a.store == b.store and a.length > 0 and b.length > 0 then
			local a_from, b_from = tonumber(cast("uintptr_t", a.p)), tonumber(cast("uintptr_t", b.p))
			if a_from < b_from + b.length * b.layout.size and b_from < a_from + a.length * a.layout.size then
				error(name .. ": C writes to one of two memories that overlap", 3)
			end
		end
	end

	local function raise(call)
		error(call.message, 0)
	end

	-- The cell that stands for memory while C keeps it. C may write to it later: only if is_written, and then nothing else
	-- that C keeps may rely on it. Lua may write to it: only if may_change.
	local function kept_memory(memory, is_written, may_change)
		local store = memory.store
		if not is_written and not may_change then
			return store
		end
		local cell = new_cell(nil, function()
			store.written = store.written - 1
		end)
		cell.anchor, cell.is_written = memory, true
		store.written = (store.written or 0) + 1
		if not may_change then
			keep(cell, store)
		end
		return cell
	end

	local function is_written(cell)
		return cell.is_written or (cell.written or 0) > 0
	end

	-- For memory that has to stay as it is. What C shows of an object can be memory that is kept elsewhere.
	local function check_constant(memory)
		if memory and is_any(memory.store, is_written) then
			error("this " .. memory.layout.name .. " can't be kept, as something else that keeps it may change it", 3)
		end
	end

	-- Two that keep each other would never be freed.
	local function check_circle(kept, keeper)
		if kept and is_any(kept.cell or kept.store, function(cell)
			return cell == keeper.cell
		end) then
			error("this can't be kept by what it needs itself", 3)
		end
	end

	local function store_of(memory)
		return memory and memory.store or nil
	end

	-- Adds the cells of all that a struct with addresses leads to.
	local function add_linked(cells, memory)
		for _, value in pairs(memory and memory.links or NONE) do
			cells[#cells + 1] = value.store or value.cell
			add_linked(cells, value)
		end
		for _, handle in ipairs(memory and memory.handles or NONE) do
			cells[#cells + 1] = handle.cell
		end
	end

	local function set_ready(cell, name)
		cell.ready = cell.ready or {}
		cell.ready[name] = true
	end

	-- Where C has errno, for the thread that runs Lua. LuaJIT doesn't compile ffi.errno(0).
	local errno

	local function wrap(plan, c_function, library)
		local writer = code()
		local name = plan.name
		local layouts, kinds, prefix = library.layouts, library.kinds, library.prefix
		local calls_back = plan.calls_back
		local values, before, after, cells, keeps, anchors, sites = {}, {}, {}, {}, {}, {}, {}
		local arguments = {}
		for index = 1, plan.arguments do
			arguments[index] = "a" .. index
		end
		writer.add("return function(%s)", table.concat(arguments, ", "))
		writer.add("if %s() then %s() end", writer.name(function()
			return stray
		end), writer.name(function()
			error(stray, 3)
		end))
		local makes = false
		for _, result in ipairs(plan.results) do
			makes = makes or result.how == "handle" or result.how == "window"
		end
		for _, param in ipairs(plan.params) do
			makes = makes or param.how == "callback" or param.how == "memory" and layouts[param.memory].links ~= nil
		end
		if makes then
			writer.add("%s()", writer.name(sweep))
		end
		local releases
		-- Checks first. Nothing changes until all have passed.
		for index, param in ipairs(plan.params) do
			local own, label = "a" .. param.index, name .. ", " .. param.label
			local how = param.how
			local optional = param.nullable and param.index > 0
			if optional then
				writer.add("if %s ~= nil then", own)
			end
			if how == "number" or how == "float" or how == "flags" or how == "choice" then
				write_number_check(writer, param, own, label)
				values[index] = own
			elseif how == "boolean" then
				values[index] = param.type == "bool" and ("(%s and true or false)"):format(own) or ("(%s and 1 or 0)"):format(own)
			elseif how == "constant" then
				values[index] = number(param.lo)
			elseif how == "null" then
				values[index] = "nil"
			elseif how == "string" then
				writer.add("if %s(%s) ~= 'string' then %s(%q, 'a String expected', %s) end", writer.name(type), own,
					writer.name(refuse), label, own)
				writer.add("if %s(%s, '\\0', 1, true) then %s(%q) end", writer.name(find), own,
					writer.name(refuse_text), label)
				values[index] = own
				anchors[#anchors + 1] = own
			elseif how == "memory" then
				local layout = layouts[param.memory]
				writer.add("if %s(%s) ~= 'table' or %s.layout ~= %s then %s(%q, %q, %s) end", writer.name(type), own, own,
					writer.name(layout), writer.name(refuse), label, "a " .. layout.name .. " expected", own)
				if param.least > 0 then
					writer.add("if %s.length < %d then %s(%q, 'at least %d elements expected', %s.length) end", own, param.least,
						writer.name(refuse), label, param.least, own)
				end
				if param.writes or layout.links then
					writer.add("if %s.store.count ~= 0 then %s(%s, 0) end", own, writer.name(cannot_write), own)
				end
				if param.keep ~= "nothing" and not param.may_change then
					writer.add("%s(%s)", writer.name(check_constant), own)
				end
				values[index] = param.nullable and ("(%s and %s.p)"):format(own, own) or own .. ".p"
				cells[#cells + 1] = ("%s(%s)"):format(writer.name(store_of), own)
				anchors[#anchors + 1] = own
				if layout.links then
					local reads = writer.name(set_of(param.reads_inside))
					before[#before + 1] = ("%s%s(%s, %q, %s, '')"):format(param.nullable and "if " .. own .. " then " or "",
						writer.name(connect), own, label, reads) .. (param.nullable and " end" or "")
					after[#after + 1] = { own = own, reads = reads }
				end
			elseif how == "length" or how == "count" then
				local memory = "a" .. plan.params[param.of].index
				local size = ("(%s and %s.length or 0) * %d"):format(memory, memory, param.scale)
				writer.add("if %s > %s then %s(%q, 'a smaller memory expected', %s) end", size, number(param.hi),
					writer.name(refuse), label, memory)
				values[index] = size
				for _, other in ipairs(param.also) do
					local one = "a" .. plan.params[other].index
					writer.add("if %s and %s and %s.length ~= %s.length then %s(%q, 'as many as in the other memory expected', %s.length) end",
						one, memory, one, memory, writer.name(refuse), name .. ", " .. plan.params[other].label, one)
				end
			elseif how == "exchange" then
				write_number_check(writer, param, own, label)
			elseif how == "handle" then
				local kind = kinds[param.kind]
				writer.add("if %s(%s) ~= 'table' or %s.kind ~= %s or not %s.cell or %s then %s(%q, %s, %s) end", writer.name(type),
					own, own, writer.name(kind), own, param.during and own .. ".cell.is_unknown" or own .. ".cell.blocked ~= 0",
					writer.name(unusable), label, own, writer.name(kind))
				if param.after ~= "" then
					writer.add("if not (%s.cell.ready and %s.cell.ready[%q]) then %s(%q, 2) end", own, own, param.after,
						writer.name(error), label .. ": " .. param.after .. " has to work with this " .. kind.name .. " first")
				end
				if param.leads then
					writer.add("if not %s.cell.is_new then %s(%q, %s.cell) end", own, writer.name(check_channel), label, own)
				end
				if param.keep == "release" then
					releases = own
				end
				values[index] = param.nullable and ("(%s and %s.cell.pointer)"):format(own, own) or own .. ".cell.pointer"
				cells[#cells + 1] = param.nullable and ("(%s and %s.cell)"):format(own, own) or own .. ".cell"
			end
			if optional then
				writer.add("end")
			end
			-- Places are made anew if a callback could call this function again before they are read.
			if how == "place" or how == "count" or how == "exchange" then
				local place = ffi.typeof(param.type:gsub("@", prefix) .. "[?]")
				local initial = how == "exchange" and own or how == "count" and values[index] or param.scale == 0 and "nil" or "0"
				local count = math.max(param.least, 1)
				if calls_back then
					writer.add("local p%d = %s(%d)", index, writer.name(place), count)
				else
					writer.add("local p%d = %s", index, writer.name(place(count)))
				end
				for number_ = 0, count - 1 do
					before[#before + 1] = ("p%d[%d] = %s"):format(index, number_, initial)
				end
				values[index] = "p" .. index
			end
		end
		for one, a in ipairs(plan.params) do
			for other = one + 1, #plan.params do
				local b = plan.params[other]
				if a.how == "memory" and b.how == "memory" and (a.writes or b.writes) then
					writer.add("%s(%q, a%d, a%d)", writer.name(overlap), name, a.index, b.index)
				end
			end
		end

		for _, param in ipairs(plan.params) do
			if param.keep == "param" and (param.how == "handle" or param.how == "memory") then
				writer.add("%s(a%d, a%d)", writer.name(check_circle), param.index, plan.params[param.keeper].index)
			end
		end

		if releases then
			-- What still counts for it lets it live, and it ends later. One that C only showed us isn't ours to end.
			writer.add("local cell = %s(%s)", writer.name(empty), releases)
			writer.add("if cell.count > 1 or not cell.release then %s(cell) return %s end", writer.name(drop),
				plan.results[1] and plan.results[1].how == "number" and "0" or plan.results[1] and "true" or "")
			writer.add("cell.release = nil")
			for index, param in ipairs(plan.params) do
				if param.keep == "release" then
					values[index] = "cell.pointer"
				end
			end
		end
		for _, line in ipairs(before) do
			writer.add("%s", line)
		end

		-- What C keeps is kept before the call, so that no error in between can leave it out.
		local function cell_of(index)
			local param = plan.params[index]
			local own = "a" .. param.index
			if param.how == "handle" then
				return own .. ".cell"
			elseif param.how == "callback" then
				return "k" .. index
			elseif param.how == "string" then
				return ("%s(%s)"):format(writer.name(function(text)
					local cell = new_cell(nil, nil)
					cell.anchor = text
					return cell
				end), own)
			elseif param.keep ~= "nothing" then
				return ("%s(%s, %s, %s)"):format(writer.name(kept_memory), own, tostring(param.writes), tostring(param.may_change))
			end
			return own .. ".store"
		end
		for index, param in ipairs(plan.params) do
			local own = "a" .. param.index
			if param.how == "callback" then
				local label = name .. ", " .. param.label
				local callback = param.callback
				local type_ = ffi.typeof((callback.type:gsub("@", prefix)))
				if callback.lasts == "call" then
					local site = {}
					site.pointer = cast(type_, trampoline(callback, function()
						return site.current
					end, layouts, kinds, label))
					local site_name = writer.name(site)
					writer.add("if %s(%s) ~= 'function' then %s(%q, 'a function expected', %s) end", writer.name(type), own,
						writer.name(refuse), label, own)
					sites[#sites + 1] = { name = site_name, own = own, index = index }
					values[index] = site_name .. ".pointer"
				else
					writer.add("local k%d = %s(%s, %s, %s, %s, %s, %q)", index, writer.name(kept_callback), writer.name(callback),
						writer.name(type_), own, writer.name(layouts), writer.name(kinds), label)
					writer.add("%s(%s, k%d)", writer.name(keep), cell_of(callback.keeper), index)
					values[index] = ("k%d.pointer"):format(index)
				end
			elseif param.keep == "param" or param.keep == "forever" then
				local keeper = param.keep == "param" and cell_of(param.keeper) or writer.name(library.forever)
				writer.add("%s%s(%s, %s)%s", param.nullable and "if " .. own .. " then " or "", writer.name(keep), keeper,
					cell_of(index), param.nullable and " end" or "")
			end
		end

		if calls_back then
			local list = {}
			for index, cell in ipairs(cells) do
				-- One that is missing leaves no gap.
				list[index] = ("cells[#cells + 1] = %s"):format(cell)
			end
			writer.add("local cells = {} %s", table.concat(list, " "))
			for _, one in ipairs(after) do
				writer.add("%s(cells, %s)", writer.name(add_linked), one.own)
			end
			writer.add("local call = %s(cells, { %s })", writer.name(enter), table.concat(anchors, ", "))
			for _, site in ipairs(sites) do
				writer.add("local s%d = %s.current %s.current = %s", site.index, site.name, site.name, site.own)
			end
		end
		if plan.sets_errno then
			writer.add("%s[0] = 0", writer.name(errno))
		end
		local returns = plan.results[1] and plan.results[1].from == 0 or plan.failure.how ~= "never"
		writer.add("%s%s(%s)", returns and "local r = " or "", writer.name(c_function), table.concat(values, ", "))
		if plan.sets_errno then
			writer.add("local e = %s()", writer.name(ffi.errno))
		end
		if calls_back then
			for _, site in ipairs(sites) do
				writer.add("%s.current = s%d", site.name, site.index)
			end
			writer.add("%s(call)", writer.name(leave))
		end
		if releases then
			writer.add("%s(cell)", writer.name(drop))
		end

		-- Results.
		local failure = plan.failure
		local test
		if failure.how == "value" then
			test = ("r == %s"):format(number(failure.value))
			if failure.value == 0 or failure.value == 1 then
				-- LuaJIT makes a Boolean of a _Bool.
				test = ("(%s or r == %s)"):format(test, tostring(failure.value == 1))
			end
		elseif failure.how == "null" then
			test = "r == nil"
		elseif failure.how == "address" then
			test = ("%s(%s('intptr_t', r)) == %s"):format(writer.name(tonumber), writer.name(cast), number(failure.value))
		elseif failure.how == "object" then
			test = ("r == nil or r == %s"):format(writer.name(library.empties[failure.name]))
		elseif failure.how == "below" then
			test = ("r < %s"):format(number(failure.value))
		elseif failure.how == "asked" then
			test = ("%s(r) ~= 0"):format(writer.name(library.function_of(failure.name)))
		end
		for _, one in ipairs(after) do
			writer.add("if %s then %s(%s, %s, '', %s) end", one.own, writer.name(settle), one.own, one.reads,
				test and "not (" .. test .. ")" or "true")
		end
		if calls_back then
			writer.add("if call.failed then %s(call) end", writer.name(raise))
		end
		local names, missing = {}, {}
		for index, result in ipairs(plan.results) do
			for number_ = 1, result.from > 0 and result.count or 1 do
				names[#names + 1] = "o" .. #names + 1
				missing[#missing + 1] = result.how == "done" and "false" or "nil"
				if result.is_always then
					local place = ("p%d[%d]"):format(result.from, number_ - 1)
					missing[#missing] = result.how == "boolean" and ("(%s ~= 0 and %s ~= false)"):format(place, place)
						or ("%s(%s)"):format(writer.name(result.wide and exact or tonumber), place)
				end
			end
		end
		if test then
			if plan.sets_errno then
				missing[#missing + 1] = "e ~= 0 and e or nil"
			elseif failure.reason ~= "" then
				missing[#missing + 1] = ("%s(%s(r))"):format(writer.name(tonumber), writer.name(library.function_of(failure.reason)))
			elseif failure.how == "below" then
				missing[#missing + 1] = ("%s(r)"):format(writer.name(tonumber))
			end
			writer.add("if %s then return %s end", test, table.concat(missing, ", "))
		end
		for _, param in ipairs(plan.params) do
			if plan.readies ~= "" and param.how == "handle" and param.keep ~= "release" then
				writer.add("if a%d and a%d.cell then %s(a%d.cell, %q) end", param.index, param.index, writer.name(set_ready),
					param.index, plan.readies)
			end
		end
		local at = 0
		for _, result in ipairs(plan.results) do
			for number_ = 0, result.from > 0 and result.count - 1 or 0 do
				at = at + 1
				local source = result.from > 0 and ("p%d[%d]"):format(result.from, number_) or "r"
				local needs = {}
				for index, need in ipairs(result.needs) do
					needs[index] = cell_of(need)
				end
				local needed = #needs > 0 and "{ " .. table.concat(needs, ", ") .. " }" or writer.name(NONE)
				local value
				local count = result.length > 0 and ("%s(p%d[0])"):format(writer.name(tonumber), result.length)
					or number(result.times)
				if result.how == "done" then
					value = "true"
				elseif result.how == "number" then
					value = result.wide and ("%s(%s)"):format(writer.name(exact), source)
						or ("%s(%s)"):format(writer.name(tonumber), source)
				elseif result.how == "boolean" then
					writer.add("local b%d = %s", at, source)
					value = ("(b%d ~= 0 and b%d ~= false)"):format(at, at)
				elseif result.how == "string" then
					writer.add("local t%d = %s if t%d ~= nil then", at, source, at)
					if result.release ~= "" then
						writer.add("local raw = t%d t%d = %s(raw) %s(raw) else t%d = nil end", at, at, writer.name(C_string),
							writer.name(library.function_of(result.release)), at)
					else
						writer.add("t%d = %s(t%d) else t%d = nil end", at, writer.name(C_string), at, at)
					end
					value = "t" .. at
				elseif result.how == "handle" then
					local kind = writer.name(kinds[result.kind])
					local present = kinds[result.kind].is_number and "true" or source .. " ~= nil"
					value = ("(%s and %s(%s, %s, %s, %s, %s, %d) or nil)"):format(present, writer.name(made), kind, source,
						tostring(result.release ~= ""), needed, tostring(result.is_new), result.always)
				elseif result.size_field ~= "" then
					value = ("%s(%s, %s, %q)"):format(writer.name(copied_whole), writer.name(layouts[result.memory]), source,
						result.size_field)
				elseif result.how == "copy" then
					value = ("%s(%s, %s, %s)"):format(writer.name(copied), writer.name(layouts[result.memory]), source, count)
				elseif result.how == "window" then
					value = ("%s(%s, %s, %s, %s)"):format(writer.name(window), writer.name(layouts[result.memory]), source, count,
						needed)
				end
				if result.nullable and (result.how == "copy" or result.how == "window") then
					value = ("(%s ~= nil and %s or nil)"):format(source, value)
				end
				writer.add("local o%d = %s", at, value)
			end
		end
		-- C has lowered a count to what it wrote, which can't be more than there was room for.
		for index, param in ipairs(plan.params) do
			if param.how == "count" then
				local size = ("(a%d and a%d.length or 0) * %d"):format(plan.params[param.of].index, plan.params[param.of].index,
					param.scale)
				writer.add("if %s(p%d[0]) > %s then %s(%q, 'C says it wrote more than there was room for', p%d[0]) end",
					writer.name(tonumber), index, size, writer.name(refuse), name .. ", " .. param.label, index)
			end
		end
		writer.add("return %s", table.concat(names, ", "))
		writer.add("end")
		local wrapper = writer.finish("=" .. name)
		if calls_back then
			uncompiled(wrapper, true)
		end
		return wrapper
	end

	-- Libraries --------------------------------------------------------------------------------------------------------

	ffi.cdef([[
		int bind_memfd_create(const char *name, unsigned int flags) __asm__("memfd_create");
		long bind_write(int fd, const void *bytes, size_t n) __asm__("write");
		int bind_fcntl(int fd, int command, ...) __asm__("fcntl");
		int bind_close(int fd) __asm__("close");
		int *bind_errno(void) __asm__("__errno_location");
		void *bind_memmove(void *to, const void *from, size_t n) __asm__("memmove");
	]])
	local C = ffi.C
	errno = C.bind_errno()

	-- Loads a library from its bytes, in a file that is only in memory and that nobody can change any more: a program
	-- that could write to it would write our code.
	local function open(bytes, name)
		local CLOEXEC_AND_SEALING, ADD_SEALS, ALL_SEALS = 3, 1033, 15
		local fd = C.bind_memfd_create(name, CLOEXEC_AND_SEALING)
		if fd < 0 then
			error("no memory for the library " .. name, 0)
		end
		local at = 0
		while at < #bytes do
			local count = tonumber(C.bind_write(fd, cast("const char *", bytes) + at, #bytes - at))
			if count <= 0 then
				C.bind_close(fd)
				error("no memory for the library " .. name, 0)
			end
			at = at + count
		end
		if C.bind_fcntl(fd, ADD_SEALS, cast("int", ALL_SEALS)) ~= 0 then
			C.bind_close(fd)
			error("the memory of the library " .. name .. " can't be protected", 0)
		end
		local ok, loaded = pcall(ffi.load, "/proc/self/fd/" .. fd)
		C.bind_close(fd)
		if not ok then
			error("the library " .. name .. " can't be loaded: " .. tostring(loaded), 0)
		end
		return loaded
	end

	-- The kinds of handles that several libraries share, by name.
	local shared_kinds = {}
	-- Everything that was loaded, as LuaJIT unloads a library that nothing mentions, while its functions are still used.
	local loaded = {}

	-- The memories of plain numbers, which all libraries share.
	local plain = {}
	for name, element in pairs({ Bytes = "uint8_t", Int16s = "int16_t", UInt16s = "uint16_t", Int32s = "int32_t",
		UInt32s = "uint32_t", Int64s = "int64_t", UInt64s = "uint64_t", Floats = "float", Doubles = "double" }) do
		plain[name] = { name = name, size = ffi.sizeof(element), fields = {}, element = "number",
			wide = element:find("64") ~= nil, array = ffi.typeof(element .. "[?]"), pointer = ffi.typeof(element .. " *"),
			move = C.bind_memmove }
	end

	local function build_layout(layout, prefix)
		local own = {}
		for key, value in pairs(layout) do
			own[key] = value
		end
		own.c_name = layout.c_name:gsub("@", prefix)
		own.array = ffi.typeof(own.c_name .. "[?]")
		own.pointer = ffi.typeof(own.c_name .. " *")
		own.move = C.bind_memmove
		own.smallest = 0
		if ffi.sizeof(own.c_name) ~= layout.size then
			error("LuaJIT gives " .. layout.name .. " " .. ffi.sizeof(own.c_name) .. " bytes, and not " .. layout.size, 0)
		end
		if layout.has_addresses then
			own.links = {}
		end
		for _, field in ipairs(layout.fields) do
			if not field.path:find("%.") and ffi.offsetof(own.c_name, field.path) ~= field.offset then
				error("LuaJIT puts " .. field.name .. " of " .. layout.name .. " in another place than " .. field.offset, 0)
			end
			if field.how ~= "text" then
				own.smallest = math.max(own.smallest, field.offset + 1)
			end
			if own.links and (field.how == "memory" or field.how == "handle") then
				own.links[#own.links + 1] = field
			end
		end
		return own
	end

	local function finish_layout(layout, library)
		local class = {}
		class.__index = class
		layout.class, layout.kinds = class, library.kinds
		add_common(class, layout)
		if layout.element == "records" then
			add_records(layout, class, library.kinds)
			return
		elseif layout.element == "struct" then
			write_fields(layout, class, library.layouts, library.kinds)
			layout.initialize = initializer(layout)
			for _, field in ipairs(layout.links or NONE) do
				local writer = code()
				local at = access(field.path)
				writer.add("return function(p, i, v) p[i]%s = v end, function(p, i, v) %s end, function(p, i) return %s end", at,
					field.length_path ~= "" and "p[i]" .. access(field.length_path) .. " = v" or "",
					field.length_path ~= "" and writer.name(tonumber) .. "(p[i]" .. access(field.length_path) .. ")" or "0")
				field.write, field.write_length, field.read_length = writer.finish("=" .. layout.name)
			end
			return
		end
		local writer = code()
		local own = writer.name(class)
		writer.add("function %s:get(i) if not (i >= 0 and i < self.length) then %s(self, i) end", own, writer.name(out_of_range))
		writer.add(layout.wide and "return %s(self.p[i]) end" or "return self.p[i] end", writer.name(exact))
		writer.add("function %s:set(i, v) if not (i >= 0 and i < self.length and self.store.count == 0) then %s(self, i) end", own,
			writer.name(cannot_write))
		writer.add("self.p[i] = v end")
		writer.finish("=" .. layout.name)
		add_plain(class, layout, plain.Bytes)
	end
	for _, layout in pairs(plain) do
		finish_layout(layout, NONE)
	end

	function core.load(description, bytes, name, channel)
		local prefix = "bind" .. #loaded + 1 .. "_"
		is_channel = is_channel or channel
		for _, text in ipairs(description.declarations) do
			ffi.cdef((text:gsub("@", prefix)))
		end
		local lib = bytes and open(bytes, name) or C
		loaded[#loaded + 1] = lib
		local library = { layouts = {}, kinds = {}, empties = {}, prefix = prefix, forever = new_cell(nil, nil) }
		library.forever.count = 1
		local function function_of(c_name)
			return lib[(c_name:gsub("@", prefix))]
		end
		library.function_of = function_of
		for own_name, kind in pairs(description.kinds) do
			local known = kind.is_number and shared_kinds[own_name]
			if not known then
				known = { name = kind.name, is_number = kind.is_number, registry = {},
					release = kind.release ~= "" and function_of(kind.release) or nil }
				if kind.is_number then
					shared_kinds[own_name] = known
				end
			end
			library.kinds[own_name] = known
		end
		for own_name, layout in pairs(plain) do
			library.layouts[own_name] = layout
		end
		for own_name, layout in pairs(description.layouts) do
			library.layouts[own_name] = build_layout(layout, prefix)
		end
		for own_name in pairs(description.layouts) do
			finish_layout(library.layouts[own_name], library)
		end
		for own_name, c_name in pairs(description.empties) do
			library.empties[own_name] = function_of(c_name)()
		end
		local result = { calls = {}, new = {} }
		for own_name, layout in pairs(library.layouts) do
			result.new[own_name] = function(size)
				return allocate(layout, size)
			end
		end
		for own_name, call in pairs(description.calls) do
			result.calls[own_name] = wrap(call, function_of(call.c_name), library)
		end
		return result
	end

	function core.view(text)
		if type(text) ~= "string" then
			refuse("view", "a String expected", text)
		end
		local store = new_cell(nil, nil)
		store.count, store.anchor = 1, text
		return new_memory(plain.Bytes, cast(plain.Bytes.pointer, text), #text, text, store)
	end

	function core.count()
		sweep()
		return living
	end

	return core
end
