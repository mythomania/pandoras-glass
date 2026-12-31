-- Parses the notation of options in manual pages and help texts: "-n, --lines=[+]NUM", "--color[=WHEN]", "-resize <geometry>",
-- "-c[:stream] codec".
--
-- parse_option_names(text, fonts, is_only_option): Returns a list of OptionName and the explanation that follows them in the text, or nil
--   if the text isn't an option. fonts: character_fonts of commands.text_blocks. is_only_option: The text has no explanation, as in a tag.
-- parse_value(text, is_optional): Returns the ValueDescription for "<file>", "{always,never}" or "FILE".
-- parse_values(text, fonts, is_optional): Returns a list of them for values separated by spaces.
local command_description = require("commands.command_description")

--: local OptionName = command_description.OptionName
--: local ValueDescription = command_description.ValueDescription
--: local ValuePlacement = command_description.ValuePlacement

local M = {}

local CLOSING = { ["["] = "]", ["<"] = ">", ["("] = ")", ["{"] = "}" } --: is(CLOSING, Map(String, String))

-- Returns the position of the bracket that closes the one at opening_position, or nil.
local function find_closing_bracket(text, opening_position)
	--: is(text, String)
	--: is(opening_position, Number)
	--: returns(Optional(Number))
	local opening = text:sub(opening_position, opening_position)
	local closing = CLOSING[opening]
	if not closing then return nil end
	local depth = 0
	for index = opening_position, #text do
		local character = text:sub(index, index)
		if character == opening then depth = depth + 1
		elseif character == closing then
			depth = depth - 1
			if depth == 0 then return index end
		end
	end
	return nil
end
M.find_closing_bracket = find_closing_bracket

