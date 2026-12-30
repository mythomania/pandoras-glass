-- org.freedesktop.login1.Manager, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.login1.Manager.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
-- Nobody is told when these properties change: EnableWallMessages WallMessage RebootParameter RebootToFirmwareSetup RebootToBootLoaderMenu RebootToBootLoaderEntry PreparingForShutdown PreparingForShutdownWithMetadata PreparingForSleep Docked OnExternalPower NCurrentSessions
local calls = require("dbus.calls")
local libc = require("c.libc")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.login1.Manager"

--: GetSessionAnswer = { object_path = String }
--: GetSessionByPIDAnswer = { object_path = String }
--: GetUserAnswer = { object_path = String }
--: GetUserByPIDAnswer = { object_path = String }
--: GetSeatAnswer = { object_path = String }
--: Struct_susso = { item1 = String, item2 = Number, item3 = String, item4 = String, item5 = String }
--: ListSessionsAnswer = { sessions = List(Struct_susso) }
--: Struct_sussussbto = { item1 = String, item2 = Number, item3 = String, item4 = String, item5 = Number, item6 = String, item7 = String, item8 = Boolean, item9 = wire.Integer64, item10 = String }
--: ListSessionsExAnswer = { sessions = List(Struct_sussussbto) }
--: Struct_uso = { item1 = Number, item2 = String, item3 = String }
--: ListUsersAnswer = { users = List(Struct_uso) }
--: Struct_so = { item1 = String, item2 = String }
--: ListSeatsAnswer = { seats = List(Struct_so) }
--: Struct_ssssuu = { item1 = String, item2 = String, item3 = String, item4 = String, item5 = Number, item6 = Number }
--: ListInhibitorsAnswer = { inhibitors = List(Struct_ssssuu) }
--: Struct_sv = { item1 = String, item2 = values.Variant }
--: CreateSessionAnswer = { session_id = String, object_path = String, runtime_path = String, fifo_fd = libc.Descriptor, uid = Number, seat_id = String, vtnr = Number, existing = Boolean }
--: CreateSessionWithPIDFDAnswer = { session_id = String, object_path = String, runtime_path = String, fifo_fd = libc.Descriptor, uid = Number, seat_id = String, vtnr = Number, existing = Boolean }
--: CanPowerOffAnswer = { result = String }
--: CanRebootAnswer = { result = String }
--: CanHaltAnswer = { result = String }
--: CanSuspendAnswer = { result = String }
--: CanHibernateAnswer = { result = String }
--: CanHybridSleepAnswer = { result = String }
--: CanSuspendThenHibernateAnswer = { result = String }
--: CanSleepAnswer = { result = String }
--: CancelScheduledShutdownAnswer = { cancelled = Boolean }
--: InhibitAnswer = { pipe_fd = libc.Descriptor }
--: CanRebootParameterAnswer = { result = String }
--: CanRebootToFirmwareSetupAnswer = { result = String }
--: CanRebootToBootLoaderMenuAnswer = { result = String }
--: CanRebootToBootLoaderEntryAnswer = { result = String }
--: SecureAttentionKeySignal = { seat_id = String, object_path = String }
--: SessionNewSignal = { session_id = String, object_path = String }
--: SessionRemovedSignal = { session_id = String, object_path = String }
--: UserNewSignal = { uid = Number, object_path = String }
--: UserRemovedSignal = { uid = Number, object_path = String }
--: SeatNewSignal = { seat_id = String, object_path = String }
--: SeatRemovedSignal = { seat_id = String, object_path = String }
--: PrepareForShutdownSignal = { start = Boolean }
--: PrepareForShutdownWithMetadataSignal = { start = Boolean, metadata = Map(String, values.Variant) }
--: PrepareForSleepSignal = { start = Boolean }
--: Struct_st = { item1 = String, item2 = wire.Integer64 }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { EnableWallMessages = Optional(Boolean),
--:     WallMessage = Optional(String),
--:     NAutoVTs = Optional(Number),
--:     KillOnlyUsers = Optional(List(String)),
--:     KillExcludeUsers = Optional(List(String)),
--:     KillUserProcesses = Optional(Boolean),
--:     RebootParameter = Optional(String),
--:     RebootToFirmwareSetup = Optional(Boolean),
--:     RebootToBootLoaderMenu = Optional(wire.Integer64),
--:     RebootToBootLoaderEntry = Optional(String),
--:     BootLoaderEntries = Optional(List(String)),
--:     IdleHint = Optional(Boolean),
--:     IdleSinceHint = Optional(wire.Integer64),
--:     IdleSinceHintMonotonic = Optional(wire.Integer64),
--:     BlockInhibited = Optional(String),
--:     BlockWeakInhibited = Optional(String),
--:     DelayInhibited = Optional(String),
--:     InhibitDelayMaxUSec = Optional(wire.Integer64),
--:     UserStopDelayUSec = Optional(wire.Integer64),
--:     SleepOperation = Optional(List(String)),
--:     HandlePowerKey = Optional(String),
--:     HandlePowerKeyLongPress = Optional(String),
--:     HandleRebootKey = Optional(String),
--:     HandleRebootKeyLongPress = Optional(String),
--:     HandleSuspendKey = Optional(String),
--:     HandleSuspendKeyLongPress = Optional(String),
--:     HandleHibernateKey = Optional(String),
--:     HandleHibernateKeyLongPress = Optional(String),
--:     HandleLidSwitch = Optional(String),
--:     HandleLidSwitchExternalPower = Optional(String),
--:     HandleLidSwitchDocked = Optional(String),
--:     HandleSecureAttentionKey = Optional(String),
--:     HoldoffTimeoutUSec = Optional(wire.Integer64),
--:     IdleAction = Optional(String),
--:     IdleActionUSec = Optional(wire.Integer64),
--:     PreparingForShutdown = Optional(Boolean),
--:     PreparingForShutdownWithMetadata = Optional(Map(String, values.Variant)),
--:     PreparingForSleep = Optional(Boolean),
--:     ScheduledShutdown = Optional(Struct_st),
--:     DesignatedMaintenanceTime = Optional(String),
--:     Docked = Optional(Boolean),
--:     LidClosed = Optional(Boolean),
--:     OnExternalPower = Optional(Boolean),
--:     RemoveIPC = Optional(Boolean),
--:     RuntimeDirectorySize = Optional(wire.Integer64),
--:     RuntimeDirectoryInodesMax = Optional(wire.Integer64),
--:     InhibitorsMax = Optional(wire.Integer64),
--:     NCurrentInhibitors = Optional(wire.Integer64),
--:     SessionsMax = Optional(wire.Integer64),
--:     NCurrentSessions = Optional(wire.Integer64),
--:     StopIdleSessionUSec = Optional(wire.Integer64) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local write = {}
local hear = {}
local reading = {}
local writing = {}

function reading.SsussoE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_susso)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:u(), item3 = from:s(), item4 = from:s(), item5 = from:o() }
	--: is(struct, Struct_susso)
	return struct
