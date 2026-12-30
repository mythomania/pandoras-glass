-- org.freedesktop.systemd1.Scope, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.freedesktop.systemd1.Scope.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
-- Nobody is told when these properties change: Slice ControlGroup ControlGroupId MemoryCurrent MemoryPeak MemorySwapCurrent MemorySwapPeak MemoryZSwapCurrent MemoryAvailable EffectiveMemoryMax EffectiveMemoryHigh CPUUsageNSec EffectiveCPUs EffectiveMemoryNodes TasksCurrent EffectiveTasksMax IPIngressBytes IPIngressPackets IPEgressBytes IPEgressPackets IOReadBytes IOReadOperations IOWriteBytes IOWriteOperations OOMKills ManagedOOMKills Delegate DelegateControllers DelegateSubgroup CPUWeight StartupCPUWeight CPUQuotaPerSecUSec CPUQuotaPeriodUSec AllowedCPUs StartupAllowedCPUs AllowedMemoryNodes StartupAllowedMemoryNodes CPUSetPartition IOAccounting IOWeight StartupIOWeight IODeviceWeight IOReadBandwidthMax IOWriteBandwidthMax IOReadIOPSMax IOWriteIOPSMax IODeviceLatencyTargetUSec MemoryAccounting MemoryMin MemoryLow StartupMemoryLow MemoryHigh StartupMemoryHigh MemoryMax StartupMemoryMax MemorySwapMax StartupMemorySwapMax MemoryZSwapMax StartupMemoryZSwapMax MemoryZSwapWriteback DevicePolicy DeviceAllow TasksAccounting TasksMax IPAccounting IPAddressAllow IPAddressDeny IPIngressFilterPath IPEgressFilterPath DisableControllers ManagedOOMSwap ManagedOOMMemoryPressure ManagedOOMMemoryPressureLimit ManagedOOMMemoryPressureDurationUSec ManagedOOMPreference OOMRules BPFProgram SocketBindAllow SocketBindDeny RestrictNetworkInterfaces BindNetworkInterface MemoryPressureWatch MemoryPressureThresholdUSec CPUPressureWatch CPUPressureThresholdUSec IOPressureWatch IOPressureThresholdUSec NFTSet CoredumpReceive
local calls = require("dbus.calls")
local live = require("dbus.live")
local problems = require("dbus.problems")
local services = require("dbus.service")
local wire = require("dbus.wire")

local NAME = "org.freedesktop.systemd1.Scope"

