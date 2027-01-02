-- A connection to a bus of D-Bus. Nothing here waits: what arrives is handled while the program waits for anything else, and each
-- function that is handed in runs then, never before the call it was handed to has returned.
--
-- Whoever holds a DbusConnection can reach everything on the bus. dbus.service hands out single programs, and less.
local messages = require("dbus.messages")
local problems = require("dbus.call_errors")
local wire = require("dbus.marshaling")

--: local Problem = problems.Problem
--: local Message = messages.Message
--: local Got = messages.ReceivedMessage
--: local Writer = wire.Writer
-- to, path, interface, member; signature and write(writer) for the arguments, whose descriptors are the connection's from then on.
-- within: how long to wait for the answer, in ms, or nil for as long as it takes. If the program goes away, the bus says so.
-- no_start: don't start the program for it. may_ask: the program may ask the person for a password.
-- silent: no answer is wanted, and done(got) with an empty one runs once the message is on its way: nobody knows what became of it.
-- A bus lets a connection wait for only so many answers at a time (128 for dbus-daemon, unless it is told otherwise); one more is the
-- problem "not_now".
--: Request = { to = String, path = String, interface = String, member = String, signature = String, write = Function({ Writer }, {}), within = Optional(Number), no_start = Optional(Boolean), may_ask = Optional(Boolean), silent = Optional(Boolean) }
--: is_data_type(Request)
--: Done = Function({ Optional(Got), Optional(Problem) }, {})
-- from: a name. below: a path, for it and all under it. first: the first argument, a text.
--: Rule = { from = Optional(String), path = Optional(String), below = Optional(String), interface = Optional(String), member = Optional(String), first = Optional(String) }
-- What another program calls. reply() or refuse(), once, now or later. Neither does anything if the caller wants no answer.
local Call = {} --: is_interface(Call)
Call.message = {} --: is_interface_field(Call.message, Message)
Call.body = {} --: is_interface_field(Call.body, wire.Reader)
function Call.reply(signature, write_reply)
	--: is(signature, String); is(write_reply, Function({ Writer }, {}))
	--: returns()
end
function Call.refuse(dbus_error_name, error_text)
	--: is(dbus_error_name, String); is(error_text, String)
	--: returns()
end
--: Serve = Function({ Call }, {})

local DbusConnection = {} --: is_interface(DbusConnection)
-- Returns a function that stops it. on_reply(got, problem) runs once: got.message and got.body, or nil and a Problem. After it was stopped it never
-- runs. D-Bus has no way to call a call back: the program goes on with it.
function DbusConnection.send_dbus_method_call(request, on_reply)
	--: is(request, Request); is(on_reply, Done)
	--: returns(Function({}, {}))
end
-- Returns a function that stops it. on_signal(got) for each signal that fits; on_signal(nil, problem) if the bus refuses or is lost, and then never again.
function DbusConnection.subscribe_to_dbus_signals(signal_rule, on_signal)
	--: is(signal_rule, Rule); is(on_signal, Done)
	--: returns(Function({}, {}))
end
-- Returns a function that stops it. on_owner_change(owner) once it's known who has that name, and whenever that changes: a unique name, or nil if
-- nobody has it; on_owner_change(nil, problem) once the connection is lost.
function DbusConnection.subscribe_to_bus_name_owner(bus_name, on_owner_change)
	--: is(bus_name, String); is(on_owner_change, Function({ Optional(String), Optional(Problem) }, {}))
	--: returns(Function({}, {}))
end
-- Returns a function that stops it. on_state_change("open") and on_state_change("lost", why), each at most once.
function DbusConnection.subscribe_to_dbus_connection_state(on_state_change)
	--: is(on_state_change, Function({ String, Optional(String) }, {}))
	--: returns(Function({}, {}))
end
-- Tells everybody who listens for it. Returns nil, or why it can't be sent.
function DbusConnection.emit_dbus_signal(object_path, interface_name, signal_name, signature, write_arguments)
	--: is(object_path, String); is(interface_name, String); is(signal_name, String); is(signature, String); is(write_arguments, Function({ Writer }, {}))
	--: returns(Optional(String))
end
-- serve_call(call) runs for everything that others call from now on; nil for none.
function DbusConnection.set_dbus_call_handler(serve_call)
	--: is(serve_call, Optional(Serve))
	--: returns()
end
-- Runs callback() like all of these.
function DbusConnection.run_from_event_loop(callback)
	--: is(callback, Function({}, {}))
	--: returns()
end
function DbusConnection.close_dbus_connection()
	--: returns()
end

return { Call = Call, DbusConnection = DbusConnection }
