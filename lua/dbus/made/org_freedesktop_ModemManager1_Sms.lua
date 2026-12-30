-- org.freedesktop.ModemManager1.Sms, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.ModemManager1.Sms.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.ModemManager1.Sms"

--: Struct_uv = { item1 = Number, item2 = values.Variant }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { State = Optional(Number),
--:     PduType = Optional(Number),
--:     Number = Optional(String),
--:     Text = Optional(String),
--:     Data = Optional(String),
--:     SMSC = Optional(String),
--:     Validity = Optional(Struct_uv),
--:     Class = Optional(Number),
--:     TeleserviceId = Optional(Number),
--:     ServiceCategory = Optional(Number),
--:     DeliveryReportRequest = Optional(Boolean),
--:     MessageReference = Optional(Number),
--:     Timestamp = Optional(String),
--:     DischargeTimestamp = Optional(String),
--:     DeliveryState = Optional(Number),
--:     Storage = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}

function reading.SuvE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_uv)
	from:struct()
	local struct = { item1 = from:u(), item2 = values.read_variant(from) }
	--: is(struct, Struct_uv)
	return struct
end

function call.Send(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Send", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Store(object, storage, options, done)
	--: is(object, services.ObjectProxy)
	--: is(storage, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Store", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(storage)
	end }, "", calls.read_empty_reply, done)
end

function read.State(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "State", "u", calls.readers.u, options, done)
end

function read.PduType(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PduType", "u", calls.readers.u, options, done)
end

function read.Number(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Number", "s", calls.readers.s, options, done)
end

function read.Text(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Text", "s", calls.readers.s, options, done)
end

function read.Data(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Data", "ay", calls.readers.ay, options, done)
end

function read.SMSC(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SMSC", "s", calls.readers.s, options, done)
end

function read.Validity(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_uv), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Validity", "(uv)", reading.SuvE, options, done)
end

function read.Class(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Class", "i", calls.readers.i, options, done)
end

function read.TeleserviceId(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TeleserviceId", "u", calls.readers.u, options, done)
end

function read.ServiceCategory(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ServiceCategory", "u", calls.readers.u, options, done)
end

function read.DeliveryReportRequest(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DeliveryReportRequest", "b", calls.readers.b, options, done)
end

function read.MessageReference(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MessageReference", "u", calls.readers.u, options, done)
end

function read.Timestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Timestamp", "s", calls.readers.s, options, done)
end

function read.DischargeTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DischargeTimestamp", "s", calls.readers.s, options, done)
end

function read.DeliveryState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DeliveryState", "u", calls.readers.u, options, done)
end

function read.Storage(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Storage", "u", calls.readers.u, options, done)
end

local ROWS = {
	["State"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.State = from:u()
	end },
	["PduType"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PduType = from:u()
	end },
	["Number"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Number = from:s()
	end },
	["Text"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Text = from:s()
	end },
	["Data"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Data = from:ay()
	end },
	["SMSC"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SMSC = from:s()
	end },
	["Validity"] = { signature = "(uv)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Validity = reading.SuvE(from)
	end },
	["Class"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Class = from:i()
	end },
	["TeleserviceId"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TeleserviceId = from:u()
	end },
	["ServiceCategory"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ServiceCategory = from:u()
	end },
	["DeliveryReportRequest"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DeliveryReportRequest = from:b()
	end },
	["MessageReference"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MessageReference = from:u()
	end },
	["Timestamp"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Timestamp = from:s()
	end },
	["DischargeTimestamp"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DischargeTimestamp = from:s()
	end },
	["DeliveryState"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DeliveryState = from:u()
	end },
	["Storage"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Storage = from:u()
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
		State = calls.newer(all.State, old.State),
		PduType = calls.newer(all.PduType, old.PduType),
		Number = calls.newer(all.Number, old.Number),
		Text = calls.newer(all.Text, old.Text),
		Data = calls.newer(all.Data, old.Data),
		SMSC = calls.newer(all.SMSC, old.SMSC),
		Validity = calls.newer(all.Validity, old.Validity),
		Class = calls.newer(all.Class, old.Class),
		TeleserviceId = calls.newer(all.TeleserviceId, old.TeleserviceId),
		ServiceCategory = calls.newer(all.ServiceCategory, old.ServiceCategory),
		DeliveryReportRequest = calls.newer(all.DeliveryReportRequest, old.DeliveryReportRequest),
		MessageReference = calls.newer(all.MessageReference, old.MessageReference),
		Timestamp = calls.newer(all.Timestamp, old.Timestamp),
		DischargeTimestamp = calls.newer(all.DischargeTimestamp, old.DischargeTimestamp),
		DeliveryState = calls.newer(all.DeliveryState, old.DeliveryState),
		Storage = calls.newer(all.Storage, old.Storage)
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
