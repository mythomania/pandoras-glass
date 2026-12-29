-- The words that a command is called with. Order matters to many programs (ffmpeg, find, ImageMagick) and is harmless to the
-- others, so a call is a list, in which options and operands stand as they are to be given. Nothing passes a shell.
--
--   words.option(command, name, values, suffix) -> Argument, or nil and why not. command: commands.description's; name: "--max-count";
--     values: texts, numbers or places; suffix: "v" for -c:v
--   words.operand(value) -> Argument, or nil and why not
--   words.raw(text) -> Argument: any text as it is, also what no description knows of
--   words.call(program, words, arguments) -> Call, for a program (linux.commands). words: what stands first, such as { "log" }
--   words.text, words.number, words.place: what the code made by lua/commands/from_manuals/typed.lua is written with
local description = require("commands.description")
local places = require("commands.places")

--: local Place = places.Place
--: Given = OneOf(String, Number, Place)
--: Argument = { words = List(String), places = List(Place) }
--: Call = { program = String, words = List(String), places = List(Place) }

local M = {}

-- C's strings end at a zero byte, so a text with one would arrive shortened.
function M.text(value)
	--: is(value, String)
	if value:find("\0", 1, true) then error("a text for a command can't have a zero byte in it", 0) end
	return value
end

function M.number(value)
	--: is(value, Number)
	if value ~= value or value == math.huge or value == -math.huge then error("not a number that can be written", 0) end
	return value % 1 == 0 and value < 2 ^ 53 and value > -2 ^ 53 and ("%d"):format(value) or ("%.17g"):format(value)
end

-- An operand that begins with a dash would be taken for an option: "-rf" for a file of that name, or a branch somebody made.
function M.operand_text(value)
	--: is(value, String)
	if value:find("^[%-%+]") and value ~= "-" then error("as an operand, '" .. value .. "' would be taken for an option", 0) end
	return M.text(value)
end

local function written(value)
	--: is(value, Given)
	if type(value) == "string" then return M.text(value), nil end
	if type(value) == "number" then return M.number(value), nil end
	return value.path, value
end
--: is_function(written, { Given }, { String, Optional(Place) })

function M.raw(text)
	--: is(text, String)
	return { words = { M.text(text) }, places = {} }
end
--: is_function(M.raw, { String }, { Argument })

function M.operand(value)
	--: is(value, Given)
	if type(value) == "string" and value:find("^[%-%+]") and value ~= "-" then return nil, "'" .. value .. "' would be taken for an option" end
	local text, place = written(value)
	return { words = { text }, places = { place } }
end
--: is_function(M.operand, { Given }, { Optional(Argument), Optional(String) })

function M.option(command, name, values, suffix)
	--: is(command, description.Command)
	--: is(name, String)
	--: is(values, List(Given))
	--: is(suffix, Optional(String))
	local called = table.concat(command.words, " ")
	local _, found = description.find(command, name)
	if not found then return nil, called .. " has no option " .. name end
	if suffix and not found.suffix then return nil, name .. " has nothing after a colon" end
	local least = 0
	local takes_many = false
	for _, value in ipairs(found.values) do
		if not value.is_optional then least = least + 1 end
		if value.is_many then takes_many = true end
	end
	if #values < least or #values > #found.values and not (takes_many and found.how == "next") then
		return nil, name .. " takes " .. (least == #found.values and "" or least .. " to ") .. #found.values .. " values, not " .. #values
	end
	local words, given_places = { name .. (suffix and ":" .. M.text(suffix) or "") }, {} --: is(words, List(String)); is(given_places, List(Place))
	for index, given in ipairs(values) do
		local text, place = written(given)
		local value = found.values[index]
		if value and value.is_closed then
			local is_known = false
			for _, choice in ipairs(value.choices) do is_known = is_known or choice == text end
			if not is_known then return nil, name .. " takes one of " .. table.concat(value.choices, ", ") .. ", not " .. text end
		end
		if value and value.kind == "number" and not tonumber(text) then return nil, name .. " takes a number, not " .. text end
		if place then given_places[#given_places + 1] = place end
		local last = words[#words] or ""
		if index == 1 and found.how == "equals" then words[#words] = last .. "=" .. text
		elseif index == 1 and found.how == "joined" then words[#words] = last .. text
		else words[#words + 1] = text end
	end
	return { words = words, places = given_places }
end
--: is_function(M.option, { description.Command, String, List(Given), Optional(String) }, { Optional(Argument), Optional(String) })

function M.call(program, first, arguments)
	--: is(program, String)
	--: is(first, List(String))
	--: is(arguments, List(Argument))
	local words, given_places = {}, {} --: is(words, List(String)); is(given_places, List(Place))
	for _, word in ipairs(first) do words[#words + 1] = word end
	for _, argument in ipairs(arguments) do
		for _, word in ipairs(argument.words) do words[#words + 1] = word end
		for _, place in ipairs(argument.places) do given_places[#given_places + 1] = place end
	end
	return { program = program, words = words, places = given_places }
end
--: is_function(M.call, { String, List(String), List(Argument) }, { Call })

return M
