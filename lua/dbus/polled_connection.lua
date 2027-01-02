-- A D-Bus connection that the caller polls. It can't pass file descriptors.
--
-- Values are those of dbus.variant_values.
local libc = require("c.libc")
local memories = require("bind.memory")
local socket_event_loops = require("linux.socket_event_loop")
local value = require("dbus.variant_values")

--: local Socket = socket_event_loops.Socket
-- connect_socket(path, is_abstract), watch_descriptor(descriptor, on_readable): As in linux.socket_event_loop.
-- user_id: The user to authenticate as.
--: PolledConnectionOptions = {
--:   connect_socket = Function({ String, Boolean }, { Optional(Socket), Optional(String) }),
--:   watch_descriptor = Function({ libc.Descriptor, Optional(Function({}, {})) }, {}), user_id = Number, now_ms = Function({}, { Number }),
--:   memory = memories.Memory,
--: }
--: is_data_type(PolledConnectionOptions)

-- error_name: If is_success is false, such as "org.freedesktop.DBus.Error.UnknownMethod".
--: IncomingReply = { is_success = Boolean, body = List(value.Value), error_name = Optional(String) }
-- Only signals with all of these values match.
-- sender_name: A unique name, since that is what signals contain.
-- string_arguments: The first arguments of the signal.
--: SignalMatchRule = { sender_name = Optional(String), object_path = Optional(String), interface_name = Optional(String), signal_name = Optional(String), string_arguments = Optional(List(String)) }
--: SignalListener = Function({ List(value.Value) }, {})
--: IncomingCall = { object_path = String, interface_name = Optional(String), method_name = String, arguments = List(value.Value), sender_name = Optional(String) }
-- error_name: If the call failed. The body contains the error message then.
--: OutgoingReply = { signature = String, body = List(value.Value), error_name = Optional(String) }
--: MethodCallHandler = Function({ IncomingCall }, { OutgoingReply })

-- unique_dbus_connection_name: The name that the bus gave this connection. dbus_disconnect_reason: Set when the connection has ended.
-- call_method(destination, object_path, interface_name, method_name, signature, arguments, on_reply): on_reply: nil: Tells the service not
--   to reply.
-- emit_signal(object_path, interface_name, signal_name, signature, arguments)
-- set_method_call_handler(handle_method_call): If the handler raises an error, the caller gets an error reply.
-- subscribe_to_signal(match_rule, on_signal): Returns a function that ends the subscription.
-- read_and_dispatch(timeout_ms): Waits up to timeout_ms for data, and dispatches all complete messages. Returns whether there was data.
--   After an error, sets dbus_disconnect_reason.
-- dispatch_until(is_done, timeout_ms): Dispatches messages until is_done returns true, the time is over or the connection has ended.
-- set_readable_callback(on_readable): on_readable is called when data arrives while the program waits for any of its sockets; nil: removes
--   the callback.
--: PolledConnection = {
--:   unique_dbus_connection_name = String, dbus_disconnect_reason = Optional(String),
--:   call_method = Method({ String, String, String, String, String, List(value.Value), Optional(Function({ IncomingReply }, {})) }, {}),
--:   emit_signal = Method({ String, String, String, String, List(value.Value) }, {}),
--:   set_method_call_handler = Method({ MethodCallHandler }, {}),
--:   subscribe_to_signal = Method({ SignalMatchRule, SignalListener }, { Function({}, {}) }),
--:   read_and_dispatch = Method({ Number }, { Boolean }),
--:   dispatch_until = Method({ Function({}, { Boolean }), Number }, {}),
--:   set_readable_callback = Method({ Optional(Function({}, {})) }, {}),
--:   close_polled_dbus_connection = Method({}, {}),
--: }

local PolledConnector = {} --: is_interface(PolledConnector)
-- address_list: Bus addresses separated by ";", such as "unix:path=..." or "unix:abstract=...". The first one that works is used.
-- Returns nil and an error message if none does.
function PolledConnector.open_connection(address_list, timeout_ms)
	--: is(address_list, String); is(timeout_ms, Number)
	--: returns(Optional(PolledConnection), Optional(String))
end
--: PolledDbusConnectorConstructorDependency = { create_polled_dbus_connector = Function({ PolledConnectionOptions }, { PolledConnector }) }
--: is_data_type(PolledDbusConnectorConstructorDependency)

return { PolledConnector = PolledConnector }
