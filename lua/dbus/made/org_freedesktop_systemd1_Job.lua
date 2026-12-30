-- org.freedesktop.systemd1.Job, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.systemd1.Job.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.systemd1.Job"

--: Struct_usssoo = { item1 = Number, item2 = String, item3 = String, item4 = String, item5 = String, item6 = String }
--: GetAfterAnswer = { jobs = List(Struct_usssoo) }
--: GetBeforeAnswer = { jobs = List(Struct_usssoo) }
--: Struct_so = { item1 = String, item2 = String }
--: Struct_ss = { item1 = String, item2 = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Id = Optional(Number),
--:     Unit = Optional(Struct_so),
--:     JobType = Optional(String),
--:     State = Optional(String),
--:     ActivationDetails = Optional(List(Struct_ss)) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}

function reading.SusssooE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_usssoo)
	from:struct()
	local struct = { item1 = from:u(), item2 = from:s(), item3 = from:s(), item4 = from:s(), item5 = from:o(), item6 = from:o() }
	--: is(struct, Struct_usssoo)
	return struct
end

function reading.aSusssooE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_usssoo))
	local list = wire.items(from, 8, reading.SusssooE)
	--: is(list, List(Struct_usssoo))
	return list
end

function reading.SsoE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_so)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:o() }
	--: is(struct, Struct_so)
	return struct
end

function reading.SssE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ss)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s() }
	--: is(struct, Struct_ss)
	return struct
end

function reading.aSssE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_ss))
	local list = wire.items(from, 8, reading.SssE)
	--: is(list, List(Struct_ss))
	return list
end

function call.Cancel(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Cancel", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.GetAfter(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetAfterAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetAfter", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(usssoo)", function(from)
		--: is(from, wire.Reader)
		local all = { jobs = reading.aSusssooE(from) }
		--: is(all, GetAfterAnswer)
		return all
	end, done)
end

function call.GetBefore(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetBeforeAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetBefore", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(usssoo)", function(from)
		--: is(from, wire.Reader)
		local all = { jobs = reading.aSusssooE(from) }
		--: is(all, GetBeforeAnswer)
		return all
	end, done)
end

function read.Id(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Id", "u", calls.readers.u, options, done)
end

function read.Unit(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_so), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Unit", "(so)", reading.SsoE, options, done)
end

function read.JobType(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "JobType", "s", calls.readers.s, options, done)
end

function read.State(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "State", "s", calls.readers.s, options, done)
end

function read.ActivationDetails(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_ss)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ActivationDetails", "a(ss)", reading.aSssE, options, done)
end

local ROWS = {
	["Id"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Id = from:u()
	end },
	["Unit"] = { signature = "(so)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Unit = reading.SsoE(from)
	end },
	["JobType"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.JobType = from:s()
	end },
	["State"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.State = from:s()
	end },
	["ActivationDetails"] = { signature = "a(ss)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ActivationDetails = reading.aSssE(from)
	end },
}
--: is(ROWS, Map(String, Row))

local function read_onto(old, from)
	--: is(old, Properties)
	--: is(from, wire.Reader)
	--: returns(Properties)
	local all = {}
	--: is(all, Properties)
	calls.each_property(from, function(name, signature)
		local row = ROWS[name]
		if not row or row.signature ~= signature then return false end
		row.read(from, all)
		return true
	end)
	return {
		Id = calls.newer(all.Id, old.Id),
		Unit = calls.newer(all.Unit, old.Unit),
		JobType = calls.newer(all.JobType, old.JobType),
		State = calls.newer(all.State, old.State),
		ActivationDetails = calls.newer(all.ActivationDetails, old.ActivationDetails)
	}
end

-- All of its properties, now and whenever some change (dbus.mirrored_objects).
local function follow(object, options, tell)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(tell, Function({ Optional(Properties), Optional(problems.Problem) }, {}))
	--: returns(live.MirrorSubscription)
	local none = {}
	--: is(none, Properties)
	return live.mirror_typed_properties(object, NAME, options, none, read_onto, tell)
end

return { call = call, read = read, NAME = NAME, follow = follow }
