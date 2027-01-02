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
local property = require("search.property")
local results = require("results")

--: local Running = results.Operation
--: Severity = OneOf("debug", "information", "notice", "warning", "error", "critical")
--: Entry = { at_unix_seconds = Number, text = results.Content(String), severity = Optional(Severity), program_name = Optional(String), process_number = Optional(Number), fields = List(Field) }
--: Field = { name = String, content = results.Content(String) }
local Log = {} --: is_interface(Log)
function Log.find_entries(search_conditions, on_log_find_entries_result)
	--: is(search_conditions, List(property.Condition))
	--: is(on_log_find_entries_result, results.ResultCallback(results.ListPage(Entry)))
	--: returns(Running)
end
Log.follow = {} --: is_interface_field(Log.follow, Optional(Function({ results.EventListener(Entry) }, { Running })))

local M = {}

-- The worst first.
M.SEVERITIES = { "critical", "error", "warning", "notice", "information", "debug" } --: is(M.SEVERITIES, List(Severity))

function M.at_least(severity)
	--: is(severity, Severity)
	--: returns(property.Condition)
	local all = {}
	--: is(all, List(property.Condition))
	for i, one in ipairs(M.SEVERITIES) do
		all[i] = { discriminator = "text is", name = "severity", text = one }
		if one == severity then break end
	end
	return { discriminator = "any of", conditions = all }
end

function M.properties_of(entry)
	--: is(entry, Entry)
	--: returns(List(property.Property))
	local all = { { discriminator = "text", name = property.names.text, text = entry.text }, { discriminator = "time", name = "written_at", unix_seconds = entry.at_unix_seconds } }
	--: is(all, List(property.Property))
	local severity, name, number = entry.severity, entry.program_name, entry.process_number
	if severity then all[#all + 1] = { discriminator = "text", name = "severity", text = severity } end
	if name then all[#all + 1] = { discriminator = "text", name = "program_name", text = name } end
	if number then all[#all + 1] = { discriminator = "number", name = "process_number", number = number } end
	for _, one in ipairs(entry.fields) do all[#all + 1] = { discriminator = "text", name = one.name, text = one.content } end
	return all
end

function M.span(conditions)
	--: is(conditions, List(property.Condition))
	--: returns(Optional(Number), Optional(Number))
	local from, before = nil, nil
	--: is(from, Optional(Number)); is(before, Optional(Number))
	for _, one in ipairs(conditions) do
		if one.discriminator == "time from before" then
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

M.Log = Log
M.log_interface_function_effects = {
	[Log.find_entries] = { changes_nothing_observable = true },
	[Log.follow] = { changes_nothing_observable = true },
}
--: is(M.log_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
