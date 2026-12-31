-- What a page sees of everything (pdog.resource_client), by asking the computer.
--
--   reach.new(side, types) -> a Reach. side: a Side of web.codec for the addresses beside the page. types: web.type_descriptions's, of all that can come
local addresses = require("web.resource_addresses")
local carried = require("web.codec")
local described = require("web.type_descriptions")
local json = require("web.json")
local reaching = require("pdog.resource_client")
local results = require("results")

local M = {}

--: local Json = json.Json

function M.new(side, types)
	--: is(side, carried.Endpoint); is(types, described.TypeDescriptions)
	--: returns(reaching.ResourceClient)
	-- The names of the functions that only read, wherever they are, and of the others.
	local reads, changes = {}, {} --: is(reads, Set(String)); is(changes, Set(String))
	for _, type_ in pairs(types) do
		if type_.discriminator == "record" then
			for _, one in ipairs(type_.functions) do
				if one.side_effects == "reads" then reads[one.name] = true else changes[one.name] = true end
			end
		else end
	end
	return { types = types, find_resource = function(at, told)
		return side.send_request({ address = at, method_name = "", side_effects = "reads", argument_json = nil, types_hash = "" }, function(heard)
			if heard.discriminator ~= "done" then return told(heard) end
			local value = heard.value
			if value == nil then return told(results.failed("Invalid response.")) end
			local own = type(value) == "table" and value.discriminator == "object" and value.fields.at or nil
			told({ discriminator = "done", value = { address = type(own) == "string" and own or at, type_name = heard.type_name or "", value = value, sensitivity = "content" } })
		end)
	end, call = function(at, name, given, told)
		return side.send_request({ address = at, method_name = name, side_effects = reads[name] and not changes[name] and "reads" or "changes", argument_json = given ~= nil and json.serialize_surrogateescape(given) or nil, types_hash = "" }, function(heard)
			if heard.discriminator ~= "done" then return told(heard) end
			local value = heard.value
			local nothing = { discriminator = "null" } --: is(nothing, Json)
			if value == nil then value = nothing end
			told({ discriminator = "done", value = { value = value, sensitivity = "content" } })
		end)
	end, follow = function(at, name, hear)
		local follow = side.subscribe_to_events
		if not follow then
			hear({ discriminator = "interrupted", error_message = "Live updates aren't supported for this." })
			return results.create_operation_sequence().operation
		end
		return follow(at, name, function(heard)
			-- Once the computer can be reached again, "started" says that something could have been missed. Until then, what is here stays.
			if heard.discriminator == "interrupted" then return end
			hear(heard.discriminator == "heard" and { discriminator = "heard", value = json.serialize_surrogateescape(heard.value), sensitivity = "content" } or heard)
		end)
	end, create_read_result_address = addresses.create_read_result_address, create_sibling_address = addresses.create_sibling_address }
end

return M
