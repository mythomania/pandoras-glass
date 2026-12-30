-- org.freedesktop.machine1.Image, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.freedesktop.machine1.Image.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
-- Nobody is told when these properties change: Name Path Type ReadOnly CreationTimestamp ModificationTimestamp Usage Limit UsageExclusive LimitExclusive
local calls = require("dbus.calls")
local live = require("dbus.live")
local problems = require("dbus.problems")
local services = require("dbus.service")
local wire = require("dbus.wire")

local NAME = "org.freedesktop.machine1.Image"

--: GetHostnameAnswer = { item1 = String }
--: GetMachineIDAnswer = { item1 = String }
--: GetMachineInfoAnswer = { item1 = Map(String, String) }
--: GetOSReleaseAnswer = { item1 = Map(String, String) }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Name = Optional(String),
--:     Path = Optional(String),
--:     Type = Optional(String),
--:     ReadOnly = Optional(Boolean),
--:     CreationTimestamp = Optional(wire.Whole),
--:     ModificationTimestamp = Optional(wire.Whole),
--:     Usage = Optional(wire.Whole),
--:     Limit = Optional(wire.Whole),
--:     UsageExclusive = Optional(wire.Whole),
--:     LimitExclusive = Optional(wire.Whole) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}

function reading.aDssE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, String))
	local map = wire.map(from, calls.reading.s, calls.reading.s)
	--: is(map, Map(String, String))
	return map
end

function call.Remove(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Remove", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.nothing, done)
end

function call.Rename(object, item1, options, done)
	--: is(object, services.Object)
	--: is(item1, String)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Rename", signature = "s", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(item1)
	end }, "", calls.nothing, done)
end

function call.Clone(object, item1, item2, options, done)
	--: is(object, services.Object)
	--: is(item1, String)
	--: is(item2, Boolean)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Clone", signature = "sb", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(item1)
		to:b(item2)
	end }, "", calls.nothing, done)
end

function call.MarkReadOnly(object, item1, options, done)
	--: is(object, services.Object)
	--: is(item1, Boolean)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "MarkReadOnly", signature = "b", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(item1)
	end }, "", calls.nothing, done)
end

function call.SetLimit(object, item1, options, done)
	--: is(object, services.Object)
	--: is(item1, wire.Whole)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetLimit", signature = "t", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(item1)
	end }, "", calls.nothing, done)
end

function call.GetHostname(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(GetHostnameAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetHostname", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:s() }
		--: is(all, GetHostnameAnswer)
		return all
	end, done)
end

function call.GetMachineID(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(GetMachineIDAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetMachineID", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "ay", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:ay() }
		--: is(all, GetMachineIDAnswer)
		return all
	end, done)
end

function call.GetMachineInfo(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(GetMachineInfoAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetMachineInfo", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a{ss}", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.aDssE(from) }
		--: is(all, GetMachineInfoAnswer)
		return all
	end, done)
end

function call.GetOSRelease(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(GetOSReleaseAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetOSRelease", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a{ss}", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.aDssE(from) }
		--: is(all, GetOSReleaseAnswer)
		return all
	end, done)
end

function read.Name(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Name", "s", calls.reading.s, options, done)
end

function read.Path(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Path", "s", calls.reading.s, options, done)
end

function read.Type(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Type", "s", calls.reading.s, options, done)
end

function read.ReadOnly(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ReadOnly", "b", calls.reading.b, options, done)
end

function read.CreationTimestamp(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CreationTimestamp", "t", calls.reading.t, options, done)
end

function read.ModificationTimestamp(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ModificationTimestamp", "t", calls.reading.t, options, done)
end

function read.Usage(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Usage", "t", calls.reading.t, options, done)
end

function read.Limit(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Limit", "t", calls.reading.t, options, done)
end

function read.UsageExclusive(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UsageExclusive", "t", calls.reading.t, options, done)
end

function read.LimitExclusive(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitExclusive", "t", calls.reading.t, options, done)
end

local ROWS = {
	["Name"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Name = from:s()
	end },
	["Path"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Path = from:s()
	end },
	["Type"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Type = from:s()
	end },
	["ReadOnly"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ReadOnly = from:b()
	end },
	["CreationTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CreationTimestamp = from:t()
	end },
	["ModificationTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ModificationTimestamp = from:t()
	end },
	["Usage"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Usage = from:t()
	end },
	["Limit"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Limit = from:t()
	end },
	["UsageExclusive"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UsageExclusive = from:t()
	end },
	["LimitExclusive"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitExclusive = from:t()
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
		Name = calls.newer(all.Name, old.Name),
		Path = calls.newer(all.Path, old.Path),
		Type = calls.newer(all.Type, old.Type),
		ReadOnly = calls.newer(all.ReadOnly, old.ReadOnly),
		CreationTimestamp = calls.newer(all.CreationTimestamp, old.CreationTimestamp),
		ModificationTimestamp = calls.newer(all.ModificationTimestamp, old.ModificationTimestamp),
		Usage = calls.newer(all.Usage, old.Usage),
		Limit = calls.newer(all.Limit, old.Limit),
		UsageExclusive = calls.newer(all.UsageExclusive, old.UsageExclusive),
		LimitExclusive = calls.newer(all.LimitExclusive, old.LimitExclusive)
	}
end

-- All of its properties, now and whenever some change (dbus.live).
local function follow(object, options, tell)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(tell, Function({ Optional(Properties), Optional(problems.Problem) }, {}))
	--: returns(live.Live)
	local none = {}
	--: is(none, Properties)
	return live.kept(object, NAME, options, none, read_onto, tell)
end

return { call = call, read = read, NAME = NAME, follow = follow }
