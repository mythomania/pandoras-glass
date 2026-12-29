-- Looks for claims that aren't true. Between lua/bind and C it puts functions that hold C to what the claims say:
-- memory and strings that C is said not to keep are copied to the end of a page after which nothing is mapped, can't be
-- written if C is said only to read them, and are unmapped as soon as C returns. So C crashes, or the kernel says EFAULT,
-- where a claim is false and the call shows it. A claim that nothing contradicts here isn't proven by that.
--
--   luajit lua/everything_tests/bind/run.lua guarded attack|cases <victim.so> [argument ...]    the other tests, with this in between
--   luajit lua/everything_tests/bind/run.lua guarded tests                                      lua/everything_tests/bind_test.lua, likewise
--   luajit lua/everything_tests/bind/run.lua guarded random <libharfbuzz.so> <seed> <count> [free]
--     calls all of HarfBuzz that has claims, in any order, with arguments that the claims allow. free: without the pages,
--     for a library built with AddressSanitizer, which would only see the copies
--   luajit lua/everything_tests/bind/run.lua guarded false <libharfbuzz.so> <count> [number]
--     makes claims false, one after the other, and says which are noticed; number: only this one
--
-- `free` also shows whether takes_any_order holds. That needs HarfBuzz built with -DNDEBUG like ours, as it asserts what a
-- buffer holds.
--
-- What isn't looked at: large memory that C keeps for longer than a call; memory that addresses in structs lead to; and
-- objects of C.
local outside = ...
local given = outside.for_bind()
local ffi = given.ffi

ffi.cdef([[
	void *guard_mmap(void *, size_t, int, int, int, long) __asm__("mmap");
	int guard_mprotect(void *, size_t, int) __asm__("mprotect");
	int guard_madvise(void *, size_t, int) __asm__("madvise");
	int guard_fork(void) __asm__("fork");
	int guard_waitpid(int, int *, int) __asm__("waitpid");
	unsigned guard_alarm(unsigned) __asm__("alarm");
	void guard_exit(int) __asm__("_exit");
	int guard_prctl(int, unsigned long, unsigned long, unsigned long, unsigned long) __asm__("prctl");
]])
local C = ffi.C
local PAGE, ROOM = 4096, 2 ^ 36
-- From this size on, what C keeps isn't copied. Copies of it stay.
local LARGE = 65536
local NONE, READ, READ_WRITE = 0, 1, 3
local SHARED, PRIVATE, ANONYMOUS, NORESERVE, DONTNEED = 1, 2, 0x20, 0x4000, 4
local EFAULT = 14

local room = ffi.cast("char *", C.guard_mmap(nil, ROOM, NONE, PRIVATE + ANONYMOUS + NORESERVE, -1, 0))
-- What the process that calls C is doing, for the one that waits for it.
local doing = ffi.cast("char *", C.guard_mmap(nil, PAGE, READ_WRITE, SHARED + ANONYMOUS, -1, 0))
local used = 0
local function say(text)
	ffi.copy(doing, text:sub(1, PAGE - 1))
end

-- A place for so many bytes, after which nothing is mapped, and its pages.
local function place(size)
	local pages = math.ceil(size / PAGE)
	if used + (pages + 1) * PAGE > ROOM then
		error("too many copies")
	end
	local start = room + used
	used = used + (pages + 1) * PAGE
	if pages > 0 and C.guard_mprotect(start, pages * PAGE, READ_WRITE) ~= 0 then
		error("no memory")
	end
	return start + pages * PAGE - size, { start = start, size = pages * PAGE }
end

local function protect(pages, how)
	if pages.size > 0 then
		C.guard_mprotect(pages.start, pages.size, how)
	end
end

-- The size of what an address of ours leads to.
local function size_of(pointer)
	local first = pointer[0]
	if type(first) == "cdata" then
		return ffi.sizeof(first)
	end
	return ffi.sizeof((tostring(ffi.typeof(pointer)):match("^ctype<(.-) ?%*>$")))
