-- org.freedesktop.machine1.Manager, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.machine1.Manager.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
-- Nobody is told when these properties change: PoolPath PoolUsage PoolLimit
local calls = require("dbus.calls")
local libc = require("c.libc")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.machine1.Manager"

--: GetMachineAnswer = { machine = String }
--: GetImageAnswer = { image = String }
--: GetMachineByPIDAnswer = { machine = String }
--: Struct_ssso = { item1 = String, item2 = String, item3 = String, item4 = String }
--: ListMachinesAnswer = { machines = List(Struct_ssso) }
--: Struct_ssbttto = { item1 = String, item2 = String, item3 = Boolean, item4 = wire.Integer64, item5 = wire.Integer64, item6 = wire.Integer64, item7 = String }
--: ListImagesAnswer = { images = List(Struct_ssbttto) }
--: Struct_sv = { item1 = String, item2 = values.Variant }
--: CreateMachineAnswer = { path = String }
--: CreateMachineWithNetworkAnswer = { path = String }
--: CreateMachineExAnswer = { path = String }
--: RegisterMachineAnswer = { path = String }
--: RegisterMachineWithNetworkAnswer = { path = String }
--: RegisterMachineExAnswer = { path = String }
--: Struct_iay = { item1 = Number, item2 = String }
--: GetMachineAddressesAnswer = { addresses = List(Struct_iay) }
--: GetMachineSSHInfoAnswer = { ssh_address = String, ssh_private_key_path = String }
--: GetMachineOSReleaseAnswer = { fields = Map(String, String) }
--: OpenMachinePTYAnswer = { pty = libc.Descriptor, pty_path = String }
--: OpenMachineLoginAnswer = { pty = libc.Descriptor, pty_path = String }
--: OpenMachineShellAnswer = { pty = libc.Descriptor, pty_path = String }
--: OpenMachineRootDirectoryAnswer = { fd = libc.Descriptor }
--: GetMachineUIDShiftAnswer = { shift = Number }
--: GetImageHostnameAnswer = { hostname = String }
--: GetImageMachineIDAnswer = { id = String }
--: GetImageMachineInfoAnswer = { machine_info = Map(String, String) }
--: GetImageOSReleaseAnswer = { os_release = Map(String, String) }
--: Struct_st = { item1 = String, item2 = wire.Integer64 }
--: CleanPoolAnswer = { images = List(Struct_st) }
--: MapFromMachineUserAnswer = { uid_outer = Number }
--: MapToMachineUserAnswer = { machine_name = String, machine_path = String, uid_inner = Number }
--: MapFromMachineGroupAnswer = { gid_outer = Number }
--: MapToMachineGroupAnswer = { machine_name = String, machine_path = String, gid_inner = Number }
--: MachineNewSignal = { machine = String, path = String }
--: MachineRemovedSignal = { machine = String, path = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { PoolPath = Optional(String),
--:     PoolUsage = Optional(wire.Integer64),
--:     PoolLimit = Optional(wire.Integer64) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}
local reading = {}
local writing = {}

function reading.SsssoE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ssso)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s(), item3 = from:s(), item4 = from:o() }
	--: is(struct, Struct_ssso)
	return struct
end

function reading.aSsssoE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_ssso))
	local list = wire.items(from, 8, reading.SsssoE)
	--: is(list, List(Struct_ssso))
	return list
end

function reading.SssbtttoE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ssbttto)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s(), item3 = from:b(), item4 = from:t(), item5 = from:t(), item6 = from:t(), item7 = from:o() }
	--: is(struct, Struct_ssbttto)
	return struct
end

function reading.aSssbtttoE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_ssbttto))
	local list = wire.items(from, 8, reading.SssbtttoE)
	--: is(list, List(Struct_ssbttto))
	return list
end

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

function reading.SstE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_st)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:t() }
	--: is(struct, Struct_st)
	return struct
end

function reading.aSstE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_st))
	local list = wire.items(from, 8, reading.SstE)
	--: is(list, List(Struct_st))
	return list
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

function writing.ai(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Number))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.i)
end

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function call.GetMachine(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetMachineAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetMachine", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { machine = from:o() }
		--: is(all, GetMachineAnswer)
		return all
	end, done)
end

function call.GetImage(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetImageAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetImage", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { image = from:o() }
		--: is(all, GetImageAnswer)
		return all
	end, done)
end

function call.GetMachineByPID(object, pid, options, done)
	--: is(object, services.ObjectProxy)
	--: is(pid, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetMachineByPIDAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetMachineByPID", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(pid)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { machine = from:o() }
		--: is(all, GetMachineByPIDAnswer)
		return all
	end, done)
