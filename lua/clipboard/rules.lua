-- Which copies are remembered, and for how long: the user's settings for the clipboard history, as they are in the table clipboard_history of settings.toml.
--
--   rules.read(fields, first) -> Settings, or nil and what is wrong with them. What isn't there is as in `first`
--   rules.decide(settings) -> of(properties) -> the first Rule that matches, or nil. properties: rules.properties'
--   rules.leaves_out(settings, program) -> whether a rule says that nothing from this program is remembered, without any other condition
--   rules.properties({ types, origin, program, is_secret, is_encrypted, is_removable, hour }) -> properties for conditions
--
--   A rule is { when = { program = "firefox", secret = true }, remember = "on disk", days = 30 }. All parts of `when` have to match; an empty one matches everything.
--     Texts have to be equal, except for upper and lower case. A list means any of its values.
--     "program": the id of the program, such as "org.mozilla.firefox", where it's known or can be guessed (docs/clipboard.md). "origin": "this program" or "another program". "mime_type". "secret": marked as a password.
--     "encrypted_disk", "removable_disk": it's from a file on such a disk. "hour": 0 to 23
--   enabled: whether anything is remembered at all; the switch of the whole history
--   record_other_programs: whether copies made in other programs are remembered at all; the rules apply to them as well
--   excluded_programs: ids of programs of which nothing is remembered; they come before the rules
local by = require("finding.conditions_by")
local json = require("web.json")
local property = require("finding.property")
local values = require("web.values")

local M = {}

--: local Json = json.Json
--: Remember = OneOf("no", "until the program ends", "on disk")
--: Rule = { when = List(property.Condition), remember = Remember, days = Optional(Number) }
--: Settings = { is_on = Boolean, rules = List(Rule), other_programs = Boolean, most_format_bytes = Number, most_bytes = Number }
--: About = { types = List(String), origin = String, program = Optional(String), is_secret = Boolean, is_encrypted = Boolean, is_removable = Boolean, hour = Number }

M.THIS, M.ANOTHER = "this program", "another program"

local MIB = 2 ^ 20
local REMEMBER = { ["no"] = "no", ["until the program ends"] = "until the program ends", ["on disk"] = "on disk" } --: is(REMEMBER, Map(String, Remember))
local TEXTS, FLAGS = { program = true, origin = true, format = true }, { secret = true, encrypted = true, removable = true }
--: is(TEXTS, Set(String)); is(FLAGS, Set(String))

-- As history calls the properties of a copy.
local NAMES = { mime_type = "format", encrypted_disk = "encrypted", removable_disk = "removable" } --: is(NAMES, Map(String, String))

local function condition_of(said, value)
	--: is(said, String); is(value, Json)
	local name = NAMES[said] or said
	if name == said and (said == "format" or said == "encrypted" or said == "removable") then error("a rule can't depend on “" .. said .. "”", 0) end
	if type(value) == "table" and value.is == "list" then
		local all = {} --: is(all, List(property.Condition))
		for i, one in ipairs(value.items) do all[i] = condition_of(said, one) end
		return { is = "any of", conditions = all }
	end
	if TEXTS[name] and type(value) == "string" then return { is = "text is", name = name, text = value } end
	if FLAGS[name] and type(value) == "boolean" then return value and { is = "is so", name = name, is_so = true } or { is = "not", condition = { is = "is so", name = name, is_so = true } } end
	if name == "hour" and type(value) == "number" then return { is = "number from to", name = name, from = value, to = value } end
	error((TEXTS[name] or FLAGS[name] or name == "hour") and "“" .. said .. "” can't have this value" or "a rule can't depend on “" .. said .. "”", 0)
end
--: is_function(condition_of, { String, Json }, { property.Condition })

local function rule_of(value)
	--: is(value, Json)
	local f, when, names = values.fields(value), {}, {}
	--: is(when, List(property.Condition)); is(names, List(String))
	local conditions = f.when and values.fields(f.when) or {}
	for name in pairs(conditions) do names[#names + 1] = name end
	table.sort(names)
	for i, name in ipairs(names) do
		local value_of = conditions[name]
		if value_of ~= nil then when[i] = condition_of(name, value_of) end
	end
	local days, remember = f.days, REMEMBER[values.text(f.remember)]
	if days ~= nil and (type(days) ~= "number" or days <= 0) then error("“days” has to be a number above 0", 0) end
	if not remember then error("“remember” has to be “no”, “until the program ends” or “on disk”", 0) end
	return { when = when, remember = remember, days = type(days) == "number" and days or nil }
end
--: is_function(rule_of, { Json }, { Rule })

function M.read(f, first)
	--: is(f, Map(String, Json)); is(first, Settings)
	return attempt(function()
		local list, others, format, all, is_on = first.rules, f.record_other_programs, f.max_format_mebibytes, f.max_total_mebibytes, f.enabled
		if f.rules ~= nil then
			list = {}
			for i, one in ipairs(values.items(f.rules)) do list[i] = rule_of(one) end
		end
		if f.excluded_programs ~= nil then
			local both = {} --: is(both, List(Rule))
			for i, one in ipairs(values.items(f.excluded_programs)) do both[i] = { when = { condition_of("program", values.text(one)) }, remember = "no", days = nil } end
			for _, one in ipairs(list) do both[#both + 1] = one end
			list = both
		end
		local settings = { is_on = is_on == nil and first.is_on or is_on == true, rules = list, other_programs = others == nil and first.other_programs or others == true, most_format_bytes = type(format) == "number" and format * MIB or first.most_format_bytes,
			most_bytes = type(all) == "number" and all * MIB or first.most_bytes } --: is(settings, Settings)
		return settings
	end)
end
--: is_function(M.read, { Map(String, Json), Settings }, { Optional(Settings), Optional(String) })

function M.properties(about)
	--: is(about, About)
	local out = { { is = "text", name = "origin", text = about.origin }, { is = "number", name = "hour", number = about.hour } }
	--: is(out, List(property.Property))
	if about.program then out[#out + 1] = { is = "text", name = "program", text = about.program } end
	for _, one in ipairs(about.types) do out[#out + 1] = { is = "text", name = "format", text = one } end
	for name, is_so in pairs({ secret = about.is_secret, encrypted = about.is_encrypted, removable = about.is_removable }) do if is_so then out[#out + 1] = { is = "yes or no", name = name, is_so = true } end end
	return out
end
--: is_function(M.properties, { About }, { List(property.Property) })

function M.leaves_out(settings, program)
	--: is(settings, Settings); is(program, String)
	for _, one in ipairs(settings.rules) do
		local first = one.when[1]
		if #one.when == 1 and first and first.is == "text is" and first.name == "program" and first.text:lower() == program:lower() and one.remember == "no" then return true end
	end
	return false
end
--: is_function(M.leaves_out, { Settings, String }, { Boolean })

function M.decide(settings)
	--: is(settings, Settings)
	local rules = by.new() --: is(rules, by.Fitting(Number))
	for i, one in ipairs(settings.rules) do rules.add(one.when, i) end
	return function(properties)
		local first = math.huge
		for _, i in ipairs(rules.of(properties, nil)) do first = math.min(first, i) end
		return settings.rules[first]
	end
end
--: is_function(M.decide, { Settings }, { Function({ List(property.Property) }, { Optional(Rule) }) })

return M
