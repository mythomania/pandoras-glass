-- Asks a program for its help, and that of each command that this names, and keeps the answers for show_description.lua and write_lua.lua:
--
--   bin/luajit lua/commands/from_manuals/record_help.lua DIRECTORY NAME PROGRAM [ARGUMENT]...
--
-- PROGRAM: what to run for NAME, best something that shuts it in. This runs the program, so it's only for one that is known to do
-- nothing else when asked like this. data/commands/known.lua says how it's asked.
local ROOT = arg[0]:match("^(.*)/lua/commands/from_manuals/[^/]*$") or "."
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local description_reader = modules.require("commands.description_reader")
local output_directory, program_name = arg[1], arg[2]
local program_facts = dofile(ROOT .. "/data/commands/known.lua")[program_name] or {}
local help_argument = program_facts.help or "--help"

local function shell_quoted(word) return "'" .. word:gsub("'", "'\\''") .. "'" end
local MAX_COMMAND_PATH_LENGTH = 4

local recorded_commands = {}
local function run_program(program_arguments)
	local command_line_parts = {}
	for index = 3, #arg do command_line_parts[#command_line_parts + 1] = shell_quoted(arg[index]) end
	for _, word in ipairs(program_arguments) do command_line_parts[#command_line_parts + 1] = shell_quoted(word) end
	local process_output = io.popen("timeout 20 " .. table.concat(command_line_parts, " ") .. " 2>&1 </dev/null")
	local text = process_output:read("*a")
	process_output:close()
	return text
end
local function record_help(command_path)
	local command_name = table.concat(command_path, " ")
	if recorded_commands[command_name] or #command_path > MAX_COMMAND_PATH_LENGTH then return end
	recorded_commands[command_name] = true
	local program_arguments = { unpack(command_path, 2) }
	table.insert(program_arguments, help_argument == "help" and 1 or #program_arguments + 1, help_argument)
	local help_text = run_program(program_arguments)
	if #command_path == 1 and program_facts.lists then
		local list_arguments = {}
		for word in program_facts.lists:gmatch("%S+") do list_arguments[#list_arguments + 1] = word end
		help_text = help_text .. "\nCommands:\n" .. run_program(list_arguments)
	end
	if #command_path == 1 and program_facts.also then help_text = help_text .. "\nCommands:\n  " .. table.concat(program_facts.also, "\n  ") .. "\n" end
	if help_text == recorded_commands.last or #help_text < 20 then return end
	recorded_commands.last = help_text
	local commands = description_reader.read_descriptions(command_name .. ".help", help_text, function() end)
	local main_command = commands[1]
	if #command_path > 1 and main_command and #main_command.options == 0 and #main_command.synopsis_forms == 0 then return end
	local file = assert(io.open(output_directory .. "/" .. command_name .. ".help", "w"))
	file:write(help_text)
	file:close()
	for _, command in ipairs(main_command and main_command.subcommands or {}) do
		if command.name ~= "help" and not command.name:find("^%-") then
			local subcommand_path = { unpack(command_path) }
			subcommand_path[#subcommand_path + 1] = command.name
			record_help(subcommand_path)
		end
	end
end
record_help({ program_name })
