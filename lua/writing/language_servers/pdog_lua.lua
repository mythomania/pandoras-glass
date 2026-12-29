-- The type checker of this repository (docs/types.md, "In an editor"), for Lua in a folder that has it: each checkout is checked by its own rules, so it's that folder's own program that runs.
local server_entry = require("writing.language_servers.server_entry")

local START = "lua/writing/language_server_start.lua"
-- As bin/luajit starts it: that is a script, and needs programs that one that is shut in doesn't find.
local PROGRAMS = { x86_64 = { "ld-musl-x86_64.so.1", "luajit-bin" }, aarch64 = { "ld-musl-aarch64.so.1", "luajit-aarch64-bin" } }
--: is(PROGRAMS, Map(String, List(String)))

local entry = { setting_name = "everything_lua", people_name = "The Lua type checker", of_languages = { "lua" }, language_ids = { lua = "lua" }, root_names = { START }, needs_root = true, find_start = function(root, lookup)
	--: is(root, String); is(lookup, server_entry.StartLookup)
	local names = PROGRAMS[lookup.for_processor]
	local loader, luajit = names and names[1], names and names[2]
	if not loader or not luajit then return nil end
	local start = { start_path = root .. "/bin/" .. loader, start_words = { root .. "/bin/" .. luajit, root .. "/" .. START } } --: is(start, server_entry.ServerStart)
	return lookup.is_file_there(start.start_path) and start or nil
end }
--: is(entry, server_entry.ServerEntry)
return entry
