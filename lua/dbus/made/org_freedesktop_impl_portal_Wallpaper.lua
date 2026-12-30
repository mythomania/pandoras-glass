-- org.freedesktop.impl.portal.Wallpaper, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.impl.portal.Wallpaper.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.impl.portal.Wallpaper"

--: SetWallpaperURIAnswer = { response = Number }

local call = {}
local writing = {}

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.SetWallpaperURI(object, handle, app_id, parent_window, uri, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(app_id, String)
	--: is(parent_window, String)
	--: is(uri, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(SetWallpaperURIAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetWallpaperURI", signature = "osssa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		to:s(app_id)
		to:s(parent_window)
		to:s(uri)
		writing.aDsvE(to, options_)
	end }, "u", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u() }
		--: is(all, SetWallpaperURIAnswer)
		return all
	end, done)
end

return { call = call, NAME = NAME }
