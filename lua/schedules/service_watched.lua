-- From lua/schedules/service.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local service = require("schedules.service")
local results = require("results")
local watching = require("watching")

--: AtStart_find_whether = { does = "service.AtStart.find_whether", on = service.AtStart, result = Optional(results.Result(Boolean)) }
--: AtStart_change = { does = "service.AtStart.change", on = service.AtStart, given = Boolean, result = Optional(results.Result(results.NoValue)) }
--: Service_find_state = { does = "service.Service.find_state", on = service.Service, result = Optional(results.Result(service.ServiceState)) }
--: Service_start = { does = "service.Service.start", on = service.Service, result = Optional(results.Result(results.NoValue)) }
--: Service_stop = { does = "service.Service.stop", on = service.Service, result = Optional(results.Result(results.NoValue)) }
--: Service_restart = { does = "service.Service.restart", on = service.Service, result = Optional(results.Result(results.NoValue)) }
--: Service_follow = { does = "service.Service.follow", on = service.Service, heard = Optional(watching.SubscriptionEvent(service.ServiceState)) }
--: Services_list = { does = "service.Services.list", on = service.Services, result = Optional(results.Result(List(service.Service))) }
--: Call = OneOf(AtStart_find_whether, AtStart_change, Service_find_state, Service_start, Service_stop, Service_restart, Service_follow, Services_list)
--: Watcher = { began = watching.CallStartedCallback(Call) }
--: Visitor = { AtStart = Optional(Function({ service.AtStart }, {})), Service = Optional(Function({ service.Service }, {})), Services = Optional(Function({ service.Services }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local AtStart_originals = weak_map() --: is(AtStart_originals, Map(service.AtStart, service.AtStart))
local Service_originals = weak_map() --: is(Service_originals, Map(service.Service, service.Service))
local Services_originals = weak_map() --: is(Services_originals, Map(service.Services, service.Services))

function kinds.Phase(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(service.Phase, service.Phase))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Phase(value)
	--: is(value, service.Phase)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Counted(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(service.Counted, service.Counted))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Counted(value)
	--: is(value, service.Counted)
	--: returns(String)
	return watching.fields("Counted", watching.field("count", watching.number_text(value.count)))
end

function kinds.Uncounted(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(service.Uncounted, service.Uncounted))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Uncounted(_)
	--: is(_, service.Uncounted)
	--: returns(String)
	return "Uncounted"
end

function kinds.Failures(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(service.Failures, service.Failures))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Failures(value)
	--: is(value, service.Failures)
	--: returns(String)
		if value.discriminator == "counted" then return texts.Counted(value)
		else return texts.Uncounted(value) end
end

function kinds.ServiceState(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(service.ServiceState, service.ServiceState))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ServiceState(value)
	--: is(value, service.ServiceState)
	--: returns(String)
	return watching.fields("ServiceState", watching.field("is_now", texts.Phase(value.is_now)) .. watching.field("why", watching.optional_text(watching.quoted)(value.why)) .. watching.field("since_unix_seconds", watching.optional_text(watching.number_text)(value.since_unix_seconds)) .. watching.field("failures", texts.Failures(value.failures)))
end

function kinds.AtStart(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(service.AtStart, service.AtStart))
	local function unwrap(value)
		--: is(value, service.AtStart)
		--: returns(service.AtStart)
		return AtStart_originals[value] or value
	end
	local function wrap(value)
		--: is(value, service.AtStart)
		--: returns(service.AtStart)
		local own_find_whether = value.find_whether
		local own_change = value.change
		local kept = {} --: is(kept, List(service.AtStart))
		local function on() return kept[1] or value end
		local wrapped = {
			find_whether = watching.wrap_async_function(own_find_whether, watching.boolean, watcher.began, function(result)
				local call = { does = "service.AtStart.find_whether", on = on(), result = result } --: is(call, AtStart_find_whether)
				return call
			end),
			change = function(given, told)
			local given_noted = watching.boolean.create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_change(watching.boolean.unwrap(given), own_told) end, watching.no_value, watcher.began, function(result)
				local call = { does = "service.AtStart.change", on = on(), given = given_noted, result = result } --: is(call, AtStart_change)
				return call
			end)(told)
		end,
		} --: is(wrapped, service.AtStart)
		kept[1] = wrapped
		AtStart_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.AtStart(_)
	--: is(_, service.AtStart)
	--: returns(String)
	return "AtStart"
end
function walks.AtStart(value, visitor)
	--: is(value, service.AtStart)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.AtStart
	if take then take(value) end
end

function kinds.Service(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(service.Service, service.Service))
	local function unwrap(value)
		--: is(value, service.Service)
		--: returns(service.Service)
		return Service_originals[value] or value
	end
	local function wrap(value)
		--: is(value, service.Service)
		--: returns(service.Service)
		local own_find_state = value.find_state
		local own_start = value.start
		local own_stop = value.stop
		local own_restart = value.restart
		local own_follow = value.follow
		local kept = {} --: is(kept, List(service.Service))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			about = value.about,
			find_state = watching.wrap_async_function(own_find_state, kinds.ServiceState(watcher), watcher.began, function(result)
				local call = { does = "service.Service.find_state", on = on(), result = result } --: is(call, Service_find_state)
				return call
			end),
			start = watching.wrap_async_function(own_start, watching.no_value, watcher.began, function(result)
				local call = { does = "service.Service.start", on = on(), result = result } --: is(call, Service_start)
				return call
			end),
			stop = watching.wrap_async_function(own_stop, watching.no_value, watcher.began, function(result)
				local call = { does = "service.Service.stop", on = on(), result = result } --: is(call, Service_stop)
				return call
			end),
			restart = watching.wrap_async_function(own_restart, watching.no_value, watcher.began, function(result)
				local call = { does = "service.Service.restart", on = on(), result = result } --: is(call, Service_restart)
				return call
			end),
			at_start = watching.optional(kinds.AtStart(watcher)).wrap(value.at_start),
			follow = own_follow and watching.observe_subscription(own_follow, kinds.ServiceState(watcher), watcher.began, function(heard)
				local call = { does = "service.Service.follow", on = on(), heard = heard } --: is(call, Service_follow)
				return call
			end) or nil,
		} --: is(wrapped, service.Service)
		kept[1] = wrapped
		Service_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Service(value)
	--: is(value, service.Service)
	--: returns(String)
	return watching.fields("Service", watching.field("name", watching.quoted(value.name)) .. watching.field("about", watching.optional_text(watching.quoted)(value.about)) .. watching.field("at_start", watching.optional_text(texts.AtStart)(value.at_start)))
end
function walks.Service(value, visitor)
	--: is(value, service.Service)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Service
	if take then take(value) end
	watching.walk_optional(walks.AtStart)(value.at_start, visitor)
end

function kinds.Services(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(service.Services, service.Services))
	local function unwrap(value)
		--: is(value, service.Services)
		--: returns(service.Services)
		return Services_originals[value] or value
	end
	local function wrap(value)
		--: is(value, service.Services)
		--: returns(service.Services)
		local own_list = value.list
		local kept = {} --: is(kept, List(service.Services))
		local function on() return kept[1] or value end
		local wrapped = {
			list = watching.wrap_async_function(own_list, watching.list(kinds.Service(watcher)), watcher.began, function(result)
				local call = { does = "service.Services.list", on = on(), result = result } --: is(call, Services_list)
				return call
			end),
		} --: is(wrapped, service.Services)
		kept[1] = wrapped
		Services_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Services(_)
	--: is(_, service.Services)
	--: returns(String)
	return "Services"
end
function walks.Services(value, visitor)
	--: is(value, service.Services)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Services
	if take then take(value) end
end

function M.AtStart(value, watcher)
	--: is(value, service.AtStart)
	--: is(watcher, Watcher)
	--: returns(service.AtStart)
	return kinds.AtStart(watcher).wrap(value)
end

function M.Service(value, watcher)
	--: is(value, service.Service)
	--: is(watcher, Watcher)
	--: returns(service.Service)
	return kinds.Service(watcher).wrap(value)
end

function M.Services(value, watcher)
	--: is(value, service.Services)
	--: is(watcher, Watcher)
	--: returns(service.Services)
	return kinds.Services(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "service.AtStart.find_whether" then
		walks.AtStart(call.on, visitor)
	elseif call.does == "service.AtStart.change" then
		walks.AtStart(call.on, visitor)
	elseif call.does == "service.Service.find_state" then
		walks.Service(call.on, visitor)
	elseif call.does == "service.Service.start" then
		walks.Service(call.on, visitor)
	elseif call.does == "service.Service.stop" then
		walks.Service(call.on, visitor)
	elseif call.does == "service.Service.restart" then
		walks.Service(call.on, visitor)
	elseif call.does == "service.Service.follow" then
		walks.Service(call.on, visitor)
	else
		walks.Services(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Service))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "service.AtStart.find_whether" then
		return texts.AtStart(call.on) .. ": find_whether()" .. watching.result_text(watching.boolean_text)(call.result)
	elseif call.does == "service.AtStart.change" then
		return texts.AtStart(call.on) .. ": change(" .. watching.boolean_text(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "service.Service.find_state" then
		return texts.Service(call.on) .. ": find_state()" .. watching.result_text(texts.ServiceState)(call.result)
	elseif call.does == "service.Service.start" then
		return texts.Service(call.on) .. ": start()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "service.Service.stop" then
		return texts.Service(call.on) .. ": stop()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "service.Service.restart" then
		return texts.Service(call.on) .. ": restart()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "service.Service.follow" then
		return texts.Service(call.on) .. ": follow()" .. watching.heard_text(texts.ServiceState)(call.heard)
	else
		return texts.Services(call.on) .. ": list()" .. watching.result_text(watching.list_text(texts.Service))(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
