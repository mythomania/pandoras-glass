-- The entry point of the process that builds the program of the web page: another LuaJIT process, as it takes most of a minute. It runs outside of the sandbox
-- (sandbox.lua) and isn't type-checked, so it should only connect other modules:
--
--   page_start.lua ROOT PARENT TO, as described in companions.lua. TO: the file that it writes. Answers "done", or what went wrong
local root, parent, to = ...

local sandbox = dofile(root .. "/lua/sandbox.lua")
sandbox.modules(root .. "/lua/").install()
local sys = dofile(root .. "/lua/computer.lua")({ root = root, companion_of = parent })
if not sys then return end
local said = {}
local ok, is_good = pcall(function()
	return loadfile(root .. "/check/start.lua")({ sandbox = sandbox, directory = root .. "/check/", program = "page.lua", arguments = { "to=" .. to },
		outside = { files = sys.files, root = root, unix_time = sys.unix_time, print_error = function(text) said[#said + 1] = text end } })
end)
sys.parent:write(ok and is_good and "done" or table.concat(said, "\n") .. (ok and "" or tostring(is_good)))
-- The other side ends it.
sys.parent:watch(function() sys.parent:read(1) end)
while true do sys.wait(-1) end
