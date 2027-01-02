-- The program's access to things: addresses, web.codec's JSON for what is there, and calls. It's the same for things in this process and behind HTTP, so code that only uses this can also run in a web page.
--
--   Reach:
--     find(at, told): the current thing at an address
--     call(at, name, given, told): calls a function. given: its parameter, or nil. Things in the result have their own addresses
--     follow(at, name, hear): subscribes to a function that reports changes
--     way_of(at, name, given) -> the address of the result of a function that only reads
--     way_beside(at, key) -> the address of another entry in the same list
--     types: all types that can occur
--   Found: type: "" for a part of a list
--   Got: value: JSON, or a string of any bytes. holds: as in web.codec
--
--   reach.here(reached, types) -> a Reach for things in this process. reached: web.resource_server's
local carried = require("web.codec")
local described = require("web.type_descriptions")
local json = require("web.json")
local reaching = require("web.resource_server")
local results = require("results")

local M = {}

--: local Json = json.Json
--: Found = { address = String, type_name = String, value = Json, sensitivity = carried.Sensitivity }
--: Got = { value = Json, sensitivity = carried.Sensitivity }
local ResourceClient = {} --: is_interface(ResourceClient)
function ResourceClient.find_resource(resource_address, on_resource_found)
	--: is(resource_address, String); is(on_resource_found, results.ResultCallback(Found))
	--: returns(results.Operation)
end
function ResourceClient.call(resource_address, function_name, function_argument, on_call_result)
	--: is(resource_address, String); is(function_name, String); is(function_argument, Optional(Json)); is(on_call_result, results.ResultCallback(Got))
	--: returns(results.Operation)
end
function ResourceClient.follow(resource_address, event_name, on_subscription_event)
	--: is(resource_address, String); is(event_name, String); is(on_subscription_event, Function({ carried.EncodedSubscriptionEvent }, {}))
	--: returns(results.Operation)
end
function ResourceClient.create_read_result_address(resource_address, function_name, function_argument)
	--: is(resource_address, String); is(function_name, String); is(function_argument, Optional(Json))
	--: returns(String)
end
function ResourceClient.create_sibling_address(resource_address, sibling_key)
	--: is(resource_address, String); is(sibling_key, String)
	--: returns(String)
end
ResourceClient.types = {} --: is_interface_field(ResourceClient.types, described.TypeDescriptions)

local WRONG = "Invalid response."

function M.create_local_client(reached, types)
	--: is(reached, reaching.ResourceServer)
	--: is(types, described.TypeDescriptions)
	--: returns(ResourceClient)
	return { types = types, create_read_result_address = function(at, name, given) return reached:create_read_result_address(at, name, given) end,
		create_sibling_address = function(at, key) return reached:create_sibling_address(at, key) end,
		find_resource = function(at, told)
			return reached:reload_object(at, function(found)
				if found.discriminator ~= "done" then return told(found) end
				local entry = found.value
				local value = json.parse_surrogateescape(json.serialize_surrogateescape(entry.object_json_value))
				if value == nil then return told(results.failed(WRONG)) end
				local there = { address = entry.address, type_name = entry.type_name, value = value, sensitivity = entry.sensitivity } --: is(there, Found)
				told(results.success(there))
			end)
		end,
		call = function(at, name, given, told)
			return reached:call(at, name, given, function(result)
				if result.discriminator == "bytes" then
					local got = { value = result.bytes, sensitivity = result.sensitivity } --: is(got, Got)
					return told(results.success(got))
				end
				if result.discriminator ~= "done" then return told(result) end
				local value = json.parse_surrogateescape(result.value)
				if value == nil then return told(results.failed(WRONG)) end
				local got = { value = value, sensitivity = result.sensitivity } --: is(got, Got)
				told(results.success(got))
			end)
		end,
		follow = function(at, name, hear) return reached:subscribe_to_events(at, name, hear) end }
end

M.ResourceClient = ResourceClient
return M
