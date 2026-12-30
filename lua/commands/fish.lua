-- Reads completions for the shell fish: fish has them for a thousand programs, and many programs print theirs. They say which
-- options there are, whether one takes a value, and whether that's a file. They are scripts, of which only the lines `complete ...`
-- are read. Nothing is carried out, so what a script finds out while it runs isn't here.
--
--   fish(text, source) -> List(commands.description's Command), one for each program and each command below it
local description = require("commands.description")

-- The words of a script, line by line; in `code` those that fish would have to calculate.
--: Word = { text = String, is_code = Boolean }
--: Line = { words = List(Word) }
local function lines(text)
	--: is(text, String)
	--: returns(List(Line))
	local found = {} --: is(found, List(Line))
	local words = {} --: is(words, List(Word))
	local at = 1
	while at <= #text do
		local character = text:sub(at, at)
		if character == "\n" or character == ";" then
			if #words > 0 then found[#found + 1] = { words = words } end
			words = {}
			at = at + 1
		elseif character == "\\" and text:sub(at + 1, at + 1) == "\n" then at = at + 2
		elseif character:find("%s") then at = at + 1
		elseif character == "#" then at = text:find("\n", at, true) or #text + 1
		else
			local out, is_code = {}, false
			while at <= #text do
				character = text:sub(at, at)
				if character:find("[%s;]") then break end
				if character == "'" or character == "\"" then
					local stop = at + 1
					while stop <= #text and text:sub(stop, stop) ~= character do stop = stop + (text:sub(stop, stop) == "\\" and 2 or 1) end
					local inner = text:sub(at + 1, stop - 1)
					if character == "\"" and inner:find("%$") then is_code = true end
					out[#out + 1] = (inner:gsub("\\([\\'\"%$])", "%1"))
					at = stop + 1
				elseif character == "(" then
					local close = text:match("^%b()()", at)
					is_code = true
					at = type(close) == "number" and close or #text + 1
				elseif character == "\\" then
					out[#out + 1] = text:sub(at + 1, at + 1)
					at = at + 2
				else
					if character == "$" then is_code = true end
					out[#out + 1] = character
					at = at + 1
				end
			end
			local word = { text = table.concat(out), is_code = is_code } --: is(word, Word)
			words[#words + 1] = word
		end
	end
	if #words > 0 then found[#found + 1] = { words = words } end
	return found
end

-- The options of `complete` itself (complete.1): what each stands for, and whether it takes a value.
local LONG = { command = "c", path = "p", ["short-option"] = "s", ["long-option"] = "l", ["old-option"] = "o", description = "d", arguments = "a", condition = "n", wraps = "w",
	["require-parameter"] = "r", exclusive = "x", ["no-files"] = "f", ["force-files"] = "F", ["keep-order"] = "k", erase = "e", ["do-complete"] = "C" } --: is(LONG, Map(String, String))
local TAKES = { c = true, p = true, s = true, l = true, o = true, d = true, a = true, n = true, w = true } --: is(TAKES, Set(String))

return function(text, source)
	--: is(text, String)
	--: is(source, String)
	local commands = {} --: is(commands, List(description.Command))
	local variables = {} --: is(variables, Map(String, String))
	local function command_for(words)
		--: is(words, List(String))
		--: returns(description.Command)
		local called = table.concat(words, " ")
		for _, command in ipairs(commands) do
			if table.concat(command.command_path, " ") == called then return command end
		end
		local new = description.new(words, source)
		commands[#commands + 1] = new
		return new
	end
	for _, line in ipairs(lines(text)) do
		local words = line.words
		local first = words[1]
		if first and first.text == "set" then
			local name, value = words[#words - 1], words[#words]
			if name and value and not value.is_code then variables["$" .. name.text] = value.text end
		elseif first and first.text == "complete" then
			local given = {} --: is(given, Map(String, List(Word)))
			local index = 2
			local plain = {} --: is(plain, List(Word))
			while true do
				local word = words[index]
				if not word then break end
				local long, value = word.text:match("^%-%-([%w%-]+)=?(.*)$")
				local letters = not long and word.text:match("^%-(%a.*)$")
				if long then
					local letter = LONG[long]
					if letter then
						local list = given[letter] or {}
						if TAKES[letter] and value == "" and not word.text:find("=") then
							index = index + 1
							list[#list + 1] = words[index] or word
						else
							local same = { text = value or "", is_code = word.is_code } --: is(same, Word)
							list[#list + 1] = same
						end
						given[letter] = list
					end
				elseif letters then
					local at = 1
					while at <= #letters do
						local letter = letters:sub(at, at)
						local list = given[letter] or {}
						if TAKES[letter] then
							if at < #letters then
								local rest = { text = letters:sub(at + 1), is_code = word.is_code } --: is(rest, Word)
								list[#list + 1] = rest
							else
								index = index + 1
								list[#list + 1] = words[index] or word
							end
							given[letter] = list
							break
						end
						list[#list + 1] = word
						given[letter] = list
						at = at + 1
					end
				else
					plain[#plain + 1] = word
				end
				index = index + 1
			end
			local function one(letter)
				--: is(letter, String)
				--: returns(Optional(Word))
				local list = given[letter]
				return list and list[1]
			end
			local program = one("c") or plain[1]
			local called = program and (variables[program.text] or not program.is_code and program.text)
			if called and called ~= "" then
				local below = {} --: is(below, List(String))
				local condition = one("n")
				local seen = condition and (condition.text:match("__fish_seen_subcommand_from ([%l%d][%w%-_ ]*)") or condition.text:match("__fish_%w*_using_command ([%l%d][%w%-_ ]*)")
					or condition.text:match("__fish_%w*_using_subcommand ([%l%d][%w%-_ ]*)"))
				if seen and condition and not condition.text:find("not __fish_seen_subcommand_from " .. seen:gsub("%-", "%%-")) then
					for word in seen:gmatch("%S+") do below[#below + 1] = word end
				else
					below = { "" }
				end
				local explained = one("d")
				local arguments = one("a")
				local choices = {}
				if arguments and not arguments.is_code and not arguments.text:find("[%(%$]") then
					for word in arguments.text:gmatch("[^%s]+") do choices[#choices + 1] = (word:gsub("\\t.*$", "")) end
				end
				-- "cmd1 cmd2" after seen_subcommand_from are several commands, which all have it.
				for _, word in ipairs(below) do
					local command = command_for(word == "" and { called } or { called, word })
					local names = {} --: is(names, List(description.Name))
					local takes = one("r") or one("x")
					local function add(list, dashes, how)
						--: is(list, Optional(List(Word)))
						--: is(dashes, String)
						--: is(how, description.How)
						--: returns()
						for _, name in ipairs(list or {}) do
							if not name.is_code and name.text ~= "" then
								local value = description.value("value", false)
								value.choices = choices
								-- Without -f or -x, files are offered.
								if takes and not one("x") and not one("f") and #choices == 0 and not arguments then value.kind = "path" end
								local values = {} --: is(values, List(description.Value))
								if takes then values[1] = value
								elseif arguments then
									value.is_optional = true
									values[1] = value
								end
								names[#names + 1] = { text = dashes .. name.text, how = value.is_optional and dashes == "-" and "joined" or how, values = values, suffix = nil }
							end
						end
					end
					add(given.s, "-", "next")
					add(given.o, "-", "next")
					add(given.l, "--", "equals")
					local said = explained and not explained.is_code and explained.text or ""
					if #names > 0 then
						local known = names[1] and description.find_option(command, names[1].text)
						if not known then command.options[#command.options + 1] = { names = names, text = said, section = "" } end
					elseif #choices > 0 and word == "" and condition and (condition.text:find("needs_command") or condition.text:find("use_subcommand") or condition.text:find("not __fish_seen_subcommand_from")) then
						for _, choice in ipairs(choices) do
							if choice:find("^[%l%d][%w%-_]*$") then command.commands[#command.commands + 1] = { name = choice, text = said } end
						end
					end
				end
			end
		end
	end
	return commands
end
