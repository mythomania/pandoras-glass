-- From lua/schedules/service.lua. Made by tools/watched/write.lua: don't change it here.
local service = require("schedules.service")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local AtStart_originals = weak_map() --: is(AtStart_originals, Map(service.AtStart, service.AtStart))
local Service_originals = weak_map() --: is(Service_originals, Map(service.Service, service.Service))
local Services_originals = weak_map() --: is(Services_originals, Map(service.Services, service.Services))

function kinds.Phase(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, service.Phase)
		return ('%q'):format(value)
	end, wrap = function(value)
		--: is(value, service.Phase)
		return value
	end, unwrap = function(value)
		--: is(value, service.Phase)
		return value
	end }
end
--: is_function(kinds.Phase, { Watcher }, { watching.Kind(service.Phase) })

function kinds.Counted(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, service.Counted)
		return "Counted { count = " .. watching.number.describe(value.count) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Counted, { Watcher }, { watching.Kind(service.Counted) })

function kinds.Uncounted(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Uncounted"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Uncounted, { Watcher }, { watching.Kind(service.Uncounted) })

function kinds.Failures(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, service.Failures)
		if value.is == "counted" then return kinds.Counted(watcher).describe(value)
		else return kinds.Uncounted(watcher).describe(value) end
	end, wrap = function(value)
		--: is(value, service.Failures)
		if value.is == "counted" then return kinds.Counted(watcher).wrap(value)
		else return kinds.Uncounted(watcher).wrap(value) end
	end, unwrap = function(value)
		--: is(value, service.Failures)
		if value.is == "counted" then return kinds.Counted(watcher).unwrap(value)
		else return kinds.Uncounted(watcher).unwrap(value) end
	end }
end
--: is_function(kinds.Failures, { Watcher }, { watching.Kind(service.Failures) })

function kinds.ServiceState(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, service.ServiceState)
		return "ServiceState { is_now = " .. kinds.Phase(watcher).describe(value.is_now) .. ", why = " .. watching.optional(watching.text(watcher, "ServiceState.why")).describe(value.why) .. ", since_unix_seconds = " .. watching.optional(watching.number).describe(value.since_unix_seconds) .. ", failures = " .. kinds.Failures(watcher).describe(value.failures) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.ServiceState, { Watcher }, { watching.Kind(service.ServiceState) })

function kinds.AtStart(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "AtStart"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, service.AtStart)
		return AtStart_originals[value] or value
	end, wrap = function(value)
		--: is(value, service.AtStart)
		local function on() return describe() end
		local wrapped = {
			find_whether = watching.called(watcher, on, "find_whether", value.find_whether, watching.boolean),
			change = watching.called_with(watcher, on, "change", value.change, watching.boolean, watching.nothing),
		} --: is(wrapped, service.AtStart)
		AtStart_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.AtStart, { Watcher }, { watching.Kind(service.AtStart) })

function kinds.Service(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, service.Service)
		return "Service { name = " .. watching.text(watcher, "Service.name").describe(value.name) .. ", about = " .. watching.optional(watching.text(watcher, "Service.about")).describe(value.about) .. ", at_start = " .. watching.optional(kinds.AtStart(watcher)).describe(value.at_start) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, service.Service)
		return Service_originals[value] or value
	end, wrap = function(value)
		--: is(value, service.Service)
		local function on() return describe(value) end
		local wrapped = {
			name = value.name,
			about = value.about,
			find_state = watching.called(watcher, on, "find_state", value.find_state, kinds.ServiceState(watcher)),
			start = watching.called(watcher, on, "start", value.start, watching.nothing),
			stop = watching.called(watcher, on, "stop", value.stop, watching.nothing),
			restart = watching.called(watcher, on, "restart", value.restart, watching.nothing),
			at_start = watching.optional(kinds.AtStart(watcher)).wrap(value.at_start),
			follow = value.follow and watching.following(watcher, on, "follow", value.follow, kinds.ServiceState(watcher)) or nil,
		} --: is(wrapped, service.Service)
		Service_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Service, { Watcher }, { watching.Kind(service.Service) })

function kinds.Services(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Services"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, service.Services)
		return Services_originals[value] or value
	end, wrap = function(value)
		--: is(value, service.Services)
		local function on() return describe() end
		local wrapped = {
			list = watching.called(watcher, on, "list", value.list, watching.list(kinds.Service(watcher))),
		} --: is(wrapped, service.Services)
		Services_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Services, { Watcher }, { watching.Kind(service.Services) })

function M.Services(value, watcher)
	--: is(value, service.Services)
	--: is(watcher, Watcher)
	return kinds.Services(watcher).wrap(value)
end
--: is_function(M.Services, { service.Services, Watcher }, { service.Services })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
