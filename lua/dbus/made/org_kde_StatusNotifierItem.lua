-- org.kde.StatusNotifierItem, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.kde.StatusNotifierItem.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.kde.StatusNotifierItem"

--: NewStatusSignal = { item1 = String }
--: Struct_iiay = { item1 = Number, item2 = Number, item3 = String }
--: Struct_saSiiayEss = { item1 = String, item2 = List(Struct_iiay), item3 = String, item4 = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Category = Optional(String),
--:     Id = Optional(String),
--:     Title = Optional(String),
--:     Status = Optional(String),
--:     WindowId = Optional(Number),
--:     IconName = Optional(String),
--:     IconPixmap = Optional(List(Struct_iiay)),
--:     ToolTip = Optional(Struct_saSiiayEss),
--:     ItemIsMenu = Optional(Boolean),
--:     Menu = Optional(String) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}
local reading = {}

function reading.SiiayE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_iiay)
	from:struct()
	local struct = { item1 = from:i(), item2 = from:i(), item3 = from:ay() }
	--: is(struct, Struct_iiay)
	return struct
end

function reading.aSiiayE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_iiay))
	local list = wire.items(from, 8, reading.SiiayE)
	--: is(list, List(Struct_iiay))
	return list
end

function reading.SsaSiiayEssE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_saSiiayEss)
	from:struct()
	local struct = { item1 = from:s(), item2 = reading.aSiiayE(from), item3 = from:s(), item4 = from:s() }
	--: is(struct, Struct_saSiiayEss)
	return struct
end

function call.Activate(object, item1, item2, options, done)
	--: is(object, services.ObjectProxy)
	--: is(item1, Number)
	--: is(item2, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Activate", signature = "ii", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(item1)
		to:i(item2)
	end }, "", calls.read_empty_reply, done)
end

function call.SecondaryActivate(object, item1, item2, options, done)
	--: is(object, services.ObjectProxy)
	--: is(item1, Number)
	--: is(item2, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SecondaryActivate", signature = "ii", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(item1)
		to:i(item2)
	end }, "", calls.read_empty_reply, done)
end

function call.ContextMenu(object, item1, item2, options, done)
	--: is(object, services.ObjectProxy)
	--: is(item1, Number)
	--: is(item2, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ContextMenu", signature = "ii", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(item1)
		to:i(item2)
	end }, "", calls.read_empty_reply, done)
end

function call.Scroll(object, item1, item2, options, done)
	--: is(object, services.ObjectProxy)
	--: is(item1, Number)
	--: is(item2, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Scroll", signature = "is", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(item1)
		to:s(item2)
	end }, "", calls.read_empty_reply, done)
end

function hear.NewTitle(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "NewTitle", "", calls.read_empty_reply, heard)
end

function hear.NewIcon(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "NewIcon", "", calls.read_empty_reply, heard)
end

function hear.NewToolTip(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "NewToolTip", "", calls.read_empty_reply, heard)
end

function hear.NewStatus(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(NewStatusSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "NewStatus", "s", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:s() }
		--: is(all, NewStatusSignal)
		return all
	end, heard)
end

function read.Category(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Category", "s", calls.readers.s, options, done)
end

function read.Id(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Id", "s", calls.readers.s, options, done)
end

function read.Title(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Title", "s", calls.readers.s, options, done)
end

function read.Status(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Status", "s", calls.readers.s, options, done)
end

function read.WindowId(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WindowId", "i", calls.readers.i, options, done)
end

function read.IconName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IconName", "s", calls.readers.s, options, done)
end

function read.IconPixmap(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_iiay)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IconPixmap", "a(iiay)", reading.aSiiayE, options, done)
end

function read.ToolTip(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_saSiiayEss), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ToolTip", "(sa(iiay)ss)", reading.SsaSiiayEssE, options, done)
end

function read.ItemIsMenu(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ItemIsMenu", "b", calls.readers.b, options, done)
end

function read.Menu(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Menu", "o", calls.readers.o, options, done)
end

local ROWS = {
	["Category"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Category = from:s()
	end },
	["Id"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Id = from:s()
	end },
	["Title"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Title = from:s()
	end },
	["Status"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Status = from:s()
	end },
	["WindowId"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WindowId = from:i()
	end },
	["IconName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IconName = from:s()
	end },
	["IconPixmap"] = { signature = "a(iiay)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IconPixmap = reading.aSiiayE(from)
	end },
	["ToolTip"] = { signature = "(sa(iiay)ss)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ToolTip = reading.SsaSiiayEssE(from)
	end },
	["ItemIsMenu"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ItemIsMenu = from:b()
	end },
	["Menu"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Menu = from:o()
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
		Category = calls.newer(all.Category, old.Category),
		Id = calls.newer(all.Id, old.Id),
		Title = calls.newer(all.Title, old.Title),
		Status = calls.newer(all.Status, old.Status),
		WindowId = calls.newer(all.WindowId, old.WindowId),
		IconName = calls.newer(all.IconName, old.IconName),
		IconPixmap = calls.newer(all.IconPixmap, old.IconPixmap),
		ToolTip = calls.newer(all.ToolTip, old.ToolTip),
		ItemIsMenu = calls.newer(all.ItemIsMenu, old.ItemIsMenu),
		Menu = calls.newer(all.Menu, old.Menu)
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
