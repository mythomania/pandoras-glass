-- The first line of a script, such as "#!/bin/sh" or "#!/usr/bin/env -S python3 -u": which program it starts, and whether that program is
-- installed.
local language_assistants = require("writing.language_assistant")
local installed_programs = require("commands.installed_programs")
local results = require("results")

local M = {}

--: ShebangWord = { text = String, start_byte = Number, end_byte = Number }
-- interpreter: The path after "#!", which the kernel starts. argument: Everything after it, which the kernel passes as one argument
-- (execve(2)). name: Only if the interpreter is env: the program that env searches for in PATH. words: The arguments before the path of the
-- script. is_split: env splits its argument (option -S).
--: Shebang = {
--:     text = String,
--:     interpreter = ShebangWord,
--:     argument = Optional(ShebangWord),
--:     name = Optional(ShebangWord),
--:     words = List(String),
--:     is_split = Boolean,
--: }
-- path(): Returns the path of the script, or nil if it wasn't saved yet.
--: ShebangAssistantOptions = {
--:     event_loop = results.EventLoop,
--:     installed = installed_programs.InstalledPrograms,
--:     path = Function({}, { Optional(String) }),
--: }
--: is_data_type(ShebangAssistantOptions)

-- Options of env whose value is the next argument (env(1) of GNU coreutils 9).
local ENV_OPTIONS_WITH_VALUE = { ["-u"] = true, ["--unset"] = true, ["-C"] = true, ["--chdir"] = true, ["-a"] = true, ["--argv0"] = true }

