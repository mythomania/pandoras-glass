-- Generates a typed Lua module from the descriptions of a program's commands. Each command becomes a table with a function for each option:
-- `git.log.max_count(3)`. `git.log.call({ ... })` returns a Call for commands.process_runner. Each command has its own argument type, so
-- the type checker rejects an option of another command.
--
-- generate(program_name, commands, source_description): Returns the source code. source_description: Named in the head of the file.
local command_description = require("commands.command_description")

--: local Command = command_description.Command

local KEYWORDS = {}
--: is(KEYWORDS, Set(String))
for word in ("and break do else elseif end false for function goto if in local nil not or repeat return then true until while"):gmatch("%a+") do KEYWORDS[word] = true end
-- What the table of each command has in addition to its options.
local BUILT_IN_FUNCTION_NAMES = { "call", "text", "path", "raw" }

local function identifier_from_text(text)
	--: is(text, String)
	--: returns(String)
	local lua_identifier = text:gsub("^%-+", ""):gsub("^%+", "plus_"):gsub("[^%w_]", "_")
	if lua_identifier == "" or lua_identifier:find("^%d") or lua_identifier:find("^_+$") then
		-- A name without letters and digits, such as "-#" or "-?", becomes "_" and the number of its last byte.
		local last_byte = text:byte(-1) or 0
		lua_identifier = "_" .. (lua_identifier:find("^_+$") and ("%d"):format(last_byte) or lua_identifier)
	end
	return KEYWORDS[lua_identifier] and lua_identifier .. "_" or lua_identifier
end

local function type_name_from_command_path(command_path)
	--: is(command_path, List(String))
	--: returns(String)
	local parts = {}
	for index, word in ipairs(command_path) do
		parts[index] = word:gsub("[^%w]+(%w?)", function(letter) return letter:upper() end):gsub("^%l", string.upper)
	end
	return "Of" .. table.concat(parts)
end

