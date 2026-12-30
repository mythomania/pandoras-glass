-- org.freedesktop.impl.portal.FileChooser, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.impl.portal.FileChooser.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.impl.portal.FileChooser"

--: OpenFileAnswer = { response = Number, results = Map(String, values.Variant) }
--: SaveFileAnswer = { response = Number, results = Map(String, values.Variant) }
--: SaveFilesAnswer = { response = Number, results = Map(String, values.Variant) }

local call = {}
local reading = {}
local writing = {}

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, values.Variant))
	local map = wire.map(from, calls.readers.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.OpenFile(object, handle, app_id, parent_window, title, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(app_id, String)
	--: is(parent_window, String)
	--: is(title, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(OpenFileAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "OpenFile", signature = "osssa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		to:s(app_id)
		to:s(parent_window)
		to:s(title)
		writing.aDsvE(to, options_)
	end }, "ua{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u(), results = reading.aDsvE(from) }
		--: is(all, OpenFileAnswer)
		return all
	end, done)
end

function call.SaveFile(object, handle, app_id, parent_window, title, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(app_id, String)
	--: is(parent_window, String)
	--: is(title, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(SaveFileAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SaveFile", signature = "osssa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		to:s(app_id)
		to:s(parent_window)
		to:s(title)
		writing.aDsvE(to, options_)
	end }, "ua{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u(), results = reading.aDsvE(from) }
		--: is(all, SaveFileAnswer)
		return all
	end, done)
end

function call.SaveFiles(object, handle, app_id, parent_window, title, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(app_id, String)
	--: is(parent_window, String)
	--: is(title, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(SaveFilesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SaveFiles", signature = "osssa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		to:s(app_id)
		to:s(parent_window)
		to:s(title)
		writing.aDsvE(to, options_)
	end }, "ua{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u(), results = reading.aDsvE(from) }
		--: is(all, SaveFilesAnswer)
		return all
	end, done)
end

return { call = call, NAME = NAME }
