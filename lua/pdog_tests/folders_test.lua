-- The folders on a disk (lua/folders/disk_folder.lua): lua/pdog_tests/folder_checks.lua.
local CHECKS = require("pdog_tests.folder_checks")
local folders = require("folders.folder")
local neighbors = require("pdog_tests.neighbors")
local support = ...

local IMPLS = {}
function IMPLS.on_disk(world)
	local own = world.directory()
	return { folder = world.folder(own.path), put = own.write }
end
function IMPLS.on_disk_watched(world)
	local own = IMPLS.on_disk(world)
	own.folder = require("folders.folder_observer").Folder(own.folder, world.watcher)
	return own
end

local M = neighbors.each(support, IMPLS, CHECKS)

function M.finishing_an_incomplete_write_keeps_the_old_file()
	local world = neighbors.new(support)
	local own, eq = world.directory(), support.eq
	local folder = world.folder(own.path)
	world.value(function(callback) return folder.add_file({ name = "a", content = "old" }, callback) end)
	local file = world.value(function(callback) return folders.get_entry_by_name(folder, "a", callback) end).file
	local function write_incompletely(open_writer)
		local writer = world.value(open_writer)
		-- Longer than what one message to the process can have, so that it can be canceled in between.
		local write_result = world.ask(function(callback)
			local operation = writer.write(("x"):rep(5 * 2 ^ 20), callback)
			operation.cancel()
			return operation
		end)
		eq(write_result.discriminator, "stopped")
		eq(world.ask(writer.finish).discriminator, "stopped")
		eq(world.ask(writer.cancel).discriminator, "done", "canceling it afterwards")
	end
	write_incompletely(function(callback) return file.replace_in_chunks({ size_bytes = nil }, callback) end)
	write_incompletely(function(callback) return folder.add_file_in_chunks({ name = "b", size_bytes = nil }, callback) end)
	eq(world.value(file.read), "old")
	local items = assert(support.files.list_directory(own.path))
	eq(#items, 1, "no temporary file is left")
	world.close()
end

-- The process that waits for the disk is the only one that can't answer: nobody else does, and the next question starts it again.
function M.a_disk_whose_process_ends()
	local world = neighbors.new(support)
	local folder, eq = world.folder(world.directory().path), support.eq
	local function kill()
		local ok, printed = support.run(10, "sh", "-c", [[for p in /proc/[0-9]*; do if { tr '\0' ' ' < $p/cmdline; } 2>/dev/null | grep -q "disk_worker_start\.lua [^ ]* $1 $"; then kill -9 ${p#/proc/}; echo killed; fi; done]], "sh", ("%d"):format(support.libc.getpid()))
		assert(ok and printed == "killed", printed)
	end
	local function find() return world.value(function(told) return folders.get_entry_by_name(folder, "a", told) end).file end
	world.value(function(told) return folder.add_file({ name = "a", content = "1" }, told) end)
	local file = find()
	local function while_it_ends(start) return world.ask(function(told)
		local running = start(told)
		kill()
		return running
	end) end
	local result = while_it_ends(function(told) return file.replace(("x"):rep(50000000), told) end)
	assert(result.discriminator == "unclear" or result.discriminator == "not now", result.discriminator)
	eq(world.value(find().read), "1")
	world.close()
end

return M
