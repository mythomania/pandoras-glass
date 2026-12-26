-- What programs and the system wrote down about what they did.
--
--   Log:
--     find(conditions, told): as everywhere (docs/finding.md), the newest first
--     follow(follower): all that is written from now on. nil if it can only be looked at again
--   Entry: at_unix_seconds: with fractions, as exact as it's known. severity: nil if nobody says so. program_name, process_number: nil if nobody knows
--     fields: all else that is known about it, by the name that it has there. What is in fields differs from log to log: whoever needs one knows the log
--
--   log.properties_of(entry): "text", "written_at", "severity", "program_name", "process_number", and its fields as texts by their names
--   log.at_least(severity) -> the condition that it's at least that bad
-- For impls:
--   log.span(conditions) -> from, before: outside of these seconds nothing fits; nil: no limit
local property = require("finding.property")
local results = require("results")

--: local Running = results.Running
--: Severity = OneOf("debug", "information", "notice", "warning", "error", "critical")
--: Entry = { at_unix_seconds = Number, text = results.Content(String), severity = Optional(Severity), program_name = Optional(String), process_number = Optional(Number), fields = List(Field) }
--: Field = { name = String, content = results.Content(String) }
--: Log = { find = results.ReadOnly(Function({ List(property.Condition), results.Told(results.Part(Entry)) }, { Running })), follow = Optional(results.ReadOnly(Function({ results.Follower(Entry) }, { Running }))) }

local M = {}

-- The worst first.
M.SEVERITIES = { "critical", "error", "warning", "notice", "information", "debug" } --: is(M.SEVERITIES, List(Severity))

function M.at_least(severity)
	--: is(severity, Severity)
	local all = {}
	--: is(all, List(property.Condition))
	for i, one in ipairs(M.SEVERITIES) do
		all[i] = { is = "text is", name = "severity", text = one }
		if one == severity then break end
	end
	return { is = "any of", conditions = all }
end
--: is_function(M.at_least, { Severity }, { property.Condition })

function M.properties_of(entry)
	--: is(entry, Entry)
	local all = { { is = "text", name = property.names.text, text = entry.text }, { is = "time", name = "written_at", unix_seconds = entry.at_unix_seconds } }
	--: is(all, List(property.Property))
	local severity, name, number = entry.severity, entry.program_name, entry.process_number
	if severity then all[#all + 1] = { is = "text", name = "severity", text = severity } end
	if name then all[#all + 1] = { is = "text", name = "program_name", text = name } end
	if number then all[#all + 1] = { is = "number", name = "process_number", number = number } end
	for _, one in ipairs(entry.fields) do all[#all + 1] = { is = "text", name = one.name, text = one.content } end
	return all
end
--: is_function(M.properties_of, { Entry }, { List(property.Property) })

function M.span(conditions)
	--: is(conditions, List(property.Condition))
	local from, before = nil, nil
	--: is(from, Optional(Number)); is(before, Optional(Number))
	for _, one in ipairs(conditions) do
		if one.is == "time from before" then
			-- What is written there has no other time.
			if one.name == "written_at" then
				local its_from, its_before = one.from_unix_seconds, one.before_unix_seconds
				if its_from then from = math.max(from or its_from, its_from) end
				if its_before then before = math.min(before or its_before, its_before) end
			end
		else continue end
	end
	return from, before
end
--: is_function(M.span, { List(property.Condition) }, { Optional(Number), Optional(Number) })

return M
