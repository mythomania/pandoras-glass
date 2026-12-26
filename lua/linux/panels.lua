-- What screens.panel_lights and screens.cable_lights read of this computer's screens, from the kernel. No screen is asked anything for it.
--
--   panels.lights(tools, machine, files, events) -> { look, listen }: as screens.panel_lights has them
--   panels.cables(tools, machine, files) -> look(told): each screen that is on a cable now, as screens.cable_lights has them
--   machine: linux.machine's. files: linux.files'. events: that of linux.netlink
local cable_lights = require("screens.cable_lights")
local machines = require("linux.machine")
local panel_lights = require("screens.panel_lights")
local results = require("results")

local M = {}

--: Machine = { devices = Function({ String }, { List(String) }), look = Function({ String }, { Map(String, machines.Reading) }) }
--: Entry = { name = String, kind = String }
--: Files = { read_link = Function({ String }, { Optional(String), Optional(String) }), read_file = Function({ String }, { Optional(String), Optional(String) }), list = Function({ String }, { Optional(List(Entry)), Optional(String) }) }

local function last_of(path)
	--: is(path, Optional(String))
	return path and path:match("([^/]+)/*$")
end
-- "card1-DP-2": the graphics card's number and the plug.
local function plug_of(name)
	--: is(name, Optional(String))
	return name and name:match("^card%d+%-(.+)$")
end

function M.lights(tools, machine, files, events)
	--: is(tools, results.Tools)
	--: is(machine, Machine)
	--: is(files, Files)
	--: is(events, Function({ Function({ String, String, Map(String, String) }, {}) }, { Optional(Function({}, {})), Optional(String) }))
	return { look = function(told)
		--: is(told, results.Told(List(panel_lights.Panel)))
		local all = {} --: is(all, List(panel_lights.Panel))
		for _, name in ipairs(machine.devices("backlight")) do
			local path = "/sys/class/backlight/" .. name
			local read = machine.look(path)
			local level, most = read.brightness and read.brightness.value, read.max_brightness and read.max_brightness.value
			if level and most and most > 0 then
				all[#all + 1] = { name = name, plug_name = plug_of(last_of((files.read_link(path .. "/device")))), level = level, most = most }
			end
		end
		return results.later(tools, told, results.done(all))
	end, listen = function(changed)
		--: is(changed, Function({}, {}))
		return events(function(action, _, facts) if action == "lost" or facts.SUBSYSTEM == "backlight" then changed() end end) or function() end
	end }
end
--: is_function(M.lights, { results.Tools, Machine, Files, Function({ Function({ String, String, Map(String, String) }, {}) }, { Optional(Function({}, {})), Optional(String) }) }, { { look = Function({ results.Told(List(panel_lights.Panel)) }, { results.Running }), listen = Function({ Function({}, {}) }, { Function({}, {}) }) } })

-- The name in a screen's own description (EDID 1.4, 3.10.3.4), nil if it has none.
local function name_in(edid)
	--: is(edid, String)
	for at = 55, 109, 18 do
		local name = edid:sub(at, at + 17):match("^%z%z%z\252%z([^\n]*)")
		if name then return (name:gsub("%s+$", "")) end
	end
	return nil
end
--: is_function(name_in, { String }, { Optional(String) })

function M.cables(tools, machine, files)
	--: is(tools, results.Tools)
	--: is(machine, Machine)
	--: is(files, Files)
	return function(told)
		--: is(told, results.Told(List(cable_lights.Cable)))
		local all = {} --: is(all, List(cable_lights.Cable))
		for _, name in ipairs(machine.devices("drm")) do
			local path, plug = "/sys/class/drm/" .. name, plug_of(name)
			local edid = plug and files.read_file(path .. "/edid")
			if plug and edid and edid ~= "" then
				-- DisplayPort has a line of its own for it, and the older one for adapters.
				local bus = nil
				--: is(bus, Optional(String))
				for _, entry in ipairs(files.list(path) or {}) do bus = bus or entry.name:match("^i2c%-(%d+)$") end
				bus = bus or (last_of((files.read_link(path .. "/ddc"))) or ""):match("^i2c%-(%d+)$")
				local number = bus and tonumber(bus)
				if number then all[#all + 1] = { plug_name = plug, screen_name = name_in(edid) or plug, bus = number } end
			end
		end
		return results.later(tools, told, results.done(all))
	end
end
--: is_function(M.cables, { results.Tools, Machine, Files }, { Function({ results.Told(List(cable_lights.Cable)) }, { results.Running }) })

return M
