-- What nobody has a Way for: it's there, and what it's called, so that it can be taken, put somewhere and given to another program.
local looks = require("ui.looks")
local way = require("everything.way")

return function(look)
	--: is(look, looks.Sheet)
	local own = { id = "unknown", shows = "files.file.File", open = function(around, told)
		told({ page = function()
			return { title = around.thing.name, look = look, top = {}, main = { kind = "text", key = "name", text = around.thing.name } }
		end, size = function() return 260, 72 end, close = way.nothing_unsaved, out = function() return nil end, actions = way.no_actions, parts = way.no_parts, looked = way.nothing, is_paper = true })
	end } --: is(own, way.Way)
	return own
end
