-- Finds the objects of a program by what they say is below them, which not all do: some programs only make an object when it is called, or
-- name them in the results of others.
--
--   walk(object, options, each, done) -> stop: each(path, description, problem) for this object and all under it. If each returns false, what is
--     below isn't looked at. done() once there are no more
local descriptions = require("dbus.description")
local problems = require("dbus.call_errors")
local services = require("dbus.service")

-- Calls at the same time: more would only wait in the program, before what somebody else asks it.
local AT_ONCE = 4

return function(object, options, each, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(each, Function({ String, Optional(descriptions.Description), Optional(problems.Problem) }, { Boolean }))
	--: is(done, Function({}, {}))
	local waiting, seen, stops, open, is_stopped = { object.path }, {}, {}, 0, false
	--: is(seen, Set(String))
	--: is(stops, Map(String, Function({}, {})))
	seen[object.path] = true
	local function go_on()
		while not is_stopped and open < AT_ONCE and #waiting > 0 do
			local path = table.remove(waiting) or ""
			open = open + 1
			stops[path] = object.get_object(path).describe(options, function(description, problem)
				open = open - 1
				stops[path] = nil
				local goes_down = each(path, description, problem)
				if description and goes_down then
					for _, child in ipairs(description.children) do
						-- "Introspection Data Format" wants them relative, but some programs write whole paths.
						local below = child:sub(1, 1) == "/" and child or (path == "/" and "" or path) .. "/" .. child
						if not seen[below] then
							seen[below] = true
							waiting[#waiting + 1] = below
						end
					end
				end
				go_on()
			end)
		end
		if open == 0 and #waiting == 0 and not is_stopped then
			is_stopped = true
			done()
		end
	end
	go_on()
	return function()
		is_stopped = true
		for _, stop in pairs(stops) do stop() end
	end
end
