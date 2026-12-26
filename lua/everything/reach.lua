-- The program's access to things: addresses, web.carried's JSON for what is there, and calls. It's the same for things in this process and behind HTTP, so code that only uses this can also run in a web page.
--
--   Reach:
--     find(at, told): the current thing at an address
--     call(at, name, given, told): calls a function. given: its parameter, or nil. Things in the result have their own addresses
--     follow(at, name, hear): subscribes to a function that reports changes
--     way_of(at, name, given) -> the address of the result of a function that only reads
--     way_beside(at, key) -> the address of another entry in the same list
--     types: all types that can occur
--   Found: type: "" for a part of a list
--   Got: value: JSON, or a string of any bytes. holds: as in web.carried
--
--   reach.here(reached, types) -> a Reach for things in this process. reached: web.reaching's
local carried = require("web.carried")
local described = require("web.described")
local json = require("web.json")
local reaching = require("web.reaching")
local results = require("results")

local M = {}

--: local Json = json.Json
--: Found = { at = String, type = String, value = Json, holds = carried.Holds }
--: Got = { value = Json, holds = carried.Holds }
--: Reach = { find = Function({ String, results.Told(Found) }, { results.Running }), call = Function({ String, String, Optional(Json), results.Told(Got) }, { results.Running }), follow = Function({ String, String, Function({ carried.Followed }, {}) }, { results.Running }), way_of = Function({ String, String, Optional(Json) }, { String }), way_beside = Function({ String, String }, { String }), types = described.Types }

local WRONG = "The response can't be read."

function M.here(reached, types)
	--: is(reached, reaching.Reached)
	--: is(types, described.Types)
	return { types = types, way_of = function(at, name, given) return reached:way_of(at, name, given) end,
		way_beside = function(at, key) return reached:way_beside(at, key) end,
		find = function(at, told)
			return reached:find(at, function(found)
				if found.is ~= "done" then return told(found) end
				local entry = found.value
				local value = json.read_any(entry.text)
				if value == nil then return told(results.failed(WRONG)) end
				local there = { at = entry.at, type = entry.type, value = value, holds = entry.holds } --: is(there, Found)
				told(results.done(there))
			end)
		end,
		call = function(at, name, given, told)
			return reached:call(at, name, given, function(result)
				if result.is == "bytes" then
					local got = { value = result.bytes, holds = result.holds } --: is(got, Got)
					return told(results.done(got))
				end
				if result.is ~= "done" then return told(result) end
				local value = json.read_any(result.value)
				if value == nil then return told(results.failed(WRONG)) end
				local got = { value = value, holds = result.holds } --: is(got, Got)
				told(results.done(got))
			end)
		end,
		follow = function(at, name, hear) return reached:follow(at, name, hear) end }
end
--: is_function(M.here, { reaching.Reached, described.Types }, { Reach })

return M
