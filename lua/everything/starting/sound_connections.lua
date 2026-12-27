-- The view "Sound connections" (everything.ways.sound_connections): its address, the line in `begins` that hands out what gives and takes sound, and the action that opens it.
--
--   sound_connections({ sys, open }) -> { begins, tools }, as everything.starting.lists has them. open(at, title): shows what is at an address
--
-- The graph is linux.system's sound_graph: the user's PipeWire server, with what its session manager lets this user connect. A system without one has the view too, which
-- then says that it can't show anything.
local results = require("results")

local AT = "sound_connections"

return function(o)
	local sys = o.sys
	local tools = { now_ms = sys.now_ms, wake = sys.wake }
	local views
	local function views_now()
		if views then return views end
		local graph = sys.sound_graph
		if graph then views = require("everything.sound_views").of(tools, graph) else
			local function refuse(told) return results.later(tools, told, results.failed("PipeWire is required")) end
			views = { look = refuse, follow = function() return { stop = function() end } end, connect = function(_, told) return refuse(told) end, disconnect = function(_, told) return refuse(told) end, levels = nil }
		end
		return views
	end
	return { begins = { [AT] = function(side) return require("everything.sound_views_carried").SoundViews(side).write(views_now(), AT) end },
		tools = { { id = "sound_connections", run = function() o.open(AT, "Sound connections") end } } }
end
