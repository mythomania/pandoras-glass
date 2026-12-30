-- org.freedesktop.systemd1.Unit, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.systemd1.Unit.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
-- Nobody is told when these properties change: Following UnitFileState UnitFilePreset NeedDaemonReload Markers Refs DebugInvocation
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.systemd1.Unit"

--: StartAnswer = { job = String }
--: StopAnswer = { job = String }
--: ReloadAnswer = { job = String }
--: RestartAnswer = { job = String }
--: TryRestartAnswer = { job = String }
--: ReloadOrRestartAnswer = { job = String }
--: ReloadOrTryRestartAnswer = { job = String }
--: Struct_uosos = { item1 = Number, item2 = String, item3 = String, item4 = String, item5 = String }
--: EnqueueJobAnswer = { job_id = Number, job_path = String, unit_id = String, unit_path = String, job_type = String, affected_jobs = List(Struct_uosos) }
--: Struct_sv = { item1 = String, item2 = values.Variant }
--: Struct_uo = { item1 = Number, item2 = String }
--: Struct_sbbsi = { item1 = String, item2 = Boolean, item3 = Boolean, item4 = String, item5 = Number }
--: Struct_ss = { item1 = String, item2 = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Id = Optional(String),
--:     Names = Optional(List(String)),
--:     Following = Optional(String),
--:     Requires = Optional(List(String)),
--:     Requisite = Optional(List(String)),
--:     Wants = Optional(List(String)),
--:     BindsTo = Optional(List(String)),
--:     PartOf = Optional(List(String)),
--:     Upholds = Optional(List(String)),
--:     RequiredBy = Optional(List(String)),
--:     RequisiteOf = Optional(List(String)),
--:     WantedBy = Optional(List(String)),
--:     BoundBy = Optional(List(String)),
--:     UpheldBy = Optional(List(String)),
--:     ConsistsOf = Optional(List(String)),
--:     Conflicts = Optional(List(String)),
--:     ConflictedBy = Optional(List(String)),
--:     Before = Optional(List(String)),
--:     After = Optional(List(String)),
--:     OnSuccess = Optional(List(String)),
--:     OnSuccessOf = Optional(List(String)),
--:     OnFailure = Optional(List(String)),
--:     OnFailureOf = Optional(List(String)),
--:     Triggers = Optional(List(String)),
--:     TriggeredBy = Optional(List(String)),
--:     PropagatesReloadTo = Optional(List(String)),
--:     ReloadPropagatedFrom = Optional(List(String)),
--:     PropagatesStopTo = Optional(List(String)),
--:     StopPropagatedFrom = Optional(List(String)),
--:     JoinsNamespaceOf = Optional(List(String)),
--:     SliceOf = Optional(List(String)),
--:     RequiresMountsFor = Optional(List(String)),
--:     WantsMountsFor = Optional(List(String)),
--:     Documentation = Optional(List(String)),
--:     Description = Optional(String),
--:     AccessSELinuxContext = Optional(String),
--:     LoadState = Optional(String),
--:     ActiveState = Optional(String),
--:     FreezerState = Optional(String),
--:     SubState = Optional(String),
--:     FragmentPath = Optional(String),
--:     SourcePath = Optional(String),
--:     DropInPaths = Optional(List(String)),
--:     UnitFileState = Optional(String),
--:     UnitFilePreset = Optional(String),
--:     StateChangeTimestamp = Optional(wire.Integer64),
--:     StateChangeTimestampMonotonic = Optional(wire.Integer64),
--:     InactiveExitTimestamp = Optional(wire.Integer64),
--:     InactiveExitTimestampMonotonic = Optional(wire.Integer64),
--:     ActiveEnterTimestamp = Optional(wire.Integer64),
--:     ActiveEnterTimestampMonotonic = Optional(wire.Integer64),
--:     ActiveExitTimestamp = Optional(wire.Integer64),
--:     ActiveExitTimestampMonotonic = Optional(wire.Integer64),
--:     InactiveEnterTimestamp = Optional(wire.Integer64),
--:     InactiveEnterTimestampMonotonic = Optional(wire.Integer64),
--:     CanStart = Optional(Boolean),
--:     CanStop = Optional(Boolean),
--:     CanReload = Optional(Boolean),
--:     CanIsolate = Optional(Boolean),
--:     CanClean = Optional(List(String)),
--:     CanFreeze = Optional(Boolean),
--:     CanLiveMount = Optional(Boolean),
--:     Job = Optional(Struct_uo),
--:     StopWhenUnneeded = Optional(Boolean),
--:     RefuseManualStart = Optional(Boolean),
--:     RefuseManualStop = Optional(Boolean),
--:     AllowIsolate = Optional(Boolean),
--:     DefaultDependencies = Optional(Boolean),
--:     SurviveFinalKillSignal = Optional(Boolean),
--:     OnSuccessJobMode = Optional(String),
--:     OnFailureJobMode = Optional(String),
--:     IgnoreOnIsolate = Optional(Boolean),
--:     NeedDaemonReload = Optional(Boolean),
--:     Markers = Optional(List(String)),
--:     JobTimeoutUSec = Optional(wire.Integer64),
--:     JobRunningTimeoutUSec = Optional(wire.Integer64),
--:     JobTimeoutAction = Optional(String),
--:     JobTimeoutRebootArgument = Optional(String),
--:     ConditionResult = Optional(Boolean),
--:     AssertResult = Optional(Boolean),
--:     ConditionTimestamp = Optional(wire.Integer64),
--:     ConditionTimestampMonotonic = Optional(wire.Integer64),
--:     AssertTimestamp = Optional(wire.Integer64),
--:     AssertTimestampMonotonic = Optional(wire.Integer64),
--:     Conditions = Optional(List(Struct_sbbsi)),
--:     Asserts = Optional(List(Struct_sbbsi)),
--:     LoadError = Optional(Struct_ss),
--:     Transient = Optional(Boolean),
--:     Perpetual = Optional(Boolean),
--:     StartLimitIntervalUSec = Optional(wire.Integer64),
--:     StartLimitBurst = Optional(Number),
--:     StartLimitAction = Optional(String),
--:     FailureAction = Optional(String),
--:     FailureActionExitStatus = Optional(Number),
--:     SuccessAction = Optional(String),
--:     SuccessActionExitStatus = Optional(Number),
--:     RebootArgument = Optional(String),
--:     InvocationID = Optional(String),
--:     CollectMode = Optional(String),
--:     Refs = Optional(List(String)),
--:     ActivationDetails = Optional(List(Struct_ss)),
--:     DebugInvocation = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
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

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function reading.SuoE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_uo)
	from:struct()
	local struct = { item1 = from:u(), item2 = from:o() }
	--: is(struct, Struct_uo)
	return struct
