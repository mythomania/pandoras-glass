-- Builds the argument list of a program call. No shell is involved. Arguments keep their order, because it matters to many programs, such
-- as ffmpeg, find and ImageMagick.
--
-- create_option(command, name, values, suffix): Returns the Argument for an option, or nil and an error message if it doesn't match the
--   description of the command. name: with its dashes, such as "--max-count". suffix: what follows a colon in the name, "v" for -c:v
-- create_operand(value): Returns an Argument, or nil and an error message if the program would read the value as an option.
-- create_raw_argument(text): Returns an Argument with any text, unchecked. Also for options that the description doesn't have.
-- create_call(program, subcommand_words, arguments): Returns a Call. subcommand_words: precede the arguments, such as { "log" }
-- checked_text, checked_operand_text and text_from_number raise an error if the value is invalid. The files in lua/commands/made use them.
local command_description = require("commands.command_description")
local path_capabilities = require("commands.path_capabilities")

--: local PathCapability = path_capabilities.PathCapability
--: ArgumentValue = OneOf(String, Number, PathCapability)
--: Argument = { words = List(String), required_path_capabilities = List(PathCapability) }
--: Call = { program = String, arguments = List(String), path_capabilities = List(PathCapability) }

local M = {}

-- C strings end at a zero byte, so the program would receive a truncated text.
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

-- A program reads an operand that starts with a dash as an option, such as a file or branch named "-rf".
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
