-- Shows a link that is a file of its own (.url): the address.
local changes = require("object_store.change_tracking")
local origins = require("pdog.download_origin")
local results = require("results")
local way = require("pdog.viewer")

local function is_named(name)
	--: is(name, String)
	--: returns(Boolean)
	return name:lower():find("%.url$") ~= nil
end

return function()
	local own = { id = "link", supported_type_name = "files.file.File", open = function(around, told)
		if not is_named(around.resource.name) then return told(nil) end
		around.begins(function(begins)
			--: is(begins, results.Result(String))
			local found, noted = begins.discriminator == "done" and origins.link_in(begins.value) or nil, changes.create_change_log()
			if not found then return told(nil) end
			local address = found
			told({ page = function()
				noted:record_read("address")
				return { title = around.resource.name, style_sheet = around.get_theme("unknown", around.resource).unknown, header_elements = {}, main_element = { discriminator = "text", key = "address", text = address } }
			end, size = function() return 420, 72 end, close = way.call_immediately, serialize_state = function() return nil end, actions = way.no_actions, check_for_changes = function()
				around.read_again(function(result)
					--: is(result, results.Result(String))
					local now = result.discriminator == "done" and origins.link_in(result.value) or nil
					if now and now ~= address then
						address = now
						noted:record_change("address")
					end
				end)
			end, is_paper = true })
		end)
	end, create_thumbnail = function(begins, _, _, told, of)
		local address = is_named(of.name) and origins.link_in(begins) or nil
		told(address and { text = address } or nil)
	end } --: is(own, way.Viewer)
	return own
end