-- start_byte: The offset of text in the file.
local function split_words(text, start_byte)
	--: is(text, String); is(start_byte, Number)
	--: returns(List(ShebangWord))
	local words, position = {}, 1 --: is(words, List(ShebangWord))
	while true do
		local first, last = text:find("[^ \t]+", position)
		if not first or not last then return words end
		words[#words + 1] = { text = text:sub(first, last), start_byte = start_byte + first - 1, end_byte = start_byte + last }
		position = last + 1
	end
end

-- Returns nil if the text doesn't start with "#!" and a path.
function M.parse_shebang(text)
	--: is(text, String)
	--: returns(Optional(Shebang))
	local line = text:match("^#![^\r\n]*")
	local first, last = (line or ""):find("[^ \t]+", 3)
	if not line or not first or not last then return nil end
	local interpreter = { text = line:sub(first, last), start_byte = first - 1, end_byte = last } --: is(interpreter, ShebangWord)
	local argument_position = line:find("[^ \t]", last + 1)
	local argument_text = argument_position and line:sub(argument_position):gsub("[ \t]+$", "") or ""
	local argument = argument_position and argument_text ~= "" and { text = argument_text, start_byte = argument_position - 1, end_byte = argument_position - 1 + #argument_text } or nil --: is(argument, Optional(ShebangWord))
	local shebang = { text = line, interpreter = interpreter, argument = argument, name = nil, words = { argument and argument.text }, is_split = false } --: is(shebang, Shebang)
	if not argument or (interpreter.text:match("[^/]*$") or "") ~= "env" then return shebang end
	-- "-S python3 -u", "-Spython3 -u", "--split-string=python3 -u": env splits it. Otherwise it's one word, spaces and all.
	local _, short_option_end = argument_text:find("^%-S[ \t]*")
	local _, long = argument_text:find("^%-%-split%-string[= \t][ \t]*")
	local option_end = short_option_end or long
	local words = option_end and split_words(argument_text:sub(option_end + 1), argument.start_byte + option_end) or { argument }
	shebang.is_split = option_end ~= nil
	local i, following_words = 1, {} --: is(following_words, List(String))
	while true do
		local word = words[i]
		if not word then break end
		if word.text:find("^%-") then i = i + (ENV_OPTIONS_WITH_VALUE[word.text] and 2 or 1)
		elseif word.text:find("^[^=/]+=") then i = i + 1
		else
			shebang.name = word
			for j = i + 1, #words do
				local following_word = words[j]
				if following_word then following_words[#following_words + 1] = following_word.text end
			end
			break
		end
	end
	shebang.words = following_words
	return shebang
end

-- Returns the path of the program that the line starts and its arguments before the path of the script, or nil if none is started.
function M.find_started_program(shebang, installed)
	--: is(shebang, Shebang); is(installed, installed_programs.InstalledPrograms)
	--: returns(Optional(String), Optional(List(String)))
	local name = shebang.name
	if not name then
		if shebang.interpreter.text:sub(1, 1) ~= "/" or installed.get_program_state(shebang.interpreter.text) ~= "runs" then return nil, nil end
		return shebang.interpreter.text, shebang.words
	end
	local program_path = name.text:sub(1, 1) == "/" and installed.get_program_state(name.text) == "runs" and name.text or installed_programs.find_program_path(installed, name.text)
	if not program_path then return nil, nil end
	return program_path, shebang.words
end

--: ShebangProblem = {
--:     start_byte = Number,
--:     end_byte = Number,
--:     diagnostic_severity = language_assistants.DiagnosticSeverity,
--:     message = String,
--:     fixes = List(ShebangEdit),
--: }
--: ShebangEdit = { title = String, start_byte = Number, end_byte = Number, new_text = String }

-- A message lists at most this many folders of PATH. It always has their number.
local MAX_LISTED_FOLDERS = 6

local function quote(text)
	--: is(text, String)
	--: returns(String)
	return "“" .. text .. "”"
end

-- Adds a problem if the program can't be started. Returns whether it can.
local function check_program_path(installed, word, problems)
	--: is(installed, installed_programs.InstalledPrograms); is(word, ShebangWord); is(problems, List(ShebangProblem))
	--: returns(Boolean)
	if word.text:sub(1, 1) ~= "/" then
		problems[#problems + 1] = { start_byte = word.start_byte, end_byte = word.end_byte, diagnostic_severity = "doubt", message = quote(word.text) .. " is a relative path: looked for in the working folder.", fixes = {} }
		return false
	end
	local program_state = installed.get_program_state(word.text)
	if program_state == "runs" then return true end
	problems[#problems + 1] = { start_byte = word.start_byte, end_byte = word.end_byte, diagnostic_severity = "doubt", message = quote(word.text) .. (program_state == "missing" and " not found." or " isn't executable."), fixes = {} }
	return false
end

local function check_shebang(options, shebang)
	--: is(options, ShebangAssistantOptions); is(shebang, Shebang)
	--: returns(List(ShebangProblem))
	local problems, installed = {}, options.installed --: is(problems, List(ShebangProblem))
	local name, argument = shebang.name, shebang.argument
	if check_program_path(installed, shebang.interpreter, problems) and name then
		if name.text:find("/", 1, true) then check_program_path(installed, name, problems)
		elseif not installed_programs.find_program_path(installed, name.text) then
			if not shebang.is_split and argument and name.text:find("[ \t]") then
				problems[#problems + 1] = { start_byte = name.start_byte, end_byte = name.end_byte, diagnostic_severity = "doubt", message = "env looks for one program named " .. quote(name.text) .. ". With -S it splits the arguments.",
					fixes = { { title = "Insert -S", start_byte = argument.start_byte, end_byte = argument.start_byte, new_text = "-S " } } }
			else
				local folders = installed.list_search_path_folders()
				local listed_folders = {} --: is(listed_folders, List(String))
				for i = 1, math.min(#folders, MAX_LISTED_FOLDERS) do listed_folders[i] = folders[i] or "" end
				local folder_description = #folders == 0 and " (empty)." or (#folders == 1 and " (1 folder): " or (" (%d folders): "):format(#folders)) .. table.concat(listed_folders, ", ") .. (#folders > #listed_folders and ", …" or ".")
				problems[#problems + 1] = { start_byte = name.start_byte, end_byte = name.end_byte, diagnostic_severity = "doubt", message = quote(name.text) .. " not found in PATH" .. folder_description, fixes = {} }
			end
		end
	end
	local script_path = options.path()
	if script_path and installed.get_program_state(script_path) == "not_executable" then
		problems[#problems + 1] = { start_byte = 0, end_byte = 2, diagnostic_severity = "hint", message = quote(script_path:match("[^/]*$") or script_path) .. " isn't executable.", fixes = {} }
	end
	table.sort(problems, function(first, second) return first.start_byte < second.start_byte end)
	return problems
end

-- Creates an assistant that reports a first line that starts no program, and a script that isn't executable. It checks this when a text is
-- opened, when its first line changes, and when the problems of the same version are requested again, but not after edits below the line.
function M.create_assistant(options)
	--: is(options, ShebangAssistantOptions)
	--: returns(language_assistants.LanguageAssistant)
	local event_loop = options.event_loop
	local is_closed = false
	-- The problems of the last checked first line, so that edits below it don't cause another check.
	local checked_line, found_problems = nil, {} --: is(checked_line, Optional(String)); is(found_problems, List(ShebangProblem))
	local function create_open_text(text_to_open, must_check)
		--: is(text_to_open, language_assistants.TextToOpen); is(must_check, Boolean)
		--: returns(language_assistants.OpenText)
		local is_outdated = false
		local shebang = M.parse_shebang(text_to_open.content:sub(1, 4096))
		-- After an edit below the line, the first request returns the known problems.
		local is_already_checked = not must_check and shebang ~= nil and shebang.text == checked_line
		local open_text = nil --: is(open_text, Optional(language_assistants.OpenText))
		open_text = { relative_path = text_to_open.relative_path, content = text_to_open.content, list_problems = function(callback)
			if is_outdated then return results.deliver_later(event_loop, callback, results.failed("this text was changed or closed since")) end
			if not shebang then checked_line, found_problems = nil, {}
			elseif not is_already_checked then checked_line, found_problems = shebang.text, check_shebang(options, shebang) end
			is_already_checked = false
			local problems = {} --: is(problems, List(language_assistants.TextProblem))
			for i, shebang_problem in ipairs(found_problems) do
				local fixes = {} --: is(fixes, List(language_assistants.ProblemFix))
				for j, fix in ipairs(shebang_problem.fixes) do fixes[j] = { title = fix.title, file_edits = { { relative_path = text_to_open.relative_path, start_byte = fix.start_byte, end_byte = fix.end_byte, new_text = fix.new_text } } } end
				problems[i] = { start_byte = shebang_problem.start_byte, end_byte = shebang_problem.end_byte, diagnostic_severity = shebang_problem.diagnostic_severity, message = shebang_problem.message, list_fixes = function(fixes_callback) return results.deliver_later(event_loop, fixes_callback, results.success(fixes)) end }
			end
			return results.deliver_later(event_loop, callback, results.success(problems))
		end, replace_content = function(content, callback)
			if is_outdated or is_closed then return results.deliver_later(event_loop, callback, results.failed("this text was changed or closed since")) end
			is_outdated = true
			return results.deliver_later(event_loop, callback, results.success(create_open_text({ relative_path = text_to_open.relative_path, content = content }, false)))
		end, close = function(callback)
			is_outdated = true
			return results.deliver_later(event_loop, callback, results.success_without_value)
		end, apply_text_edits = nil, complete = nil, find_definitions = nil, find_references = nil, explain = nil, rename = nil }
		return open_text
	end
	return { open = function(text_to_open, callback)
		if is_closed then return results.deliver_later(event_loop, callback, results.failed("it's closed")) end
		return results.deliver_later(event_loop, callback, results.success(create_open_text(text_to_open, true)))
	end, close = function(callback)
		is_closed = true
		return results.deliver_later(event_loop, callback, results.success_without_value)
	end }
end

return M