--: Struct_sus = { item1 = String, item2 = Number, item3 = String }
--: GetProcessesAnswer = { processes = List(Struct_sus) }
--: Struct_st = { item1 = String, item2 = wire.Whole }
--: Struct_ss = { item1 = String, item2 = String }
--: Struct_iayu = { item1 = Number, item2 = String, item3 = Number }
--: Struct_iiqq = { item1 = Number, item2 = Number, item3 = Number, item4 = Number }
--: Struct_bas = { item1 = Boolean, item2 = List(String) }
--: Struct_iiss = { item1 = Number, item2 = Number, item3 = String, item4 = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Controller = Optional(String),
--:     TimeoutStopUSec = Optional(wire.Whole),
--:     Result = Optional(String),
--:     RuntimeMaxUSec = Optional(wire.Whole),
--:     RuntimeRandomizedExtraUSec = Optional(wire.Whole),
--:     OOMPolicy = Optional(String),
--:     Slice = Optional(String),
--:     ControlGroup = Optional(String),
--:     ControlGroupId = Optional(wire.Whole),
--:     MemoryCurrent = Optional(wire.Whole),
--:     MemoryPeak = Optional(wire.Whole),
--:     MemorySwapCurrent = Optional(wire.Whole),
--:     MemorySwapPeak = Optional(wire.Whole),
--:     MemoryZSwapCurrent = Optional(wire.Whole),
--:     MemoryAvailable = Optional(wire.Whole),
--:     EffectiveMemoryMax = Optional(wire.Whole),
--:     EffectiveMemoryHigh = Optional(wire.Whole),
--:     CPUUsageNSec = Optional(wire.Whole),
--:     EffectiveCPUs = Optional(String),
--:     EffectiveMemoryNodes = Optional(String),
--:     TasksCurrent = Optional(wire.Whole),
--:     EffectiveTasksMax = Optional(wire.Whole),
--:     IPIngressBytes = Optional(wire.Whole),
--:     IPIngressPackets = Optional(wire.Whole),
--:     IPEgressBytes = Optional(wire.Whole),
--:     IPEgressPackets = Optional(wire.Whole),
--:     IOReadBytes = Optional(wire.Whole),
--:     IOReadOperations = Optional(wire.Whole),
--:     IOWriteBytes = Optional(wire.Whole),
--:     IOWriteOperations = Optional(wire.Whole),
--:     OOMKills = Optional(wire.Whole),
--:     ManagedOOMKills = Optional(wire.Whole),
--:     Delegate = Optional(Boolean),
--:     DelegateControllers = Optional(List(String)),
--:     DelegateSubgroup = Optional(String),
--:     CPUWeight = Optional(wire.Whole),
--:     StartupCPUWeight = Optional(wire.Whole),
--:     CPUQuotaPerSecUSec = Optional(wire.Whole),
--:     CPUQuotaPeriodUSec = Optional(wire.Whole),
--:     AllowedCPUs = Optional(String),
--:     StartupAllowedCPUs = Optional(String),
--:     AllowedMemoryNodes = Optional(String),
--:     StartupAllowedMemoryNodes = Optional(String),
--:     CPUSetPartition = Optional(String),
--:     IOAccounting = Optional(Boolean),
--:     IOWeight = Optional(wire.Whole),
--:     StartupIOWeight = Optional(wire.Whole),
--:     IODeviceWeight = Optional(List(Struct_st)),
--:     IOReadBandwidthMax = Optional(List(Struct_st)),
--:     IOWriteBandwidthMax = Optional(List(Struct_st)),
--:     IOReadIOPSMax = Optional(List(Struct_st)),
--:     IOWriteIOPSMax = Optional(List(Struct_st)),
--:     IODeviceLatencyTargetUSec = Optional(List(Struct_st)),
--:     MemoryAccounting = Optional(Boolean),
--:     MemoryMin = Optional(wire.Whole),
--:     MemoryLow = Optional(wire.Whole),
--:     StartupMemoryLow = Optional(wire.Whole),
--:     MemoryHigh = Optional(wire.Whole),
--:     StartupMemoryHigh = Optional(wire.Whole),
--:     MemoryMax = Optional(wire.Whole),
--:     StartupMemoryMax = Optional(wire.Whole),
--:     MemorySwapMax = Optional(wire.Whole),
--:     StartupMemorySwapMax = Optional(wire.Whole),
--:     MemoryZSwapMax = Optional(wire.Whole),
--:     StartupMemoryZSwapMax = Optional(wire.Whole),
--:     MemoryZSwapWriteback = Optional(Boolean),
--:     DevicePolicy = Optional(String),
--:     DeviceAllow = Optional(List(Struct_ss)),
--:     TasksAccounting = Optional(Boolean),
--:     TasksMax = Optional(wire.Whole),
--:     IPAccounting = Optional(Boolean),
--:     IPAddressAllow = Optional(List(Struct_iayu)),
--:     IPAddressDeny = Optional(List(Struct_iayu)),
--:     IPIngressFilterPath = Optional(List(String)),
--:     IPEgressFilterPath = Optional(List(String)),
--:     DisableControllers = Optional(List(String)),
--:     ManagedOOMSwap = Optional(String),
--:     ManagedOOMMemoryPressure = Optional(String),
--:     ManagedOOMMemoryPressureLimit = Optional(Number),
--:     ManagedOOMMemoryPressureDurationUSec = Optional(wire.Whole),
--:     ManagedOOMPreference = Optional(String),
--:     OOMRules = Optional(List(String)),
--:     BPFProgram = Optional(List(Struct_ss)),
--:     SocketBindAllow = Optional(List(Struct_iiqq)),
--:     SocketBindDeny = Optional(List(Struct_iiqq)),
--:     RestrictNetworkInterfaces = Optional(Struct_bas),
--:     BindNetworkInterface = Optional(String),
--:     MemoryPressureWatch = Optional(String),
--:     MemoryPressureThresholdUSec = Optional(wire.Whole),
--:     CPUPressureWatch = Optional(String),
--:     CPUPressureThresholdUSec = Optional(wire.Whole),
--:     IOPressureWatch = Optional(String),
--:     IOPressureThresholdUSec = Optional(wire.Whole),
--:     NFTSet = Optional(List(Struct_iiss)),
--:     CoredumpReceive = Optional(Boolean),
--:     KillMode = Optional(String),
--:     KillSignal = Optional(Number),
--:     RestartKillSignal = Optional(Number),
--:     FinalKillSignal = Optional(Number),
--:     SendSIGKILL = Optional(Boolean),
--:     SendSIGHUP = Optional(Boolean),
--:     WatchdogSignal = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}
local reading = {}
local writing = {}

function reading.SsusE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_sus)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:u(), item3 = from:s() }
	--: is(struct, Struct_sus)
	return struct
end

function reading.aSsusE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_sus))
	local list = wire.items(from, 8, reading.SsusE)
	--: is(list, List(Struct_sus))
	return list
end

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.reading.s)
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

function reading.aSstE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_st))
	local list = wire.items(from, 8, reading.SstE)
	--: is(list, List(Struct_st))
	return list
end

function reading.SssE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ss)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s() }
	--: is(struct, Struct_ss)
	return struct
end

function reading.aSssE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_ss))
	local list = wire.items(from, 8, reading.SssE)
	--: is(list, List(Struct_ss))
	return list
end

function reading.SiayuE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_iayu)
	from:struct()
	local struct = { item1 = from:i(), item2 = from:ay(), item3 = from:u() }
	--: is(struct, Struct_iayu)
	return struct
end

function reading.aSiayuE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_iayu))
	local list = wire.items(from, 8, reading.SiayuE)
	--: is(list, List(Struct_iayu))
	return list
end

function reading.SiiqqE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_iiqq)
	from:struct()
	local struct = { item1 = from:i(), item2 = from:i(), item3 = from:q(), item4 = from:q() }
	--: is(struct, Struct_iiqq)
	return struct
end

function reading.aSiiqqE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_iiqq))
	local list = wire.items(from, 8, reading.SiiqqE)
	--: is(list, List(Struct_iiqq))
	return list
end

function reading.SbasE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_bas)
	from:struct()
	local struct = { item1 = from:b(), item2 = reading.as(from) }
	--: is(struct, Struct_bas)
	return struct
