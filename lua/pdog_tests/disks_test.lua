-- What takes up the space in a folder (lua/disks/disk_usage.lua), and what is lost when a disk is divided anew (lua/disks/partitioning.lua), from descriptions alone. Disks themselves are in
-- lua/pdog_tests/by_hand/disks_test.lua.
local partitioning = require("disks.partitioning")
local neighbors = require("pdog_tests.neighbors")
local disk_usage = require("disks.disk_usage")
local support = ...
local eq = support.eq

local T = {}

function T.what_is_lost_when_a_disk_is_divided_anew()
	local MB = 1048576
	local function part(id, label, format, from, size)
		return { volume = { id = id, label = label, volume_format = format, is_encrypted = false, is_locked = false, size_bytes = size * MB }, offset_bytes = from * MB, size_bytes = size * MB }
	end
	local function planned(parts, is_divided, wanted)
		local changes, losses = partitioning.describe_partitioning(assert(partitioning.calculate_partitioning(100 * MB, parts, is_divided, wanted)), "made up")
		local removed, lost = {}, {}
		for _, one in ipairs(changes) do if one.discriminator == "removes" then removed[#removed + 1] = "everything on " .. one.previous_value end end
		for i, one in ipairs(losses) do lost[i] = one.lost_item_description end
		-- Whatever goes is lost, whether or not anybody knows what is on it.
		eq(table.concat(lost, "; "), table.concat(removed, "; "))
		return #lost, lost
	end
	local known, unknown, stays = part("a", "One", "ext4", 1, 20), part("b", nil, nil, 21, 10), part("c", "TWO", "vfat", 31, 60)
	local count, lost = planned({ known, unknown, stays }, true, { { kept_volume = stays.volume } })
	eq(count, 2)
	assert(lost[1]:find("One, ext4", 1, true) and lost[2]:find("without a format", 1, true), lost[2])
	eq(planned({ known, unknown, stays }, true, { { kept_volume = unknown.volume } }), 2)
	eq(planned({ known, unknown, stays }, true, { { kept_volume = known.volume }, { kept_volume = unknown.volume }, { kept_volume = stays.volume } }), 0)
	-- A disk without a partition table is one volume.
	eq(planned({ part("d", nil, nil, 0, 100) }, false, { {} }), 1)
	eq(planned({}, true, { {} }), 0)
end

function T.what_takes_up_the_space()
	local world = neighbors.new(support)
	local function file(name, bytes) return { name = name, is_folder = false, size_bytes = bytes } end
	local function folder(name) return { name = name, is_folder = true, size_bytes = 0 } end
	-- "closed" can't be looked into.
	local folders = { [""] = { file("small", 10), file("large", 5000), folder("in"), folder("closed") }, ["in"] = { file("one", 3000), folder("deep") }, ["in/deep"] = { file("two", 4000) } }
	local function measure(list)
		local last
		disk_usage.measure_disk_usage(world.tools, 0, 24, list, function(state) last = state end)
		world.run(function() return last and last.is_finished end)
		return last
	end
	local state = measure(function(key, told) told(folders[key]) end)
	eq(("%d %d %s"):format(state.measured_bytes, state.measured_file_count, tostring(state.error_message)), "12010 4 nil")
	local uses = {}
	for _, use in ipairs(state.entries) do uses[use.key] = ("%d %d %d"):format(use.contained_bytes, use.contained_file_count, use.unreadable_folder_count) end
	eq(uses[""], "12010 4 1")
	eq(uses["in"], "7000 2 0")
	eq(uses["in/deep"], "4000 1 0")
	eq(uses["closed"], "0 0 1")
	assert(measure(function(_, told) told(nil) end).error_message, "it says so if the folder itself can't be read")

	-- Stopped on the way.
	local answer, heard
	local stop = disk_usage.measure_disk_usage(world.tools, 0, 24, function(_, told) answer = told end, function(now) heard = now end)
	world.run(function() return answer end)
	stop()
	answer({ file("late", 1) })
	local last = world.tools.now_ms() + 50
	world.run(function() return world.tools.now_ms() > last end)
	eq(heard, nil)
	world.close()
end

return T
