-- org.freedesktop.NetworkManager.Device.Macsec, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.NetworkManager.Device.Macsec.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.NetworkManager.Device.Macsec"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Parent = Optional(String),
--:     Sci = Optional(wire.Integer64),
--:     IcvLength = Optional(Number),
--:     CipherSuite = Optional(wire.Integer64),
--:     Window = Optional(Number),
--:     EncodingSa = Optional(Number),
--:     Validation = Optional(String),
--:     Encrypt = Optional(Boolean),
--:     Protect = Optional(Boolean),
--:     IncludeSci = Optional(Boolean),
--:     Es = Optional(Boolean),
--:     Scb = Optional(Boolean),
--:     ReplayProtect = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local read = {}

function read.Parent(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Parent", "o", calls.readers.o, options, done)
end

function read.Sci(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Sci", "t", calls.readers.t, options, done)
end

function read.IcvLength(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IcvLength", "y", calls.readers.y, options, done)
end

function read.CipherSuite(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CipherSuite", "t", calls.readers.t, options, done)
end

function read.Window(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Window", "u", calls.readers.u, options, done)
end

function read.EncodingSa(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EncodingSa", "y", calls.readers.y, options, done)
end

function read.Validation(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Validation", "s", calls.readers.s, options, done)
end

function read.Encrypt(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Encrypt", "b", calls.readers.b, options, done)
end

function read.Protect(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Protect", "b", calls.readers.b, options, done)
end

function read.IncludeSci(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IncludeSci", "b", calls.readers.b, options, done)
end

function read.Es(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Es", "b", calls.readers.b, options, done)
end

function read.Scb(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Scb", "b", calls.readers.b, options, done)
end

function read.ReplayProtect(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ReplayProtect", "b", calls.readers.b, options, done)
end

local ROWS = {
	["Parent"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Parent = from:o()
	end },
	["Sci"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Sci = from:t()
	end },
	["IcvLength"] = { signature = "y", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IcvLength = from:y()
	end },
	["CipherSuite"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CipherSuite = from:t()
	end },
	["Window"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Window = from:u()
	end },
	["EncodingSa"] = { signature = "y", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EncodingSa = from:y()
	end },
	["Validation"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Validation = from:s()
	end },
	["Encrypt"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Encrypt = from:b()
	end },
	["Protect"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Protect = from:b()
	end },
	["IncludeSci"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IncludeSci = from:b()
	end },
	["Es"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Es = from:b()
	end },
	["Scb"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Scb = from:b()
	end },
	["ReplayProtect"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ReplayProtect = from:b()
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
		Sci = calls.newer(all.Sci, old.Sci),
		IcvLength = calls.newer(all.IcvLength, old.IcvLength),
		CipherSuite = calls.newer(all.CipherSuite, old.CipherSuite),
		Window = calls.newer(all.Window, old.Window),
		EncodingSa = calls.newer(all.EncodingSa, old.EncodingSa),
		Validation = calls.newer(all.Validation, old.Validation),
		Encrypt = calls.newer(all.Encrypt, old.Encrypt),
		Protect = calls.newer(all.Protect, old.Protect),
		IncludeSci = calls.newer(all.IncludeSci, old.IncludeSci),
		Es = calls.newer(all.Es, old.Es),
		Scb = calls.newer(all.Scb, old.Scb),
		ReplayProtect = calls.newer(all.ReplayProtect, old.ReplayProtect)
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
