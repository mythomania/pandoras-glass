-- com.canonical.dbusmenu, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/com.canonical.dbusmenu.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "com.canonical.dbusmenu"

--: Struct_iaDsvEav = { item1 = Number, item2 = Map(String, values.Variant), item3 = List(values.Variant) }
--: GetLayoutAnswer = { item1 = Number, item2 = Struct_iaDsvEav }
--: Struct_iaDsvE = { item1 = Number, item2 = Map(String, values.Variant) }
--: GetGroupPropertiesAnswer = { item1 = List(Struct_iaDsvE) }
--: GetPropertyAnswer = { item1 = values.Variant }
--: Struct_isvu = { item1 = Number, item2 = String, item3 = values.Variant, item4 = Number }
--: EventGroupAnswer = { item1 = List(Number) }
--: AboutToShowAnswer = { item1 = Boolean }
--: AboutToShowGroupAnswer = { item1 = List(Number), item2 = List(Number) }
--: LayoutUpdatedSignal = { item1 = Number, item2 = Number }
--: Struct_ias = { item1 = Number, item2 = List(String) }
--: ItemsPropertiesUpdatedSignal = { item1 = List(Struct_iaDsvE), item2 = List(Struct_ias) }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Version = Optional(Number),
--:     TextDirection = Optional(String),
--:     Status = Optional(String),
--:     IconThemePath = Optional(List(String)) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}
local reading = {}
local writing = {}

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, values.Variant))
	local map = wire.map(from, calls.readers.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end

function reading.av(from)
	--: is(from, wire.Reader)
	--: returns(List(values.Variant))
	local list = wire.items(from, 1, values.read_variant)
	--: is(list, List(values.Variant))
	return list
end

function reading.SiaDsvEavE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_iaDsvEav)
	from:struct()
	local struct = { item1 = from:i(), item2 = reading.aDsvE(from), item3 = reading.av(from) }
	--: is(struct, Struct_iaDsvEav)
	return struct
end

function reading.SiaDsvEE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_iaDsvE)
	from:struct()
	local struct = { item1 = from:i(), item2 = reading.aDsvE(from) }
	--: is(struct, Struct_iaDsvE)
	return struct
end

function reading.aSiaDsvEE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_iaDsvE))
	local list = wire.items(from, 8, reading.SiaDsvEE)
	--: is(list, List(Struct_iaDsvE))
	return list
end

function reading.ai(from)
	--: is(from, wire.Reader)
	--: returns(List(Number))
	local list = wire.items(from, 4, calls.readers.i)
	--: is(list, List(Number))
	return list
end

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function reading.SiasE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ias)
	from:struct()
	local struct = { item1 = from:i(), item2 = reading.as(from) }
	--: is(struct, Struct_ias)
	return struct
end

function reading.aSiasE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_ias))
	local list = wire.items(from, 8, reading.SiasE)
	--: is(list, List(Struct_ias))
	return list
end

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function writing.ai(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Number))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.i)
end

function writing.SisvuE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_isvu)
	--: returns()
	to:struct()
	to:i(value.item1)
	to:s(value.item2)
	values.write_variant(to, value.item3)
	to:u(value.item4)
end

function writing.aSisvuE(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Struct_isvu))
	--: returns()
	wire.write_items(to, 8, value, writing.SisvuE)
end

function call.GetLayout(object, item1, item2, item3, options, done)
	--: is(object, services.ObjectProxy)
	--: is(item1, Number)
	--: is(item2, Number)
	--: is(item3, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetLayoutAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetLayout", signature = "iias", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(item1)
		to:i(item2)
		writing.as(to, item3)
	end }, "u(ia{sv}av)", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:u(), item2 = reading.SiaDsvEavE(from) }
		--: is(all, GetLayoutAnswer)
		return all
	end, done)
end

function call.GetGroupProperties(object, item1, item2, options, done)
	--: is(object, services.ObjectProxy)
	--: is(item1, List(Number))
	--: is(item2, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetGroupPropertiesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetGroupProperties", signature = "aias", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.ai(to, item1)
		writing.as(to, item2)
	end }, "a(ia{sv})", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.aSiaDsvEE(from) }
		--: is(all, GetGroupPropertiesAnswer)
		return all
	end, done)
end

function call.GetProperty(object, item1, item2, options, done)
	--: is(object, services.ObjectProxy)
	--: is(item1, Number)
	--: is(item2, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetPropertyAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetProperty", signature = "is", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(item1)
		to:s(item2)
	end }, "v", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = values.read_variant(from) }
		--: is(all, GetPropertyAnswer)
		return all
	end, done)
end

function call.Event(object, item1, item2, item3, item4, options, done)
	--: is(object, services.ObjectProxy)
	--: is(item1, Number)
	--: is(item2, String)
	--: is(item3, values.Variant)
	--: is(item4, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Event", signature = "isvu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(item1)
		to:s(item2)
		values.write_variant(to, item3)
		to:u(item4)
	end }, "", calls.read_empty_reply, done)
end

function call.EventGroup(object, item1, options, done)
	--: is(object, services.ObjectProxy)
	--: is(item1, List(Struct_isvu))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(EventGroupAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "EventGroup", signature = "a(isvu)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aSisvuE(to, item1)
	end }, "ai", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.ai(from) }
		--: is(all, EventGroupAnswer)
		return all
	end, done)
end

function call.AboutToShow(object, item1, options, done)
	--: is(object, services.ObjectProxy)
	--: is(item1, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AboutToShowAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AboutToShow", signature = "i", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(item1)
	end }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:b() }
		--: is(all, AboutToShowAnswer)
		return all
	end, done)
end

function call.AboutToShowGroup(object, item1, options, done)
	--: is(object, services.ObjectProxy)
	--: is(item1, List(Number))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AboutToShowGroupAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AboutToShowGroup", signature = "ai", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.ai(to, item1)
	end }, "aiai", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.ai(from), item2 = reading.ai(from) }
		--: is(all, AboutToShowGroupAnswer)
		return all
	end, done)
end

function hear.LayoutUpdated(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(LayoutUpdatedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "LayoutUpdated", "ui", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:u(), item2 = from:i() }
		--: is(all, LayoutUpdatedSignal)
		return all
	end, heard)
end

function hear.ItemsPropertiesUpdated(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(ItemsPropertiesUpdatedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "ItemsPropertiesUpdated", "a(ia{sv})a(ias)", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.aSiaDsvEE(from), item2 = reading.aSiasE(from) }
		--: is(all, ItemsPropertiesUpdatedSignal)
		return all
	end, heard)
end

function read.Version(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Version", "u", calls.readers.u, options, done)
end

function read.TextDirection(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TextDirection", "s", calls.readers.s, options, done)
end

function read.Status(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Status", "s", calls.readers.s, options, done)
end

function read.IconThemePath(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IconThemePath", "as", reading.as, options, done)
end

local ROWS = {
	["Version"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Version = from:u()
	end },
	["TextDirection"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TextDirection = from:s()
	end },
	["Status"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Status = from:s()
	end },
	["IconThemePath"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IconThemePath = reading.as(from)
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
		Version = calls.newer(all.Version, old.Version),
		TextDirection = calls.newer(all.TextDirection, old.TextDirection),
		Status = calls.newer(all.Status, old.Status),
		IconThemePath = calls.newer(all.IconThemePath, old.IconThemePath)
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

return { call = call, read = read, hear = hear, NAME = NAME, follow = follow }
