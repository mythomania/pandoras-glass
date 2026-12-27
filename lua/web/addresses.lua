-- The addresses of what a thing gives, as web.reaching resolves them. The hash of a thing (after "#") isn't in the address of what is in it.
--
--   addresses.way_of(at, name, given) -> of what this function of the thing there gives; it has to be one that reads. given: what it takes, or nil
--   addresses.beside(at, key) -> of another one in the same list
local json = require("web.json")
local percent = require("web.percent")

local M = {}

--: local Json = json.Json

local function without_hash(at)
	--: is(at, String)
	return at:match("^([^#]+)") or ""
end

function M.way_of(at, name, given)
	--: is(at, String); is(name, String); is(given, Optional(Json))
	return without_hash(at) .. (name == "list_more" and "" or "/" .. name .. (given ~= nil and "=" .. percent.key(json.write_any(given)) or ""))
end
--: is_function(M.way_of, { String, String, Optional(Json) }, { String })

function M.beside(at, key)
	--: is(at, String); is(key, String)
	return (without_hash(at):match("^(.*/)") or "") .. percent.key(key)
end
--: is_function(M.beside, { String, String }, { String })

return M
