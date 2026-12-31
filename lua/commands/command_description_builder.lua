-- Builds descriptions of commands from the blocks of a manual page or a help text (commands.text_blocks).
--
-- build(source_blocks, command_path, source_name): Returns a list of commands, empty if the text doesn't describe any. The first is the
--   main command, the others are its subcommands on the same page. command_path: {} to read it from the page. source_name: Ends in ".help"
--   for a help text, which is read with other rules than a manual page.
local text_blocks = require("commands.text_blocks")
local command_description = require("commands.command_description")
local option_syntax = require("commands.option_syntax")
local blocks_from_help_text = require("commands.help_text_reader")

--: local Command = command_description.Command
--: local Option = command_description.Option
--: local ValueDescription = command_description.ValueDescription
--: local SynopsisForm = command_description.SynopsisForm
--: local Block = text_blocks.Block

local function normalize_heading(text)
	--: is(text, String)
	--: returns(String)
	return (text:lower():gsub("%s+", " "))
end

-- Some manual pages contain preformatted text or the output of --help, with columns made of spaces. Parses these lines as a help text.
local function parse_column_lines(source_blocks)
	--: is(source_blocks, text_blocks.Blocks)
	--: returns(text_blocks.Blocks)
	local result_blocks = {} --: is(result_blocks, text_blocks.Blocks)
	local block_index = 1
	local section = ""
	while true do
		local block = source_blocks[block_index]
		if not block then break end
		if block.text_block_type == "heading" then section = normalize_heading(block.text) end
		local lines, end_index = {}, block_index
		while true do
			local line_block = source_blocks[end_index]
			if not line_block or line_block.text_block_type ~= "line" or line_block.text:find("\t", 1, true) or line_block.character_fonts:find("I", 1, true) then break end
			lines[#lines + 1] = (" "):rep(line_block.indent_columns) .. line_block.text
			end_index = end_index + 1
		end
		local option_line_count = 0
		for _, line in ipairs(lines) do
			if line:find("^%s+%-%-?[%w%?#][%w%-]*[%s,=%[]") then option_line_count = option_line_count + 1 end
		end
		if option_line_count >= 2 and not section:find("synopsis") and not section:find("example") then
			for _, parsed_block in ipairs(blocks_from_help_text(table.concat(lines, "\n"))) do
				-- A heading in these lines is below the heading that they are in.
				if parsed_block.text_block_type == "heading" then parsed_block.text_block_type = "subheading" end
				result_blocks[#result_blocks + 1] = parsed_block
			end
			block_index = end_index
		else
			-- Copies all lines that were read. Otherwise each of them would start the same search again.
			for index = block_index, math.max(block_index, end_index - 1) do result_blocks[#result_blocks + 1] = source_blocks[index] end
			block_index = math.max(block_index + 1, end_index)
		end
	end
	return result_blocks
end

-- Splits a synopsis into tokens. Each bracket is a token. is_attached: No space separates the token from the one before.
--: Token = { text = String, font = String, is_attached = Boolean }
local function tokenize_synopsis(text, fonts)
	--: is(text, String)
	--: is(fonts, String)
	--: returns(List(Token))
	local token_list = {} --: is(token_list, List(Token))
	local position, is_attached = 1, false
	while position <= #text do
		local character = text:sub(position, position)
		if character == " " or character == "\t" then
			is_attached = false
			position = position + 1
		else
			local end_position = position
			if text:sub(position, position + 2) == "..." then end_position = position + 2
			elseif character == "<" then end_position = option_syntax.find_closing_bracket(text, position) or position
			elseif character:find("[%[%]{}%(%)|]") then end_position = position
			else
				while end_position < #text do
					local next_character = text:sub(end_position + 1, end_position + 1)
					if next_character:find("[%s%[%]{}%(%)|<]") or text:sub(end_position + 1, end_position + 3) == "..." then break end
					if fonts ~= "" and fonts:sub(position, position) == "B" and fonts:sub(end_position + 1, end_position + 1) == "I" then break end
					end_position = end_position + 1
				end
			end
			token_list[#token_list + 1] = { text = text:sub(position, end_position), font = fonts:sub(position, position), is_attached = is_attached }
			is_attached = true
			position = end_position + 1
		end
	end
	return token_list
end

-- Returns "options" for a placeholder such as "[OPTION]...", "command" for "COMMAND", and otherwise "operand".
local function placeholder_category(name)
	--: is(name, String)
	name = normalize_heading(name):gsub("[%s_]", "-"):gsub("^<(.*)>$", "%1")
	if name:find("^[%w%-]*options?$") or name:find("^[%w%-]*flags?$") or name:find("^opts?$") or name == "switches" or name == "options..." then return "options" end
	if name == "command" or name == "subcommand" or name == "cmd" or name == "sub-command" or name == "commands" then return "command" end
	return "operand"
end

-- Parses one form of a synopsis, without the first tokens, which are the command itself.
--: Synopsis = { form = SynopsisForm, options = List(Option), has_command = Boolean }
local function parse_synopsis(text, fonts, skipped_token_count)
	--: is(text, String)
	--: is(fonts, String)
	--: is(skipped_token_count, Number)
	--: returns(Synopsis)
	-- Tcl and fossil write optional parts as "?...?".
	if fonts == "" then text = text:gsub("%f[%S]%?([%w%-][^%?]*)%?", "[%1]") end
	local synopsis_tokens = tokenize_synopsis(text, fonts)
	local form = { text = text, operands = {}, accepts_end_of_options_marker = false } --: is(form, SynopsisForm)
	local synopsis_options = {} --: is(synopsis_options, List(Option))
	local has_command = false
	local token_index = skipped_token_count + 1
	-- Whether placeholders can be recognized by italics, "<name>" or capital letters.
	local has_placeholder_markup = fonts:find("I", 1, true) ~= nil or text:find("<%a") ~= nil or text:find("%f[%w]%u%u+") ~= nil
	local function is_literal(token, depth)
		--: is(token, Token)
		--: is(depth, Number)
		--: returns(Boolean)
		if token.font == "I" or token.text:find("^<") then return false end
		if token.font == "B" then return true end
		if has_placeholder_markup then return token.text:find("%l") ~= nil end
		return depth == 0 and false
	end
	local function parse_token_sequence(depth, is_optional)
		--: is(depth, Number)
		--: is(is_optional, Boolean)
		--: returns()
		local option_name_without_value = nil --: is(option_name_without_value, Optional(command_description.OptionName))
		local previous_operand = nil --: is(previous_operand, Optional(ValueDescription))
		-- In "a | b", both names belong to one operand.
		local is_alternative = false
		while true do
			local token = synopsis_tokens[token_index]
			if not token then return end
			local token_text = token.text
			token_index = token_index + 1
			if token_text == "]" or token_text == "}" or token_text == ")" then return
			elseif token_text == "[" or token_text == "{" or token_text == "(" then
				local next_token = synopsis_tokens[token_index]
				if token_text == "[" and next_token and option_name_without_value and #option_name_without_value.values == 0 and token.is_attached and not next_token.text:find("^%-") then
					-- "--color[=WHEN]"
					local value_parts = {}
					while true do
						local value_token = synopsis_tokens[token_index]
						token_index = token_index + 1
						if not value_token or value_token.text == "]" then break end
						value_parts[#value_parts + 1] = value_token.text
					end
					local value_text = table.concat(value_parts)
					option_name_without_value.values = { option_syntax.parse_value((value_text:gsub("^=", "")), true) }
					option_name_without_value.value_placement = value_text:find("^=") and "equals" or "joined"
				elseif option_name_without_value and #option_name_without_value.values == 0 and next_token and not next_token.text:find("^%-") and token_text ~= "[" then
					local value_parts = {}
					while true do
						local value_token = synopsis_tokens[token_index]
						token_index = token_index + 1
						if not value_token or value_token.text == "}" or value_token.text == ")" then break end
						value_parts[#value_parts + 1] = value_token.text
					end
					option_name_without_value.values = { option_syntax.parse_value("{" .. table.concat(value_parts) .. "}", false) }
					option_name_without_value.value_placement = token.is_attached and "joined" or "next"
				else
					local operand_count_before = #form.operands
					parse_token_sequence(depth + 1, is_optional or token_text == "[")
					local following_token = synopsis_tokens[token_index]
					if following_token and following_token.text == "..." then
						for index = operand_count_before + 1, #form.operands do
							local operand = form.operands[index]
							if operand then operand.is_repeatable = true end
						end
						token_index = token_index + 1
					end
					local last_operand = form.operands[#form.operands]
					if #form.operands > operand_count_before then previous_operand = last_operand end
				end
				option_name_without_value = nil
				is_alternative = false
			elseif token_text == "|" then
				is_alternative = previous_operand ~= nil
				option_name_without_value = nil
			elseif token_text == "..." then
				if previous_operand then previous_operand.is_repeatable = true end
			elseif token_text == "--" then
				form.accepts_end_of_options_marker = true
				option_name_without_value = nil
			elseif token_text:find("^[%-%+][%w%-%?#@%%]") or token_text:find("^%-%-%[") then
				local names = option_syntax.parse_option_names(token_text, "", true)
				local name = names and names[1]
				if names and name then
					-- "-abc" can be one option or three. This is decided at the end, by the options that the page explains.
					synopsis_options[#synopsis_options + 1] = { names = names, text = "", section = "synopsis" }
					option_name_without_value = #name.values == 0 and name or nil
					if name.value_placement == "equals" and name.values[1] and name.values[1].name == "" then
						name.values, option_name_without_value = {}, name
					end
				end
				previous_operand, is_alternative = nil, false
			else
				local is_literal_word = is_literal(token, depth)
				local category = placeholder_category(token_text)
				local value = option_syntax.parse_value(token_text, is_optional)
				if option_name_without_value and #option_name_without_value.values == 0 and not is_literal_word and (depth > 0 or token.is_attached or token.font == "I") then
					option_name_without_value.values = { option_syntax.parse_value(token_text, false) }
					option_name_without_value.value_placement = option_name_without_value.value_placement == "equals" and "equals" or token.is_attached and "joined" or "next"
					option_name_without_value = nil
				elseif category == "options" then previous_operand = nil
				elseif category == "command" and not is_literal_word then
					has_command, previous_operand = true, nil
				elseif token_text:find("^[%w<%[{@%%]") or token_text == "-" then
					option_name_without_value = nil
					if is_literal_word then
						value.choices, value.has_only_listed_choices, value.command_value_type = { token_text }, true, "text"
					end
					if is_alternative and previous_operand then
						-- An alternative for the same operand.
						previous_operand.name = previous_operand.name .. "|" .. value.name
						if previous_operand.has_only_listed_choices and value.has_only_listed_choices then previous_operand.choices[#previous_operand.choices + 1] = token_text
						else previous_operand.choices, previous_operand.has_only_listed_choices = {}, false end
						if previous_operand.command_value_type ~= value.command_value_type then previous_operand.command_value_type = "text" end
						if value.is_repeatable then previous_operand.is_repeatable = true end
					else
						form.operands[#form.operands + 1] = value
						previous_operand = value
					end
				end
				is_alternative = false
			end
		end
	end
	while token_index <= #synopsis_tokens do parse_token_sequence(0, false) end
	return { form = form, options = synopsis_options, has_command = has_command }
end

-- Reads the allowed values that clap, argparse and other libraries add to the explanation of an option.
local function read_choices_from_text(option)
	--: is(option, Option)
	--: returns()
	local choices_text = option.text:match("%[possible values: ([^%]]+)%]") or option.text:match("%[choices: ([^%]]+)%]") or option.text:match("^{([%w%-_,]+)}")
	if not choices_text then return end
	local choices = {}
	for word in choices_text:gmatch("[^,%s]+") do choices[#choices + 1] = (word:gsub("^[\"']", ""):gsub("[\"']$", "")) end
	for _, name in ipairs(option.names) do
		local value = name.values[1]
		if value and #value.choices == 0 then value.choices, value.has_only_listed_choices, value.command_value_type = choices, true, "text" end
	end
end

local function add_exit_statuses_from_text(text, exit_statuses)
	--: is(text, String)
	--: is(exit_statuses, List(command_description.ExitStatusDescription))
	--: returns()
	for code, explanation in (text .. "."):gmatch("%f[%w>](>?%d+)%f[^%w]%)?,?%s+(%a[^%.;,]+)") do
		if #code <= 4 and (explanation:find("^if ") or explanation:find("^when ") or explanation:find("^means ") or explanation:find("^on ") or explanation:find("^for ") or explanation:find("^indicates ")) then
			exit_statuses[#exit_statuses + 1] = { code = code, text = explanation }
		end
	end
end

local function is_same_command_path(command_path, other_command_path)
	--: is(command_path, List(String))
	--: is(other_command_path, List(String))
	--: returns(Boolean)
	return table.concat(command_path, " ") == table.concat(other_command_path, " ")
end

-- "usage: svn commit [PATH...]", and "or: svn ci" below it.
local function starts_with_usage(text)
	--: is(text, String)
	--: returns(Boolean)
	return text:find("^[Uu][Ss][Aa][Gg][Ee]:?%s") ~= nil or text:find("^or:? ") ~= nil and #text < 200
end

return function(source_blocks, command_path, source_name)
	--: is(source_blocks, text_blocks.Blocks)
	--: is(command_path, List(String))
	--: is(source_name, String)
	--: returns(List(command_description.Command))
	local page_blocks = parse_column_lines(source_blocks)
	local commands = {} --: is(commands, List(Command))

	-- Reads the name and summary from "git-log - Show commit logs", and collects the lines of the synopsis.
	local section, name, summary = "", "", ""
	local usage_blocks = {} --: is(usage_blocks, text_blocks.Blocks)
	for _, block in ipairs(page_blocks) do
		if block.text_block_type == "heading" then section = normalize_heading(block.text)
		elseif section == "name" and name == "" then
			local name_text, summary_text = block.text:match("^(%S+)%s+%-%-?%s+(.*)$")
			if not name_text then name_text, summary_text = block.text:match("^([^,]+),.-%s+%-%-?%s+(.*)$") end
			if not name_text then name_text, summary_text = block.text:match("^(%S+ %S+)%s+%-%-?%s+(.*)$") end
			name, summary = name_text or block.text:match("^%S+") or "", summary_text or ""
		elseif section == "synopsis" or section:find("^usage") then usage_blocks[#usage_blocks + 1] = block
		elseif starts_with_usage(block.text) then
			local text = block.text:gsub("^%a+:?%s+", "")
			usage_blocks[#usage_blocks + 1] = text_blocks.create_block("text", block.indent_columns, text, "", false)
		end
	end
	if #command_path == 0 and name ~= "" then
		command_path = {}
		for word in name:gmatch("%S+") do command_path[#command_path + 1] = word end
		local only_word = command_path[1]
		if #command_path == 1 and only_word and only_word:find("%w%-%w") then
			-- A name with hyphens can be a subcommand. The synopsis shows how it is called.
			local name_parts = {}
			for word in only_word:gmatch("[^%-]+") do name_parts[#name_parts + 1] = word end
			for _, usage_block in ipairs(usage_blocks) do
				local text = usage_block.text:gsub("%s+", " ")
				for count = #name_parts, 2, -1 do
					-- git-cherry-pick is called as `git cherry-pick`.
					local candidate_path = { name_parts[1] or "" }
					local joined_subcommand = table.concat(name_parts, "-", 2)
					local spaced_command = table.concat(name_parts, " ")
					if text:sub(1, #spaced_command) == spaced_command then candidate_path = name_parts
					elseif text:sub(1, #(name_parts[1] or "") + 1 + #joined_subcommand) == (name_parts[1] or "") .. " " .. joined_subcommand then candidate_path[2] = joined_subcommand
					elseif count > 2 then
						candidate_path = {}
						local leading_words = table.concat(name_parts, " ", 1, count - 1)
						for index = 1, count - 1 do candidate_path[index] = name_parts[index] or "" end
						candidate_path[count] = table.concat(name_parts, "-", count)
						if text:sub(1, #leading_words) ~= leading_words or text:sub(#leading_words + 2, #leading_words + 1 + #(candidate_path[count] or "")) ~= candidate_path[count] then candidate_path = {} end
					end
					if #candidate_path > 1 then command_path = candidate_path break end
				end
				if #command_path > 1 then break end
			end
		end
	end
	if #command_path == 0 then return commands end
	local main_command = command_description.create_command(command_path, source_name)
	main_command.summary = summary
	commands[1] = main_command

	local program = command_path[1] or ""
	local function get_or_create_command(requested_path)
		--: is(requested_path, List(String))
		--: returns(Command)
		for _, command in ipairs(commands) do
			if is_same_command_path(command.command_path, requested_path) then return command end
		end
		local command = command_description.create_command(requested_path, source_name)
		commands[#commands + 1] = command
		return command
	end

	-- Whether the synopsis has a placeholder for a subcommand.
	local accepts_subcommand = false
	-- Adds a line of a synopsis to a command. Returns false if the line doesn't start with the command.
	local function add_synopsis_form(command, text, fonts)
		--: is(command, Command)
		--: is(text, String)
		--: is(fonts, String)
		--: returns(Boolean)
		local trimmed_text = text:gsub("^%$%s+", ""):gsub("^%d+%.%s+", ""):gsub("^%./", "")
		if fonts ~= "" then fonts = fonts:sub(#text - #trimmed_text + 1) end
		text = trimmed_text
		local matched_word_count, position = 0, 1
		for _, word in ipairs(command.command_path) do
			local word_position = text:match("^%s*()", position) or position
			if text:sub(word_position, word_position + #word - 1) ~= word or text:find("^[%w%-]", word_position + #word) then break end
			matched_word_count, position = matched_word_count + 1, word_position + #word
		end
		if matched_word_count == 0 and #command.command_path > 1 and source_name:find("%.help$") then
			-- The help of `svn commit` says "usage: commit [PATH...]".
			local last_word = command.command_path[#command.command_path] or ""
			if text:sub(1, #last_word) == last_word then matched_word_count = 1 end
		end
		if matched_word_count == 0 then
			-- The program is called by a path. The name of the program follows the last "/".
			if text:find("^[%w%./_%-]+") and (text:match("^%S+") or ""):match("[^/]*$") == command.command_path[1] then matched_word_count = 1 else return false end
		end
		local parsed_synopsis = parse_synopsis(text, fonts, matched_word_count)
		command.synopsis_forms[#command.synopsis_forms + 1] = parsed_synopsis.form
		if parsed_synopsis.has_command then accepts_subcommand = true end
		for _, option in ipairs(parsed_synopsis.options) do
			local first_name = option.names[1]
			if first_name and not command_description.find_option(command, first_name.text) then command.options[#command.options + 1] = option end
		end
		return true
	end

	-- The command that the following options are for, until a block is indented by current_command_indent or less.
	local current_command, current_command_indent = main_command, -1
	--: is(current_command, Command)
	local page_command = main_command --: is(page_command, Command)
	section = ""
	local subsection = ""
	-- One or several consecutive option headings whose explanation follows.
	local open_options = {} --: is(open_options, List(Option))
	local open_options_indent, has_explanation = 0, false
	-- The last tag that isn't an option.
	local open_item, open_item_indent = nil, 0 --: is(open_item, Optional(command_description.NamedDescription))
	local choice_option, choice_indent = nil, 0 --: is(choice_option, Optional(Option))
	-- The subcommands in "{build,run}", as Python's argparse lists them before it explains each.
	local offered_commands = ""

	for index, block in ipairs(page_blocks) do
		local text = block.text
		if block.text_block_type == "heading" or block.text_block_type == "subheading" then
			open_options, open_item, choice_option = {}, nil, nil
			if block.indent_columns <= current_command_indent or block.text_block_type == "heading" then current_command, current_command_indent = page_command, -1 end
			local normalized_heading = normalize_heading(text)
			local first_word, second_word, remaining_heading = normalized_heading:match("^(%S+) ([%w%-_]+)(.*)$")
			if first_word == normalize_heading(program) and second_word and remaining_heading == "" and block.text_block_type == "heading" and second_word ~= "options" and second_word ~= "commands" and #command_path == 1 then
				-- A heading such as "GM CONVERT" starts the page of a subcommand.
				page_command = get_or_create_command({ program, second_word })
				current_command = page_command
			elseif block.text_block_type == "subheading" and section:find("command") and (normalized_heading:find("^[%l%d][%w%-_]+$") or first_word == normalize_heading(program) and remaining_heading == "") and not normalized_heading:find("options$") then
				local subcommand_path = {}
				for _, word in ipairs(command_path) do subcommand_path[#subcommand_path + 1] = word end
				subcommand_path[#subcommand_path + 1] = first_word and second_word or normalized_heading
				current_command = get_or_create_command(subcommand_path)
				page_command.subcommands[#page_command.subcommands + 1] = { name = first_word and second_word or normalized_heading, text = "" }
			elseif block.text_block_type == "subheading" and #command_path == 1 and first_word == normalize_heading(program) and second_word and remaining_heading and (remaining_heading:find("^ [%[<]") or remaining_heading:find("^ options")) and section:find("option") then
				-- A subheading such as "udevadm info [options] [devpath]" starts the options of a subcommand.
				current_command = get_or_create_command({ program, second_word })
				add_synopsis_form(current_command, text, block.character_fonts)
				local named_description = { name = second_word, text = "" } --: is(named_description, command_description.NamedDescription)
				if not command_description.find_named_description(page_command.subcommands, second_word) then page_command.subcommands[#page_command.subcommands + 1] = named_description end
			end
			if block.text_block_type == "heading" then section, subsection = normalized_heading, "" else subsection = normalized_heading end
		elseif section == "name" or section:find("^see also") or section:find("^author") or section:find("^copyright") or section:find("^example") or subsection:find("^example") then
			-- Examples are calls, not descriptions.
		elseif section == "synopsis" or section:find("^usage") or starts_with_usage(text) then
			if starts_with_usage(text) then
				local usage_text = text:gsub("^%a+:?%s+", "")
				add_synopsis_form(page_command, usage_text, "")
			elseif not add_synopsis_form(page_command, text, block.character_fonts) then
				-- The continuation of a form that has several lines.
				local last_form = page_command.synopsis_forms[#page_command.synopsis_forms]
				if last_form and (text:find("^%[") or text:find("^%-")) then
					local continued_synopsis = parse_synopsis(text, block.character_fonts, 0)
					for _, operand in ipairs(continued_synopsis.form.operands) do last_form.operands[#last_form.operands + 1] = operand end
					last_form.text = last_form.text .. " " .. text
					if continued_synopsis.form.accepts_end_of_options_marker then last_form.accepts_end_of_options_marker = true end
					for _, option in ipairs(continued_synopsis.options) do
						local first_name = option.names[1]
						if first_name and not command_description.find_option(page_command, first_name.text) then page_command.options[#page_command.options + 1] = option end
					end
				end
			end
		elseif index <= 2 and source_name:find("%.help$") and #usage_blocks == 0 and text:sub(1, #table.concat(command_path, " ") + 2):find("^[^%[<]+ [%[<%u]") and add_synopsis_form(page_command, text, "") then
			-- "sl commit [OPTION]... [FILE]...", without "usage:".
		else
			if block.indent_columns <= current_command_indent then current_command, current_command_indent = page_command, -1 end
			local next_block = page_blocks[index + 1]
			local has_deeper_text = next_block and next_block.indent_columns > block.indent_columns and (next_block.text_block_type == "text" or next_block.text_block_type == "line")
			local first_cell, remaining_cells = text:match("^([^\t]*)\t%s*(.*)$")
			local is_row = first_cell ~= nil and remaining_cells ~= nil
			local option_text, option_fonts = first_cell or text, block.character_fonts:sub(1, #(first_cell or text))
			local option_names, explanation = nil, nil --: is(option_names, Optional(List(command_description.OptionName))); is(explanation, Optional(String))
			if option_text:find("^%s*[%-%+]") then
				local leading_spaces = option_text:match("^%s*") or ""
				option_names, explanation = option_syntax.parse_option_names(option_text:sub(#leading_spaces + 1), option_fonts:sub(#leading_spaces + 1), block.is_tag or has_deeper_text == true or is_row)
				-- A paragraph can start with an option without describing it.
				local is_tag = block.is_tag or has_deeper_text or is_row
				if option_names and not is_tag then
					local previous_block = page_blocks[index - 1]
					local has_adjacent_option = next_block and next_block.indent_columns == block.indent_columns and next_block.text:find("^%-") or previous_block and previous_block.indent_columns == block.indent_columns and previous_block.text:find("^%-") and #open_options > 0
					local is_indented_help_text = source_name:find("%.help$") and block.indent_columns > 0
					if not (section:find("option") or subsection:find("option") or has_adjacent_option or is_indented_help_text) or #text > 200 then option_names = nil end
				end
				-- "-r 25" is from an example. The name of a value doesn't start with a digit.
				local first_value = option_names and not is_tag and option_names[1] and option_names[1].values[1]
				if first_value and first_value.name:find("^%d") then option_names = nil end
				if not option_names and block.is_tag and #current_command.unparsed_texts < 50 then current_command.unparsed_texts[#current_command.unparsed_texts + 1] = "not read: " .. text:sub(1, 100) end
			end
			-- yargs states the type of the value at the end: "--port  Which one  [number]".
			local stated_type = option_names and #option_names > 0 and source_name:find("%.help$") and (next_block and next_block.indent_columns > block.indent_columns and next_block.text or explanation or ""):match("%[(%l+)%][%s%[%]%w:\"]*$")
			if option_names and stated_type and (stated_type == "string" or stated_type == "number") then
				for _, option_name in ipairs(option_names) do
					if #option_name.values == 0 then
						local value_description = command_description.create_value_description(stated_type, false)
						value_description.command_value_type = stated_type == "number" and "number" or "text"
						option_name.values, option_name.value_placement = { value_description }, "next"
					end
				end
			end
			if option_names then
				if #open_options > 0 and (has_explanation or open_options_indent ~= block.indent_columns) then open_options = {} end
				local option = { names = option_names, text = remaining_cells or explanation or "", section = subsection ~= "" and subsection or section } --: is(option, Option)
				-- The description of an option replaces what the synopsis contained.
				local first_name = option_names[1]
				local existing_option = first_name and command_description.find_option(current_command, first_name.text)
				-- On a page with several commands, the same letter can be an option of another command.
				for _, option_name in ipairs(option_names) do
					if existing_option and existing_option.section ~= "synopsis" and command_description.find_option(current_command, option_name.text) ~= existing_option then existing_option = nil end
				end
				if existing_option and existing_option.section == "synopsis" then
					for option_index, other_option in ipairs(current_command.options) do
						if other_option == existing_option then table.remove(current_command.options, option_index) break end
					end
					local new_first_name = option_names[1]
					local existing_name = existing_option.names[1]
					if new_first_name and existing_name and #new_first_name.values == 0 and #existing_name.values > 0 and existing_name.values[1] and not existing_name.values[1].is_optional then
						new_first_name.values, new_first_name.value_placement = existing_name.values, existing_name.value_placement
					end
				elseif existing_option and #existing_option.names >= #option_names then
					if existing_option.text == "" then existing_option.text = option.text else option = existing_option end
				end
				if option ~= existing_option then current_command.options[#current_command.options + 1] = option end
				open_options[#open_options + 1] = option
				open_options_indent, has_explanation, open_item, choice_option = block.indent_columns, option.text ~= "", nil, nil
			elseif #open_options > 0 and block.indent_columns > open_options_indent then
				-- The explanation of an option. A tag in it is one of the option's values.
				has_explanation = true
				local first_word = option_text:match("^[\"'`]?([%w%-_%.]+)[\"'`]?$") or option_text:match("^([%w%-_]+):%s") or block.is_tag and option_text:match("^([%w%-_]+) ?=")
				for _, option in ipairs(open_options) do
					if first_word and (block.is_tag or has_deeper_text or is_row) or option_text:find("^%* [%w%-]+:") then
						for _, option_name in ipairs(option.names) do
							local value_description = option_name.values[1]
							local is_listed_choice = first_word and (first_word:find("^%d+%.$") ~= nil)
							for _, choice in ipairs(value_description and value_description.choices or {}) do is_listed_choice = is_listed_choice or choice == first_word end
							if value_description and not value_description.has_only_listed_choices and first_word and not is_listed_choice then value_description.choices[#value_description.choices + 1] = first_word end
						end
					end
					-- svn separates the option and its explanation with ": ".
					option.text = option.text == "" and text:gsub("^: ", "") or option.text .. "\n" .. text
				end
			else
				open_options = {}
				if open_item and block.indent_columns > open_item_indent then
					open_item.text = open_item.text == "" and text or open_item.text .. "\n" .. text
				else
					open_item = nil
					local is_tag = block.is_tag or has_deeper_text or is_row
					local section_path = subsection ~= "" and subsection .. " " .. section or section
					if section_path:find("exit") and (section_path:find("status") or section_path:find("code") or section_path:find("value")) or section_path:find("^return value") or section_path:find("^diagnostics") then
						local status_code = is_tag and option_text:match("^%s*([<>]?=?%s*%d+)%s*$")
						if status_code then
							local status = { name = status_code, text = remaining_cells or "" } --: is(status, command_description.NamedDescription)
							page_command.exit_statuses[#page_command.exit_statuses + 1] = { code = status_code, text = remaining_cells or next_block and next_block.text or "" }
							open_item, open_item_indent = status, block.indent_columns
						else
							local status_code_in_line, status_explanation = text:match("^%s*(%d+)%s+[%-:]?%s*(%u.*)$")
							if status_code_in_line and status_explanation then
								local status = { code = status_code_in_line, text = status_explanation } --: is(status, command_description.ExitStatusDescription)
								page_command.exit_statuses[#page_command.exit_statuses + 1] = status
							else
								add_exit_statuses_from_text(text, page_command.exit_statuses)
							end
						end
					elseif is_tag then
						local directive_text = option_text:match("^%s*(%%[%w%(%){}:%-%+@_<>]+)%s*$") or option_text:match("^%s*(%%[%w])[%s,]")
						local variable_name = option_text:match("^%s*%$?(%u[%u%d_]+)=?%S*%s*$")
						local subcommand_name, remaining_text = option_text:match("^([%l%d][%w%-_]*)(.*)$")
						local subcommand_after_program_name = program ~= "" and option_text:sub(1, #program + 1) == program .. " " and option_text:match("^%S+ ([%l%d][%w%-_]*)")
						if option_text:find("^{[%w%-_,]+}$") then offered_commands = "," .. option_text:sub(2, -2) .. "," end
						local is_offered_command = subcommand_name ~= nil and remaining_text == "" and offered_commands:find("," .. subcommand_name .. ",", 1, true) ~= nil
						if subcommand_after_program_name then
							subcommand_name, remaining_text = subcommand_after_program_name, option_text:match("^%S+ [%w%-_]+(.*)$")
						end
						local named_description = { name = "", text = remaining_cells or "" } --: is(named_description, command_description.NamedDescription)
						if directive_text then
							named_description.name = directive_text
							page_command.format_directives[#page_command.format_directives + 1] = named_description
							open_item, open_item_indent = page_command.format_directives[#page_command.format_directives], block.indent_columns
						elseif variable_name and (section_path:find("environ") or variable_name:find("_")) then
							named_description.name = variable_name
							page_command.environment_variables[#page_command.environment_variables + 1] = named_description
							open_item, open_item_indent = page_command.environment_variables[#page_command.environment_variables], block.indent_columns
						elseif subcommand_name and (section_path:find("command") or section_path:find("^subcommand") or subcommand_after_program_name or is_offered_command
							or accepts_subcommand and (source_name:find("%.help$") and not section_path:find("argument") or section_path == "description" and remaining_text and (remaining_text:find("[%[<]") or option_fonts:find("^B+$")))) and not section_path:find("options") and block.indent_columns <= 7 and (remaining_text == "" or remaining_text and remaining_text:find("^[%s,]")) then
							named_description.name = subcommand_name
							page_command.subcommands[#page_command.subcommands + 1] = named_description
							local synopsis_fonts = option_fonts
							open_item, open_item_indent = page_command.subcommands[#page_command.subcommands], block.indent_columns
							if remaining_text and (remaining_text:find("[%[<]") or option_fonts:find("I", 1, true) or remaining_text:find("^%s+%u")) or next_block and next_block.text:find("^%-") then
								local subcommand_path = {}
								for _, path_word in ipairs(page_command.command_path) do subcommand_path[#subcommand_path + 1] = path_word end
								subcommand_path[#subcommand_path + 1] = subcommand_name
								current_command, current_command_indent = get_or_create_command(subcommand_path), block.indent_columns
								if not subcommand_after_program_name then
									option_text = table.concat(page_command.command_path, " ") .. " " .. option_text
									if synopsis_fonts ~= "" then synopsis_fonts = ("B"):rep(#option_text - #synopsis_fonts) .. synopsis_fonts end
								end
								add_synopsis_form(current_command, option_text, synopsis_fonts)
							end
						end
					elseif block.text_block_type == "line" and (section_path:find("command") or section_path:find("topic")) and source_name:find("%.help$") then
						-- Lines that only contain names: "add  commit  diff", "blame (praise, ann)".
						for word in text:gsub("%s*%b()", ""):gmatch("%S+") do
							local named_description = { name = word, text = "" } --: is(named_description, command_description.NamedDescription)
							page_command.subcommands[#page_command.subcommands + 1] = named_description
						end
					end
				end
			end
		end
	end

	for _, command in ipairs(commands) do
		-- "-abc" in a synopsis means -a, -b and -c if most explained options with one dash have one letter, or if there are none.
		local expanded_options = {} --: is(expanded_options, List(Option))
		local short_option_count, long_option_count = 0, 0
		for _, option in ipairs(command.options) do
			local first_name = option.names[1]
			if first_name and option.section ~= "synopsis" and first_name.text:find("^%-%w") then
				if #first_name.text == 2 then short_option_count = short_option_count + 1 else long_option_count = long_option_count + 1 end
			end
		end
		for _, option in ipairs(command.options) do
			local first_name = option.names[1]
			local option_letters = first_name and option.section == "synopsis" and #option.names == 1 and first_name.text:match("^%-(%w%w+)$")
			if option_letters and first_name and (short_option_count > long_option_count or short_option_count == 0 and long_option_count == 0) then
				for option_letter in option_letters:gmatch(".") do
					if not command_description.find_option(command, "-" .. option_letter) then
						expanded_options[#expanded_options + 1] = { names = { { text = "-" .. option_letter, value_placement = "next", values = {}, suffix_name = nil } }, text = "", section = "synopsis" }
					end
				end
			else
				read_choices_from_text(option)
				expanded_options[#expanded_options + 1] = option
			end
		end
		command.options = expanded_options
		if command ~= main_command and command.summary == "" then
			for _, named_description in ipairs(main_command.subcommands) do
				if named_description.name == command.command_path[#command.command_path] then command.summary = named_description.text:match("^[^\n]*") or "" end
			end
		end
	end
	return commands
end
