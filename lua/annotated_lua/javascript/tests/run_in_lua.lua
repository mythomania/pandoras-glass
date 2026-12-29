-- run_in_lua.lua <module> <first seed> <last seed> <count>: prints what run(seed, count, line) of a module says for each
-- seed, in LuaJIT.
local outside = ...
local in_lua = require("annotated_lua.javascript.tests.in_lua")

local name = outside.arguments[1]
local first, last, count = tonumber(outside.arguments[2]), tonumber(outside.arguments[3]), tonumber(outside.arguments[4])
local sources = {}
local function read(path)
	if sources[path] == nil then
		local good, source = pcall(outside.read, path)
		sources[path] = good and source
	end
	return sources[path] or nil
end
local run = in_lua(outside, read)(name).run
for seed = first, last do
	run(seed, count, outside.print)
end
return true
