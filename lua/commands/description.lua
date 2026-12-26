-- What is known of a command, whoever said it: a manual page, its --help, a completion for a shell, or several of them.
--
-- A Command is one that can be called: `git`, and also `git log`, which has options of its own. Everything here is what a
-- source says. What it doesn't say isn't here, and `problems` has what was seen and not understood.

-- What a value is, as far as its name tells: "path" names a file or directory, "number" is one, and "text" is all that's left,
-- also where nothing is known.
--: ValueKind = OneOf("text", "path", "number")
-- choices: what it can be. is_closed: whether the source says that it can't be anything else
--: Value = { name = String, kind = ValueKind, choices = List(String), is_closed = Boolean, is_optional = Boolean, is_many = Boolean }
-- How the value of an option follows its name: as the next word, in the same word, or after "=".
--: How = OneOf("next", "joined", "equals")
-- One way to write an option. suffix: what may be added to the name, as in -c:v of `-c[:stream_specifier]`
--: Name = { text = String, how = How, values = List(Value), suffix = Optional(String) }
-- The names that are described together. They mostly mean the same, but not always (--color, --no-color), and a source doesn't say.
--: Option = { names = List(Name), text = String, section = String }
-- One way to call it. operands: what isn't an option, in this order. ends_options: "--" may stand before them
--: Form = { text = String, operands = List(Value), ends_options = Boolean }
-- What a command ended with means. code: as the source has it, "1" or ">0"
--: Status = { code = String, text = String }
-- Something with a name and an explanation: a command below this one, a variable, or a letter of a format such as %H
--: Named = { name = String, text = String }
--: Command = { words = List(String), summary = String, forms = List(Form), options = List(Option), commands = List(Named),
--:     statuses = List(Status), variables = List(Named), directives = List(Named), problems = List(String), sources = List(String) }

local M = {}

function M.new(words, source)
	--: is(words, List(String))
	--: is(source, String)
	return { words = words, summary = "", forms = {}, options = {}, commands = {}, statuses = {}, variables = {}, directives = {}, problems = {}, sources = { source } }
end
--: is_function(M.new, { List(String), String }, { Command })

local PATHS = {
	file = true, files = true, filename = true, filenames = true, path = true, paths = true, pathname = true, dir = true, directory = true, directories = true, folder = true,
	infile = true, outfile = true, dirname = true, ["dir-name"] = true, filepath = true, pathspec = false, logfile = true, configfile = true, socket = false, output_file = true,
} --: is(PATHS, Map(String, Boolean))
local NUMBERS = { n = true, num = true, number = true, int = true, integer = true, count = true, nr = true, uint = true, ["#"] = true }
--: is(NUMBERS, Set(String))

function M.kind(name)
	--: is(name, String)
	local last = name:lower():match("([%w#]+)[^%w#]*$") or ""
	if name:find("[|,:=/]") then return "text" end
	return PATHS[last] and "path" or NUMBERS[last] and "number" or "text"
end
--: is_function(M.kind, { String }, { ValueKind })

function M.value(name, is_optional)
	--: is(name, String)
	--: is(is_optional, Boolean)
	return { name = name, kind = M.kind(name), choices = {}, is_closed = false, is_optional = is_optional, is_many = false }
end
--: is_function(M.value, { String, Boolean }, { Value })

-- The option that has this name, and the name.
function M.find(command, text)
	--: is(command, Command)
	--: is(text, String)
	for _, option in ipairs(command.options) do
		for _, name in ipairs(option.names) do
			if name.text == text then return option, name end
		end
	end
	return nil, nil
end
--: is_function(M.find, { Command, String }, { Optional(Option), Optional(Name) })

-- Adds what another source says of the same command. Where both speak of the same name, the first one is kept, but for a value
-- that only the other knows of: a source leaves things out more often than it makes them up.
function M.named(list, name)
	--: is(list, List(Named))
	--: is(name, String)
	for _, item in ipairs(list) do
		if item.name == name then return item end
	end
	return nil
end
--: is_function(M.named, { List(Named), String }, { Optional(Named) })

function M.join(into, other)
	--: is(into, Command)
	--: is(other, Command)
	if into.summary == "" then into.summary = other.summary end
	if #into.forms == 0 then into.forms = other.forms end
	if #into.statuses == 0 then into.statuses = other.statuses end
	if #into.directives == 0 then into.directives = other.directives end
	for _, option in ipairs(other.options) do
		local missing = {} --: is(missing, List(Name))
		local known = nil --: is(known, Optional(Option))
		for _, name in ipairs(option.names) do
			local there, its = M.find(into, name.text)
			if there and its then
				known = known or there
				if #its.values == 0 and #name.values > 0 then
					its.values, its.how = name.values, name.how
				elseif #its.values == 1 and #name.values == 1 then
					local mine, theirs = its.values[1], name.values[1]
					if mine and theirs and #mine.choices == 0 then mine.choices, mine.is_closed = theirs.choices, theirs.is_closed end
					if mine and theirs and mine.kind == "text" and #mine.choices == 0 then mine.kind = theirs.kind end
				end
			else
				missing[#missing + 1] = name
			end
		end
		if known then
			for _, name in ipairs(missing) do known.names[#known.names + 1] = name end
			if known.text == "" then known.text = option.text end
		elseif #missing > 0 then
			into.options[#into.options + 1] = { names = missing, text = option.text, section = option.section }
		end
	end
	local function add(list, more)
		--: is(list, List(Named))
		--: is(more, List(Named))
		local known = {} --: is(known, Set(String))
		for _, item in ipairs(list) do known[item.name] = true end
		for _, item in ipairs(more) do
			if not known[item.name] then list[#list + 1] = item end
		end
	end
	add(into.commands, other.commands)
	add(into.variables, other.variables)
	for _, problem in ipairs(other.problems) do into.problems[#into.problems + 1] = problem end
	for _, source in ipairs(other.sources) do into.sources[#into.sources + 1] = source end
end

return M
