-- One rule of the clipboard history as the settings have it (clipboard.rules says what is in it), apart from what applies it, so that the settings can also be read in a page.
--
--   rule_kind.KIND: a rule, for data.declared. rule_kind.USUAL: the rules that count if nobody has written any. rule_kind.condition_of(name, value) -> the condition that this field of `when` means
local declared = require("data.declared")
local json = require("web.json")
local types = require("net.service_types")
local property = require("search.property")
local values = require("web.json_validation")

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
	--: returns(property.Condition)
	local name = NAMES[said] or said
	if name == said and (said == "format" or said == "encrypted" or said == "removable") then error("a rule can't depend on “" .. said .. "”", 0) end
	if type(value) == "table" and value.discriminator == "list" then
		local all = {} --: is(all, List(property.Condition))
		for i, one in ipairs(value.items) do all[i] = condition_of(said, one) end
		return { discriminator = "any of", conditions = all }
	end
	if TEXTS[name] and type(value) == "string" then return { discriminator = "text is", name = name, text = value } end
	if FLAGS[name] and type(value) == "boolean" then return value and { discriminator = "is so", name = name, is_true = true } or { discriminator = "not", condition = { discriminator = "is so", name = name, is_true = true } } end
	if name == "hour" and type(value) == "number" then return { discriminator = "number from to", name = name, min_number = value, max_number = value } end
	error((TEXTS[name] or FLAGS[name] or name == "hour") and "“" .. said .. "” can't have this value" or "a rule can't depend on “" .. said .. "”", 0)
end
M.condition_of = condition_of

local function rule_of(value)
	--: is(value, Json)
	--: returns(Rule)
	local f, when, names = values.expect_fields(value), {}, {}
	--: is(when, List(property.Condition)); is(names, List(String))
	local conditions = f.when and values.expect_fields(f.when) or {}
	for name in pairs(conditions) do names[#names + 1] = name end
	table.sort(names)
	for _, name in ipairs(names) do
		local value_of = conditions[name]
		if value_of ~= nil then when[#when + 1] = condition_of(name, value_of) end
	end
	local days, remember = f.days, REMEMBER[values.expect_text(f.remember)]
	if days ~= nil and (type(days) ~= "number" or days <= 0) then error("“days” has to be a number above 0", 0) end
	if not remember then error("“remember” has to be “no”, “until the program ends” or “on disk”", 0) end
	return { when = when, remember = remember, days = type(days) == "number" and days or nil, said = value }
end

local function field(name, type_, about)
	--: is(name, String); is(type_, types.DataType); is(about, Optional(String))
	--: returns(types.Field)
	return { name = name, data_type = type_, is_required = false, description = about }
end
local function either_list(one)
	--: is(one, types.DataType)
	--: returns(types.DataType)
	return { discriminator = "any_of", member_types = { one, { discriminator = "list", element_type = one } } }
end
local TEXT, SWITCH = { discriminator = "text" }, { discriminator = "boolean" } --: is(TEXT, types.DataType); is(SWITCH, types.DataType)
M.KIND = { data_type = { discriminator = "record", fields = {
	field("when", { discriminator = "record", fields = {
		field("program", either_list(TEXT), "App ID."),
		field("origin", either_list({ discriminator = "text", choices = { M.THIS, M.ANOTHER } }), nil),
		field("mime_type", either_list(TEXT), "MIME type, e.g. image/png."),
		field("secret", SWITCH, "Marked as a password."),
		field("encrypted_disk", SWITCH, "File on an encrypted disk."),
		field("removable_disk", SWITCH, "File on a removable disk."),
		field("hour", either_list({ discriminator = "number", is_integer = true, min_value = 0, max_value = 23 }), "Hour of the day."),
	} }, "All conditions must match. Empty: matches everything."),
	{ name = "remember", data_type = { discriminator = "text", choices = { "no", "until the program ends", "on disk" } }, is_required = true, description = nil },
	field("days", { discriminator = "number", is_integer = false, min_value = 0, max_value = 36500 }, "Days it's kept. Default: until the history exceeds its size limit."),
} }, read = function(value, wrong)
	local worked, rule_or_why = pcall(function() return rule_of(value) end)
	if not worked then
		wrong("can't be used: " .. rule_or_why)
		return nil
	end
	return rule_or_why
end, write = function(rule) return rule.said end } --: is(M.KIND, declared.ValueType(Rule))

local usual = {} --: is(usual, List(Rule))
for _, one in ipairs(values.expect_items(json.parse_surrogateescape([[
[
	{ "when": { "secret": true }, "remember": "no" },
	{ "when": { "origin": "this program", "encrypted_disk": true }, "remember": "until the program ends" },
	{ "when": { "origin": "this program", "removable_disk": true }, "remember": "until the program ends" },
	{ "when": {}, "remember": "on disk", "days": 30 }
]
]]))) do usual[#usual + 1] = rule_of(one) end
M.USUAL = usual

return M
