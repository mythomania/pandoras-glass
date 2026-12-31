-- Which copies are remembered, and for how long: the user's settings for the clipboard history, as they are in the table clipboard_history of settings.toml.
--
--   rules.of(history) -> Settings, from the table's values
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
local by = require("search.condition_matching")
local declared = require("data.declared")
local property = require("search.property")
local rule_kind = require("clipboard.rule_kind")

local M = {}

--: local Rule = rule_kind.Rule
--: History = { enabled = declared.Setting(Boolean), record_other_programs = declared.Setting(Boolean), excluded_programs = declared.Setting(List(String)), max_format_mebibytes = declared.Setting(Number), max_total_mebibytes = declared.Setting(Number), rules = declared.Setting(List(Rule)) }
--: Settings = { is_enabled = Boolean, rules = List(Rule), other_programs = Boolean, most_format_bytes = Number, most_bytes = Number }
--: About = { types = List(String), origin = String, program = Optional(String), is_secret = Boolean, is_encrypted = Boolean, is_removable = Boolean, hour = Number }

M.THIS, M.ANOTHER = rule_kind.THIS, rule_kind.ANOTHER

local MIB = 2 ^ 20

function M.settings_from_config(history)
	--: is(history, History)
	--: returns(Settings)
	local rules = {} --: is(rules, List(Rule))
	for i, one in ipairs(history.excluded_programs.value) do rules[i] = { when = { rule_kind.condition_of("program", one) }, remember = "no", days = nil, said = one } end
	for _, one in ipairs(history.rules.value) do rules[#rules + 1] = one end
	return { is_enabled = history.enabled.value, rules = rules, other_programs = history.record_other_programs.value, most_format_bytes = history.max_format_mebibytes.value * MIB, most_bytes = history.max_total_mebibytes.value * MIB }
end

function M.properties(about)
	--: is(about, About)
	--: returns(List(property.Property))
	local out = { { discriminator = "text", name = "origin", text = about.origin }, { discriminator = "number", name = "hour", number = about.hour } }
	--: is(out, List(property.Property))
	if about.program then out[#out + 1] = { discriminator = "text", name = "program", text = about.program } end
	for _, one in ipairs(about.types) do out[#out + 1] = { discriminator = "text", name = "format", text = one } end
	for name, is_so in pairs({ secret = about.is_secret, encrypted = about.is_encrypted, removable = about.is_removable }) do if is_so then out[#out + 1] = { discriminator = "yes or no", name = name, is_true = true } end end
	return out
end

function M.leaves_out(settings, program)
	--: is(settings, Settings); is(program, String)
	--: returns(Boolean)
	for _, one in ipairs(settings.rules) do
		local first = one.when[1]
		if #one.when == 1 and first and first.discriminator == "text is" and first.name == "program" and first.text:lower() == program:lower() and one.remember == "no" then return true end
	end
	return false
end

function M.decide(settings)
	--: is(settings, Settings)
	--: returns(Function({ List(property.Property) }, { Optional(Rule) }))
	local rules = by.create_condition_matcher() --: is(rules, by.ConditionMatcher(Number))
	for i, one in ipairs(settings.rules) do rules.add_conditions(one.when, i) end
	return function(properties)
		local first = math.huge
		for _, i in ipairs(rules.find_matches(properties, nil)) do first = math.min(first, i) end
		return settings.rules[first]
	end
end

return M
