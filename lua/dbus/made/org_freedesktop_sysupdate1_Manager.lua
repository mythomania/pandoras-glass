-- org.freedesktop.sysupdate1.Manager, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.sysupdate1.Manager.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.sysupdate1.Manager"

--: Struct_sso = { item1 = String, item2 = String, item3 = String }
--: ListTargetsAnswer = { targets = List(Struct_sso) }
--: Struct_tsuo = { item1 = wire.Integer64, item2 = String, item3 = Number, item4 = String }
--: ListJobsAnswer = { jobs = List(Struct_tsuo) }
--: ListAppStreamAnswer = { urls = List(String) }
--: JobRemovedSignal = { id = wire.Integer64, path = String, status = Number }

local call = {}
local hear = {}
local reading = {}

function reading.SssoE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_sso)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s(), item3 = from:o() }
	--: is(struct, Struct_sso)
	return struct
end

function reading.aSssoE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_sso))
	local list = wire.items(from, 8, reading.SssoE)
	--: is(list, List(Struct_sso))
	return list
end

function reading.StsuoE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_tsuo)
	from:struct()
	local struct = { item1 = from:t(), item2 = from:s(), item3 = from:u(), item4 = from:o() }
	--: is(struct, Struct_tsuo)
	return struct
end

function reading.aStsuoE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_tsuo))
	local list = wire.items(from, 8, reading.StsuoE)
	--: is(list, List(Struct_tsuo))
	return list
end

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function call.ListTargets(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListTargetsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListTargets", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(sso)", function(from)
		--: is(from, wire.Reader)
		local all = { targets = reading.aSssoE(from) }
		--: is(all, ListTargetsAnswer)
		return all
	end, done)
end

function call.ListJobs(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListJobsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListJobs", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(tsuo)", function(from)
		--: is(from, wire.Reader)
		local all = { jobs = reading.aStsuoE(from) }
		--: is(all, ListJobsAnswer)
		return all
	end, done)
end

function call.ListAppStream(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListAppStreamAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListAppStream", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "as", function(from)
		--: is(from, wire.Reader)
		local all = { urls = reading.as(from) }
		--: is(all, ListAppStreamAnswer)
		return all
	end, done)
end

function hear.JobRemoved(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(JobRemovedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "JobRemoved", "toi", function(from)
		--: is(from, wire.Reader)
		local all = { id = from:t(), path = from:o(), status = from:i() }
		--: is(all, JobRemovedSignal)
		return all
	end, heard)
end

return { call = call, hear = hear, NAME = NAME }
