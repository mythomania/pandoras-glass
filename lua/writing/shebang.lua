-- The first line of a script, "#!/bin/sh" or "#!/usr/bin/env -S python3 -u": which program it names, and whether this computer has it.
--
--   shebang.read(text) -> a Line, or nil if the text doesn't begin with "#!" and a path
--     interpreter: the path after "#!", which the kernel starts. argument: all that follows it, which the kernel hands over as one word (Linux, execve(2)); nil: nothing
--     name: only if the interpreter is env: the program that env looks for in the search path. is_split: env was told to split its argument (-S)
--   shebang.find(line, installed) -> what a run of the line would start: the path of the program, or nil; then words: the arguments before the file. nil, nil if nobody would be started
--   shebang.helper({ tools, installed, path }) -> a helper.Helper that marks the line if nothing would be started, and says if the file can't be executed. path(): the file's, nil if it has none yet
--     It looks when a text is opened, when its first line is another one, and when the same text is asked about again (helped's ask_again), not for edits below the line.
local helpers = require("writing.helper")
local installs = require("commands.installed")
local results = require("results")

local M = {}

-- from_byte, to_byte: in the text, 0 is the first, up to and without the second one.
--: Word = { text = String, from_byte = Number, to_byte = Number }
--: Line = {
--:     text = String,
--:     interpreter = Word,
--:     argument = Optional(Word),
--:     name = Optional(Word),
--:     words = List(String),
--:     is_split = Boolean,
--: }
--: Options = {
--:     tools = results.Tools,
--:     installed = installs.Installed,
--:     path = Function({}, { Optional(String) }),
--: }

-- Options of env that take the next word as their value (env(1) of GNU coreutils 9).
local TAKES_NEXT = { ["-u"] = true, ["--unset"] = true, ["-C"] = true, ["--chdir"] = true, ["-a"] = true, ["--argv0"] = true }

-- The words of what env gets, with where each is. at: the byte in the text where `rest` begins.
local function words_of(rest, at)
	--: is(rest, String); is(at, Number)
	local out, from = {}, 1 --: is(out, List(Word))
	while true do
		local first, last = rest:find("[^ \t]+", from)
		if not first or not last then return out end
		out[#out + 1] = { text = rest:sub(first, last), from_byte = at + first - 1, to_byte = at + last }
		from = last + 1
	end
end
--: is_function(words_of, { String, Number }, { List(Word) })

function M.read(text)
	--: is(text, String)
	local line = text:match("^#![^\r\n]*")
	local first, last = (line or ""):find("[^ \t]+", 3)
	if not line or not first or not last then return nil end
	local interpreter = { text = line:sub(first, last), from_byte = first - 1, to_byte = last } --: is(interpreter, Word)
	local rest_first = line:find("[^ \t]", last + 1)
	local rest = rest_first and line:sub(rest_first):gsub("[ \t]+$", "") or ""
	local argument = rest_first and rest ~= "" and { text = rest, from_byte = rest_first - 1, to_byte = rest_first - 1 + #rest } or nil --: is(argument, Optional(Word))
	local own = { text = line, interpreter = interpreter, argument = argument, name = nil, words = { argument and argument.text }, is_split = false } --: is(own, Line)
	if not argument or (interpreter.text:match("[^/]*$") or "") ~= "env" then return own end
	-- "-S python3 -u", "-Spython3 -u", "--split-string=python3 -u": env splits it. Otherwise it's one word, spaces and all.
	local _, short = rest:find("^%-S[ \t]*")
	local _, long = rest:find("^%-%-split%-string[= \t][ \t]*")
	local split_first = short or long
	local all = split_first and words_of(rest:sub(split_first + 1), argument.from_byte + split_first) or { argument }
	own.is_split = split_first ~= nil
	local i, before = 1, {} --: is(before, List(String))
	while true do
		local word = all[i]
		if not word then break end
		if word.text:find("^%-") then i = i + (TAKES_NEXT[word.text] and 2 or 1)
		elseif word.text:find("^[^=/]+=") then i = i + 1
		else
			own.name = word
			for j = i + 1, #all do
				local one = all[j]
				if one then before[#before + 1] = one.text end
			end
			break
		end
	end
	own.words = before
	return own
end
--: is_function(M.read, { String }, { Optional(Line) })

function M.find(line, installed)
	--: is(line, Line); is(installed, installs.Installed)
	local name = line.name
	if not name then
		if line.interpreter.text:sub(1, 1) ~= "/" or installed.find_state(line.interpreter.text) ~= "runs" then return nil, nil end
		return line.interpreter.text, line.words
	end
	local path = name.text:sub(1, 1) == "/" and installed.find_state(name.text) == "runs" and name.text or installs.find(installed, name.text)
	if not path then return nil, nil end
	return path, line.words
end
--: is_function(M.find, { Line, installs.Installed }, { Optional(String), Optional(List(String)) })

--: Found = {
--:     from_byte = Number,
--:     to_byte = Number,
--:     kind = helpers.ProblemKind,
--:     message = String,
--:     fixes = List(Change),
--: }
--: Change = { title = String, from_byte = Number, to_byte = Number, text = String }

-- How many folders of the search path a message names; it says how many there are.
local MOST_FOLDERS = 6

local function quoted(text) return "“" .. text .. "”" end
--: is_function(quoted, { String }, { String })

-- What is wrong with a path that the line names.
local function look_at(installed, word, out)
	--: is(installed, installs.Installed); is(word, Word); is(out, List(Found))
	if word.text:sub(1, 1) ~= "/" then
		out[#out + 1] = { from_byte = word.from_byte, to_byte = word.to_byte, kind = "doubt", message = quoted(word.text) .. " is a relative path: looked for in the working folder.", fixes = {} }
		return false
	end
	local state = installed.find_state(word.text)
	if state == "runs" then return true end
	out[#out + 1] = { from_byte = word.from_byte, to_byte = word.to_byte, kind = "doubt", message = quoted(word.text) .. (state == "missing" and " not found." or " isn't executable."), fixes = {} }
	return false
end
--: is_function(look_at, { installs.Installed, Word, List(Found) }, { Boolean })

local function look(options, line)
	--: is(options, Options); is(line, Line)
	local out, installed = {}, options.installed --: is(out, List(Found))
	local name, argument = line.name, line.argument
	if look_at(installed, line.interpreter, out) and name then
		if name.text:find("/", 1, true) then look_at(installed, name, out)
		elseif not installs.find(installed, name.text) then
			if not line.is_split and argument and name.text:find("[ \t]") then
				out[#out + 1] = { from_byte = name.from_byte, to_byte = name.to_byte, kind = "doubt", message = "env looks for one program named " .. quoted(name.text) .. ". With -S it splits the arguments.",
					fixes = { { title = "Insert -S", from_byte = argument.from_byte, to_byte = argument.from_byte, text = "-S " } } }
			else
				local folders = installed.list_folders()
				local shown = {} --: is(shown, List(String))
				for i = 1, math.min(#folders, MOST_FOLDERS) do shown[i] = folders[i] or "" end
				local where = #folders == 0 and " (empty)." or (#folders == 1 and " (1 folder): " or (" (%d folders): "):format(#folders)) .. table.concat(shown, ", ") .. (#folders > #shown and ", …" or ".")
				out[#out + 1] = { from_byte = name.from_byte, to_byte = name.to_byte, kind = "doubt", message = quoted(name.text) .. " not found in PATH" .. where, fixes = {} }
			end
		end
	end
	local path = options.path()
	if path and installed.find_state(path) == "not_executable" then
		out[#out + 1] = { from_byte = 0, to_byte = 2, kind = "hint", message = quoted(path:match("[^/]*$") or path) .. " isn't executable.", fixes = {} }
	end
	table.sort(out, function(a, b) return a.from_byte < b.from_byte end)
	return out
end
--: is_function(look, { Options, Line }, { List(Found) })

function M.helper(options)
	--: is(options, Options)
	local tools = options.tools
	local is_closed = false
	-- What was found for which first line, so that edits below it look at nothing.
	local known_line, known = nil, {} --: is(known_line, Optional(String)); is(known, List(Found))
	local function open_text(new, is_new)
		--: is(new, helpers.NewText); is(is_new, Boolean)
		local is_old = false
		local line = M.read(new.content:sub(1, 4096))
		-- The first question about a text that only changed below the line is answered from what is known.
		local is_known = not is_new and line ~= nil and line.text == known_line
		local own = nil --: is(own, Optional(helpers.OpenText))
		own = { name = new.name, content = new.content, list_problems = function(told)
			if is_old then return results.later(tools, told, results.failed("this text was changed or closed since")) end
			if not line then known_line, known = nil, {}
			elseif not is_known then known_line, known = line.text, look(options, line) end
			is_known = false
			local all = {} --: is(all, List(helpers.Problem))
			for i, one in ipairs(known) do
				local fixes = {} --: is(fixes, List(helpers.Fix))
				for j, fix in ipairs(one.fixes) do fixes[j] = { title = fix.title, changes = { { name = new.name, from_byte = fix.from_byte, to_byte = fix.to_byte, text = fix.text } } } end
				all[i] = { from_byte = one.from_byte, to_byte = one.to_byte, kind = one.kind, message = one.message, list_fixes = function(heard) return results.later(tools, heard, results.done(fixes)) end }
			end
			return results.later(tools, told, results.done(all))
		end, change = function(content, told)
			if is_old or is_closed then return results.later(tools, told, results.failed("this text was changed or closed since")) end
			is_old = true
			return results.later(tools, told, results.done(open_text({ name = new.name, content = content }, false)))
		end, close = function(told)
			is_old = true
			return results.later(tools, told, results.nothing)
		end, edit = nil, complete = nil, find_definitions = nil, find_uses = nil, explain = nil, rename = nil }
		return own
	end
	--: is_function(open_text, { helpers.NewText, Boolean }, { helpers.OpenText })
	return { open = function(new, told)
		if is_closed then return results.later(tools, told, results.failed("it's closed")) end
		return results.later(tools, told, results.done(open_text(new, true)))
	end, close = function(told)
		is_closed = true
		return results.later(tools, told, results.nothing)
	end }
end
--: is_function(M.helper, { Options }, { helpers.Helper })

return M
