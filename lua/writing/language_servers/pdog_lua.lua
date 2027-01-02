-- The type checker of this repository (docs/types.md, "In an editor"), for Lua files in a folder that contains it. It runs the program of
-- that folder, because each checkout is checked by its own rules.
local server_entry = require("writing.language_servers.server_entry")

-- Identifies a checkout, and is started in it. With another path here, checkouts that have the file at this one wouldn't be found.
local START_FILE_PATH = "lua/writing/language_server_start.lua"
-- The programs that bin/luajit starts. It can't be started itself, because it's a script and needs programs that the sandbox doesn't
-- contain.
local PROGRAM_NAMES = { x86_64 = { "ld-musl-x86_64.so.1", "luajit-bin" }, aarch64 = { "ld-musl-aarch64.so.1", "luajit-aarch64-bin" } }
--: is(PROGRAM_NAMES, Map(String, List(String)))

local entry = { setting_name = "pdog_lua", display_name = "The Lua type checker", language_names = { "lua" }, language_id_by_extension = { lua = "lua" }, root_marker_paths = { START_FILE_PATH }, requires_root_marker = true, find_start = function(root_folder, context)
	--: is(root_folder, String); is(context, server_entry.ServerStartContext)
	local program_names = PROGRAM_NAMES[context.processor_architecture]
	local loader, luajit = program_names and program_names[1], program_names and program_names[2]
	if not loader or not luajit then return nil end
	local server_start = { program_path = root_folder .. "/bin/" .. loader, arguments = { root_folder .. "/bin/" .. luajit, root_folder .. "/" .. START_FILE_PATH } } --: is(server_start, server_entry.ServerStart)
	return context.is_existing_file(server_start.program_path) and server_start or nil
end }
--: is(entry, server_entry.ServerEntry)
return entry
