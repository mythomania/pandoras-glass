-- start.lua <program> [argument]...: runs a program of this directory inside, with what it uses of the outside.
-- The program returns whether all went well. It is handed:
--   arguments: a list
--   directory: the path of this directory
--   input(): all of the standard input
--   read(path): the bytes of a file
--   print(text), print_error(text): one line
--   clock(): the processor time used, in seconds
--   steps(body): calls it, and returns how many thousands of instructions of the interpreter that took: a measure of time
--     that doesn't depend on the machine or on what else it does
--   load(path): a Lua file as a function, inside
--   load_text(text, name, globals): a Lua source as a function that finds only these globals; name: for messages
--   compile(source) -> its bytecode without debug information, the same for the same code; or nil and the message
--   evaluate(text): the value of a Lua expression, in which no name exists
--   random(seed): math.random, started from the seed
--   collectgarbage
--   names: what exists inside, and `inside`: the same as found in a file; `luajit`: what this LuaJIT has. All as in
--     sandbox.lua's names().
-- All that runs here builds large trees once and rarely repeats a loop. Compiling costs it more than twice what it saves.
jit.off()
local directory = arg[0]:match("^(.*)/[^/]*$") or "."

local function names_of(value, depth)
	if type(value) ~= "table" or depth == 0 then
		return true
	end
	local names = {}
	for name, field in pairs(value) do
		names[name] = names_of(field, depth - 1)
	end
	return names
end
local luajit = { globals = {}, modules = {} }
for name in pairs(package.preload) do
	luajit.modules[name] = true
end
for name, module in pairs({
	ffi = require("ffi"), ["jit.opt"] = require("jit.opt"), ["jit.profile"] = require("jit.profile"),
	["jit.util"] = require("jit.util"), ["string.buffer"] = require("string.buffer"),
}) do
	luajit.modules[name] = names_of(module, 1)
end
for name, value in pairs(_G) do
	luajit.globals[name] = name == "_G" or name == "arg" or names_of(value, 2)
	if type(value) == "table" and name ~= "arg" then
		luajit.modules[name] = luajit.globals[name]
	end
end

local dump = string.dump
local sandbox = dofile(directory .. "/../lua/sandbox.lua")
local modules = sandbox.modules(directory .. "/")

local function read(path)
	local file = assert(io.open(path, "rb"))
	local source = file:read("*a")
	file:close()
	return source
end

local inside = getfenv(modules.load(directory .. "/start.lua"))
local program = modules.load(directory .. "/" .. arg[1])
os.exit(program({
	arguments = { unpack(arg, 2) },
	directory = directory,
	input = function() return io.stdin:read("*a") end,
	read = read,
	print = function(text) io.stdout:write(text, "\n") end,
	print_error = function(text) io.stderr:write(text, "\n") end,
	clock = os.clock,
	steps = function(body)
		local count = 0
		debug.sethook(function()
			count = count + 1
		end, "", 1000)
		body()
		debug.sethook()
		return count
	end,
	load = modules.load,
	load_text = function(text, name, globals) return assert(load(text, "=" .. name, "t", globals)) end,
	compile = function(source)
		local code, message = load(source, "=source", "t", {})
		if not code then
			return nil, message
		end
		return dump(code, "sd")
	end,
	evaluate = function(text) return assert(load("return " .. text, "=expression", "t", {}))() end,
	random = function(seed)
		math.randomseed(seed)
		return math.random
	end,
	collectgarbage = collectgarbage,
	names = sandbox.names(),
	inside = { globals = names_of(inside, 2), modules = { bit = names_of(inside.require("bit"), 1) } },
	luajit = luajit,
}) == true)
