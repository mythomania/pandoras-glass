-- Writes a program's commands as Lua with types, so that the checker finds a misspelled option, a missing value or a number that
-- should be a text:
--
--   bin/luajit lua/commands/from_manuals/write_lua.lua PROGRAM FILE... > lua/commands/made/PROGRAM.lua
--
-- FILE: as for show_description.lua. Several may say something of the same command; what the first ones say counts more. No text of the
-- sources gets into the result, only names, so their licenses don't either. data/commands/known.lua can say what they should have.
local ROOT = arg[0]:match("^(.*)/lua/commands/from_manuals/[^/]*$") or "."
local formatted = loadfile(ROOT .. "/lua/pdog/formatted_text.lua")(ROOT)
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local typed = modules.require("commands.lua_writer")
local sources = modules.require("commands.reader_selection")

local function read(path)
	local file = io.open(path, "rb")
	local bytes = file and file:read("*a")
	if file then file:close() end
	return bytes
end

local program = table.remove(arg, 1)
local commands, names = {}, {}
for below, text in pairs((dofile(ROOT .. "/data/commands/known.lua")[program] or {}).says or {}) do
	local called = below == "" and program or program .. " " .. below
	for _, command in ipairs(sources.read(called .. ".help", text, function() end)) do commands[#commands + 1] = command end
end
for _, path in ipairs(arg) do
	names[#names + 1] = path:match("[^/]*$")
	for _, command in ipairs(sources.read(path, assert(read(path), path), function(name) return read((path:match("^(.*)/") or ".") .. "/" .. name:match("[^/]*$")) end)) do
		if command.command_path[1] == program then commands[#commands + 1] = command end
	end
end
io.write(formatted(typed(program, commands, #names <= 4 and table.concat(names, ", ") or #names .. " sources, " .. names[1] .. " to " .. names[#names])))
