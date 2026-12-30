-- org.freedesktop.login1.Session, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.login1.Session.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local libc = require("c.libc")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.login1.Session"

--: TakeDeviceAnswer = { fd = libc.Descriptor, inactive = Boolean }
--: PauseDeviceSignal = { major = Number, minor = Number, type_ = String }
--: ResumeDeviceSignal = { major = Number, minor = Number, fd = libc.Descriptor }
--: Struct_uo = { item1 = Number, item2 = String }
--: Struct_so = { item1 = String, item2 = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Id = Optional(String),
--:     User = Optional(Struct_uo),
--:     Name = Optional(String),
--:     Timestamp = Optional(wire.Integer64),
--:     TimestampMonotonic = Optional(wire.Integer64),
--:     VTNr = Optional(Number),
--:     Seat = Optional(Struct_so),
--:     TTY = Optional(String),
--:     Display = Optional(String),
--:     Remote = Optional(Boolean),
--:     RemoteHost = Optional(String),
--:     RemoteUser = Optional(String),
--:     ExtraDeviceAccess = Optional(List(String)),
--:     Service = Optional(String),
--:     Desktop = Optional(String),
--:     Scope = Optional(String),
--:     Leader = Optional(Number),
--:     LeaderPIDFDId = Optional(wire.Integer64),
--:     Audit = Optional(Number),
--:     Type = Optional(String),
--:     Class = Optional(String),
--:     Active = Optional(Boolean),
--:     State = Optional(String),
--:     IdleHint = Optional(Boolean),
--:     IdleSinceHint = Optional(wire.Integer64),
--:     IdleSinceHintMonotonic = Optional(wire.Integer64),
--:     CanIdle = Optional(Boolean),
--:     CanLock = Optional(Boolean),
--:     LockedHint = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}
local reading = {}

function reading.SuoE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_uo)
	from:struct()
	local struct = { item1 = from:u(), item2 = from:o() }
	--: is(struct, Struct_uo)
	return struct
end

function reading.SsoE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_so)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:o() }
	--: is(struct, Struct_so)
	return struct
end

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function call.Terminate(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Terminate", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Activate(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Activate", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Lock(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Lock", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Unlock(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Unlock", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.SetIdleHint(object, idle, options, done)
	--: is(object, services.ObjectProxy)
	--: is(idle, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetIdleHint", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(idle)
	end }, "", calls.read_empty_reply, done)
end

function call.SetLockedHint(object, locked, options, done)
	--: is(object, services.ObjectProxy)
	--: is(locked, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetLockedHint", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(locked)
	end }, "", calls.read_empty_reply, done)
end

function call.Kill(object, whom, signal_number, options, done)
	--: is(object, services.ObjectProxy)
	--: is(whom, String)
	--: is(signal_number, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Kill", signature = "si", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(whom)
		to:i(signal_number)
	end }, "", calls.read_empty_reply, done)
end

function call.TakeControl(object, force, options, done)
	--: is(object, services.ObjectProxy)
	--: is(force, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "TakeControl", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(force)
	end }, "", calls.read_empty_reply, done)
end

function call.ReleaseControl(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ReleaseControl", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.SetType(object, type_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(type_, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetType", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(type_)
	end }, "", calls.read_empty_reply, done)
end

function call.SetClass(object, class, options, done)
	--: is(object, services.ObjectProxy)
	--: is(class, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetClass", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(class)
	end }, "", calls.read_empty_reply, done)
end

function call.SetDisplay(object, display, options, done)
	--: is(object, services.ObjectProxy)
	--: is(display, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetDisplay", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(display)
	end }, "", calls.read_empty_reply, done)
end

function call.SetTTY(object, tty_fd, options, done)
	--: is(object, services.ObjectProxy)
	--: is(tty_fd, libc.Descriptor)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetTTY", signature = "h", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:h(tty_fd)
	end }, "", calls.read_empty_reply, done)
end

