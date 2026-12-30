-- What the build's code for the things of a program (web.shared_object_server's Things) reads arguments with. They come from strangers, so
-- each of these gives an error if the value isn't what it says. json.text and json.number write.
local json = require("web.json")

local M = {}

--: local Json = json.Json

function M.reject(expected_description)
	--: is(expected_description, String)
	error("not what was expected: " .. expected_description, 0)
end
local reject = M.reject

-- That there are exactly n arguments; one that is nil comes as null.
function M.expect_count(arguments, expected_count)
	--: is(arguments, List(Json))
	--: is(expected_count, Number)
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

-- Whether it's missing or null.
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

-- Of a list. A null in it is still there, as it would be the end of a list in Lua.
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

-- That there's no field that names doesn't have.
function M.reject_unknown_fields(fields, allowed_names)
	--: is(fields, Map(String, Json))
	--: is(allowed_names, Map(String, Boolean))
	for name in pairs(fields) do
		if not allowed_names[name] then error("a field too many", 0) end
	end
end

return M