end

function reading.SiissE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_iiss)
	from:struct()
	local struct = { item1 = from:i(), item2 = from:i(), item3 = from:s(), item4 = from:s() }
	--: is(struct, Struct_iiss)
	return struct
end

function reading.aSiissE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_iiss))
	local list = wire.items(from, 8, reading.SiissE)
	--: is(list, List(Struct_iiss))
	return list
end

function writing.au(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Number))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.u)
end

function call.Abandon(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Abandon", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.nothing, done)
end

function call.GetProcesses(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(GetProcessesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetProcesses", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(sus)", function(from)
		--: is(from, wire.Reader)
		local all = { processes = reading.aSsusE(from) }
		--: is(all, GetProcessesAnswer)
		return all
	end, done)
end

function call.AttachProcesses(object, subcgroup, pids, options, done)
	--: is(object, services.Object)
	--: is(subcgroup, String)
	--: is(pids, List(Number))
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AttachProcesses", signature = "sau", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(subcgroup)
		writing.au(to, pids)
	end }, "", calls.nothing, done)
end

function call.RemoveSubgroup(object, subcgroup, flags, options, done)
	--: is(object, services.Object)
	--: is(subcgroup, String)
	--: is(flags, wire.Whole)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RemoveSubgroup", signature = "st", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(subcgroup)
		to:t(flags)
	end }, "", calls.nothing, done)
end

