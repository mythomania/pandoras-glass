-- org.freedesktop.sysupdate1.Manager, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.freedesktop.sysupdate1.Manager.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.problems")
local services = require("dbus.service")
local wire = require("dbus.wire")

local NAME = "org.freedesktop.sysupdate1.Manager"

--: Struct_sso = { item1 = String, item2 = String, item3 = String }
--: ListTargetsAnswer = { targets = List(Struct_sso) }
--: Struct_tsuo = { item1 = wire.Whole, item2 = String, item3 = Number, item4 = String }
--: ListJobsAnswer = { jobs = List(Struct_tsuo) }
--: ListAppStreamAnswer = { urls = List(String) }
--: JobRemovedSignal = { id = wire.Whole, path = String, status = Number }

local call = {}
local hear = {}
local reading = {}

function reading.SssoE(from)
	--: is(from, wire.Reader)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s(), item3 = from:o() }
	--: is(struct, Struct_sso)
	return struct
end
--: is_function(reading.SssoE, { wire.Reader }, { Struct_sso })

function reading.aSssoE(from)
	--: is(from, wire.Reader)
	local list = wire.items(from, 8, reading.SssoE)
	--: is(list, List(Struct_sso))
	return list
end
--: is_function(reading.aSssoE, { wire.Reader }, { List(Struct_sso) })

function reading.StsuoE(from)
	--: is(from, wire.Reader)
	from:struct()
	local struct = { item1 = from:t(), item2 = from:s(), item3 = from:u(), item4 = from:o() }
	--: is(struct, Struct_tsuo)
	return struct
end
--: is_function(reading.StsuoE, { wire.Reader }, { Struct_tsuo })

function reading.aStsuoE(from)
	--: is(from, wire.Reader)
	local list = wire.items(from, 8, reading.StsuoE)
	--: is(list, List(Struct_tsuo))
	return list
end
--: is_function(reading.aStsuoE, { wire.Reader }, { List(Struct_tsuo) })

function reading.as(from)
	--: is(from, wire.Reader)
	local list = wire.items(from, 4, calls.reading.s)
	--: is(list, List(String))
	return list
end
--: is_function(reading.as, { wire.Reader }, { List(String) })

function call.ListTargets(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(ListTargetsAnswer), Optional(problems.Problem) }, {}))
	return calls.call(object, { interface = NAME, member = "ListTargets", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(sso)", function(from)
		--: is(from, wire.Reader)
		local all = { targets = reading.aSssoE(from) }
		--: is(all, ListTargetsAnswer)
		return all
	end, done)
end

function call.ListJobs(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(ListJobsAnswer), Optional(problems.Problem) }, {}))
	return calls.call(object, { interface = NAME, member = "ListJobs", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(tsuo)", function(from)
		--: is(from, wire.Reader)
		local all = { jobs = reading.aStsuoE(from) }
		--: is(all, ListJobsAnswer)
		return all
	end, done)
end

function call.ListAppStream(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(ListAppStreamAnswer), Optional(problems.Problem) }, {}))
	return calls.call(object, { interface = NAME, member = "ListAppStream", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "as", function(from)
		--: is(from, wire.Reader)
		local all = { urls = reading.as(from) }
		--: is(all, ListAppStreamAnswer)
		return all
	end, done)
end

function hear.JobRemoved(object, heard)
	--: is(object, services.Object)
	--: is(heard, Function({ Optional(JobRemovedSignal), Optional(problems.Problem) }, {}))
	return calls.hear(object, NAME, "JobRemoved", "toi", function(from)
		--: is(from, wire.Reader)
		local all = { id = from:t(), path = from:o(), status = from:i() }
		--: is(all, JobRemovedSignal)
		return all
	end, heard)
end

return { call = call, hear = hear, NAME = NAME }
