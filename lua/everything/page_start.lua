-- The entry point of the process that builds the program of the web page: another LuaJIT process, as it takes most of a minute. It runs outside of the sandbox
-- (sandbox.lua) and isn't type-checked, so it should only connect other modules:
--
--   page_start.lua ROOT PARENT TO, as described in companions.lua. TO: the file that it writes. Answers "done", or what went wrong
local root, parent, to = ...

local sandbox = dofile(root .. "/lua/sandbox.lua")
sandbox.modules(root .. "/lua/").install()
local sys = dofile(root .. "/lua/computer.lua")({ root = root, companion_of = parent, process_name = require("everything.starting.process_names").name("everything/page_start") })
if not sys then return end
local said = {}
local ok, is_good = pcall(function()
	return loadfile(root .. "/lua/annotated_lua/start.lua")({ sandbox = sandbox, directory = root .. "/lua/annotated_lua/", program = "page.lua", arguments = { "to=" .. to },
		-- What didn't change since the last time isn't made again. Some MB for each version of the app, and at most twice `most` (KB).
		kept_in = { directory = to:match("^(.*/)") .. "page parts/", most = 16 * 1024, files = sys.files, id = tonumber(parent) },
		outside = { files = sys.files, root = root, unix_time = sys.unix_time, print_error = function(text) said[#said + 1] = text end } })
end)
sys.parent:write(ok and is_good and "done" or table.concat(said, "\n") .. (ok and "" or tostring(is_good)))
-- The other side ends it.
sys.parent:watch(function() sys.parent:read(1) end)
while true do sys.wait(-1) end
