-- Runs computer.lua of this directory, which says what the computer's side of the line does, for line_random.mjs, or songs_computer.lua
-- for songs_random.mjs:
--
--   bin/luajit tests/page/run_computer.lua <handed.lua, as page/build makes it for things.lua> [songs_computer.lua]
--
-- Each line that comes is one command; after what it leads to, a line with only "." is written.
local root = arg[0]:match("^(.*)tests/page/[^/]*$") .. "."
local sandbox = dofile(root .. "/lua/sandbox.lua")
local library = sandbox.modules(root .. "/lua/")
library.install()
local modules = sandbox.modules(root .. "/tests/", library)
-- What tests/stored.lua needs of a test's support.
local function with_files()
	local sys = dofile(root .. "/lua/linux.lua")({ root = root, libraries = { "rows" }, only_c = true })
	local made = io.popen("mktemp -d")
	local path = made:read("*l")
	made:close()
	local function quoted(text) return "'" .. text:gsub("'", "'\\''") .. "'" end
	return { rows = sys.libraries.rows, memory = sys.memory, now_ms = require("linux.processes")(sys.c).now_ms,
		ui_texts = modules.load(root .. "/tests/ui_texts.lua")(), run = function(_, ...)
			local words = {}
			for i, word in ipairs({ ... }) do words[i] = quoted(word) end
			return os.execute(table.concat(words, " ")) == 0
		end, directory = function()
			return { path = path, read = function(name)
				local file = assert(io.open(path .. "/" .. name, "rb"))
				local bytes = file:read("*a")
				file:close()
				return bytes
			end, write = function(name, bytes)
				local file = assert(io.open(path .. "/" .. name, "wb"))
				assert(file:write(bytes))
				file:close()
			end, remove = function() os.execute("rm -r " .. quoted(path)) end }
		end }
end

local obey, finish = modules.load(root .. "/tests/page/" .. (arg[2] or "computer.lua"))(modules.load(arg[1])(), function(...) print(table.concat({ ... }, " ")) end,
	function(name) return modules.load(root .. "/examples/" .. name .. ".lua")() end, with_files)
for command in io.lines() do
	obey(command)
	print(".")
	io.flush()
end
if finish then finish() end
