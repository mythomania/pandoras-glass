-- The process that builds the program of the web page: another LuaJIT process, as it takes most of a minute. worker_process.lua starts it: start=annotated_lua.page_companion PARENT TO
--   TO: the file that it writes. Answers "done", or what went wrong

return function(outside)
	local parent, to = outside.arguments[1], outside.arguments[2]
	local sys, libraries = outside.computer({ root = outside.root, companion_of = parent, libraries = { "sqlite" }, process_name = require("pdog.startup.process_names").name("annotated_lua/page_companion") })
	if not sys then return false end
	local said = {}
	local is_good
	local trouble = outside.guarded(function()
		is_good = require("annotated_lua.starting")(outside, { program = "page.lua", arguments = { "to=" .. to }, files = sys.files, sqlite = libraries.sqlite, root = outside.root,
			-- What didn't change since the last time isn't made again.
			kept_in = { directory = to:match("^(.*/)") .. "page parts/" },
			more = { unix_time = sys.now_unix_seconds, print_error = function(text) said[#said + 1] = text end } })
	end)
	sys.parent_stream:write(is_good and "done" or table.concat(said, "\n") .. (trouble or ""))
	-- The other side ends it.
	sys.parent_stream:watch(function() sys.parent_stream:read(1) end)
	while true do sys.wait(-1) end
end
