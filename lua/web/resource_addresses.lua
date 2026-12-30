-- Creates addresses that web.resource_server resolves. The fragment ("#" and what follows) of an object's address is dropped: it isn't part
-- of the addresses below it.
local json = require("web.json")
local percent_encoding = require("web.percent_encoding")

local M = {}

--: local Json = json.Json

local function without_hash(address)
	--: is(address, String)
	--: returns(String)
	return address:match("^([^#]+)") or ""
end

-- Returns the address of the result of a method that only reads. list_more has no part of its own in the address.
function M.create_call_address(address, method_name, argument)
	--: is(address, String); is(method_name, String); is(argument, Optional(Json))
	--: returns(String)
	return without_hash(address) .. (method_name == "list_more" and "" or "/" .. method_name .. (argument ~= nil and "=" .. percent_encoding.encode_key(json.serialize_surrogateescape(argument)) or ""))
end

-- Returns the address of the object with this key in the same list.
function M.create_sibling_address(address, key)
	--: is(address, String); is(key, String)
	--: returns(String)
	return (without_hash(address):match("^(.*/)") or "") .. percent_encoding.encode_key(key)
end

return M
