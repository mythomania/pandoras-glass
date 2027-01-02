-- Runs one of the longer tests of lua/bind:
--
--   luajit lua/pdog_tests/bind/run.lua <test> [argument ...]
--
-- any, attack, cases, fewer, guarded, layouts, mistakes, random, or words: the files here. Each is handed `outside`, below.
-- With an ordinary LuaJIT that isn't built for musl, such as one with AddressSanitizer, attack, cases and random work
-- too: lua/pdog_tests/bind/building.lua.
local root = arg[0]:match("^(.*)lua/pdog_tests/bind/[^/]*$") .. "."
-- What a library prints before it stops the program would be lost otherwise.
io.stdout:setvbuf("no")
local ffi = require("ffi")
-- sandbox.lua takes it away.
local dump = string.dump
local sandbox = dofile(root .. "/lua/sandbox.lua")
local library = sandbox.modules(root .. "/lua/")
local architecture = ({ x64 = "x86_64", arm64 = "aarch64" })[jit.arch]

local function read(path)
	local file = io.open(path, "rb")
	if not file then
		return nil
	end
	local bytes = file:read("*a")
	file:close()
	return bytes
end

local arguments = {}
for index = 2, #arg do
	arguments[index - 1] = arg[index]
end

local outside = { root = root, arguments = arguments, architecture = architecture, platform = "linux-" .. architecture, read = read, library = library.require,
	require = library.require, print = print, collectgarbage = collectgarbage, traceback = debug.traceback,
	forget_compiled = jit.flush, clock = os.clock }

function outside.exit(is_good)
	os.exit(is_good)
end

ffi.cdef("int dup(int); int close(int);")
-- Closes a descriptor behind lua/bind's back.
outside.close = ffi.C.close
-- The number that the next descriptor will have.
function outside.next_descriptor()
	local number = ffi.C.dup(0)
	ffi.C.close(number)
	return number
end

function outside.write(path, text)
	local file = assert(io.open(path, "wb"))
	file:write(text)
	file:close()
end

function outside.open_log(path)
	return io.open(path, "wb")
end

outside.remove = os.remove
-- An empty file that no other run has.
outside.temporary = os.tmpname
-- Uses up a descriptor. A library is opened by the name that its descriptor has in /proc, and glibc takes the same name for
-- the same library.
local held = {}
function outside.take_descriptor()
	held[#held + 1] = io.open("/dev/null")
end
function outside.flush()
	io.stdout:flush()
end

-- What bind.lua and core.lua take.
function outside.for_bind()
	return { ffi = ffi, uncompiled = jit.off, platform = "linux-" .. architecture, read = read, compile = loadstring,
		require = library.require, provided = { ["libc.musl-" .. architecture .. ".so.1"] = true } }
end

-- The C library's entry. With an ordinary LuaJIT it is another one, which has what the tests call in the same way.
function outside.libc_entry(core)
	local entry = library.require("bind.libraries")(root .. "/").libc
	entry.builds["linux-" .. architecture][core.libc_build()] = entry.version
	return entry
end

outside.modules = sandbox.modules
-- What lua/pdog_tests/support.lua takes, for lua/pdog_tests/bind_test.lua.
function outside.for_tests(own_ffi, own_library)
	return { root = root, ffi = own_ffi, jit_off = jit.off, jit_flush = jit.flush, clock = os.clock, collectgarbage = collectgarbage,
		library = own_library.require, compile = loadstring, architecture = architecture, read = read,
		note = function() end, note_all = function() end, bytecode = function(source) return dump(loadstring(source)) end }
end

outside.show = function(problems)
	return dofile(root .. "/lua/annotated_lua/source_file.lua").show_all(problems, read)
end

-- The library of the tests, and all that its header declares.
outside.victim = { name = "victim", version = "victim 1", headers = { "victim.h" }, directories = { root .. "/data/tests/bind/" },
	defines = {}, claims = { root .. "/data/tests/bind/victim.claims" }, root = root .. "/", kept = "", builds = {} }
function outside.victim_names()
	local names = { "v_item_t", "v_slice_t", "v_label_t", "v_thing_def_t", "v_draw_t", "v_point_t", "v_thing_t", "v_row_buffer_t", "v_raster_t", "v_report_t", "v_report_output_t",
		"v_film_t.set_width", "v_film_t.set_state", "v_film_t.rate.set_num", "v_film_t.pictures", "v_film_t.width", "v_film_t.state",
		"v_film_t.start", "v_film_t.speed", "v_film_t.rate.den", "v_film_t.rate.num", "v_film_t.sizes", "v_film_t.rows",
		"v_film_t.maker.name", "v_film_t.maker.year", "v_film_t.count", "v_film_t.pictures.title", "v_picture_t.width",
		"v_picture_t.share", "v_picture_t.title", "v_picture_t.rate.num", "v_parcel_t.kind", "v_parcel_t.holds.number", "v_parcel_t.holds.set_number",
		"v_parcel_t.holds.loose", "v_parcel_t.holds.text", "v_parcel_t.holds.maker.name", "v_parcel_t.holds.maker.year", "v_parcel_t.holds.list.count",
		"v_parcel_t.holds.list.slips.kind", "v_parcel_t.holds.list.slips.text", "v_parcel_t.holds.list.slips.maker.name", "v_parcel_t.others.text",
		"v_parcel_t.others.maker.year", "v_parcel_t.tag.picture.width", "v_parcel_t.stamp.bytes.0", "v_parcel_t.stamp.bytes.1" }
	for name in read(root .. "/data/tests/bind/victim.h"):gmatch("(v_[%w_]+)%(") do
		-- What never returns, what `new` calls, and what only others call.
		names[#names + 1] = not (name == "v_stop" or name == "v_text_free" or name == "v_append_to_report_output" or name:find("^v_default_")) and name or nil
	end
	return names
end

sandbox.modules(root .. "/lua/pdog_tests/bind/", library).load_file(root .. "/lua/pdog_tests/bind/" .. arg[1] .. ".lua")(outside)