end

function reading.aSsussoE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_susso))
	local list = wire.items(from, 8, reading.SsussoE)
	--: is(list, List(Struct_susso))
	return list
end

function reading.SsussussbtoE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_sussussbto)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:u(), item3 = from:s(), item4 = from:s(), item5 = from:u(), item6 = from:s(), item7 = from:s(), item8 = from:b(), item9 = from:t(), item10 = from:o() }
	--: is(struct, Struct_sussussbto)
	return struct
end

function reading.aSsussussbtoE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_sussussbto))
	local list = wire.items(from, 8, reading.SsussussbtoE)
	--: is(list, List(Struct_sussussbto))
	return list
end

function reading.SusoE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_uso)
	from:struct()
	local struct = { item1 = from:u(), item2 = from:s(), item3 = from:o() }
	--: is(struct, Struct_uso)
	return struct
end

function reading.aSusoE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_uso))
	local list = wire.items(from, 8, reading.SusoE)
	--: is(list, List(Struct_uso))
	return list
end

function reading.SsoE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_so)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:o() }
	--: is(struct, Struct_so)
	return struct
end

function reading.aSsoE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_so))
	local list = wire.items(from, 8, reading.SsoE)
	--: is(list, List(Struct_so))
	return list
end

function reading.SssssuuE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ssssuu)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s(), item3 = from:s(), item4 = from:s(), item5 = from:u(), item6 = from:u() }
	--: is(struct, Struct_ssssuu)
	return struct
end

function reading.aSssssuuE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_ssssuu))
	local list = wire.items(from, 8, reading.SssssuuE)
	--: is(list, List(Struct_ssssuu))
	return list
end

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, values.Variant))
	local map = wire.map(from, calls.readers.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function reading.SstE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_st)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:t() }
	--: is(struct, Struct_st)
	return struct
end

function writing.SsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_sv)
	--: returns()
	to:struct()
	to:s(value.item1)
	values.write_variant(to, value.item2)
end

function writing.aSsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Struct_sv))
	--: returns()
	wire.write_items(to, 8, value, writing.SsvE)
end

function call.GetSession(object, session_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetSessionAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetSession", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(session_id)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { object_path = from:o() }
		--: is(all, GetSessionAnswer)
		return all
	end, done)
end

function call.GetSessionByPID(object, pid, options, done)
	--: is(object, services.ObjectProxy)
	--: is(pid, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetSessionByPIDAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetSessionByPID", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(pid)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { object_path = from:o() }
		--: is(all, GetSessionByPIDAnswer)
		return all
	end, done)
end

function call.GetUser(object, uid, options, done)
	--: is(object, services.ObjectProxy)
	--: is(uid, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetUserAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetUser", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(uid)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { object_path = from:o() }
		--: is(all, GetUserAnswer)
		return all
	end, done)
end

function call.GetUserByPID(object, pid, options, done)
	--: is(object, services.ObjectProxy)
	--: is(pid, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetUserByPIDAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetUserByPID", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(pid)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { object_path = from:o() }
		--: is(all, GetUserByPIDAnswer)
		return all
	end, done)
end

