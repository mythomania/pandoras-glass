-- What is known of a command, whoever said it: a manual page, its --help, a completion for a shell, or several of them.
--
-- A Command is one that can be called: `git`, and also `git log`, which has options of its own. Everything here is what a
-- source says. What it doesn't say isn't here, and `problems` has what was seen and not understood.

-- What a value is, as far as its name tells: "path" names a file or directory, "number" is one, and "text" is all that's left,
-- also where nothing is known.
--: CommandValueType = OneOf("text", "path", "number")
-- choices: what it can be. is_closed: whether the source says that it can't be anything else
--: ValueDescription = { name = String, command_value_type = CommandValueType, choices = List(String), has_only_listed_choices = Boolean, is_optional = Boolean, is_repeatable = Boolean }
-- How the value of an option follows its name: as the next word, in the same word, or after "=".
--: ValuePlacement = OneOf("next", "joined", "equals")
-- One way to write an option. suffix: what may be added to the name, as in -c:v of `-c[:stream_specifier]`
--: OptionName = { text = String, value_placement = ValuePlacement, values = List(ValueDescription), suffix_name = Optional(String) }
-- The names that are described together. They mostly mean the same, but not always (--color, --no-color), and a source doesn't say.
--: Option = { names = List(OptionName), text = String, section = String }
-- One way to call it. operands: what isn't an option, in this order. ends_options: "--" may stand before them
--: SynopsisForm = { text = String, operands = List(ValueDescription), accepts_end_of_options_marker = Boolean }
-- What a command ended with means. code: as the source has it, "1" or ">0"
--: ExitStatusDescription = { code = String, text = String }
-- Something with a name and an explanation: a command below this one, a variable, or a letter of a format such as %H
--: NamedDescription = { name = String, text = String }
--: Command = { command_path = List(String), summary = String, synopsis_forms = List(SynopsisForm), options = List(Option), subcommands = List(NamedDescription),
--:     exit_statuses = List(ExitStatusDescription), environment_variables = List(NamedDescription), format_directives = List(NamedDescription), unparsed_texts = List(String), source_names = List(String) }

local M = {}

function M.create_command(command_path, source_name)
	--: is(command_path, List(String))
	--: is(source_name, String)
	--: returns(Command)
	return { command_path = command_path, summary = "", synopsis_forms = {}, options = {}, subcommands = {}, exit_statuses = {}, environment_variables = {}, format_directives = {}, unparsed_texts = {}, source_names = { source_name } }
end

local PATH_VALUE_NAMES = {
	file = true, files = true, filename = true, filenames = true, path = true, paths = true, pathname = true, dir = true, directory = true, directories = true, folder = true,
	infile = true, outfile = true, dirname = true, ["dir-name"] = true, filepath = true, pathspec = false, logfile = true, configfile = true, socket = false, output_file = true,
} --: is(PATH_VALUE_NAMES, Map(String, Boolean))
local NUMBER_VALUE_NAMES = { n = true, num = true, number = true, int = true, integer = true, count = true, nr = true, uint = true, ["#"] = true }
--: is(NUMBER_VALUE_NAMES, Set(String))

function M.value_type_from_name(name)
	--: is(name, String)
	--: returns(CommandValueType)
	local last_word = name:lower():match("([%w#]+)[^%w#]*$") or ""
	if name:find("[|,:=/]") then return "text" end
	return PATH_VALUE_NAMES[last_word] and "path" or NUMBER_VALUE_NAMES[last_word] and "number" or "text"
end

function M.create_value_description(name, is_optional)
	--: is(name, String)
	--: is(is_optional, Boolean)
	--: returns(ValueDescription)
	return { name = name, command_value_type = M.value_type_from_name(name), choices = {}, has_only_listed_choices = false, is_optional = is_optional, is_repeatable = false }
end

-- The option that has this name, and the name.
function M.find_option(command, option_text)
	--: is(command, Command)
	--: is(option_text, String)
	--: returns(Optional(Option), Optional(OptionName))
	for _, option in ipairs(command.options) do
		for _, name in ipairs(option.names) do
			if name.text == option_text then return option, name end
		end
	end
	return nil, nil
end

-- Adds what another source says of the same command. Where both speak of the same name, the first one is kept, but for a value
-- that only the other knows of: a source leaves things out more often than it makes them up.
function M.find_named_description(named_descriptions, name)
	--: is(named_descriptions, List(NamedDescription))
	--: is(name, String)
	--: returns(Optional(NamedDescription))
	for _, named_description in ipairs(named_descriptions) do
		if named_description.name == name then return named_description end
	end
	return nil
end

function M.merge_command(target_command, source_command)
	--: is(target_command, Command)
	--: is(source_command, Command)
	--: returns()
	if target_command.summary == "" then target_command.summary = source_command.summary end
	if #target_command.synopsis_forms == 0 then target_command.synopsis_forms = source_command.synopsis_forms end
	if #target_command.exit_statuses == 0 then target_command.exit_statuses = source_command.exit_statuses end
	if #target_command.format_directives == 0 then target_command.format_directives = source_command.format_directives end
	for _, option in ipairs(source_command.options) do
		local missing_names = {} --: is(missing_names, List(OptionName))
		local existing_option = nil --: is(existing_option, Optional(Option))
		for _, name in ipairs(option.names) do
			local matching_option, matching_name = M.find_option(target_command, name.text)
			if matching_option and matching_name then
				existing_option = existing_option or matching_option
				if #matching_name.values == 0 and #name.values > 0 then
					matching_name.values, matching_name.value_placement = name.values, name.value_placement
				elseif #matching_name.values == 1 and #name.values == 1 then
					local existing_value, added_value = matching_name.values[1], name.values[1]
					if existing_value and added_value and #existing_value.choices == 0 then existing_value.choices, existing_value.has_only_listed_choices = added_value.choices, added_value.has_only_listed_choices end
					if existing_value and added_value and existing_value.command_value_type == "text" and #existing_value.choices == 0 then existing_value.command_value_type = added_value.command_value_type end
				end
			else
				missing_names[#missing_names + 1] = name
			end
		end
		if existing_option then
			for _, name in ipairs(missing_names) do existing_option.names[#existing_option.names + 1] = name end
			if existing_option.text == "" then existing_option.text = option.text end
		elseif #missing_names > 0 then
			target_command.options[#target_command.options + 1] = { names = missing_names, text = option.text, section = option.section }
		end
	end
	local function add_missing_descriptions(named_descriptions, added_descriptions)
		--: is(named_descriptions, List(NamedDescription))
		--: is(added_descriptions, List(NamedDescription))
		--: returns()
		local existing_names = {} --: is(existing_names, Set(String))
		for _, named_description in ipairs(named_descriptions) do existing_names[named_description.name] = true end
		for _, named_description in ipairs(added_descriptions) do
			if not existing_names[named_description.name] then named_descriptions[#named_descriptions + 1] = named_description end
		end
	end
	add_missing_descriptions(target_command.subcommands, source_command.subcommands)
	add_missing_descriptions(target_command.environment_variables, source_command.environment_variables)
	for _, unparsed_text in ipairs(source_command.unparsed_texts) do target_command.unparsed_texts[#target_command.unparsed_texts + 1] = unparsed_text end
	for _, source_name in ipairs(source_command.source_names) do target_command.source_names[#target_command.source_names + 1] = source_name end
end

return M
