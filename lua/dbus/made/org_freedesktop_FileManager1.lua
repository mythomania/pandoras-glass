-- org.freedesktop.FileManager1, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.FileManager1.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.FileManager1"

--: SortOrderForUrlAnswer = { role = String, order = String }

local call = {}
local writing = {}

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function call.ShowFolders(object, uriList, startUpId, options, done)
	--: is(object, services.ObjectProxy)
	--: is(uriList, List(String))
	--: is(startUpId, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ShowFolders", signature = "ass", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, uriList)
		to:s(startUpId)
	end }, "", calls.read_empty_reply, done)
end

function call.ShowItems(object, uriList, startUpId, options, done)
	--: is(object, services.ObjectProxy)
	--: is(uriList, List(String))
	--: is(startUpId, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ShowItems", signature = "ass", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, uriList)
		to:s(startUpId)
	end }, "", calls.read_empty_reply, done)
end

function call.ShowItemProperties(object, uriList, startUpId, options, done)
	--: is(object, services.ObjectProxy)
	--: is(uriList, List(String))
	--: is(startUpId, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ShowItemProperties", signature = "ass", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, uriList)
		to:s(startUpId)
	end }, "", calls.read_empty_reply, done)
end

function call.SortOrderForUrl(object, url, options, done)
	--: is(object, services.ObjectProxy)
	--: is(url, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(SortOrderForUrlAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SortOrderForUrl", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(url)
	end }, "ss", function(from)
		--: is(from, wire.Reader)
		local all = { role = from:s(), order = from:s() }
		--: is(all, SortOrderForUrlAnswer)
		return all
	end, done)
end

return { call = call, NAME = NAME }
