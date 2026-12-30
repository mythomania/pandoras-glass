-- org.freedesktop.NetworkManager.Device.Vxlan, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.NetworkManager.Device.Vxlan.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.NetworkManager.Device.Vxlan"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Parent = Optional(String),
--:     HwAddress = Optional(String),
--:     Id = Optional(Number),
--:     Group = Optional(String),
--:     Local = Optional(String),
--:     Tos = Optional(Number),
--:     Ttl = Optional(Number),
--:     Learning = Optional(Boolean),
--:     Ageing = Optional(Number),
--:     Limit = Optional(Number),
--:     DstPort = Optional(Number),
--:     SrcPortMin = Optional(Number),
--:     SrcPortMax = Optional(Number),
--:     Proxy = Optional(Boolean),
--:     Rsc = Optional(Boolean),
--:     L2miss = Optional(Boolean),
--:     L3miss = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local read = {}

function read.Parent(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Parent", "o", calls.readers.o, options, done)
end

function read.HwAddress(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HwAddress", "s", calls.readers.s, options, done)
end

function read.Id(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Id", "u", calls.readers.u, options, done)
end

function read.Group(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Group", "s", calls.readers.s, options, done)
end

function read.Local(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Local", "s", calls.readers.s, options, done)
end

function read.Tos(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Tos", "y", calls.readers.y, options, done)
end

function read.Ttl(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Ttl", "y", calls.readers.y, options, done)
end

function read.Learning(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Learning", "b", calls.readers.b, options, done)
end

function read.Ageing(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Ageing", "u", calls.readers.u, options, done)
end

function read.Limit(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Limit", "u", calls.readers.u, options, done)
end

function read.DstPort(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DstPort", "q", calls.readers.q, options, done)
end

function read.SrcPortMin(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SrcPortMin", "q", calls.readers.q, options, done)
end

function read.SrcPortMax(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SrcPortMax", "q", calls.readers.q, options, done)
end

function read.Proxy(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Proxy", "b", calls.readers.b, options, done)
end

function read.Rsc(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Rsc", "b", calls.readers.b, options, done)
end

function read.L2miss(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "L2miss", "b", calls.readers.b, options, done)
end

function read.L3miss(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "L3miss", "b", calls.readers.b, options, done)
end

local ROWS = {
	["Parent"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Parent = from:o()
	end },
	["HwAddress"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HwAddress = from:s()
	end },
	["Id"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Id = from:u()
	end },
	["Group"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Group = from:s()
	end },
	["Local"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Local = from:s()
	end },
	["Tos"] = { signature = "y", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Tos = from:y()
	end },
	["Ttl"] = { signature = "y", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Ttl = from:y()
	end },
	["Learning"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Learning = from:b()
	end },
	["Ageing"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Ageing = from:u()
	end },
	["Limit"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Limit = from:u()
	end },
	["DstPort"] = { signature = "q", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DstPort = from:q()
	end },
	["SrcPortMin"] = { signature = "q", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SrcPortMin = from:q()
	end },
	["SrcPortMax"] = { signature = "q", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SrcPortMax = from:q()
	end },
	["Proxy"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Proxy = from:b()
	end },
	["Rsc"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Rsc = from:b()
	end },
	["L2miss"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.L2miss = from:b()
	end },
	["L3miss"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.L3miss = from:b()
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
		Parent = calls.newer(all.Parent, old.Parent),
		HwAddress = calls.newer(all.HwAddress, old.HwAddress),
		Id = calls.newer(all.Id, old.Id),
		Group = calls.newer(all.Group, old.Group),
		Local = calls.newer(all.Local, old.Local),
		Tos = calls.newer(all.Tos, old.Tos),
		Ttl = calls.newer(all.Ttl, old.Ttl),
		Learning = calls.newer(all.Learning, old.Learning),
		Ageing = calls.newer(all.Ageing, old.Ageing),
		Limit = calls.newer(all.Limit, old.Limit),
		DstPort = calls.newer(all.DstPort, old.DstPort),
		SrcPortMin = calls.newer(all.SrcPortMin, old.SrcPortMin),
		SrcPortMax = calls.newer(all.SrcPortMax, old.SrcPortMax),
		Proxy = calls.newer(all.Proxy, old.Proxy),
		Rsc = calls.newer(all.Rsc, old.Rsc),
		L2miss = calls.newer(all.L2miss, old.L2miss),
		L3miss = calls.newer(all.L3miss, old.L3miss)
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

return { read = read, NAME = NAME, follow = follow }
