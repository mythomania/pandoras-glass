-- Rules for what may be loaded from the web by itself (docs/web_access.md): conditions of the search (search.property) on the properties of a request.
--
--   web_rules.ALLOWED, web_rules.BLOCKED: a list of rules, for data.declared, read with read_rules or read_blocks
--   A Rule maps names of the properties of a request to the text that one of them has to be; {} matches everything
--   web_rules.read_rules(value, wrong), web_rules.rules_json(rules): as JSON
--   web_rules.read_blocks(value, wrong): the same for rules that forbid something: if there's a mistake in them, they forbid everything until it's corrected, as nobody knows what else was meant
local declared = require("data.declared")
local json = require("web.json")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: Rule = Map(String, String)
--: Settings = { allow = List(Rule), block = List(Rule) }
--: Kind = OneOf("picture", "schema")

-- What a rule can be about.
local NAMES = { scheme = true, host = true, domain = true, path = true, kind = true } --: is(NAMES, Set(String))

-- Rules as JSON. wrong(why) hears of each part that isn't one, and that rule is left out: with fewer conditions it would match more.
local function read_rules(value, wrong)
	--: is(value, Optional(Json)); is(wrong, Function({ String }, {}))
	--: returns(List(Rule))
	local out = {} --: is(out, List(Rule))
	if value == nil then return out end
	if type(value) ~= "table" or value.discriminator ~= "list" then
		wrong("it must be a list")
		return out
	end
	for _, one in ipairs(value.items) do
		if type(one) ~= "table" or one.discriminator ~= "object" then
			wrong("each entry must be an object, such as {} or { \"domain\": \"example.org\" }")
			continue
		end
		local rule, is_fine = {}, true --: is(rule, Rule)
		for name, text in pairs(one.fields) do
			if NAMES[name] and type(text) == "string" then rule[name] = text else
				is_fine = false
				wrong(("“%s” must be one of scheme, host, domain, path and kind, with a text"):format(name))
			end
		end
		if is_fine then out[#out + 1] = rule end
	end
	return out
end
M.read_rules = read_rules
function M.read_blocks(value, wrong)
	--: is(value, Optional(Json)); is(wrong, Function({ String }, {}))
	--: returns(List(Rule))
	local is_wrong = false
	local out = read_rules(value, function(why)
		is_wrong = true
		wrong("everything is blocked until this is fixed: " .. why)
	end)
	if is_wrong then out[#out + 1] = {} end
	return out
end
function M.rules_json(rules)
	--: is(rules, List(Rule))
	--: returns(Json)
	local items = {} --: is(items, List(Json))
	for i, rule in ipairs(rules) do
		local fields = {} --: is(fields, Map(String, Json))
		for name, text in pairs(rule) do fields[name] = text end
		items[i] = { discriminator = "object", fields = fields }
	end
	local out = { discriminator = "list", items = items } --: is(out, Json)
	return out
end

local function condition(name, type_, about)
	--: is(name, String); is(type_, types.DataType); is(about, String)
	--: returns(types.Field)
	return { name = name, data_type = type_, is_required = false, description = about }
end
local TEXT = { discriminator = "text" } --: is(TEXT, types.DataType)
local RULES = { discriminator = "list", element_type = { discriminator = "record", fields = {
	condition("scheme", { discriminator = "text", choices = { "https", "http" } }, "https: only encrypted."),
	condition("host", TEXT, "One host, such as img.example.org."),
	condition("domain", TEXT, "A domain with all hosts below it, such as example.org."),
	condition("path", TEXT, "A path prefix of whole segments, such as /badges."),
	condition("kind", { discriminator = "text", choices = { "picture", "schema" } }, "What is loaded."),
} } } --: is(RULES, types.DataType)
local function told(wrong)
	--: is(wrong, Function({ String }, {}))
	--: returns(Function({ String }, {}))
	return function(why) wrong("can't be used: " .. why) end
end
M.ALLOWED = { data_type = RULES, read = function(value, wrong) return read_rules(value, told(wrong)) end, write = M.rules_json } --: is(M.ALLOWED, declared.ValueType(List(Rule)))
local read_blocks = M.read_blocks
M.BLOCKED = { data_type = RULES, read = function(value, wrong) return read_blocks(value, told(wrong)) end, write = M.rules_json } --: is(M.BLOCKED, declared.ValueType(List(Rule)))

return M