local function type_name_from_value(value)
	--: is(value, command_description.ValueDescription)
	--: returns(String)
	if value.has_only_listed_choices and #value.choices > 0 then
		local quoted_choices, seen = {}, {} --: is(seen, Set(String))
		for _, choice in ipairs(value.choices) do
			if not seen[choice] then quoted_choices[#quoted_choices + 1] = ("%q"):format(choice) end
			seen[choice] = true
		end
		return #quoted_choices > 1 and "OneOf(" .. table.concat(quoted_choices, ", ") .. ")" or quoted_choices[1] or "String"
	end
	return value.command_value_type == "path" and "Place" or value.command_value_type == "number" and "Number" or "String"
end

return function(program_name, commands, source_description)
	--: is(program_name, String)
	--: is(commands, List(Command))
	--: is(source_description, String)
	--: returns(String)
	-- Merges the descriptions of the same command from several sources.
	local merged_commands = {} --: is(merged_commands, List(Command))
	local commands_by_name = {} --: is(commands_by_name, Map(String, Command))
	for _, command in ipairs(commands) do
		local command_name = table.concat(command.command_path, " ")
		local existing_command = commands_by_name[command_name]
		if existing_command then command_description.merge_command(existing_command, command)
		else
			commands_by_name[command_name] = command
			merged_commands[#merged_commands + 1] = command
		end
	end
	table.sort(merged_commands, function(a, b) return table.concat(a.command_path, " ") < table.concat(b.command_path, " ") end)

	local output_lines = {} --: is(output_lines, List(String))
	local function add_line(...) output_lines[#output_lines + 1] = table.concat({ ... }) end
	add_line("-- Made by lua/commands/from_manuals/write_lua.lua from ", source_description, ". Change that or its sources, not this.")
	add_line("local words = require(\"commands.argument_list\")")
	add_line("local places = require(\"commands.path_capabilities\")")
	add_line("")
	add_line("--: local Place = places.PathCapability")
	add_line("--: local Call = words.Call")
	add_line("local M = {}")
	local used_names = {} --: is(used_names, Set(String))
	for _, command in ipairs(merged_commands) do
		local subcommand_words = {}
		for index = 2, #command.command_path do subcommand_words[#subcommand_words + 1] = command.command_path[index] end
		local command_identifier = #subcommand_words == 0 and "itself" or identifier_from_text(table.concat(subcommand_words, "_"))
		while used_names[command_identifier] do command_identifier = command_identifier .. "_" end
		used_names[command_identifier] = true
		local argument_type_name = type_name_from_command_path(command.command_path)
		local quoted_words = {}
		for index, word in ipairs(subcommand_words) do quoted_words[index] = ("%q"):format(word) end
		add_line("")
		add_line("--: ", argument_type_name, " = { is = ", ("%q"):format(table.concat(command.command_path, " ")), ", words = List(String), required_path_capabilities = List(Place) }")
		add_line("--: extends(", argument_type_name, ", words.Argument)")
		-- A function can only have 200 local variables, so each command has a block of its own.
		add_line("do")
		add_line("\tlocal command = {}")
		add_line("\tlocal function made(list, places)")
		add_line("\t\t--: is(list, List(String))")
		add_line("\t\t--: is(places, List(Place))")
		add_line("\t\t--: returns(", argument_type_name, ")")
		add_line("\t\treturn { is = ", ("%q"):format(table.concat(command.command_path, " ")), ", words = list, required_path_capabilities = places }")
		add_line("\tend")
		local function add_function(function_name, parameters, types, result_type, body)
			--: is(function_name, String)
			--: is(parameters, List(String))
			--: is(types, List(String))
			--: is(result_type, String)
			--: is(body, String)
			--: returns()
			local parameter_annotations = {} --: is(parameter_annotations, List(String))
			for index, parameter in ipairs(parameters) do parameter_annotations[index] = "is(" .. parameter .. ", " .. assert(types[index]) .. ")" end
			add_line("\tfunction command.", function_name, "(", table.concat(parameters, ", "), ")")
			if #parameter_annotations > 0 then add_line("\t\t--: ", table.concat(parameter_annotations, "; ")) end
			add_line("\t\t--: returns(", result_type, ")")
			add_line("\t\t", body)
			add_line("\tend")
		end
		add_function("call", { "arguments" }, { "List(" .. argument_type_name .. ")" }, "Call", "local list = {} --: is(list, List(words.Argument))\n\t\tfor index, argument in ipairs(arguments) do list[index] = argument end\n\t\treturn words.create_call(" .. ("%q"):format(program_name)
			.. ", { " .. table.concat(quoted_words, ", ") .. " }, list)")
		add_function("text", { "value" }, { "String" }, argument_type_name, "return made({ words.checked_operand_text(value) }, {})")
		add_function("path", { "place" }, { "Place" }, argument_type_name, "return made({ place.path }, { place })")
		add_function("raw", { "value" }, { "String" }, argument_type_name, "return made({ words.checked_text(value) }, {})")
		local used_function_names = {} --: is(used_function_names, Set(String))
		for _, function_name in ipairs(BUILT_IN_FUNCTION_NAMES) do used_function_names[function_name] = true end
		for _, option in ipairs(command.options) do
			local has_long_name = false
			for _, option_name in ipairs(option.names) do has_long_name = has_long_name or option_name.text:find("^%-%-?%w[%w%-]+") ~= nil end
			for _, option_name in ipairs(option.names) do
				-- "-n" beside "--max-count" is the same; alone it's all there is.
				if not (has_long_name and #option_name.text == 2) and option_name.text ~= "-" then
					local function_name = identifier_from_text(option_name.text)
					while used_function_names[function_name] do function_name = function_name .. "_" end
					used_function_names[function_name] = true
					local parameters, types, text_expressions, path_capability_names = {}, {}, {}, {}
					local is_optional = false
					for index, value in ipairs(option_name.values) do
						local parameter = index == 1 and "value" or "value_" .. index
						parameters[index] = parameter
						local value_type_name = type_name_from_value(value)
						if value.is_optional then is_optional = true end
						types[index] = is_optional and "Optional(" .. value_type_name .. ")" or value_type_name
						text_expressions[index] = value_type_name == "Number" and "words.text_from_number(" .. parameter .. ")" or value_type_name == "Place" and parameter .. ".path" or (value_type_name == "String" and "words.checked_text(" .. parameter .. ")" or parameter)
						if value_type_name == "Place" then path_capability_names[#path_capability_names + 1] = parameter end
					end
					local quoted_name = ("%q"):format(option_name.text)
					local suffix_expression = ""
					if option_name.suffix_name then
						parameters[#parameters + 1], types[#types + 1] = "of", "Optional(String)"
						suffix_expression = " .. (of and \":\" .. words.checked_text(of) or \"\")"
					end
					local function_body, first_text_expression = nil, text_expressions[1] --: is(function_body, Optional(String))
					if not first_text_expression then function_body = "return made({ " .. quoted_name .. suffix_expression .. " }, {})"
					else
						local path_capabilities_expression = "{ " .. table.concat(path_capability_names, ", ") .. " }"
						local words_expression
						if option_name.value_placement == "next" then words_expression = quoted_name .. suffix_expression .. ", " .. table.concat(text_expressions, ", ")
						else words_expression = ("%q"):format(option_name.text .. (option_name.value_placement == "equals" and "=" or "")) .. " .. " .. table.concat(text_expressions, ", ") end
						function_body = "return made({ " .. words_expression .. " }, " .. path_capabilities_expression .. ")"
						if is_optional then function_body = "if value then " .. function_body .. " end return made({ " .. quoted_name .. suffix_expression .. " }, {})" end
						if is_optional and #text_expressions > 1 then
							-- Some of several values can be missing, so the function accepts a list of strings.
							parameters, types = { "values" }, { "List(String)" }
							function_body = "local list = { " .. quoted_name .. " } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})"
						end
					end
					add_function(function_name, parameters, types, argument_type_name, function_body)
				end
			end
		end
		add_line("\tM.", command_identifier, " = command")
		add_line("end")
	end
	add_line("")
	add_line("return M")
	add_line("")
	return table.concat(output_lines, "\n")
end
