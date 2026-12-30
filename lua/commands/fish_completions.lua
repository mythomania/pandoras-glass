-- Reads completions for the shell fish: fish has them for a thousand programs, and many programs print theirs. They say which
-- options there are, whether one takes a value, and whether that's a file. They are scripts, of which only the lines `complete ...`
-- are read. Nothing is carried out, so what a script finds out while it runs isn't here.
--
--   fish(text, source) -> List(commands.description's Command), one for each program and each command below it
local command_description = require("commands.command_description")

-- The words of a script, line by line; in `code` those that fish would have to calculate.
--: Word = { text = String, is_code = Boolean }
--: Line = { words = List(Word) }
local function parse_script_lines(text)
	--: is(text, String)
	--: returns(List(Line))
	local script_lines = {} --: is(script_lines, List(Line))
	local words = {} --: is(words, List(Word))
	local position = 1
	while position <= #text do
		local character = text:sub(position, position)
		if character == "\n" or character == ";" then
			if #words > 0 then script_lines[#script_lines + 1] = { words = words } end
			words = {}
			position = position + 1
		elseif character == "\\" and text:sub(position + 1, position + 1) == "\n" then position = position + 2
		elseif character:find("%s") then position = position + 1
		elseif character == "#" then position = text:find("\n", position, true) or #text + 1
		else
			local parts, is_code = {}, false
			while position <= #text do
				character = text:sub(position, position)
				if character:find("[%s;]") then break end
				if character == "'" or character == "\"" then
					local closing_position = position + 1
					while closing_position <= #text and text:sub(closing_position, closing_position) ~= character do closing_position = closing_position + (text:sub(closing_position, closing_position) == "\\" and 2 or 1) end
					local quoted_text = text:sub(position + 1, closing_position - 1)
					if character == "\"" and quoted_text:find("%$") then is_code = true end
					parts[#parts + 1] = (quoted_text:gsub("\\([\\'\"%$])", "%1"))
					position = closing_position + 1
				elseif character == "(" then
					local end_position = text:match("^%b()()", position)
					is_code = true
					position = type(end_position) == "number" and end_position or #text + 1
				elseif character == "\\" then
					parts[#parts + 1] = text:sub(position + 1, position + 1)
					position = position + 2
				else
					if character == "$" then is_code = true end
					parts[#parts + 1] = character
					position = position + 1
				end
			end
			local word = { text = table.concat(parts), is_code = is_code } --: is(word, Word)
			words[#words + 1] = word
		end
	end
	if #words > 0 then script_lines[#script_lines + 1] = { words = words } end
	return script_lines
end

-- The options of `complete` itself (complete.1): what each stands for, and whether it takes a value.
local LETTER_BY_LONG_OPTION = { command = "c", path = "p", ["short-option"] = "s", ["long-option"] = "l", ["old-option"] = "o", description = "d", arguments = "a", condition = "n", wraps = "w",
	["require-parameter"] = "r", exclusive = "x", ["no-files"] = "f", ["force-files"] = "F", ["keep-order"] = "k", erase = "e", ["do-complete"] = "C" } --: is(LETTER_BY_LONG_OPTION, Map(String, String))
local LETTERS_WITH_VALUE = { c = true, p = true, s = true, l = true, o = true, d = true, a = true, n = true, w = true } --: is(LETTERS_WITH_VALUE, Set(String))

return function(text, source)
	--: is(text, String)
	--: is(source, String)
	local commands = {} --: is(commands, List(command_description.Command))
	local variables = {} --: is(variables, Map(String, String))
	local function get_or_create_command(command_path)
		--: is(command_path, List(String))
		--: returns(command_description.Command)
		local command_name = table.concat(command_path, " ")
		for _, command in ipairs(commands) do
			if table.concat(command.command_path, " ") == command_name then return command end
		end
		local command = command_description.create_command(command_path, source)
		commands[#commands + 1] = command
		return command
	end
	for _, line in ipairs(parse_script_lines(text)) do
		local words = line.words
		local first_word = words[1]
		if first_word and first_word.text == "set" then
			local variable_name, variable_value = words[#words - 1], words[#words]
			if variable_name and variable_value and not variable_value.is_code then variables["$" .. variable_name.text] = variable_value.text end
		elseif first_word and first_word.text == "complete" then
			local values_by_letter = {} --: is(values_by_letter, Map(String, List(Word)))
			local index = 2
			local operands = {} --: is(operands, List(Word))
			while true do
				local word = words[index]
				if not word then break end
				local long_option, value = word.text:match("^%-%-([%w%-]+)=?(.*)$")
				local short_options = not long_option and word.text:match("^%-(%a.*)$")
				if long_option then
					local letter = LETTER_BY_LONG_OPTION[long_option]
					if letter then
						local option_values = values_by_letter[letter] or {}
						if LETTERS_WITH_VALUE[letter] and value == "" and not word.text:find("=") then
							index = index + 1
							option_values[#option_values + 1] = words[index] or word
						else
							local attached_value = { text = value or "", is_code = word.is_code } --: is(attached_value, Word)
							option_values[#option_values + 1] = attached_value
						end
						values_by_letter[letter] = option_values
					end
				elseif short_options then
					local letter_index = 1
					while letter_index <= #short_options do
						local letter = short_options:sub(letter_index, letter_index)
						local option_values = values_by_letter[letter] or {}
						if LETTERS_WITH_VALUE[letter] then
							if letter_index < #short_options then
								local attached_value = { text = short_options:sub(letter_index + 1), is_code = word.is_code } --: is(attached_value, Word)
								option_values[#option_values + 1] = attached_value
							else
								index = index + 1
								option_values[#option_values + 1] = words[index] or word
							end
							values_by_letter[letter] = option_values
							break
						end
						option_values[#option_values + 1] = word
						values_by_letter[letter] = option_values
						letter_index = letter_index + 1
					end
				else
					operands[#operands + 1] = word
				end
				index = index + 1
			end
			local function first_value_of(letter)
				--: is(letter, String)
				--: returns(Optional(Word))
				local option_values = values_by_letter[letter]
				return option_values and option_values[1]
			end
			local program_word = first_value_of("c") or operands[1]
			local program_name = program_word and (variables[program_word.text] or not program_word.is_code and program_word.text)
			if program_name and program_name ~= "" then
				local subcommand_names = {} --: is(subcommand_names, List(String))
				local condition = first_value_of("n")
				local required_subcommands = condition and (condition.text:match("__fish_seen_subcommand_from ([%l%d][%w%-_ ]*)") or condition.text:match("__fish_%w*_using_command ([%l%d][%w%-_ ]*)")
					or condition.text:match("__fish_%w*_using_subcommand ([%l%d][%w%-_ ]*)"))
				if required_subcommands and condition and not condition.text:find("not __fish_seen_subcommand_from " .. required_subcommands:gsub("%-", "%%-")) then
					for word in required_subcommands:gmatch("%S+") do subcommand_names[#subcommand_names + 1] = word end
				else
					subcommand_names = { "" }
				end
				local description_word = first_value_of("d")
				local choices_word = first_value_of("a")
				local choices = {}
				if choices_word and not choices_word.is_code and not choices_word.text:find("[%(%$]") then
					for word in choices_word.text:gmatch("[^%s]+") do choices[#choices + 1] = (word:gsub("\\t.*$", "")) end
				end
				-- "cmd1 cmd2" after seen_subcommand_from are several commands, which all have it.
				for _, subcommand_name in ipairs(subcommand_names) do
					local command = get_or_create_command(subcommand_name == "" and { program_name } or { program_name, subcommand_name })
					local names = {} --: is(names, List(command_description.OptionName))
					local requires_value = first_value_of("r") or first_value_of("x")
					local function add_option_names(name_words, prefix, value_placement)
						--: is(name_words, Optional(List(Word)))
						--: is(prefix, String)
						--: is(value_placement, command_description.ValuePlacement)
						--: returns()
						for _, name_word in ipairs(name_words or {}) do
							if not name_word.is_code and name_word.text ~= "" then
								local value_description = command_description.create_value_description("value", false)
								value_description.choices = choices
								-- Without -f or -x, files are offered.
								if requires_value and not first_value_of("x") and not first_value_of("f") and #choices == 0 and not choices_word then value_description.command_value_type = "path" end
								local value_descriptions = {} --: is(value_descriptions, List(command_description.ValueDescription))
								if requires_value then value_descriptions[1] = value_description
								elseif choices_word then
									value_description.is_optional = true
									value_descriptions[1] = value_description
								end
								names[#names + 1] = { text = prefix .. name_word.text, value_placement = value_description.is_optional and prefix == "-" and "joined" or value_placement, values = value_descriptions, suffix_name = nil }
							end
						end
					end
					add_option_names(values_by_letter.s, "-", "next")
					add_option_names(values_by_letter.o, "-", "next")
					add_option_names(values_by_letter.l, "--", "equals")
					local explanation = description_word and not description_word.is_code and description_word.text or ""
					if #names > 0 then
						local existing_option = names[1] and command_description.find_option(command, names[1].text)
						if not existing_option then command.options[#command.options + 1] = { names = names, text = explanation, section = "" } end
					elseif #choices > 0 and subcommand_name == "" and condition and (condition.text:find("needs_command") or condition.text:find("use_subcommand") or condition.text:find("not __fish_seen_subcommand_from")) then
						for _, choice in ipairs(choices) do
							if choice:find("^[%l%d][%w%-_]*$") then command.subcommands[#command.subcommands + 1] = { name = choice, text = explanation } end
						end
					end
				end
			end
		end
	end
	return commands
end
