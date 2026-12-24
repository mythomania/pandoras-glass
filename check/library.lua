-- What there is to know of the library functions besides the types that core.lua gives them.
local library = {}

library.tables = { string = true, table = true, math = true, bit = true, coroutine = true }
library.constants = { ["math.huge"] = math.huge, ["math.pi"] = math.pi, _VERSION = _VERSION }
-- What to write instead of those that are refused.
library.instead = {
	pcall = "attempt(f)", xpcall = "attempt(f)", select = "a list", unpack = "a list", rawget = "m[k]",
	rawset = "m[k] = v", rawequal = "==", getmetatable = "a field that says what it is", ["table.foreach"] = "for",
	["table.foreachi"] = "for", ["table.getn"] = "#", ["table.maxn"] = "#", coroutine = "a callback",
}
for _, name in ipairs({ "create", "isyieldable", "resume", "running", "status", "wrap", "yield" }) do
	library.instead["coroutine." .. name] = "a callback"
end
-- The constant that a library function is, by its number of arguments, when that decides.
library.forms = {
	assert = { [2] = "assert/2" }, ["math.log"] = { [2] = "math.log/2" }, ["bit.tohex"] = { [2] = "bit.tohex/2" },
	["string.byte"] = { [3] = "string.byte/3" }, ["table.insert"] = { [3] = "table.insert/3" },
	["table.sort"] = { [2] = "table.sort/2" },
}
-- When those that may give `nil` do so.
library.nil_if = {
	tonumber = "it is no number", attempt = "it fails", ["string.match"] = "nothing matches",
	["string.find"] = "nothing is found, or there is no such capture", ["string.gmatch"] = "there is no such capture",
	["string.byte"] = "there is no such byte", ["table.remove"] = "the list is empty",
}
-- Those that tell a missing argument from `nil`, by the number of the first argument that has to be there.
library.counts_arguments = { tostring = 1, type = 1, ["string.format"] = 2 }

return library