function call.TakeDevice(object, major, minor, options, done)
	--: is(object, services.ObjectProxy)
	--: is(major, Number)
	--: is(minor, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(TakeDeviceAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "TakeDevice", signature = "uu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(major)
		to:u(minor)
	end }, "hb", function(from)
		--: is(from, wire.Reader)
		local all = { fd = from:h(), inactive = from:b() }
		--: is(all, TakeDeviceAnswer)
		return all
	end, done)
end

function call.ReleaseDevice(object, major, minor, options, done)
	--: is(object, services.ObjectProxy)
	--: is(major, Number)
	--: is(minor, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ReleaseDevice", signature = "uu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(major)
		to:u(minor)
	end }, "", calls.read_empty_reply, done)
end

function call.PauseDeviceComplete(object, major, minor, options, done)
	--: is(object, services.ObjectProxy)
	--: is(major, Number)
	--: is(minor, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "PauseDeviceComplete", signature = "uu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(major)
		to:u(minor)
	end }, "", calls.read_empty_reply, done)
end

function call.SetBrightness(object, subsystem, name, brightness, options, done)
	--: is(object, services.ObjectProxy)
	--: is(subsystem, String)
	--: is(name, String)
	--: is(brightness, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetBrightness", signature = "ssu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(subsystem)
		to:s(name)
		to:u(brightness)
	end }, "", calls.read_empty_reply, done)
end

