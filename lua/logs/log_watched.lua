-- From lua/logs/log.lua. Made by tools/watched/write.lua: don't change it here.
local log = require("logs.log")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local Log_originals = weak_map() --: is(Log_originals, Map(log.Log, log.Log))

function kinds.Severity(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, log.Severity)
		return ('%q'):format(value)
	end, wrap = function(value)
		--: is(value, log.Severity)
		return value
	end, unwrap = function(value)
		--: is(value, log.Severity)
		return value
	end }
end
--: is_function(kinds.Severity, { Watcher }, { watching.Kind(log.Severity) })

function kinds.Entry(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, log.Entry)
		return "Entry { at_unix_seconds = " .. watching.number.describe(value.at_unix_seconds) .. ", text = " .. watching.text(watcher, "Entry.text").describe(value.text) .. ", severity = " .. watching.optional(kinds.Severity(watcher)).describe(value.severity) .. ", program_name = " .. watching.optional(watching.text(watcher, "Entry.program_name")).describe(value.program_name) .. ", process_number = " .. watching.optional(watching.number).describe(value.process_number) .. ", fields = " .. watching.list(kinds.Field(watcher)).describe(value.fields) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Entry, { Watcher }, { watching.Kind(log.Entry) })

function kinds.Field(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, log.Field)
		return "Field { name = " .. watching.text(watcher, "Field.name").describe(value.name) .. ", content = " .. watching.text(watcher, "Field.content").describe(value.content) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Field, { Watcher }, { watching.Kind(log.Field) })

function kinds.Query(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, log.Query)
		return "Query { from_unix_seconds = " .. watching.optional(watching.number).describe(value.from_unix_seconds) .. ", to_unix_seconds = " .. watching.optional(watching.number).describe(value.to_unix_seconds) .. ", least = " .. watching.optional(kinds.Severity(watcher)).describe(value.least) .. ", program_name = " .. watching.optional(watching.text(watcher, "Query.program_name")).describe(value.program_name) .. ", words = " .. watching.optional(watching.text(watcher, "Query.words")).describe(value.words) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Query, { Watcher }, { watching.Kind(log.Query) })

function kinds.Log(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Log"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, log.Log)
		return Log_originals[value] or value
	end, wrap = function(value)
		--: is(value, log.Log)
		local function on() return describe() end
		local wrapped = {
			find = watching.called_with(watcher, on, "find", value.find, kinds.Query(watcher), watching.part(watcher, on, "find's list_more", kinds.Entry(watcher))),
			follow = value.follow and watching.following(watcher, on, "follow", value.follow, kinds.Entry(watcher)) or nil,
		} --: is(wrapped, log.Log)
		Log_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Log, { Watcher }, { watching.Kind(log.Log) })

function M.Log(value, watcher)
	--: is(value, log.Log)
	--: is(watcher, Watcher)
	return kinds.Log(watcher).wrap(value)
end
--: is_function(M.Log, { log.Log, Watcher }, { log.Log })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