function hear.RequestStop(object, heard)
	--: is(object, services.Object)
	--: is(heard, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.hear(object, NAME, "RequestStop", "", calls.nothing, heard)
end

function read.Controller(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Controller", "s", calls.reading.s, options, done)
end

function read.TimeoutStopUSec(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TimeoutStopUSec", "t", calls.reading.t, options, done)
end

function read.Result(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Result", "s", calls.reading.s, options, done)
end

function read.RuntimeMaxUSec(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RuntimeMaxUSec", "t", calls.reading.t, options, done)
end

function read.RuntimeRandomizedExtraUSec(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RuntimeRandomizedExtraUSec", "t", calls.reading.t, options, done)
end

function read.OOMPolicy(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OOMPolicy", "s", calls.reading.s, options, done)
end

function read.Slice(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Slice", "s", calls.reading.s, options, done)
end

function read.ControlGroup(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ControlGroup", "s", calls.reading.s, options, done)
end

function read.ControlGroupId(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ControlGroupId", "t", calls.reading.t, options, done)
end

function read.MemoryCurrent(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryCurrent", "t", calls.reading.t, options, done)
end

function read.MemoryPeak(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryPeak", "t", calls.reading.t, options, done)
end

function read.MemorySwapCurrent(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemorySwapCurrent", "t", calls.reading.t, options, done)
end

function read.MemorySwapPeak(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemorySwapPeak", "t", calls.reading.t, options, done)
end

function read.MemoryZSwapCurrent(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryZSwapCurrent", "t", calls.reading.t, options, done)
end

function read.MemoryAvailable(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryAvailable", "t", calls.reading.t, options, done)
end

function read.EffectiveMemoryMax(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EffectiveMemoryMax", "t", calls.reading.t, options, done)
end

function read.EffectiveMemoryHigh(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EffectiveMemoryHigh", "t", calls.reading.t, options, done)
end

function read.CPUUsageNSec(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CPUUsageNSec", "t", calls.reading.t, options, done)
end

function read.EffectiveCPUs(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EffectiveCPUs", "ay", calls.reading.ay, options, done)
end

function read.EffectiveMemoryNodes(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EffectiveMemoryNodes", "ay", calls.reading.ay, options, done)
end

function read.TasksCurrent(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TasksCurrent", "t", calls.reading.t, options, done)
end

function read.EffectiveTasksMax(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EffectiveTasksMax", "t", calls.reading.t, options, done)
end

function read.IPIngressBytes(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IPIngressBytes", "t", calls.reading.t, options, done)
end

function read.IPIngressPackets(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IPIngressPackets", "t", calls.reading.t, options, done)
end

function read.IPEgressBytes(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IPEgressBytes", "t", calls.reading.t, options, done)
end

function read.IPEgressPackets(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IPEgressPackets", "t", calls.reading.t, options, done)
end

function read.IOReadBytes(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOReadBytes", "t", calls.reading.t, options, done)
end

function read.IOReadOperations(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOReadOperations", "t", calls.reading.t, options, done)
end

function read.IOWriteBytes(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOWriteBytes", "t", calls.reading.t, options, done)
end

function read.IOWriteOperations(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOWriteOperations", "t", calls.reading.t, options, done)
end

function read.OOMKills(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OOMKills", "t", calls.reading.t, options, done)
end

function read.ManagedOOMKills(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ManagedOOMKills", "t", calls.reading.t, options, done)
end

function read.Delegate(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Delegate", "b", calls.reading.b, options, done)
end

function read.DelegateControllers(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DelegateControllers", "as", reading.as, options, done)
end

function read.DelegateSubgroup(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DelegateSubgroup", "s", calls.reading.s, options, done)
end

function read.CPUWeight(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CPUWeight", "t", calls.reading.t, options, done)
end

function read.StartupCPUWeight(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StartupCPUWeight", "t", calls.reading.t, options, done)
end

function read.CPUQuotaPerSecUSec(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CPUQuotaPerSecUSec", "t", calls.reading.t, options, done)
end

function read.CPUQuotaPeriodUSec(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CPUQuotaPeriodUSec", "t", calls.reading.t, options, done)
end

function read.AllowedCPUs(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AllowedCPUs", "ay", calls.reading.ay, options, done)
end

function read.StartupAllowedCPUs(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StartupAllowedCPUs", "ay", calls.reading.ay, options, done)
end

function read.AllowedMemoryNodes(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AllowedMemoryNodes", "ay", calls.reading.ay, options, done)
end

function read.StartupAllowedMemoryNodes(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StartupAllowedMemoryNodes", "ay", calls.reading.ay, options, done)
end

function read.CPUSetPartition(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CPUSetPartition", "s", calls.reading.s, options, done)
end

function read.IOAccounting(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOAccounting", "b", calls.reading.b, options, done)
end

function read.IOWeight(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOWeight", "t", calls.reading.t, options, done)
end

function read.StartupIOWeight(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StartupIOWeight", "t", calls.reading.t, options, done)
end

function read.IODeviceWeight(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Struct_st)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IODeviceWeight", "a(st)", reading.aSstE, options, done)
end

function read.IOReadBandwidthMax(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Struct_st)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOReadBandwidthMax", "a(st)", reading.aSstE, options, done)
end

function read.IOWriteBandwidthMax(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Struct_st)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOWriteBandwidthMax", "a(st)", reading.aSstE, options, done)
end

function read.IOReadIOPSMax(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Struct_st)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOReadIOPSMax", "a(st)", reading.aSstE, options, done)
end

function read.IOWriteIOPSMax(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Struct_st)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOWriteIOPSMax", "a(st)", reading.aSstE, options, done)
end

function read.IODeviceLatencyTargetUSec(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Struct_st)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IODeviceLatencyTargetUSec", "a(st)", reading.aSstE, options, done)
end

function read.MemoryAccounting(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryAccounting", "b", calls.reading.b, options, done)
end

function read.MemoryMin(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryMin", "t", calls.reading.t, options, done)
end

function read.MemoryLow(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryLow", "t", calls.reading.t, options, done)
end

function read.StartupMemoryLow(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StartupMemoryLow", "t", calls.reading.t, options, done)
end

function read.MemoryHigh(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryHigh", "t", calls.reading.t, options, done)
end

function read.StartupMemoryHigh(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StartupMemoryHigh", "t", calls.reading.t, options, done)
end

function read.MemoryMax(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryMax", "t", calls.reading.t, options, done)
end

function read.StartupMemoryMax(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StartupMemoryMax", "t", calls.reading.t, options, done)
end

function read.MemorySwapMax(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemorySwapMax", "t", calls.reading.t, options, done)
end

function read.StartupMemorySwapMax(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StartupMemorySwapMax", "t", calls.reading.t, options, done)
end

function read.MemoryZSwapMax(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryZSwapMax", "t", calls.reading.t, options, done)
end

function read.StartupMemoryZSwapMax(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StartupMemoryZSwapMax", "t", calls.reading.t, options, done)
end

function read.MemoryZSwapWriteback(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryZSwapWriteback", "b", calls.reading.b, options, done)
end

function read.DevicePolicy(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DevicePolicy", "s", calls.reading.s, options, done)
end

function read.DeviceAllow(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Struct_ss)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DeviceAllow", "a(ss)", reading.aSssE, options, done)
end

function read.TasksAccounting(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TasksAccounting", "b", calls.reading.b, options, done)
end

function read.TasksMax(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TasksMax", "t", calls.reading.t, options, done)
end

function read.IPAccounting(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IPAccounting", "b", calls.reading.b, options, done)
end

function read.IPAddressAllow(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Struct_iayu)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IPAddressAllow", "a(iayu)", reading.aSiayuE, options, done)
end

function read.IPAddressDeny(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Struct_iayu)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IPAddressDeny", "a(iayu)", reading.aSiayuE, options, done)
end

function read.IPIngressFilterPath(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IPIngressFilterPath", "as", reading.as, options, done)
end

function read.IPEgressFilterPath(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IPEgressFilterPath", "as", reading.as, options, done)
end

function read.DisableControllers(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DisableControllers", "as", reading.as, options, done)
end

function read.ManagedOOMSwap(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ManagedOOMSwap", "s", calls.reading.s, options, done)
end

function read.ManagedOOMMemoryPressure(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ManagedOOMMemoryPressure", "s", calls.reading.s, options, done)
end

function read.ManagedOOMMemoryPressureLimit(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ManagedOOMMemoryPressureLimit", "u", calls.reading.u, options, done)
end

function read.ManagedOOMMemoryPressureDurationUSec(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ManagedOOMMemoryPressureDurationUSec", "t", calls.reading.t, options, done)
end

function read.ManagedOOMPreference(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ManagedOOMPreference", "s", calls.reading.s, options, done)
end

function read.OOMRules(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OOMRules", "as", reading.as, options, done)
end

function read.BPFProgram(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Struct_ss)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BPFProgram", "a(ss)", reading.aSssE, options, done)
end

function read.SocketBindAllow(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Struct_iiqq)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SocketBindAllow", "a(iiqq)", reading.aSiiqqE, options, done)
end

function read.SocketBindDeny(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Struct_iiqq)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SocketBindDeny", "a(iiqq)", reading.aSiiqqE, options, done)
end

function read.RestrictNetworkInterfaces(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Struct_bas), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RestrictNetworkInterfaces", "(bas)", reading.SbasE, options, done)
end

function read.BindNetworkInterface(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BindNetworkInterface", "s", calls.reading.s, options, done)
end

function read.MemoryPressureWatch(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryPressureWatch", "s", calls.reading.s, options, done)
end

function read.MemoryPressureThresholdUSec(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryPressureThresholdUSec", "t", calls.reading.t, options, done)
end

function read.CPUPressureWatch(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CPUPressureWatch", "s", calls.reading.s, options, done)
end

function read.CPUPressureThresholdUSec(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CPUPressureThresholdUSec", "t", calls.reading.t, options, done)
end

function read.IOPressureWatch(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOPressureWatch", "s", calls.reading.s, options, done)
end

function read.IOPressureThresholdUSec(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOPressureThresholdUSec", "t", calls.reading.t, options, done)
end

function read.NFTSet(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Struct_iiss)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NFTSet", "a(iiss)", reading.aSiissE, options, done)
end

function read.CoredumpReceive(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CoredumpReceive", "b", calls.reading.b, options, done)
end

function read.KillMode(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "KillMode", "s", calls.reading.s, options, done)
end

function read.KillSignal(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "KillSignal", "i", calls.reading.i, options, done)
end

function read.RestartKillSignal(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RestartKillSignal", "i", calls.reading.i, options, done)
end

function read.FinalKillSignal(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FinalKillSignal", "i", calls.reading.i, options, done)
end

function read.SendSIGKILL(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SendSIGKILL", "b", calls.reading.b, options, done)
end

function read.SendSIGHUP(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SendSIGHUP", "b", calls.reading.b, options, done)
end

function read.WatchdogSignal(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WatchdogSignal", "i", calls.reading.i, options, done)
end

local ROWS = {
	["Controller"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Controller = from:s()
	end },
	["TimeoutStopUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TimeoutStopUSec = from:t()
	end },
	["Result"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Result = from:s()
	end },
	["RuntimeMaxUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RuntimeMaxUSec = from:t()
	end },
	["RuntimeRandomizedExtraUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RuntimeRandomizedExtraUSec = from:t()
	end },
	["OOMPolicy"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OOMPolicy = from:s()
	end },
	["Slice"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Slice = from:s()
	end },
	["ControlGroup"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ControlGroup = from:s()
	end },
	["ControlGroupId"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ControlGroupId = from:t()
	end },
	["MemoryCurrent"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryCurrent = from:t()
	end },
	["MemoryPeak"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryPeak = from:t()
	end },
	["MemorySwapCurrent"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemorySwapCurrent = from:t()
	end },
	["MemorySwapPeak"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemorySwapPeak = from:t()
	end },
	["MemoryZSwapCurrent"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryZSwapCurrent = from:t()
	end },
	["MemoryAvailable"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryAvailable = from:t()
	end },
	["EffectiveMemoryMax"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EffectiveMemoryMax = from:t()
	end },
	["EffectiveMemoryHigh"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EffectiveMemoryHigh = from:t()
	end },
	["CPUUsageNSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CPUUsageNSec = from:t()
	end },
	["EffectiveCPUs"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EffectiveCPUs = from:ay()
	end },
	["EffectiveMemoryNodes"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EffectiveMemoryNodes = from:ay()
	end },
	["TasksCurrent"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TasksCurrent = from:t()
	end },
	["EffectiveTasksMax"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EffectiveTasksMax = from:t()
	end },
	["IPIngressBytes"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IPIngressBytes = from:t()
	end },
	["IPIngressPackets"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IPIngressPackets = from:t()
	end },
	["IPEgressBytes"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IPEgressBytes = from:t()
	end },
	["IPEgressPackets"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IPEgressPackets = from:t()
	end },
	["IOReadBytes"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOReadBytes = from:t()
	end },
	["IOReadOperations"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOReadOperations = from:t()
	end },
	["IOWriteBytes"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOWriteBytes = from:t()
	end },
	["IOWriteOperations"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOWriteOperations = from:t()
	end },
	["OOMKills"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OOMKills = from:t()
	end },
	["ManagedOOMKills"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ManagedOOMKills = from:t()
	end },
	["Delegate"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Delegate = from:b()
	end },
	["DelegateControllers"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DelegateControllers = reading.as(from)
	end },
	["DelegateSubgroup"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DelegateSubgroup = from:s()
	end },
	["CPUWeight"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CPUWeight = from:t()
	end },
	["StartupCPUWeight"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StartupCPUWeight = from:t()
	end },
	["CPUQuotaPerSecUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CPUQuotaPerSecUSec = from:t()
	end },
	["CPUQuotaPeriodUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CPUQuotaPeriodUSec = from:t()
	end },
	["AllowedCPUs"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AllowedCPUs = from:ay()
	end },
	["StartupAllowedCPUs"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StartupAllowedCPUs = from:ay()
	end },
	["AllowedMemoryNodes"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AllowedMemoryNodes = from:ay()
	end },
	["StartupAllowedMemoryNodes"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StartupAllowedMemoryNodes = from:ay()
	end },
	["CPUSetPartition"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CPUSetPartition = from:s()
	end },
	["IOAccounting"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOAccounting = from:b()
	end },
	["IOWeight"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOWeight = from:t()
	end },
	["StartupIOWeight"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StartupIOWeight = from:t()
	end },
	["IODeviceWeight"] = { signature = "a(st)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IODeviceWeight = reading.aSstE(from)
	end },
	["IOReadBandwidthMax"] = { signature = "a(st)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOReadBandwidthMax = reading.aSstE(from)
	end },
	["IOWriteBandwidthMax"] = { signature = "a(st)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOWriteBandwidthMax = reading.aSstE(from)
	end },
	["IOReadIOPSMax"] = { signature = "a(st)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOReadIOPSMax = reading.aSstE(from)
	end },
	["IOWriteIOPSMax"] = { signature = "a(st)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOWriteIOPSMax = reading.aSstE(from)
	end },
	["IODeviceLatencyTargetUSec"] = { signature = "a(st)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IODeviceLatencyTargetUSec = reading.aSstE(from)
	end },
	["MemoryAccounting"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryAccounting = from:b()
	end },
	["MemoryMin"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryMin = from:t()
	end },
	["MemoryLow"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryLow = from:t()
	end },
	["StartupMemoryLow"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StartupMemoryLow = from:t()
	end },
	["MemoryHigh"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryHigh = from:t()
	end },
	["StartupMemoryHigh"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StartupMemoryHigh = from:t()
	end },
	["MemoryMax"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryMax = from:t()
	end },
	["StartupMemoryMax"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StartupMemoryMax = from:t()
	end },
	["MemorySwapMax"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemorySwapMax = from:t()
	end },
	["StartupMemorySwapMax"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StartupMemorySwapMax = from:t()
	end },
	["MemoryZSwapMax"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryZSwapMax = from:t()
	end },
	["StartupMemoryZSwapMax"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StartupMemoryZSwapMax = from:t()
	end },
	["MemoryZSwapWriteback"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryZSwapWriteback = from:b()
	end },
	["DevicePolicy"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DevicePolicy = from:s()
	end },
	["DeviceAllow"] = { signature = "a(ss)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DeviceAllow = reading.aSssE(from)
	end },
	["TasksAccounting"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TasksAccounting = from:b()
	end },
	["TasksMax"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TasksMax = from:t()
	end },
	["IPAccounting"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IPAccounting = from:b()
	end },
	["IPAddressAllow"] = { signature = "a(iayu)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IPAddressAllow = reading.aSiayuE(from)
	end },
	["IPAddressDeny"] = { signature = "a(iayu)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IPAddressDeny = reading.aSiayuE(from)
	end },
	["IPIngressFilterPath"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IPIngressFilterPath = reading.as(from)
	end },
	["IPEgressFilterPath"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IPEgressFilterPath = reading.as(from)
	end },
	["DisableControllers"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DisableControllers = reading.as(from)
	end },
	["ManagedOOMSwap"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ManagedOOMSwap = from:s()
	end },
	["ManagedOOMMemoryPressure"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ManagedOOMMemoryPressure = from:s()
	end },
	["ManagedOOMMemoryPressureLimit"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ManagedOOMMemoryPressureLimit = from:u()
	end },
	["ManagedOOMMemoryPressureDurationUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ManagedOOMMemoryPressureDurationUSec = from:t()
	end },
	["ManagedOOMPreference"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ManagedOOMPreference = from:s()
	end },
	["OOMRules"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OOMRules = reading.as(from)
	end },
	["BPFProgram"] = { signature = "a(ss)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BPFProgram = reading.aSssE(from)
	end },
	["SocketBindAllow"] = { signature = "a(iiqq)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SocketBindAllow = reading.aSiiqqE(from)
	end },
	["SocketBindDeny"] = { signature = "a(iiqq)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SocketBindDeny = reading.aSiiqqE(from)
	end },
	["RestrictNetworkInterfaces"] = { signature = "(bas)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RestrictNetworkInterfaces = reading.SbasE(from)
	end },
	["BindNetworkInterface"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BindNetworkInterface = from:s()
	end },
	["MemoryPressureWatch"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryPressureWatch = from:s()
	end },
	["MemoryPressureThresholdUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryPressureThresholdUSec = from:t()
	end },
	["CPUPressureWatch"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CPUPressureWatch = from:s()
	end },
	["CPUPressureThresholdUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CPUPressureThresholdUSec = from:t()
	end },
	["IOPressureWatch"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOPressureWatch = from:s()
	end },
	["IOPressureThresholdUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOPressureThresholdUSec = from:t()
	end },
	["NFTSet"] = { signature = "a(iiss)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NFTSet = reading.aSiissE(from)
	end },
	["CoredumpReceive"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CoredumpReceive = from:b()
	end },
	["KillMode"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.KillMode = from:s()
	end },
	["KillSignal"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.KillSignal = from:i()
	end },
	["RestartKillSignal"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RestartKillSignal = from:i()
	end },
	["FinalKillSignal"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FinalKillSignal = from:i()
	end },
	["SendSIGKILL"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SendSIGKILL = from:b()
	end },
	["SendSIGHUP"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SendSIGHUP = from:b()
	end },
	["WatchdogSignal"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WatchdogSignal = from:i()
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
		Controller = calls.newer(all.Controller, old.Controller),
		TimeoutStopUSec = calls.newer(all.TimeoutStopUSec, old.TimeoutStopUSec),
		Result = calls.newer(all.Result, old.Result),
		RuntimeMaxUSec = calls.newer(all.RuntimeMaxUSec, old.RuntimeMaxUSec),
		RuntimeRandomizedExtraUSec = calls.newer(all.RuntimeRandomizedExtraUSec, old.RuntimeRandomizedExtraUSec),
		OOMPolicy = calls.newer(all.OOMPolicy, old.OOMPolicy),
		Slice = calls.newer(all.Slice, old.Slice),
		ControlGroup = calls.newer(all.ControlGroup, old.ControlGroup),
		ControlGroupId = calls.newer(all.ControlGroupId, old.ControlGroupId),
		MemoryCurrent = calls.newer(all.MemoryCurrent, old.MemoryCurrent),
		MemoryPeak = calls.newer(all.MemoryPeak, old.MemoryPeak),
		MemorySwapCurrent = calls.newer(all.MemorySwapCurrent, old.MemorySwapCurrent),
		MemorySwapPeak = calls.newer(all.MemorySwapPeak, old.MemorySwapPeak),
		MemoryZSwapCurrent = calls.newer(all.MemoryZSwapCurrent, old.MemoryZSwapCurrent),
		MemoryAvailable = calls.newer(all.MemoryAvailable, old.MemoryAvailable),
		EffectiveMemoryMax = calls.newer(all.EffectiveMemoryMax, old.EffectiveMemoryMax),
		EffectiveMemoryHigh = calls.newer(all.EffectiveMemoryHigh, old.EffectiveMemoryHigh),
		CPUUsageNSec = calls.newer(all.CPUUsageNSec, old.CPUUsageNSec),
		EffectiveCPUs = calls.newer(all.EffectiveCPUs, old.EffectiveCPUs),
		EffectiveMemoryNodes = calls.newer(all.EffectiveMemoryNodes, old.EffectiveMemoryNodes),
		TasksCurrent = calls.newer(all.TasksCurrent, old.TasksCurrent),
		EffectiveTasksMax = calls.newer(all.EffectiveTasksMax, old.EffectiveTasksMax),
		IPIngressBytes = calls.newer(all.IPIngressBytes, old.IPIngressBytes),
		IPIngressPackets = calls.newer(all.IPIngressPackets, old.IPIngressPackets),
		IPEgressBytes = calls.newer(all.IPEgressBytes, old.IPEgressBytes),
		IPEgressPackets = calls.newer(all.IPEgressPackets, old.IPEgressPackets),
		IOReadBytes = calls.newer(all.IOReadBytes, old.IOReadBytes),
		IOReadOperations = calls.newer(all.IOReadOperations, old.IOReadOperations),
		IOWriteBytes = calls.newer(all.IOWriteBytes, old.IOWriteBytes),
		IOWriteOperations = calls.newer(all.IOWriteOperations, old.IOWriteOperations),
		OOMKills = calls.newer(all.OOMKills, old.OOMKills),
		ManagedOOMKills = calls.newer(all.ManagedOOMKills, old.ManagedOOMKills),
		Delegate = calls.newer(all.Delegate, old.Delegate),
		DelegateControllers = calls.newer(all.DelegateControllers, old.DelegateControllers),
		DelegateSubgroup = calls.newer(all.DelegateSubgroup, old.DelegateSubgroup),
		CPUWeight = calls.newer(all.CPUWeight, old.CPUWeight),
		StartupCPUWeight = calls.newer(all.StartupCPUWeight, old.StartupCPUWeight),
		CPUQuotaPerSecUSec = calls.newer(all.CPUQuotaPerSecUSec, old.CPUQuotaPerSecUSec),
		CPUQuotaPeriodUSec = calls.newer(all.CPUQuotaPeriodUSec, old.CPUQuotaPeriodUSec),
		AllowedCPUs = calls.newer(all.AllowedCPUs, old.AllowedCPUs),
		StartupAllowedCPUs = calls.newer(all.StartupAllowedCPUs, old.StartupAllowedCPUs),
		AllowedMemoryNodes = calls.newer(all.AllowedMemoryNodes, old.AllowedMemoryNodes),
		StartupAllowedMemoryNodes = calls.newer(all.StartupAllowedMemoryNodes, old.StartupAllowedMemoryNodes),
		CPUSetPartition = calls.newer(all.CPUSetPartition, old.CPUSetPartition),
		IOAccounting = calls.newer(all.IOAccounting, old.IOAccounting),
		IOWeight = calls.newer(all.IOWeight, old.IOWeight),
		StartupIOWeight = calls.newer(all.StartupIOWeight, old.StartupIOWeight),
		IODeviceWeight = calls.newer(all.IODeviceWeight, old.IODeviceWeight),
		IOReadBandwidthMax = calls.newer(all.IOReadBandwidthMax, old.IOReadBandwidthMax),
		IOWriteBandwidthMax = calls.newer(all.IOWriteBandwidthMax, old.IOWriteBandwidthMax),
		IOReadIOPSMax = calls.newer(all.IOReadIOPSMax, old.IOReadIOPSMax),
		IOWriteIOPSMax = calls.newer(all.IOWriteIOPSMax, old.IOWriteIOPSMax),
		IODeviceLatencyTargetUSec = calls.newer(all.IODeviceLatencyTargetUSec, old.IODeviceLatencyTargetUSec),
		MemoryAccounting = calls.newer(all.MemoryAccounting, old.MemoryAccounting),
		MemoryMin = calls.newer(all.MemoryMin, old.MemoryMin),
		MemoryLow = calls.newer(all.MemoryLow, old.MemoryLow),
		StartupMemoryLow = calls.newer(all.StartupMemoryLow, old.StartupMemoryLow),
		MemoryHigh = calls.newer(all.MemoryHigh, old.MemoryHigh),
		StartupMemoryHigh = calls.newer(all.StartupMemoryHigh, old.StartupMemoryHigh),
		MemoryMax = calls.newer(all.MemoryMax, old.MemoryMax),
		StartupMemoryMax = calls.newer(all.StartupMemoryMax, old.StartupMemoryMax),
		MemorySwapMax = calls.newer(all.MemorySwapMax, old.MemorySwapMax),
		StartupMemorySwapMax = calls.newer(all.StartupMemorySwapMax, old.StartupMemorySwapMax),
		MemoryZSwapMax = calls.newer(all.MemoryZSwapMax, old.MemoryZSwapMax),
		StartupMemoryZSwapMax = calls.newer(all.StartupMemoryZSwapMax, old.StartupMemoryZSwapMax),
		MemoryZSwapWriteback = calls.newer(all.MemoryZSwapWriteback, old.MemoryZSwapWriteback),
		DevicePolicy = calls.newer(all.DevicePolicy, old.DevicePolicy),
		DeviceAllow = calls.newer(all.DeviceAllow, old.DeviceAllow),
		TasksAccounting = calls.newer(all.TasksAccounting, old.TasksAccounting),
		TasksMax = calls.newer(all.TasksMax, old.TasksMax),
		IPAccounting = calls.newer(all.IPAccounting, old.IPAccounting),
		IPAddressAllow = calls.newer(all.IPAddressAllow, old.IPAddressAllow),
		IPAddressDeny = calls.newer(all.IPAddressDeny, old.IPAddressDeny),
		IPIngressFilterPath = calls.newer(all.IPIngressFilterPath, old.IPIngressFilterPath),
		IPEgressFilterPath = calls.newer(all.IPEgressFilterPath, old.IPEgressFilterPath),
		DisableControllers = calls.newer(all.DisableControllers, old.DisableControllers),
		ManagedOOMSwap = calls.newer(all.ManagedOOMSwap, old.ManagedOOMSwap),
		ManagedOOMMemoryPressure = calls.newer(all.ManagedOOMMemoryPressure, old.ManagedOOMMemoryPressure),
		ManagedOOMMemoryPressureLimit = calls.newer(all.ManagedOOMMemoryPressureLimit, old.ManagedOOMMemoryPressureLimit),
		ManagedOOMMemoryPressureDurationUSec = calls.newer(all.ManagedOOMMemoryPressureDurationUSec, old.ManagedOOMMemoryPressureDurationUSec),
		ManagedOOMPreference = calls.newer(all.ManagedOOMPreference, old.ManagedOOMPreference),
		OOMRules = calls.newer(all.OOMRules, old.OOMRules),
		BPFProgram = calls.newer(all.BPFProgram, old.BPFProgram),
		SocketBindAllow = calls.newer(all.SocketBindAllow, old.SocketBindAllow),
		SocketBindDeny = calls.newer(all.SocketBindDeny, old.SocketBindDeny),
		RestrictNetworkInterfaces = calls.newer(all.RestrictNetworkInterfaces, old.RestrictNetworkInterfaces),
		BindNetworkInterface = calls.newer(all.BindNetworkInterface, old.BindNetworkInterface),
		MemoryPressureWatch = calls.newer(all.MemoryPressureWatch, old.MemoryPressureWatch),
		MemoryPressureThresholdUSec = calls.newer(all.MemoryPressureThresholdUSec, old.MemoryPressureThresholdUSec),
		CPUPressureWatch = calls.newer(all.CPUPressureWatch, old.CPUPressureWatch),
		CPUPressureThresholdUSec = calls.newer(all.CPUPressureThresholdUSec, old.CPUPressureThresholdUSec),
		IOPressureWatch = calls.newer(all.IOPressureWatch, old.IOPressureWatch),
		IOPressureThresholdUSec = calls.newer(all.IOPressureThresholdUSec, old.IOPressureThresholdUSec),
		NFTSet = calls.newer(all.NFTSet, old.NFTSet),
		CoredumpReceive = calls.newer(all.CoredumpReceive, old.CoredumpReceive),
		KillMode = calls.newer(all.KillMode, old.KillMode),
		KillSignal = calls.newer(all.KillSignal, old.KillSignal),
		RestartKillSignal = calls.newer(all.RestartKillSignal, old.RestartKillSignal),
		FinalKillSignal = calls.newer(all.FinalKillSignal, old.FinalKillSignal),
		SendSIGKILL = calls.newer(all.SendSIGKILL, old.SendSIGKILL),
		SendSIGHUP = calls.newer(all.SendSIGHUP, old.SendSIGHUP),
		WatchdogSignal = calls.newer(all.WatchdogSignal, old.WatchdogSignal)
	}
end

-- All of its properties, now and whenever some change (dbus.live).
local function follow(object, options, tell)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(tell, Function({ Optional(Properties), Optional(problems.Problem) }, {}))
	--: returns(live.Live)
	local none = {}
	--: is(none, Properties)
	return live.kept(object, NAME, options, none, read_onto, tell)
end

return { call = call, read = read, hear = hear, NAME = NAME, follow = follow }
