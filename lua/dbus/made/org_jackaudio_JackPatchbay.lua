-- org.jackaudio.JackPatchbay, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.jackaudio.JackPatchbay.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.jackaudio.JackPatchbay"

--: GetAllPortsAnswer = { ports_list = List(String) }
--: Struct_tsuu = { item1 = wire.Integer64, item2 = String, item3 = Number, item4 = Number }
--: Struct_tsaStsuuE = { item1 = wire.Integer64, item2 = String, item3 = List(Struct_tsuu) }
--: Struct_tstststst = { item1 = wire.Integer64, item2 = String, item3 = wire.Integer64, item4 = String, item5 = wire.Integer64, item6 = String, item7 = wire.Integer64, item8 = String, item9 = wire.Integer64 }
--: GetGraphAnswer = { current_graph_version = wire.Integer64, clients_and_ports = List(Struct_tsaStsuuE), connections = List(Struct_tstststst) }
--: GetClientPIDAnswer = { process_id = wire.Integer64 }
--: GraphChangedSignal = { new_graph_version = wire.Integer64 }
--: ClientAppearedSignal = { new_graph_version = wire.Integer64, client_id = wire.Integer64, client_name = String }
--: ClientDisappearedSignal = { new_graph_version = wire.Integer64, client_id = wire.Integer64, client_name = String }
--: PortAppearedSignal = { new_graph_version = wire.Integer64, client_id = wire.Integer64, client_name = String, port_id = wire.Integer64, port_name = String, port_flags = Number, port_type = Number }
--: PortDisappearedSignal = { new_graph_version = wire.Integer64, client_id = wire.Integer64, client_name = String, port_id = wire.Integer64, port_name = String }
--: PortsConnectedSignal = { new_graph_version = wire.Integer64, client1_id = wire.Integer64, client1_name = String, port1_id = wire.Integer64, port1_name = String, client2_id = wire.Integer64, client2_name = String, port2_id = wire.Integer64, port2_name = String, connection_id = wire.Integer64 }
--: PortsDisconnectedSignal = { new_graph_version = wire.Integer64, client1_id = wire.Integer64, client1_name = String, port1_id = wire.Integer64, port1_name = String, client2_id = wire.Integer64, client2_name = String, port2_id = wire.Integer64, port2_name = String, connection_id = wire.Integer64 }
--: PortRenamedSignal = { new_graph_version = wire.Integer64, port_id = wire.Integer64, client_id = wire.Integer64, client_name = String, port_old_name = String, port_new_name = String }

local call = {}
local hear = {}
local reading = {}

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function reading.StsuuE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_tsuu)
	from:struct()
	local struct = { item1 = from:t(), item2 = from:s(), item3 = from:u(), item4 = from:u() }
	--: is(struct, Struct_tsuu)
	return struct
end

function reading.aStsuuE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_tsuu))
	local list = wire.items(from, 8, reading.StsuuE)
	--: is(list, List(Struct_tsuu))
	return list
end

function reading.StsaStsuuEE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_tsaStsuuE)
	from:struct()
	local struct = { item1 = from:t(), item2 = from:s(), item3 = reading.aStsuuE(from) }
	--: is(struct, Struct_tsaStsuuE)
	return struct
end

function reading.aStsaStsuuEE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_tsaStsuuE))
	local list = wire.items(from, 8, reading.StsaStsuuEE)
	--: is(list, List(Struct_tsaStsuuE))
	return list
end

function reading.StststststE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_tstststst)
	from:struct()
	local struct = { item1 = from:t(), item2 = from:s(), item3 = from:t(), item4 = from:s(), item5 = from:t(), item6 = from:s(), item7 = from:t(), item8 = from:s(), item9 = from:t() }
	--: is(struct, Struct_tstststst)
	return struct
end

function reading.aStststststE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_tstststst))
	local list = wire.items(from, 8, reading.StststststE)
	--: is(list, List(Struct_tstststst))
	return list
end

function call.GetAllPorts(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetAllPortsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetAllPorts", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "as", function(from)
		--: is(from, wire.Reader)
		local all = { ports_list = reading.as(from) }
		--: is(all, GetAllPortsAnswer)
		return all
	end, done)
end

function call.GetGraph(object, known_graph_version, options, done)
	--: is(object, services.ObjectProxy)
	--: is(known_graph_version, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetGraphAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetGraph", signature = "t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(known_graph_version)
	end }, "ta(tsa(tsuu))a(tstststst)", function(from)
		--: is(from, wire.Reader)
		local all = { current_graph_version = from:t(), clients_and_ports = reading.aStsaStsuuEE(from), connections = reading.aStststststE(from) }
		--: is(all, GetGraphAnswer)
		return all
	end, done)
end

