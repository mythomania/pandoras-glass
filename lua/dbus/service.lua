-- What is handed out of a connection to a bus: one program at a time, or a part of what it can do. Whoever has one of these can't get
-- from it to another program, nor to the connection.
-- A Rule allows what fits all of its fields. below: a path and all under it. use: "call", "read" or "write" (a property) or "hear" (signals and
-- changes of properties).
local connections = require("dbus.connection")
local descriptions = require("dbus.description")
local problems = require("dbus.call_errors")
local wire = require("dbus.marshaling")

--: local Problem = problems.Problem
--: local Done = connections.Done
--: Rule = { path = Optional(String), below = Optional(String), interface = Optional(String), member = Optional(String), use = Optional(String) }
--: CallOptions = { timeout_ms = Optional(Number), no_start = Optional(Boolean), may_ask = Optional(Boolean) }
--: Ask = { interface = String, member = String, signature = String, write = Function({ wire.Writer }, {}), timeout_ms = Optional(Number), no_start = Optional(Boolean), may_ask = Optional(Boolean), silent = Optional(Boolean) }
--: extends(Ask, CallOptions)
--: is_data_type(Ask)
--: Name = { name = String, has_owner = Boolean, can_start = Boolean }

-- The functions that take a callback return a function that stops it.
local ObjectProxy = {} --: is_interface(ObjectProxy)
ObjectProxy.service = {} --: is_interface_field(ObjectProxy.service, String)
ObjectProxy.path = {} --: is_interface_field(ObjectProxy.path, String)
-- on_reply(got, problem) as send_dbus_method_call of dbus.connection has it. The fields of ask are those of its Request, whose within is timeout_ms.
function ObjectProxy.call(ask, on_reply)
	--: is(ask, Ask); is(on_reply, Done)
	--: returns(Function({}, {}))
end
-- The body of the reply is a variant.
function ObjectProxy.read(interface_name, property_name, call_options, on_reply)
	--: is(interface_name, String); is(property_name, String); is(call_options, CallOptions); is(on_reply, Done)
	--: returns(Function({}, {}))
end
-- The body of the reply is a dictionary a{sv}.
function ObjectProxy.read_all(interface_name, call_options, on_reply)
	--: is(interface_name, String); is(call_options, CallOptions); is(on_reply, Done)
	--: returns(Function({}, {}))
end
-- The body of the reply is empty.
function ObjectProxy.write(interface_name, property_name, signature, write_value, call_options, on_reply)
	--: is(interface_name, String); is(property_name, String); is(signature, String); is(write_value, Function({ wire.Writer }, {})); is(call_options, CallOptions); is(on_reply, Done)
	--: returns(Function({}, {}))
end
-- on_signal(got, problem) for each signal. signal_name: nil: every one of the interface.
function ObjectProxy.hear(interface_name, signal_name, on_signal)
	--: is(interface_name, String); is(signal_name, Optional(String)); is(on_signal, Done)
	--: returns(Function({}, {}))
end
-- on_change gets the arguments of PropertiesChanged (sa{sv}as).
function ObjectProxy.subscribe_to_property_changes(interface_name, on_change)
	--: is(interface_name, String); is(on_change, Done)
	--: returns(Function({}, {}))
end
-- Also signals of all objects under this one. got.message.path says whose.
function ObjectProxy.subscribe_to_subtree_signals(interface_name, signal_name, on_signal)
	--: is(interface_name, String); is(signal_name, String); is(on_signal, Done)
	--: returns(Function({}, {}))
end
-- As that of Service.
function ObjectProxy.subscribe_to_availability(on_availability_change)
	--: is(on_availability_change, Function({ Boolean, Optional(Problem) }, {}))
	--: returns(Function({}, {}))
end
-- What the object says about itself (dbus.description).
function ObjectProxy.describe(call_options, on_description)
	--: is(call_options, CallOptions); is(on_description, Function({ Optional(descriptions.Description), Optional(Problem) }, {}))
	--: returns(Function({}, {}))
end
-- Another object of the same service.
function ObjectProxy.get_object(object_path)
	--: is(object_path, String)
	--: returns(ObjectProxy)
end

local Service = {} --: is_interface(Service)
Service.name = {} --: is_interface_field(Service.name, String)
function Service.object(object_path)
	--: is(object_path, String)
	--: returns(ObjectProxy)
end
-- Returns a function that stops it. on_availability_change(true or false, problem), first once it's known, then whenever it comes or goes. A program
-- that comes back has forgotten what it was told before.
function Service.subscribe_to_availability(on_availability_change)
	--: is(on_availability_change, Function({ Boolean, Optional(Problem) }, {}))
	--: returns(Function({}, {}))
end
-- A Service that can do no more than one of these rules allows, whatever this one can do. What isn't allowed is answered with the problem not_allowed.
function Service.only(permitted_rules)
	--: is(permitted_rules, List(Rule))
	--: returns(Service)
end

local Bus = {} --: is_interface(Bus)
-- Whether or not anybody has that name yet.
function Bus.service(bus_name)
	--: is(bus_name, String)
	--: returns(Service)
end
-- on_names(names, problem): each name that somebody has or that a program can be started for. Without the unique names, which every connection has.
function Bus.names(on_names)
	--: is(on_names, Function({ Optional(List(Name)), Optional(Problem) }, {}))
	--: returns()
end
-- Takes the name, if nobody has it, and has serve_call(call) answer what is called (dbus.connection). Returns a function that gives the name back.
-- on_result(problem): nil if the name is ours. A connection has one serve_call for all of its names.
function Bus.offer(bus_name, serve_call, on_result)
	--: is(bus_name, String); is(serve_call, connections.Serve); is(on_result, Function({ Optional(Problem) }, {}))
	--: returns(Function({}, {}))
end
-- The same as offer without a name, for programs that are told to call back, such as an agent that BlueZ asks for a code.
function Bus.set_call_handler(serve_call)
	--: is(serve_call, connections.Serve)
	--: returns()
end
-- Tells everybody who listens for it, as what is offered does.
function Bus.signal(object_path, interface_name, signal_name, signature, write_arguments)
	--: is(object_path, String); is(interface_name, String); is(signal_name, String); is(signature, String); is(write_arguments, Function({ wire.Writer }, {}))
	--: returns()
end
-- This and close() do what those of a DbusConnection (dbus.connection) do.
function Bus.state(on_state_change)
	--: is(on_state_change, Function({ String, Optional(String) }, {}))
	--: returns(Function({}, {}))
end
function Bus.close()
	--: returns()
end

return { ObjectProxy = ObjectProxy, Service = Service, Bus = Bus }