end

function call.ListMachines(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListMachinesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListMachines", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(ssso)", function(from)
		--: is(from, wire.Reader)
		local all = { machines = reading.aSsssoE(from) }
		--: is(all, ListMachinesAnswer)
		return all
	end, done)
end

function call.ListImages(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListImagesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListImages", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(ssbttto)", function(from)
		--: is(from, wire.Reader)
		local all = { images = reading.aSssbtttoE(from) }
		--: is(all, ListImagesAnswer)
		return all
	end, done)
end

function call.CreateMachine(object, name, id, service, class, leader, root_directory, scope_properties, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(id, String)
	--: is(service, String)
	--: is(class, String)
	--: is(leader, Number)
	--: is(root_directory, String)
	--: is(scope_properties, List(Struct_sv))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CreateMachineAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CreateMachine", signature = "sayssusa(sv)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:ay(id)
		to:s(service)
		to:s(class)
		to:u(leader)
		to:s(root_directory)
		writing.aSsvE(to, scope_properties)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o() }
		--: is(all, CreateMachineAnswer)
		return all
	end, done)
end

function call.CreateMachineWithNetwork(object, name, id, service, class, leader, root_directory, ifindices, scope_properties, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(id, String)
	--: is(service, String)
	--: is(class, String)
	--: is(leader, Number)
	--: is(root_directory, String)
	--: is(ifindices, List(Number))
	--: is(scope_properties, List(Struct_sv))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CreateMachineWithNetworkAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CreateMachineWithNetwork", signature = "sayssusaia(sv)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:ay(id)
		to:s(service)
		to:s(class)
		to:u(leader)
		to:s(root_directory)
		writing.ai(to, ifindices)
		writing.aSsvE(to, scope_properties)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o() }
		--: is(all, CreateMachineWithNetworkAnswer)
		return all
	end, done)
end

function call.CreateMachineEx(object, name, properties, scope_properties, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(properties, List(Struct_sv))
	--: is(scope_properties, List(Struct_sv))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CreateMachineExAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CreateMachineEx", signature = "sa(sv)a(sv)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		writing.aSsvE(to, properties)
		writing.aSsvE(to, scope_properties)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o() }
		--: is(all, CreateMachineExAnswer)
		return all
	end, done)
end

