-- What the build's code for the things of a program (web.page_connection's Things) reads arguments with. They come from strangers, so
-- each of these gives an error if the value isn't what it says. json.text and json.number write.
local json = require("web.json")

local M = {}

--: local Json = json.Json

function M.wrong(what)
	--: is(what, String)
	error("not what was expected: " .. what, 0)
end
local wrong = M.wrong

-- That there are exactly n arguments; one that is nil comes as null.
function M.count(arguments, n)
	--: is(arguments, List(Json))
	--: is(n, Number)
	if #arguments ~= n then error("not as many arguments as it takes", 0) end
end

function M.text(value)
	--: is(value, Optional(Json))
	--: returns(String)
	if type(value) ~= "string" then return wrong("a text") end
	return value
end

function M.number(value)
	--: is(value, Optional(Json))
	--: returns(Number)
	if type(value) ~= "number" then return wrong("a number") end
	return value
end

function M.boolean(value)
	--: is(value, Optional(Json))
	--: returns(Boolean)
	if type(value) ~= "boolean" then return wrong("true or false") end
	return value
end

-- Whether it's missing or null.
function M.is_nil(value)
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
function M.items(value)
	--: is(value, Optional(Json))
	--: returns(List(Json))
	if type(value) == "table" and value.discriminator == "list" then return value.items end
	return wrong("a list")
end

function M.fields(value)
	--: is(value, Optional(Json))
	--: returns(Map(String, Json))
	if type(value) == "table" and value.discriminator == "object" then return value.fields end
	return wrong("a record")
end

-- That there's no field that names doesn't have.
function M.reject_unknown_fields(fields, names)
	--: is(fields, Map(String, Json))
	--: is(names, Map(String, Boolean))
	for name in pairs(fields) do
		if not names[name] then error("a field too many", 0) end
	end
end

return M