function hear.PauseDevice(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(PauseDeviceSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "PauseDevice", "uus", function(from)
		--: is(from, wire.Reader)
		local all = { major = from:u(), minor = from:u(), type_ = from:s() }
		--: is(all, PauseDeviceSignal)
		return all
	end, heard)
end

function hear.ResumeDevice(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(ResumeDeviceSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "ResumeDevice", "uuh", function(from)
		--: is(from, wire.Reader)
		local all = { major = from:u(), minor = from:u(), fd = from:h() }
		--: is(all, ResumeDeviceSignal)
		return all
	end, heard)
end

function hear.Lock(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Lock", "", calls.read_empty_reply, heard)
end

function hear.Unlock(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Unlock", "", calls.read_empty_reply, heard)
end

function read.Id(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Id", "s", calls.readers.s, options, done)
end

function read.User(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_uo), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "User", "(uo)", reading.SuoE, options, done)
end

function read.Name(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Name", "s", calls.readers.s, options, done)
end

function read.Timestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Timestamp", "t", calls.readers.t, options, done)
end

function read.TimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.VTNr(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "VTNr", "u", calls.readers.u, options, done)
end

function read.Seat(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_so), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Seat", "(so)", reading.SsoE, options, done)
end

function read.TTY(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TTY", "s", calls.readers.s, options, done)
end

function read.Display(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Display", "s", calls.readers.s, options, done)
end

function read.Remote(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Remote", "b", calls.readers.b, options, done)
end

function read.RemoteHost(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RemoteHost", "s", calls.readers.s, options, done)
end

function read.RemoteUser(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RemoteUser", "s", calls.readers.s, options, done)
end

function read.ExtraDeviceAccess(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExtraDeviceAccess", "as", reading.as, options, done)
end

function read.Service(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Service", "s", calls.readers.s, options, done)
end

function read.Desktop(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Desktop", "s", calls.readers.s, options, done)
end

function read.Scope(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Scope", "s", calls.readers.s, options, done)
end

function read.Leader(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Leader", "u", calls.readers.u, options, done)
end

function read.LeaderPIDFDId(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LeaderPIDFDId", "t", calls.readers.t, options, done)
end

function read.Audit(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Audit", "u", calls.readers.u, options, done)
end

function read.Type(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Type", "s", calls.readers.s, options, done)
end

function read.Class(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Class", "s", calls.readers.s, options, done)
end

function read.Active(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Active", "b", calls.readers.b, options, done)
end

function read.State(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "State", "s", calls.readers.s, options, done)
end

function read.IdleHint(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IdleHint", "b", calls.readers.b, options, done)
end

function read.IdleSinceHint(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IdleSinceHint", "t", calls.readers.t, options, done)
end

function read.IdleSinceHintMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IdleSinceHintMonotonic", "t", calls.readers.t, options, done)
end

function read.CanIdle(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CanIdle", "b", calls.readers.b, options, done)
end

function read.CanLock(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CanLock", "b", calls.readers.b, options, done)
end

function read.LockedHint(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LockedHint", "b", calls.readers.b, options, done)
end

local ROWS = {
	["Id"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Id = from:s()
	end },
	["User"] = { signature = "(uo)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.User = reading.SuoE(from)
	end },
	["Name"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Name = from:s()
	end },
	["Timestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Timestamp = from:t()
	end },
	["TimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TimestampMonotonic = from:t()
	end },
	["VTNr"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.VTNr = from:u()
	end },
	["Seat"] = { signature = "(so)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Seat = reading.SsoE(from)
	end },
	["TTY"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TTY = from:s()
	end },
	["Display"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Display = from:s()
	end },
	["Remote"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Remote = from:b()
	end },
	["RemoteHost"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RemoteHost = from:s()
	end },
	["RemoteUser"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RemoteUser = from:s()
	end },
	["ExtraDeviceAccess"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExtraDeviceAccess = reading.as(from)
	end },
	["Service"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Service = from:s()
	end },
	["Desktop"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Desktop = from:s()
	end },
	["Scope"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Scope = from:s()
	end },
	["Leader"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Leader = from:u()
	end },
	["LeaderPIDFDId"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LeaderPIDFDId = from:t()
	end },
	["Audit"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Audit = from:u()
	end },
	["Type"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Type = from:s()
	end },
	["Class"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Class = from:s()
	end },
	["Active"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Active = from:b()
	end },
	["State"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.State = from:s()
	end },
	["IdleHint"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IdleHint = from:b()
	end },
	["IdleSinceHint"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IdleSinceHint = from:t()
	end },
	["IdleSinceHintMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IdleSinceHintMonotonic = from:t()
	end },
	["CanIdle"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CanIdle = from:b()
	end },
	["CanLock"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CanLock = from:b()
	end },
	["LockedHint"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LockedHint = from:b()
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
		Id = calls.newer(all.Id, old.Id),
		User = calls.newer(all.User, old.User),
		Name = calls.newer(all.Name, old.Name),
		Timestamp = calls.newer(all.Timestamp, old.Timestamp),
		TimestampMonotonic = calls.newer(all.TimestampMonotonic, old.TimestampMonotonic),
		VTNr = calls.newer(all.VTNr, old.VTNr),
		Seat = calls.newer(all.Seat, old.Seat),
		TTY = calls.newer(all.TTY, old.TTY),
		Display = calls.newer(all.Display, old.Display),
		Remote = calls.newer(all.Remote, old.Remote),
		RemoteHost = calls.newer(all.RemoteHost, old.RemoteHost),
		RemoteUser = calls.newer(all.RemoteUser, old.RemoteUser),
		ExtraDeviceAccess = calls.newer(all.ExtraDeviceAccess, old.ExtraDeviceAccess),
		Service = calls.newer(all.Service, old.Service),
		Desktop = calls.newer(all.Desktop, old.Desktop),
		Scope = calls.newer(all.Scope, old.Scope),
		Leader = calls.newer(all.Leader, old.Leader),
		LeaderPIDFDId = calls.newer(all.LeaderPIDFDId, old.LeaderPIDFDId),
		Audit = calls.newer(all.Audit, old.Audit),
		Type = calls.newer(all.Type, old.Type),
		Class = calls.newer(all.Class, old.Class),
		Active = calls.newer(all.Active, old.Active),
		State = calls.newer(all.State, old.State),
		IdleHint = calls.newer(all.IdleHint, old.IdleHint),
		IdleSinceHint = calls.newer(all.IdleSinceHint, old.IdleSinceHint),
		IdleSinceHintMonotonic = calls.newer(all.IdleSinceHintMonotonic, old.IdleSinceHintMonotonic),
		CanIdle = calls.newer(all.CanIdle, old.CanIdle),
		CanLock = calls.newer(all.CanLock, old.CanLock),
		LockedHint = calls.newer(all.LockedHint, old.LockedHint)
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
