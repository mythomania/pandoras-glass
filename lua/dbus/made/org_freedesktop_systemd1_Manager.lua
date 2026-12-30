-- org.freedesktop.systemd1.Manager, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.systemd1.Manager.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
-- Nobody is told when these properties change: LogLevel LogTarget NNames NJobs NInstalledJobs NFailedJobs TransactionsWithOrderingCycle Progress Environment ShowStatus WatchdogLastPingTimestamp WatchdogLastPingTimestampMonotonic RuntimeWatchdogUSec RuntimeWatchdogPreUSec RuntimeWatchdogPreGovernor RebootWatchdogUSec KExecWatchdogUSec ServiceWatchdogs ControlGroup SystemState ExitCode DefaultTimeoutAbortUSec DefaultTasksMax DefaultMemoryPressureThresholdUSec DefaultMemoryPressureWatch DefaultCPUPressureThresholdUSec DefaultCPUPressureWatch DefaultIOPressureThresholdUSec DefaultIOPressureWatch ReloadCount
local calls = require("dbus.calls")
local libc = require("c.libc")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.systemd1.Manager"

--: GetUnitAnswer = { unit = String }
--: GetUnitByPIDAnswer = { unit = String }
--: GetUnitByInvocationIDAnswer = { unit = String }
--: GetUnitByControlGroupAnswer = { unit = String }
--: GetUnitByPIDFDAnswer = { unit = String, unit_id = String, invocation_id = String }
--: LoadUnitAnswer = { unit = String }
--: StartUnitAnswer = { job = String }
--: StartUnitWithFlagsAnswer = { job = String }
--: StartUnitReplaceAnswer = { job = String }
--: StopUnitAnswer = { job = String }
--: ReloadUnitAnswer = { job = String }
--: RestartUnitAnswer = { job = String }
--: TryRestartUnitAnswer = { job = String }
--: ReloadOrRestartUnitAnswer = { job = String }
--: ReloadOrTryRestartUnitAnswer = { job = String }
--: Struct_uosos = { item1 = Number, item2 = String, item3 = String, item4 = String, item5 = String }
--: EnqueueUnitJobAnswer = { job_id = Number, job_path = String, unit_id = String, unit_path = String, job_type = String, affected_jobs = List(Struct_uosos) }
--: EnqueueUnitJobManyAnswer = { jobs = List(Struct_uosos) }
--: Struct_sv = { item1 = String, item2 = values.Variant }
--: Struct_ss = { item1 = String, item2 = String }
--: Struct_saSsvE = { item1 = String, item2 = List(Struct_sv) }
--: StartTransientUnitAnswer = { job = String }
--: Struct_sus = { item1 = String, item2 = Number, item3 = String }
--: GetUnitProcessesAnswer = { processes = List(Struct_sus) }
--: GetJobAnswer = { job = String }
--: Struct_usssoo = { item1 = Number, item2 = String, item3 = String, item4 = String, item5 = String, item6 = String }
--: GetJobAfterAnswer = { jobs = List(Struct_usssoo) }
--: GetJobBeforeAnswer = { jobs = List(Struct_usssoo) }
--: Struct_ssssssouso = { item1 = String, item2 = String, item3 = String, item4 = String, item5 = String, item6 = String, item7 = String, item8 = Number, item9 = String, item10 = String }
--: ListUnitsAnswer = { units = List(Struct_ssssssouso) }
--: ListUnitsFilteredAnswer = { units = List(Struct_ssssssouso) }
--: ListUnitsByPatternsAnswer = { units = List(Struct_ssssssouso) }
--: ListUnitsByNamesAnswer = { units = List(Struct_ssssssouso) }
--: ListJobsAnswer = { jobs = List(Struct_usssoo) }
--: DumpAnswer = { output = String }
--: DumpUnitsMatchingPatternsAnswer = { output = String }
--: DumpByFileDescriptorAnswer = { fd = libc.Descriptor }
--: DumpUnitsMatchingPatternsByFileDescriptorAnswer = { fd = libc.Descriptor }
--: EnqueueMarkedJobsAnswer = { jobs = List(String) }
--: ListUnitFilesAnswer = { unit_files = List(Struct_ss) }
--: ListUnitFilesByPatternsAnswer = { unit_files = List(Struct_ss) }
--: GetUnitFileStateAnswer = { state = String }
--: Struct_sss = { item1 = String, item2 = String, item3 = String }
--: EnableUnitFilesAnswer = { carries_install_info = Boolean, changes = List(Struct_sss) }
--: DisableUnitFilesAnswer = { changes = List(Struct_sss) }
--: EnableUnitFilesWithFlagsAnswer = { carries_install_info = Boolean, changes = List(Struct_sss) }
--: DisableUnitFilesWithFlagsAnswer = { changes = List(Struct_sss) }
--: DisableUnitFilesWithFlagsAndInstallInfoAnswer = { carries_install_info = Boolean, changes = List(Struct_sss) }
--: ReenableUnitFilesAnswer = { carries_install_info = Boolean, changes = List(Struct_sss) }
--: LinkUnitFilesAnswer = { changes = List(Struct_sss) }
--: PresetUnitFilesAnswer = { carries_install_info = Boolean, changes = List(Struct_sss) }
--: PresetUnitFilesWithModeAnswer = { carries_install_info = Boolean, changes = List(Struct_sss) }
--: MaskUnitFilesAnswer = { changes = List(Struct_sss) }
--: UnmaskUnitFilesAnswer = { changes = List(Struct_sss) }
--: RevertUnitFilesAnswer = { changes = List(Struct_sss) }
--: SetDefaultTargetAnswer = { changes = List(Struct_sss) }
--: GetDefaultTargetAnswer = { name = String }
--: PresetAllUnitFilesAnswer = { changes = List(Struct_sss) }
--: AddDependencyUnitFilesAnswer = { changes = List(Struct_sss) }
--: GetUnitFileLinksAnswer = { links = List(String) }
--: LookupDynamicUserByNameAnswer = { uid = Number }
--: LookupDynamicUserByUIDAnswer = { name = String }
--: Struct_us = { item1 = Number, item2 = String }
--: GetDynamicUsersAnswer = { users = List(Struct_us) }
--: Struct_suuutuusu = { item1 = String, item2 = Number, item3 = Number, item4 = Number, item5 = wire.Integer64, item6 = Number, item7 = Number, item8 = String, item9 = Number }
--: DumpUnitFileDescriptorStoreAnswer = { entries = List(Struct_suuutuusu) }
--: UnitNewSignal = { id = String, unit = String }
--: UnitRemovedSignal = { id = String, unit = String }
--: JobNewSignal = { id = Number, job = String, unit = String }
--: JobRemovedSignal = { id = Number, job = String, unit = String, result = String }
--: StartupFinishedSignal = { firmware = wire.Integer64, loader = wire.Integer64, kernel = wire.Integer64, initrd = wire.Integer64, userspace = wire.Integer64, total = wire.Integer64 }
--: ReloadingSignal = { active = Boolean }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Version = Optional(String),
--:     Features = Optional(String),
--:     Virtualization = Optional(String),
--:     ConfidentialVirtualization = Optional(String),
--:     Architecture = Optional(String),
--:     Tainted = Optional(String),
--:     FirmwareTimestamp = Optional(wire.Integer64),
--:     FirmwareTimestampMonotonic = Optional(wire.Integer64),
--:     LoaderTimestamp = Optional(wire.Integer64),
--:     LoaderTimestampMonotonic = Optional(wire.Integer64),
--:     KernelTimestamp = Optional(wire.Integer64),
--:     KernelTimestampMonotonic = Optional(wire.Integer64),
--:     InitRDTimestamp = Optional(wire.Integer64),
--:     InitRDTimestampMonotonic = Optional(wire.Integer64),
--:     UserspaceTimestamp = Optional(wire.Integer64),
--:     UserspaceTimestampMonotonic = Optional(wire.Integer64),
--:     FinishTimestamp = Optional(wire.Integer64),
--:     FinishTimestampMonotonic = Optional(wire.Integer64),
--:     ShutdownStartTimestamp = Optional(wire.Integer64),
--:     ShutdownStartTimestampMonotonic = Optional(wire.Integer64),
--:     ShutdownFinishTimestamp = Optional(wire.Integer64),
--:     ShutdownFinishTimestampMonotonic = Optional(wire.Integer64),
--:     PreviousShutdownStartTimestamp = Optional(wire.Integer64),
--:     PreviousShutdownStartTimestampMonotonic = Optional(wire.Integer64),
--:     PreviousShutdownFinishTimestamp = Optional(wire.Integer64),
--:     PreviousShutdownFinishTimestampMonotonic = Optional(wire.Integer64),
--:     PreviousShutdownLateStartTimestamp = Optional(wire.Integer64),
--:     PreviousShutdownLateStartTimestampMonotonic = Optional(wire.Integer64),
--:     PreviousShutdownLateFinishTimestamp = Optional(wire.Integer64),
--:     PreviousShutdownLateFinishTimestampMonotonic = Optional(wire.Integer64),
--:     SecurityStartTimestamp = Optional(wire.Integer64),
--:     SecurityStartTimestampMonotonic = Optional(wire.Integer64),
--:     SecurityFinishTimestamp = Optional(wire.Integer64),
--:     SecurityFinishTimestampMonotonic = Optional(wire.Integer64),
--:     GeneratorsStartTimestamp = Optional(wire.Integer64),
--:     GeneratorsStartTimestampMonotonic = Optional(wire.Integer64),
--:     GeneratorsFinishTimestamp = Optional(wire.Integer64),
--:     GeneratorsFinishTimestampMonotonic = Optional(wire.Integer64),
--:     UnitsLoadStartTimestamp = Optional(wire.Integer64),
--:     UnitsLoadStartTimestampMonotonic = Optional(wire.Integer64),
--:     UnitsLoadFinishTimestamp = Optional(wire.Integer64),
--:     UnitsLoadFinishTimestampMonotonic = Optional(wire.Integer64),
--:     UnitsLoadTimestamp = Optional(wire.Integer64),
--:     UnitsLoadTimestampMonotonic = Optional(wire.Integer64),
--:     InitRDSecurityStartTimestamp = Optional(wire.Integer64),
--:     InitRDSecurityStartTimestampMonotonic = Optional(wire.Integer64),
--:     InitRDSecurityFinishTimestamp = Optional(wire.Integer64),
--:     InitRDSecurityFinishTimestampMonotonic = Optional(wire.Integer64),
--:     InitRDGeneratorsStartTimestamp = Optional(wire.Integer64),
--:     InitRDGeneratorsStartTimestampMonotonic = Optional(wire.Integer64),
--:     InitRDGeneratorsFinishTimestamp = Optional(wire.Integer64),
--:     InitRDGeneratorsFinishTimestampMonotonic = Optional(wire.Integer64),
--:     InitRDUnitsLoadStartTimestamp = Optional(wire.Integer64),
--:     InitRDUnitsLoadStartTimestampMonotonic = Optional(wire.Integer64),
--:     InitRDUnitsLoadFinishTimestamp = Optional(wire.Integer64),
--:     InitRDUnitsLoadFinishTimestampMonotonic = Optional(wire.Integer64),
--:     LogLevel = Optional(String),
--:     LogTarget = Optional(String),
--:     NNames = Optional(Number),
--:     NFailedUnits = Optional(Number),
--:     NJobs = Optional(Number),
--:     NInstalledJobs = Optional(Number),
--:     NFailedJobs = Optional(Number),
--:     TransactionsWithOrderingCycle = Optional(List(wire.Integer64)),
--:     Progress = Optional(Number),
--:     Environment = Optional(List(String)),
--:     ConfirmSpawn = Optional(Boolean),
--:     ShowStatus = Optional(Boolean),
--:     UnitPath = Optional(List(String)),
--:     DefaultStandardOutput = Optional(String),
--:     DefaultStandardError = Optional(String),
--:     WatchdogDevice = Optional(String),
--:     WatchdogLastPingTimestamp = Optional(wire.Integer64),
--:     WatchdogLastPingTimestampMonotonic = Optional(wire.Integer64),
--:     RuntimeWatchdogUSec = Optional(wire.Integer64),
--:     RuntimeWatchdogPreUSec = Optional(wire.Integer64),
--:     RuntimeWatchdogPreGovernor = Optional(String),
--:     RebootWatchdogUSec = Optional(wire.Integer64),
--:     KExecWatchdogUSec = Optional(wire.Integer64),
--:     ServiceWatchdogs = Optional(Boolean),
--:     ControlGroup = Optional(String),
--:     SystemState = Optional(String),
--:     ExitCode = Optional(Number),
--:     DefaultTimerAccuracyUSec = Optional(wire.Integer64),
--:     DefaultTimeoutStartUSec = Optional(wire.Integer64),
--:     DefaultTimeoutStopUSec = Optional(wire.Integer64),
--:     DefaultTimeoutAbortUSec = Optional(wire.Integer64),
--:     DefaultDeviceTimeoutUSec = Optional(wire.Integer64),
--:     DefaultRestartUSec = Optional(wire.Integer64),
--:     DefaultStartLimitIntervalUSec = Optional(wire.Integer64),
--:     DefaultStartLimitBurst = Optional(Number),
--:     EventLoopRateLimitIntervalUSec = Optional(wire.Integer64),
--:     EventLoopRateLimitBurst = Optional(Number),
--:     DefaultIOAccounting = Optional(Boolean),
--:     DefaultIPAccounting = Optional(Boolean),
--:     DefaultMemoryAccounting = Optional(Boolean),
--:     DefaultTasksAccounting = Optional(Boolean),
--:     DefaultLimitCPU = Optional(wire.Integer64),
--:     DefaultLimitCPUSoft = Optional(wire.Integer64),
--:     DefaultLimitFSIZE = Optional(wire.Integer64),
--:     DefaultLimitFSIZESoft = Optional(wire.Integer64),
--:     DefaultLimitDATA = Optional(wire.Integer64),
--:     DefaultLimitDATASoft = Optional(wire.Integer64),
--:     DefaultLimitSTACK = Optional(wire.Integer64),
--:     DefaultLimitSTACKSoft = Optional(wire.Integer64),
--:     DefaultLimitCORE = Optional(wire.Integer64),
--:     DefaultLimitCORESoft = Optional(wire.Integer64),
--:     DefaultLimitRSS = Optional(wire.Integer64),
--:     DefaultLimitRSSSoft = Optional(wire.Integer64),
--:     DefaultLimitNOFILE = Optional(wire.Integer64),
--:     DefaultLimitNOFILESoft = Optional(wire.Integer64),
--:     DefaultLimitAS = Optional(wire.Integer64),
--:     DefaultLimitASSoft = Optional(wire.Integer64),
--:     DefaultLimitNPROC = Optional(wire.Integer64),
--:     DefaultLimitNPROCSoft = Optional(wire.Integer64),
--:     DefaultLimitMEMLOCK = Optional(wire.Integer64),
--:     DefaultLimitMEMLOCKSoft = Optional(wire.Integer64),
--:     DefaultLimitLOCKS = Optional(wire.Integer64),
--:     DefaultLimitLOCKSSoft = Optional(wire.Integer64),
--:     DefaultLimitSIGPENDING = Optional(wire.Integer64),
--:     DefaultLimitSIGPENDINGSoft = Optional(wire.Integer64),
--:     DefaultLimitMSGQUEUE = Optional(wire.Integer64),
--:     DefaultLimitMSGQUEUESoft = Optional(wire.Integer64),
--:     DefaultLimitNICE = Optional(wire.Integer64),
--:     DefaultLimitNICESoft = Optional(wire.Integer64),
--:     DefaultLimitRTPRIO = Optional(wire.Integer64),
--:     DefaultLimitRTPRIOSoft = Optional(wire.Integer64),
--:     DefaultLimitRTTIME = Optional(wire.Integer64),
--:     DefaultLimitRTTIMESoft = Optional(wire.Integer64),
--:     DefaultTasksMax = Optional(wire.Integer64),
--:     DefaultMemoryPressureThresholdUSec = Optional(wire.Integer64),
--:     DefaultMemoryPressureWatch = Optional(String),
--:     DefaultCPUPressureThresholdUSec = Optional(wire.Integer64),
--:     DefaultCPUPressureWatch = Optional(String),
--:     DefaultIOPressureThresholdUSec = Optional(wire.Integer64),
--:     DefaultIOPressureWatch = Optional(String),
--:     TimerSlackNSec = Optional(wire.Integer64),
--:     DefaultOOMPolicy = Optional(String),
--:     DefaultOOMScoreAdjust = Optional(Number),
--:     DefaultRestrictSUIDSGID = Optional(Boolean),
--:     CtrlAltDelBurstAction = Optional(String),
--:     SoftRebootsCount = Optional(Number),
--:     KExecCount = Optional(Number),
--:     ReloadCount = Optional(wire.Integer64),
--:     DefaultMemoryZSwapWriteback = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local write = {}
local hear = {}
local reading = {}
local writing = {}

