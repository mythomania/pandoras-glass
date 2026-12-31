local support = ...
local editable_properties, results = require("search.editable_properties"), require("results")
local eq = support.eq
local T = {}

local OPERATION = { cancel = function() end }

-- EditableProperties in memory. `errors`: By function name, the ErrorResult that it returns instead of doing something.
local function create_storage(errors, texts)
	local function respond(name, callback, act)
		callback(errors[name] or act())
		return OPERATION
	end
	local function remove(text)
		for i = #texts, 1, -1 do if texts[i] == text then table.remove(texts, i) end end
	end
	return { texts = texts, properties = {
		list_properties = function(callback)
			return respond("list", callback, function()
				local all = {}
				for i, text in ipairs(texts) do all[i] = { discriminator = "text", name = "for", text = text } end
				return results.success(all)
			end)
		end,
		set_property = function(property, callback)
			return respond("set", callback, function()
				for i = #texts, 1, -1 do texts[i] = nil end
				texts[1] = property.text
				return results.success_without_value
			end)
		end,
		add_another_property = function(property, callback)
			return respond("add", callback, function()
				texts[#texts + 1] = property.text
				return results.success_without_value
			end)
		end,
		remove_property = function(property, callback)
			return respond("remove", callback, function()
				remove(property.text)
				return results.success_without_value
			end)
		end } }
end

local function check(primary_errors, fallback_errors, act, expected_result, expected_primary, expected_fallback)
	local primary, fallback = create_storage(primary_errors, { "old" }), create_storage(fallback_errors, { "older" })
	local result = nil
	act(editable_properties.combine_with_fallback(primary.properties, fallback.properties), function(given) result = given end)
	eq(assert(result).discriminator, expected_result)
	eq(table.concat(primary.texts, " "), expected_primary, "primary")
	eq(table.concat(fallback.texts, " "), expected_fallback, "fallback")
	return result
end

local NEW, OLD = { discriminator = "text", name = "for", text = "new" }, { discriminator = "text", name = "for", text = "old" }
local FAILED = results.failed("made up")
local UNCLEAR, NOT_NOW = { discriminator = "unclear", error_message = "made up" }, { discriminator = "not now", error_message = "made up" }

local function set(properties, callback) properties.set_property(NEW, callback) end
local function add(properties, callback) properties.add_another_property(NEW, callback) end
local function remove(properties, callback) properties.remove_property(OLD, callback) end
local function list(properties, callback) properties.list_properties(callback) end

function T.only_a_rejected_property_goes_to_the_fallback()
	check({}, {}, set, "done", "new", "")
	check({ set = FAILED }, {}, set, "done", "old", "new")
	check({ set = UNCLEAR }, {}, set, "unclear", "old", "older")
	check({ set = NOT_NOW }, {}, set, "not now", "old", "older")
	check({ add = FAILED }, {}, add, "done", "old", "older new")
	check({ add = UNCLEAR }, {}, add, "unclear", "old", "older")
end

function T.an_old_value_that_remains_is_reported()
	check({}, { remove = FAILED }, set, "failed", "new", "older")
	check({}, { list = NOT_NOW }, set, "not now", "new", "older")
end

function T.properties_that_cannot_be_listed_now_are_not_missing()
	eq(#check({}, {}, list, "done", "old", "older").value, 2)
	eq(#check({ list = FAILED }, {}, list, "done", "old", "older").value, 1)
	check({ list = NOT_NOW }, {}, list, "not now", "old", "older")
	check({ list = NOT_NOW }, {}, remove, "not now", "old", "older")
	check({}, {}, remove, "done", "", "older")
end

return T
