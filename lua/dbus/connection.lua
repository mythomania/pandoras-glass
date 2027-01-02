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
--: Done = Function({ Optional(Got), Optional(Problem) }, {})
-- from: a name. below: a path, for it and all under it. first: the first argument, a text.
--: Rule = { from = Optional(String), path = Optional(String), below = Optional(String), interface = Optional(String), member = Optional(String), first = Optional(String) }
-- reply(signature, write) or refuse(name, text), once, now or later. Neither does anything if the caller wants no answer.
--: Call = { message = Message, body = wire.Reader, reply = Function({ String, Function({ Writer }, {}) }, {}), refuse = Function({ String, String }, {}) }
--: Serve = Function({ Call }, {})
-- send_dbus_method_call(request, done): Returns a function that stops it. done(got, problem) runs once: got.message and got.body, or nil
--   and a Problem. After it was stopped it never runs. D-Bus has no way to call a call back: the program goes on with it.
-- subscribe_to_dbus_signals(rule, heard): Returns a function that stops it. heard(got) for each signal that fits; heard(nil, problem) if
--   the bus refuses or is lost, and then never again.
-- subscribe_to_bus_name_owner(bus_name, tell): Returns a function that stops it. tell(owner) once it's known who has that name, and
--   whenever that changes: a unique name, or nil if nobody has it; tell(nil, problem) once the connection is lost.
-- subscribe_to_dbus_connection_state(tell): Returns a function that stops it. tell("open") and tell("lost", why), each at most once.
-- emit_dbus_signal(path, interface, member, signature, write): Tells everybody who listens for it. Returns nil, or why it can't be sent.
-- set_dbus_call_handler(serve): serve(call) runs for everything that others call from now on; nil for none.
-- run_from_event_loop(callback): Runs callback() like all of these.
--: DbusConnection = {
--:   send_dbus_method_call = Function({ Request, Done }, { Function({}, {}) }),
--:   subscribe_to_dbus_signals = Function({ Rule, Done }, { Function({}, {}) }),
--:   subscribe_to_bus_name_owner = Function({ String, Function({ Optional(String), Optional(Problem) }, {}) }, { Function({}, {}) }),
--:   subscribe_to_dbus_connection_state = Function({ Function({ String, Optional(String) }, {}) }, { Function({}, {}) }),
--:   emit_dbus_signal = Function({ String, String, String, String, Function({ Writer }, {}) }, { Optional(String) }),
--:   set_dbus_call_handler = Function({ Optional(Serve) }, {}),
--:   run_from_event_loop = Function({ Function({}, {}) }, {}),
--:   close_dbus_connection = Function({}, {}),
--: }

return {}
