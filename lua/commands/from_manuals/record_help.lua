-- Asks a program for its help, and that of each command that this names, and keeps the answers for show_description.lua and write_lua.lua:
--
--   bin/luajit lua/commands/from_manuals/record_help.lua DIRECTORY NAME PROGRAM [ARGUMENT]...
--
-- PROGRAM: what to run for NAME, best something that shuts it in. This runs the program, so it's only for one that is known to do
-- nothing else when asked like this. data/commands/known.lua says how it's asked.
local ROOT = arg[0]:match("^(.*)/lua/commands/from_manuals/[^/]*$") or "."
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local sources = modules.require("commands.reader_selection")
local directory, name = arg[1], arg[2]
local known = dofile(ROOT .. "/data/commands/known.lua")[name] or {}
local how = known.help or "--help"

local function quoted(word) return "'" .. word:gsub("'", "'\\''") .. "'" end
local DEEPEST = 4

local asked = {}
local function run(given)
	local line = {}
	for index = 3, #arg do line[#line + 1] = quoted(arg[index]) end
	for _, word in ipairs(given) do line[#line + 1] = quoted(word) end
	local program = io.popen("timeout 20 " .. table.concat(line, " ") .. " 2>&1 </dev/null")
	local text = program:read("*a")
	program:close()
	return text
end
local function ask(words)
	local called = table.concat(words, " ")
	if asked[called] or #words > DEEPEST then return end
	asked[called] = true
	local given = { unpack(words, 2) }
	table.insert(given, how == "help" and 1 or #given + 1, how)
	local text = run(given)
	if #words == 1 and known.lists then
		local lists = {}
		for word in known.lists:gmatch("%S+") do lists[#lists + 1] = word end
		text = text .. "\nCommands:\n" .. run(lists)
	end
	if #words == 1 and known.also then text = text .. "\nCommands:\n  " .. table.concat(known.also, "\n  ") .. "\n" end
	if text == asked.last or #text < 20 then return end
	asked.last = text
	local commands = sources.read(called .. ".help", text, function() end)
	local main = commands[1]
	if #words > 1 and main and #main.options == 0 and #main.forms == 0 then return end
	local file = assert(io.open(directory .. "/" .. called .. ".help", "w"))
	file:write(text)
	file:close()
	for _, command in ipairs(main and main.commands or {}) do
		if command.name ~= "help" and not command.name:find("^%-") then
			local below = { unpack(words) }
			below[#below + 1] = command.name
			ask(below)
		end
	end
end
ask({ name })