function call.GetSeat(object, seat_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(seat_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetSeatAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetSeat", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(seat_id)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { object_path = from:o() }
		--: is(all, GetSeatAnswer)
		return all
	end, done)
end

function call.ListSessions(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListSessionsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListSessions", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(susso)", function(from)
		--: is(from, wire.Reader)
		local all = { sessions = reading.aSsussoE(from) }
		--: is(all, ListSessionsAnswer)
		return all
	end, done)
end

function call.ListSessionsEx(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListSessionsExAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListSessionsEx", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(sussussbto)", function(from)
		--: is(from, wire.Reader)
		local all = { sessions = reading.aSsussussbtoE(from) }
		--: is(all, ListSessionsExAnswer)
		return all
	end, done)
end

function call.ListUsers(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListUsersAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListUsers", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(uso)", function(from)
		--: is(from, wire.Reader)
		local all = { users = reading.aSusoE(from) }
		--: is(all, ListUsersAnswer)
		return all
	end, done)
end

function call.ListSeats(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListSeatsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListSeats", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(so)", function(from)
		--: is(from, wire.Reader)
		local all = { seats = reading.aSsoE(from) }
		--: is(all, ListSeatsAnswer)
		return all
	end, done)
end

function call.ListInhibitors(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListInhibitorsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListInhibitors", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(ssssuu)", function(from)
		--: is(from, wire.Reader)
		local all = { inhibitors = reading.aSssssuuE(from) }
		--: is(all, ListInhibitorsAnswer)
		return all
	end, done)
end

function call.CreateSession(object, uid, pid, service, type_, class, desktop, seat_id, vtnr, tty, display, remote, remote_user, remote_host, properties, options, done)
	--: is(object, services.ObjectProxy)
	--: is(uid, Number)
	--: is(pid, Number)
	--: is(service, String)
	--: is(type_, String)
	--: is(class, String)
	--: is(desktop, String)
	--: is(seat_id, String)
	--: is(vtnr, Number)
	--: is(tty, String)
	--: is(display, String)
	--: is(remote, Boolean)
	--: is(remote_user, String)
	--: is(remote_host, String)
	--: is(properties, List(Struct_sv))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CreateSessionAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CreateSession", signature = "uusssssussbssa(sv)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(uid)
		to:u(pid)
		to:s(service)
		to:s(type_)
		to:s(class)
		to:s(desktop)
		to:s(seat_id)
		to:u(vtnr)
		to:s(tty)
		to:s(display)
		to:b(remote)
		to:s(remote_user)
		to:s(remote_host)
		writing.aSsvE(to, properties)
	end }, "soshusub", function(from)
		--: is(from, wire.Reader)
		local all = { session_id = from:s(), object_path = from:o(), runtime_path = from:s(), fifo_fd = from:h(), uid = from:u(), seat_id = from:s(), vtnr = from:u(), existing = from:b() }
		--: is(all, CreateSessionAnswer)
		return all
	end, done)
end

function call.CreateSessionWithPIDFD(object, uid, pidfd, service, type_, class, desktop, seat_id, vtnr, tty, display, remote, remote_user, remote_host, flags, properties, options, done)
	--: is(object, services.ObjectProxy)
	--: is(uid, Number)
	--: is(pidfd, libc.Descriptor)
	--: is(service, String)
	--: is(type_, String)
	--: is(class, String)
	--: is(desktop, String)
	--: is(seat_id, String)
	--: is(vtnr, Number)
	--: is(tty, String)
	--: is(display, String)
	--: is(remote, Boolean)
	--: is(remote_user, String)
	--: is(remote_host, String)
	--: is(flags, wire.Integer64)
	--: is(properties, List(Struct_sv))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CreateSessionWithPIDFDAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CreateSessionWithPIDFD", signature = "uhsssssussbssta(sv)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(uid)
		to:h(pidfd)
		to:s(service)
		to:s(type_)
		to:s(class)
		to:s(desktop)
		to:s(seat_id)
		to:u(vtnr)
		to:s(tty)
		to:s(display)
		to:b(remote)
		to:s(remote_user)
		to:s(remote_host)
		to:t(flags)
		writing.aSsvE(to, properties)
	end }, "soshusub", function(from)
		--: is(from, wire.Reader)
		local all = { session_id = from:s(), object_path = from:o(), runtime_path = from:s(), fifo_fd = from:h(), uid = from:u(), seat_id = from:s(), vtnr = from:u(), existing = from:b() }
		--: is(all, CreateSessionWithPIDFDAnswer)
		return all
	end, done)
end

function call.ReleaseSession(object, session_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ReleaseSession", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(session_id)
	end }, "", calls.read_empty_reply, done)
end

function call.ActivateSession(object, session_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ActivateSession", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(session_id)
	end }, "", calls.read_empty_reply, done)
end

function call.ActivateSessionOnSeat(object, session_id, seat_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_id, String)
	--: is(seat_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ActivateSessionOnSeat", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(session_id)
		to:s(seat_id)
	end }, "", calls.read_empty_reply, done)
end

function call.LockSession(object, session_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "LockSession", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(session_id)
	end }, "", calls.read_empty_reply, done)
end

function call.UnlockSession(object, session_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnlockSession", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(session_id)
	end }, "", calls.read_empty_reply, done)
