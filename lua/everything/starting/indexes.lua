-- The folders that are indexed, and the names in searched folders that aren't.
--
--   indexes({ sys, log, state, settings, properties, notebook_folders, listing }) -> folders: everything.indexed_folders. names: everything.known_names. close(). properties: picture.metadata.reading's. listing(so): names are being read, or no more
return function(o)
	local sys, log, state, settings, notebook_folders = o.sys, o.log, o.state, o.settings, o.notebook_folders
	local metadata = { properties = o.properties }
	local indexes_at = (sys.own_path("cache") or state) .. "/indexes"
	-- Its process has low priority, and is only there once a folder is indexed.
	local slow_disk, indexes
	do
		local text_files, open_text = require("everything.text_files"), require("everything.open_text")
		local limit = sys.most_followed()
		indexes = require("everything.indexed_folders").new({ keeps_apart = true, tools = { now_ms = sys.now_ms, wake = sys.wake, unix_time = sys.unix_time }, settings = settings,
			folder_at = function(path)
				slow_disk = slow_disk or sys.disk_folders(true)
				return slow_disk.at(path)
			end, is_folder = function(path) return sys.files.kind(path) == "dir" end, open_index = sys.open_index, place_of = function(path, directory) return sys.place_of(path, directory) end,
			prepare = function()
				local there, why = sys.files.make_private(indexes_at)
				return not there and "Can't create " .. indexes_at .. ": " .. tostring(why) or nil
			end, directory = indexes_at, list_files = function()
				local names = {}
				for i, one in ipairs(sys.files.kind(indexes_at) == "dir" and sys.files.list(indexes_at) or {}) do names[i] = one.name end
				return names
			end, remove_file = function(name) sys.files.remove(indexes_at .. "/" .. name) end, size_of = function(name)
				local there = sys.files.status(indexes_at .. "/" .. name)
				return there and there.size or 0
			end, power = sys.power(), room = function() return sys.room(indexes_at) end,
			-- Other programs need them as well: at most a quarter of what the system allows all together.
			most_followed = limit and math.min(20000, math.floor(limit / 4)) or 20000,
			read_text = function(bytes)
				if not text_files.is_text(bytes) then return nil, "binary" end
				local text = text_files.read(bytes)
				return text, text and "" or "encoded"
			end, most_searched = open_text.MOST_BYTES, read_properties = metadata.properties, log = log })
	end

	-- The names in searched folders that have no index, kept in memory.
	local names = require("everything.known_names").new({ tools = { now_ms = sys.now_ms, wake = sys.wake, unix_time = sys.unix_time },
		listing = o.listing, titled = function(path)
			for _, one in ipairs(notebook_folders()) do if one.path == path then return require("everything.note_files").titled(one) end end
			return nil
		end })
	return { folders = indexes, names = names, close = function()
		indexes.close()
		if slow_disk then slow_disk.close() end
	end }
end
