-- For things that no other Way supports: shows the name, so that they can still be moved, copied and dragged to other programs.
local way = require("everything.way")

return function()
	local own = { id = "unknown", shows = "files.file.File", open = function(around, told)
		told({ page = function()
			return { title = around.thing.name, look = around.seen("unknown", around.thing).unknown, top = {}, main = { kind = "text", key = "name", text = around.thing.name } }
		end, size = function() return 260, 72 end, close = way.at_once, out = function() return nil end, actions = way.no_actions, looked = way.nothing, is_paper = true })
	end } --: is(own, way.Way)
	return own
end