end

function call.LockSessions(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "LockSessions", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.UnlockSessions(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnlockSessions", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.KillSession(object, session_id, whom, signal_number, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_id, String)
	--: is(whom, String)
	--: is(signal_number, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "KillSession", signature = "ssi", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(session_id)
		to:s(whom)
		to:i(signal_number)
	end }, "", calls.read_empty_reply, done)
end

function call.KillUser(object, uid, signal_number, options, done)
	--: is(object, services.ObjectProxy)
	--: is(uid, Number)
	--: is(signal_number, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "KillUser", signature = "ui", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(uid)
		to:i(signal_number)
	end }, "", calls.read_empty_reply, done)
end

function call.TerminateSession(object, session_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "TerminateSession", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(session_id)
	end }, "", calls.read_empty_reply, done)
end

function call.TerminateUser(object, uid, options, done)
	--: is(object, services.ObjectProxy)
	--: is(uid, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "TerminateUser", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(uid)
	end }, "", calls.read_empty_reply, done)
end

function call.TerminateSeat(object, seat_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(seat_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "TerminateSeat", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(seat_id)
	end }, "", calls.read_empty_reply, done)
end

function call.SetUserLinger(object, uid, enable, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(uid, Number)
	--: is(enable, Boolean)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetUserLinger", signature = "ubb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(uid)
		to:b(enable)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.AttachDevice(object, seat_id, sysfs_path, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(seat_id, String)
	--: is(sysfs_path, String)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AttachDevice", signature = "ssb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(seat_id)
		to:s(sysfs_path)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.FlushDevices(object, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "FlushDevices", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.PowerOff(object, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "PowerOff", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.PowerOffWithFlags(object, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "PowerOffWithFlags", signature = "t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(flags)
	end }, "", calls.read_empty_reply, done)
end

function call.Reboot(object, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Reboot", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.RebootWithFlags(object, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RebootWithFlags", signature = "t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(flags)
	end }, "", calls.read_empty_reply, done)
end

function call.Halt(object, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Halt", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.HaltWithFlags(object, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "HaltWithFlags", signature = "t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(flags)
	end }, "", calls.read_empty_reply, done)
end

function call.Suspend(object, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Suspend", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.SuspendWithFlags(object, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SuspendWithFlags", signature = "t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(flags)
	end }, "", calls.read_empty_reply, done)
end

function call.Hibernate(object, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Hibernate", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.HibernateWithFlags(object, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "HibernateWithFlags", signature = "t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(flags)
	end }, "", calls.read_empty_reply, done)
end

function call.HybridSleep(object, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "HybridSleep", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.HybridSleepWithFlags(object, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "HybridSleepWithFlags", signature = "t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(flags)
	end }, "", calls.read_empty_reply, done)
end

function call.SuspendThenHibernate(object, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SuspendThenHibernate", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.SuspendThenHibernateWithFlags(object, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SuspendThenHibernateWithFlags", signature = "t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(flags)
	end }, "", calls.read_empty_reply, done)
end

function call.Sleep(object, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Sleep", signature = "t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(flags)
	end }, "", calls.read_empty_reply, done)
end

function call.CanPowerOff(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CanPowerOffAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CanPowerOff", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:s() }
		--: is(all, CanPowerOffAnswer)
		return all
	end, done)
end

function call.CanReboot(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CanRebootAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CanReboot", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:s() }
		--: is(all, CanRebootAnswer)
		return all
	end, done)
end

function call.CanHalt(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CanHaltAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CanHalt", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:s() }
		--: is(all, CanHaltAnswer)
		return all
	end, done)
end

function call.CanSuspend(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CanSuspendAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CanSuspend", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:s() }
		--: is(all, CanSuspendAnswer)
		return all
	end, done)
end

function call.CanHibernate(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CanHibernateAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CanHibernate", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:s() }
		--: is(all, CanHibernateAnswer)
		return all
	end, done)
end

function call.CanHybridSleep(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CanHybridSleepAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CanHybridSleep", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:s() }
		--: is(all, CanHybridSleepAnswer)
		return all
	end, done)
end

function call.CanSuspendThenHibernate(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CanSuspendThenHibernateAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CanSuspendThenHibernate", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:s() }
		--: is(all, CanSuspendThenHibernateAnswer)
		return all
	end, done)
end

function call.CanSleep(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CanSleepAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CanSleep", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:s() }
		--: is(all, CanSleepAnswer)
		return all
	end, done)
end

function call.ScheduleShutdown(object, type_, usec, options, done)
	--: is(object, services.ObjectProxy)
	--: is(type_, String)
	--: is(usec, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ScheduleShutdown", signature = "st", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(type_)
		to:t(usec)
	end }, "", calls.read_empty_reply, done)
end

function call.CancelScheduledShutdown(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CancelScheduledShutdownAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CancelScheduledShutdown", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { cancelled = from:b() }
		--: is(all, CancelScheduledShutdownAnswer)
		return all
	end, done)
end

