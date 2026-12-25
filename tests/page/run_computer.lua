-- Runs computer.lua of this directory, which says what the computer's side of the line does, for line_random.mjs, or songs_computer.lua
-- for songs_random.mjs:
--
--   bin/luajit tests/page/run_computer.lua <handed.lua, as page/build makes it for things.lua> [songs_computer.lua]
--
-- Each line that comes is one command; after what it leads to, a line with only "." is written.
local root = arg[0]:match("^(.*)tests/page/[^/]*$") .. "."
local sandbox = dofile(root .. "/lua/sandbox.lua")
local modules = sandbox.modules(root .. "/tests/", sandbox.modules(root .. "/lua/"))
local obey = modules.load(root .. "/tests/page/" .. (arg[2] or "computer.lua"))(modules.load(arg[1])(), function(...) print(table.concat({ ... }, " ")) end,
	function(name) return modules.load(root .. "/examples/" .. name .. ".lua")() end)
for command in io.lines() do
	obey(command)
	print(".")
	io.flush()
end