function reading.SuososE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_uosos)
	from:struct()
	local struct = { item1 = from:u(), item2 = from:o(), item3 = from:s(), item4 = from:o(), item5 = from:s() }
	--: is(struct, Struct_uosos)
	return struct
end

function reading.aSuososE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_uosos))
	local list = wire.items(from, 8, reading.SuososE)
	--: is(list, List(Struct_uosos))
	return list
end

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

function reading.SusssooE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_usssoo)
	from:struct()
	local struct = { item1 = from:u(), item2 = from:s(), item3 = from:s(), item4 = from:s(), item5 = from:o(), item6 = from:o() }
	--: is(struct, Struct_usssoo)
	return struct
end

function reading.aSusssooE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_usssoo))
	local list = wire.items(from, 8, reading.SusssooE)
	--: is(list, List(Struct_usssoo))
	return list
end

function reading.SssssssousoE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ssssssouso)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s(), item3 = from:s(), item4 = from:s(), item5 = from:s(), item6 = from:s(), item7 = from:o(), item8 = from:u(), item9 = from:s(), item10 = from:o() }
	--: is(struct, Struct_ssssssouso)
	return struct
end

function reading.aSssssssousoE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_ssssssouso))
	local list = wire.items(from, 8, reading.SssssssousoE)
	--: is(list, List(Struct_ssssssouso))
	return list
end

function reading.ao(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.o)
	--: is(list, List(String))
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

function reading.SsssE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_sss)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s(), item3 = from:s() }
	--: is(struct, Struct_sss)
	return struct
end

function reading.aSsssE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_sss))
	local list = wire.items(from, 8, reading.SsssE)
	--: is(list, List(Struct_sss))
	return list
end

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function reading.SusE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_us)
	from:struct()
	local struct = { item1 = from:u(), item2 = from:s() }
	--: is(struct, Struct_us)
	return struct
end

function reading.aSusE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_us))
	local list = wire.items(from, 8, reading.SusE)
	--: is(list, List(Struct_us))
	return list
end

function reading.SsuuutuusuE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_suuutuusu)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:u(), item3 = from:u(), item4 = from:u(), item5 = from:t(), item6 = from:u(), item7 = from:u(), item8 = from:s(), item9 = from:u() }
	--: is(struct, Struct_suuutuusu)
	return struct
end

function reading.aSsuuutuusuE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_suuutuusu))
	local list = wire.items(from, 8, reading.SsuuutuusuE)
	--: is(list, List(Struct_suuutuusu))
	return list
end

function reading.at(from)
	--: is(from, wire.Reader)
	--: returns(List(wire.Integer64))
	local list = wire.items(from, 8, calls.readers.t)
	--: is(list, List(wire.Integer64))
	return list
end

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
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

function writing.SssE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_ss)
	--: returns()
	to:struct()
	to:s(value.item1)
	to:s(value.item2)
end

function writing.aSssE(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Struct_ss))
	--: returns()
	wire.write_items(to, 8, value, writing.SssE)
end

function writing.SsaSsvEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_saSsvE)
	--: returns()
	to:struct()
	to:s(value.item1)
	writing.aSsvE(to, value.item2)
end

function writing.aSsaSsvEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Struct_saSsvE))
	--: returns()
	wire.write_items(to, 8, value, writing.SsaSsvEE)
end

function writing.au(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Number))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.u)
end

function call.GetUnit(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetUnitAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetUnit", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { unit = from:o() }
		--: is(all, GetUnitAnswer)
		return all
	end, done)
end

function call.GetUnitByPID(object, pid, options, done)
	--: is(object, services.ObjectProxy)
	--: is(pid, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetUnitByPIDAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetUnitByPID", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(pid)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { unit = from:o() }
		--: is(all, GetUnitByPIDAnswer)
		return all
	end, done)
end

function call.GetUnitByInvocationID(object, invocation_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(invocation_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetUnitByInvocationIDAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetUnitByInvocationID", signature = "ay", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:ay(invocation_id)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { unit = from:o() }
		--: is(all, GetUnitByInvocationIDAnswer)
		return all
	end, done)
end

function call.GetUnitByControlGroup(object, cgroup, options, done)
	--: is(object, services.ObjectProxy)
	--: is(cgroup, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetUnitByControlGroupAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetUnitByControlGroup", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(cgroup)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { unit = from:o() }
		--: is(all, GetUnitByControlGroupAnswer)
		return all
	end, done)
end

function call.GetUnitByPIDFD(object, pidfd, options, done)
	--: is(object, services.ObjectProxy)
	--: is(pidfd, libc.Descriptor)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetUnitByPIDFDAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetUnitByPIDFD", signature = "h", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:h(pidfd)
	end }, "osay", function(from)
		--: is(from, wire.Reader)
		local all = { unit = from:o(), unit_id = from:s(), invocation_id = from:ay() }
		--: is(all, GetUnitByPIDFDAnswer)
		return all
	end, done)
end

