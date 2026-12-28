-- What this computer has left, for work that isn't urgent: power, room on the disks, and folders that can be followed.
--
--   capacities({ c, memory, socket, now_ms }) -> { power, room, most_followed }, as linux.system has them
local kernel_supply = require("power.kernel_supply")
local libc = require("c.libc")
local linux_files = require("linux.files")
local machine = require("linux.machine")
local memories = require("bind.memory")
local netlink = require("linux.netlink")
local power_supply = require("power.power_supply")
local results = require("results")
local sockets = require("linux.sockets")
local supplies = require("linux.supplies")

--: Options = { c = libc.Library, memory = memories.Memory, socket = sockets.M, now_ms = Function({}, { Number }) }

return function(o)
	--: is(o, Options)
	local own = machine({ c = o.c, memory = o.memory, facts = "" })
	local function power()
		local tools = { now_ms = o.now_ms, wake = o.socket.wake } --: is(tools, results.Tools)
		-- Without descriptions, as events have none.
		local supply = supplies(tools, { devices = own.devices, look = own.look }, netlink({ c = o.c, memory = o.memory, socket = o.socket, read = function() return nil end }).events)
		return kernel_supply.supply(tools, supply.look, supply.listen)
	end
	--: is_function(power, {}, { power_supply.PowerSupply })
	return { power = power, room = function(path)
		--: is(path, String)
		local room = own.room(path)
		return room and room.available or nil
	end, most_followed = function() return tonumber(((linux_files(o.c, o.memory).read_file("/proc/sys/fs/inotify/max_user_watches") or ""):match("%d+"))) end }
end
