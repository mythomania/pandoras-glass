-- The displays of this computer whose brightness can be changed, from the kernel, for lua/screens. Doesn't access the displays.
local backlight_brightness_controls = require("screens.backlight_brightness_controls")
local ddc_brightness_controls = require("screens.ddc_brightness_controls")
local file_system = require("files.file_system")
local netlink = require("linux.netlink")
local proc_and_sys = require("linux.proc_and_sys")
local results = require("results")

--: local BacklightPanel = backlight_brightness_controls.BacklightPanel
--: local DdcMonitor = ddc_brightness_controls.DdcMonitor
-- subscribe_to_changes: The callback also runs if events were lost. Returns a function that unsubscribes. If this program can't receive the
--   events, the callback never runs.
--: BacklightPanelSource = { read_backlight_panels = Function({ results.ResultCallback(List(BacklightPanel)) }, { results.Operation }), subscribe_to_changes = Function({ Function({}, {}) }, { Function({}, {}) }) }

local M = {}

local function file_name_from_path(path)
	--: is(path, Optional(String))
	--: returns(Optional(String))
	return path and path:match("([^/]+)/*$")
end

-- device_name: Of a connector in /sys/class/drm, such as "card1-DP-2". Returns "DP-2", or nil if it isn't a connector.
local function connector_name_from_device_name(device_name)
	--: is(device_name, Optional(String))
	--: returns(Optional(String))
	return device_name and device_name:match("^card%d+%-(.+)$")
end

function M.create_backlight_panel_source(event_loop, kernel_info, files, subscribe_to_device_events)
	--: is(event_loop, results.EventLoop)
	--: is(kernel_info, proc_and_sys.KernelInfo)
	--: is(files, file_system.FileSystem)
	--: is(subscribe_to_device_events, netlink.SubscribeToDeviceEvents)
	--: returns(BacklightPanelSource)
	return { read_backlight_panels = function(callback)
		--: is(callback, results.ResultCallback(List(BacklightPanel)))
		local panels = {} --: is(panels, List(BacklightPanel))
		for _, device_name in ipairs(kernel_info.list_devices("backlight")) do
			local path = "/sys/class/backlight/" .. device_name
			local attributes = kernel_info.read_attributes(path)
			local level, max_level = attributes.brightness and attributes.brightness.value, attributes.max_brightness and attributes.max_brightness.value
			if level and max_level and max_level > 0 then
				panels[#panels + 1] = { name = device_name, plug_name = connector_name_from_device_name(file_name_from_path((files.read_link(path .. "/device")))), level = level, max_level = max_level }
			end
		end
		return results.deliver_later(event_loop, callback, results.success(panels))
	end, subscribe_to_changes = function(callback)
		--: is(callback, Function({}, {}))
		return subscribe_to_device_events(function(action, _, properties) if action == "lost" or properties.SUBSYSTEM == "backlight" then callback() end end) or function() end
	end }
end

-- Returns the display name in the EDID (EDID 1.4, 3.10.3.4), or nil if it has none.
local function monitor_name_from_edid(edid)
	--: is(edid, String)
	--: returns(Optional(String))
	for position = 55, 109, 18 do
		local monitor_name = edid:sub(position, position + 17):match("^%z%z%z\252%z([^\n]*)")
		if monitor_name then return (monitor_name:gsub("%s+$", "")) end
	end
	return nil
end

-- Returns list_ddc_monitors(callback), which lists the displays that are connected by a cable.
function M.create_ddc_monitor_finder(event_loop, kernel_info, files)
	--: is(event_loop, results.EventLoop)
	--: is(kernel_info, proc_and_sys.KernelInfo)
	--: is(files, file_system.FileSystem)
	--: returns(Function({ results.ResultCallback(List(DdcMonitor)) }, { results.Operation }))
	return function(callback)
		--: is(callback, results.ResultCallback(List(DdcMonitor)))
		local monitors = {} --: is(monitors, List(DdcMonitor))
		for _, device_name in ipairs(kernel_info.list_devices("drm")) do
			local path, connector_name = "/sys/class/drm/" .. device_name, connector_name_from_device_name(device_name)
			local edid = connector_name and files.read_file(path .. "/edid")
			if connector_name and edid and edid ~= "" then
				-- DisplayPort has its own I2C bus for monitors, and "ddc" leads to another one, which is for adapters.
				local bus_number = nil
				--: is(bus_number, Optional(String))
				for _, entry in ipairs(files.list_directory(path) or {}) do bus_number = bus_number or entry.name:match("^i2c%-(%d+)$") end
				bus_number = bus_number or (file_name_from_path((files.read_link(path .. "/ddc"))) or ""):match("^i2c%-(%d+)$")
				local i2c_bus_number = bus_number and tonumber(bus_number)
				if i2c_bus_number then monitors[#monitors + 1] = { plug_name = connector_name, screen_name = monitor_name_from_edid(edid) or connector_name, i2c_bus_number = i2c_bus_number } end
			end
		end
		return results.deliver_later(event_loop, callback, results.success(monitors))
	end
end

return M
