-- Disks in files, with the real sfdisk and blkid, which only get a file of the test. SFDISK and BLKID say where they are.
local neighbors = require("pdog_tests.neighbors")
local support = ...
local eq = support.eq
local MB = 1048576

local IMPLS, CHECKS = {}, {}
function IMPLS.image(world)
	local function program(name, variable) return assert(world.commands.open(world.need(name, variable))) end
	local own = { directory = world.directory() }
	own.path = own.directory.path .. "/disk 1.img"
	own.read = function(offset, count) return assert(support.read(own.path)):sub(offset + 1, offset + count) end
	own.write = function(offset, bytes)
		local all = assert(support.read(own.path))
		assert(support.files.replace_file(own.path, all:sub(1, offset) .. bytes .. all:sub(offset + #bytes + 1)))
	end
	assert(support.run(10, "truncate", "-s", tostring(64 * MB), own.path))
	own.disks = require("disks.image_file").create_image_file_disks({ event_loop = world.tools, sfdisk = program("sfdisk", "SFDISK"), blkid = program("blkid", "BLKID"), mkfs_programs_by_format = {},
		working_directory = world.commands.create_path_capability(own.directory.path, "write"), image_file = world.commands.create_path_capability(own.path, "write"), disk_name = "made up", image_size_bytes = 64 * MB })
	return own
end
function IMPLS.image_watched(world)
	local own = IMPLS.image(world)
	own.disks = require("disks.disk_observer").Disks(own.disks, world.watcher)
	return own
end

local function shape(disk)
	local all = {}
	for i, one in ipairs(disk.volumes) do all[i] = ("%s:%s:%s"):format(one.label or "", one.volume_format or "", one.size_bytes / MB) end
	return table.concat(all, " ")
end
local function look(world, own) return world.value(own.disks.list_disks)[1] end
local function plan(world, disk, wanted) return world.value(function(told) return disk.plan_partitioning(wanted, told) end) end

function CHECKS.divided(world, own)
	local disk = look(world, own)
	eq(shape(disk), "::64")
	local first = plan(world, disk, { { size_bytes = 20 * MB, label = "One" }, { size_bytes = 10 * MB }, { label = "TWO" } })
	-- Nothing is known of it, so there can be something on it.
	eq(#first.irreversible_losses, 1)
	-- Planning changes nothing.
	eq(shape(look(world, own)), "::64")
	world.value(first.apply_changes)
	disk = look(world, own)
	eq(shape(disk), "One::20 ::10 TWO::32")
	eq(disk.volumes[1].mount, nil)
	-- Something that blkid knows.
	own.directory.write("swap", ("\0"):rep(20 * MB))
	assert(support.run(10, "mkswap", "--quiet", own.directory.path .. "/swap"))
	own.write(MB, own.directory.read("swap"))
	disk = look(world, own)
	eq(shape(disk), "One:swap:20 ::10 TWO::32")

	-- What stays is the same to the byte.
	local before = world.tools.random_bytes(MB):rep(32)
	own.write(31 * MB, before)
	local late = plan(world, disk, {})
	eq(#late.irreversible_losses, 3)
	local second = plan(world, disk, { { size_bytes = 5 * MB, label = "A" }, { label = "Rest" }, { kept_volume = disk.volumes[3] } })
	eq(#second.irreversible_losses, 2)
	assert(second.irreversible_losses[1].lost_item_description:find("One, swap", 1, true), second.irreversible_losses[1].lost_item_description)
	world.value(second.apply_changes)
	eq(shape(look(world, own)), "A::5 Rest::25 TWO::32")
	assert(own.read(31 * MB, 32 * MB) == before)
	eq(world.ask(late.apply_changes).discriminator, "failed")
	eq(shape(look(world, own)), "A::5 Rest::25 TWO::32")
end

function CHECKS.what_can_not_be(world, own)
	local disk = look(world, own)
	for _, wanted in ipairs({ { { size_bytes = 63 * MB } }, { {}, {} }, { { size_bytes = 1 } }, { { volume_format = "made up" } }, { { label = ("x"):rep(37) } }, { { label = 'a"b' } }, { { kept_volume = disk.volumes[1] } } }) do
		eq(world.ask(function(told) return disk.plan_partitioning(wanted, told) end).discriminator, "failed")
	end
	eq(shape(look(world, own)), "::64")
end

local tests = neighbors.each(support, IMPLS, CHECKS)

return tests
