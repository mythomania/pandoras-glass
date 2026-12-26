-- The disks of UDisks: a USB stick and a second disk that QEMU makes up, a loop device, and the disk that the virtual computer runs from.
local neighbors = require("neighbors")
local results = require("results")
local surroundings = require("surroundings")
local support = ...

local IMPLS, CHECKS = {}, {}
function IMPLS.udisks(world)
	local machine = require("linux.machine")({ c = support.libc, memory = support.memory, socket = world.sockets, facts = support.read(support.root .. "/data/kernel/facts.tsv"), read = function() return nil end })
	return require("disks.udisks")({ tools = world.tools, bus = surroundings.system_bus(world, support).bus, folder_at = world.folder, room_at = machine.room })
end
function IMPLS.udisks_watched(world) return require("disks.disk_watched").Disks(IMPLS.udisks(world), world.watcher) end

-- tests/in_vm makes them
local STICK, SECOND = 67108864, 67108864

local function sh(script, ...)
	local ok, why = support.run(60, "sh", "-e", "-c", script, "sh", ...)
	return assert(ok, why)
end
local function find(world, disks, is_it)
	for _, one in ipairs(world.value(disks.list)) do if is_it(one) then return one end end
	return nil
end
local function second(world, disks) return surroundings.wait(world, function() return find(world, disks, function(one) return not one.is_removable and one.size_bytes == SECOND end) end) end
local function stick(world, disks) return surroundings.wait(world, function() return find(world, disks, function(one) return one.is_removable and one.size_bytes == STICK end) end) end
-- Until it looks as it should: UDisks learns of some things only from the kernel.
local function with(world, look, is_so)
	return surroundings.wait(world, function()
		local one = look()
		return is_so(one) and one
	end)
end
local function shape(disk)
	local all = {}
	for i, one in ipairs(disk.volumes) do all[i] = ("%s:%s:%s"):format(one.label or "", one.format or "", one.size_bytes) end
	return table.concat(all, " ")
end
local function divide(world, disk, wanted)
	local plan = world.value(function(told) return disk.plan_division(wanted, told) end)
	world.value(plan.carry_out)
	return plan
end
local MB = 1048576