function call.LoadUnit(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(LoadUnitAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "LoadUnit", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { unit = from:o() }
		--: is(all, LoadUnitAnswer)
		return all
	end, done)
end

function call.StartUnit(object, name, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(StartUnitAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "StartUnit", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(mode)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { job = from:o() }
		--: is(all, StartUnitAnswer)
		return all
	end, done)
end

function call.StartUnitWithFlags(object, name, mode, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(mode, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(StartUnitWithFlagsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "StartUnitWithFlags", signature = "sst", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(mode)
		to:t(flags)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { job = from:o() }
		--: is(all, StartUnitWithFlagsAnswer)
		return all
	end, done)
end

function call.StartUnitReplace(object, old_unit, new_unit, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(old_unit, String)
	--: is(new_unit, String)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(StartUnitReplaceAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "StartUnitReplace", signature = "sss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(old_unit)
		to:s(new_unit)
		to:s(mode)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { job = from:o() }
		--: is(all, StartUnitReplaceAnswer)
		return all
	end, done)
end

function call.StopUnit(object, name, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(StopUnitAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "StopUnit", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(mode)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { job = from:o() }
		--: is(all, StopUnitAnswer)
		return all
	end, done)
end

function call.ReloadUnit(object, name, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ReloadUnitAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ReloadUnit", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(mode)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { job = from:o() }
		--: is(all, ReloadUnitAnswer)
		return all
	end, done)
end

function call.RestartUnit(object, name, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(RestartUnitAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RestartUnit", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(mode)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { job = from:o() }
		--: is(all, RestartUnitAnswer)
		return all
	end, done)
end

function call.TryRestartUnit(object, name, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(TryRestartUnitAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "TryRestartUnit", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(mode)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { job = from:o() }
		--: is(all, TryRestartUnitAnswer)
		return all
	end, done)
end

function call.ReloadOrRestartUnit(object, name, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ReloadOrRestartUnitAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ReloadOrRestartUnit", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(mode)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { job = from:o() }
		--: is(all, ReloadOrRestartUnitAnswer)
		return all
	end, done)
end

function call.ReloadOrTryRestartUnit(object, name, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ReloadOrTryRestartUnitAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ReloadOrTryRestartUnit", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(mode)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { job = from:o() }
		--: is(all, ReloadOrTryRestartUnitAnswer)
		return all
	end, done)
end

function call.EnqueueUnitJob(object, name, job_type, job_mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(job_type, String)
	--: is(job_mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(EnqueueUnitJobAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "EnqueueUnitJob", signature = "sss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(job_type)
		to:s(job_mode)
	end }, "uososa(uosos)", function(from)
		--: is(from, wire.Reader)
		local all = { job_id = from:u(), job_path = from:o(), unit_id = from:s(), unit_path = from:o(), job_type = from:s(), affected_jobs = reading.aSuososE(from) }
		--: is(all, EnqueueUnitJobAnswer)
		return all
	end, done)
end

function call.EnqueueUnitJobMany(object, units, job_type, job_mode, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(units, List(String))
	--: is(job_type, String)
	--: is(job_mode, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(EnqueueUnitJobManyAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "EnqueueUnitJobMany", signature = "assst", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, units)
		to:s(job_type)
		to:s(job_mode)
		to:t(flags)
	end }, "a(uosos)", function(from)
		--: is(from, wire.Reader)
		local all = { jobs = reading.aSuososE(from) }
		--: is(all, EnqueueUnitJobManyAnswer)
		return all
	end, done)
end

function call.KillUnit(object, name, whom, signal, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(whom, String)
	--: is(signal, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "KillUnit", signature = "ssi", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(whom)
		to:i(signal)
	end }, "", calls.read_empty_reply, done)
end

function call.KillUnitSubgroup(object, name, whom, subgroup, signal, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(whom, String)
	--: is(subgroup, String)
	--: is(signal, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "KillUnitSubgroup", signature = "sssi", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(whom)
		to:s(subgroup)
		to:i(signal)
	end }, "", calls.read_empty_reply, done)
end

function call.QueueSignalUnit(object, name, whom, signal, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(whom, String)
	--: is(signal, Number)
	--: is(value, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "QueueSignalUnit", signature = "ssii", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(whom)
		to:i(signal)
		to:i(value)
	end }, "", calls.read_empty_reply, done)
end

function call.CleanUnit(object, name, mask, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(mask, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CleanUnit", signature = "sas", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		writing.as(to, mask)
	end }, "", calls.read_empty_reply, done)
end

function call.FreezeUnit(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "FreezeUnit", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "", calls.read_empty_reply, done)
end

function call.ThawUnit(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ThawUnit", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "", calls.read_empty_reply, done)
end

function call.ResetFailedUnit(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ResetFailedUnit", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "", calls.read_empty_reply, done)
end

function call.SetUnitProperties(object, name, runtime, properties, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(runtime, Boolean)
	--: is(properties, List(Struct_sv))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetUnitProperties", signature = "sba(sv)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:b(runtime)
		writing.aSsvE(to, properties)
	end }, "", calls.read_empty_reply, done)
end

function call.BindMountUnit(object, name, source, destination, read_only, mkdir, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(source, String)
	--: is(destination, String)
	--: is(read_only, Boolean)
	--: is(mkdir, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "BindMountUnit", signature = "sssbb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(source)
		to:s(destination)
		to:b(read_only)
		to:b(mkdir)
	end }, "", calls.read_empty_reply, done)
end

function call.MountImageUnit(object, name, source, destination, read_only, mkdir, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(source, String)
	--: is(destination, String)
	--: is(read_only, Boolean)
	--: is(mkdir, Boolean)
	--: is(options_, List(Struct_ss))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "MountImageUnit", signature = "sssbba(ss)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(source)
		to:s(destination)
		to:b(read_only)
		to:b(mkdir)
		writing.aSssE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.RefUnit(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RefUnit", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "", calls.read_empty_reply, done)
end

function call.UnrefUnit(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnrefUnit", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "", calls.read_empty_reply, done)
end

function call.StartTransientUnit(object, name, mode, properties, aux, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(mode, String)
	--: is(properties, List(Struct_sv))
	--: is(aux, List(Struct_saSsvE))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(StartTransientUnitAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "StartTransientUnit", signature = "ssa(sv)a(sa(sv))", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:s(mode)
		writing.aSsvE(to, properties)
		writing.aSsaSsvEE(to, aux)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { job = from:o() }
		--: is(all, StartTransientUnitAnswer)
		return all
	end, done)
end

function call.GetUnitProcesses(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetUnitProcessesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetUnitProcesses", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "a(sus)", function(from)
		--: is(from, wire.Reader)
		local all = { processes = reading.aSsusE(from) }
		--: is(all, GetUnitProcessesAnswer)
		return all
	end, done)
end

function call.AttachProcessesToUnit(object, unit_name, subcgroup, pids, options, done)
	--: is(object, services.ObjectProxy)
	--: is(unit_name, String)
	--: is(subcgroup, String)
	--: is(pids, List(Number))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AttachProcessesToUnit", signature = "ssau", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(unit_name)
		to:s(subcgroup)
		writing.au(to, pids)
	end }, "", calls.read_empty_reply, done)
end

function call.RemoveSubgroupFromUnit(object, unit_name, subcgroup, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(unit_name, String)
	--: is(subcgroup, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RemoveSubgroupFromUnit", signature = "sst", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(unit_name)
		to:s(subcgroup)
		to:t(flags)
	end }, "", calls.read_empty_reply, done)
end

function call.AbandonScope(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AbandonScope", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "", calls.read_empty_reply, done)
end

function call.GetJob(object, id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(id, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetJobAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetJob", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(id)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { job = from:o() }
		--: is(all, GetJobAnswer)
		return all
	end, done)
end

function call.GetJobAfter(object, id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(id, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetJobAfterAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetJobAfter", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(id)
	end }, "a(usssoo)", function(from)
		--: is(from, wire.Reader)
		local all = { jobs = reading.aSusssooE(from) }
		--: is(all, GetJobAfterAnswer)
		return all
	end, done)
end

function call.GetJobBefore(object, id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(id, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetJobBeforeAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetJobBefore", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(id)
	end }, "a(usssoo)", function(from)
		--: is(from, wire.Reader)
		local all = { jobs = reading.aSusssooE(from) }
		--: is(all, GetJobBeforeAnswer)
		return all
	end, done)
end

function call.CancelJob(object, id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(id, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CancelJob", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(id)
	end }, "", calls.read_empty_reply, done)
end

function call.ClearJobs(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ClearJobs", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.ResetFailed(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ResetFailed", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.SetShowStatus(object, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetShowStatus", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(mode)
	end }, "", calls.read_empty_reply, done)
end

function call.ListUnits(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListUnitsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListUnits", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(ssssssouso)", function(from)
		--: is(from, wire.Reader)
		local all = { units = reading.aSssssssousoE(from) }
		--: is(all, ListUnitsAnswer)
		return all
	end, done)
end

function call.ListUnitsFiltered(object, states, options, done)
	--: is(object, services.ObjectProxy)
	--: is(states, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListUnitsFilteredAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListUnitsFiltered", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, states)
	end }, "a(ssssssouso)", function(from)
		--: is(from, wire.Reader)
		local all = { units = reading.aSssssssousoE(from) }
		--: is(all, ListUnitsFilteredAnswer)
		return all
	end, done)
end

function call.ListUnitsByPatterns(object, states, patterns, options, done)
	--: is(object, services.ObjectProxy)
	--: is(states, List(String))
	--: is(patterns, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListUnitsByPatternsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListUnitsByPatterns", signature = "asas", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, states)
		writing.as(to, patterns)
	end }, "a(ssssssouso)", function(from)
		--: is(from, wire.Reader)
		local all = { units = reading.aSssssssousoE(from) }
		--: is(all, ListUnitsByPatternsAnswer)
		return all
	end, done)
end

function call.ListUnitsByNames(object, names, options, done)
	--: is(object, services.ObjectProxy)
	--: is(names, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListUnitsByNamesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListUnitsByNames", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, names)
	end }, "a(ssssssouso)", function(from)
		--: is(from, wire.Reader)
		local all = { units = reading.aSssssssousoE(from) }
		--: is(all, ListUnitsByNamesAnswer)
		return all
	end, done)
end

function call.ListJobs(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListJobsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListJobs", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(usssoo)", function(from)
		--: is(from, wire.Reader)
		local all = { jobs = reading.aSusssooE(from) }
		--: is(all, ListJobsAnswer)
		return all
	end, done)
end

function call.Subscribe(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Subscribe", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Unsubscribe(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Unsubscribe", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Dump(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(DumpAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Dump", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { output = from:s() }
		--: is(all, DumpAnswer)
		return all
	end, done)
end

function call.DumpUnitsMatchingPatterns(object, patterns, options, done)
	--: is(object, services.ObjectProxy)
	--: is(patterns, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(DumpUnitsMatchingPatternsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DumpUnitsMatchingPatterns", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, patterns)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { output = from:s() }
		--: is(all, DumpUnitsMatchingPatternsAnswer)
		return all
	end, done)
end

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

function call.DumpUnitsMatchingPatternsByFileDescriptor(object, patterns, options, done)
	--: is(object, services.ObjectProxy)
	--: is(patterns, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(DumpUnitsMatchingPatternsByFileDescriptorAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DumpUnitsMatchingPatternsByFileDescriptor", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, patterns)
	end }, "h", function(from)
		--: is(from, wire.Reader)
		local all = { fd = from:h() }
		--: is(all, DumpUnitsMatchingPatternsByFileDescriptorAnswer)
		return all
	end, done)
end

function call.Reload(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Reload", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Reexecute(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Reexecute", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Exit(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Exit", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Reboot(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Reboot", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.SoftReboot(object, new_root, options, done)
	--: is(object, services.ObjectProxy)
	--: is(new_root, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SoftReboot", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(new_root)
	end }, "", calls.read_empty_reply, done)
end

function call.PowerOff(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "PowerOff", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Halt(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Halt", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.KExec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "KExec", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.SwitchRoot(object, new_root, init, options, done)
	--: is(object, services.ObjectProxy)
	--: is(new_root, String)
	--: is(init, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SwitchRoot", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(new_root)
		to:s(init)
	end }, "", calls.read_empty_reply, done)
end

function call.SetEnvironment(object, assignments, options, done)
	--: is(object, services.ObjectProxy)
	--: is(assignments, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetEnvironment", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, assignments)
	end }, "", calls.read_empty_reply, done)
end

function call.UnsetEnvironment(object, names, options, done)
	--: is(object, services.ObjectProxy)
	--: is(names, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnsetEnvironment", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, names)
	end }, "", calls.read_empty_reply, done)
end

function call.UnsetAndSetEnvironment(object, names, assignments, options, done)
	--: is(object, services.ObjectProxy)
	--: is(names, List(String))
	--: is(assignments, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnsetAndSetEnvironment", signature = "asas", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, names)
		writing.as(to, assignments)
	end }, "", calls.read_empty_reply, done)
end

function call.EnqueueMarkedJobs(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(EnqueueMarkedJobsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "EnqueueMarkedJobs", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "ao", function(from)
		--: is(from, wire.Reader)
		local all = { jobs = reading.ao(from) }
		--: is(all, EnqueueMarkedJobsAnswer)
		return all
	end, done)
end

function call.ListUnitFiles(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListUnitFilesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListUnitFiles", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(ss)", function(from)
		--: is(from, wire.Reader)
		local all = { unit_files = reading.aSssE(from) }
		--: is(all, ListUnitFilesAnswer)
		return all
	end, done)
end

function call.ListUnitFilesByPatterns(object, states, patterns, options, done)
	--: is(object, services.ObjectProxy)
	--: is(states, List(String))
	--: is(patterns, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListUnitFilesByPatternsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListUnitFilesByPatterns", signature = "asas", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, states)
		writing.as(to, patterns)
	end }, "a(ss)", function(from)
		--: is(from, wire.Reader)
		local all = { unit_files = reading.aSssE(from) }
		--: is(all, ListUnitFilesByPatternsAnswer)
		return all
	end, done)
end

function call.GetUnitFileState(object, file, options, done)
	--: is(object, services.ObjectProxy)
	--: is(file, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetUnitFileStateAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetUnitFileState", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(file)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { state = from:s() }
		--: is(all, GetUnitFileStateAnswer)
		return all
	end, done)
end

function call.EnableUnitFiles(object, files, runtime, force, options, done)
	--: is(object, services.ObjectProxy)
	--: is(files, List(String))
	--: is(runtime, Boolean)
	--: is(force, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(EnableUnitFilesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "EnableUnitFiles", signature = "asbb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, files)
		to:b(runtime)
		to:b(force)
	end }, "ba(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { carries_install_info = from:b(), changes = reading.aSsssE(from) }
		--: is(all, EnableUnitFilesAnswer)
		return all
	end, done)
end

function call.DisableUnitFiles(object, files, runtime, options, done)
	--: is(object, services.ObjectProxy)
	--: is(files, List(String))
	--: is(runtime, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(DisableUnitFilesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DisableUnitFiles", signature = "asb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, files)
		to:b(runtime)
	end }, "a(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { changes = reading.aSsssE(from) }
		--: is(all, DisableUnitFilesAnswer)
		return all
	end, done)
end

function call.EnableUnitFilesWithFlags(object, files, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(files, List(String))
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(EnableUnitFilesWithFlagsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "EnableUnitFilesWithFlags", signature = "ast", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, files)
		to:t(flags)
	end }, "ba(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { carries_install_info = from:b(), changes = reading.aSsssE(from) }
		--: is(all, EnableUnitFilesWithFlagsAnswer)
		return all
	end, done)
end

function call.DisableUnitFilesWithFlags(object, files, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(files, List(String))
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(DisableUnitFilesWithFlagsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DisableUnitFilesWithFlags", signature = "ast", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, files)
		to:t(flags)
	end }, "a(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { changes = reading.aSsssE(from) }
		--: is(all, DisableUnitFilesWithFlagsAnswer)
		return all
	end, done)
end

function call.DisableUnitFilesWithFlagsAndInstallInfo(object, files, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(files, List(String))
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(DisableUnitFilesWithFlagsAndInstallInfoAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DisableUnitFilesWithFlagsAndInstallInfo", signature = "ast", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, files)
		to:t(flags)
	end }, "ba(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { carries_install_info = from:b(), changes = reading.aSsssE(from) }
		--: is(all, DisableUnitFilesWithFlagsAndInstallInfoAnswer)
		return all
	end, done)
end

function call.ReenableUnitFiles(object, files, runtime, force, options, done)
	--: is(object, services.ObjectProxy)
	--: is(files, List(String))
	--: is(runtime, Boolean)
	--: is(force, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ReenableUnitFilesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ReenableUnitFiles", signature = "asbb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, files)
		to:b(runtime)
		to:b(force)
	end }, "ba(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { carries_install_info = from:b(), changes = reading.aSsssE(from) }
		--: is(all, ReenableUnitFilesAnswer)
		return all
	end, done)
end

function call.LinkUnitFiles(object, files, runtime, force, options, done)
	--: is(object, services.ObjectProxy)
	--: is(files, List(String))
	--: is(runtime, Boolean)
	--: is(force, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(LinkUnitFilesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "LinkUnitFiles", signature = "asbb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, files)
		to:b(runtime)
		to:b(force)
	end }, "a(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { changes = reading.aSsssE(from) }
		--: is(all, LinkUnitFilesAnswer)
		return all
	end, done)
end

function call.PresetUnitFiles(object, files, runtime, force, options, done)
	--: is(object, services.ObjectProxy)
	--: is(files, List(String))
	--: is(runtime, Boolean)
	--: is(force, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(PresetUnitFilesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "PresetUnitFiles", signature = "asbb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, files)
		to:b(runtime)
		to:b(force)
	end }, "ba(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { carries_install_info = from:b(), changes = reading.aSsssE(from) }
		--: is(all, PresetUnitFilesAnswer)
		return all
	end, done)
end

function call.PresetUnitFilesWithMode(object, files, mode, runtime, force, options, done)
	--: is(object, services.ObjectProxy)
	--: is(files, List(String))
	--: is(mode, String)
	--: is(runtime, Boolean)
	--: is(force, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(PresetUnitFilesWithModeAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "PresetUnitFilesWithMode", signature = "assbb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, files)
		to:s(mode)
		to:b(runtime)
		to:b(force)
	end }, "ba(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { carries_install_info = from:b(), changes = reading.aSsssE(from) }
		--: is(all, PresetUnitFilesWithModeAnswer)
		return all
	end, done)
end

function call.MaskUnitFiles(object, files, runtime, force, options, done)
	--: is(object, services.ObjectProxy)
	--: is(files, List(String))
	--: is(runtime, Boolean)
	--: is(force, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(MaskUnitFilesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "MaskUnitFiles", signature = "asbb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, files)
		to:b(runtime)
		to:b(force)
	end }, "a(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { changes = reading.aSsssE(from) }
		--: is(all, MaskUnitFilesAnswer)
		return all
	end, done)
end

function call.UnmaskUnitFiles(object, files, runtime, options, done)
	--: is(object, services.ObjectProxy)
	--: is(files, List(String))
	--: is(runtime, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(UnmaskUnitFilesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnmaskUnitFiles", signature = "asb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, files)
		to:b(runtime)
	end }, "a(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { changes = reading.aSsssE(from) }
		--: is(all, UnmaskUnitFilesAnswer)
		return all
	end, done)
end

function call.RevertUnitFiles(object, files, options, done)
	--: is(object, services.ObjectProxy)
	--: is(files, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(RevertUnitFilesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RevertUnitFiles", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, files)
	end }, "a(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { changes = reading.aSsssE(from) }
		--: is(all, RevertUnitFilesAnswer)
		return all
	end, done)
end

function call.SetDefaultTarget(object, name, force, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(force, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(SetDefaultTargetAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetDefaultTarget", signature = "sb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:b(force)
	end }, "a(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { changes = reading.aSsssE(from) }
		--: is(all, SetDefaultTargetAnswer)
		return all
	end, done)
end

function call.GetDefaultTarget(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetDefaultTargetAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetDefaultTarget", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { name = from:s() }
		--: is(all, GetDefaultTargetAnswer)
		return all
	end, done)
end

function call.PresetAllUnitFiles(object, mode, runtime, force, options, done)
	--: is(object, services.ObjectProxy)
	--: is(mode, String)
	--: is(runtime, Boolean)
	--: is(force, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(PresetAllUnitFilesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "PresetAllUnitFiles", signature = "sbb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(mode)
		to:b(runtime)
		to:b(force)
	end }, "a(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { changes = reading.aSsssE(from) }
		--: is(all, PresetAllUnitFilesAnswer)
		return all
	end, done)
end

function call.AddDependencyUnitFiles(object, files, target, type_, runtime, force, options, done)
	--: is(object, services.ObjectProxy)
	--: is(files, List(String))
	--: is(target, String)
	--: is(type_, String)
	--: is(runtime, Boolean)
	--: is(force, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AddDependencyUnitFilesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AddDependencyUnitFiles", signature = "asssbb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, files)
		to:s(target)
		to:s(type_)
		to:b(runtime)
		to:b(force)
	end }, "a(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { changes = reading.aSsssE(from) }
		--: is(all, AddDependencyUnitFilesAnswer)
		return all
	end, done)
end

function call.GetUnitFileLinks(object, name, runtime, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(runtime, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetUnitFileLinksAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetUnitFileLinks", signature = "sb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:b(runtime)
	end }, "as", function(from)
		--: is(from, wire.Reader)
		local all = { links = reading.as(from) }
		--: is(all, GetUnitFileLinksAnswer)
		return all
	end, done)
end

function call.SetExitCode(object, number, options, done)
	--: is(object, services.ObjectProxy)
	--: is(number, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetExitCode", signature = "y", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:y(number)
	end }, "", calls.read_empty_reply, done)
end

function call.LookupDynamicUserByName(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(LookupDynamicUserByNameAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "LookupDynamicUserByName", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "u", function(from)
		--: is(from, wire.Reader)
		local all = { uid = from:u() }
		--: is(all, LookupDynamicUserByNameAnswer)
		return all
	end, done)
end

function call.LookupDynamicUserByUID(object, uid, options, done)
	--: is(object, services.ObjectProxy)
	--: is(uid, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(LookupDynamicUserByUIDAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "LookupDynamicUserByUID", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(uid)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { name = from:s() }
		--: is(all, LookupDynamicUserByUIDAnswer)
		return all
	end, done)
end

function call.GetDynamicUsers(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetDynamicUsersAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetDynamicUsers", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(us)", function(from)
		--: is(from, wire.Reader)
		local all = { users = reading.aSusE(from) }
		--: is(all, GetDynamicUsersAnswer)
		return all
	end, done)
end

function call.DumpUnitFileDescriptorStore(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(DumpUnitFileDescriptorStoreAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DumpUnitFileDescriptorStore", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "a(suuutuusu)", function(from)
		--: is(from, wire.Reader)
		local all = { entries = reading.aSsuuutuusuE(from) }
		--: is(all, DumpUnitFileDescriptorStoreAnswer)
		return all
	end, done)
end

function hear.UnitNew(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(UnitNewSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "UnitNew", "so", function(from)
		--: is(from, wire.Reader)
		local all = { id = from:s(), unit = from:o() }
		--: is(all, UnitNewSignal)
		return all
	end, heard)
end

function hear.UnitRemoved(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(UnitRemovedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "UnitRemoved", "so", function(from)
		--: is(from, wire.Reader)
		local all = { id = from:s(), unit = from:o() }
		--: is(all, UnitRemovedSignal)
		return all
	end, heard)
end

function hear.JobNew(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(JobNewSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "JobNew", "uos", function(from)
		--: is(from, wire.Reader)
		local all = { id = from:u(), job = from:o(), unit = from:s() }
		--: is(all, JobNewSignal)
		return all
	end, heard)
end

function hear.JobRemoved(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(JobRemovedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "JobRemoved", "uoss", function(from)
		--: is(from, wire.Reader)
		local all = { id = from:u(), job = from:o(), unit = from:s(), result = from:s() }
		--: is(all, JobRemovedSignal)
		return all
	end, heard)
end

function hear.StartupFinished(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(StartupFinishedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "StartupFinished", "tttttt", function(from)
		--: is(from, wire.Reader)
		local all = { firmware = from:t(), loader = from:t(), kernel = from:t(), initrd = from:t(), userspace = from:t(), total = from:t() }
		--: is(all, StartupFinishedSignal)
		return all
	end, heard)
end

function hear.UnitFilesChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "UnitFilesChanged", "", calls.read_empty_reply, heard)
end

function hear.Reloading(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(ReloadingSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Reloading", "b", function(from)
		--: is(from, wire.Reader)
		local all = { active = from:b() }
		--: is(all, ReloadingSignal)
		return all
	end, heard)
end

function read.Version(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Version", "s", calls.readers.s, options, done)
end

function read.Features(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Features", "s", calls.readers.s, options, done)
end

function read.Virtualization(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Virtualization", "s", calls.readers.s, options, done)
end

function read.ConfidentialVirtualization(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ConfidentialVirtualization", "s", calls.readers.s, options, done)
end

function read.Architecture(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Architecture", "s", calls.readers.s, options, done)
end

function read.Tainted(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Tainted", "s", calls.readers.s, options, done)
end

function read.FirmwareTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FirmwareTimestamp", "t", calls.readers.t, options, done)
end

function read.FirmwareTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FirmwareTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.LoaderTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LoaderTimestamp", "t", calls.readers.t, options, done)
end

function read.LoaderTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LoaderTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.KernelTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "KernelTimestamp", "t", calls.readers.t, options, done)
end

function read.KernelTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "KernelTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.InitRDTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InitRDTimestamp", "t", calls.readers.t, options, done)
end

function read.InitRDTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InitRDTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.UserspaceTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UserspaceTimestamp", "t", calls.readers.t, options, done)
end

function read.UserspaceTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UserspaceTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.FinishTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FinishTimestamp", "t", calls.readers.t, options, done)
end

function read.FinishTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FinishTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.ShutdownStartTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ShutdownStartTimestamp", "t", calls.readers.t, options, done)
end

function read.ShutdownStartTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ShutdownStartTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.ShutdownFinishTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ShutdownFinishTimestamp", "t", calls.readers.t, options, done)
end

function read.ShutdownFinishTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ShutdownFinishTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.PreviousShutdownStartTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PreviousShutdownStartTimestamp", "t", calls.readers.t, options, done)
end

function read.PreviousShutdownStartTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PreviousShutdownStartTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.PreviousShutdownFinishTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PreviousShutdownFinishTimestamp", "t", calls.readers.t, options, done)
end

function read.PreviousShutdownFinishTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PreviousShutdownFinishTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.PreviousShutdownLateStartTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PreviousShutdownLateStartTimestamp", "t", calls.readers.t, options, done)
end

function read.PreviousShutdownLateStartTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PreviousShutdownLateStartTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.PreviousShutdownLateFinishTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PreviousShutdownLateFinishTimestamp", "t", calls.readers.t, options, done)
end

function read.PreviousShutdownLateFinishTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PreviousShutdownLateFinishTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.SecurityStartTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SecurityStartTimestamp", "t", calls.readers.t, options, done)
end

function read.SecurityStartTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SecurityStartTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.SecurityFinishTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SecurityFinishTimestamp", "t", calls.readers.t, options, done)
end

function read.SecurityFinishTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SecurityFinishTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.GeneratorsStartTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "GeneratorsStartTimestamp", "t", calls.readers.t, options, done)
end

function read.GeneratorsStartTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "GeneratorsStartTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.GeneratorsFinishTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "GeneratorsFinishTimestamp", "t", calls.readers.t, options, done)
end

function read.GeneratorsFinishTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "GeneratorsFinishTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.UnitsLoadStartTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UnitsLoadStartTimestamp", "t", calls.readers.t, options, done)
end

function read.UnitsLoadStartTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UnitsLoadStartTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.UnitsLoadFinishTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UnitsLoadFinishTimestamp", "t", calls.readers.t, options, done)
end

function read.UnitsLoadFinishTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UnitsLoadFinishTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.UnitsLoadTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UnitsLoadTimestamp", "t", calls.readers.t, options, done)
end

function read.UnitsLoadTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UnitsLoadTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.InitRDSecurityStartTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InitRDSecurityStartTimestamp", "t", calls.readers.t, options, done)
end

function read.InitRDSecurityStartTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InitRDSecurityStartTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.InitRDSecurityFinishTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InitRDSecurityFinishTimestamp", "t", calls.readers.t, options, done)
end

function read.InitRDSecurityFinishTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InitRDSecurityFinishTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.InitRDGeneratorsStartTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InitRDGeneratorsStartTimestamp", "t", calls.readers.t, options, done)
end

function read.InitRDGeneratorsStartTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InitRDGeneratorsStartTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.InitRDGeneratorsFinishTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InitRDGeneratorsFinishTimestamp", "t", calls.readers.t, options, done)
end

function read.InitRDGeneratorsFinishTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InitRDGeneratorsFinishTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.InitRDUnitsLoadStartTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InitRDUnitsLoadStartTimestamp", "t", calls.readers.t, options, done)
end

function read.InitRDUnitsLoadStartTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InitRDUnitsLoadStartTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.InitRDUnitsLoadFinishTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InitRDUnitsLoadFinishTimestamp", "t", calls.readers.t, options, done)
end

function read.InitRDUnitsLoadFinishTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InitRDUnitsLoadFinishTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.LogLevel(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LogLevel", "s", calls.readers.s, options, done)
end

function write.LogLevel(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "LogLevel", "s", function(to)
		--: is(to, wire.Writer)
		to:s(value)
	end, options, done)
end

function read.LogTarget(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LogTarget", "s", calls.readers.s, options, done)
end

function write.LogTarget(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "LogTarget", "s", function(to)
		--: is(to, wire.Writer)
		to:s(value)
	end, options, done)
end

function read.NNames(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NNames", "u", calls.readers.u, options, done)
end

function read.NFailedUnits(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NFailedUnits", "u", calls.readers.u, options, done)
end

function read.NJobs(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NJobs", "u", calls.readers.u, options, done)
end

function read.NInstalledJobs(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NInstalledJobs", "u", calls.readers.u, options, done)
end

function read.NFailedJobs(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NFailedJobs", "u", calls.readers.u, options, done)
end

function read.TransactionsWithOrderingCycle(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(wire.Integer64)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TransactionsWithOrderingCycle", "at", reading.at, options, done)
end

function read.Progress(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Progress", "d", calls.readers.d, options, done)
end

function read.Environment(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Environment", "as", reading.as, options, done)
end

function read.ConfirmSpawn(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ConfirmSpawn", "b", calls.readers.b, options, done)
end

function read.ShowStatus(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ShowStatus", "b", calls.readers.b, options, done)
end

function read.UnitPath(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UnitPath", "as", reading.as, options, done)
end

function read.DefaultStandardOutput(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultStandardOutput", "s", calls.readers.s, options, done)
end

function read.DefaultStandardError(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultStandardError", "s", calls.readers.s, options, done)
end

function read.WatchdogDevice(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WatchdogDevice", "s", calls.readers.s, options, done)
end

function read.WatchdogLastPingTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WatchdogLastPingTimestamp", "t", calls.readers.t, options, done)
end

function read.WatchdogLastPingTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WatchdogLastPingTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.RuntimeWatchdogUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RuntimeWatchdogUSec", "t", calls.readers.t, options, done)
end

function write.RuntimeWatchdogUSec(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "RuntimeWatchdogUSec", "t", function(to)
		--: is(to, wire.Writer)
		to:t(value)
	end, options, done)
end

function read.RuntimeWatchdogPreUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RuntimeWatchdogPreUSec", "t", calls.readers.t, options, done)
end

function write.RuntimeWatchdogPreUSec(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "RuntimeWatchdogPreUSec", "t", function(to)
		--: is(to, wire.Writer)
		to:t(value)
	end, options, done)
end

function read.RuntimeWatchdogPreGovernor(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RuntimeWatchdogPreGovernor", "s", calls.readers.s, options, done)
end

function write.RuntimeWatchdogPreGovernor(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "RuntimeWatchdogPreGovernor", "s", function(to)
		--: is(to, wire.Writer)
		to:s(value)
	end, options, done)
end

function read.RebootWatchdogUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RebootWatchdogUSec", "t", calls.readers.t, options, done)
end

function write.RebootWatchdogUSec(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "RebootWatchdogUSec", "t", function(to)
		--: is(to, wire.Writer)
		to:t(value)
	end, options, done)
end

function read.KExecWatchdogUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "KExecWatchdogUSec", "t", calls.readers.t, options, done)
end

function write.KExecWatchdogUSec(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "KExecWatchdogUSec", "t", function(to)
		--: is(to, wire.Writer)
		to:t(value)
	end, options, done)
end

function read.ServiceWatchdogs(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ServiceWatchdogs", "b", calls.readers.b, options, done)
end

function write.ServiceWatchdogs(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "ServiceWatchdogs", "b", function(to)
		--: is(to, wire.Writer)
		to:b(value)
	end, options, done)
end

function read.ControlGroup(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ControlGroup", "s", calls.readers.s, options, done)
end

function read.SystemState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SystemState", "s", calls.readers.s, options, done)
end

function read.ExitCode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExitCode", "y", calls.readers.y, options, done)
end

function read.DefaultTimerAccuracyUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultTimerAccuracyUSec", "t", calls.readers.t, options, done)
end

function read.DefaultTimeoutStartUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultTimeoutStartUSec", "t", calls.readers.t, options, done)
end

function read.DefaultTimeoutStopUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultTimeoutStopUSec", "t", calls.readers.t, options, done)
end

function read.DefaultTimeoutAbortUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultTimeoutAbortUSec", "t", calls.readers.t, options, done)
end

function read.DefaultDeviceTimeoutUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultDeviceTimeoutUSec", "t", calls.readers.t, options, done)
end

function read.DefaultRestartUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultRestartUSec", "t", calls.readers.t, options, done)
end

function read.DefaultStartLimitIntervalUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultStartLimitIntervalUSec", "t", calls.readers.t, options, done)
end

function read.DefaultStartLimitBurst(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultStartLimitBurst", "u", calls.readers.u, options, done)
end

function read.EventLoopRateLimitIntervalUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EventLoopRateLimitIntervalUSec", "t", calls.readers.t, options, done)
end

function read.EventLoopRateLimitBurst(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EventLoopRateLimitBurst", "u", calls.readers.u, options, done)
end

function read.DefaultIOAccounting(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultIOAccounting", "b", calls.readers.b, options, done)
end

function read.DefaultIPAccounting(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultIPAccounting", "b", calls.readers.b, options, done)
end

function read.DefaultMemoryAccounting(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultMemoryAccounting", "b", calls.readers.b, options, done)
end

function read.DefaultTasksAccounting(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultTasksAccounting", "b", calls.readers.b, options, done)
end

function read.DefaultLimitCPU(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitCPU", "t", calls.readers.t, options, done)
end

function read.DefaultLimitCPUSoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitCPUSoft", "t", calls.readers.t, options, done)
end

function read.DefaultLimitFSIZE(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitFSIZE", "t", calls.readers.t, options, done)
end

function read.DefaultLimitFSIZESoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitFSIZESoft", "t", calls.readers.t, options, done)
end

function read.DefaultLimitDATA(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitDATA", "t", calls.readers.t, options, done)
end

function read.DefaultLimitDATASoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitDATASoft", "t", calls.readers.t, options, done)
end

function read.DefaultLimitSTACK(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitSTACK", "t", calls.readers.t, options, done)
end

function read.DefaultLimitSTACKSoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitSTACKSoft", "t", calls.readers.t, options, done)
end

function read.DefaultLimitCORE(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitCORE", "t", calls.readers.t, options, done)
end

function read.DefaultLimitCORESoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitCORESoft", "t", calls.readers.t, options, done)
end

function read.DefaultLimitRSS(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitRSS", "t", calls.readers.t, options, done)
end

function read.DefaultLimitRSSSoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitRSSSoft", "t", calls.readers.t, options, done)
end

function read.DefaultLimitNOFILE(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitNOFILE", "t", calls.readers.t, options, done)
end

function read.DefaultLimitNOFILESoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitNOFILESoft", "t", calls.readers.t, options, done)
end

function read.DefaultLimitAS(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitAS", "t", calls.readers.t, options, done)
end

function read.DefaultLimitASSoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitASSoft", "t", calls.readers.t, options, done)
end

function read.DefaultLimitNPROC(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitNPROC", "t", calls.readers.t, options, done)
end

function read.DefaultLimitNPROCSoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitNPROCSoft", "t", calls.readers.t, options, done)
end

function read.DefaultLimitMEMLOCK(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitMEMLOCK", "t", calls.readers.t, options, done)
end

function read.DefaultLimitMEMLOCKSoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitMEMLOCKSoft", "t", calls.readers.t, options, done)
end

function read.DefaultLimitLOCKS(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitLOCKS", "t", calls.readers.t, options, done)
end

function read.DefaultLimitLOCKSSoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitLOCKSSoft", "t", calls.readers.t, options, done)
end

function read.DefaultLimitSIGPENDING(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitSIGPENDING", "t", calls.readers.t, options, done)
end

function read.DefaultLimitSIGPENDINGSoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitSIGPENDINGSoft", "t", calls.readers.t, options, done)
end

function read.DefaultLimitMSGQUEUE(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitMSGQUEUE", "t", calls.readers.t, options, done)
end

function read.DefaultLimitMSGQUEUESoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitMSGQUEUESoft", "t", calls.readers.t, options, done)
end

function read.DefaultLimitNICE(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitNICE", "t", calls.readers.t, options, done)
end

function read.DefaultLimitNICESoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitNICESoft", "t", calls.readers.t, options, done)
end

function read.DefaultLimitRTPRIO(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitRTPRIO", "t", calls.readers.t, options, done)
end

function read.DefaultLimitRTPRIOSoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitRTPRIOSoft", "t", calls.readers.t, options, done)
end

function read.DefaultLimitRTTIME(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitRTTIME", "t", calls.readers.t, options, done)
end

function read.DefaultLimitRTTIMESoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultLimitRTTIMESoft", "t", calls.readers.t, options, done)
end

function read.DefaultTasksMax(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultTasksMax", "t", calls.readers.t, options, done)
end

function read.DefaultMemoryPressureThresholdUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultMemoryPressureThresholdUSec", "t", calls.readers.t, options, done)
end

function read.DefaultMemoryPressureWatch(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultMemoryPressureWatch", "s", calls.readers.s, options, done)
end

function read.DefaultCPUPressureThresholdUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultCPUPressureThresholdUSec", "t", calls.readers.t, options, done)
end

function read.DefaultCPUPressureWatch(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultCPUPressureWatch", "s", calls.readers.s, options, done)
end

function read.DefaultIOPressureThresholdUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultIOPressureThresholdUSec", "t", calls.readers.t, options, done)
end

function read.DefaultIOPressureWatch(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultIOPressureWatch", "s", calls.readers.s, options, done)
end

function read.TimerSlackNSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TimerSlackNSec", "t", calls.readers.t, options, done)
end

function read.DefaultOOMPolicy(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultOOMPolicy", "s", calls.readers.s, options, done)
end

function read.DefaultOOMScoreAdjust(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultOOMScoreAdjust", "i", calls.readers.i, options, done)
end

function read.DefaultRestrictSUIDSGID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultRestrictSUIDSGID", "b", calls.readers.b, options, done)
end

function read.CtrlAltDelBurstAction(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CtrlAltDelBurstAction", "s", calls.readers.s, options, done)
end

function read.SoftRebootsCount(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SoftRebootsCount", "u", calls.readers.u, options, done)
end

function read.KExecCount(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "KExecCount", "u", calls.readers.u, options, done)
end

function read.ReloadCount(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ReloadCount", "t", calls.readers.t, options, done)
end

function read.DefaultMemoryZSwapWriteback(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultMemoryZSwapWriteback", "b", calls.readers.b, options, done)
end

local ROWS = {
	["Version"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Version = from:s()
	end },
	["Features"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Features = from:s()
	end },
	["Virtualization"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Virtualization = from:s()
	end },
	["ConfidentialVirtualization"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ConfidentialVirtualization = from:s()
	end },
	["Architecture"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Architecture = from:s()
	end },
	["Tainted"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Tainted = from:s()
	end },
	["FirmwareTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FirmwareTimestamp = from:t()
	end },
	["FirmwareTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FirmwareTimestampMonotonic = from:t()
	end },
	["LoaderTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LoaderTimestamp = from:t()
	end },
	["LoaderTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LoaderTimestampMonotonic = from:t()
	end },
	["KernelTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.KernelTimestamp = from:t()
	end },
	["KernelTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.KernelTimestampMonotonic = from:t()
	end },
	["InitRDTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InitRDTimestamp = from:t()
	end },
	["InitRDTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InitRDTimestampMonotonic = from:t()
	end },
	["UserspaceTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UserspaceTimestamp = from:t()
	end },
	["UserspaceTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UserspaceTimestampMonotonic = from:t()
	end },
	["FinishTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FinishTimestamp = from:t()
	end },
	["FinishTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FinishTimestampMonotonic = from:t()
	end },
	["ShutdownStartTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ShutdownStartTimestamp = from:t()
	end },
	["ShutdownStartTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ShutdownStartTimestampMonotonic = from:t()
	end },
	["ShutdownFinishTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ShutdownFinishTimestamp = from:t()
	end },
	["ShutdownFinishTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ShutdownFinishTimestampMonotonic = from:t()
	end },
	["PreviousShutdownStartTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PreviousShutdownStartTimestamp = from:t()
	end },
	["PreviousShutdownStartTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PreviousShutdownStartTimestampMonotonic = from:t()
	end },
	["PreviousShutdownFinishTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PreviousShutdownFinishTimestamp = from:t()
	end },
	["PreviousShutdownFinishTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PreviousShutdownFinishTimestampMonotonic = from:t()
	end },
	["PreviousShutdownLateStartTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PreviousShutdownLateStartTimestamp = from:t()
	end },
	["PreviousShutdownLateStartTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PreviousShutdownLateStartTimestampMonotonic = from:t()
	end },
	["PreviousShutdownLateFinishTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PreviousShutdownLateFinishTimestamp = from:t()
	end },
	["PreviousShutdownLateFinishTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PreviousShutdownLateFinishTimestampMonotonic = from:t()
	end },
	["SecurityStartTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SecurityStartTimestamp = from:t()
	end },
	["SecurityStartTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SecurityStartTimestampMonotonic = from:t()
	end },
	["SecurityFinishTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SecurityFinishTimestamp = from:t()
	end },
	["SecurityFinishTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SecurityFinishTimestampMonotonic = from:t()
	end },
	["GeneratorsStartTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.GeneratorsStartTimestamp = from:t()
	end },
	["GeneratorsStartTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.GeneratorsStartTimestampMonotonic = from:t()
	end },
	["GeneratorsFinishTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.GeneratorsFinishTimestamp = from:t()
	end },
	["GeneratorsFinishTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.GeneratorsFinishTimestampMonotonic = from:t()
	end },
	["UnitsLoadStartTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UnitsLoadStartTimestamp = from:t()
	end },
	["UnitsLoadStartTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UnitsLoadStartTimestampMonotonic = from:t()
	end },
	["UnitsLoadFinishTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UnitsLoadFinishTimestamp = from:t()
	end },
	["UnitsLoadFinishTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UnitsLoadFinishTimestampMonotonic = from:t()
	end },
	["UnitsLoadTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UnitsLoadTimestamp = from:t()
	end },
	["UnitsLoadTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UnitsLoadTimestampMonotonic = from:t()
	end },
	["InitRDSecurityStartTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InitRDSecurityStartTimestamp = from:t()
	end },
	["InitRDSecurityStartTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InitRDSecurityStartTimestampMonotonic = from:t()
	end },
	["InitRDSecurityFinishTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InitRDSecurityFinishTimestamp = from:t()
	end },
	["InitRDSecurityFinishTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InitRDSecurityFinishTimestampMonotonic = from:t()
	end },
	["InitRDGeneratorsStartTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InitRDGeneratorsStartTimestamp = from:t()
	end },
	["InitRDGeneratorsStartTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InitRDGeneratorsStartTimestampMonotonic = from:t()
	end },
	["InitRDGeneratorsFinishTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InitRDGeneratorsFinishTimestamp = from:t()
	end },
	["InitRDGeneratorsFinishTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InitRDGeneratorsFinishTimestampMonotonic = from:t()
	end },
	["InitRDUnitsLoadStartTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InitRDUnitsLoadStartTimestamp = from:t()
	end },
	["InitRDUnitsLoadStartTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InitRDUnitsLoadStartTimestampMonotonic = from:t()
	end },
	["InitRDUnitsLoadFinishTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InitRDUnitsLoadFinishTimestamp = from:t()
	end },
	["InitRDUnitsLoadFinishTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InitRDUnitsLoadFinishTimestampMonotonic = from:t()
	end },
	["LogLevel"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LogLevel = from:s()
	end },
	["LogTarget"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LogTarget = from:s()
	end },
	["NNames"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NNames = from:u()
	end },
	["NFailedUnits"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NFailedUnits = from:u()
	end },
	["NJobs"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NJobs = from:u()
	end },
	["NInstalledJobs"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NInstalledJobs = from:u()
	end },
	["NFailedJobs"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NFailedJobs = from:u()
	end },
	["TransactionsWithOrderingCycle"] = { signature = "at", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TransactionsWithOrderingCycle = reading.at(from)
	end },
	["Progress"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Progress = from:d()
	end },
	["Environment"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Environment = reading.as(from)
	end },
	["ConfirmSpawn"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ConfirmSpawn = from:b()
	end },
	["ShowStatus"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ShowStatus = from:b()
	end },
	["UnitPath"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UnitPath = reading.as(from)
	end },
	["DefaultStandardOutput"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultStandardOutput = from:s()
	end },
	["DefaultStandardError"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultStandardError = from:s()
	end },
	["WatchdogDevice"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WatchdogDevice = from:s()
	end },
	["WatchdogLastPingTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WatchdogLastPingTimestamp = from:t()
	end },
	["WatchdogLastPingTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WatchdogLastPingTimestampMonotonic = from:t()
	end },
	["RuntimeWatchdogUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RuntimeWatchdogUSec = from:t()
	end },
	["RuntimeWatchdogPreUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RuntimeWatchdogPreUSec = from:t()
	end },
	["RuntimeWatchdogPreGovernor"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RuntimeWatchdogPreGovernor = from:s()
	end },
	["RebootWatchdogUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RebootWatchdogUSec = from:t()
	end },
	["KExecWatchdogUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.KExecWatchdogUSec = from:t()
	end },
	["ServiceWatchdogs"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ServiceWatchdogs = from:b()
	end },
	["ControlGroup"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ControlGroup = from:s()
	end },
	["SystemState"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SystemState = from:s()
	end },
	["ExitCode"] = { signature = "y", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExitCode = from:y()
	end },
	["DefaultTimerAccuracyUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultTimerAccuracyUSec = from:t()
	end },
	["DefaultTimeoutStartUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultTimeoutStartUSec = from:t()
	end },
	["DefaultTimeoutStopUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultTimeoutStopUSec = from:t()
	end },
	["DefaultTimeoutAbortUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultTimeoutAbortUSec = from:t()
	end },
	["DefaultDeviceTimeoutUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultDeviceTimeoutUSec = from:t()
	end },
	["DefaultRestartUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultRestartUSec = from:t()
	end },
	["DefaultStartLimitIntervalUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultStartLimitIntervalUSec = from:t()
	end },
	["DefaultStartLimitBurst"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultStartLimitBurst = from:u()
	end },
	["EventLoopRateLimitIntervalUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EventLoopRateLimitIntervalUSec = from:t()
	end },
	["EventLoopRateLimitBurst"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EventLoopRateLimitBurst = from:u()
	end },
	["DefaultIOAccounting"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultIOAccounting = from:b()
	end },
	["DefaultIPAccounting"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultIPAccounting = from:b()
	end },
	["DefaultMemoryAccounting"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultMemoryAccounting = from:b()
	end },
	["DefaultTasksAccounting"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultTasksAccounting = from:b()
	end },
	["DefaultLimitCPU"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitCPU = from:t()
	end },
	["DefaultLimitCPUSoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitCPUSoft = from:t()
	end },
	["DefaultLimitFSIZE"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitFSIZE = from:t()
	end },
	["DefaultLimitFSIZESoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitFSIZESoft = from:t()
	end },
	["DefaultLimitDATA"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitDATA = from:t()
	end },
	["DefaultLimitDATASoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitDATASoft = from:t()
	end },
	["DefaultLimitSTACK"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitSTACK = from:t()
	end },
	["DefaultLimitSTACKSoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitSTACKSoft = from:t()
	end },
	["DefaultLimitCORE"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitCORE = from:t()
	end },
	["DefaultLimitCORESoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitCORESoft = from:t()
	end },
	["DefaultLimitRSS"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitRSS = from:t()
	end },
	["DefaultLimitRSSSoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitRSSSoft = from:t()
	end },
	["DefaultLimitNOFILE"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitNOFILE = from:t()
	end },
	["DefaultLimitNOFILESoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitNOFILESoft = from:t()
	end },
	["DefaultLimitAS"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitAS = from:t()
	end },
	["DefaultLimitASSoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitASSoft = from:t()
	end },
	["DefaultLimitNPROC"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitNPROC = from:t()
	end },
	["DefaultLimitNPROCSoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitNPROCSoft = from:t()
	end },
	["DefaultLimitMEMLOCK"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitMEMLOCK = from:t()
	end },
	["DefaultLimitMEMLOCKSoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitMEMLOCKSoft = from:t()
	end },
	["DefaultLimitLOCKS"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitLOCKS = from:t()
	end },
	["DefaultLimitLOCKSSoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitLOCKSSoft = from:t()
	end },
	["DefaultLimitSIGPENDING"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitSIGPENDING = from:t()
	end },
	["DefaultLimitSIGPENDINGSoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitSIGPENDINGSoft = from:t()
	end },
	["DefaultLimitMSGQUEUE"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitMSGQUEUE = from:t()
	end },
	["DefaultLimitMSGQUEUESoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitMSGQUEUESoft = from:t()
	end },
	["DefaultLimitNICE"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitNICE = from:t()
	end },
	["DefaultLimitNICESoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitNICESoft = from:t()
	end },
	["DefaultLimitRTPRIO"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitRTPRIO = from:t()
	end },
	["DefaultLimitRTPRIOSoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitRTPRIOSoft = from:t()
	end },
	["DefaultLimitRTTIME"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitRTTIME = from:t()
	end },
	["DefaultLimitRTTIMESoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultLimitRTTIMESoft = from:t()
	end },
	["DefaultTasksMax"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultTasksMax = from:t()
	end },
	["DefaultMemoryPressureThresholdUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultMemoryPressureThresholdUSec = from:t()
	end },
	["DefaultMemoryPressureWatch"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultMemoryPressureWatch = from:s()
	end },
	["DefaultCPUPressureThresholdUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultCPUPressureThresholdUSec = from:t()
	end },
	["DefaultCPUPressureWatch"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultCPUPressureWatch = from:s()
	end },
	["DefaultIOPressureThresholdUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultIOPressureThresholdUSec = from:t()
	end },
	["DefaultIOPressureWatch"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultIOPressureWatch = from:s()
	end },
	["TimerSlackNSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TimerSlackNSec = from:t()
	end },
	["DefaultOOMPolicy"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultOOMPolicy = from:s()
	end },
	["DefaultOOMScoreAdjust"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultOOMScoreAdjust = from:i()
	end },
	["DefaultRestrictSUIDSGID"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultRestrictSUIDSGID = from:b()
	end },
	["CtrlAltDelBurstAction"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CtrlAltDelBurstAction = from:s()
	end },
	["SoftRebootsCount"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SoftRebootsCount = from:u()
	end },
	["KExecCount"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.KExecCount = from:u()
	end },
	["ReloadCount"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ReloadCount = from:t()
	end },
	["DefaultMemoryZSwapWriteback"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultMemoryZSwapWriteback = from:b()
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
		Version = calls.newer(all.Version, old.Version),
		Features = calls.newer(all.Features, old.Features),
		Virtualization = calls.newer(all.Virtualization, old.Virtualization),
		ConfidentialVirtualization = calls.newer(all.ConfidentialVirtualization, old.ConfidentialVirtualization),
		Architecture = calls.newer(all.Architecture, old.Architecture),
		Tainted = calls.newer(all.Tainted, old.Tainted),
		FirmwareTimestamp = calls.newer(all.FirmwareTimestamp, old.FirmwareTimestamp),
		FirmwareTimestampMonotonic = calls.newer(all.FirmwareTimestampMonotonic, old.FirmwareTimestampMonotonic),
		LoaderTimestamp = calls.newer(all.LoaderTimestamp, old.LoaderTimestamp),
		LoaderTimestampMonotonic = calls.newer(all.LoaderTimestampMonotonic, old.LoaderTimestampMonotonic),
		KernelTimestamp = calls.newer(all.KernelTimestamp, old.KernelTimestamp),
		KernelTimestampMonotonic = calls.newer(all.KernelTimestampMonotonic, old.KernelTimestampMonotonic),
		InitRDTimestamp = calls.newer(all.InitRDTimestamp, old.InitRDTimestamp),
		InitRDTimestampMonotonic = calls.newer(all.InitRDTimestampMonotonic, old.InitRDTimestampMonotonic),
		UserspaceTimestamp = calls.newer(all.UserspaceTimestamp, old.UserspaceTimestamp),
		UserspaceTimestampMonotonic = calls.newer(all.UserspaceTimestampMonotonic, old.UserspaceTimestampMonotonic),
		FinishTimestamp = calls.newer(all.FinishTimestamp, old.FinishTimestamp),
		FinishTimestampMonotonic = calls.newer(all.FinishTimestampMonotonic, old.FinishTimestampMonotonic),
		ShutdownStartTimestamp = calls.newer(all.ShutdownStartTimestamp, old.ShutdownStartTimestamp),
		ShutdownStartTimestampMonotonic = calls.newer(all.ShutdownStartTimestampMonotonic, old.ShutdownStartTimestampMonotonic),
		ShutdownFinishTimestamp = calls.newer(all.ShutdownFinishTimestamp, old.ShutdownFinishTimestamp),
		ShutdownFinishTimestampMonotonic = calls.newer(all.ShutdownFinishTimestampMonotonic, old.ShutdownFinishTimestampMonotonic),
		PreviousShutdownStartTimestamp = calls.newer(all.PreviousShutdownStartTimestamp, old.PreviousShutdownStartTimestamp),
		PreviousShutdownStartTimestampMonotonic = calls.newer(all.PreviousShutdownStartTimestampMonotonic, old.PreviousShutdownStartTimestampMonotonic),
		PreviousShutdownFinishTimestamp = calls.newer(all.PreviousShutdownFinishTimestamp, old.PreviousShutdownFinishTimestamp),
		PreviousShutdownFinishTimestampMonotonic = calls.newer(all.PreviousShutdownFinishTimestampMonotonic, old.PreviousShutdownFinishTimestampMonotonic),
		PreviousShutdownLateStartTimestamp = calls.newer(all.PreviousShutdownLateStartTimestamp, old.PreviousShutdownLateStartTimestamp),
		PreviousShutdownLateStartTimestampMonotonic = calls.newer(all.PreviousShutdownLateStartTimestampMonotonic, old.PreviousShutdownLateStartTimestampMonotonic),
		PreviousShutdownLateFinishTimestamp = calls.newer(all.PreviousShutdownLateFinishTimestamp, old.PreviousShutdownLateFinishTimestamp),
		PreviousShutdownLateFinishTimestampMonotonic = calls.newer(all.PreviousShutdownLateFinishTimestampMonotonic, old.PreviousShutdownLateFinishTimestampMonotonic),
		SecurityStartTimestamp = calls.newer(all.SecurityStartTimestamp, old.SecurityStartTimestamp),
		SecurityStartTimestampMonotonic = calls.newer(all.SecurityStartTimestampMonotonic, old.SecurityStartTimestampMonotonic),
		SecurityFinishTimestamp = calls.newer(all.SecurityFinishTimestamp, old.SecurityFinishTimestamp),
		SecurityFinishTimestampMonotonic = calls.newer(all.SecurityFinishTimestampMonotonic, old.SecurityFinishTimestampMonotonic),
		GeneratorsStartTimestamp = calls.newer(all.GeneratorsStartTimestamp, old.GeneratorsStartTimestamp),
		GeneratorsStartTimestampMonotonic = calls.newer(all.GeneratorsStartTimestampMonotonic, old.GeneratorsStartTimestampMonotonic),
		GeneratorsFinishTimestamp = calls.newer(all.GeneratorsFinishTimestamp, old.GeneratorsFinishTimestamp),
		GeneratorsFinishTimestampMonotonic = calls.newer(all.GeneratorsFinishTimestampMonotonic, old.GeneratorsFinishTimestampMonotonic),
		UnitsLoadStartTimestamp = calls.newer(all.UnitsLoadStartTimestamp, old.UnitsLoadStartTimestamp),
		UnitsLoadStartTimestampMonotonic = calls.newer(all.UnitsLoadStartTimestampMonotonic, old.UnitsLoadStartTimestampMonotonic),
		UnitsLoadFinishTimestamp = calls.newer(all.UnitsLoadFinishTimestamp, old.UnitsLoadFinishTimestamp),
		UnitsLoadFinishTimestampMonotonic = calls.newer(all.UnitsLoadFinishTimestampMonotonic, old.UnitsLoadFinishTimestampMonotonic),
		UnitsLoadTimestamp = calls.newer(all.UnitsLoadTimestamp, old.UnitsLoadTimestamp),
		UnitsLoadTimestampMonotonic = calls.newer(all.UnitsLoadTimestampMonotonic, old.UnitsLoadTimestampMonotonic),
		InitRDSecurityStartTimestamp = calls.newer(all.InitRDSecurityStartTimestamp, old.InitRDSecurityStartTimestamp),
		InitRDSecurityStartTimestampMonotonic = calls.newer(all.InitRDSecurityStartTimestampMonotonic, old.InitRDSecurityStartTimestampMonotonic),
		InitRDSecurityFinishTimestamp = calls.newer(all.InitRDSecurityFinishTimestamp, old.InitRDSecurityFinishTimestamp),
		InitRDSecurityFinishTimestampMonotonic = calls.newer(all.InitRDSecurityFinishTimestampMonotonic, old.InitRDSecurityFinishTimestampMonotonic),
		InitRDGeneratorsStartTimestamp = calls.newer(all.InitRDGeneratorsStartTimestamp, old.InitRDGeneratorsStartTimestamp),
		InitRDGeneratorsStartTimestampMonotonic = calls.newer(all.InitRDGeneratorsStartTimestampMonotonic, old.InitRDGeneratorsStartTimestampMonotonic),
		InitRDGeneratorsFinishTimestamp = calls.newer(all.InitRDGeneratorsFinishTimestamp, old.InitRDGeneratorsFinishTimestamp),
		InitRDGeneratorsFinishTimestampMonotonic = calls.newer(all.InitRDGeneratorsFinishTimestampMonotonic, old.InitRDGeneratorsFinishTimestampMonotonic),
		InitRDUnitsLoadStartTimestamp = calls.newer(all.InitRDUnitsLoadStartTimestamp, old.InitRDUnitsLoadStartTimestamp),
		InitRDUnitsLoadStartTimestampMonotonic = calls.newer(all.InitRDUnitsLoadStartTimestampMonotonic, old.InitRDUnitsLoadStartTimestampMonotonic),
		InitRDUnitsLoadFinishTimestamp = calls.newer(all.InitRDUnitsLoadFinishTimestamp, old.InitRDUnitsLoadFinishTimestamp),
		InitRDUnitsLoadFinishTimestampMonotonic = calls.newer(all.InitRDUnitsLoadFinishTimestampMonotonic, old.InitRDUnitsLoadFinishTimestampMonotonic),
		LogLevel = calls.newer(all.LogLevel, old.LogLevel),
		LogTarget = calls.newer(all.LogTarget, old.LogTarget),
		NNames = calls.newer(all.NNames, old.NNames),
		NFailedUnits = calls.newer(all.NFailedUnits, old.NFailedUnits),
		NJobs = calls.newer(all.NJobs, old.NJobs),
		NInstalledJobs = calls.newer(all.NInstalledJobs, old.NInstalledJobs),
		NFailedJobs = calls.newer(all.NFailedJobs, old.NFailedJobs),
		TransactionsWithOrderingCycle = calls.newer(all.TransactionsWithOrderingCycle, old.TransactionsWithOrderingCycle),
		Progress = calls.newer(all.Progress, old.Progress),
		Environment = calls.newer(all.Environment, old.Environment),
		ConfirmSpawn = calls.newer(all.ConfirmSpawn, old.ConfirmSpawn),
		ShowStatus = calls.newer(all.ShowStatus, old.ShowStatus),
		UnitPath = calls.newer(all.UnitPath, old.UnitPath),
		DefaultStandardOutput = calls.newer(all.DefaultStandardOutput, old.DefaultStandardOutput),
		DefaultStandardError = calls.newer(all.DefaultStandardError, old.DefaultStandardError),
		WatchdogDevice = calls.newer(all.WatchdogDevice, old.WatchdogDevice),
		WatchdogLastPingTimestamp = calls.newer(all.WatchdogLastPingTimestamp, old.WatchdogLastPingTimestamp),
		WatchdogLastPingTimestampMonotonic = calls.newer(all.WatchdogLastPingTimestampMonotonic, old.WatchdogLastPingTimestampMonotonic),
		RuntimeWatchdogUSec = calls.newer(all.RuntimeWatchdogUSec, old.RuntimeWatchdogUSec),
		RuntimeWatchdogPreUSec = calls.newer(all.RuntimeWatchdogPreUSec, old.RuntimeWatchdogPreUSec),
		RuntimeWatchdogPreGovernor = calls.newer(all.RuntimeWatchdogPreGovernor, old.RuntimeWatchdogPreGovernor),
		RebootWatchdogUSec = calls.newer(all.RebootWatchdogUSec, old.RebootWatchdogUSec),
		KExecWatchdogUSec = calls.newer(all.KExecWatchdogUSec, old.KExecWatchdogUSec),
		ServiceWatchdogs = calls.newer(all.ServiceWatchdogs, old.ServiceWatchdogs),
		ControlGroup = calls.newer(all.ControlGroup, old.ControlGroup),
		SystemState = calls.newer(all.SystemState, old.SystemState),
		ExitCode = calls.newer(all.ExitCode, old.ExitCode),
		DefaultTimerAccuracyUSec = calls.newer(all.DefaultTimerAccuracyUSec, old.DefaultTimerAccuracyUSec),
		DefaultTimeoutStartUSec = calls.newer(all.DefaultTimeoutStartUSec, old.DefaultTimeoutStartUSec),
		DefaultTimeoutStopUSec = calls.newer(all.DefaultTimeoutStopUSec, old.DefaultTimeoutStopUSec),
		DefaultTimeoutAbortUSec = calls.newer(all.DefaultTimeoutAbortUSec, old.DefaultTimeoutAbortUSec),
		DefaultDeviceTimeoutUSec = calls.newer(all.DefaultDeviceTimeoutUSec, old.DefaultDeviceTimeoutUSec),
		DefaultRestartUSec = calls.newer(all.DefaultRestartUSec, old.DefaultRestartUSec),
		DefaultStartLimitIntervalUSec = calls.newer(all.DefaultStartLimitIntervalUSec, old.DefaultStartLimitIntervalUSec),
		DefaultStartLimitBurst = calls.newer(all.DefaultStartLimitBurst, old.DefaultStartLimitBurst),
		EventLoopRateLimitIntervalUSec = calls.newer(all.EventLoopRateLimitIntervalUSec, old.EventLoopRateLimitIntervalUSec),
		EventLoopRateLimitBurst = calls.newer(all.EventLoopRateLimitBurst, old.EventLoopRateLimitBurst),
		DefaultIOAccounting = calls.newer(all.DefaultIOAccounting, old.DefaultIOAccounting),
		DefaultIPAccounting = calls.newer(all.DefaultIPAccounting, old.DefaultIPAccounting),
		DefaultMemoryAccounting = calls.newer(all.DefaultMemoryAccounting, old.DefaultMemoryAccounting),
		DefaultTasksAccounting = calls.newer(all.DefaultTasksAccounting, old.DefaultTasksAccounting),
		DefaultLimitCPU = calls.newer(all.DefaultLimitCPU, old.DefaultLimitCPU),
		DefaultLimitCPUSoft = calls.newer(all.DefaultLimitCPUSoft, old.DefaultLimitCPUSoft),
		DefaultLimitFSIZE = calls.newer(all.DefaultLimitFSIZE, old.DefaultLimitFSIZE),
		DefaultLimitFSIZESoft = calls.newer(all.DefaultLimitFSIZESoft, old.DefaultLimitFSIZESoft),
		DefaultLimitDATA = calls.newer(all.DefaultLimitDATA, old.DefaultLimitDATA),
		DefaultLimitDATASoft = calls.newer(all.DefaultLimitDATASoft, old.DefaultLimitDATASoft),
		DefaultLimitSTACK = calls.newer(all.DefaultLimitSTACK, old.DefaultLimitSTACK),
		DefaultLimitSTACKSoft = calls.newer(all.DefaultLimitSTACKSoft, old.DefaultLimitSTACKSoft),
		DefaultLimitCORE = calls.newer(all.DefaultLimitCORE, old.DefaultLimitCORE),
		DefaultLimitCORESoft = calls.newer(all.DefaultLimitCORESoft, old.DefaultLimitCORESoft),
		DefaultLimitRSS = calls.newer(all.DefaultLimitRSS, old.DefaultLimitRSS),
		DefaultLimitRSSSoft = calls.newer(all.DefaultLimitRSSSoft, old.DefaultLimitRSSSoft),
		DefaultLimitNOFILE = calls.newer(all.DefaultLimitNOFILE, old.DefaultLimitNOFILE),
		DefaultLimitNOFILESoft = calls.newer(all.DefaultLimitNOFILESoft, old.DefaultLimitNOFILESoft),
		DefaultLimitAS = calls.newer(all.DefaultLimitAS, old.DefaultLimitAS),
		DefaultLimitASSoft = calls.newer(all.DefaultLimitASSoft, old.DefaultLimitASSoft),
		DefaultLimitNPROC = calls.newer(all.DefaultLimitNPROC, old.DefaultLimitNPROC),
		DefaultLimitNPROCSoft = calls.newer(all.DefaultLimitNPROCSoft, old.DefaultLimitNPROCSoft),
		DefaultLimitMEMLOCK = calls.newer(all.DefaultLimitMEMLOCK, old.DefaultLimitMEMLOCK),
		DefaultLimitMEMLOCKSoft = calls.newer(all.DefaultLimitMEMLOCKSoft, old.DefaultLimitMEMLOCKSoft),
		DefaultLimitLOCKS = calls.newer(all.DefaultLimitLOCKS, old.DefaultLimitLOCKS),
		DefaultLimitLOCKSSoft = calls.newer(all.DefaultLimitLOCKSSoft, old.DefaultLimitLOCKSSoft),
		DefaultLimitSIGPENDING = calls.newer(all.DefaultLimitSIGPENDING, old.DefaultLimitSIGPENDING),
		DefaultLimitSIGPENDINGSoft = calls.newer(all.DefaultLimitSIGPENDINGSoft, old.DefaultLimitSIGPENDINGSoft),
		DefaultLimitMSGQUEUE = calls.newer(all.DefaultLimitMSGQUEUE, old.DefaultLimitMSGQUEUE),
		DefaultLimitMSGQUEUESoft = calls.newer(all.DefaultLimitMSGQUEUESoft, old.DefaultLimitMSGQUEUESoft),
		DefaultLimitNICE = calls.newer(all.DefaultLimitNICE, old.DefaultLimitNICE),
		DefaultLimitNICESoft = calls.newer(all.DefaultLimitNICESoft, old.DefaultLimitNICESoft),
		DefaultLimitRTPRIO = calls.newer(all.DefaultLimitRTPRIO, old.DefaultLimitRTPRIO),
		DefaultLimitRTPRIOSoft = calls.newer(all.DefaultLimitRTPRIOSoft, old.DefaultLimitRTPRIOSoft),
		DefaultLimitRTTIME = calls.newer(all.DefaultLimitRTTIME, old.DefaultLimitRTTIME),
		DefaultLimitRTTIMESoft = calls.newer(all.DefaultLimitRTTIMESoft, old.DefaultLimitRTTIMESoft),
		DefaultTasksMax = calls.newer(all.DefaultTasksMax, old.DefaultTasksMax),
		DefaultMemoryPressureThresholdUSec = calls.newer(all.DefaultMemoryPressureThresholdUSec, old.DefaultMemoryPressureThresholdUSec),
		DefaultMemoryPressureWatch = calls.newer(all.DefaultMemoryPressureWatch, old.DefaultMemoryPressureWatch),
		DefaultCPUPressureThresholdUSec = calls.newer(all.DefaultCPUPressureThresholdUSec, old.DefaultCPUPressureThresholdUSec),
		DefaultCPUPressureWatch = calls.newer(all.DefaultCPUPressureWatch, old.DefaultCPUPressureWatch),
		DefaultIOPressureThresholdUSec = calls.newer(all.DefaultIOPressureThresholdUSec, old.DefaultIOPressureThresholdUSec),
		DefaultIOPressureWatch = calls.newer(all.DefaultIOPressureWatch, old.DefaultIOPressureWatch),
		TimerSlackNSec = calls.newer(all.TimerSlackNSec, old.TimerSlackNSec),
		DefaultOOMPolicy = calls.newer(all.DefaultOOMPolicy, old.DefaultOOMPolicy),
		DefaultOOMScoreAdjust = calls.newer(all.DefaultOOMScoreAdjust, old.DefaultOOMScoreAdjust),
		DefaultRestrictSUIDSGID = calls.newer(all.DefaultRestrictSUIDSGID, old.DefaultRestrictSUIDSGID),
		CtrlAltDelBurstAction = calls.newer(all.CtrlAltDelBurstAction, old.CtrlAltDelBurstAction),
		SoftRebootsCount = calls.newer(all.SoftRebootsCount, old.SoftRebootsCount),
		KExecCount = calls.newer(all.KExecCount, old.KExecCount),
		ReloadCount = calls.newer(all.ReloadCount, old.ReloadCount),
		DefaultMemoryZSwapWriteback = calls.newer(all.DefaultMemoryZSwapWriteback, old.DefaultMemoryZSwapWriteback)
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
