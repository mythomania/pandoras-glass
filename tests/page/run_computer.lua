-- Runs computer.lua of this directory, which says what the computer's side of the line does, for line_random.mjs:
--
--   bin/luajit tests/page/run_computer.lua <handed.lua, as page/build makes it for things.lua>
--
-- Each line that comes is one command; after what it leads to, a line with only "." is written.
local root = arg[0]:match("^(.*)tests/page/[^/]*$") .. "."
local sandbox = dofile(root .. "/lua/sandbox.lua")
local library = sandbox.modules(root .. "/lua/")
library.install()
local modules = sandbox.modules(root .. "/tests/", library)
local obey, finish = modules.load(root .. "/tests/page/computer.lua")(modules.load(arg[1])(), function(...) print(table.concat({ ... }, " ")) end)
for command in io.lines() do
	obey(command)
	print(".")
	io.flush()
end
if finish then finish() end
