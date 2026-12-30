-- org.jackaudio.JackControl, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.jackaudio.JackControl.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.jackaudio.JackControl"

--: IsStartedAnswer = { started = Boolean }
--: GetLoadAnswer = { load = Number }
--: GetXrunsAnswer = { xruns_count = Number }
--: GetSampleRateAnswer = { sample_rate = Number }
--: GetLatencyAnswer = { latency_ms = Number }
--: GetBufferSizeAnswer = { buffer_size_frames = Number }
--: IsRealtimeAnswer = { realtime = Boolean }

local call = {}
local hear = {}

function call.IsStarted(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(IsStartedAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "IsStarted", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { started = from:b() }
		--: is(all, IsStartedAnswer)
		return all
	end, done)
end

function call.StartServer(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "StartServer", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.StopServer(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "StopServer", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.SwitchMaster(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SwitchMaster", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.GetLoad(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetLoadAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetLoad", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "d", function(from)
		--: is(from, wire.Reader)
		local all = { load = from:d() }
		--: is(all, GetLoadAnswer)
		return all
	end, done)
end

function call.GetXruns(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetXrunsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetXruns", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "u", function(from)
		--: is(from, wire.Reader)
		local all = { xruns_count = from:u() }
		--: is(all, GetXrunsAnswer)
		return all
	end, done)
end

function call.GetSampleRate(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetSampleRateAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetSampleRate", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "u", function(from)
		--: is(from, wire.Reader)
		local all = { sample_rate = from:u() }
		--: is(all, GetSampleRateAnswer)
		return all
	end, done)
end

function call.GetLatency(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetLatencyAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetLatency", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "d", function(from)
		--: is(from, wire.Reader)
		local all = { latency_ms = from:d() }
		--: is(all, GetLatencyAnswer)
		return all
	end, done)
end

function call.GetBufferSize(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetBufferSizeAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetBufferSize", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "u", function(from)
		--: is(from, wire.Reader)
		local all = { buffer_size_frames = from:u() }
		--: is(all, GetBufferSizeAnswer)
		return all
	end, done)
end

function call.SetBufferSize(object, buffer_size_frames, options, done)
	--: is(object, services.ObjectProxy)
	--: is(buffer_size_frames, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetBufferSize", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(buffer_size_frames)
	end }, "", calls.read_empty_reply, done)
end

function call.IsRealtime(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(IsRealtimeAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "IsRealtime", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { realtime = from:b() }
		--: is(all, IsRealtimeAnswer)
		return all
	end, done)
end

function call.ResetXruns(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ResetXruns", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.LoadInternal(object, internal, options, done)
	--: is(object, services.ObjectProxy)
	--: is(internal, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "LoadInternal", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(internal)
	end }, "", calls.read_empty_reply, done)
end

function call.UnloadInternal(object, internal, options, done)
	--: is(object, services.ObjectProxy)
	--: is(internal, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnloadInternal", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(internal)
	end }, "", calls.read_empty_reply, done)
end

function call.AddSlaveDriver(object, driver_name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(driver_name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AddSlaveDriver", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(driver_name)
	end }, "", calls.read_empty_reply, done)
end

function call.RemoveSlaveDriver(object, driver_name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(driver_name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RemoveSlaveDriver", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(driver_name)
	end }, "", calls.read_empty_reply, done)
end

function hear.ServerStarted(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "ServerStarted", "", calls.read_empty_reply, heard)
end

function hear.ServerStopped(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "ServerStopped", "", calls.read_empty_reply, heard)
end

return { call = call, hear = hear, NAME = NAME }
