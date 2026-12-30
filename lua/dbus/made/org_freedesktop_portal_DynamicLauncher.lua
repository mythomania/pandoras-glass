-- org.freedesktop.portal.DynamicLauncher, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.portal.DynamicLauncher.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.portal.DynamicLauncher"

--: PrepareInstallAnswer = { handle = String }
--: RequestInstallTokenAnswer = { token = String }
--: GetDesktopEntryAnswer = { contents = String }
--: GetIconAnswer = { icon_v = values.Variant, icon_format = String, icon_size = Number }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { SupportedLauncherTypes = Optional(Number),
--:     version = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local writing = {}

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.Install(object, token, desktop_file_id, desktop_entry, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(token, String)
	--: is(desktop_file_id, String)
	--: is(desktop_entry, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Install", signature = "sssa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(token)
		to:s(desktop_file_id)
		to:s(desktop_entry)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.PrepareInstall(object, parent_window, name, icon_v, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(parent_window, String)
	--: is(name, String)
	--: is(icon_v, values.Variant)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(PrepareInstallAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "PrepareInstall", signature = "ssva{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(parent_window)
		to:s(name)
		values.write_variant(to, icon_v)
		writing.aDsvE(to, options_)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { handle = from:o() }
		--: is(all, PrepareInstallAnswer)
		return all
	end, done)
end

function call.RequestInstallToken(object, name, icon_v, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(icon_v, values.Variant)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(RequestInstallTokenAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RequestInstallToken", signature = "sva{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		values.write_variant(to, icon_v)
		writing.aDsvE(to, options_)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { token = from:s() }
		--: is(all, RequestInstallTokenAnswer)
		return all
	end, done)
end

function call.Uninstall(object, desktop_file_id, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(desktop_file_id, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Uninstall", signature = "sa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(desktop_file_id)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.GetDesktopEntry(object, desktop_file_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(desktop_file_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetDesktopEntryAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetDesktopEntry", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(desktop_file_id)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { contents = from:s() }
		--: is(all, GetDesktopEntryAnswer)
		return all
	end, done)
end

function call.GetIcon(object, desktop_file_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(desktop_file_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetIconAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetIcon", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(desktop_file_id)
	end }, "vsu", function(from)
		--: is(from, wire.Reader)
		local all = { icon_v = values.read_variant(from), icon_format = from:s(), icon_size = from:u() }
		--: is(all, GetIconAnswer)
		return all
	end, done)
end

function call.Launch(object, desktop_file_id, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(desktop_file_id, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Launch", signature = "sa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(desktop_file_id)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function read.SupportedLauncherTypes(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SupportedLauncherTypes", "u", calls.readers.u, options, done)
end

function read.version(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "version", "u", calls.readers.u, options, done)
end

local ROWS = {
	["SupportedLauncherTypes"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SupportedLauncherTypes = from:u()
	end },
	["version"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.version = from:u()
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
		SupportedLauncherTypes = calls.newer(all.SupportedLauncherTypes, old.SupportedLauncherTypes),
		version = calls.newer(all.version, old.version)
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
