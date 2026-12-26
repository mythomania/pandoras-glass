-- All files below a folder, found by their own properties: on a disk, by extended attributes.
--
--   of_folder({ tools, folder, name_new_file }) -> a collection.Collection. name_new_file(properties) -> what a new file is called in the folder, which has no other use for
--     it than that; nil: none can be added, but whatever is put in the folder is in the collection
--
-- Each query looks at every file. The Files are the folder's own. One that is in several places there is told once; links aren't followed. Where files can't have properties,
-- they are found by queries for what they don't have.
local collections = require("files.collection")
local files = require("files.file")
local folders = require("folders.folder")
local placing = require("collections.placing")
local property = require("finding.property")
local results = require("results")

--: Options = { tools = results.Tools, folder = folders.Folder, name_new_file = Optional(placing.NameNewFile) }
--: local Running = results.Running
-- What is left to be listed, and what is known of files with several places. Both only grow at their beginning, so that a Part can be asked for its next more than once.
--: Left = { folder = folders.Folder, list_more = Optional(Function({ results.Told(results.Part(folders.Entry)) }, { Running })), below = Optional(Left) }
--: Seen = { file = files.File, before = Optional(Seen) }

local function list(left, seen, told)
	--: is(left, Left)
	--: is(seen, Optional(Seen))
	--: is(told, results.Told(results.Part(files.File)))
	return (left.list_more or left.folder.list)(function(listed)
		if listed.is ~= "done" then return told(listed) end
		local found, rest, list_more = {}, left.below, listed.value.list_more
		--: is(found, List(files.File))
		--: is(rest, Optional(Left))
		if list_more then rest = { folder = left.folder, list_more = list_more, below = rest } end
		for _, entry in ipairs(listed.value.items) do
			local below = nil --: is(below, Optional(folders.Folder))
			if entry.is == "folder" then below = entry elseif entry.is == "file" then
				local file, is_known = entry.file, false
				if (entry.count_places or 1) > 1 then
					local one = seen
					while one and not is_known do is_known, one = one.file.is_same_as(file), one.before end
					if not is_known then seen = { file = file, before = seen } end
				end
				if not is_known then found[#found + 1] = file end
			else below = nil end
			if below then rest = { folder = below, below = rest } end
		end
		local next_left, now_seen = rest, seen
		told(results.part(found, next_left and function(more) return list(next_left, now_seen, more) end))
	end)
end
--: is_function(list, { Left, Optional(Seen), results.Told(results.Part(files.File)) }, { Running })

return function(options)
	--: is(options, Options)
	local tools, folder = options.tools, options.folder
	local function all(told) return list({ folder = folder }, nil, told) end
	--: is_function(all, { results.Told(results.Part(files.File)) }, { Running })
	local function describe(steps, placed, properties, told)
		--: is(steps, results.Steps)
		--: is(placed, folders.PlacedFile)
		--: is(properties, List(property.Property))
		--: is(told, results.Told(files.File))
		local file, at, seen = placed.file, 0, {}
		--: is(seen, Set(String))
		local function go_on()
			at = at + 1
			local this_property = properties[at]
			if not this_property then return told(results.done(file)) end
			local set = file.set_property
			if seen[this_property.name] then set = file.add_another_property end
			if not set then return steps.now(results.later(tools, told, results.failed("files there can't have properties"))) end
			seen[this_property.name] = true
			steps.now(set(this_property, function(done)
				if done.is ~= "done" then return told(done) end
				go_on()
			end))
		end
		--: is_function(go_on, {}, {})
		go_on()
	end
	--: is_function(describe, { results.Steps, folders.PlacedFile, List(property.Property), results.Told(files.File) }, {})
	local own = { find = function(conditions, told) return collections.filter(all, conditions, told) end,
		list_property_names = function(told) return collections.list_names(all, told) end } --: is(own, collections.Collection)
	local name_new_file = options.name_new_file
	if name_new_file then own.add_file, own.add_file_in_pieces = placing.new({ tools = tools, folder = folder, name_new_file = name_new_file, describe = describe }) end
	return own
end