end

function reading.SsbbsiE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_sbbsi)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:b(), item3 = from:b(), item4 = from:s(), item5 = from:i() }
	--: is(struct, Struct_sbbsi)
	return struct
end

function reading.aSsbbsiE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_sbbsi))
	local list = wire.items(from, 8, reading.SsbbsiE)
	--: is(list, List(Struct_sbbsi))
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

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function call.Start(object, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(StartAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Start", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(mode)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { job = from:o() }
		--: is(all, StartAnswer)
		return all
	end, done)
end

function call.Stop(object, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(StopAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Stop", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(mode)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { job = from:o() }
		--: is(all, StopAnswer)
		return all
	end, done)
end

function call.Reload(object, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ReloadAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Reload", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(mode)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { job = from:o() }
		--: is(all, ReloadAnswer)
		return all
	end, done)
end

function call.Restart(object, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(RestartAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Restart", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(mode)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { job = from:o() }
		--: is(all, RestartAnswer)
		return all
	end, done)
end

function call.TryRestart(object, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(TryRestartAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "TryRestart", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(mode)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { job = from:o() }
		--: is(all, TryRestartAnswer)
		return all
	end, done)
end

function call.ReloadOrRestart(object, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ReloadOrRestartAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ReloadOrRestart", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(mode)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { job = from:o() }
		--: is(all, ReloadOrRestartAnswer)
		return all
	end, done)
end

function call.ReloadOrTryRestart(object, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ReloadOrTryRestartAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ReloadOrTryRestart", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(mode)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { job = from:o() }
		--: is(all, ReloadOrTryRestartAnswer)
		return all
	end, done)
end

function call.EnqueueJob(object, job_type, job_mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(job_type, String)
	--: is(job_mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(EnqueueJobAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "EnqueueJob", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(job_type)
		to:s(job_mode)
	end }, "uososa(uosos)", function(from)
		--: is(from, wire.Reader)
		local all = { job_id = from:u(), job_path = from:o(), unit_id = from:s(), unit_path = from:o(), job_type = from:s(), affected_jobs = reading.aSuososE(from) }
		--: is(all, EnqueueJobAnswer)
		return all
	end, done)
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

function call.KillSubgroup(object, subgroup, signal, options, done)
	--: is(object, services.ObjectProxy)
	--: is(subgroup, String)
	--: is(signal, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "KillSubgroup", signature = "si", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(subgroup)
		to:i(signal)
	end }, "", calls.read_empty_reply, done)
end

function call.QueueSignal(object, whom, signal, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(whom, String)
	--: is(signal, Number)
	--: is(value, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "QueueSignal", signature = "sii", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(whom)
		to:i(signal)
		to:i(value)
	end }, "", calls.read_empty_reply, done)
end

function call.ResetFailed(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ResetFailed", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.SetProperties(object, runtime, properties, options, done)
	--: is(object, services.ObjectProxy)
	--: is(runtime, Boolean)
	--: is(properties, List(Struct_sv))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetProperties", signature = "ba(sv)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(runtime)
		writing.aSsvE(to, properties)
	end }, "", calls.read_empty_reply, done)
end

function call.Ref(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Ref", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Unref(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Unref", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Clean(object, mask, options, done)
	--: is(object, services.ObjectProxy)
	--: is(mask, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Clean", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, mask)
	end }, "", calls.read_empty_reply, done)
end

function call.Freeze(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Freeze", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Thaw(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Thaw", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function read.Id(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Id", "s", calls.readers.s, options, done)
end

function read.Names(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Names", "as", reading.as, options, done)
end

function read.Following(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Following", "s", calls.readers.s, options, done)
end

function read.Requires(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Requires", "as", reading.as, options, done)
end

function read.Requisite(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Requisite", "as", reading.as, options, done)
end

function read.Wants(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Wants", "as", reading.as, options, done)
end

function read.BindsTo(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BindsTo", "as", reading.as, options, done)
end

function read.PartOf(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PartOf", "as", reading.as, options, done)
end

function read.Upholds(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Upholds", "as", reading.as, options, done)
end

function read.RequiredBy(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RequiredBy", "as", reading.as, options, done)
end

function read.RequisiteOf(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RequisiteOf", "as", reading.as, options, done)
end

function read.WantedBy(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WantedBy", "as", reading.as, options, done)
end

function read.BoundBy(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BoundBy", "as", reading.as, options, done)
end

function read.UpheldBy(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UpheldBy", "as", reading.as, options, done)
end

function read.ConsistsOf(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ConsistsOf", "as", reading.as, options, done)
end

function read.Conflicts(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Conflicts", "as", reading.as, options, done)
end

function read.ConflictedBy(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ConflictedBy", "as", reading.as, options, done)
end

function read.Before(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Before", "as", reading.as, options, done)
end

function read.After(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "After", "as", reading.as, options, done)
end

function read.OnSuccess(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OnSuccess", "as", reading.as, options, done)
end

function read.OnSuccessOf(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OnSuccessOf", "as", reading.as, options, done)
end

function read.OnFailure(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OnFailure", "as", reading.as, options, done)
end

function read.OnFailureOf(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OnFailureOf", "as", reading.as, options, done)
end

function read.Triggers(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Triggers", "as", reading.as, options, done)
end

function read.TriggeredBy(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TriggeredBy", "as", reading.as, options, done)
end

function read.PropagatesReloadTo(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PropagatesReloadTo", "as", reading.as, options, done)
end

function read.ReloadPropagatedFrom(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ReloadPropagatedFrom", "as", reading.as, options, done)
end

function read.PropagatesStopTo(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PropagatesStopTo", "as", reading.as, options, done)
end

function read.StopPropagatedFrom(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StopPropagatedFrom", "as", reading.as, options, done)
end

function read.JoinsNamespaceOf(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "JoinsNamespaceOf", "as", reading.as, options, done)
end

function read.SliceOf(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SliceOf", "as", reading.as, options, done)
end

function read.RequiresMountsFor(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RequiresMountsFor", "as", reading.as, options, done)
end

function read.WantsMountsFor(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WantsMountsFor", "as", reading.as, options, done)
end

function read.Documentation(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Documentation", "as", reading.as, options, done)
end

function read.Description(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Description", "s", calls.readers.s, options, done)
end

function read.AccessSELinuxContext(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AccessSELinuxContext", "s", calls.readers.s, options, done)
end

function read.LoadState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LoadState", "s", calls.readers.s, options, done)
end

function read.ActiveState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ActiveState", "s", calls.readers.s, options, done)
end

function read.FreezerState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FreezerState", "s", calls.readers.s, options, done)
end

function read.SubState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SubState", "s", calls.readers.s, options, done)
end

function read.FragmentPath(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FragmentPath", "s", calls.readers.s, options, done)
end

function read.SourcePath(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SourcePath", "s", calls.readers.s, options, done)
end

function read.DropInPaths(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DropInPaths", "as", reading.as, options, done)
end

function read.UnitFileState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UnitFileState", "s", calls.readers.s, options, done)
end

function read.UnitFilePreset(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UnitFilePreset", "s", calls.readers.s, options, done)
end

function read.StateChangeTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StateChangeTimestamp", "t", calls.readers.t, options, done)
end

function read.StateChangeTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StateChangeTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.InactiveExitTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InactiveExitTimestamp", "t", calls.readers.t, options, done)
end

function read.InactiveExitTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InactiveExitTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.ActiveEnterTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ActiveEnterTimestamp", "t", calls.readers.t, options, done)
end

function read.ActiveEnterTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ActiveEnterTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.ActiveExitTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ActiveExitTimestamp", "t", calls.readers.t, options, done)
end

function read.ActiveExitTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ActiveExitTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.InactiveEnterTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InactiveEnterTimestamp", "t", calls.readers.t, options, done)
end

function read.InactiveEnterTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InactiveEnterTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.CanStart(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CanStart", "b", calls.readers.b, options, done)
end

function read.CanStop(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CanStop", "b", calls.readers.b, options, done)
end

function read.CanReload(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CanReload", "b", calls.readers.b, options, done)
end

function read.CanIsolate(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CanIsolate", "b", calls.readers.b, options, done)
end

function read.CanClean(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CanClean", "as", reading.as, options, done)
end

function read.CanFreeze(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CanFreeze", "b", calls.readers.b, options, done)
end

function read.CanLiveMount(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CanLiveMount", "b", calls.readers.b, options, done)
end

function read.Job(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_uo), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Job", "(uo)", reading.SuoE, options, done)
end

function read.StopWhenUnneeded(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StopWhenUnneeded", "b", calls.readers.b, options, done)
end

function read.RefuseManualStart(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RefuseManualStart", "b", calls.readers.b, options, done)
end

function read.RefuseManualStop(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RefuseManualStop", "b", calls.readers.b, options, done)
end

function read.AllowIsolate(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AllowIsolate", "b", calls.readers.b, options, done)
end

function read.DefaultDependencies(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultDependencies", "b", calls.readers.b, options, done)
end

function read.SurviveFinalKillSignal(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SurviveFinalKillSignal", "b", calls.readers.b, options, done)
end

function read.OnSuccessJobMode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OnSuccessJobMode", "s", calls.readers.s, options, done)
end

function read.OnFailureJobMode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OnFailureJobMode", "s", calls.readers.s, options, done)
end

function read.IgnoreOnIsolate(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IgnoreOnIsolate", "b", calls.readers.b, options, done)
end

function read.NeedDaemonReload(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NeedDaemonReload", "b", calls.readers.b, options, done)
end

function read.Markers(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Markers", "as", reading.as, options, done)
end

function read.JobTimeoutUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "JobTimeoutUSec", "t", calls.readers.t, options, done)
end

function read.JobRunningTimeoutUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "JobRunningTimeoutUSec", "t", calls.readers.t, options, done)
end

function read.JobTimeoutAction(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "JobTimeoutAction", "s", calls.readers.s, options, done)
end

function read.JobTimeoutRebootArgument(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "JobTimeoutRebootArgument", "s", calls.readers.s, options, done)
end

function read.ConditionResult(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ConditionResult", "b", calls.readers.b, options, done)
end

function read.AssertResult(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AssertResult", "b", calls.readers.b, options, done)
end

function read.ConditionTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ConditionTimestamp", "t", calls.readers.t, options, done)
end

function read.ConditionTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ConditionTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.AssertTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AssertTimestamp", "t", calls.readers.t, options, done)
end

function read.AssertTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AssertTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.Conditions(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sbbsi)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Conditions", "a(sbbsi)", reading.aSsbbsiE, options, done)
end

function read.Asserts(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sbbsi)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Asserts", "a(sbbsi)", reading.aSsbbsiE, options, done)
end

function read.LoadError(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_ss), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LoadError", "(ss)", reading.SssE, options, done)
end

function read.Transient(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Transient", "b", calls.readers.b, options, done)
end

function read.Perpetual(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Perpetual", "b", calls.readers.b, options, done)
end

function read.StartLimitIntervalUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StartLimitIntervalUSec", "t", calls.readers.t, options, done)
end

function read.StartLimitBurst(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StartLimitBurst", "u", calls.readers.u, options, done)
end

function read.StartLimitAction(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StartLimitAction", "s", calls.readers.s, options, done)
end

function read.FailureAction(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FailureAction", "s", calls.readers.s, options, done)
end

function read.FailureActionExitStatus(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FailureActionExitStatus", "i", calls.readers.i, options, done)
end

function read.SuccessAction(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SuccessAction", "s", calls.readers.s, options, done)
end

function read.SuccessActionExitStatus(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SuccessActionExitStatus", "i", calls.readers.i, options, done)
end

function read.RebootArgument(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RebootArgument", "s", calls.readers.s, options, done)
end

function read.InvocationID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InvocationID", "ay", calls.readers.ay, options, done)
end

function read.CollectMode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CollectMode", "s", calls.readers.s, options, done)
end

function read.Refs(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Refs", "as", reading.as, options, done)
end

function read.ActivationDetails(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_ss)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ActivationDetails", "a(ss)", reading.aSssE, options, done)
end

function read.DebugInvocation(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DebugInvocation", "b", calls.readers.b, options, done)
end

local ROWS = {
	["Id"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Id = from:s()
	end },
	["Names"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Names = reading.as(from)
	end },
	["Following"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Following = from:s()
	end },
	["Requires"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Requires = reading.as(from)
	end },
	["Requisite"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Requisite = reading.as(from)
	end },
	["Wants"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Wants = reading.as(from)
	end },
	["BindsTo"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BindsTo = reading.as(from)
	end },
	["PartOf"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PartOf = reading.as(from)
	end },
	["Upholds"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Upholds = reading.as(from)
	end },
	["RequiredBy"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RequiredBy = reading.as(from)
	end },
	["RequisiteOf"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RequisiteOf = reading.as(from)
	end },
	["WantedBy"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WantedBy = reading.as(from)
	end },
	["BoundBy"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BoundBy = reading.as(from)
	end },
	["UpheldBy"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UpheldBy = reading.as(from)
	end },
	["ConsistsOf"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ConsistsOf = reading.as(from)
	end },
	["Conflicts"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Conflicts = reading.as(from)
	end },
	["ConflictedBy"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ConflictedBy = reading.as(from)
	end },
	["Before"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Before = reading.as(from)
	end },
	["After"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.After = reading.as(from)
	end },
	["OnSuccess"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OnSuccess = reading.as(from)
	end },
	["OnSuccessOf"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OnSuccessOf = reading.as(from)
	end },
	["OnFailure"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OnFailure = reading.as(from)
	end },
	["OnFailureOf"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OnFailureOf = reading.as(from)
	end },
	["Triggers"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Triggers = reading.as(from)
	end },
	["TriggeredBy"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TriggeredBy = reading.as(from)
	end },
	["PropagatesReloadTo"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PropagatesReloadTo = reading.as(from)
	end },
	["ReloadPropagatedFrom"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ReloadPropagatedFrom = reading.as(from)
	end },
	["PropagatesStopTo"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PropagatesStopTo = reading.as(from)
	end },
	["StopPropagatedFrom"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StopPropagatedFrom = reading.as(from)
	end },
	["JoinsNamespaceOf"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.JoinsNamespaceOf = reading.as(from)
	end },
	["SliceOf"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SliceOf = reading.as(from)
	end },
	["RequiresMountsFor"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RequiresMountsFor = reading.as(from)
	end },
	["WantsMountsFor"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WantsMountsFor = reading.as(from)
	end },
	["Documentation"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Documentation = reading.as(from)
	end },
	["Description"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Description = from:s()
	end },
	["AccessSELinuxContext"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AccessSELinuxContext = from:s()
	end },
	["LoadState"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LoadState = from:s()
	end },
	["ActiveState"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ActiveState = from:s()
	end },
	["FreezerState"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FreezerState = from:s()
	end },
	["SubState"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SubState = from:s()
	end },
	["FragmentPath"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FragmentPath = from:s()
	end },
	["SourcePath"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SourcePath = from:s()
	end },
	["DropInPaths"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DropInPaths = reading.as(from)
	end },
	["UnitFileState"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UnitFileState = from:s()
	end },
	["UnitFilePreset"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UnitFilePreset = from:s()
	end },
	["StateChangeTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StateChangeTimestamp = from:t()
	end },
	["StateChangeTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StateChangeTimestampMonotonic = from:t()
	end },
	["InactiveExitTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InactiveExitTimestamp = from:t()
	end },
	["InactiveExitTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InactiveExitTimestampMonotonic = from:t()
	end },
	["ActiveEnterTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ActiveEnterTimestamp = from:t()
	end },
	["ActiveEnterTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ActiveEnterTimestampMonotonic = from:t()
	end },
	["ActiveExitTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ActiveExitTimestamp = from:t()
	end },
	["ActiveExitTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ActiveExitTimestampMonotonic = from:t()
	end },
	["InactiveEnterTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InactiveEnterTimestamp = from:t()
	end },
	["InactiveEnterTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InactiveEnterTimestampMonotonic = from:t()
	end },
	["CanStart"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CanStart = from:b()
	end },
	["CanStop"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CanStop = from:b()
	end },
	["CanReload"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CanReload = from:b()
	end },
	["CanIsolate"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CanIsolate = from:b()
	end },
	["CanClean"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CanClean = reading.as(from)
	end },
	["CanFreeze"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CanFreeze = from:b()
	end },
	["CanLiveMount"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CanLiveMount = from:b()
	end },
	["Job"] = { signature = "(uo)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Job = reading.SuoE(from)
	end },
	["StopWhenUnneeded"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StopWhenUnneeded = from:b()
	end },
	["RefuseManualStart"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RefuseManualStart = from:b()
	end },
	["RefuseManualStop"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RefuseManualStop = from:b()
	end },
	["AllowIsolate"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AllowIsolate = from:b()
	end },
	["DefaultDependencies"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultDependencies = from:b()
	end },
	["SurviveFinalKillSignal"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SurviveFinalKillSignal = from:b()
	end },
	["OnSuccessJobMode"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OnSuccessJobMode = from:s()
	end },
	["OnFailureJobMode"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OnFailureJobMode = from:s()
	end },
	["IgnoreOnIsolate"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IgnoreOnIsolate = from:b()
	end },
	["NeedDaemonReload"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NeedDaemonReload = from:b()
	end },
	["Markers"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Markers = reading.as(from)
	end },
	["JobTimeoutUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.JobTimeoutUSec = from:t()
	end },
	["JobRunningTimeoutUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.JobRunningTimeoutUSec = from:t()
	end },
	["JobTimeoutAction"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.JobTimeoutAction = from:s()
	end },
	["JobTimeoutRebootArgument"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.JobTimeoutRebootArgument = from:s()
	end },
	["ConditionResult"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ConditionResult = from:b()
	end },
	["AssertResult"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AssertResult = from:b()
	end },
	["ConditionTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ConditionTimestamp = from:t()
	end },
	["ConditionTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ConditionTimestampMonotonic = from:t()
	end },
	["AssertTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AssertTimestamp = from:t()
	end },
	["AssertTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AssertTimestampMonotonic = from:t()
	end },
	["Conditions"] = { signature = "a(sbbsi)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Conditions = reading.aSsbbsiE(from)
	end },
	["Asserts"] = { signature = "a(sbbsi)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Asserts = reading.aSsbbsiE(from)
	end },
	["LoadError"] = { signature = "(ss)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LoadError = reading.SssE(from)
	end },
	["Transient"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Transient = from:b()
	end },
	["Perpetual"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Perpetual = from:b()
	end },
	["StartLimitIntervalUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StartLimitIntervalUSec = from:t()
	end },
	["StartLimitBurst"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StartLimitBurst = from:u()
	end },
	["StartLimitAction"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StartLimitAction = from:s()
	end },
	["FailureAction"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FailureAction = from:s()
	end },
	["FailureActionExitStatus"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FailureActionExitStatus = from:i()
	end },
	["SuccessAction"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SuccessAction = from:s()
	end },
	["SuccessActionExitStatus"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SuccessActionExitStatus = from:i()
	end },
	["RebootArgument"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RebootArgument = from:s()
	end },
	["InvocationID"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InvocationID = from:ay()
	end },
	["CollectMode"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CollectMode = from:s()
	end },
	["Refs"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Refs = reading.as(from)
	end },
	["ActivationDetails"] = { signature = "a(ss)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ActivationDetails = reading.aSssE(from)
	end },
	["DebugInvocation"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DebugInvocation = from:b()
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
		Names = calls.newer(all.Names, old.Names),
		Following = calls.newer(all.Following, old.Following),
		Requires = calls.newer(all.Requires, old.Requires),
		Requisite = calls.newer(all.Requisite, old.Requisite),
		Wants = calls.newer(all.Wants, old.Wants),
		BindsTo = calls.newer(all.BindsTo, old.BindsTo),
		PartOf = calls.newer(all.PartOf, old.PartOf),
		Upholds = calls.newer(all.Upholds, old.Upholds),
		RequiredBy = calls.newer(all.RequiredBy, old.RequiredBy),
		RequisiteOf = calls.newer(all.RequisiteOf, old.RequisiteOf),
		WantedBy = calls.newer(all.WantedBy, old.WantedBy),
		BoundBy = calls.newer(all.BoundBy, old.BoundBy),
		UpheldBy = calls.newer(all.UpheldBy, old.UpheldBy),
		ConsistsOf = calls.newer(all.ConsistsOf, old.ConsistsOf),
		Conflicts = calls.newer(all.Conflicts, old.Conflicts),
		ConflictedBy = calls.newer(all.ConflictedBy, old.ConflictedBy),
		Before = calls.newer(all.Before, old.Before),
		After = calls.newer(all.After, old.After),
		OnSuccess = calls.newer(all.OnSuccess, old.OnSuccess),
		OnSuccessOf = calls.newer(all.OnSuccessOf, old.OnSuccessOf),
		OnFailure = calls.newer(all.OnFailure, old.OnFailure),
		OnFailureOf = calls.newer(all.OnFailureOf, old.OnFailureOf),
		Triggers = calls.newer(all.Triggers, old.Triggers),
		TriggeredBy = calls.newer(all.TriggeredBy, old.TriggeredBy),
		PropagatesReloadTo = calls.newer(all.PropagatesReloadTo, old.PropagatesReloadTo),
		ReloadPropagatedFrom = calls.newer(all.ReloadPropagatedFrom, old.ReloadPropagatedFrom),
		PropagatesStopTo = calls.newer(all.PropagatesStopTo, old.PropagatesStopTo),
		StopPropagatedFrom = calls.newer(all.StopPropagatedFrom, old.StopPropagatedFrom),
		JoinsNamespaceOf = calls.newer(all.JoinsNamespaceOf, old.JoinsNamespaceOf),
		SliceOf = calls.newer(all.SliceOf, old.SliceOf),
		RequiresMountsFor = calls.newer(all.RequiresMountsFor, old.RequiresMountsFor),
		WantsMountsFor = calls.newer(all.WantsMountsFor, old.WantsMountsFor),
		Documentation = calls.newer(all.Documentation, old.Documentation),
		Description = calls.newer(all.Description, old.Description),
		AccessSELinuxContext = calls.newer(all.AccessSELinuxContext, old.AccessSELinuxContext),
		LoadState = calls.newer(all.LoadState, old.LoadState),
		ActiveState = calls.newer(all.ActiveState, old.ActiveState),
		FreezerState = calls.newer(all.FreezerState, old.FreezerState),
		SubState = calls.newer(all.SubState, old.SubState),
		FragmentPath = calls.newer(all.FragmentPath, old.FragmentPath),
		SourcePath = calls.newer(all.SourcePath, old.SourcePath),
		DropInPaths = calls.newer(all.DropInPaths, old.DropInPaths),
		UnitFileState = calls.newer(all.UnitFileState, old.UnitFileState),
		UnitFilePreset = calls.newer(all.UnitFilePreset, old.UnitFilePreset),
		StateChangeTimestamp = calls.newer(all.StateChangeTimestamp, old.StateChangeTimestamp),
		StateChangeTimestampMonotonic = calls.newer(all.StateChangeTimestampMonotonic, old.StateChangeTimestampMonotonic),
		InactiveExitTimestamp = calls.newer(all.InactiveExitTimestamp, old.InactiveExitTimestamp),
		InactiveExitTimestampMonotonic = calls.newer(all.InactiveExitTimestampMonotonic, old.InactiveExitTimestampMonotonic),
		ActiveEnterTimestamp = calls.newer(all.ActiveEnterTimestamp, old.ActiveEnterTimestamp),
		ActiveEnterTimestampMonotonic = calls.newer(all.ActiveEnterTimestampMonotonic, old.ActiveEnterTimestampMonotonic),
		ActiveExitTimestamp = calls.newer(all.ActiveExitTimestamp, old.ActiveExitTimestamp),
		ActiveExitTimestampMonotonic = calls.newer(all.ActiveExitTimestampMonotonic, old.ActiveExitTimestampMonotonic),
		InactiveEnterTimestamp = calls.newer(all.InactiveEnterTimestamp, old.InactiveEnterTimestamp),
		InactiveEnterTimestampMonotonic = calls.newer(all.InactiveEnterTimestampMonotonic, old.InactiveEnterTimestampMonotonic),
		CanStart = calls.newer(all.CanStart, old.CanStart),
		CanStop = calls.newer(all.CanStop, old.CanStop),
		CanReload = calls.newer(all.CanReload, old.CanReload),
		CanIsolate = calls.newer(all.CanIsolate, old.CanIsolate),
		CanClean = calls.newer(all.CanClean, old.CanClean),
		CanFreeze = calls.newer(all.CanFreeze, old.CanFreeze),
		CanLiveMount = calls.newer(all.CanLiveMount, old.CanLiveMount),
		Job = calls.newer(all.Job, old.Job),
		StopWhenUnneeded = calls.newer(all.StopWhenUnneeded, old.StopWhenUnneeded),
		RefuseManualStart = calls.newer(all.RefuseManualStart, old.RefuseManualStart),
		RefuseManualStop = calls.newer(all.RefuseManualStop, old.RefuseManualStop),
		AllowIsolate = calls.newer(all.AllowIsolate, old.AllowIsolate),
		DefaultDependencies = calls.newer(all.DefaultDependencies, old.DefaultDependencies),
		SurviveFinalKillSignal = calls.newer(all.SurviveFinalKillSignal, old.SurviveFinalKillSignal),
		OnSuccessJobMode = calls.newer(all.OnSuccessJobMode, old.OnSuccessJobMode),
		OnFailureJobMode = calls.newer(all.OnFailureJobMode, old.OnFailureJobMode),
		IgnoreOnIsolate = calls.newer(all.IgnoreOnIsolate, old.IgnoreOnIsolate),
		NeedDaemonReload = calls.newer(all.NeedDaemonReload, old.NeedDaemonReload),
		Markers = calls.newer(all.Markers, old.Markers),
		JobTimeoutUSec = calls.newer(all.JobTimeoutUSec, old.JobTimeoutUSec),
		JobRunningTimeoutUSec = calls.newer(all.JobRunningTimeoutUSec, old.JobRunningTimeoutUSec),
		JobTimeoutAction = calls.newer(all.JobTimeoutAction, old.JobTimeoutAction),
		JobTimeoutRebootArgument = calls.newer(all.JobTimeoutRebootArgument, old.JobTimeoutRebootArgument),
		ConditionResult = calls.newer(all.ConditionResult, old.ConditionResult),
		AssertResult = calls.newer(all.AssertResult, old.AssertResult),
		ConditionTimestamp = calls.newer(all.ConditionTimestamp, old.ConditionTimestamp),
		ConditionTimestampMonotonic = calls.newer(all.ConditionTimestampMonotonic, old.ConditionTimestampMonotonic),
		AssertTimestamp = calls.newer(all.AssertTimestamp, old.AssertTimestamp),
		AssertTimestampMonotonic = calls.newer(all.AssertTimestampMonotonic, old.AssertTimestampMonotonic),
		Conditions = calls.newer(all.Conditions, old.Conditions),
		Asserts = calls.newer(all.Asserts, old.Asserts),
		LoadError = calls.newer(all.LoadError, old.LoadError),
		Transient = calls.newer(all.Transient, old.Transient),
		Perpetual = calls.newer(all.Perpetual, old.Perpetual),
		StartLimitIntervalUSec = calls.newer(all.StartLimitIntervalUSec, old.StartLimitIntervalUSec),
		StartLimitBurst = calls.newer(all.StartLimitBurst, old.StartLimitBurst),
		StartLimitAction = calls.newer(all.StartLimitAction, old.StartLimitAction),
		FailureAction = calls.newer(all.FailureAction, old.FailureAction),
		FailureActionExitStatus = calls.newer(all.FailureActionExitStatus, old.FailureActionExitStatus),
		SuccessAction = calls.newer(all.SuccessAction, old.SuccessAction),
		SuccessActionExitStatus = calls.newer(all.SuccessActionExitStatus, old.SuccessActionExitStatus),
		RebootArgument = calls.newer(all.RebootArgument, old.RebootArgument),
		InvocationID = calls.newer(all.InvocationID, old.InvocationID),
		CollectMode = calls.newer(all.CollectMode, old.CollectMode),
		Refs = calls.newer(all.Refs, old.Refs),
		ActivationDetails = calls.newer(all.ActivationDetails, old.ActivationDetails),
		DebugInvocation = calls.newer(all.DebugInvocation, old.DebugInvocation)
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