end

local is_free = false
local called, copies = 0, 0

local function guarded(call, c_function)
	-- How many elements a memory has, by the argument that says so.
	local lengths = {}
	for index, param in ipairs(call.params) do
		if param.how == "length" or param.how == "count" then
			for _, size in ipairs(param.sizes) do
				lengths[size.of] = { at = index, scale = size.scale }
			end
		end
	end
	return function(...)
		called = called + 1
		say(call.name)
		if is_free then
			return c_function(...)
		end
		local count = select("#", ...)
		local arguments, after = { ... }, {}
		local sizes = {}
		for index, length in pairs(lengths) do
			local number = arguments[length.at]
			-- For a count, C has a place with it.
			sizes[index] = tonumber(type(number) == "cdata" and number[0] or number) / length.scale
		end
		local function move(index, from, size, writes)
			local to, pages = place(size)
			ffi.copy(to, from, size)
			if not writes then
				protect(pages, READ)
			end
			copies = copies + 1
			after[#after + 1] = { from = from, to = to, size = size, writes = writes, pages = pages }
			return ffi.cast("void *", to)
		end
		for index, param in ipairs(call.params) do
			local value = arguments[index]
			local is_kept = param.keep ~= "nothing"
			if value ~= nil and is_kept and param.how == "memory" and not param.writes
				and (sizes[index] or param.least) * size_of(value) < LARGE then
				-- C may keep it, but still not write to it or read after its end.
				arguments[index] = move(index, value, (sizes[index] or param.least) * size_of(value), false)
				after[#after] = nil
			elseif value ~= nil and not is_kept then
				if param.how == "string" then
					arguments[index] = move(index, value, #value + 1, false)
				elseif param.how == "memory" then
					local size = (sizes[index] or param.least) * size_of(value)
					arguments[index] = move(index, value, size, param.writes)
				elseif param.how == "place" or param.how == "count" or param.how == "exchange" then
					arguments[index] = move(index, value, ffi.sizeof(value), true)
				end
			end
		end
		local result = c_function(unpack(arguments, 1, count))
		local number = ffi.errno()
		for _, one in ipairs(after) do
			if one.writes then
				ffi.copy(one.from, one.to, one.size)
			end
			protect(one.pages, NONE)
			C.guard_madvise(one.pages.start, one.pages.size, DONTNEED)
		end
		if number == EFAULT and call.sets_errno then
			outside.print("FALSE  " .. call.name .. ": the kernel used memory that it shouldn't by the claims")
			C.guard_exit(3)
		end
		ffi.errno(number)
		return result
	end
end

-- What derive.lua made of each function, by its own name for it in C. A later one takes the place of an earlier.
local plans_of = {}
local change
local function note(description)
	for _, call in pairs(description.calls) do
		if change then
			change(call)
		end
		plans_of[call.c_name] = call
	end
end

local function guard(library)
	return setmetatable({}, { __index = function(functions, c_name)
		local c_function = library[c_name]
		local name = c_name:match("^bind%d+_(.*)$")
		local call = name and plans_of["@" .. name]
		if call then
			c_function = guarded(call, c_function)
		end
		functions[c_name] = c_function
		return c_function
	end })
end

local proxy = setmetatable({ C = guard(ffi.C), load = function(path)
	return guard(ffi.load(path))
end }, { __index = ffi })

-- What is kept has no plans, so they are made each time.
local KEPT = "local derived = kept.select(find_kept(entry, one), wanted)"
local library = outside.modules(outside.root .. "/lua/", nil, function(path)
	local source = given.read(path)
	if source and path:find("bind/bind.lua", 1, true) then
		local _, to = source:find(KEPT, 1, true)
		source = source:sub(1, to) .. " derived = nil" .. source:sub(to + 1)
	end
	return source
end)
local wrappers = library.require("bind.wrappers")
local describe = wrappers.describe
function wrappers.describe(plans)
	note(plans)
	return describe(plans)
end

local inner = {}
for key, value in pairs(outside) do
	inner[key] = value
end
inner.library, inner.require = library.require, library.require
function inner.for_bind()
	local own = outside.for_bind()
	own.ffi, own.require = proxy, library.require
	if is_free then
		-- What AddressSanitizer needs is there.
		own.provided = setmetatable({}, { __index = function() return true end })
	end
	return own
end
local modules = outside.modules(outside.root .. "/lua/everything_tests/bind/", library)

-- Runs f in another process. Returns whether it ended well, and what it was doing.
local function apart(f, seconds)
	say("nothing")
	outside.flush()
	local child = C.guard_fork()
	if child == 0 then
		C.guard_alarm(seconds)
		-- A crash is expected, and nobody wants a file of it.
		local SET_DUMPABLE = 4
		C.guard_prctl(SET_DUMPABLE, 0, 0, 0, 0)
		local ok, why = xpcall(f, outside.traceback)
		if not ok then
			outside.print(why)
		end
		outside.exit(ok)
	end
	local status = ffi.new("int[1]")
	C.guard_waitpid(child, status, 0)
	local signal = status[0] % 128
	-- 1: an error of Lua, which was printed.
	return status[0] == 0, ffi.string(doing) .. (signal == 14 and " took too long" or signal ~= 0 and " crashed"
		or " was the last"), status[0] == 256
end

-- Random calls ------------------------------------------------------------------------------------------------------------

local TEXTS = { "", "a", "wght=700", "latn", "en-us", "kern=0", ("x"):rep(300), "\208\176\209\143", "ot,fallback" }

-- Calls everything that a library has claims for. names: what to call; more, steady: arguments that chance wouldn't find,
-- by the name of the memory and of the kind. often: names for every other call, or nil
local function random_calls(bind, functions, new, names, more, steady, seed, count, often)
	local state = seed
	local function random(limit)
		-- Park and Miller's, which a Number can calculate exactly.
		state = state * 48271 % (2 ^ 31 - 1)
		return math.floor(state / (2 ^ 31 - 1) * limit)
	end
	local function one_of(list)
		return list[random(#list) + 1]
	end
	local pools = {}
	local depth = 0
	-- The Call of each name, and the names of those that take a handle of some kind.
	local plans, takers = {}, {}
	for _, name in ipairs(names) do
		plans[name] = plans_of["@" .. name:gsub("%.", "_")]
		for _, param in ipairs(plans[name].params) do
			if param.how == "handle" then
				takers[param.kind] = takers[param.kind] or {}
				table.insert(takers[param.kind], name)
			end
		end
	end
	local give, act

	local function number(param)
		local way = random(8)
		if way == 0 then
			return param.lo
		elseif way == 1 then
			return param.hi
		elseif way == 2 then
			return math.floor(param.lo + random(2 ^ 31) / 2 ^ 31 * (param.hi - param.lo))
		end
		return math.min(math.max(random(12) - (param.lo < 0 and 4 or 0), param.lo), param.hi)
	end
	-- Whether there is something to give, and it.
	function give(param)
		local how = param.how
		if param.nullable and random(4) == 0 then
			return true, nil
		elseif how == "number" or how == "exchange" then
			return true, number(param)
		elseif how == "float" then
			return true, math.min(math.max(one_of({ 0, 1, -1.5, 100, 1e30, 0 / 0 }), param.lo), param.hi)
		elseif how == "boolean" then
			return true, random(2) == 0
		elseif how == "choice" then
			return true, one_of(param.values)
		elseif how == "flags" then
			local value = param.required
			for _, mask in ipairs(param.masks) do
				value = random(3) == 0 and bit.bor(value, mask) or value
			end
			return true, #param.values > 0 and bit.bor(value, one_of(param.values)) % 2 ^ 32 or value % 2 ^ 32
		elseif how == "string" then
			return true, one_of(TEXTS)
		elseif how == "strings" then
			return true, random(3) == 0 and {} or { one_of(TEXTS), one_of(TEXTS) }
		elseif how == "handle" then
			local pool = pools[param.kind] or {}
			if steady[param.kind] and param.keep ~= "release" and random(2) == 0 then
				pool = steady[param.kind]
			end
			return #pool > 0, #pool > 0 and one_of(pool) or nil
		elseif how == "memory" then
			local known = more[param.memory] or {}
			if #known > 0 and not param.writes and random(2) == 0 then
				local one = one_of(known)
				return one:size() >= param.least, one
			end
			return true, new[param.memory](param.least + random(3) * random(40))
		elseif how == "callback" then
			local answer = param.callback.result
			return true, function(...)
				local at = 0
				for _, own in ipairs(param.callback.params) do
					-- What C gives back of ours isn't an argument in Lua.
					local value
					if own.how ~= "null" and own.how ~= "length" then
						at = at + 1
						value = select(at, ...)
					end
					if own.how == "handle" and value and random(2) == 0 then
						-- Those of earlier callbacks may only have been there during them.
						local pool = { value }
						for _, one in ipairs(pools[own.kind] or {}) do
							pool[#pool + 1] = one:is_open() and one or nil
						end
						pools[own.kind] = pool
						-- Some kinds are only seen here.
						if depth < 3 then
							depth = depth + 1
							act(one_of(takers[own.kind] or names))
							if often then
								act(often[1])
							end
							depth = depth - 1
						end
					end
				end
				if depth < 3 and random(4) == 0 then
					depth = depth + 1
					act(one_of(names))
					depth = depth - 1
				end
				return answer and select(2, give(answer)) or nil
			end
		end
		error("no way to make: " .. how)
	end

	local worked, refused, seen = 0, {}, {}
	function act(name)
		local call = plans[name]
		local arguments, is_possible = {}, true
		for _, param in ipairs(call.params) do
			if param.index > 0 then
				local ok, value = give(param)
				is_possible = is_possible and ok
				arguments[param.index] = value
			end
		end
		if is_possible then
			local results = { pcall(functions[(name:gsub("%.", "_"))], unpack(arguments, 1, call.arguments)) }
			if not results[1] then
				refused[name] = tostring(results[2])
			else
				worked = worked + 1
				seen[name] = true
				for index, plan in ipairs(call.results) do
					local value = results[index + 1]
					if type(value) == "table" and plan.how == "handle" then
						local pool = pools[plan.kind] or {}
						pools[plan.kind] = pool
						pool[#pool < 8 and #pool + 1 or random(8) + 1] = value
					elseif type(value) == "table" and (plan.how == "window" or plan.how == "copy") and value:size() > 0
						and value.get then
						value:get(0)
						value:get(value:size() - 1)
					end
				end
			end
			-- What is closed can't be used any more.
			for _, param in ipairs(call.params) do
				if param.keep == "release" and pools[param.kind] then
					local open = {}
					for _, one in ipairs(pools[param.kind]) do
						open[#open + 1] = one:is_open() and one or nil
					end
					pools[param.kind] = open
				end
			end
		end
		if random(200) == 0 then
			outside.collectgarbage()
			bind.count()
		end
	end
	for _ = 1, count do
		act(one_of(often and random(2) == 0 and often or names))
	end
	local kinds = 0
	for _ in pairs(seen) do
		kinds = kinds + 1
	end
	return worked, kinds, seen, refused
end

local function read_text(path)
	return assert(given.read(outside.root .. path))
end

-- A font with nothing but a table COLR, in which glyph 0 has 40 layers of one color: the fonts in lua/everything_tests/ have none.
local function layered_font()
	local function two(number)
		return string.char(math.floor(number / 256), number % 256)
	end
	local function four(number)
		return two(math.floor(number / 65536)) .. two(number % 65536)
	end
	local records = {}
	for index = 1, 40 do
		records[index] = two(index) .. two(0)
	end
	-- Version 0, one glyph, where its record is, where those of the layers are, and how many; and glyph 0 has all of them.
	local colors = two(0) .. two(1) .. four(14) .. four(20) .. two(40) .. two(0) .. two(0) .. two(40) .. table.concat(records)
	return four(0x10000) .. two(1) .. two(16) .. two(0) .. two(0) .. "COLR" .. four(0) .. four(28) .. four(#colors) .. colors
end

-- All of HarfBuzz that has claims.
local function open_harfbuzz(path)
	local own = inner.for_bind()
	local bind = library.require("bind.bind")(own)
	local libraries = library.require("bind.libraries")(outside.root .. "/")
	libraries.libc.builds[outside.platform][bind.core.libc_build()] = libraries.libc.version
	local entry = libraries.harfbuzz
	local names = {}
	local all = assert(bind.library(entry))
	for name in pairs(all.header.functions) do
		names[#names + 1] = name
	end
	table.sort(names)
	local calls = all:derive(names, entry.version).library.calls
	names = {}
	for name in pairs(calls) do
		names[#names + 1] = name
	end
	-- Those whose claims depend on an argument have to be named with it.
	for name in given.read((entry.kept:gsub("PLATFORM", outside.platform))):gmatch("\ncall ([%w_]+%.[%w_.]+)\t") do
		names[#names + 1] = name
	end
	table.sort(names)
	local functions, new = bind.load(entry, names, path)
	if not functions then
		error(new[1].message)
	end
	local more = { Bytes = { bind.memory.view("some text"), bind.memory.view("\208\176\209\143 \227\130\162"), bind.memory.view("ar") } }
	local steady = { hb_face_t = {}, hb_font_t = {}, hb_buffer_t = {} }
	for index, font in ipairs({ read_text("/data/fonts/MPLUS1p-Regular.ttf"), read_text("/data/tests/fonts/colrv1.ttf"),
		read_text("/data/tests/fonts/var.ttf"), layered_font() }) do
		more.Bytes[index + 3] = bind.memory.view(font)
		steady.hb_face_t[index] = functions.hb_face_create(functions.hb_blob_create_HB_MEMORY_MODE_READONLY(
			more.Bytes[index + 3]), 0)
		steady.hb_font_t[index] = functions.hb_font_create(steady.hb_face_t[index])
	end
	steady.hb_buffer_t[1] = functions.hb_buffer_create()
	-- They collect callbacks.
	steady.hb_paint_funcs_t = { functions.hb_paint_funcs_create() }
	steady.hb_draw_funcs_t = { functions.hb_draw_funcs_create() }
	return bind, functions, new, names, more, steady
end

-- often: see random_calls; with it, nothing is printed.
local function random_harfbuzz(path, seed, count, often)
	local bind, functions, new, names, more, steady = open_harfbuzz(path)
	local worked, kinds, seen, refused = random_calls(bind, functions, new, names, more, steady, seed, count, often)
	if often then
		return
	end
	outside.print(("seed %d: %d calls of %d of %d functions, %d calls of C, %d copies"):format(seed, worked, kinds, #names,
		called, copies))
	for _, name in ipairs(names) do
		if not seen[name] then
			outside.print("never called: " .. name .. " " .. (refused[name] or "nothing to give it"))
		end
	end
end

-- False claims ------------------------------------------------------------------------------------------------------------

-- Each way to make one claim false that this could notice: { name, what, change(call) }.
local function false_claims(calls)
	local list, names = {}, {}
	for name in pairs(calls) do
		names[#names + 1] = name
	end
	table.sort(names)
	for _, name in ipairs(names) do
		for index, param in ipairs(calls[name].params) do
			local function add(what, change_)
				list[#list + 1] = { name = name, what = what .. " (" .. param.label .. ")", change = function(call)
					change_(call.params[index])
				end }
			end
			local is_memory = param.how == "memory" or param.how == "string"
			if is_memory and param.keep ~= "nothing" then
				add("keeps nothing", function(own) own.keep = "nothing" end)
			end
			if param.how == "memory" and param.writes then
				add("only reads", function(own) own.writes = false end)
			end
			if param.how == "length" then
				add("twice as long", function(own) own.sizes[1].scale = own.sizes[1].scale * 2 end)
			end
			if param.how == "memory" and param.least > 0 then
				add("needs one less", function(own) own.least = own.least - 1 end)
			end
		end
	end
	return list
end

-- What has to be called for what a function takes, where chance finds it too rarely.
local NEEDS = { hb_color_line_get_color_stops = { "hb_paint_funcs_set_linear_gradient_func", "hb_font_paint_glyph_or_fail" } }
-- What no call can show, and why.
local HIDDEN = { ["hb_direction_from_string, twice as long (len)"] = "HarfBuzz only looks at the first letter" }

local what = table.remove(outside.arguments, 1)
if what == "attack" or what == "cases" then
	local ok, last = apart(function()
		modules.load(outside.root .. "/lua/everything_tests/bind/" .. what .. ".lua")(inner)
		outside.print(("%d calls of C, %d copies"):format(called, copies))
	end, 300)
	if not ok then
		outside.print("FAIL  " .. last)
	end
	outside.exit(ok)
elseif what == "tests" then
	local ok, last = apart(function()
		local tests = outside.modules(outside.root .. "/lua/everything_tests/", library)
		local support = tests.load(outside.root .. "/lua/everything_tests/support.lua")(outside.for_tests(proxy, library))
		local failed = 0
		for name, test in pairs(tests.load(outside.root .. "/lua/everything_tests/bind_test.lua")(support)) do
			local good, why = xpcall(test, outside.traceback)
			-- Nothing is kept here.
			if not good and not name:find("^what is kept") and not name:find("^nothing is read any more") then
				failed = failed + 1
				outside.print("FAIL  " .. name .. "\n" .. tostring(why))
			end
		end
		outside.print(("%d calls of C, %d copies"):format(called, copies))
		assert(failed == 0, "some failed")
	end, 300)
	if not ok then
		outside.print("FAIL  " .. last)
	end
	outside.exit(ok)
elseif what == "random" then
	is_free = outside.arguments[4] == "free"
	local ok, last = apart(function()
		random_harfbuzz(outside.arguments[1], tonumber(outside.arguments[2]), tonumber(outside.arguments[3]))
	end, 300)
	if not ok then
		outside.print("FAIL  " .. last)
	end
	outside.exit(ok)
else
	local _, _, _, names = open_harfbuzz(outside.arguments[1])
	local calls = {}
	for _, name in ipairs(names) do
		calls[name] = plans_of["@" .. name:gsub("%.", "_")]
	end
	local noticed, hidden, list = 0, 0, false_claims(calls)
	for number, one in ipairs(list) do
		if not outside.arguments[3] or tonumber(outside.arguments[3]) == number then
			local ok, last, is_error = true, "", false
			for seed = 1, 3 do
				if ok then
					ok, last, is_error = apart(function()
						plans_of = {}
						change = function(call)
							if call.name == one.name then
								one.change(call)
							end
						end
						random_harfbuzz(outside.arguments[1], seed, tonumber(outside.arguments[2]),
							{ one.name, unpack(NEEDS[one.name] or {}) })
					end, 60)
				end
			end
			-- That would be a mistake here, and not a claim that is noticed.
			assert(not is_error, last)
			local why = HIDDEN[one.name .. ", " .. one.what]
			noticed, hidden = noticed + (ok and 0 or 1), hidden + (ok and why and 1 or 0)
			outside.print(("%-9s %d: %s, %s: %s"):format(ok and "unnoticed" or "noticed", number, one.name, one.what,
				not ok and last or why or "nobody has said why"))
		end
	end
	outside.print(("%d of %d noticed, and %d that no call can show"):format(noticed, #list, hidden))
	outside.exit(outside.arguments[3] ~= nil or noticed + hidden == #list)
end
