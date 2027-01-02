-- Chooses what implements a connection to a bus of D-Bus, and what is handed out of it.
local dbus_bus_over_connection = require("dbus.dbus_bus_over_connection")
local dbus_bus_constructors = require("dbus.dbus_bus_constructor")
local dbus_notes = require("dbus.notes")
local services = require("dbus.service")
local unix_socket_dbus_connection = require("dbus.unix_socket_dbus_connection")

local M = {}

function M.create_dbus_bus(dependencies)
	--: is(dependencies, dbus_bus_constructors.DbusConnectionDependencies)
	--: returns(services.Bus)
	return dbus_bus_over_connection.create_dbus_bus_over_connection({
		dbus_connection = unix_socket_dbus_connection.create_unix_socket_dbus_connection(dependencies), get_program_notes = dbus_notes,
		create_dbus_service = dbus_bus_over_connection.create_dbus_service_over_connection,
		create_dbus_object_proxy = dbus_bus_over_connection.create_dbus_object_proxy_over_connection,
	})
end

return M
