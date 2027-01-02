-- What constructs a connection to a bus of D-Bus, for code that decides when one is needed and gives it what it uses of the computer.
local libc = require("c.libc")
local memories = require("bind.memory")
local services = require("dbus.service")
local socket_event_loops = require("linux.socket_event_loop")

-- dbus_server_address: as in the variables DBUS_SESSION_BUS_ADDRESS and so on: several separated by ";", of which the first that can be
--   reached is taken. Only sockets of Unix, with a path or an abstract name.
-- get_dbus_clock_ms(): the clock of dbus_socket_event_loop. dbus_user_id: that of this process.
-- log_dbus_error(message): hears of a function handed in that failed, which stops nothing else.
--: DbusConnectionDependencies = {
--:   dbus_server_address = String, dbus_socket_event_loop = socket_event_loops.SocketEventLoop, get_dbus_clock_ms = Function({}, { Number }), dbus_user_id = Number,
--:   close_dbus_descriptor = Function({ libc.Descriptor }, {}), dbus_message_memory = memories.Memory, log_dbus_error = Function({ String }, {}),
--: }
--: is_data_type(DbusConnectionDependencies)
-- What a constructor needs to be given to connect to buses. create_dbus_bus(dependencies) returns at once: whether the bus can be reached is
-- only known later, from its state.
--: DbusBusConstructorDependency = { create_dbus_bus = Function({ DbusConnectionDependencies }, { services.Bus }) }
--: is_data_type(DbusBusConstructorDependency)

return {}
