-- Disks in files, with the real sfdisk, blkid, mke2fs and mkfs.fat, which only get a file of the test; and what takes up the space. tests/vm/disks_test.lua has UDisks.
local neighbors = require("neighbors")
local support = ...
local eq = support.eq
local MB = 1048576

local IMPLS, CHECKS = {}, {}
function IMPLS.image(world)
	local function program(name, variable) return assert(world.commands.open(world.need(name, variable))) end
	local fat, ext = program("mkfs.fat", "MKFS_FAT"), program("mke2fs", "MKE2FS")
	local own = { directory = world.directory(), makers = { vfat = fat, ext4 = ext, ext2 = ext } }
	own.path = own.directory.path .. "/disk 1.img"
	own.read = function(offset, count) return assert(support.read(own.path)):sub(offset + 1, offset + count) end
	assert(support.run(10, "truncate", "-s", tostring(64 * MB), own.path))
	own.disks = require("disks.image_file")({ tools = world.tools, sfdisk = program("sfdisk", "SFDISK"), blkid = program("blkid", "BLKID"), makers = own.makers,
		directory = world.commands.place(own.directory.path, "write"), image = world.commands.place(own.path, "write"), name = "made up", size_bytes = 64 * MB })
	return own
end
function IMPLS.image_watched(world)
	local own = IMPLS.image(world)
	own.disks = require("disks.disk_watched").Disks(own.disks, world.watcher)
	return own
end

local function shape(disk)
	local all = {}
	for i, one in ipairs(disk.volumes) do all[i] = ("%s:%s:%s"):format(one.label or "", one.format or "", one.size_bytes / MB) end
	return table.concat(all, " ")
end
local function look(world, own) return world.value(own.disks.list)[1] end
local function plan(world, disk, wanted) return world.value(function(told) return disk.plan_division(wanted, told) end) end

function CHECKS.divided(world, own)
	local disk = look(world, own)
	eq(shape(disk), "::64")
	local first = plan(world, disk, { { size_bytes = 20 * MB, label = "One", format = "ext4" }, { size_bytes = 10 * MB }, { label = "TWO", format = "vfat" } })
	eq(#first.losses, 0)
	-- Planning changes nothing.
	eq(shape(look(world, own)), "::64")
	world.value(first.carry_out)
	disk = look(world, own)
	eq(shape(disk), "One:ext4:20 ::10 TWO:vfat:32")
	eq(disk.volumes[1].open, nil)

	-- What stays is the same to the byte.
	local before = own.read(31 * MB, 32 * MB)
	local late = plan(world, disk, {})
	eq(#late.losses, 2)
	local second = plan(world, disk, { { size_bytes = 5 * MB, label = "A", format = "ext2" }, { label = "Rest" }, { keeps = disk.volumes[3] } })
	eq(#second.losses, 1)
	assert(second.losses[1].what:find("One, ext4", 1, true), second.losses[1].what)
	world.value(second.carry_out)
	eq(shape(look(world, own)), "A:ext2:5 Rest::25 TWO:vfat:32")
	assert(own.read(31 * MB, 32 * MB) == before)
	eq(world.ask(late.carry_out).is, "failed")
	eq(shape(look(world, own)), "A:ext2:5 Rest::25 TWO:vfat:32")
end

function CHECKS.what_can_not_be(world, own)
	local disk = look(world, own)
	for _, wanted in ipairs({ { { size_bytes = 63 * MB } }, { {}, {} }, { { size_bytes = 1 } }, { { format = "made up" } }, { { format = "vfat", label = "longer than eleven" } }, { { label = 'a"b' } }, { { keeps = disk.volumes[1] } } }) do
		eq(world.ask(function(told) return disk.plan_division(wanted, told) end).is, "failed")
	end
	eq(shape(look(world, own)), "::64")
end

local tests = neighbors.each(support, IMPLS, CHECKS)

function tests.what_takes_up_the_space()
	local world = neighbors.new(support)
	local space_use = require("disks.space_use")
	local own = world.directory()
	own.write("small", ("a"):rep(10))
	own.write("large", ("a"):rep(5000))
	assert(support.run(10, "mkdir", "-p", own.path .. "/in/deep", own.path .. "/closed"))
	own.write("in/one", ("a"):rep(3000))
	own.write("in/deep/two", ("a"):rep(4000))
	local running
	local use = world.value(function(told)
		running = space_use.find(world.tools, world.folder(own.path), 2, told)
		return running
	end)
	eq(("%d %d %d"):format(use.size_bytes, use.files, use.unknown), "12010 4 0")
	eq(#use.largest, 2)
	eq(("%s %d %s %d"):format(use.largest[1].name, use.largest[1].size_bytes, use.largest[2].name, use.largest[2].size_bytes), "in 7000 large 5000")
	eq(use.largest[1].largest[1].name, "deep")
	eq(use.largest[1].entry.is, "folder")
	eq(world.ask(function(told) return space_use.find(world.tools, world.folder(own.path .. "/nothing"), 2, told) end).is, "failed")

	-- One that can't be looked into.
	local closed = { is = "folder", name = "closed", list = function(told) return require("results").later(world.tools, told, require("results").failed("it's closed")) end }
	local outer = { list = function(told) return require("results").later(world.tools, told, require("results").done({ items = { closed }, list_more = nil })) end }
	eq(world.value(function(told) return space_use.find(world.tools, outer, 2, told) end).unknown, 1)
	-- Stopped on the way.
	local result
	running = space_use.find(world.tools, world.folder(own.path), 2, function(now) result = now end)
	running.stop()
	world.run(function() return result end)
	eq(result.is, "stopped")
	world.close()
end

return tests
