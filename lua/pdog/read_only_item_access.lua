-- Functions that find items by their addresses and do nothing else with them, for code that may only read.
--: local described = require("web.type_descriptions")
--: local reaching = require("pdog.resource_client")
local results = require("results")
local thing = require("pdog.resource")
local values = require("web.json_validation")

local M = {}

-- find_resource_at_address(address, on_found(resource, why)). find_entry_in_folder(folder_address, name, on_found): nil and "" if nothing has that name.
--: ReadOnlyItemAccess = {
--:   find_resource_at_address = Function({ String, Function({ Optional(thing.Resource), String }, {}) }, {}),
--:   find_entry_in_folder = Function({ String, String, Function({ Optional(thing.Resource), String }, {}) }, {}),
--:   find_child_item_address = Function({ String, String }, { String }),
--:   find_containing_folder_address = Function({ String }, { Optional(String) }),
--: }
--: is_data_type(ReadOnlyItemAccess)

function M.create_read_only_item_access(resource_client, type_descriptions)
	--: is(resource_client, reaching.ResourceClient); is(type_descriptions, described.TypeDescriptions)
	--: returns(ReadOnlyItemAccess)
	local function find_resource_at_address(address, on_found)
		--: is(address, String); is(on_found, Function({ Optional(thing.Resource), String }, {}))
		--: returns()
		resource_client.find_resource(address, function(found)
			if found.discriminator ~= "done" then return on_found(nil, results.error_message_from_result(found)) end
			local resource = thing.read(type_descriptions, found.value.type_name, found.value.value)
			if not resource then return on_found(nil, "This type of item isn't supported.") end
			resource.address, resource.versioned_address = thing.strip_version(address), found.value.address
			on_found(resource, "")
		end)
	end
	local function find_child_item_address(folder_address, name)
		--: is(folder_address, String); is(name, String)
		--: returns(String)
		return thing.in_folder(resource_client, thing.strip_version(folder_address), name)
	end
	return {
		find_resource_at_address = find_resource_at_address,
		find_entry_in_folder = function(folder_address, name, on_found)
			resource_client.call(folder_address, "find_entry_by_name", name, function(result)
				if result.discriminator ~= "done" then return on_found(nil, results.error_message_from_result(result)) end
				if values.is_null_or_missing(result.value.value) then return on_found(nil, "") end
				find_resource_at_address(find_child_item_address(folder_address, name), on_found)
			end)
		end,
		find_child_item_address = find_child_item_address,
		find_containing_folder_address = function(address)
			local folder_address = thing.split_entry_address(thing.strip_version(address))
			return folder_address
		end,
	}
end

return M
