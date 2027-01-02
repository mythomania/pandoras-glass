-- The resources that this computer has left for work that isn't urgent, as the functions of the same names in computer.platform_interface.
local kernel_supply = require("power.kernel_supply")
local libc = require("c.libc")
local linux_files = require("linux.files")
local memories = require("bind.memory")
local netlink = require("linux.netlink")
local platform_interface = require("computer.platform_interface")
local power_supplies = require("linux.power_supplies")
local power_supply = require("power.power_supply")
local proc_and_sys = require("linux.proc_and_sys")
local results = require("results")
local socket_event_loops = require("linux.socket_event_loop")

--: ResourceAvailabilityDependencies = { c = libc.Library, memory = memories.Memory, socket_event_loop = socket_event_loops.SocketEventLoop, now_ms = Function({}, { Number }) }
--: is_data_type(ResourceAvailabilityDependencies)
--: ResourceAvailability = {
--:   find_power_supply = Function({}, { power_supply.PowerSupply }),
--:   find_free_disk_bytes = Function({ String }, { Optional(Number) }),
--:   get_max_watched_folders = Function({}, { Optional(Number) }),
--:   get_available_capacity = Function({}, { platform_interface.AvailableCapacity }),
--: }

local M = {}

function M.create_resource_availability(dependencies)
	--: is(dependencies, ResourceAvailabilityDependencies)
	--: returns(ResourceAvailability)
	local c, memory, socket_event_loop = dependencies.c, dependencies.memory, dependencies.socket_event_loop
	local kernel_info = proc_and_sys.create_kernel_info({ c = c, memory = memory, documentation_facts = "" })
	return { find_power_supply = function()
		local event_loop = { now_ms = dependencies.now_ms, schedule = socket_event_loop.schedule } --: is(event_loop, results.EventLoop)
		local netlink_client = netlink.create_netlink_client({ c = c, memory = memory, socket_event_loop = socket_event_loop, read_family_description = function() return nil end })
		local kernel_power_supplies = power_supplies.create_kernel_power_supplies(event_loop, kernel_info, netlink_client.subscribe_to_device_events)
		return kernel_supply.supply(event_loop, kernel_power_supplies.read_power_supplies, kernel_power_supplies.subscribe_to_changes)
	end, find_free_disk_bytes = function(path)
		--: is(path, String)
		local file_system_space = kernel_info.read_file_system_space(path)
		return file_system_space and file_system_space.available_bytes or nil
	end, get_max_watched_folders = function()
		-- inotify(7)
		return tonumber(((linux_files(c, memory).read_file("/proc/sys/fs/inotify/max_user_watches") or ""):match("%d+")))
	end, get_available_capacity = function()
		local files = linux_files(c, memory)
		-- proc_pid_status(5): the processors that this process may use, such as "0-3,8".
		local processor_list, processor_count = (files.read_file("/proc/self/status") or ""):match("\nCpus_allowed_list:%s*([^\n]*)") or "", 0
		for first, last in processor_list:gmatch("(%d+)%-?(%d*)") do processor_count = processor_count + (tonumber(last) or tonumber(first) or 0) - (tonumber(first) or 0) + 1 end
		-- proc_meminfo(5)
		local available_kib = tonumber((files.read_file("/proc/meminfo") or ""):match("MemAvailable:%s*(%d+) kB"))
		return { usable_processor_count = math.max(1, processor_count), free_memory_bytes = available_kib and available_kib * 1024 }
	end }
end

return M
