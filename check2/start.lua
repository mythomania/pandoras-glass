-- start.lua <program> [argument]...: runs a program of this directory inside, with what it uses of the outside. A module
-- that isn't in this directory is looked for in check/: the parser, names.lua, source_file.lua and repository.lua.
-- The program returns whether all went well.
local directory = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/"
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
	return read(path) or read(directory .. "../check/" .. path:sub(#directory + 1))
end)

local program = modules.load(directory .. arg[1])
os.exit(program({
	arguments = { unpack(arg, 2) },
	read = function(path) return assert(read(path), "cannot read " .. path) end,
	input = function() return io.stdin:read("*a") end,
	print = function(text) io.stdout:write(text, "\n") end,
	print_error = function(text) io.stderr:write(text, "\n") end,
	clock = os.clock,
	load_text = function(text, name, globals) return assert(load(text, "=" .. name, "t", globals)) end,
	-- pcall(body), which ends with an error after so many thousand instructions
	limited = function(steps, body)
		jit.off()
		local count = 0
		debug.sethook(function()
			count = count + 1
			if count > steps then
				error("endless", 0)
			end
		end, "", 1000)
		local good, message = pcall(body)
		debug.sethook()
		jit.on()
		return good, message
	end,
	random = function(seed)
		math.randomseed(seed)
		return math.random
	end,
	names = sandbox.names(),
}) == true)
