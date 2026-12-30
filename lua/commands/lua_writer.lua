-- Writes what is known of a program as a Lua file with types. Each command is a table: `git.log.max_count(3)` is an option of it, and
-- `git.log.call({ ... })` what a Program (linux.commands) runs. An option of one command isn't one of another for the checker.
--
--   typed(program, commands, from) -> the file. commands: of commands.description; from: where they were read, for people
local description = require("commands.description")

--: local Command = description.Command

local KEYWORDS = {}
--: is(KEYWORDS, Set(String))
for word in ("and break do else elseif end false for function goto if in local nil not or repeat return then true until while"):gmatch("%a+") do KEYWORDS[word] = true end
-- What each command has besides its options.
local OWN = { "call", "text", "path", "raw" }

local function identifier(text)
	--: is(text, String)
	--: returns(String)
	local name = text:gsub("^%-+", ""):gsub("^%+", "plus_"):gsub("[^%w_]", "_")
	if name == "" or name:find("^%d") or name:find("^_+$") then
		-- "-#" and "-?"
		local last = text:byte(-1) or 0
		name = "_" .. (name:find("^_+$") and ("%d"):format(last) or name)
	end
	return KEYWORDS[name] and name .. "_" or name
end

local function type_name(words)
	--: is(words, List(String))
	--: returns(String)
	local out = {}
	for index, word in ipairs(words) do
		out[index] = word:gsub("[^%w]+(%w?)", function(letter) return letter:upper() end):gsub("^%l", string.upper)
	end
	return "Of" .. table.concat(out)
end

