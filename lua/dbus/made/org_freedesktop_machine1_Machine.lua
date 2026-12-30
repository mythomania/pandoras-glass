-- org.freedesktop.machine1.Machine, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.machine1.Machine.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
-- Nobody is told when these properties change: State
local calls = require("dbus.calls")
local libc = require("c.libc")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.machine1.Machine"

--: Struct_iay = { item1 = Number, item2 = String }
--: GetAddressesAnswer = { addresses = List(Struct_iay) }
--: GetSSHInfoAnswer = { ssh_address = String, ssh_private_key_path = String }
--: GetOSReleaseAnswer = { fields = Map(String, String) }
--: GetUIDShiftAnswer = { shift = Number }
--: OpenPTYAnswer = { pty = libc.Descriptor, pty_path = String }
--: OpenLoginAnswer = { pty = libc.Descriptor, pty_path = String }
--: OpenShellAnswer = { pty = libc.Descriptor, pty_path = String }
--: OpenRootDirectoryAnswer = { fd = libc.Descriptor }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Name = Optional(String),
--:     Id = Optional(String),
--:     Timestamp = Optional(wire.Integer64),
--:     TimestampMonotonic = Optional(wire.Integer64),
--:     Service = Optional(String),
--:     Unit = Optional(String),
--:     Subgroup = Optional(String),
--:     Leader = Optional(Number),
--:     LeaderPIDFDId = Optional(wire.Integer64),
--:     Supervisor = Optional(Number),
--:     SupervisorPIDFDId = Optional(wire.Integer64),
--:     Class = Optional(String),
--:     RootDirectory = Optional(String),
--:     NetworkInterfaces = Optional(List(Number)),
--:     VSockCID = Optional(Number),
--:     SSHAddress = Optional(String),
--:     SSHPrivateKeyPath = Optional(String),
--:     State = Optional(String),
--:     UID = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}
local writing = {}

function reading.SiayE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_iay)
	from:struct()
	local struct = { item1 = from:i(), item2 = from:ay() }
	--: is(struct, Struct_iay)
	return struct
end

function reading.aSiayE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_iay))
	local list = wire.items(from, 8, reading.SiayE)
	--: is(list, List(Struct_iay))
	return list
end

function reading.aDssE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, String))
	local map = wire.map(from, calls.readers.s, calls.readers.s)
	--: is(map, Map(String, String))
	return map
end

function reading.ai(from)
	--: is(from, wire.Reader)
	--: returns(List(Number))
	local list = wire.items(from, 4, calls.readers.i)
	--: is(list, List(Number))
	return list
end

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function call.Terminate(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Terminate", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Kill(object, whom, signal, options, done)
	--: is(object, services.ObjectProxy)
	--: is(whom, String)
	--: is(signal, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Kill", signature = "si", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(whom)
		to:i(signal)
	end }, "", calls.read_empty_reply, done)
end

function call.GetAddresses(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetAddressesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetAddresses", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(iay)", function(from)
		--: is(from, wire.Reader)
		local all = { addresses = reading.aSiayE(from) }
		--: is(all, GetAddressesAnswer)
		return all
	end, done)
end

function call.GetSSHInfo(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetSSHInfoAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetSSHInfo", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "ss", function(from)
		--: is(from, wire.Reader)
		local all = { ssh_address = from:s(), ssh_private_key_path = from:s() }
		--: is(all, GetSSHInfoAnswer)
		return all
	end, done)
end

function call.GetOSRelease(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetOSReleaseAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetOSRelease", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a{ss}", function(from)
		--: is(from, wire.Reader)
		local all = { fields = reading.aDssE(from) }
		--: is(all, GetOSReleaseAnswer)
		return all
	end, done)
end

function call.GetUIDShift(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetUIDShiftAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetUIDShift", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "u", function(from)
		--: is(from, wire.Reader)
		local all = { shift = from:u() }
		--: is(all, GetUIDShiftAnswer)
		return all
	end, done)
end

function call.OpenPTY(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(OpenPTYAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "OpenPTY", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "hs", function(from)
		--: is(from, wire.Reader)
		local all = { pty = from:h(), pty_path = from:s() }
		--: is(all, OpenPTYAnswer)
		return all
	end, done)
end

function call.OpenLogin(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(OpenLoginAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "OpenLogin", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "hs", function(from)
		--: is(from, wire.Reader)
		local all = { pty = from:h(), pty_path = from:s() }
		--: is(all, OpenLoginAnswer)
		return all
	end, done)
end

function call.OpenShell(object, user, path, args, environment, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user, String)
	--: is(path, String)
	--: is(args, List(String))
	--: is(environment, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(OpenShellAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "OpenShell", signature = "ssasas", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user)
		to:s(path)
		writing.as(to, args)
		writing.as(to, environment)
	end }, "hs", function(from)
		--: is(from, wire.Reader)
		local all = { pty = from:h(), pty_path = from:s() }
		--: is(all, OpenShellAnswer)
		return all
	end, done)
end

function call.BindMount(object, source, destination, read_only, mkdir, options, done)
	--: is(object, services.ObjectProxy)
	--: is(source, String)
	--: is(destination, String)
	--: is(read_only, Boolean)
	--: is(mkdir, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "BindMount", signature = "ssbb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(source)
		to:s(destination)
		to:b(read_only)
		to:b(mkdir)
	end }, "", calls.read_empty_reply, done)
