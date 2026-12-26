-- What programs and the system wrote down about what they did.
--
--   Log:
--     find(query, told): what fits all of the query, the newest first
--     follow(follower): all that is written from now on. nil if it can only be looked at again
--   Query: each nil for any. least: at least that bad. words: a text that is in it as it is, capitals or not
--   Entry: at_unix_seconds: with fractions, as exact as it's known. severity: nil if nobody says so. program_name, process_number: nil if nobody knows
--     fields: all else that is known about it, by the name that it has there. What is in fields differs from log to log: whoever needs one knows the log
--
--   log.is_at_least(severity, least), log.fits(entry, query) -> whether it is
local results = require("results")

--: local Running = results.Running
--: Severity = OneOf("debug", "information", "notice", "warning", "error", "critical")
--: Entry = { at_unix_seconds = Number, text = results.Content(String), severity = Optional(Severity), program_name = Optional(String), process_number = Optional(Number), fields = List(Field) }
--: Field = { name = String, content = results.Content(String) }
--: Query = { from_unix_seconds = Optional(Number), to_unix_seconds = Optional(Number), least = Optional(Severity), program_name = Optional(String), words = Optional(String) }
--: Log = { find = results.ReadOnly(Function({ Query, results.Told(results.Part(Entry)) }, { Running })), follow = Optional(results.ReadOnly(Function({ results.Follower(Entry) }, { Running }))) }

local M = {}

local ORDER = { debug = 1, information = 2, notice = 3, warning = 4, error = 5, critical = 6 }
--: is(ORDER, Map(String, Number))

function M.is_at_least(severity, least)
	--: is(severity, Severity)
	--: is(least, Severity)
	return (ORDER[severity] or 0) >= (ORDER[least] or 0)
end
--: is_function(M.is_at_least, { Severity, Severity }, { Boolean })

function M.fits(entry, query)
	--: is(entry, Entry)
	--: is(query, Query)
	local from, to, least, name, words, severity = query.from_unix_seconds, query.to_unix_seconds, query.least, query.program_name, query.words, entry.severity
	if from and entry.at_unix_seconds < from or to and entry.at_unix_seconds > to then return false end
	if least and (not severity or not M.is_at_least(severity, least)) then return false end
	if name and entry.program_name ~= name then return false end
	return not words or entry.text:lower():find(words:lower(), 1, true) ~= nil
end
--: is_function(M.fits, { Entry, Query }, { Boolean })

return M
