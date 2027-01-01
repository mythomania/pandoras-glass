-- What this computer has left, for work that isn't urgent: power, room on the disks, and folders that can be followed.
--
--   capacities({ c, memory, socket, now_ms }) -> { power, room, most_followed, room_for_work }, as linux.system has them
local abilities = require("computer.platform_interface")
local kernel_supply = require("power.kernel_supply")
local libc = require("c.libc")
local linux_files = require("linux.files")
local machine = require("linux.proc_and_sys")
local memories = require("bind.memory")
local netlink = require("linux.netlink")
local power_supply = require("power.power_supply")
local results = require("results")
local sockets = require("linux.sockets")
local supplies = require("linux.power_supplies")

--: Options = { c = libc.Library, memory = memories.Memory, socket = sockets.SocketEventLoop, now_ms = Function({}, { Number }) }

return function(o)
	--: is(o, Options)
	local own = machine({ c = o.c, memory = o.memory, facts = "" })
	local function power()
		--: returns(power_supply.PowerSupply)
		local tools = { now_ms = o.now_ms, schedule = o.socket.schedule } --: is(tools, results.EventLoop)
		-- Without descriptions, as events have none.
		local supply = supplies(tools, { devices = own.devices, look = own.look }, netlink({ c = o.c, memory = o.memory, socket = o.socket, read = function() return nil end }).events)
		return kernel_supply.supply(tools, supply.look, supply.listen)
	end
	return { power = power, room = function(path)
		--: is(path, String)
		local room = own.room(path)
		return room and room.available or nil
	end, most_followed = function() return tonumber(((linux_files(o.c, o.memory).read_file("/proc/sys/fs/inotify/max_user_watches") or ""):match("%d+"))) end, room_for_work = function()
		--: returns(abilities.AvailableCapacity)
		local files = linux_files(o.c, o.memory)
		-- proc_pid_status(5): such as "0-3,8", without the processors that this program was kept away from.
		local allowed, count = (files.read_file("/proc/self/status") or ""):match("\nCpus_allowed_list:%s*([^\n]*)") or "", 0
		for first, last in allowed:gmatch("(%d+)%-?(%d*)") do count = count + (tonumber(last) or tonumber(first) or 0) - (tonumber(first) or 0) + 1 end
		-- proc_meminfo(5)
		local free = tonumber((files.read_file("/proc/meminfo") or ""):match("MemAvailable:%s*(%d+) kB"))
		return { usable_processor_count = math.max(1, count), free_memory_bytes = free and free * 1024 }
	end }
end