function call.RegisterMachine(object, name, id, service, class, leader, root_directory, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(id, String)
	--: is(service, String)
	--: is(class, String)
	--: is(leader, Number)
	--: is(root_directory, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(RegisterMachineAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RegisterMachine", signature = "sayssus", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:ay(id)
		to:s(service)
		to:s(class)
		to:u(leader)
		to:s(root_directory)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o() }
		--: is(all, RegisterMachineAnswer)
		return all
	end, done)
end

function call.RegisterMachineWithNetwork(object, name, id, service, class, leader, root_directory, ifindices, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(id, String)
	--: is(service, String)
	--: is(class, String)
	--: is(leader, Number)
	--: is(root_directory, String)
	--: is(ifindices, List(Number))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(RegisterMachineWithNetworkAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RegisterMachineWithNetwork", signature = "sayssusai", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:ay(id)
		to:s(service)
		to:s(class)
		to:u(leader)
		to:s(root_directory)
		writing.ai(to, ifindices)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o() }
		--: is(all, RegisterMachineWithNetworkAnswer)
		return all
	end, done)
end

function call.RegisterMachineEx(object, name, properties, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(properties, List(Struct_sv))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(RegisterMachineExAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RegisterMachineEx", signature = "sa(sv)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		writing.aSsvE(to, properties)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o() }
		--: is(all, RegisterMachineExAnswer)
		return all
	end, done)
end

function call.UnregisterMachine(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnregisterMachine", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "", calls.read_empty_reply, done)
end

function call.TerminateMachine(object, id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "TerminateMachine", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(id)
	end }, "", calls.read_empty_reply, done)
end

function call.KillMachine(object, name, whom, signal, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(whom, String)
	--: is(signal, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "KillMachine", signature = "ssi", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(whom)
		to:i(signal)
	end }, "", calls.read_empty_reply, done)
end

function call.GetMachineAddresses(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetMachineAddressesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetMachineAddresses", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "a(iay)", function(from)
		--: is(from, wire.Reader)
		local all = { addresses = reading.aSiayE(from) }
		--: is(all, GetMachineAddressesAnswer)
		return all
	end, done)
end

function call.GetMachineSSHInfo(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetMachineSSHInfoAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetMachineSSHInfo", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "ss", function(from)
		--: is(from, wire.Reader)
		local all = { ssh_address = from:s(), ssh_private_key_path = from:s() }
		--: is(all, GetMachineSSHInfoAnswer)
		return all
	end, done)
end

function call.GetMachineOSRelease(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetMachineOSReleaseAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetMachineOSRelease", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "a{ss}", function(from)
		--: is(from, wire.Reader)
		local all = { fields = reading.aDssE(from) }
		--: is(all, GetMachineOSReleaseAnswer)
		return all
	end, done)
end

function call.OpenMachinePTY(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(OpenMachinePTYAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "OpenMachinePTY", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "hs", function(from)
		--: is(from, wire.Reader)
		local all = { pty = from:h(), pty_path = from:s() }
		--: is(all, OpenMachinePTYAnswer)
		return all
	end, done)
end

function call.OpenMachineLogin(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(OpenMachineLoginAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "OpenMachineLogin", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "hs", function(from)
		--: is(from, wire.Reader)
		local all = { pty = from:h(), pty_path = from:s() }
		--: is(all, OpenMachineLoginAnswer)
		return all
	end, done)
end

function call.OpenMachineShell(object, name, user, path, args, environment, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(user, String)
	--: is(path, String)
	--: is(args, List(String))
	--: is(environment, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(OpenMachineShellAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "OpenMachineShell", signature = "sssasas", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(user)
		to:s(path)
		writing.as(to, args)
		writing.as(to, environment)
	end }, "hs", function(from)
		--: is(from, wire.Reader)
		local all = { pty = from:h(), pty_path = from:s() }
		--: is(all, OpenMachineShellAnswer)
		return all
	end, done)
end

function call.BindMountMachine(object, name, source, destination, read_only, mkdir, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(source, String)
	--: is(destination, String)
	--: is(read_only, Boolean)
	--: is(mkdir, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "BindMountMachine", signature = "sssbb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(source)
		to:s(destination)
		to:b(read_only)
		to:b(mkdir)
	end }, "", calls.read_empty_reply, done)
end

function call.CopyFromMachine(object, name, source, destination, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(source, String)
	--: is(destination, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CopyFromMachine", signature = "sss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(source)
		to:s(destination)
	end }, "", calls.read_empty_reply, done)
end

function call.CopyToMachine(object, name, source, destination, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(source, String)
	--: is(destination, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CopyToMachine", signature = "sss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(source)
		to:s(destination)
	end }, "", calls.read_empty_reply, done)
end

function call.CopyFromMachineWithFlags(object, name, source, destination, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(source, String)
	--: is(destination, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CopyFromMachineWithFlags", signature = "ssst", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(source)
		to:s(destination)
		to:t(flags)
	end }, "", calls.read_empty_reply, done)
end

function call.CopyToMachineWithFlags(object, name, source, destination, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(source, String)
	--: is(destination, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CopyToMachineWithFlags", signature = "ssst", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(source)
		to:s(destination)
		to:t(flags)
	end }, "", calls.read_empty_reply, done)
end

function call.OpenMachineRootDirectory(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(OpenMachineRootDirectoryAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "OpenMachineRootDirectory", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "h", function(from)
		--: is(from, wire.Reader)
		local all = { fd = from:h() }
		--: is(all, OpenMachineRootDirectoryAnswer)
		return all
	end, done)
end

function call.GetMachineUIDShift(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetMachineUIDShiftAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetMachineUIDShift", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "u", function(from)
		--: is(from, wire.Reader)
		local all = { shift = from:u() }
		--: is(all, GetMachineUIDShiftAnswer)
		return all
	end, done)
end

function call.RemoveImage(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RemoveImage", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "", calls.read_empty_reply, done)
end

function call.RenameImage(object, name, new_name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(new_name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RenameImage", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(new_name)
	end }, "", calls.read_empty_reply, done)
end

function call.CloneImage(object, name, new_name, read_only, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(new_name, String)
	--: is(read_only, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CloneImage", signature = "ssb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(new_name)
		to:b(read_only)
	end }, "", calls.read_empty_reply, done)
end

function call.MarkImageReadOnly(object, name, read_only, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(read_only, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "MarkImageReadOnly", signature = "sb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:b(read_only)
	end }, "", calls.read_empty_reply, done)
end

function call.GetImageHostname(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetImageHostnameAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetImageHostname", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { hostname = from:s() }
		--: is(all, GetImageHostnameAnswer)
		return all
	end, done)
end

function call.GetImageMachineID(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetImageMachineIDAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetImageMachineID", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "ay", function(from)
		--: is(from, wire.Reader)
		local all = { id = from:ay() }
		--: is(all, GetImageMachineIDAnswer)
		return all
	end, done)
end

function call.GetImageMachineInfo(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetImageMachineInfoAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetImageMachineInfo", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "a{ss}", function(from)
		--: is(from, wire.Reader)
		local all = { machine_info = reading.aDssE(from) }
		--: is(all, GetImageMachineInfoAnswer)
		return all
	end, done)
end

function call.GetImageOSRelease(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetImageOSReleaseAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetImageOSRelease", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "a{ss}", function(from)
		--: is(from, wire.Reader)
		local all = { os_release = reading.aDssE(from) }
		--: is(all, GetImageOSReleaseAnswer)
		return all
	end, done)
end

function call.SetPoolLimit(object, size, options, done)
	--: is(object, services.ObjectProxy)
	--: is(size, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetPoolLimit", signature = "t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(size)
	end }, "", calls.read_empty_reply, done)
end

function call.SetImageLimit(object, name, size, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(size, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetImageLimit", signature = "st", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:t(size)
	end }, "", calls.read_empty_reply, done)
end

function call.CleanPool(object, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CleanPoolAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CleanPool", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(mode)
	end }, "a(st)", function(from)
		--: is(from, wire.Reader)
		local all = { images = reading.aSstE(from) }
		--: is(all, CleanPoolAnswer)
		return all
	end, done)
end

function call.MapFromMachineUser(object, name, uid_inner, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(uid_inner, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(MapFromMachineUserAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "MapFromMachineUser", signature = "su", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:u(uid_inner)
	end }, "u", function(from)
		--: is(from, wire.Reader)
		local all = { uid_outer = from:u() }
		--: is(all, MapFromMachineUserAnswer)
		return all
	end, done)
end

function call.MapToMachineUser(object, uid_outer, options, done)
	--: is(object, services.ObjectProxy)
	--: is(uid_outer, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(MapToMachineUserAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "MapToMachineUser", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(uid_outer)
	end }, "sou", function(from)
		--: is(from, wire.Reader)
		local all = { machine_name = from:s(), machine_path = from:o(), uid_inner = from:u() }
		--: is(all, MapToMachineUserAnswer)
		return all
	end, done)
end

function call.MapFromMachineGroup(object, name, gid_inner, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(gid_inner, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(MapFromMachineGroupAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "MapFromMachineGroup", signature = "su", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:u(gid_inner)
	end }, "u", function(from)
		--: is(from, wire.Reader)
		local all = { gid_outer = from:u() }
		--: is(all, MapFromMachineGroupAnswer)
		return all
	end, done)
end

function call.MapToMachineGroup(object, gid_outer, options, done)
	--: is(object, services.ObjectProxy)
	--: is(gid_outer, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(MapToMachineGroupAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "MapToMachineGroup", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(gid_outer)
	end }, "sou", function(from)
		--: is(from, wire.Reader)
		local all = { machine_name = from:s(), machine_path = from:o(), gid_inner = from:u() }
		--: is(all, MapToMachineGroupAnswer)
		return all
	end, done)
end

function hear.MachineNew(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(MachineNewSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "MachineNew", "so", function(from)
		--: is(from, wire.Reader)
		local all = { machine = from:s(), path = from:o() }
		--: is(all, MachineNewSignal)
		return all
	end, heard)
end

function hear.MachineRemoved(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(MachineRemovedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "MachineRemoved", "so", function(from)
		--: is(from, wire.Reader)
		local all = { machine = from:s(), path = from:o() }
		--: is(all, MachineRemovedSignal)
		return all
	end, heard)
end

function read.PoolPath(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PoolPath", "s", calls.readers.s, options, done)
end

function read.PoolUsage(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PoolUsage", "t", calls.readers.t, options, done)
end

function read.PoolLimit(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PoolLimit", "t", calls.readers.t, options, done)
end

local ROWS = {
	["PoolPath"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PoolPath = from:s()
	end },
	["PoolUsage"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PoolUsage = from:t()
	end },
	["PoolLimit"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PoolLimit = from:t()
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
		PoolPath = calls.newer(all.PoolPath, old.PoolPath),
		PoolUsage = calls.newer(all.PoolUsage, old.PoolUsage),
		PoolLimit = calls.newer(all.PoolLimit, old.PoolLimit)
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
