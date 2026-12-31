-- The types that the user declared for the names of properties (search.property_type), kept in an object store (object_store.store). Each
-- declaration is a separate object, so the store has every earlier type of a name (docs/store.md).
-- Declaring a type doesn't change existing values: a value that doesn't have the type stays a text.
local property_type = require("search.property_type")
local object_store = require("object_store.store")

--: PropertyTypeStoreOptions = {
--:   store = object_store.Store,
--: }
-- find_property_type(name), find_property_type_text(name): Return the declared type, or nil if there is none and the values are texts.
-- list_names_with_type(): Returns the names sorted.
-- declare_property_type(name, type_text, callback): type_text is in the syntax of property_type.parse, or nil to remove the declaration.
-- Calls back with nil once it's saved, or with an error message.
--: PropertyTypeStore = {
--:   find_property_type = Function({ String }, { Optional(property_type.PropertyType) }),
--:   find_property_type_text = Function({ String }, { Optional(String) }),
--:   list_names_with_type = Function({}, { List(String) }),
--:   declare_property_type = Function({ String, Optional(String), Function({ Optional(String) }, {}) }, {}),
--: }

local OBJECT_TYPE, NAMES_OBJECT_NAME = "property kind", "property kinds"

return function(options)
	--: is(options, PropertyTypeStoreOptions)
	--: returns(PropertyTypeStore)
	local store = options.store
	-- Contains all declared names, each on its own line, so that listing them doesn't need a search in the store.
	local names_object = store.get_named_object(NAMES_OBJECT_NAME)
	local objects_by_name, types_by_text = {}, {} --: is(objects_by_name, Map(String, object_store.StoredObject)); is(types_by_text, Map(String, property_type.PropertyType))
	local function get_object(name)
		--: is(name, String)
		--: returns(object_store.StoredObject)
		local stored_object = objects_by_name[name] or store.get_named_object(OBJECT_TYPE .. "\0" .. name)
		objects_by_name[name] = stored_object
		return stored_object
	end
	local function find_type_text(name)
		--: is(name, String)
		--: returns(Optional(String))
		local text = get_object(name).text("type")
		return text ~= "" and text or nil
	end
	local function list_names()
		--: returns(List(String))
		local declared_names = {} --: is(declared_names, List(String))
		for name in (names_object.text("names") or ""):gmatch("[^\n]+") do if find_type_text(name) then declared_names[#declared_names + 1] = name end end
		table.sort(declared_names)
		return declared_names
	end
	local type_store = { find_property_type = function(name)
		local text = find_type_text(name)
		if not text then return nil end
		local declared_type = types_by_text[text] or property_type.parse(text)
		if declared_type then types_by_text[text] = declared_type end
		return declared_type
	end, find_property_type_text = find_type_text, list_names_with_type = list_names, declare_property_type = function(name, text, callback)
		if name == "" or name:find("\n", 1, true) then return callback("a property's name is one line") end
		local declared_type, error_message = nil, nil --: is(declared_type, Optional(property_type.PropertyType)); is(error_message, Optional(String))
		if text then declared_type, error_message = property_type.parse(text) end
		if text and not declared_type then return callback(error_message or "not a type") end
		local type_text = declared_type and property_type.serialize(declared_type) or nil
		local declared_names, is_present = list_names(), false
		for _, declared_name in ipairs(declared_names) do is_present = is_present or declared_name == name end
		if type_text and not is_present then declared_names[#declared_names + 1] = name end
		local stored_object = get_object(name)
		if not store.change({ type_text and "Declare the kind of a property" or "Remove the kind of a property" }, function()
			stored_object.set("kind", OBJECT_TYPE)
			stored_object.set("about", name)
			stored_object.set("type", type_text)
			names_object.set("names", table.concat(declared_names, "\n"))
		end, function(change_error_message) callback(change_error_message) end) then callback(nil) end
	end } --: is(type_store, PropertyTypeStore)
	return type_store
end
