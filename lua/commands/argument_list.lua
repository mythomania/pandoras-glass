-- The words that a command is called with. Order matters to many programs (ffmpeg, find, ImageMagick) and is harmless to the
-- others, so a call is a list, in which options and operands stand as they are to be given. Nothing passes a shell.
--
--   words.option(command, name, values, suffix) -> Argument, or nil and why not. command: commands.command_description's; name: "--max-count";
--     values: texts, numbers or places; suffix: "v" for -c:v
--   words.operand(value) -> Argument, or nil and why not
--   words.raw(text) -> Argument: any text as it is, also what no description knows of
--   words.call(program, words, arguments) -> Call, for a program (linux.commands). words: what stands first, such as { "log" }
--   words.text, words.number, words.place: what the code made by lua/commands/from_manuals/write_lua.lua is written with
local command_description = require("commands.command_description")
local path_capabilities = require("commands.path_capabilities")

--: local PathCapability = path_capabilities.PathCapability
--: ArgumentValue = OneOf(String, Number, PathCapability)
--: Argument = { words = List(String), required_path_capabilities = List(PathCapability) }
--: Call = { program = String, arguments = List(String), path_capabilities = List(PathCapability) }

local M = {}

-- C's strings end at a zero byte, so a text with one would arrive shortened.
function M.checked_text(value)
	--: is(value, String)
	--: returns(String)
	if value:find("\0", 1, true) then error("a text for a command can't have a zero byte in it", 0) end
	return value
end

function M.text_from_number(value)
	--: is(value, Number)
	--: returns(String)
	if value ~= value or value == math.huge or value == -math.huge then error("not a number that can be written", 0) end
	return value % 1 == 0 and value < 2 ^ 53 and value > -2 ^ 53 and ("%d"):format(value) or ("%.17g"):format(value)
end

-- An operand that begins with a dash would be taken for an option: "-rf" for a file of that name, or a branch somebody made.
function M.checked_operand_text(value)
	--: is(value, String)
	--: returns(String)
	if value:find("^[%-%+]") and value ~= "-" then error("as an operand, '" .. value .. "' would be taken for an option", 0) end
	return M.checked_text(value)
end

local function text_from_value(value)
	--: is(value, ArgumentValue)
	--: returns(String, Optional(PathCapability))
	if type(value) == "string" then return M.checked_text(value), nil end
	if type(value) == "number" then return M.text_from_number(value), nil end
	return value.path, value
end

function M.create_raw_argument(text)
	--: is(text, String)
	--: returns(Argument)
	return { words = { M.checked_text(text) }, required_path_capabilities = {} }
end

function M.create_operand(value)
	--: is(value, ArgumentValue)
	--: returns(Optional(Argument), Optional(String))
	if type(value) == "string" and value:find("^[%-%+]") and value ~= "-" then return nil, "'" .. value .. "' would be taken for an option" end
	local text, path_capability = text_from_value(value)
	return { words = { text }, required_path_capabilities = { path_capability } }
end

function M.create_option(command, name, values, suffix)
	--: is(command, command_description.Command)
	--: is(name, String)
	--: is(values, List(ArgumentValue))
	--: is(suffix, Optional(String))
	--: returns(Optional(Argument), Optional(String))
	local command_name = table.concat(command.command_path, " ")
	local _, option_name = command_description.find_option(command, name)
	if not option_name then return nil, command_name .. " has no option " .. name end
	if suffix and not option_name.suffix_name then return nil, name .. " has nothing after a colon" end
	local min_value_count = 0
	local accepts_many_values = false
	for _, value_description in ipairs(option_name.values) do
		if not value_description.is_optional then min_value_count = min_value_count + 1 end
		if value_description.is_repeatable then accepts_many_values = true end
	end
	if #values < min_value_count or #values > #option_name.values and not (accepts_many_values and option_name.value_placement == "next") then
		return nil, name .. " takes " .. (min_value_count == #option_name.values and "" or min_value_count .. " to ") .. #option_name.values .. " values, not " .. #values
	end
	local words, required_path_capabilities = { name .. (suffix and ":" .. M.checked_text(suffix) or "") }, {} --: is(words, List(String)); is(required_path_capabilities, List(PathCapability))
	for index, argument_value in ipairs(values) do
		local text, path_capability = text_from_value(argument_value)
		local value_description = option_name.values[index]
		if value_description and value_description.has_only_listed_choices then
			local is_listed_choice = false
			for _, choice in ipairs(value_description.choices) do is_listed_choice = is_listed_choice or choice == text end
			if not is_listed_choice then return nil, name .. " takes one of " .. table.concat(value_description.choices, ", ") .. ", not " .. text end
		end
		if value_description and value_description.command_value_type == "number" and not tonumber(text) then return nil, name .. " takes a number, not " .. text end
		if path_capability then required_path_capabilities[#required_path_capabilities + 1] = path_capability end
		local last_word = words[#words] or ""
		if index == 1 and option_name.value_placement == "equals" then words[#words] = last_word .. "=" .. text
		elseif index == 1 and option_name.value_placement == "joined" then words[#words] = last_word .. text
		else words[#words + 1] = text end
	end
	return { words = words, required_path_capabilities = required_path_capabilities }
end

function M.create_call(program, subcommand_words, arguments)
	--: is(program, String)
	--: is(subcommand_words, List(String))
	--: is(arguments, List(Argument))
	--: returns(Call)
	local words, required_path_capabilities = {}, {} --: is(words, List(String)); is(required_path_capabilities, List(PathCapability))
	for _, word in ipairs(subcommand_words) do words[#words + 1] = word end
	for _, argument in ipairs(arguments) do
		for _, word in ipairs(argument.words) do words[#words + 1] = word end
		for _, path_capability in ipairs(argument.required_path_capabilities) do required_path_capabilities[#required_path_capabilities + 1] = path_capability end
	end
	return { program = program, arguments = words, path_capabilities = required_path_capabilities }
end

return M
