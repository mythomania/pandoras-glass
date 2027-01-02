-- What is read from inside files, for the Ways and the columns of folders.
--
--   file_property_readers(save_queue, get_path_from_address, get_folder, find_index_of_path, file_system, memory_allocator, event_loop, get_current_unix_seconds, find_app_folder_path, open_image_source) -> FilePropertyReaders. get_path_from_address(at): the path of a file of this computer's
--     disks, or nil. get_folder(path): a folder of the disk. find_index_of_path(path): its index, or nil. save_queue: a files.save_queue
local file_systems = require("files.file_system")
local memories = require("bind.memory")
local app_folders = require("files.app_folders")
local abilities = require("computer.platform_interface")
local executable_facts = require("executable_files.executable_metadata")
local file_finding = require("files.file_search")
local file_search = require("pdog.file_search")
local folders = require("folders.folder")
local left_out = require("folders.ignore_rules")
local pictures = require("image.image_reader")
local property_caches = require("files.file_property_cache")
local readings = require("image.metadata.image_metadata")
local results = require("results")
local savings = require("files.save_queue")
local sources = require("video.media_source")

--: FilePropertyReaders = {
--:   image_metadata_reader = readings.MetadataReader,
--:   executable_metadata_reader = executable_facts.ExecutableMetadataReader,
--:   file_property_reader = file_finding.PropertyReader,
--:   folder_property_value_cache = property_caches.FilePropertyCache,
--: }
return function(save_queue, get_path_from_address, get_folder, find_index_of_path, file_system, memory_allocator, event_loop, get_current_unix_seconds, find_app_folder_path, open_image_source)
	--: is(save_queue, savings.SaveQueue); is(get_path_from_address, Function({ String }, { Optional(String) })); is(get_folder, left_out.GetFolder); is(find_index_of_path, Function({ String }, { Optional(file_search.Place) }))
	--: is(file_system, file_systems.FileSystem); is(memory_allocator, memories.Memory); is(event_loop, results.EventLoop); is(get_current_unix_seconds, Function({}, { Number })); is(find_app_folder_path, Function({ app_folders.AppFolderKind }, { Optional(String), Optional(String) })); is(open_image_source, Function({ sources.MediaSource, pictures.ImageOpenedCallback, Optional(pictures.ImageInfo) }, { pictures.Request }))
	--: returns(FilePropertyReaders)
	local on_disk, disk = { path_of = get_path_from_address }, { at = get_folder }
	local function open_picture(from, told)
		--: is(from, sources.MediaSource); is(told, pictures.ImageOpenedCallback)
		--: returns(pictures.Request)
		return open_image_source(from, told, nil)
	end
	local metadata = require("image.metadata.image_metadata").create_metadata_reader({ memory = memory_allocator, open = open_picture, create_png_chunk = require("draw.png_chunk").create_encoder(memory_allocator).encode_chunk,
		flattened_image_reader = require("image.flattened_reading").create_flattened_image_reader({ now_ms = event_loop.now_ms, schedule = event_loop.schedule, now_unix_seconds = get_current_unix_seconds, memory = memory_allocator }) })
	local executables = executable_facts.new({ file_exists = function(path) return file_system.status(path) ~= nil end })
	local properties = require("pdog.file_properties").chain({ pictures = metadata.property_reader, executables = executables, memory = memory_allocator })
	-- What the columns of folders say of what is inside files, of folders on the disk: from the folder's index where it has read the file, else read a few files at a time and saved
	-- beside the indexes, which only this user can read, as it has names of files.
	local read_names = require("pdog.list_sorting").read_names(require("pdog.list_sorting").FOLDER)
	local cache = find_app_folder_path("cache")
	local values_at = cache and file_system.create_private_directories(cache .. "/columns") and cache .. "/columns/values" or nil
	local disk_worker_tasks, changes = require("files.disk_worker_tasks"), require("search.change_detection")
	-- The stamp that an index has of the file with this mark of a listing, if it's as it is now; "": the mark isn't a file's status on a disk, or the file is too new for a stamp.
	local function stamp_of(mark, unix_seconds)
		--: is(mark, String); is(unix_seconds, Number)
		--: returns(String)
		local worked, status = pcall(function() return (disk_worker_tasks.status_from_text(mark)) end)
		if not worked then status = nil end
		if not status or status.file_type ~= "file" then return "" end
		return changes.stamp_from_metadata(status.mtime + status.mtime_nsec / 1e9, status.size, disk_worker_tasks.version_from_status(status), unix_seconds)
	end
	local values = require("files.file_property_cache").create_file_property_cache({ event_loop = { now_ms = event_loop.now_ms, schedule = event_loop.schedule }, reader = properties, property_names = read_names, max_concurrent_reads = 4, max_cached_files = 100000, max_saved_files = 20000, find_file = function(at, name, give)
		local path = on_disk.path_of(at)
		if not path then return give(nil) end
		disk.at(path).find_entry_by_name(name, function(found)
			--: is(found, results.Result(Optional(folders.Entry)))
			local entry = found.discriminator == "done" and found.value or nil
			give(entry and entry.discriminator == "file" and entry.file or nil)
		end)
	end, read_indexed_properties = function(at, wanted, told)
		local path = on_disk.path_of(at)
		local place = path and find_index_of_path(path)
		if not place then return told(nil) end
		local paths, stamps, now = {}, {}, get_current_unix_seconds()
		for i, one in ipairs(wanted) do paths[i], stamps[i] = one.name, stamp_of(one.version_tag, now) end
		place.index.read_indexed_items(place.below, paths, read_names, function(known)
			if known.discriminator ~= "done" then return told(nil) end
			local found = {}
			for i, one in ipairs(known.value) do if stamps[i] ~= "" and one.stamp == stamps[i] then found[i] = one.properties end end
			told(found)
		end)
	end, cache_storage = values_at and { read = function() return save_queue.read(values_at) end, write = function(bytes) save_queue.replace(values_at, bytes, function() end) end } or nil })
	local out = { image_metadata_reader = metadata, executable_metadata_reader = executables, file_property_reader = properties, folder_property_value_cache = values } --: is(out, FilePropertyReaders)
	return out
end
