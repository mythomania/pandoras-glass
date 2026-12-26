-- Starts programs, for the parts of windows.* that do something with one.
--
--   starting(c, memory, turns) -> { program, line, environment }
--   program(what) -> a Program, or nil, why and the code. what: path; words: without its name; directory; environment: "NAME=value", nil: what this program has;
--     container: a win_container, or nil; most_bytes: of memory, or nil; pipes: c.WIN_USUAL_PIPES and so on
--   Program: own: a win_program; to: a Stream to its input; from: of its output; said: of its error output; close(): it ends then, with all that it started
local memories = require("bind.memory")
local streams_of = require("windows.streams")
local net_streams = require("net.streams")
local texts = require("windows.texts")
local turns_of = require("windows.turns")
local win = require("c.win")

--: What = { path = String, words = List(String), directory = String, environment = Optional(List(String)), container = Optional(win.win_container), most_bytes = Optional(Number), pipes = Number }
--: Program = { own = win.win_program, to = net_streams.Stream, from = net_streams.Stream, said = net_streams.Stream, close = Function({}, {}) }

-- How programs there take their words apart: https://learn.microsoft.com/en-us/cpp/c-language/parsing-c-command-line-arguments
local function quoted(word)
	--: is(word, String)
	if word ~= "" and not word:find('[%s"]') then return word end
	-- Backslashes only count before a quotation mark.
	return '"' .. word:gsub('(\\*)"', '%1%1\\"'):gsub("(\\+)$", "%1%1") .. '"'
end
--: is_function(quoted, { String }, { String })

local function line(name, words)
	--: is(name, String); is(words, List(String))
	-- The first is taken apart by simpler rules, and no file has a quotation mark in its name.
	local all = { '"' .. name:gsub('"', "") .. '"' }
	for _, word in ipairs(words) do all[#all + 1] = quoted(word) end
	return table.concat(all, " ")
end
--: is_function(line, { String, List(String) }, { String })

return function(c, memory, turns)
	--: is(c, win.Library)
	--: is(memory, memories.Memory)
	--: is(turns, turns_of.M)
	local why, stream = texts(c, memory).why, streams_of(c, memory, turns)
	local M = { line = line }

	function M.program(what)
		--: is(what, What)
		-- CreateProcess hands those to cmd.exe, which takes the words apart by rules of its own: what's in one could be a command.
		if what.path:lower():find("%.bat$") or what.path:lower():find("%.cmd$") then return nil, "a script of cmd.exe can't be given words safely", nil end
		for _, word in ipairs(what.words) do
			if word:find("%z") then return nil, "a word can't have a zero in it", nil end
		end
		local block = ""
		if what.environment then
			local all = {}
			--: is(all, List(String))
			for _, entry in ipairs(what.environment) do all[#all + 1] = entry .. "\0" end
			-- One that is empty has two zeros.
			block = #all > 0 and table.concat(all) or "\0"
		end
		local own, code = c.win_start(what.path, line(what.path:match("[^/]*$") or what.path, what.words), what.directory, memory.view(block), what.container, what.most_bytes or 0, what.pipes)
		if not own then return nil, "cannot start " .. what.path .. ": " .. why(code), code end
		local to, from, said = c.win_program_stream(own, 0), c.win_program_stream(own, 1), c.win_program_stream(own, 2)
		if not to or not from or not said then
			c.win_program_close(own)
			return nil, "there is no memory for its pipes", nil
		end
		local first, second, third, is_open = stream(to), stream(from), stream(said), true
		local program = { own = own, to = first, from = second, said = third, close = function()
			if not is_open then return end
			is_open = false
			first:close()
			second:close()
			third:close()
			c.win_program_close(own)
		end } --: is(program, Program)
		return program, nil, nil
	end
	--: is_function(M.program, { What }, { Optional(Program), Optional(String), Optional(Number) })
	return M
end