function call.ConnectPortsByName(object, client1_name, port1_name, client2_name, port2_name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(client1_name, String)
	--: is(port1_name, String)
	--: is(client2_name, String)
	--: is(port2_name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ConnectPortsByName", signature = "ssss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(client1_name)
		to:s(port1_name)
		to:s(client2_name)
		to:s(port2_name)
	end }, "", calls.read_empty_reply, done)
end

function call.ConnectPortsByID(object, port1_id, port2_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(port1_id, wire.Integer64)
	--: is(port2_id, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ConnectPortsByID", signature = "tt", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(port1_id)
		to:t(port2_id)
	end }, "", calls.read_empty_reply, done)
end

function call.DisconnectPortsByName(object, client1_name, port1_name, client2_name, port2_name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(client1_name, String)
	--: is(port1_name, String)
	--: is(client2_name, String)
	--: is(port2_name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DisconnectPortsByName", signature = "ssss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(client1_name)
		to:s(port1_name)
		to:s(client2_name)
		to:s(port2_name)
	end }, "", calls.read_empty_reply, done)
end

function call.DisconnectPortsByID(object, port1_id, port2_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(port1_id, wire.Integer64)
	--: is(port2_id, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DisconnectPortsByID", signature = "tt", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(port1_id)
		to:t(port2_id)
	end }, "", calls.read_empty_reply, done)
end

function call.DisconnectPortsByConnectionID(object, connection_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(connection_id, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DisconnectPortsByConnectionID", signature = "t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(connection_id)
	end }, "", calls.read_empty_reply, done)
end

function call.GetClientPID(object, client_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(client_id, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetClientPIDAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetClientPID", signature = "t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(client_id)
	end }, "x", function(from)
		--: is(from, wire.Reader)
		local all = { process_id = from:x() }
		--: is(all, GetClientPIDAnswer)
		return all
	end, done)
end

function hear.GraphChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(GraphChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "GraphChanged", "t", function(from)
		--: is(from, wire.Reader)
		local all = { new_graph_version = from:t() }
		--: is(all, GraphChangedSignal)
		return all
	end, heard)
end

function hear.ClientAppeared(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(ClientAppearedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "ClientAppeared", "tts", function(from)
		--: is(from, wire.Reader)
		local all = { new_graph_version = from:t(), client_id = from:t(), client_name = from:s() }
		--: is(all, ClientAppearedSignal)
		return all
	end, heard)
end

function hear.ClientDisappeared(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(ClientDisappearedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "ClientDisappeared", "tts", function(from)
		--: is(from, wire.Reader)
		local all = { new_graph_version = from:t(), client_id = from:t(), client_name = from:s() }
		--: is(all, ClientDisappearedSignal)
		return all
	end, heard)
end

function hear.PortAppeared(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(PortAppearedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "PortAppeared", "ttstsuu", function(from)
		--: is(from, wire.Reader)
		local all = { new_graph_version = from:t(), client_id = from:t(), client_name = from:s(), port_id = from:t(), port_name = from:s(), port_flags = from:u(), port_type = from:u() }
		--: is(all, PortAppearedSignal)
		return all
	end, heard)
end

function hear.PortDisappeared(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(PortDisappearedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "PortDisappeared", "ttsts", function(from)
		--: is(from, wire.Reader)
		local all = { new_graph_version = from:t(), client_id = from:t(), client_name = from:s(), port_id = from:t(), port_name = from:s() }
		--: is(all, PortDisappearedSignal)
		return all
	end, heard)
end

function hear.PortsConnected(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(PortsConnectedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "PortsConnected", "ttstststst", function(from)
		--: is(from, wire.Reader)
		local all = { new_graph_version = from:t(), client1_id = from:t(), client1_name = from:s(), port1_id = from:t(), port1_name = from:s(), client2_id = from:t(), client2_name = from:s(), port2_id = from:t(), port2_name = from:s(), connection_id = from:t() }
		--: is(all, PortsConnectedSignal)
		return all
	end, heard)
end

function hear.PortsDisconnected(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(PortsDisconnectedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "PortsDisconnected", "ttstststst", function(from)
		--: is(from, wire.Reader)
		local all = { new_graph_version = from:t(), client1_id = from:t(), client1_name = from:s(), port1_id = from:t(), port1_name = from:s(), client2_id = from:t(), client2_name = from:s(), port2_id = from:t(), port2_name = from:s(), connection_id = from:t() }
		--: is(all, PortsDisconnectedSignal)
		return all
	end, heard)
end

function hear.PortRenamed(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(PortRenamedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "PortRenamed", "tttsss", function(from)
		--: is(from, wire.Reader)
		local all = { new_graph_version = from:t(), port_id = from:t(), client_id = from:t(), client_name = from:s(), port_old_name = from:s(), port_new_name = from:s() }
		--: is(all, PortRenamedSignal)
		return all
	end, heard)
end

return { call = call, hear = hear, NAME = NAME }
