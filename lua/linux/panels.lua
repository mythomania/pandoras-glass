-- What the brightness controls in lua/screens need to know about this computer's screens, from the kernel. No screen is accessed for it.
--
--   panels.lights(tools, machine, files, events) -> { look, listen }: as screens.backlight_brightness_controls has them
--   panels.cables(tools, machine, files) -> look(told): each screen that is on a cable now, as screens.ddc_brightness_controls has them
--   machine: linux.proc_and_sys's. files: linux.files'. events: that of linux.netlink
local ddc_brightness_controls = require("screens.ddc_brightness_controls")
local machines = require("linux.proc_and_sys")
local backlight_brightness_controls = require("screens.backlight_brightness_controls")
local results = require("results")

local M = {}

--: Machine = { devices = Function({ String }, { List(String) }), look = Function({ String }, { Map(String, machines.Reading) }) }
--: Entry = { name = String, kind = String }
--: Files = { read_link = Function({ String }, { Optional(String), Optional(String) }), read_file = Function({ String }, { Optional(String), Optional(String) }), list_directory = Function({ String }, { Optional(List(Entry)), Optional(String) }) }

local function last_of(path)
	--: is(path, Optional(String))
	--: returns(Optional(String))
	return path and path:match("([^/]+)/*$")
end
-- "card1-DP-2": the graphics card's number and the plug.
local function plug_of(name)
	--: is(name, Optional(String))
	--: returns(Optional(String))
	return name and name:match("^card%d+%-(.+)$")
end

function M.lights(tools, machine, files, events)
	--: is(tools, results.EventLoop)
	--: is(machine, Machine)
	--: is(files, Files)
	--: is(events, Function({ Function({ String, String, Map(String, String) }, {}) }, { Optional(Function({}, {})), Optional(String) }))
	--: returns({ look = Function({ results.ResultCallback(List(backlight_brightness_controls.BacklightPanel)) }, { results.Operation }), listen = Function({ Function({}, {}) }, { Function({}, {}) }) })
	return { look = function(told)
		--: is(told, results.ResultCallback(List(backlight_brightness_controls.BacklightPanel)))
		local all = {} --: is(all, List(backlight_brightness_controls.BacklightPanel))
		for _, name in ipairs(machine.devices("backlight")) do
			local path = "/sys/class/backlight/" .. name
			local read = machine.look(path)
			local level, most = read.brightness and read.brightness.value, read.max_brightness and read.max_brightness.value
			if level and most and most > 0 then
				all[#all + 1] = { name = name, plug_name = plug_of(last_of((files.read_link(path .. "/device")))), level = level, max_level = most }
			end
		end
		return results.deliver_later(tools, told, results.success(all))
	end, listen = function(changed)
		--: is(changed, Function({}, {}))
		return events(function(action, _, facts) if action == "lost" or facts.SUBSYSTEM == "backlight" then changed() end end) or function() end
	end }
end

-- The name in a screen's own description (EDID 1.4, 3.10.3.4), nil if it has none.
local function name_in(edid)
	--: is(edid, String)
	--: returns(Optional(String))
	for at = 55, 109, 18 do
		local name = edid:sub(at, at + 17):match("^%z%z%z\252%z([^\n]*)")
		if name then return (name:gsub("%s+$", "")) end
	end
	return nil
end

function M.cables(tools, machine, files)
	--: is(tools, results.EventLoop)
	--: is(machine, Machine)
	--: is(files, Files)
	--: returns(Function({ results.ResultCallback(List(ddc_brightness_controls.DdcMonitor)) }, { results.Operation }))
	return function(told)
		--: is(told, results.ResultCallback(List(ddc_brightness_controls.DdcMonitor)))
		local all = {} --: is(all, List(ddc_brightness_controls.DdcMonitor))
		for _, name in ipairs(machine.devices("drm")) do
			local path, plug = "/sys/class/drm/" .. name, plug_of(name)
			local edid = plug and files.read_file(path .. "/edid")
			if plug and edid and edid ~= "" then
				-- DisplayPort has a line of its own for it, and the older one for adapters.
				local bus = nil
				--: is(bus, Optional(String))
				for _, entry in ipairs(files.list_directory(path) or {}) do bus = bus or entry.name:match("^i2c%-(%d+)$") end
				bus = bus or (last_of((files.read_link(path .. "/ddc"))) or ""):match("^i2c%-(%d+)$")
				local number = bus and tonumber(bus)
				if number then all[#all + 1] = { plug_name = plug, screen_name = name_in(edid) or plug, i2c_bus_number = number } end
			end
		end
		return results.deliver_later(tools, told, results.success(all))
	end
end

return M
