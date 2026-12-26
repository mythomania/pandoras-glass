-- All files below a folder, found by their own properties: on a disk, by extended attributes.
--
--   of_folder({ tools, folder, name_new_file }) -> a collection.Collection. name_new_file(properties) -> what a new file is called in the folder, which has no other use for
--     it than that; nil: none can be added, but whatever is put in the folder is in the collection
--
-- Each query looks at every file. The Files are the folder's own. One that is in several places there is told once; links aren't followed, and a folder there that can't be listed is a loss. Where files can't have properties,
-- they are found by queries for what they don't have.
local collections = require("files.collection")
local files = require("files.file")
local finding = require("folders.finding")
local folders = require("folders.folder")
local placing = require("collections.placing")
local property = require("finding.property")
local results = require("results")

--: Options = { tools = results.Tools, folder = folders.Folder, name_new_file = Optional(placing.NameNewFile) }
--: local Running = results.Running
-- What is known of files with several places. It only grows at its beginning, so that a Part can be asked for its next more than once.
--: Seen = { file = files.File, before = Optional(Seen) }

-- list_found: as finding.list_below tells it, and its further parts.
local function list(list_found, seen, told)
	--: is(list_found, Function({ results.Told(results.Part(finding.Found)) }, { Running }))
	--: is(seen, Optional(Seen))
	--: is(told, results.Told(results.Part(files.File)))
	return list_found(function(listed)
		if listed.is ~= "done" then return told(listed) end
		local found, list_more = {}, listed.value.list_more
		--: is(found, List(files.File))
		for _, one in ipairs(listed.value.items) do
			local entry = one.entry
			if entry.is == "file" then
				local file, is_known = entry.file, false
				if (entry.count_places or 1) > 1 then
					local before = seen
					while before and not is_known do is_known, before = before.file.is_same_as(file), before.before end
					if not is_known then seen = { file = file, before = seen } end
				end
				if not is_known then found[#found + 1] = file end
			else continue end
		end
		local now_seen = seen
		told(results.part(found, list_more and function(more) return list(list_more, now_seen, more) end or nil, listed.value.losses))
	end)
end
--: is_function(list, { Function({ results.Told(results.Part(finding.Found)) }, { Running }), Optional(Seen), results.Told(results.Part(files.File)) }, { Running })

return function(options)
	--: is(options, Options)
	local tools, folder = options.tools, options.folder
	local function all(told) return list(finding.list_below(tools, folder), nil, told) end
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
