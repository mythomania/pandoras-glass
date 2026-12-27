-- What a page sees of everything (everything.reach), by asking the computer.
--
--   reach.new(side, types) -> a Reach. side: a Side of web.carried for the addresses beside the page. types: web.described's, of all that can come
local addresses = require("web.addresses")
local carried = require("web.carried")
local described = require("web.described")
local json = require("web.json")
local reaching = require("everything.reach")
local results = require("results")

local M = {}

--: local Json = json.Json

function M.new(side, types)
	--: is(side, carried.Side); is(types, described.Types)
	-- The names of the functions that only read, wherever they are, and of the others.
	local reads, changes = {}, {} --: is(reads, Set(String)); is(changes, Set(String))
	for _, type_ in pairs(types) do
		if type_.is == "record" then
			for _, one in ipairs(type_.functions) do
				if one.does == "reads" then reads[one.name] = true else changes[one.name] = true end
			end
		else end
	end
	return { types = types, find = function(at, told)
		return side.ask({ at = at, name = "", does = "reads", given = nil, version = "" }, function(heard)
			if heard.is ~= "done" then return told(heard) end
			local value = heard.value
			if value == nil then return told(results.failed("The response can't be read.")) end
			local own = type(value) == "table" and value.is == "object" and value.fields.at or nil
			told({ is = "done", value = { at = type(own) == "string" and own or at, type = heard.type or "", value = value, holds = "content" } })
		end)
	end, call = function(at, name, given, told)
		return side.ask({ at = at, name = name, does = reads[name] and not changes[name] and "reads" or "changes", given = given ~= nil and json.write_any(given) or nil, version = "" }, function(heard)
			if heard.is ~= "done" then return told(heard) end
			local value = heard.value
			local nothing = { is = "null" } --: is(nothing, Json)
			if value == nil then value = nothing end
			told({ is = "done", value = { value = value, holds = "content" } })
		end)
	end, follow = function(at, name, hear)
		local follow = side.follow
		if not follow then
			hear({ is = "interrupted", why = "Live updates aren't supported for this." })
			return results.steps().running
		end
		return follow(at, name, function(heard)
			-- Once the computer can be reached again, "started" says that something could have been missed. Until then, what is here stays.
			if heard.is == "interrupted" then return end
			hear(heard.is == "heard" and { is = "heard", value = json.write_any(heard.value), holds = "content" } or heard)
		end)
	end, way_of = addresses.way_of, way_beside = addresses.beside }
end
--: is_function(M.new, { carried.Side, described.Types }, { reaching.Reach })

return M
