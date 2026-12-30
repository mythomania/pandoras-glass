-- The addresses of what a thing gives, as web.resource_server resolves them. The hash of a thing (after "#") isn't in the address of what is in it.
--
--   addresses.way_of(at, name, given) -> of what this function of the thing there gives; it has to be one that reads. given: what it takes, or nil
--   addresses.beside(at, key) -> of another one in the same list
local json = require("web.json")
local percent_encoding = require("web.percent_encoding")

local M = {}

--: local Json = json.Json

local function without_hash(address)
	--: is(address, String)
	--: returns(String)
	return address:match("^([^#]+)") or ""
end

function M.create_call_address(address, method_name, argument)
	--: is(address, String); is(method_name, String); is(argument, Optional(Json))
	--: returns(String)
	return without_hash(address) .. (method_name == "list_more" and "" or "/" .. method_name .. (argument ~= nil and "=" .. percent_encoding.encode_key(json.serialize_surrogateescape(argument)) or ""))
end

function M.create_sibling_address(address, key)
	--: is(address, String); is(key, String)
	--: returns(String)
	return (without_hash(address):match("^(.*/)") or "") .. percent_encoding.encode_key(key)
end

return M
