-- start.lua <program> [argument]...: runs a program of this directory inside, with what it uses of the outside. The
-- program returns whether all went well. It is handed:
--   arguments: a list. directory: the path of this directory. input(): all of the standard input
--   read(path): the bytes of a file. print(text), print_error(text): one line. clock(): processor time, in seconds
--   random(seed): math.random, started from the seed. collectgarbage
--   load(path): a Lua file as a function, inside
--   load_text(text, name, globals): a Lua source as a function that finds only these globals; name: for messages
--   globals(): a new table of all that a file finds inside
--   compile(source) -> its bytecode without debug information, the same for the same code; or nil and the message
--   evaluate(text): the value of a Lua expression, in which no name exists
--   steps(body): calls it, and returns how many thousands of instructions of the interpreter that took: a measure of
--     time that doesn't depend on the machine or on what else it does
--   limited(steps, body): pcall(body), which ends with an error after so many thousand instructions
--   names: what exists inside, and `inside`: the same as found in a file; `luajit`: what this LuaJIT has. All as in
--     sandbox.lua's names()
-- Checking all types takes 0.7 GB with this, and a tenth more with the default of 200, which isn't faster.
collectgarbage("setpause", 160)
collectgarbage("setstepmul", 400)
-- The checker has far more code that runs often than fits into the default of 512 KB of machine code and 1000 traces. When either is
-- full, LuaJIT throws all of it away and begins again: that took a third of the time.
require("jit.opt").start("maxmcode=65536", "maxtrace=8000")

local directory = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/"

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
local sandbox = dofile(directory .. "../lua/sandbox.lua")

local function read(path)
	local file = io.open(path, "rb")
	local source = file and file:read("*a")
	if file then
		file:close()
	end
	return source
end
local modules = sandbox.modules(directory, nil, function(path)
	return read(path)
end)
local function globals()
	return getfenv(modules.load(directory .. "start.lua"))
end
local inside = globals()

-- Like pcall(body), and how many thousand instructions it took. There may be no more than `most`.
local function counted(most, body)
	jit.off()
	local count = 0
	debug.sethook(function()
		count = count + 1
		if count > most then
			error("endless", 0)
		end
	end, "", 1000)
	local good, message = pcall(body)
	debug.sethook()
	jit.on()
	return good, message, count
end

local program = modules.load(directory .. arg[1])
os.exit(program({
	arguments = { unpack(arg, 2) },
	directory = directory,
	read = function(path) return assert(read(path), "cannot read " .. path) end,
	input = function() return io.stdin:read("*a") end,
	print = function(text) io.stdout:write(text, "\n") end,
	print_error = function(text) io.stderr:write(text, "\n") end,
	clock = os.clock,
	collectgarbage = collectgarbage,
	load = modules.load,
	load_text = function(text, name, own) return assert(load(text, "=" .. name, "t", own)) end,
	globals = globals,
	compile = function(source)
		local code, message = load(source, "=source", "t", {})
		if not code then
			return nil, message
		end
		return dump(code, "sd")
	end,
	evaluate = function(text) return assert(load("return " .. text, "=expression", "t", {}))() end,
	steps = function(body)
		local good, message, count = counted(math.huge, body)
		return good and count or error(message, 0)
	end,
	limited = function(steps, body)
		local good, message = counted(steps, body)
		return good, message
	end,
	random = function(seed)
		math.randomseed(seed)
		return math.random
	end,
	names = sandbox.names(),
	inside = { globals = names_of(inside, 2), modules = { bit = names_of(inside.require("bit"), 1) } },
	luajit = luajit,
}) == true)
