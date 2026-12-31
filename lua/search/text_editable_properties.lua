-- Editable properties (search.editable_properties) with declared types (search.property_type) for storage that only holds one text for each
-- name, such as the extended attributes of a file. Values are written as property_type.text_from_property does, and lists as one text with
-- commas between the values.
-- Values are read with the type that is declared now. A text that doesn't have this type is returned as a text.
local property = require("search.property")
local property_type = require("search.property_type")
local results = require("results")
local editable_properties = require("search.editable_properties")

--: local Operation = results.Operation
--: local NoValue = results.NoValue
--: local Property = property.Property

local TAG = property.names.tag

-- text_properties: The storage. find_property_type(name): Returns the declared type, or nil.
return function(text_properties, find_property_type)
	--: is(text_properties, editable_properties.EditableProperties); is(find_property_type, Function({ String }, { Optional(property_type.PropertyType) }))
	--: returns(editable_properties.EditableProperties)
	local function parse_property(stored_property)
		--: is(stored_property, Property)
		--: returns(List(Property))
		local declared_type = stored_property.name ~= TAG and find_property_type(stored_property.name) or nil
		if not declared_type or stored_property.discriminator ~= "text" then return { stored_property } end
		return property_type.properties_from_stored_text(declared_type, stored_property.name, stored_property.text)
	end
	local function contains_property(properties, this_property)
		--: is(properties, List(Property)); is(this_property, Property)
		--: returns(Boolean)
		for _, listed_property in ipairs(properties) do if editable_properties.is_same_property(listed_property, this_property) then return true end end
		return false
	end
	local function create_change(operation_name)
		--: is(operation_name, String)
		--: returns(editable_properties.ChangeProperty)
		local function change(this_property, callback)
			--: is(this_property, Property); is(callback, results.ResultCallback(NoValue))
			local name = this_property.name
			local declared_type = name ~= TAG and find_property_type(name) or nil
			local is_list = declared_type ~= nil and declared_type.is_list
			if this_property.discriminator == "text" and not is_list then
				if operation_name == "set" then return text_properties.set_property(this_property, callback) elseif operation_name == "remove" then return text_properties.remove_property(this_property, callback) else return text_properties.add_another_property(this_property, callback) end
			end
			local text = property_type.stored_text_from_property(this_property)
			if operation_name == "set" then return text_properties.set_property({ discriminator = "text", name = name, text = text }, callback) end
			local operation = { cancel = function() end } --: is(operation, Operation)
			operation = text_properties.list_properties(function(list_result)
				if list_result.discriminator ~= "done" then return callback(list_result) end
				local stored_text = nil --: is(stored_text, Optional(property.TextProperty))
				for _, listed_property in ipairs(list_result.value) do if listed_property.discriminator == "text" then if listed_property.name == name and listed_property.text ~= "" then stored_text = listed_property end else continue end end
				local current_properties = stored_text and parse_property(stored_text) or {}
				if operation_name == "add another" then
					if contains_property(current_properties, this_property) then return callback(results.success_without_value) end
					local existing_text = stored_text and is_list and stored_text.text .. ", " or ""
					operation = (existing_text ~= "" and text_properties.set_property or text_properties.add_another_property)({ discriminator = "text", name = name, text = existing_text .. text }, callback)
					return
				end
				if not stored_text or not contains_property(current_properties, this_property) then return callback(results.success_without_value) end
				local remaining_texts = {} --: is(remaining_texts, List(String))
				for _, current_property in ipairs(current_properties) do if not editable_properties.is_same_property(current_property, this_property) then remaining_texts[#remaining_texts + 1] = property_type.stored_text_from_property(current_property) end end
				if #remaining_texts == 0 then operation = text_properties.remove_property(stored_text, callback) else operation = text_properties.set_property({ discriminator = "text", name = name, text = table.concat(remaining_texts, ", ") }, callback) end
			end)
			return { cancel = function() operation.cancel() end }
		end
		--: is(change, editable_properties.ChangeProperty)
		return change
	end
	local editable = { list_properties = function(callback)
		return text_properties.list_properties(function(list_result)
			if list_result.discriminator ~= "done" then return callback(list_result) end
			local properties = {} --: is(properties, List(Property))
			for _, listed_property in ipairs(list_result.value) do for _, parsed_property in ipairs(parse_property(listed_property)) do properties[#properties + 1] = parsed_property end end
			callback(results.success(properties))
		end)
	end, set_property = create_change("set"), add_another_property = create_change("add another"), remove_property = create_change("remove") } --: is(editable, editable_properties.EditableProperties)
	return editable
end
