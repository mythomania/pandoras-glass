local support = ...
local neighbors = require("pdog_tests.neighbors")
local codec = require("web.codec")
local disk_module = require("pdog.disk")
local resource_opener_codec = require("pdog.resource_opener_codec")
local addresses, results = require("web.resource_addresses"), require("results")
local DIFFERENT_FILE_SYSTEM = require("files.file_system").DIFFERENT_FILE_SYSTEM
local disk_addresses = disk_module.create_disk_addresses({ folder_to_open_json_codec = resource_opener_codec.Where(codec.DATA_ONLY_ENDPOINT), archive_to_open_json_codec = resource_opener_codec.Inside(codec.DATA_ONLY_ENDPOINT), remote_place_to_open_json_codec = resource_opener_codec.Place(codec.DATA_ONLY_ENDPOINT) })
local eq = support.eq
local T = {}

-- Calls act(files, entry, destination_address, name, callback) for a file and for a folder with a file in it. was_kept: Whether the
-- originals have to remain.
local function check_transfer(act, was_kept)
	local world = neighbors.new(support)
	local disk = require("folders.disk_folder")({ start_worker_process = support.companions(world.sockets), schedule = world.sockets.schedule, now_ms = world.tools.now_ms, watch_folder = nil })
	local from, to = world.directory(), world.directory()
	from.write("letter.txt", "made-up content")
	assert(support.files.create_directory(from.path .. "/box"))
	from.write("box/inside.txt", "made-up content")
	local reach = { create_read_result_address = addresses.create_read_result_address, create_sibling_address = addresses.create_sibling_address }
	local files = require("pdog.local_file_operations")(disk_addresses, { entry_transfers = disk, reach = reach, folder = disk.get_folder, trash = {}, open_inside = function() end, room = function() end, wake = world.sockets.schedule, now_ms = world.tools.now_ms })
	for name, content_name in pairs({ ["letter.txt"] = "letter.txt", box = "box/inside.txt" }) do
		local entry = { address = disk_addresses.entry_address_from_path(reach, from.path .. "/" .. name), name = name, value = {} }
		local error_message = world.value(function(told)
			return assert(act(files, entry, disk_addresses.folder_address_from_path(reach, to.path), name, function(why) told(results.success(why or "")) end))
		end)
		eq(error_message, "", name)
		eq(support.files.read_file(to.path .. "/" .. content_name), "made-up content", name .. " at the destination")
		eq(support.files.find_file_type(from.path .. "/" .. name) ~= nil, was_kept, name .. " at the source")
	end
	disk.close()
end

function T.a_copy_keeps_the_original()
	check_transfer(function(files, entry, destination, name, callback) return files.copy(entry, destination, name, callback) end, true)
end

function T.a_move_between_file_systems_removes_the_original()
	check_transfer(function(files, entry, destination, name, callback) return files.carry(entry, destination, name, DIFFERENT_FILE_SYSTEM, callback) end, false)
end


-- Calls act(files, disk, box_entry, get_address, world) for the folder "box", which contains the folder "inner" and the file "a". "link" leads to it.
local function with_folder_and_link(act)
	local world = neighbors.new(support)
	local disk = require("folders.disk_folder")({ start_worker_process = support.companions(world.sockets), schedule = world.sockets.schedule, now_ms = world.tools.now_ms, watch_folder = nil })
	local parent_folder = world.directory()
	assert(support.files.create_directory(parent_folder.path .. "/box"))
	assert(support.files.create_directory(parent_folder.path .. "/box/inner"))
	parent_folder.write("box/inner/a", "made-up content")
	assert(support.files.create_link("box", parent_folder.path .. "/link"))
	local reach = { create_read_result_address = addresses.create_read_result_address, create_sibling_address = addresses.create_sibling_address }
	local files = require("pdog.local_file_operations")(disk_addresses, { entry_transfers = disk, reach = reach, folder = disk.get_folder, trash = {}, open_inside = function() end, room = function() end, wake = world.sockets.schedule, now_ms = world.tools.now_ms })
	local function get_address(path) return disk_addresses.entry_address_from_path(reach, parent_folder.path .. "/" .. path) end
	local function get_paths()
		local is_ok, printed = support.run(10, "sh", "-c", 'cd "$1" && find . | sort', "sh", parent_folder.path)
		assert(is_ok, printed)
		return (printed:gsub("\n", " "))
	end
	act(files, disk, { address = get_address("box"), name = "box", value = {} }, get_address, world, parent_folder.path, get_paths)
	disk.close()
end

function T.a_folder_is_copied_into_itself_once()
	for _, destination in ipairs({ "box/inner", "link/inner" }) do
		with_folder_and_link(function(files, _, box, get_address, world, _, get_paths)
			local error_message = world.value(function(told) return assert(files.copy(box, get_address(destination), "box", function(why) told(results.success(why or "")) end)) end)
			eq(error_message, "")
			eq(get_paths(), ". ./box ./box/inner ./box/inner/a ./box/inner/box ./box/inner/box/inner ./box/inner/box/inner/a ./link", destination)
		end)
	end
end

-- The system reports a folder that is mounted at a second place as being on another file system.
function T.a_folder_is_not_moved_into_itself()
	for _, destination in ipairs({ "box", "box/inner", "link", "link/inner" }) do
		with_folder_and_link(function(files, disk, box, get_address, world, parent_path, get_paths)
			local error_message = world.value(function(told) return assert(files.carry(box, get_address(destination), "box", DIFFERENT_FILE_SYSTEM, function(why) told(results.success(why or "")) end)) end)
			eq(error_message, "a folder can't be moved into itself or into a folder inside it")
			eq(get_paths(), ". ./box ./box/inner ./box/inner/a ./link", destination)
			local moved_entries_error = world.value(function(told)
				disk.move_entries(parent_path, parent_path .. "/" .. destination, { { name = "box", version_tag = "", destination_name = "" } }, function(_, why) told(results.success(why)) end)
				return { cancel = function() end }
			end)
			eq(moved_entries_error, "a folder can't be moved into itself or into a folder inside it")
			eq(get_paths(), ". ./box ./box/inner ./box/inner/a ./link", destination)
		end)
	end
end

return T
