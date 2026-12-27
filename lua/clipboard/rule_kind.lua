-- One rule of the clipboard history as the settings have it (clipboard.rules says what is in it), apart from what applies it, so that the settings can also be read in a page.
--
--   rule_kind.KIND: a rule, for data.declared. rule_kind.USUAL: the rules that count if nobody has written any. rule_kind.condition_of(name, value) -> the condition that this field of `when` means
local declared = require("data.declared")
local json = require("web.json")
local types = require("net.types")
local property = require("finding.property")
local values = require("web.values")

local M = {}

--: local Json = json.Json
--: Remember = OneOf("no", "until the program ends", "on disk")
-- said: as it's written.
--: Rule = { when = List(property.Condition), remember = Remember, days = Optional(Number), said = Json }

M.THIS, M.ANOTHER = "this program", "another program"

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
M.condition_of = condition_of

local function rule_of(value)
	--: is(value, Json)
	local f, when, names = values.fields(value), {}, {}
	--: is(when, List(property.Condition)); is(names, List(String))
	local conditions = f.when and values.fields(f.when) or {}
	for name in pairs(conditions) do names[#names + 1] = name end
	table.sort(names)
	for _, name in ipairs(names) do
		local value_of = conditions[name]
		if value_of ~= nil then when[#when + 1] = condition_of(name, value_of) end
	end
	local days, remember = f.days, REMEMBER[values.text(f.remember)]
	if days ~= nil and (type(days) ~= "number" or days <= 0) then error("“days” has to be a number above 0", 0) end
	if not remember then error("“remember” has to be “no”, “until the program ends” or “on disk”", 0) end
	return { when = when, remember = remember, days = type(days) == "number" and days or nil, said = value }
end
--: is_function(rule_of, { Json }, { Rule })

local function field(name, type_, about)
	--: is(name, String); is(type_, types.Type); is(about, Optional(String))
	return { name = name, type = type_, is_required = false, about = about }
end
--: is_function(field, { String, types.Type, Optional(String) }, { types.Field })
local function either_list(one)
	--: is(one, types.Type)
	return { is = "either", types = { one, { is = "list", of = one } } }
end
--: is_function(either_list, { types.Type }, { types.Type })
local TEXT, SWITCH = { is = "text" }, { is = "boolean" } --: is(TEXT, types.Type); is(SWITCH, types.Type)
M.KIND = { type = { is = "record", fields = {
	field("when", { is = "record", fields = {
		field("program", either_list(TEXT), "ID of the program."),
		field("origin", either_list({ is = "text", choices = { M.THIS, M.ANOTHER } }), nil),
		field("mime_type", either_list(TEXT), "MIME type of what was copied, such as image/png."),
		field("secret", SWITCH, "Marked as a password."),
		field("encrypted_disk", SWITCH, "It's a file on an encrypted disk."),
		field("removable_disk", SWITCH, "It's a file on a removable disk."),
		field("hour", either_list({ is = "number", is_whole = true, least = 0, most = 23 }), "Hour of the day."),
	} }, "All of it has to match. Empty: everything matches."),
	{ name = "remember", type = { is = "text", choices = { "no", "until the program ends", "on disk" } }, is_required = true, about = nil },
	field("days", { is = "number", is_whole = false, least = 0, most = 36500 }, "How long it's remembered. Not set: until there is too much."),
} }, read = function(value, wrong)
	local rule, why = attempt(function() return rule_of(value) end)
	if not rule then wrong("can't be used: " .. tostring(why)) end
	return rule
end, write = function(rule) return rule.said end } --: is(M.KIND, declared.Kind(Rule))

local usual = {} --: is(usual, List(Rule))
for _, one in ipairs(values.items(json.read_any([[
[
	{ "when": { "secret": true }, "remember": "no" },
	{ "when": { "origin": "this program", "encrypted_disk": true }, "remember": "until the program ends" },
	{ "when": { "origin": "this program", "removable_disk": true }, "remember": "until the program ends" },
	{ "when": {}, "remember": "on disk", "days": 30 }
]
]]))) do usual[#usual + 1] = rule_of(one) end
M.USUAL = usual

return M
