-- What the program sees of everything: things at addresses, as web.carried's JSON, and what can be called there. It's the same whether they are in this program or behind HTTP, so whatever is
-- made of this alone can run in a page, too.
--
--   Reach:
--     find(at, told): what is at an address, as it is now
--     call(at, name, given, told): what a function gives. given: what it takes, or nil. Things in it have addresses of their own
--     follow(at, name, hear): each time that something is different there
--     way_of(at, name, given) -> the address of what a function that only reads gives
--     way_beside(at, key) -> the address of another one in the same list, with that key
--     types: of all that can come
--   Found: type: "" for what is only a part of a list
--   Got: value: a text if it's one, of any bytes. holds: as web.carried has it
--
--   reach.here(reached, types) -> a Reach in this program. reached: web.reaching's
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

local WRONG = "It said something that can't be read."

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
