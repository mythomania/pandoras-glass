-- For things that no other Way supports: shows the name, so that they can still be moved, copied and dragged to other programs.
local way = require("pdog.viewer")

return function()
	local own = { id = "unknown", supported_type_name = "files.file.File", open = function(around, told)
		told({ page = function()
			return { title = around.resource.name, style_sheet = around.get_theme("unknown", around.resource).unknown, header_elements = {}, main_element = { discriminator = "text", key = "name", text = around.resource.name } }
		end, size = function() return 260, 72 end, close = way.call_immediately, serialize_state = function() return nil end, actions = way.no_actions, check_for_changes = way.do_nothing, is_paper = true })
	end } --: is(own, way.Viewer)
	return own
end
