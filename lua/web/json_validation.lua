-- Checks the types of parsed JSON from untrusted sources. The code that lua/annotated_lua/javascript/handed.lua and
-- lua/web/codecs_from_annotations generate uses it. The expect_ and reject_ functions raise an error if the value isn't as expected.
-- In a page, page/web/json_validation.js replaces this file.
local json = require("web.json")

local M = {}

--: local Json = json.Json

-- Raises an error that says what was expected.
function M.reject(expected_description)
	--: is(expected_description, String)
	error("not what was expected: " .. expected_description, 0)
end
local reject = M.reject

-- An argument that is nil is sent as null, so it counts too.
function M.expect_argument_count(arguments, expected_count)
	--: is(arguments, List(Json))
	--: is(expected_count, Number)
	--: returns()
	if #arguments ~= expected_count then error("not as many arguments as it takes", 0) end
end

function M.expect_text(value)
	--: is(value, Optional(Json))
	--: returns(String)
	if type(value) ~= "string" then return reject("a text") end
	return value
end

function M.expect_number(value)
	--: is(value, Optional(Json))
	--: returns(Number)
	if type(value) ~= "number" then return reject("a number") end
	return value
end

function M.expect_boolean(value)
	--: is(value, Optional(Json))
	--: returns(Boolean)
	if type(value) ~= "boolean" then return reject("true or false") end
	return value
end

function M.is_null_or_missing(value)
	--: is(value, Optional(Json))
	--: returns(Boolean)
	return value == nil or type(value) == "table" and value.discriminator == "null"
end

function M.is_list(value)
	--: is(value, Optional(Json))
	--: returns(Boolean)
	return type(value) == "table" and value.discriminator == "list"
end

-- Returns the items of a list. Null items are kept as { discriminator = "null" }, because nil would end a Lua list.
function M.expect_items(value)
	--: is(value, Optional(Json))
	--: returns(List(Json))
	if type(value) == "table" and value.discriminator == "list" then return value.items end
	return reject("a list")
end

function M.expect_fields(value)
	--: is(value, Optional(Json))
	--: returns(Map(String, Json))
	if type(value) == "table" and value.discriminator == "object" then return value.fields end
	return reject("a record")
end

-- Raises an error if there is a field that isn't in allowed_names.
function M.reject_unknown_fields(fields, allowed_names)
	--: is(fields, Map(String, Json))
	--: is(allowed_names, Map(String, Boolean))
	--: returns()
	for name in pairs(fields) do
		if not allowed_names[name] then error("a field too many", 0) end
	end
end

return M