local function type_of(value)
	--: is(value, description.Value)
	--: returns(String)
	if value.is_closed and #value.choices > 0 then
		local quoted, known = {}, {} --: is(known, Set(String))
		for _, choice in ipairs(value.choices) do
			if not known[choice] then quoted[#quoted + 1] = ("%q"):format(choice) end
			known[choice] = true
		end
		return #quoted > 1 and "OneOf(" .. table.concat(quoted, ", ") .. ")" or quoted[1] or "String"
	end
	return value.kind == "path" and "Place" or value.kind == "number" and "Number" or "String"
end

return function(program, commands, from)
	--: is(program, String)
	--: is(commands, List(Command))
	--: is(from, String)
	-- The same command from several sources, once.
	local joined = {} --: is(joined, List(Command))
	local by_words = {} --: is(by_words, Map(String, Command))
	for _, command in ipairs(commands) do
		local called = table.concat(command.command_path, " ")
		local known = by_words[called]
		if known then description.join(known, command)
		else
			by_words[called] = command
			joined[#joined + 1] = command
		end
	end
	table.sort(joined, function(a, b) return table.concat(a.command_path, " ") < table.concat(b.command_path, " ") end)

	local out = {} --: is(out, List(String))
	local function add(...) out[#out + 1] = table.concat({ ... }) end
	add("-- Made by lua/commands/from_manuals/write_lua.lua from ", from, ". Change that or its sources, not this.")
	add("local words = require(\"commands.argument_list\")")
	add("local places = require(\"commands.path_capabilities\")")
	add("")
	add("--: local Place = places.Place")
	add("--: local Call = words.Call")
	add("local M = {}")
	local used = {} --: is(used, Set(String))
	for _, command in ipairs(joined) do
		local below = {}
		for index = 2, #command.command_path do below[#below + 1] = command.command_path[index] end
		local name = #below == 0 and "itself" or identifier(table.concat(below, "_"))
		while used[name] do name = name .. "_" end
		used[name] = true
		local kind = type_name(command.command_path)
		local quoted = {}
		for index, word in ipairs(below) do quoted[index] = ("%q"):format(word) end
		add("")
		add("--: ", kind, " = { is = ", ("%q"):format(table.concat(command.command_path, " ")), ", words = List(String), places = List(Place) }")
		add("--: extends(", kind, ", words.Argument)")
		-- A block, as a function can only have 200 locals.
		add("do")
		add("\tlocal command = {}")
		add("\tlocal function made(list, places)")
		add("\t\t--: is(list, List(String))")
		add("\t\t--: is(places, List(Place))")
		add("\t\t--: returns(", kind, ")")
		add("\t\treturn { is = ", ("%q"):format(table.concat(command.command_path, " ")), ", words = list, places = places }")
		add("\tend")
		local function put(own, parameters, types, results, body)
			--: is(own, String)
			--: is(parameters, List(String))
			--: is(types, List(String))
			--: is(results, String)
			--: is(body, String)
			--: returns()
			local said = {} --: is(said, List(String))
			for index, parameter in ipairs(parameters) do said[index] = "is(" .. parameter .. ", " .. assert(types[index]) .. ")" end
			add("\tfunction command.", own, "(", table.concat(parameters, ", "), ")")
			if #said > 0 then add("\t\t--: ", table.concat(said, "; ")) end
			add("\t\t--: returns(", results, ")")
			add("\t\t", body)
			add("\tend")
		end
		put("call", { "arguments" }, { "List(" .. kind .. ")" }, "Call", "local list = {} --: is(list, List(words.Argument))\n\t\tfor index, argument in ipairs(arguments) do list[index] = argument end\n\t\treturn words.call(" .. ("%q"):format(program)
			.. ", { " .. table.concat(quoted, ", ") .. " }, list)")
		put("text", { "value" }, { "String" }, kind, "return made({ words.operand_text(value) }, {})")
		put("path", { "place" }, { "Place" }, kind, "return made({ place.path }, { place })")
		put("raw", { "value" }, { "String" }, kind, "return made({ words.text(value) }, {})")
		local taken = {} --: is(taken, Set(String))
		for _, own in ipairs(OWN) do taken[own] = true end
		for _, option in ipairs(command.options) do
			local has_long = false
			for _, one in ipairs(option.names) do has_long = has_long or one.text:find("^%-%-?%w[%w%-]+") ~= nil end
			for _, one in ipairs(option.names) do
				-- "-n" beside "--max-count" is the same; alone it's all there is.
				if not (has_long and #one.text == 2) and one.text ~= "-" then
					local own = identifier(one.text)
					while taken[own] do own = own .. "_" end
					taken[own] = true
					local parameters, types, texts, places = {}, {}, {}, {}
					local optional = false
					for index, value in ipairs(one.values) do
						local parameter = index == 1 and "value" or "value_" .. index
						parameters[index] = parameter
						local of = type_of(value)
						if value.is_optional then optional = true end
						types[index] = optional and "Optional(" .. of .. ")" or of
						texts[index] = of == "Number" and "words.number(" .. parameter .. ")" or of == "Place" and parameter .. ".path" or (of == "String" and "words.text(" .. parameter .. ")" or parameter)
						if of == "Place" then places[#places + 1] = parameter end
					end
					local quoted_name = ("%q"):format(one.text)
					local suffix = ""
					if one.suffix then
						parameters[#parameters + 1], types[#types + 1] = "of", "Optional(String)"
						suffix = " .. (of and \":\" .. words.text(of) or \"\")"
					end
					local whole, first = nil, texts[1] --: is(whole, Optional(String))
					if not first then whole = "return made({ " .. quoted_name .. suffix .. " }, {})"
					else
						local given = "{ " .. table.concat(places, ", ") .. " }"
						local list
						if one.how == "next" then list = quoted_name .. suffix .. ", " .. table.concat(texts, ", ")
						else list = ("%q"):format(one.text .. (one.how == "equals" and "=" or "")) .. " .. " .. table.concat(texts, ", ") end
						whole = "return made({ " .. list .. " }, " .. given .. ")"
						if optional then whole = "if value then " .. whole .. " end return made({ " .. quoted_name .. suffix .. " }, {})" end
						if optional and #texts > 1 then
							-- More than one, of which some may be missing: one text for all.
							parameters, types = { "values" }, { "List(String)" }
							whole = "local list = { " .. quoted_name .. " } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {})"
						end
					end
					put(own, parameters, types, kind, whole)
				end
			end
		end
		add("\tM.", name, " = command")
		add("end")
	end
	add("")
	add("return M")
	add("")
	return table.concat(out, "\n")
end
