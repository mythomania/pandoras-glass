-- The folders that are indexed, and the names in searched folders that aren't.
--
--   indexes({ sys, log, state, settings, properties, notebook_folders }) -> folders: pdog.indexed_folders. names: pdog.file_name_cache. close(). properties: image.metadata.image_metadata's.
local abilities = require("computer.platform_interface")
local folders_on_disk = require("folders.disk_folder")
local file_finding = require("files.file_search")
local own_settings = require("pdog.settings")
local indexed_folders = require("pdog.indexed_folders")
local known_names = require("pdog.file_name_cache")
local note_files = require("pdog.note_files")

--: Indexes = { folders = indexed_folders.IndexedFolders, names = known_names.KnownNames, close = Function({}, {}) }
--: Options = { sys = abilities.Computer, log = Function({ String }, {}), state = String, settings = own_settings.Settings, properties = file_finding.PropertyReader, notebook_folders = Function({}, { List(note_files.Folder) }) }
--: is_data_type(Options)

return function(o)
	--: is(o, Options)
	local sys, log, state, settings, notebook_folders = o.sys, o.log, o.state, o.settings, o.notebook_folders
	local metadata = { properties = o.properties }
	local indexes_at = (sys.find_app_folder_path("cache") or state) .. "/indexes"
	-- Its process has low priority, and is only there once a folder is indexed.
	local slow_disk = nil --: is(slow_disk, Optional(folders_on_disk.DiskFolders))
	local function open_indexes()
		local text_files, open_text = require("pdog.text_files"), require("pdog.open_text")
		local limit, room = sys.get_max_watched_folders(), sys.find_free_disk_bytes
		return indexed_folders.new({ keeps_apart = true, tools = { now_ms = sys.now_ms, schedule = sys.schedule, now_unix_seconds = sys.now_unix_seconds }, settings = settings,
			folder_at = function(path)
				local disk = slow_disk or sys.create_disk_folders(true)
				slow_disk = disk
				return disk.get_folder(path)
			end, is_folder = function(path) return sys.files.find_file_type(path) == "dir" end, open_index = sys.open_index, place_of = function(path, directory) return sys.get_storage_properties(path, directory) end,
			prepare = function()
				local there, why = sys.files.create_private_directories(indexes_at)
				return not there and "Can't create " .. indexes_at .. ": " .. tostring(why) or nil
			end, directory = indexes_at, list_files = function()
				local names = {}
				for i, one in ipairs(sys.files.find_file_type(indexes_at) == "dir" and sys.files.list_directory(indexes_at) or {}) do names[i] = one.name end
				return names
			end, remove_file = function(name) sys.files.remove_file_or_link(indexes_at .. "/" .. name) end, size_of = function(name)
				local there = sys.files.status(indexes_at .. "/" .. name)
				return there and there.size or 0
			end, power = sys.find_power_supply(), room = function() return room(indexes_at) end,
			-- Other programs need them as well: at most a quarter of what the system allows all together.
			most_followed = limit and math.min(20000, math.floor(limit / 4)) or 20000,
			read_text = function(bytes)
				if not text_files.is_text(bytes) then return nil, "binary" end
				local text = text_files.read(bytes)
				return text, text and "" or "encoded"
			end, most_searched = open_text.MOST_BYTES, read_properties = metadata.properties, log = log })
	end
	local indexes = open_indexes()

	-- The names in searched folders that have no index, kept in memory.
	local names = known_names.new({ tools = { now_ms = sys.now_ms, schedule = sys.schedule, now_unix_seconds = sys.now_unix_seconds },
		listing = sys.set_frequent_garbage_collection, titled = function(path)
			for _, one in ipairs(notebook_folders()) do if one.path == path then return require("pdog.note_files").titled(one) end end
			return nil
		end })
	local made = { folders = indexes, names = names, close = function()
		indexes.close()
		if slow_disk then slow_disk.close() end
	end } --: is(made, Indexes)
	return made
end
