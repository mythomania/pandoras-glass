-- Runs computer.lua of this directory, which says what the computer's side of the line does, for line_random.mjs:
--
--   bin/luajit lua/everything_tests/page/run_computer.lua <handed.lua, as lua/annotated_lua/page.lua makes it for things.lua>
--
-- Each line that comes is one command; after what it leads to, a line with only "." is written.
local root = arg[0]:match("^(.*)lua/everything_tests/page/[^/]*$") .. "."
local sandbox = dofile(root .. "/lua/sandbox.lua")
local library = sandbox.modules(root .. "/lua/")
library.install()
local obey, finish = library.load(root .. "/lua/everything_tests/page/computer.lua")(library.load(arg[1])(), function(...) print(table.concat({ ... }, " ")) end)
for command in io.lines() do
	obey(command)
	print(".")
	io.flush()
end
if finish then finish() end