function call.Inhibit(object, what, who, why, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(what, String)
	--: is(who, String)
	--: is(why, String)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(InhibitAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Inhibit", signature = "ssss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(what)
		to:s(who)
		to:s(why)
		to:s(mode)
	end }, "h", function(from)
		--: is(from, wire.Reader)
		local all = { pipe_fd = from:h() }
		--: is(all, InhibitAnswer)
		return all
	end, done)
end

function call.CanRebootParameter(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CanRebootParameterAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CanRebootParameter", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:s() }
		--: is(all, CanRebootParameterAnswer)
		return all
	end, done)
end

function call.SetRebootParameter(object, parameter, options, done)
	--: is(object, services.ObjectProxy)
	--: is(parameter, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetRebootParameter", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(parameter)
	end }, "", calls.read_empty_reply, done)
end

function call.CanRebootToFirmwareSetup(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CanRebootToFirmwareSetupAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CanRebootToFirmwareSetup", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:s() }
		--: is(all, CanRebootToFirmwareSetupAnswer)
		return all
	end, done)
end

function call.SetRebootToFirmwareSetup(object, enable, options, done)
	--: is(object, services.ObjectProxy)
	--: is(enable, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetRebootToFirmwareSetup", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(enable)
	end }, "", calls.read_empty_reply, done)
end

function call.CanRebootToBootLoaderMenu(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CanRebootToBootLoaderMenuAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CanRebootToBootLoaderMenu", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:s() }
		--: is(all, CanRebootToBootLoaderMenuAnswer)
		return all
	end, done)
end

function call.SetRebootToBootLoaderMenu(object, timeout, options, done)
	--: is(object, services.ObjectProxy)
	--: is(timeout, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetRebootToBootLoaderMenu", signature = "t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(timeout)
	end }, "", calls.read_empty_reply, done)
end

function call.CanRebootToBootLoaderEntry(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CanRebootToBootLoaderEntryAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CanRebootToBootLoaderEntry", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:s() }
		--: is(all, CanRebootToBootLoaderEntryAnswer)
		return all
	end, done)
end

function call.SetRebootToBootLoaderEntry(object, boot_loader_entry, options, done)
	--: is(object, services.ObjectProxy)
	--: is(boot_loader_entry, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetRebootToBootLoaderEntry", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(boot_loader_entry)
	end }, "", calls.read_empty_reply, done)
end

function call.SetWallMessage(object, wall_message, enable, options, done)
	--: is(object, services.ObjectProxy)
	--: is(wall_message, String)
	--: is(enable, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetWallMessage", signature = "sb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(wall_message)
		to:b(enable)
	end }, "", calls.read_empty_reply, done)
end

