-- org.freedesktop.oom1.Manager, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.oom1.Manager.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local libc = require("c.libc")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.oom1.Manager"

--: DumpByFileDescriptorAnswer = { fd = libc.Descriptor }
--: KilledSignal = { cgroup = String, reason = String }

local call = {}
local hear = {}

function call.DumpByFileDescriptor(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(DumpByFileDescriptorAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DumpByFileDescriptor", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "h", function(from)
		--: is(from, wire.Reader)
		local all = { fd = from:h() }
		--: is(all, DumpByFileDescriptorAnswer)
		return all
	end, done)
end

function hear.Killed(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(KilledSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Killed", "ss", function(from)
		--: is(from, wire.Reader)
		local all = { cgroup = from:s(), reason = from:s() }
		--: is(all, KilledSignal)
		return all
	end, heard)
end

return { call = call, hear = hear, NAME = NAME }