function CHECKS.divided_and_used(world, disks, eq)
	divide(world, second(world, disks), { { size_bytes = 20 * MB, label = "One", format = "ext4" }, { label = "TWO", format = "vfat" } })
	local function look() return second(world, disks) end
	local disk = with(world, look, function(one) return shape(one) == ("One:ext4:%d TWO:vfat:%d"):format(20 * MB, 42 * MB) end)
	eq(disk.volumes[1].folder, nil)
	local opened = world.value(disk.volumes[2].open)
	eq(opened.is, "open")
	world.value(function(told) return opened.folder.add_file({ name = "a", content = "made up" }, told) end)
	disk = with(world, look, function(one) return one.volumes[2].folder end)
	local space = world.value(disk.volumes[2].find_space)
	assert(space.free_bytes > 0 and space.free_bytes < space.total_bytes, space.free_bytes)
	-- It's in use, so nothing can be made of it.
	eq(world.ask(function(told) return disk.plan_division({}, told) end).is, "not now")
	world.value(disk.volumes[2].close)
	disk = with(world, look, function(one) return not one.volumes[2].close end)

	-- The second one stays, and what's in it.
	local plan = world.value(function(told) return disk.plan_division({ { size_bytes = 5 * MB, label = "New" }, { keeps = disk.volumes[2] } }, told) end)
	eq(#plan.losses, 1)
	assert(plan.losses[1].what:find("One", 1, true), plan.losses[1].what)
	local late = world.value(function(told) return disk.plan_division({}, told) end)
	world.value(plan.carry_out)
	eq(world.ask(plan.carry_out).is, "failed")
	disk = with(world, look, function(one) return shape(one) == ("New::%d TWO:vfat:%d"):format(5 * MB, 42 * MB) end)
	-- It was planned for what isn't there any more.
	eq(world.ask(late.carry_out).is, "failed")
	opened = world.value(disk.volumes[2].open)
	local names = {}
	for _, entry in ipairs(world.value(function(told) return results.list_all(opened.folder.list, told) end)) do names[#names + 1] = entry.name end
	eq(table.concat(names, " "), "a")
	world.value(with(world, look, function(one) return one.volumes[2].close end).volumes[2].close)
	disk = with(world, look, function(one) return not one.volumes[2].close end)
	eq(world.ask(function(told) return disk.plan_division({ { size_bytes = 90 * MB } }, told) end).is, "failed")
	eq(world.ask(function(told) return disk.plan_division({ { format = "made up" } }, told) end).is, "failed")
end

function CHECKS.with_a_password(world, disks, eq)
	sh([[busctl call org.freedesktop.UDisks2 /org/freedesktop/UDisks2/block_devices/vdb org.freedesktop.UDisks2.Block Format 'sa{sv}' ext4 2 encrypt.passphrase s "made up password" label s Secret]])
	local function look() return second(world, disks) end
	sh("udevadm settle")
	local disk = look()
	if disk.volumes[1].close then
		world.value(disk.volumes[1].close)
		disk = with(world, look, function(one) return not one.volumes[1].close end)
	end
	eq(disk.volumes[1].format, "crypto_LUKS")
	local answer = world.value(disk.volumes[1].open)
	eq(answer.is .. " " .. tostring(answer.is_first), "needs password true")
	answer = world.value(function(told) return answer.go_on({ user_name = "", password = "something else" }, told) end)
	eq(answer.is .. " " .. tostring(answer.is_first), "needs password false")
	eq(world.value(function(told) return answer.go_on({ user_name = "", password = "made up password" }, told) end).is, "open")
	disk = with(world, look, function(one) return one.volumes[1].folder end)
	eq(("%s %s"):format(disk.volumes[1].label, disk.volumes[1].format), "Secret ext4")
	world.value(disk.volumes[1].close)
	disk = with(world, look, function(one) return not one.volumes[1].close end)
	eq(disk.volumes[1].format, "crypto_LUKS")
	assert(not world.texts_in_log():find("made up password", 1, true))
	divide(world, disk, {})
end

function CHECKS.a_stick_that_is_pulled(world, disks, eq)
	local heard, interrupted = {}, nil
	stick(world, disks)
	local running = disks.follow({ started = function() end, interrupted = function(why) interrupted = why end, heard = function(all) heard[#heard + 1] = all end })
	local function is_there()
		for _, one in ipairs(heard[#heard] or {}) do if one.is_removable and one.size_bytes == STICK then return true end end
		return false
	end
	world.run(is_there)
	-- The kernel lets go of all that is plugged into it, as if somebody pulled it out.
	local function plugs(what) sh([[for own in /sys/bus/pci/drivers/xhci_hcd/0000:* /sys/bus/pci/devices/0000:*; do
	[ "$(cat $own/class)" = 0x0c0330 ] || continue
	echo "${own##*/}" > /sys/bus/pci/drivers/xhci_hcd/$1
	break
done]], what) end
	plugs("unbind")
	world.run(function() return not is_there() end)
	plugs("bind")
	world.run(is_there)
	-- Taken out as it should be, with something open on it.
	-- UDisks finds out bit by bit what is on it, and what was planned before that is refused.
	surroundings.wait(world, function()
		local plan = world.value(function(told) return stick(world, disks).plan_division({ { label = "STICK", format = "vfat" } }, told) end)
		local became = world.ask(plan.carry_out)
		assert(became.is == "done" or became.why:find("isn't as it was", 1, true), became.why)
		return became.is == "done"
	end)
	local own = with(world, function() return stick(world, disks) end, function(one) return one.volumes[1] and one.volumes[1].open end)
	eq(world.value(own.volumes[1].open).is, "open")
	world.value(stick(world, disks).take_out)
	world.run(function() return not is_there() end)
	eq(interrupted, nil)
	running.stop()
	plugs("unbind")
	plugs("bind")
	stick(world, disks)
end

function CHECKS.a_file_as_a_disk(world, disks, eq)
	sh([[truncate -s 8M /tmp/made-up.img; mke2fs -q -F -L Image /tmp/made-up.img; losetup -f /tmp/made-up.img]])
	local function look() return find(world, disks, function(one) return one.name == "made-up.img" end) end
	local own = with(world, look, function(one) return one and one.volumes[1].open end)
	eq(own.volumes[1].label, "Image")
	eq(world.value(own.volumes[1].open).is, "open")
	world.value(look().take_out)
	surroundings.wait(world, function() return not look() end)
	assert(support.files.stat("/tmp/made-up.img"))
end

function CHECKS.the_disk_it_runs_from(world, disks, eq)
	local own = find(world, disks, function(one) return not one.is_removable and one.size_bytes > SECOND end)
	eq(own.is_removable, false)
	eq(own.take_out, nil)
	eq(world.ask(function(told) return own.plan_division({}, told) end).is, "not now")
end

return neighbors.each(support, IMPLS, CHECKS)