end

function call.CopyFrom(object, source, destination, options, done)
	--: is(object, services.ObjectProxy)
	--: is(source, String)
	--: is(destination, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CopyFrom", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(source)
		to:s(destination)
	end }, "", calls.read_empty_reply, done)
end

function call.CopyTo(object, source, destination, options, done)
	--: is(object, services.ObjectProxy)
	--: is(source, String)
	--: is(destination, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CopyTo", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(source)
		to:s(destination)
	end }, "", calls.read_empty_reply, done)
end

function call.CopyFromWithFlags(object, source, destination, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(source, String)
	--: is(destination, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CopyFromWithFlags", signature = "sst", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(source)
		to:s(destination)
		to:t(flags)
	end }, "", calls.read_empty_reply, done)
end

function call.CopyToWithFlags(object, source, destination, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(source, String)
	--: is(destination, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CopyToWithFlags", signature = "sst", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(source)
		to:s(destination)
		to:t(flags)
	end }, "", calls.read_empty_reply, done)
end

function call.OpenRootDirectory(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(OpenRootDirectoryAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "OpenRootDirectory", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "h", function(from)
		--: is(from, wire.Reader)
		local all = { fd = from:h() }
		--: is(all, OpenRootDirectoryAnswer)
		return all
	end, done)
end

function read.Name(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Name", "s", calls.readers.s, options, done)
end

function read.Id(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Id", "ay", calls.readers.ay, options, done)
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

function read.Service(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Service", "s", calls.readers.s, options, done)
end

function read.Unit(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Unit", "s", calls.readers.s, options, done)
end

function read.Subgroup(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Subgroup", "s", calls.readers.s, options, done)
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

function read.Supervisor(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Supervisor", "u", calls.readers.u, options, done)
end

function read.SupervisorPIDFDId(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SupervisorPIDFDId", "t", calls.readers.t, options, done)
end

function read.Class(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Class", "s", calls.readers.s, options, done)
end

function read.RootDirectory(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RootDirectory", "s", calls.readers.s, options, done)
end

function read.NetworkInterfaces(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Number)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NetworkInterfaces", "ai", reading.ai, options, done)
end

function read.VSockCID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "VSockCID", "u", calls.readers.u, options, done)
end

function read.SSHAddress(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SSHAddress", "s", calls.readers.s, options, done)
end

function read.SSHPrivateKeyPath(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SSHPrivateKeyPath", "s", calls.readers.s, options, done)
end

function read.State(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "State", "s", calls.readers.s, options, done)
end

function read.UID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UID", "u", calls.readers.u, options, done)
end

local ROWS = {
	["Name"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Name = from:s()
	end },
	["Id"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Id = from:ay()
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
	["Service"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Service = from:s()
	end },
	["Unit"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Unit = from:s()
	end },
	["Subgroup"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Subgroup = from:s()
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
	["Supervisor"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Supervisor = from:u()
	end },
	["SupervisorPIDFDId"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SupervisorPIDFDId = from:t()
	end },
	["Class"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Class = from:s()
	end },
	["RootDirectory"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RootDirectory = from:s()
	end },
	["NetworkInterfaces"] = { signature = "ai", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NetworkInterfaces = reading.ai(from)
	end },
	["VSockCID"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.VSockCID = from:u()
	end },
	["SSHAddress"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SSHAddress = from:s()
	end },
	["SSHPrivateKeyPath"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SSHPrivateKeyPath = from:s()
	end },
	["State"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.State = from:s()
	end },
	["UID"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UID = from:u()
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
		Name = calls.newer(all.Name, old.Name),
		Id = calls.newer(all.Id, old.Id),
		Timestamp = calls.newer(all.Timestamp, old.Timestamp),
		TimestampMonotonic = calls.newer(all.TimestampMonotonic, old.TimestampMonotonic),
		Service = calls.newer(all.Service, old.Service),
		Unit = calls.newer(all.Unit, old.Unit),
		Subgroup = calls.newer(all.Subgroup, old.Subgroup),
		Leader = calls.newer(all.Leader, old.Leader),
		LeaderPIDFDId = calls.newer(all.LeaderPIDFDId, old.LeaderPIDFDId),
		Supervisor = calls.newer(all.Supervisor, old.Supervisor),
		SupervisorPIDFDId = calls.newer(all.SupervisorPIDFDId, old.SupervisorPIDFDId),
		Class = calls.newer(all.Class, old.Class),
		RootDirectory = calls.newer(all.RootDirectory, old.RootDirectory),
		NetworkInterfaces = calls.newer(all.NetworkInterfaces, old.NetworkInterfaces),
		VSockCID = calls.newer(all.VSockCID, old.VSockCID),
		SSHAddress = calls.newer(all.SSHAddress, old.SSHAddress),
		SSHPrivateKeyPath = calls.newer(all.SSHPrivateKeyPath, old.SSHPrivateKeyPath),
		State = calls.newer(all.State, old.State),
		UID = calls.newer(all.UID, old.UID)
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
