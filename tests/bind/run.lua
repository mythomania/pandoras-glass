-- Runs one of the longer tests of lua/bind:
--
--   luajit tests/bind/run.lua <test> [argument ...]
--
-- attack, cases, layouts, mistakes, or types: the files here. Each is handed `outside`, below. With an ordinary LuaJIT that isn't
-- built for musl, such as one with AddressSanitizer, attack works too.
local root = arg[0]:match("^(.*)tests/bind/[^/]*$") .. "."
local ffi = require("ffi")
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

local outside = { root = root, arguments = arguments, architecture = architecture, read = read, library = library.require,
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

-- What bind.lua and core.lua take.
function outside.for_bind()
	return { ffi = ffi, uncompiled = jit.off, architecture = architecture, read = read, compile = loadstring,
		provided = { ["libc.musl-" .. architecture .. ".so.1"] = true } }
end

outside.show = function(problems)
	return dofile(root .. "/check/source_file.lua").show_all(problems, read)
end

-- The library of the tests, and all that its header declares.
outside.victim = { name = "victim", version = "victim 1", headers = { "victim.h" }, directories = { root .. "/tests/bind/" },
	defines = {}, claims = { root .. "/tests/bind/victim.claims" } }
function outside.victim_names()
	local names = { "v_item_t", "v_slice_t" }
	for name in read(root .. "/tests/bind/victim.h"):gmatch("(v_[%w_]+)%(") do
		names[#names + 1] = name
	end
	return names
end

sandbox.modules(root .. "/tests/bind/", library).load(root .. "/tests/bind/" .. arg[1] .. ".lua")(outside)
