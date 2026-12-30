-- Generates a typed Lua module for the commands of a program, so that the type checker finds misspelled options, missing values and values
-- of the wrong type:
--
--   bin/luajit lua/commands/from_manuals/write_lua.lua PROGRAM FILE... > lua/commands/made/PROGRAM.lua
--
-- FILE: See show_description.lua. If several files describe the same command, earlier ones take precedence. The result contains only names
--   and no text of the sources, so their licenses don't apply to it. `says` in data/commands/known.lua adds what the sources lack.
local ROOT = arg[0]:match("^(.*)/lua/commands/from_manuals/[^/]*$") or "."
local format_lua = loadfile(ROOT .. "/lua/pdog/formatted_text.lua")(ROOT)
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local generate_lua_module = modules.require("commands.lua_writer")
local description_reader = modules.require("commands.description_reader")

local function read_file(path)
	local file = io.open(path, "rb")
	local bytes = file and file:read("*a")
	if file then file:close() end
	return bytes
end

local program = table.remove(arg, 1)
local commands, source_names = {}, {}
for subcommand_path, text in pairs((dofile(ROOT .. "/data/commands/known.lua")[program] or {}).says or {}) do
	local command_name = subcommand_path == "" and program or program .. " " .. subcommand_path
	for _, command in ipairs(description_reader.read_descriptions(command_name .. ".help", text, function() end)) do commands[#commands + 1] = command end
end
for _, path in ipairs(arg) do
	source_names[#source_names + 1] = path:match("[^/]*$")
	for _, command in ipairs(description_reader.read_descriptions(path, assert(read_file(path), path), function(name) return read_file((path:match("^(.*)/") or ".") .. "/" .. name:match("[^/]*$")) end)) do
		if command.command_path[1] == program then commands[#commands + 1] = command end
	end
end
io.write(format_lua(generate_lua_module(program, commands, #source_names <= 4 and table.concat(source_names, ", ") or #source_names .. " sources, " .. source_names[1] .. " to " .. source_names[#source_names])))
