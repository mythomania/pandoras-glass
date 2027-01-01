-- Reads all objects of a program on D-Bus that implements org.freedesktop.DBus.ObjectManager.
--
-- The functions for properties return nil if the property is missing or has another type.
local results_from_bus_calls = require("services.results_from_bus_calls")
local mirrored_objects = require("dbus.mirrored_objects")
local results = require("results")
local bus_service = require("dbus.service")
local variant_values = require("dbus.variant_values")

local M = {}

--: InterfaceProperties = Map(String, variant_values.Variant)
-- By object path, then by interface.
--: ManagedObjects = Map(String, Map(String, InterfaceProperties))
--: ObjectWithInterface = { path = String, interface_properties = InterfaceProperties, properties_by_interface = Map(String, InterfaceProperties) }

M.CALL_OPTIONS = { timeout_ms = results_from_bus_calls.CALL_TIMEOUT_MS } --: is(M.CALL_OPTIONS, bus_service.CallOptions)

-- object: The one that implements ObjectManager. Calls on_success once.
function M.get_managed_objects(operation_sequence, object, on_failure, on_success)
	--: is(operation_sequence, results.OperationSequence)
	--: is(object, bus_service.ObjectProxy)
	--: is(on_failure, Function({ results.ErrorResult }, {}))
	--: is(on_success, Function({ ManagedObjects }, {}))
	--: returns()
	results_from_bus_calls.run_call(operation_sequence, false, function(callback)
		local subscription = { stop = function() end }
		local mirror = mirrored_objects.objects(object, M.CALL_OPTIONS, function(objects, problem)
			subscription.stop()
			callback(objects, problem)
		end)
		subscription.stop = mirror.stop
		return mirror.stop
	end, on_failure, on_success)
end

-- Returns a function for the parameter subscribe_to_changes of services.state_subscriptions, which reports every change of the objects.
function M.create_change_subscriber(object)
	--: is(object, bus_service.ObjectProxy)
	--: returns(Function({ Function({}, {}) }, { Function({}, {}) }))
	return function(on_change) return mirrored_objects.objects(object, M.CALL_OPTIONS, function() on_change() end).stop end
end

-- Also returns nil for an empty text, and for the path "/", which stands for no object.
function M.get_text(properties, name)
	--: is(properties, Optional(InterfaceProperties))
	--: is(name, String)
	--: returns(Optional(String))
	local value = properties and variant_values.find_value(properties, name)
	local text = value and (variant_values.as_text(value) or variant_values.as_bytes(value))
	return text ~= "" and text ~= "/" and text or nil
end
function M.get_number(properties, name)
	--: is(properties, Optional(InterfaceProperties))
	--: is(name, String)
	--: returns(Optional(Number))
	local value = properties and variant_values.find_value(properties, name)
	if not value then return nil end
	local integer_text = variant_values.as_whole(value)
	return variant_values.as_number(value) or integer_text and tonumber(integer_text) or nil
end
-- Returns false if the property is missing.
function M.get_boolean(properties, name)
	--: is(properties, Optional(InterfaceProperties))
	--: is(name, String)
	--: returns(Boolean)
	local value = properties and variant_values.find_value(properties, name)
	return value and variant_values.as_flag(value) or false
end
-- Returns an empty list if the property is missing.
function M.get_text_list(properties, name)
	--: is(properties, Optional(InterfaceProperties))
	--: is(name, String)
	--: returns(List(String))
	local value, texts = properties and variant_values.find_value(properties, name), {}
	--: is(texts, List(String))
	for _, item in ipairs(value and variant_values.as_items(value) or {}) do texts[#texts + 1] = variant_values.as_text(item) or variant_values.as_bytes(item) end
	return texts
end

-- Sorted by path.
function M.list_objects_with_interface(objects, interface)
	--: is(objects, ManagedObjects)
	--: is(interface, String)
	--: returns(List(ObjectWithInterface))
	local matching_objects = {} --: is(matching_objects, List(ObjectWithInterface))
	for path, properties_by_interface in pairs(objects) do
		local interface_properties = properties_by_interface[interface]
		if interface_properties then matching_objects[#matching_objects + 1] = { path = path, interface_properties = interface_properties, properties_by_interface = properties_by_interface } end
	end
	table.sort(matching_objects, function(a, b) return a.path < b.path end)
	return matching_objects
end

return M
