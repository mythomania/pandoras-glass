-- An object that this program offers on a bus: answers what is the same for every one (Introspectable, Properties, Peer), and passes the rest on.
--
--   served_object(interfaces) -> serve(call): for a call to the path of this object
--   ServedInterface: interface_name; served_properties(): all of them, as they are now. None can be set. described_members: the XML of its methods and signals
--     served_methods: by name: each answers or refuses the call
local connections = require("dbus.connection")
local types = require("dbus.signature_types")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local DBUS = "org.freedesktop.DBus."
local ERROR = DBUS .. "Error."
local HEAD = '<!DOCTYPE node PUBLIC "-//freedesktop//DTD D-BUS Object Introspection 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/introspect.dtd">\n'

--: ServedProperty = { served_name = String, served_value = values.Variant }
--: ServedInterface = { interface_name = String, served_properties = Function({}, { List(ServedProperty) }), described_members = String, served_methods = Map(String, connections.Serve) }
--: is_data_type(ServedInterface)

local function write_properties(to, all)
	--: is(to, wire.Writer); is(all, List(ServedProperty))
	--: returns()
	to:array(8, function()
		for _, one in ipairs(all) do
			to:struct()
			to:s(one.served_name)
			values.write_variant(to, one.served_value)
		end
	end)
end

local function served_object(interfaces)
	--: is(interfaces, List(ServedInterface))
	local function named(name)
		--: is(name, String)
		--: returns(Optional(ServedInterface))
		for _, one in ipairs(interfaces) do if one.interface_name == name then return one end end
		return nil
	end
	local function described()
		--: returns(String)
		local out = { HEAD, "<node>" } --: is(out, List(String))
		for _, one in ipairs(interfaces) do
			out[#out + 1] = '<interface name="' .. one.interface_name .. '">' .. one.described_members
			for _, property in ipairs(one.served_properties()) do out[#out + 1] = '<property name="' .. property.served_name .. '" type="' .. property.served_value.signature .. '" access="read"/>' end
			out[#out + 1] = "</interface>"
		end
		out[#out + 1] = "</node>"
		return table.concat(out)
	end
	local function serve(call)
		local interface, member = call.message.interface, call.message.member or ""
		if interface == DBUS .. "Peer" and member == "Ping" then return call.reply("", function() end) end
		if member == "Introspect" and (interface == nil or interface == DBUS .. "Introspectable") then
			local text = described()
			return call.reply("s", function(to) to:s(text) end)
		end
		if interface == DBUS .. "Properties" then
			if member == "Set" then return call.refuse(ERROR .. "PropertyReadOnly", "it can't be set") end
			if member ~= "Get" and member ~= "GetAll" then return call.refuse(ERROR .. "UnknownMethod", "no such method") end
			local one = named(call.body:s())
			if not one then return call.refuse(ERROR .. "UnknownInterface", "no such interface") end
			local all = one.served_properties()
			if member == "GetAll" then return call.reply("a{sv}", function(to) write_properties(to, all) end) end
			local wanted = call.body:s()
			for _, property in ipairs(all) do
				if property.served_name == wanted then return call.reply("v", function(to) values.write_variant(to, property.served_value) end) end
			end
			return call.refuse(ERROR .. "UnknownProperty", "no such property")
		end
		for _, one in ipairs(interfaces) do
			local method = (interface == nil or interface == one.interface_name) and one.served_methods[member]
			if method then return method(call) end
		end
		call.refuse(ERROR .. "UnknownMethod", "no such method")
	end
	--: is(serve, connections.Serve)
	return serve
end

return served_object
