-- The properties of a thing that a person can set, change and remove (search.property): any name with any value. What kind of thing it is, and where the properties are kept, is
-- the implementation's: with the thing itself, as the extended attributes of a file on a disk are, or beside it, as search.stored_editable_properties keeps them.
--
--   Settable:
--     list(told): those that are set now
--     set(property, told): replaces all of that name. add_another(property, told): keeps them; done if it's there already, and fails where a name can only be there once
--     remove(property, told): exactly this one; done if it isn't there
--     All three fail for a property that can't be kept there, and then nothing is written.
--   settable.either(own, kept) -> a Settable of a thing whose own storage can't keep everything: what `own` refuses, or can't be asked for, `kept` has. Listed are those of both
local property = require("search.property")
local results = require("results")

local M = {}

--: local Operation = results.Operation
--: local NoValue = results.NoValue
--: local ListProperties = results.ReadOnly(Function({ results.ResultCallback(List(property.Property)) }, { Operation }))
--: ChangeProperty = Function({ property.Property, results.ResultCallback(NoValue) }, { Operation })
--: EditableProperties = {
--:   list = ListProperties,
--:   set = ChangeProperty,
--:   add_another = ChangeProperty,
--:   remove = ChangeProperty,
--: }

local function is_same(this_property, other_property)
	--: is(this_property, property.Property); is(other_property, property.Property)
	--: returns(Boolean)
	if this_property.name ~= other_property.name then return false end
	if this_property.discriminator == "text" then return other_property.discriminator == "text" and this_property.text == other_property.text
	elseif this_property.discriminator == "number" then return other_property.discriminator == "number" and this_property.number == other_property.number
	elseif this_property.discriminator == "time" then return other_property.discriminator == "time" and this_property.unix_seconds == other_property.unix_seconds
	else return other_property.discriminator == "yes or no" and this_property.is_true == other_property.is_true end
end
M.is_same = is_same

function M.combine_with_fallback(primary, fallback)
	--: is(primary, EditableProperties); is(fallback, EditableProperties)
	--: returns(EditableProperties)
	local function list(callback)
		--: is(callback, results.ResultCallback(List(property.Property)))
		local operation = { cancel = function() end } --: is(operation, Operation)
		operation = primary.list(function(primary_result)
			operation = fallback.list(function(fallback_result)
				if fallback_result.discriminator ~= "done" then return callback(fallback_result) end
				local properties = {} --: is(properties, List(property.Property))
				for _, primary_property in ipairs(primary_result.discriminator == "done" and primary_result.value or {}) do properties[#properties + 1] = primary_property end
				for _, fallback_property in ipairs(fallback_result.value) do
					local is_present = false
					for _, present_property in ipairs(properties) do is_present = is_present or is_same(fallback_property, present_property) end
					if not is_present then properties[#properties + 1] = fallback_property end
				end
				callback(results.success(properties))
			end)
		end)
		return { cancel = function() operation.cancel() end }
	end
	--: is(list, ListProperties)
	-- What `kept` has under the name goes when the thing itself takes a new value for it, so that the name has the one value that was set.
	local function set(this_property, callback)
		--: is(this_property, property.Property); is(callback, results.ResultCallback(NoValue))
		local operation = { cancel = function() end } --: is(operation, Operation)
		operation = primary.set(this_property, function(result)
			if result.discriminator == "stopped" then return callback(result) end
			if result.discriminator ~= "done" then
				operation = fallback.set(this_property, callback)
				return
			end
			operation = fallback.list(function(list_result)
				local obsolete_properties = {} --: is(obsolete_properties, List(property.Property))
				for _, fallback_property in ipairs(list_result.discriminator == "done" and list_result.value or {}) do if fallback_property.name == this_property.name then obsolete_properties[#obsolete_properties + 1] = fallback_property end end
				local function remove_next(index)
					--: is(index, Number)
					--: returns()
					local obsolete_property = obsolete_properties[index]
					if not obsolete_property then return callback(results.success_without_value) end
					operation = fallback.remove(obsolete_property, function() remove_next(index + 1) end)
				end
				remove_next(1)
			end)
		end)
		return { cancel = function() operation.cancel() end }
	end
	--: is(set, ChangeProperty)
	local function add_another(this_property, callback)
		--: is(this_property, property.Property); is(callback, results.ResultCallback(NoValue))
		local operation = { cancel = function() end } --: is(operation, Operation)
		operation = primary.add_another(this_property, function(result)
			if result.discriminator == "done" or result.discriminator == "stopped" then return callback(result) end
			operation = fallback.add_another(this_property, callback)
		end)
		return { cancel = function() operation.cancel() end }
	end
	--: is(add_another, ChangeProperty)
	local function remove(this_property, callback)
		--: is(this_property, property.Property); is(callback, results.ResultCallback(NoValue))
		local operation = { cancel = function() end } --: is(operation, Operation)
		operation = fallback.remove(this_property, function(result)
			if result.discriminator ~= "done" then return callback(result) end
			-- Only what the thing has itself is removed from it: one that can't be written to would fail for a property that it never had.
			operation = primary.list(function(list_result)
				local is_present = false
				for _, primary_property in ipairs(list_result.discriminator == "done" and list_result.value or {}) do is_present = is_present or is_same(primary_property, this_property) end
				if not is_present then return callback(results.success_without_value) end
				operation = primary.remove(this_property, callback)
			end)
		end)
		return { cancel = function() operation.cancel() end }
	end
	--: is(remove, ChangeProperty)
	local combined = { list = list, set = set, add_another = add_another, remove = remove } --: is(combined, EditableProperties)
	return combined
end

return M
