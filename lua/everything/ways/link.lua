-- Shows a link that is a file of its own (.url): the address.
local changes = require("things.changes")
local origins = require("everything.origins")
local results = require("results")
local way = require("everything.way")

local function is_named(name)
	--: is(name, String)
	return name:lower():find("%.url$") ~= nil
end
--: is_function(is_named, { String }, { Boolean })

return function()
	local own = { id = "link", shows = "files.file.File", open = function(around, told)
		if not is_named(around.thing.name) then return told(nil) end
		around.begins(function(begins)
			--: is(begins, results.Result(String))
			local found, noted = begins.is == "done" and origins.link_in(begins.value) or nil, changes.new()
			if not found then return told(nil) end
			local address = found
			told({ page = function()
				noted:read("address")
				return { title = around.thing.name, look = around.seen("unknown", around.thing).unknown, top = {}, main = { kind = "text", key = "address", text = address } }
			end, size = function() return 420, 72 end, close = way.at_once, out = function() return nil end, actions = way.no_actions, looked = function()
				around.read_again(function(result)
					--: is(result, results.Result(String))
					local now = result.is == "done" and origins.link_in(result.value) or nil
					if now and now ~= address then
						address = now
						noted:wrote("address")
					end
				end)
			end, is_paper = true })
		end)
	end, small = function(begins, _, _, told, of)
		local address = is_named(of.name) and origins.link_in(begins) or nil
		told(address and { text = address } or nil)
	end } --: is(own, way.Way)
	return own
end
