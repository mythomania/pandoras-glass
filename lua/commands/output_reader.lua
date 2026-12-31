-- Parses the output of programs, independent of the program.
--
-- create_delimited_reader(delimiter, on_record): Calls on_record with each part that ends with the delimiter, which is one byte, and on
--   finish() with the remaining text if there is any.
-- create_line_reader(on_line): Calls on_line with an OutputLine for each line that isn't blank. For messages and progress.
-- parse_key_value_pairs(text): Returns the pairs of text such as "frame=10 fps=25", or nil if there are none.
-- find_machine_readable_outputs(command, additional_outputs): Returns the machine-readable formats that the options of a command offer.
--   additional_outputs: those that the options don't show, `writes` in data/commands/known.lua, or nil
-- matches_busy_pattern(text, busy_patterns): Returns whether the output says that the program could work later. busy_patterns: Lua patterns, `busy` in
--   data/commands/known.lua
local command_description = require("commands.command_description")

local M = {}

--: OutputReader = { push = Function({ String }, {}), finish = Function({}, {}) }

function M.create_delimited_reader(delimiter, on_record)
	--: is(delimiter, String)
	--: is(on_record, Function({ String }, {}))
	--: returns(OutputReader)
	local parts = {} --: is(parts, List(String))
	local function push(bytes)
		--: is(bytes, String)
		--: returns()
		local start_position = 1
		while true do
			local delimiter_position = bytes:find(delimiter, start_position, true)
			if not delimiter_position then break end
			parts[#parts + 1] = bytes:sub(start_position, delimiter_position - 1)
			local record = table.concat(parts)
			parts = {}
			start_position = delimiter_position + 1
			on_record(record)
		end
		if start_position <= #bytes then parts[#parts + 1] = bytes:sub(start_position) end
	end
	local function finish()
		if #parts > 0 then on_record(table.concat(parts)) end
		parts = {}
	end
	return { push = push, finish = finish }
end

function M.parse_key_value_pairs(text)
	--: is(text, String)
	--: returns(Optional(Map(String, String)))
	local key_value_pairs = {} --: is(key_value_pairs, Map(String, String))
	local pair_count = 0
	for name, value in text:gmatch("([%w_%.%-]+)=%s*([^%s=]+)") do
		key_value_pairs[name] = value
		pair_count = pair_count + 1
	end
	return pair_count > 0 and key_value_pairs or nil
end

-- line_severity: "error", "warning", "hint", "note", or "" if the program doesn't state one.
-- is_transient: Whether the line ends with "\r", so the program overwrites it, as progress displays do.
-- completed_item_count, total_item_count: From text such as "9/20".
--: OutputLine = { text = String, line_severity = String, is_transient = Boolean, completed_item_count = Optional(Number), total_item_count = Optional(Number), percent = Optional(Number), key_value_pairs = Optional(Map(String, String)) }

local SEVERITY_BY_WORD = { fatal = "error", error = "error", critical = "error", abort = "error", warning = "warning", warn = "warning", hint = "hint", note = "note", info = "note" }
--: is(SEVERITY_BY_WORD, Map(String, String))

function M.parse_output_line(text, is_transient)
	--: is(text, String)
	--: is(is_transient, Boolean)
	--: returns(OutputLine)
	text = text:gsub("\27%[[%d;:?]*[A-Za-z]", ""):gsub("%s+$", "")
	local lowercase_text = text:lower()
	local word = lowercase_text:match("^%s*%[?(%a+)%]?:") or lowercase_text:match("^[%w%._/%-]+: (%a+):") or lowercase_text:match("^%s*(%a+)%s")
	local severity = word and SEVERITY_BY_WORD[word] or ""
	local completed_item_count, total_item_count = text:match("%f[%d](%d+)%s?/%s?(%d+)%f[^%d]")
	local percent = text:match("(%d+%.?%d*)%s?%%")
	return { text = text, line_severity = severity, is_transient = is_transient, completed_item_count = completed_item_count and tonumber(completed_item_count) or nil, total_item_count = total_item_count and tonumber(total_item_count) or nil, percent = percent and tonumber(percent) or nil,
		key_value_pairs = M.parse_key_value_pairs(text) }
end

function M.create_line_reader(on_line)
	--: is(on_line, Function({ OutputLine }, {}))
	--: returns(OutputReader)
	local buffered_text = ""
	local function push(bytes)
		--: is(bytes, String)
		--: returns()
		buffered_text = buffered_text .. bytes
		while true do
			local line_end_position = buffered_text:find("[\r\n]")
			-- A "\n" can still follow a final "\r".
			if not line_end_position or line_end_position == #buffered_text and buffered_text:sub(line_end_position, line_end_position) == "\r" then return end
			local text, line_end = buffered_text:sub(1, line_end_position - 1), buffered_text:sub(line_end_position, line_end_position + 1)
			local line_end_length = line_end == "\r\n" and 2 or 1
			buffered_text = buffered_text:sub(line_end_position + line_end_length)
			if text:find("%S") then on_line(M.parse_output_line(text, line_end_length == 1 and line_end:sub(1, 1) == "\r")) end
		end
	end
	local function finish()
		if buffered_text:find("%S") then on_line(M.parse_output_line((buffered_text:gsub("\r$", "")), false)) end
		buffered_text = ""
	end
	return { push = push, finish = finish }
end

-- format_name: "json", "xml", "csv", "yaml", "toml", "tsv", "zero" for names or records that end with a zero byte, or "lines" for what the
--   program calls machine-readable
-- option_words: The arguments that select the format. missing_value_name: The name of a value that has to be added to them, or nil.
-- option_text: The name of the option.
--: MachineReadableOutput = { format_name = String, option_words = List(String), missing_value_name = Optional(String), option_text = String }

local FORMAT_BY_WORD = { json = "json", jsonl = "json", ndjson = "json", json5 = "json", xml = "xml", csv = "csv", yaml = "yaml", toml = "toml", tsv = "tsv", porcelain = "lines", ["machine-readable"] = "lines", parsable = "lines",
	parseable = "lines", ["null"] = "zero", print0 = "zero", zero = "zero", nul = "zero", ["null-data"] = "zero", pairs = "lines", terse = "lines" }
--: is(FORMAT_BY_WORD, Map(String, String))

--: AdditionalOutput = { command = String, form = String, words = List(String), from = String }

function M.find_machine_readable_outputs(command, additional_outputs)
	--: is(command, command_description.Command)
	--: is(additional_outputs, Optional(List(AdditionalOutput)))
	--: returns(List(MachineReadableOutput))
	local outputs = {} --: is(outputs, List(MachineReadableOutput))
	local subcommand_name = table.concat(command.command_path, " ", 2)
	for _, additional_output in ipairs(additional_outputs or {}) do
		if (additional_output.command == "" or additional_output.command == subcommand_name) and command_description.find_option(command, additional_output.from) then outputs[#outputs + 1] = { format_name = additional_output.form, option_words = additional_output.words, missing_value_name = nil, option_text = additional_output.from } end
	end
	local function add_output(format_name, option_words, missing_value_name, option_text)
		--: is(format_name, String)
		--: is(option_words, List(String))
		--: is(missing_value_name, Optional(String))
		--: is(option_text, String)
		--: returns()
		for _, output in ipairs(outputs) do
			if output.format_name == format_name then return end
		end
		outputs[#outputs + 1] = { format_name = format_name, option_words = option_words, missing_value_name = missing_value_name, option_text = option_text }
	end
	for _, option in ipairs(command.options) do
		local lowercase_description = option.text:lower()
		-- Options that describe an input format don't change the output.
		local is_input = lowercase_description:find("^read") or lowercase_description:find("^input") or lowercase_description:find("^parse") or lowercase_description:find("^%a+ from") or lowercase_description:find("input.-file") or lowercase_description:find("expect")
		for _, option_name in ipairs(option.names) do
			local first_value = option_name.values[1]
			local format_name = FORMAT_BY_WORD[(option_name.text:gsub("^%-+", ""):lower())]
			if format_name == "zero" and not (lowercase_description:find("null") or lowercase_description:find("nul ") or lowercase_description:find("nul%-") or lowercase_description:find("\\0") or lowercase_description:find("zero byte") or lowercase_description:find("nuls")) then format_name = nil end
			if format_name and not is_input then
				add_output(format_name, { option_name.text }, first_value and not first_value.is_optional and first_value.name or nil, option_name.text)
			elseif first_value and not is_input then
				for _, choice in ipairs(first_value.choices) do
					local choice_format = FORMAT_BY_WORD[choice:lower()]
					if choice_format and choice_format ~= "zero" then
						add_output(choice_format, option_name.value_placement == "next" and { option_name.text, choice } or { option_name.text .. (option_name.value_placement == "equals" and "=" or "") .. choice }, nil, option_name.text)
					end
				end
				-- "Output format: json, yaml or table"
				local lowercase_names = option_name.text:lower() .. " " .. first_value.name:lower()
				if #first_value.choices == 0 and (lowercase_names:find("format") or lowercase_names:find("output") or option_name.text == "-T" or option_name.text == "-o") then
					for word in lowercase_description:gmatch("%f[%w]%a+%f[%W]") do
						local word_format = FORMAT_BY_WORD[word]
						if word_format and (word_format == "json" or word_format == "xml" or word_format == "csv" or word_format == "yaml") then
							add_output(word_format, option_name.value_placement == "next" and { option_name.text, word } or { option_name.text .. (option_name.value_placement == "equals" and "=" or "") .. word }, nil, option_name.text)
						end
					end
				end
			end
		end
		if lowercase_description:find("nul[l]?[%- ]terminat") or lowercase_description:find("terminat.-%f[%a]nul") or lowercase_description:find("separat.-%f[%a]nul") or lowercase_description:find("\\0") and lowercase_description:find("separat") then
			local first_name = option.names[1]
			if first_name and #first_name.values == 0 and not is_input then add_output("zero", { first_name.text }, nil, first_name.text) end
		end
	end
	return outputs
end

function M.matches_busy_pattern(text, busy_patterns)
	--: is(text, String)
	--: is(busy_patterns, List(String))
	--: returns(Boolean)
	for _, pattern in ipairs(busy_patterns) do
		if text:find(pattern) then return true end
	end
	return false
end

-- Creates a format string for a command that prints one record, and the function that parses the record.
-- fields: Some of the format_directives of the command.
-- zero_byte_escape: How the format string writes a zero byte: "%x00" for git, "\\0" for find.
-- parse_record(record): Returns the values by the names of their directives, or nil if there are too few.
--: RecordFormat = { format_text = String, parse_record = Function({ String }, { Optional(Map(String, String)) }) }
function M.create_record_format(fields, zero_byte_escape)
	--: is(fields, List(command_description.NamedDescription))
	--: is(zero_byte_escape, String)
	--: returns(RecordFormat)
	local directive_names = {}
	for index, field in ipairs(fields) do directive_names[index] = field.name end
	local format_text = table.concat(directive_names, zero_byte_escape)
	local function parse_record(record)
		--: is(record, String)
		--: returns(Optional(Map(String, String)))
		local values_by_directive = {} --: is(values_by_directive, Map(String, String))
		local position = 1
		for index, field in ipairs(fields) do
			local end_position = index < #fields and record:find("\0", position, true) or #record + 1
			if not end_position then return nil end
			values_by_directive[field.name] = record:sub(position, end_position - 1)
			position = end_position + 1
		end
		return values_by_directive
	end
	return { format_text = format_text, parse_record = parse_record }
end

return M