function hear.SecureAttentionKey(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(SecureAttentionKeySignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "SecureAttentionKey", "so", function(from)
		--: is(from, wire.Reader)
		local all = { seat_id = from:s(), object_path = from:o() }
		--: is(all, SecureAttentionKeySignal)
		return all
	end, heard)
end

function hear.SessionNew(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(SessionNewSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "SessionNew", "so", function(from)
		--: is(from, wire.Reader)
		local all = { session_id = from:s(), object_path = from:o() }
		--: is(all, SessionNewSignal)
		return all
	end, heard)
end

function hear.SessionRemoved(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(SessionRemovedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "SessionRemoved", "so", function(from)
		--: is(from, wire.Reader)
		local all = { session_id = from:s(), object_path = from:o() }
		--: is(all, SessionRemovedSignal)
		return all
	end, heard)
end

function hear.UserNew(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(UserNewSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "UserNew", "uo", function(from)
		--: is(from, wire.Reader)
		local all = { uid = from:u(), object_path = from:o() }
		--: is(all, UserNewSignal)
		return all
	end, heard)
end

function hear.UserRemoved(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(UserRemovedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "UserRemoved", "uo", function(from)
		--: is(from, wire.Reader)
		local all = { uid = from:u(), object_path = from:o() }
		--: is(all, UserRemovedSignal)
		return all
	end, heard)
end

function hear.SeatNew(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(SeatNewSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "SeatNew", "so", function(from)
		--: is(from, wire.Reader)
		local all = { seat_id = from:s(), object_path = from:o() }
		--: is(all, SeatNewSignal)
		return all
	end, heard)
end

function hear.SeatRemoved(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(SeatRemovedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "SeatRemoved", "so", function(from)
		--: is(from, wire.Reader)
		local all = { seat_id = from:s(), object_path = from:o() }
		--: is(all, SeatRemovedSignal)
		return all
	end, heard)
end

function hear.PrepareForShutdown(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(PrepareForShutdownSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "PrepareForShutdown", "b", function(from)
		--: is(from, wire.Reader)
		local all = { start = from:b() }
		--: is(all, PrepareForShutdownSignal)
		return all
	end, heard)
end

function hear.PrepareForShutdownWithMetadata(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(PrepareForShutdownWithMetadataSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "PrepareForShutdownWithMetadata", "ba{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { start = from:b(), metadata = reading.aDsvE(from) }
		--: is(all, PrepareForShutdownWithMetadataSignal)
		return all
	end, heard)
end

function hear.PrepareForSleep(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(PrepareForSleepSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "PrepareForSleep", "b", function(from)
		--: is(from, wire.Reader)
		local all = { start = from:b() }
		--: is(all, PrepareForSleepSignal)
		return all
	end, heard)
end

function read.EnableWallMessages(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EnableWallMessages", "b", calls.readers.b, options, done)
end

function write.EnableWallMessages(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "EnableWallMessages", "b", function(to)
		--: is(to, wire.Writer)
		to:b(value)
	end, options, done)
end

function read.WallMessage(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WallMessage", "s", calls.readers.s, options, done)
end

function write.WallMessage(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "WallMessage", "s", function(to)
		--: is(to, wire.Writer)
		to:s(value)
	end, options, done)
end

function read.NAutoVTs(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NAutoVTs", "u", calls.readers.u, options, done)
end

function read.KillOnlyUsers(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "KillOnlyUsers", "as", reading.as, options, done)
end

function read.KillExcludeUsers(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "KillExcludeUsers", "as", reading.as, options, done)
end

function read.KillUserProcesses(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "KillUserProcesses", "b", calls.readers.b, options, done)
end

function read.RebootParameter(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RebootParameter", "s", calls.readers.s, options, done)
end

function read.RebootToFirmwareSetup(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RebootToFirmwareSetup", "b", calls.readers.b, options, done)
end

function read.RebootToBootLoaderMenu(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RebootToBootLoaderMenu", "t", calls.readers.t, options, done)
end

function read.RebootToBootLoaderEntry(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RebootToBootLoaderEntry", "s", calls.readers.s, options, done)
end

function read.BootLoaderEntries(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BootLoaderEntries", "as", reading.as, options, done)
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

function read.BlockInhibited(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BlockInhibited", "s", calls.readers.s, options, done)
end

function read.BlockWeakInhibited(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BlockWeakInhibited", "s", calls.readers.s, options, done)
end

function read.DelayInhibited(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DelayInhibited", "s", calls.readers.s, options, done)
end

function read.InhibitDelayMaxUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InhibitDelayMaxUSec", "t", calls.readers.t, options, done)
end

function read.UserStopDelayUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UserStopDelayUSec", "t", calls.readers.t, options, done)
end

function read.SleepOperation(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SleepOperation", "as", reading.as, options, done)
end

function read.HandlePowerKey(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HandlePowerKey", "s", calls.readers.s, options, done)
end

function read.HandlePowerKeyLongPress(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HandlePowerKeyLongPress", "s", calls.readers.s, options, done)
end

function read.HandleRebootKey(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HandleRebootKey", "s", calls.readers.s, options, done)
end

function read.HandleRebootKeyLongPress(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HandleRebootKeyLongPress", "s", calls.readers.s, options, done)
end

function read.HandleSuspendKey(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HandleSuspendKey", "s", calls.readers.s, options, done)
end

function read.HandleSuspendKeyLongPress(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HandleSuspendKeyLongPress", "s", calls.readers.s, options, done)
end

function read.HandleHibernateKey(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HandleHibernateKey", "s", calls.readers.s, options, done)
end

function read.HandleHibernateKeyLongPress(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HandleHibernateKeyLongPress", "s", calls.readers.s, options, done)
end

function read.HandleLidSwitch(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HandleLidSwitch", "s", calls.readers.s, options, done)
end

function read.HandleLidSwitchExternalPower(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HandleLidSwitchExternalPower", "s", calls.readers.s, options, done)
end

function read.HandleLidSwitchDocked(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HandleLidSwitchDocked", "s", calls.readers.s, options, done)
end

function read.HandleSecureAttentionKey(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HandleSecureAttentionKey", "s", calls.readers.s, options, done)
end

function read.HoldoffTimeoutUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HoldoffTimeoutUSec", "t", calls.readers.t, options, done)
end

function read.IdleAction(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IdleAction", "s", calls.readers.s, options, done)
end

function read.IdleActionUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IdleActionUSec", "t", calls.readers.t, options, done)
end

function read.PreparingForShutdown(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PreparingForShutdown", "b", calls.readers.b, options, done)
end

function read.PreparingForShutdownWithMetadata(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Map(String, values.Variant)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PreparingForShutdownWithMetadata", "a{sv}", reading.aDsvE, options, done)
end

function read.PreparingForSleep(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PreparingForSleep", "b", calls.readers.b, options, done)
end

function read.ScheduledShutdown(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_st), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ScheduledShutdown", "(st)", reading.SstE, options, done)
end

function read.DesignatedMaintenanceTime(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DesignatedMaintenanceTime", "s", calls.readers.s, options, done)
end

function read.Docked(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Docked", "b", calls.readers.b, options, done)
end

function read.LidClosed(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LidClosed", "b", calls.readers.b, options, done)
end

function read.OnExternalPower(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OnExternalPower", "b", calls.readers.b, options, done)
end

function read.RemoveIPC(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RemoveIPC", "b", calls.readers.b, options, done)
end

function read.RuntimeDirectorySize(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RuntimeDirectorySize", "t", calls.readers.t, options, done)
end

function read.RuntimeDirectoryInodesMax(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RuntimeDirectoryInodesMax", "t", calls.readers.t, options, done)
end

function read.InhibitorsMax(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InhibitorsMax", "t", calls.readers.t, options, done)
end

function read.NCurrentInhibitors(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NCurrentInhibitors", "t", calls.readers.t, options, done)
end

function read.SessionsMax(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SessionsMax", "t", calls.readers.t, options, done)
end

function read.NCurrentSessions(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NCurrentSessions", "t", calls.readers.t, options, done)
end

function read.StopIdleSessionUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StopIdleSessionUSec", "t", calls.readers.t, options, done)
end

local ROWS = {
	["EnableWallMessages"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EnableWallMessages = from:b()
	end },
	["WallMessage"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WallMessage = from:s()
	end },
	["NAutoVTs"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NAutoVTs = from:u()
	end },
	["KillOnlyUsers"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.KillOnlyUsers = reading.as(from)
	end },
	["KillExcludeUsers"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.KillExcludeUsers = reading.as(from)
	end },
	["KillUserProcesses"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.KillUserProcesses = from:b()
	end },
	["RebootParameter"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RebootParameter = from:s()
	end },
	["RebootToFirmwareSetup"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RebootToFirmwareSetup = from:b()
	end },
	["RebootToBootLoaderMenu"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RebootToBootLoaderMenu = from:t()
	end },
	["RebootToBootLoaderEntry"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RebootToBootLoaderEntry = from:s()
	end },
	["BootLoaderEntries"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BootLoaderEntries = reading.as(from)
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
	["BlockInhibited"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BlockInhibited = from:s()
	end },
	["BlockWeakInhibited"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BlockWeakInhibited = from:s()
	end },
	["DelayInhibited"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DelayInhibited = from:s()
	end },
	["InhibitDelayMaxUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InhibitDelayMaxUSec = from:t()
	end },
	["UserStopDelayUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UserStopDelayUSec = from:t()
	end },
	["SleepOperation"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SleepOperation = reading.as(from)
	end },
	["HandlePowerKey"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HandlePowerKey = from:s()
	end },
	["HandlePowerKeyLongPress"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HandlePowerKeyLongPress = from:s()
	end },
	["HandleRebootKey"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HandleRebootKey = from:s()
	end },
	["HandleRebootKeyLongPress"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HandleRebootKeyLongPress = from:s()
	end },
	["HandleSuspendKey"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HandleSuspendKey = from:s()
	end },
	["HandleSuspendKeyLongPress"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HandleSuspendKeyLongPress = from:s()
	end },
	["HandleHibernateKey"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HandleHibernateKey = from:s()
	end },
	["HandleHibernateKeyLongPress"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HandleHibernateKeyLongPress = from:s()
	end },
	["HandleLidSwitch"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HandleLidSwitch = from:s()
	end },
	["HandleLidSwitchExternalPower"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HandleLidSwitchExternalPower = from:s()
	end },
	["HandleLidSwitchDocked"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HandleLidSwitchDocked = from:s()
	end },
	["HandleSecureAttentionKey"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HandleSecureAttentionKey = from:s()
	end },
	["HoldoffTimeoutUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HoldoffTimeoutUSec = from:t()
	end },
	["IdleAction"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IdleAction = from:s()
	end },
	["IdleActionUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IdleActionUSec = from:t()
	end },
	["PreparingForShutdown"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PreparingForShutdown = from:b()
	end },
	["PreparingForShutdownWithMetadata"] = { signature = "a{sv}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PreparingForShutdownWithMetadata = reading.aDsvE(from)
	end },
	["PreparingForSleep"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PreparingForSleep = from:b()
	end },
	["ScheduledShutdown"] = { signature = "(st)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ScheduledShutdown = reading.SstE(from)
	end },
	["DesignatedMaintenanceTime"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DesignatedMaintenanceTime = from:s()
	end },
	["Docked"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Docked = from:b()
	end },
	["LidClosed"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LidClosed = from:b()
	end },
	["OnExternalPower"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OnExternalPower = from:b()
	end },
	["RemoveIPC"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RemoveIPC = from:b()
	end },
	["RuntimeDirectorySize"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RuntimeDirectorySize = from:t()
	end },
	["RuntimeDirectoryInodesMax"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RuntimeDirectoryInodesMax = from:t()
	end },
	["InhibitorsMax"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InhibitorsMax = from:t()
	end },
	["NCurrentInhibitors"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NCurrentInhibitors = from:t()
	end },
	["SessionsMax"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SessionsMax = from:t()
	end },
	["NCurrentSessions"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NCurrentSessions = from:t()
	end },
	["StopIdleSessionUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StopIdleSessionUSec = from:t()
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
		EnableWallMessages = calls.newer(all.EnableWallMessages, old.EnableWallMessages),
		WallMessage = calls.newer(all.WallMessage, old.WallMessage),
		NAutoVTs = calls.newer(all.NAutoVTs, old.NAutoVTs),
		KillOnlyUsers = calls.newer(all.KillOnlyUsers, old.KillOnlyUsers),
		KillExcludeUsers = calls.newer(all.KillExcludeUsers, old.KillExcludeUsers),
		KillUserProcesses = calls.newer(all.KillUserProcesses, old.KillUserProcesses),
		RebootParameter = calls.newer(all.RebootParameter, old.RebootParameter),
		RebootToFirmwareSetup = calls.newer(all.RebootToFirmwareSetup, old.RebootToFirmwareSetup),
		RebootToBootLoaderMenu = calls.newer(all.RebootToBootLoaderMenu, old.RebootToBootLoaderMenu),
		RebootToBootLoaderEntry = calls.newer(all.RebootToBootLoaderEntry, old.RebootToBootLoaderEntry),
		BootLoaderEntries = calls.newer(all.BootLoaderEntries, old.BootLoaderEntries),
		IdleHint = calls.newer(all.IdleHint, old.IdleHint),
		IdleSinceHint = calls.newer(all.IdleSinceHint, old.IdleSinceHint),
		IdleSinceHintMonotonic = calls.newer(all.IdleSinceHintMonotonic, old.IdleSinceHintMonotonic),
		BlockInhibited = calls.newer(all.BlockInhibited, old.BlockInhibited),
		BlockWeakInhibited = calls.newer(all.BlockWeakInhibited, old.BlockWeakInhibited),
		DelayInhibited = calls.newer(all.DelayInhibited, old.DelayInhibited),
		InhibitDelayMaxUSec = calls.newer(all.InhibitDelayMaxUSec, old.InhibitDelayMaxUSec),
		UserStopDelayUSec = calls.newer(all.UserStopDelayUSec, old.UserStopDelayUSec),
		SleepOperation = calls.newer(all.SleepOperation, old.SleepOperation),
		HandlePowerKey = calls.newer(all.HandlePowerKey, old.HandlePowerKey),
		HandlePowerKeyLongPress = calls.newer(all.HandlePowerKeyLongPress, old.HandlePowerKeyLongPress),
		HandleRebootKey = calls.newer(all.HandleRebootKey, old.HandleRebootKey),
		HandleRebootKeyLongPress = calls.newer(all.HandleRebootKeyLongPress, old.HandleRebootKeyLongPress),
		HandleSuspendKey = calls.newer(all.HandleSuspendKey, old.HandleSuspendKey),
		HandleSuspendKeyLongPress = calls.newer(all.HandleSuspendKeyLongPress, old.HandleSuspendKeyLongPress),
		HandleHibernateKey = calls.newer(all.HandleHibernateKey, old.HandleHibernateKey),
		HandleHibernateKeyLongPress = calls.newer(all.HandleHibernateKeyLongPress, old.HandleHibernateKeyLongPress),
		HandleLidSwitch = calls.newer(all.HandleLidSwitch, old.HandleLidSwitch),
		HandleLidSwitchExternalPower = calls.newer(all.HandleLidSwitchExternalPower, old.HandleLidSwitchExternalPower),
		HandleLidSwitchDocked = calls.newer(all.HandleLidSwitchDocked, old.HandleLidSwitchDocked),
		HandleSecureAttentionKey = calls.newer(all.HandleSecureAttentionKey, old.HandleSecureAttentionKey),
		HoldoffTimeoutUSec = calls.newer(all.HoldoffTimeoutUSec, old.HoldoffTimeoutUSec),
		IdleAction = calls.newer(all.IdleAction, old.IdleAction),
		IdleActionUSec = calls.newer(all.IdleActionUSec, old.IdleActionUSec),
		PreparingForShutdown = calls.newer(all.PreparingForShutdown, old.PreparingForShutdown),
		PreparingForShutdownWithMetadata = calls.newer(all.PreparingForShutdownWithMetadata, old.PreparingForShutdownWithMetadata),
		PreparingForSleep = calls.newer(all.PreparingForSleep, old.PreparingForSleep),
		ScheduledShutdown = calls.newer(all.ScheduledShutdown, old.ScheduledShutdown),
		DesignatedMaintenanceTime = calls.newer(all.DesignatedMaintenanceTime, old.DesignatedMaintenanceTime),
		Docked = calls.newer(all.Docked, old.Docked),
		LidClosed = calls.newer(all.LidClosed, old.LidClosed),
		OnExternalPower = calls.newer(all.OnExternalPower, old.OnExternalPower),
		RemoveIPC = calls.newer(all.RemoveIPC, old.RemoveIPC),
		RuntimeDirectorySize = calls.newer(all.RuntimeDirectorySize, old.RuntimeDirectorySize),
		RuntimeDirectoryInodesMax = calls.newer(all.RuntimeDirectoryInodesMax, old.RuntimeDirectoryInodesMax),
		InhibitorsMax = calls.newer(all.InhibitorsMax, old.InhibitorsMax),
		NCurrentInhibitors = calls.newer(all.NCurrentInhibitors, old.NCurrentInhibitors),
		SessionsMax = calls.newer(all.SessionsMax, old.SessionsMax),
		NCurrentSessions = calls.newer(all.NCurrentSessions, old.NCurrentSessions),
		StopIdleSessionUSec = calls.newer(all.StopIdleSessionUSec, old.StopIdleSessionUSec)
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

return { call = call, read = read, write = write, hear = hear, NAME = NAME, follow = follow }