-- Splits the text at each separator that isn't inside brackets.
function M.split_outside_brackets(text, separator)
	--: is(text, String)
	--: is(separator, String)
	--: returns(List(String))
	local parts, start_position, position = {}, 1, 1
	while position <= #text do
		local closing_position = find_closing_bracket(text, position)
		if closing_position then position = closing_position + 1
		elseif text:sub(position, position + #separator - 1) == separator then
			parts[#parts + 1] = text:sub(start_position, position - 1)
			position = position + #separator
			start_position = position
		else
			position = position + 1
		end
	end
	parts[#parts + 1] = text:sub(start_position)
	return parts
end

local function parse_choices(text)
	--: is(text, String)
	--: returns(Optional(List(String)))
	local separator = text:find("|", 1, true) and "|" or ","
	local parts = M.split_outside_brackets(text, separator)
	if #parts < 2 then return nil end
	local parsed_choices = {}
	for _, part in ipairs(parts) do
		part = part:match("^%s*(.-)%s*$") or ""
		part = part:match("^\"(.*)\"$") or part:match("^'(.*)'$") or part
		-- A choice with a placeholder means that the list isn't complete.
		if not part:find("^[%w%-%+_%.:]+$") or part:find("%.%.%.") then return nil end
		parsed_choices[#parsed_choices + 1] = part
	end
	return parsed_choices
end

function M.parse_value(text, is_optional)
	--: is(text, String)
	--: is(is_optional, Boolean)
	--: returns(ValueDescription)
	local is_many = false
	local repeated_text, ellipsis = text:match("^(.-)%s*(%.%.%.)$")
	if repeated_text and ellipsis and repeated_text ~= "" then text, is_many = repeated_text, true end
	if text:find("%[%+%]>?$") then text, is_many = text:gsub("%[%+%]", ""), true end
	local is_bracketed = find_closing_bracket(text, 1) == #text
	local opening = text:sub(1, 1)
	local inner_text = is_bracketed and text:sub(2, -2) or text
	if is_bracketed and opening == "[" then
		is_optional = true
		if find_closing_bracket(inner_text, 1) == #inner_text then opening, inner_text = inner_text:sub(1, 1), inner_text:sub(2, -2) else opening = "" end
	end
	local listed_choices = inner_text:find("[|,]") and (opening == "(" or opening == "{" or inner_text:find("|", 1, true)) and parse_choices(inner_text) or nil
	local value_description = command_description.create_value_description(inner_text, is_optional)
	value_description.is_repeatable = is_many
	if listed_choices then
		-- "<a|b>" and "FILE|DIR" contain names of values, "(a|b)" the values themselves.
		local has_no_lowercase = not inner_text:find("%l")
		if opening ~= "<" and not has_no_lowercase then
			value_description.choices, value_description.has_only_listed_choices, value_description.command_value_type = listed_choices, true, "text"
		end
	end
	return value_description
end

-- Returns whether a word is a placeholder for a value, judging without fonts.
local function is_placeholder(word)
	--: is(word, String)
	--: returns(Boolean)
	return word:find("^[<{%[%(]") ~= nil or word:find("^%u[%u%d_%-=:/%.,|%[%]<>%+]*%.*$") ~= nil or word:find("%.%.%.$") ~= nil or word == "|"
end
M.is_placeholder = is_placeholder

function M.parse_values(text, fonts, is_optional)
	--: is(text, String)
	--: is(fonts, String)
	--: is(is_optional, Boolean)
	--: returns(List(ValueDescription))
	local value_descriptions = {} --: is(value_descriptions, List(ValueDescription))
	if find_closing_bracket(text, 1) == #text and text:sub(1, 1) == "[" and not text:sub(2, -2):find("^[<%[]?[^%s]*$") then
		return M.parse_values(text:sub(2, -2), fonts:sub(2, -2), true)
	end
	-- "a | b | c" is one value.
	if #M.split_outside_brackets(text, " | ") > 1 then
		value_descriptions[1] = M.parse_value((text:gsub("%s*|%s*", "|")), is_optional)
		return value_descriptions
	end
	for _, word in ipairs(M.split_outside_brackets(text, " ")) do
		word = word:gsub("[,:;]$", "")
		local last_value = value_descriptions[#value_descriptions]
		if word == "..." and last_value then last_value.is_repeatable = true
		elseif word ~= "" then value_descriptions[#value_descriptions + 1] = M.parse_value(word, is_optional) end
	end
	return value_descriptions
end

--: NameRange = { name_start = Number, name_end = Number }
-- "-a, --all", "-a | --all", "-a or --all", "-a/--all", "-a --all": where each of the names begins and ends.
local function find_name_ranges(text)
	--: is(text, String)
	--: returns(List(NameRange))
	local name_ranges, name_start, position = {}, 1, 1
	--: is(name_ranges, List(NameRange))
	while position <= #text do
		local closing_position = position > 1 and find_closing_bracket(text, position)
		if closing_position then position = closing_position + 1
		else
			local following_text = text:sub(position, position + 5)
			local separator_width = position > name_start and (following_text:match("^%s*[,|/]%s*()[%-%+][^%s,|]") or following_text:match("^%s+or%s+()%-") or following_text:match("^%s+()%-[%-%w%?#@]"))
			-- A "/" or "," inside a value, as in "a/-b", is no separator.
			if separator_width and type(separator_width) == "number" then
				name_ranges[#name_ranges + 1] = { name_start = name_start, name_end = position - 1 }
				position = position + separator_width - 1
				name_start = position
			end
			position = position + 1
		end
	end
	name_ranges[#name_ranges + 1] = { name_start = name_start, name_end = #text }
	return name_ranges
end

local function copy_values(value_descriptions)
	--: is(value_descriptions, List(ValueDescription))
	--: returns(List(ValueDescription))
	local copies = {} --: is(copies, List(ValueDescription))
	for index, value_description in ipairs(value_descriptions) do
		copies[index] = { name = value_description.name, command_value_type = value_description.command_value_type, choices = value_description.choices, has_only_listed_choices = value_description.has_only_listed_choices, is_optional = value_description.is_optional, is_repeatable = value_description.is_repeatable }
	end
	return copies
end

-- Returns nil if the text isn't an option.
local function parse_single_option(text, fonts, is_only_option)
	--: is(text, String)
	--: is(fonts, String)
	--: is(is_only_option, Boolean)
	--: returns(Optional(List(OptionName)), Optional(String))
	local dashes = text:match("^%-%-?") or text:match("^%+") or ""
	if dashes == "" then return nil end
	local position = #dashes + 1
	-- In "-<number>", the name is only the dash.
	if dashes == "-" and text:find("^<[^>]*>$", 2) then return { { text = "-", value_placement = "joined", values = { M.parse_value(text:sub(2), false) }, suffix_name = nil } } end
	local optional_prefix = ""
	if text:find("^%[no%-?%]", position) then
		optional_prefix = text:match("^%[(no%-?)%]", position) or ""
		position = position + #optional_prefix + 2
	end
	local name_start = position
	local first_font = fonts:sub(position, position)
	while position <= #text do
		local character = text:sub(position, position)
		if character:find("[%s=%[<{%(\"'`|]") and position > name_start then break end
		if character == "," and position > name_start then break end
		-- "-nNUM", with NUM in italics.
		if fonts ~= "" and position > name_start and first_font == "B" and fonts:sub(position, position) == "I" then break end
		if dashes == "-" and position == name_start + 1 and character:find("%u") and text:sub(name_start, name_start):find("%l") and text:sub(position):find("^%u%u+$") then break end
		position = position + 1
	end
	local base_name = text:sub(name_start, position - 1)
	if not base_name:find("^[%w%?#@%%!%$:%^&%*%.,%-]") or base_name:find("[^%w%?#@%%%*!:%.%+_%-%$%^&/~,]") then return nil end
	base_name = base_name:gsub("[:,%.]$", "")
	if base_name == "" or base_name:find("%.%.") or dashes == "+" and not base_name:find("^%l[%w%-]*$") then return nil end
	local remaining_text, remaining_fonts = text:sub(position), fonts:sub(position)
	local suffix_name = nil --: is(suffix_name, Optional(String))
	local suffix_end = remaining_text:sub(1, 2) == "[:" and find_closing_bracket(remaining_text, 1)
	if suffix_end then
		suffix_name = remaining_text:sub(3, suffix_end - 1)
		remaining_text, remaining_fonts = remaining_text:sub(suffix_end + 1), remaining_fonts:sub(suffix_end + 1)
	end
	local trailing_note = remaining_text:match("%s+%([^|]*%)$")
	if trailing_note then remaining_text = remaining_text:sub(1, -#trailing_note - 1) end
	local value_placement, value_descriptions = "next", {} --: is(value_placement, ValuePlacement); is(value_descriptions, List(ValueDescription))
	local explanation = ""
	if remaining_text:find("^=") then
		local words = M.split_outside_brackets(remaining_text:sub(2), " ")
		-- More words mean a sentence that starts with an option.
		if fonts ~= "" and #words > 3 then return nil end
		value_placement, value_descriptions = "equals", { M.parse_value(#words > 2 and words[1] or remaining_text:sub(2), false) }
	elseif remaining_text:find("^%[=") then
		local closing_position = find_closing_bracket(remaining_text, 1) or #remaining_text + 1
		value_placement, value_descriptions = "equals", { M.parse_value(remaining_text:sub(3, closing_position - 1), true) }
	elseif remaining_text:find("^%[%s") or remaining_text:find("^%s+%[") then
		local values_text = remaining_text:match("^%s*(.*)$") or ""
		value_descriptions = M.parse_values(values_text, remaining_fonts:sub(-#values_text), find_closing_bracket(values_text, 1) == #values_text)
	elseif remaining_text:find("^%[") then
		value_placement, value_descriptions = "joined", { M.parse_value(remaining_text:sub(2, (find_closing_bracket(remaining_text, 1) or #remaining_text + 1) - 1), true) }
	elseif remaining_text:find("^%s") then
		local values_text = remaining_text:match("^%s*(.*)$") or ""
		local values_fonts = remaining_fonts:sub(-#values_text)
		if values_text ~= "" then
			local word_count, placeholder_count = 0, 0
			for word in values_text:gmatch("%S+") do
				word_count = word_count + 1
				if is_placeholder(word) then placeholder_count = placeholder_count + 1 end
			end
			-- Prose after an option is its explanation, not a value.
			local is_prose = not is_only_option and placeholder_count == 0 and not values_fonts:find("I", 1, true) and word_count > 1 or word_count > 3 and placeholder_count == 0 and not values_fonts:find("^I+$")
			if not is_only_option and not is_prose and placeholder_count > 0 and placeholder_count < word_count and is_placeholder(values_text:match("^%S+") or "") then
				-- "-o FILE write to FILE"
				local placeholders = {}
				for word in values_text:gmatch("%S+") do
					if not is_placeholder(word) then break end
					placeholders[#placeholders + 1] = word
				end
				local placeholder_text = table.concat(placeholders, " ")
				explanation = values_text:sub(#placeholder_text + 2)
				values_text = placeholder_text
			elseif is_prose then
				explanation = values_text
			end
			if not is_prose then value_descriptions = M.parse_values(values_text, values_fonts, false) end
		end
	elseif remaining_text ~= "" then
		value_placement, value_descriptions = "joined", { M.parse_value(remaining_text, false) }
	end
	local option_names = { { text = dashes .. base_name, value_placement = value_placement, values = value_descriptions, suffix_name = suffix_name } } --: is(option_names, List(OptionName))
	if optional_prefix ~= "" then
		option_names[2] = { text = dashes .. optional_prefix .. base_name, value_placement = "next", values = {}, suffix_name = nil }
	end
	return option_names, explanation
end

function M.parse_option_names(text, fonts, is_only_option)
	--: is(text, String)
	--: is(fonts, String)
	--: is(is_only_option, Boolean)
	--: returns(Optional(List(OptionName)), Optional(String))
	text = text:gsub("[:;,]$", "")
	-- "-q [--quiet]", as svn writes it, and "PATTERN [+]" for what may come several times.
	if fonts == "" then
		text = text:gsub("^(%-%S) %[(%-%-[^%]]+)%]", "%1, %2"):gsub(" %[%+%]", "...")
	else
		fonts = fonts:sub(1, #text)
	end
	-- The line of an example, or a sentence.
	if text:find("\\$") or text:find("%l%.$") and text:find("%s%l+%s%l+%s%l+") then return nil end
	if not text:find("^[%-%+][%w%?#@%%%-!%$%^&%*:%.%[<]") or text:find("^%-%-%-") or text:find("^%-%d+%s%w") or text == "--" or text:find("^%-%-%s") then return nil end
	local option_names = {} --: is(option_names, List(OptionName))
	local explanation = ""
	local has_only_space_separators, names_with_value_count = not text:find("[,|/]%s*%-") and not text:find("%sor%s"), 0
	for _, name_range in ipairs(find_name_ranges(text)) do
		local name_text, name_fonts = text:sub(name_range.name_start, name_range.name_end), fonts:sub(name_range.name_start, name_range.name_end)
		name_text = name_text:gsub("%s+$", "")
		local parsed_names, remaining_text = parse_single_option(name_text, name_fonts, is_only_option)
		if not parsed_names then
			if #option_names == 0 then return nil end
			break
		end
		for _, option_name in ipairs(parsed_names) do option_names[#option_names + 1] = option_name end
		local first_name = parsed_names[1]
		if first_name and #first_name.values > 0 then names_with_value_count = names_with_value_count + 1 end
		if remaining_text and remaining_text ~= "" then explanation = remaining_text end
	end
	-- "-map 0:0 -c:a opus" is an example call.
	if has_only_space_separators and names_with_value_count > 1 then return nil end
	-- Options don't have this many values, so the words are an explanation.
	for _, option_name in ipairs(option_names) do
		if #option_name.values > 4 then option_name.values, option_name.value_placement = {}, "next" end
	end
	-- GNU's way: "-f, --file=FILE" says it once for both, and Nix's "--attr, -A attrPath".
	for index, option_name in ipairs(option_names) do
		local is_short = #option_name.text == 2
		if #option_name.values == 0 and not option_name.text:find("^%-%-?no%-") then
			for later_index = index + 1, #option_names do
				local later_name = option_names[later_index]
				if later_name and #later_name.values > 0 and (is_short or not option_name.text:find("^%-%-") or #later_name.text == 2 and later_name.value_placement == "next" and #option_names == 2) then
					option_name.values = copy_values(later_name.values)
					local first_value = later_name.values[1]
					option_name.value_placement = is_short and first_value and first_value.is_optional and "joined" or "next"
					break
				end
			end
			-- systemd's: "--unit=, -u"
			for earlier_index = 1, index - 1 do
				local earlier_name = option_names[earlier_index]
				local earlier_value = earlier_name and earlier_name.values[1]
				if is_short and earlier_name and earlier_value and not earlier_value.is_optional and #option_name.values == 0 and #earlier_name.text > 2 and earlier_name.value_placement == "equals" then
					option_name.values, option_name.value_placement = copy_values(earlier_name.values), "next"
				end
			end
		end
	end
	return option_names, explanation
end

return M
