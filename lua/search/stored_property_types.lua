-- The kinds that people declared for the names of properties (search.property_type), kept in a store (object_store.store): each as a thing of its own with the type as it's
-- written, so that the store has every earlier declaration of a name (docs/store.md).
--
--   kinds_in_store({ store }) -> Kinds. store: a object_store.store Store
--   Kinds:
--     of(name) -> the Kind that is declared for this name; nil: none, and its values are texts. text_of(name) -> the same as it's written
--     names() -> the names that have one, sorted
--     declare(name, text, ended): from now on. text: a type as search.property_type reads it; nil: the name has none any more. ended(why): nil once it's kept
--   What is set already stays as it is: a value that isn't of a kind declared later is still the text that it was.
local property_type = require("search.property_type")
local object_store = require("object_store.store")

--: PropertyTypeStoreOptions = {
--:   store = object_store.Store,
--: }
--: PropertyTypeStore = {
--:   find_property_type = Function({ String }, { Optional(property_type.PropertyType) }),
--:   find_property_type_text = Function({ String }, { Optional(String) }),
--:   list_names_with_type = Function({}, { List(String) }),
--:   declare_property_type = Function({ String, Optional(String), Function({ Optional(String) }, {}) }, {}),
--: }

local OBJECT_TYPE, NAMES_OBJECT_NAME = "property kind", "property kinds"

return function(options)
	--: is(options, PropertyTypeStoreOptions)
	local store = options.store
	-- The names of all that are declared, with a line break after each: one thing to read instead of a search for each list that is opened.
	local names_object = store.named(NAMES_OBJECT_NAME)
	local objects_by_name, types_by_text = {}, {} --: is(objects_by_name, Map(String, object_store.StoredObject)); is(types_by_text, Map(String, property_type.PropertyType))
	local function get_object(name)
		--: is(name, String)
		--: returns(object_store.StoredObject)
		local stored_object = objects_by_name[name] or store.named(OBJECT_TYPE .. "\0" .. name)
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
