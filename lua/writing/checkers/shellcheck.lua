-- ShellCheck (shellcheck.net), for scripts of sh, bash, dash and ksh.
--
-- Reads the output of --format=json1 (shellcheck(1), "FORMATS"): { "comments": [ { line, endLine, column, endColumn, level, code, message,
-- fix } ] }. Lines and columns are from 1, and a tab is one column. fix is null or { "replacements": [ { line, endLine, column, endColumn,
-- insertionPoint, precedence, replacement } ] }. The exit code is 0 if there are no problems, 1 if there are some, and
-- higher after an error.
--
-- For its settings files, see shellcheck(1), "RC FILES".
local external_checker = require("writing.external_checker")
local language_assistants = require("writing.language_assistant")
local json = require("web.json")

-- By the levels of the option --severity (shellcheck(1)).
local SEVERITY_BY_LEVEL = { error = "mistake", warning = "doubt", info = "hint", style = "hint" } --: is(SEVERITY_BY_LEVEL, Map(String, language_assistants.DiagnosticSeverity))
-- By file extension. ShellCheck chooses the dialect by extension itself, but here it gets the text without a file name.
local DIALECT_BY_EXTENSION = { bash = "bash", bats = "bats", dash = "dash", ksh = "ksh" } --: is(DIALECT_BY_EXTENSION, Map(String, String))

--: local Json = json.Json

local function get_field(value, name)
	--: is(value, Optional(Json)); is(name, String)
	--: returns(Optional(Json))
	if type(value) ~= "table" or value.discriminator ~= "object" then return nil end
	return value.fields[name]
end

local function list_items(value)
	--: is(value, Optional(Json))
	--: returns(List(Json))
	if type(value) ~= "table" or value.discriminator ~= "list" then return {} end
	return value.items
end

local function get_number(value, name)
	--: is(value, Json); is(name, String)
	--: returns(Number)
	local field_value = get_field(value, name)
	return type(field_value) == "number" and field_value or 1
end

-- Returns the start and end byte of an object with line, endLine, column and endColumn.
local function get_byte_range(json_range, line_index)
	--: is(json_range, Json); is(line_index, external_checker.LineIndex)
	--: returns(Number, Number)
	local start_byte = line_index.byte_offset_from_position(get_number(json_range, "line"), get_number(json_range, "column"))
	return start_byte, math.max(start_byte, line_index.byte_offset_from_position(get_number(json_range, "endLine"), get_number(json_range, "endColumn")))
end

local function fits(relative_path, text)
	--: is(relative_path, String); is(text, String)
	--: returns(Boolean)
	local line = text:match("^#![^\r\n]*") or ""
	if line:find("zsh", 1, true) or line:find("fish", 1, true) then return false end
	return line ~= "" or not (relative_path:find("zsh", 1, true) or relative_path:find("%.fish$"))
end

local function words(relative_path, text)
	--: is(relative_path, String); is(text, String)
	--: returns(List(String))
	local arguments = { "--format=json1", "--color=never" } --: is(arguments, List(String))
	local dialect = DIALECT_BY_EXTENSION[relative_path:match("%.([^./]+)$") or ""]
	if dialect and not text:find("^#!") then arguments[#arguments + 1] = "--shell=" .. dialect end
	arguments[#arguments + 1] = "-"
	return arguments
end

local function read_output(output, line_index)
	--: is(output, external_checker.CheckerOutput); is(line_index, external_checker.LineIndex)
	if output.exit_code > 1 then return nil, output.stderr_text:match("^%s*(.-)%s*$") end
	local value, error_message = json.parse(output.stdout_text)
	if value == nil then return nil, error_message end
	local problems = {} --: is(problems, List(external_checker.CheckerProblem))
	for _, comment in ipairs(list_items(get_field(value, "comments"))) do
		local start_byte, end_byte = get_byte_range(comment, line_index)
		local level, code, message = get_field(comment, "level"), get_field(comment, "code"), get_field(comment, "message")
		local edits = {} --: is(edits, List(external_checker.CheckerEdit))
		for _, replacement in ipairs(list_items(get_field(get_field(comment, "fix"), "replacements"))) do
			local replaced_start_byte, replaced_end_byte = get_byte_range(replacement, line_index)
			local new_text = get_field(replacement, "replacement")
			edits[#edits + 1] = { start_byte = replaced_start_byte, end_byte = replaced_end_byte, new_text = type(new_text) == "string" and new_text or "" }
		end
		local rule_name = type(code) == "number" and ("SC%d"):format(code) or "ShellCheck"
		problems[#problems + 1] = { start_byte = start_byte, end_byte = end_byte, diagnostic_severity = SEVERITY_BY_LEVEL[type(level) == "string" and level or ""] or "hint", message = (type(message) == "string" and message or "") .. " (" .. rule_name .. ")",
			fixes = #edits > 0 and { { title = "Apply fix for " .. rule_name, edits = edits } } or {} }
	end
	return problems, nil
end

local checker = { name = "shellcheck", program = "shellcheck", settings_files = { ".shellcheckrc", "shellcheckrc" }, home_settings = { ".shellcheckrc" }, config_settings = { "shellcheckrc", "shellcheck" }, fits = fits, words = words, read = read_output } --: is(checker, external_checker.ExternalChecker)
return checker
