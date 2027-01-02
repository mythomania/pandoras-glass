-- The files of a folder with their tags as TMSU keeps them, in a database beside them. The files stay where they are, and TMSU knows them by their paths.
--
--   tmsu({ tools, program, place, folder, name_new_file }) -> a collection.Collection
--     program: tmsu, as linux.commands opens it. place: where to run it, with write access, and folder: the same as a folder.Folder. It has the database (.tmsu/db) in it already
--     name_new_file(properties) -> what a new file is called in the folder; nil: none can be added
--
-- All files below the folder are in the collection, also those that TMSU doesn't know as they have no tags, but none in ".tmsu". What a tag implies is a property as well; it
-- can't be removed as long as the other is there. A File from here has the tags as its properties (files.text_properties: "red" is a tag, and what TMSU
-- writes as "year=2015" a property with that name) and not what the folder itself says about it.
-- A file that is in several places there is found by the tags of each, told once, and then has those of the place that it was found at.
-- TMSU keeps texts without control characters, and any number of them for a name. Tags belong to a path: if a file is renamed past TMSU, they are lost until somebody runs
-- `tmsu repair`, and what comes to that path has them. If a file is deleted here, its tags go, too.
local collections = require("files.collection")
local commands = require("commands.process_runner")
local files = require("files.file")
local folders = require("folders.folder")
local named_texts = require("files.text_properties")
local property = require("search.property")
local places = require("commands.path_capabilities")
local placing = require("collections.add_to_folder")
local results = require("results")
local running = require("repositories.command_queue")
local tmsu = require("commands.made.tmsu")
local search_folding = require("unicode.search_folding")
local words = require("commands.argument_list")

--: Options = { tools = results.EventLoop, program = commands.Program, place = places.PathCapability, folder = folders.Folder, name_new_file = Optional(placing.NameNewFile) }
--: local Nothing = results.NoValue
--: local Running = results.Operation
--: Known = { path = String, placed = folders.FileEntry }
--: local Fail = Function({ results.ErrorResult }, {})
--: local Tags = Map(String, List(named_texts.StoredProperty))

local OWN, TAG = ".tmsu", property.names.tag
-- So many bytes of paths are asked about at once; Linux takes at least 128 KiB for all arguments.
local MOST_BYTES = 60000

-- As TMSU reads it: "\" before any character is that character, and "=", spaces and what queries are made of mean something without.
local function escaped(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("[^%w\128-\255]", "\\%0"))
end
local function written(one)
	--: is(one, named_texts.StoredProperty)
	--: returns(String)
	if one.text == "" then return escaped(one.name) end
	return escaped(one.name) .. "=" .. escaped(one.text)
end
local function read_tag(line)
	--: is(line, String)
	--: returns(named_texts.StoredProperty)
	local before, text, is_value, at = "", "", false, 1
	while at <= #line do
		local one = line:sub(at, at)
		if one == "\\" then
			at = at + 1
			text = text .. line:sub(at, at)
		elseif one == "=" and not is_value then before, text, is_value = text, "", true else text = text .. one end
		at = at + 1
	end
	if is_value then return { name = before, text = text } end
	return { name = text, text = "" }
end

return function(options)
	--: is(options, Options)
	local tools, folder = options.tools, options.folder
	local runner = running.new({ event_loop = tools, program = options.program, working_directory = options.place, environment = { "TMSU_DB=" .. OWN .. "/db" },
		-- What went while it was being asked about, and SQLite's words for another program that writes.
		is_busy_message = function(said) return said:find("no such file", 1, true) ~= nil or said:find("database is locked", 1, true) ~= nil end })
	local M, originals = {}, weak_map()
	--: is(originals, Map(files.File, files.File))

	-- next_ gets all files below it, by path. is_wanted(path): whether to look into this folder
	local function walk(steps, at, prefix, is_wanted, found, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(at, folders.Folder)
		--: is(prefix, String)
		--: is(is_wanted, Function({ String }, { Boolean }))
		--: is(found, Map(String, folders.FileEntry))
		--: is(fail, Fail)
		--: is(next_, Function({}, {}))
		--: returns()
		steps.set_current_operation(results.list_all_ignoring_data_losses(at.list, function(listed)
			--: is(listed, results.Result(List(folders.Entry)))
			if listed.discriminator ~= "done" then return fail(listed) end
			local below = {} --: is(below, List(folders.Subfolder))
			local function take(one)
				--: is(one, folders.Entry)
				--: returns()
				if one.discriminator == "file" then
					found[prefix .. one.name] = one
					return
				end
				if one.discriminator ~= "folder" then return end
				if one.name ~= OWN and is_wanted(prefix .. one.name) then below[#below + 1] = one end
			end
			for _, one in ipairs(listed.value) do take(one) end
			local function go_on()
				--: returns()
				local one = table.remove(below)
				if not one then return next_() end
				walk(steps, one, prefix .. one.name .. "/", is_wanted, found, fail, go_on)
			end
			go_on()
		end))
	end

	-- The names in TMSU of which a file must have one to fit, by the first condition that says so, or nil if none does. Queries fold letters, which TMSU doesn't.
	local function needed(steps, conditions, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(conditions, List(property.Condition))
		--: is(fail, Fail)
		--: is(next_, Function({ Optional(List(String)) }, {}))
		--: returns()
		local name, tag = nil, nil
		--: is(name, Optional(String)); is(tag, Optional(String))
		local function look(one)
			--: is(one, property.Condition)
			--: returns()
			if one.discriminator == "not" then return end
			if one.discriminator == "any of" then return end
			if one.discriminator == "text is" and one.name == TAG then
				tag = search_folding.fold_for_search(one.text)
				return
			end
			if one.name ~= TAG then name = one.name end
		end
		for _, one in ipairs(conditions) do if not name and not tag then look(one) end end
		if name then return next_({ name }) end
		if not tag then return next_(nil) end
		running.run_read_only(runner, steps, tmsu.tags.call({ tmsu.tags._1() }), fail, function(output)
			local names = {} --: is(names, List(String))
			for line in output:gmatch("[^\n]+") do
				local own = read_tag(line).name
				if own == TAG or search_folding.fold_for_search(own) == tag then names[#names + 1] = own end
			end
			next_(names)
		end)
	end

	-- The paths that TMSU has with one of these names, or with any if it's nil.
	local function tagged(steps, names, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(names, Optional(List(String)))
		--: is(fail, Fail)
		--: is(next_, Function({ List(String) }, {}))
		--: returns()
		local arguments = { tmsu.files.print0() }
		if names then
			local some = {} --: is(some, List(String))
			for _, one in ipairs(names) do if one ~= "" then some[#some + 1] = escaped(one) end end
			-- Without a wanted it tells all.
			if #some == 0 then return next_({}) end
			arguments[2] = tmsu.files.raw(table.concat(some, " or "))
		end
		running.run_read_only(runner, steps, tmsu.files.call(arguments), function(trouble)
			-- There is no other way to know it: it ends as for any other reason.
			if trouble.discriminator == "failed" and trouble.error_message:find("no such tag '", 1, true) then return next_({}) end
			fail(trouble)
		end, function(output)
			local paths = {} --: is(paths, List(String))
			-- Files outside of the folder begin otherwise.
			for one in output:gmatch("([^%z]*)%z") do
				local path = one:match("^%./(.+)$")
				if path then paths[#paths + 1] = path end
			end
			next_(paths)
		end)
	end

	-- The tags of all these paths.
	local function read_tags(steps, paths, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(paths, List(String))
		--: is(fail, Fail)
		--: is(next_, Function({ Tags }, {}))
		--: returns()
		local found, at = {}, 1
		--: is(found, Tags)
		local function go_on()
			--: returns()
			local first = paths[at]
			if not first then return next_(found) end
			local asked, bytes = { first }, #first
			--: is(asked, List(String))
			at = at + 1
			-- The answer has the paths in it, with some characters written otherwise: such a file is asked about alone.
			local function is_plain(path)
				--: is(path, String)
				--: returns(Boolean)
				return path:find("^[%w%./_ -]+$") ~= nil
			end
			local is_alone = not is_plain(first)
			while not is_alone and bytes < MOST_BYTES do
				local path = paths[at]
				if not path or not is_plain(path) then break end
				asked[#asked + 1], bytes, at = path, bytes + #path + 10, at + 1
			end
			local arguments = { tmsu.tags._1(), tmsu.tags.name(is_alone and "never" or "always") }
			for _, path in ipairs(asked) do arguments[#arguments + 1] = tmsu.tags.raw("./" .. path) end
			running.run_read_only(runner, steps, tmsu.tags.call(arguments), fail, function(output)
				local i, tags = 0, {}
				--: is(tags, List(named_texts.StoredProperty))
				if is_alone then
					found[first] = {}
					i, tags = 1, found[first]
				end
				for line in output:gmatch("([^\n]*)\n") do
					local following = asked[i + 1]
					if not is_alone and following and line == "./" .. following .. ":" then
						found[following] = {}
						i, tags = i + 1, found[following]
					elseif line ~= "" then tags[#tags + 1] = read_tag(line) end
				end
				if i ~= #asked then return fail(results.failed("what TMSU says about its tags can't be understood")) end
				go_on()
			end)
		end
		go_on()
	end

	-- next_ once it's sure that the path still has this file.
	local function look_again(steps, path, file, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(path, String)
		--: is(file, files.File)
		--: is(fail, Fail)
		--: is(next_, Function({}, {}))
		--: returns()
		local found = {} --: is(found, Map(String, folders.FileEntry))
		walk(steps, folder, "", function(on_the_way) return path:sub(1, #on_the_way + 1) == on_the_way .. "/" end, found, fail, function()
			local placed = found[path]
			if not placed or not placed.file.is_same_as(file) then return fail(results.failed(path .. " no longer exists")) end
			next_()
		end)
	end

	local function change(steps, call, fail, next_)
		--: is(steps, results.OperationSequence); is(call, words.Call); is(fail, Fail); is(next_, Function({}, {}))
		--: returns()
		running.run(runner, steps, call, fail, function() next_() end)
	end

	-- file: the folder's own
	function M.file(path, file)
		--: is(path, String)
		--: is(file, files.File)
		--: returns(files.File)
		local function again(told)
			--: is(told, results.ResultCallback(files.File))
			--: returns(results.ResultCallback(files.File))
			return function(result)
			if result.discriminator ~= "done" then return told(result) end
			told(results.success(M.file(path, result.value)))
		end end
		local function known(steps, fail, next_)
			--: is(steps, results.OperationSequence)
			--: is(fail, Fail)
			--: is(next_, Function({ List(named_texts.StoredProperty) }, {}))
			--: returns()
			look_again(steps, path, file, fail, function()
				read_tags(steps, { path }, fail, function(tags) next_(tags[path] or {}) end)
			end)
		end
		-- What of these says the same as the property, or what else has its name.
		local function some_of(tags, this_property, is_same)
			--: is(tags, List(named_texts.StoredProperty))
			--: is(this_property, property.Property)
			--: is(is_same, Boolean)
			--: returns(List(named_texts.StoredProperty))
			local some = {} --: is(some, List(named_texts.StoredProperty))
			for _, one in ipairs(tags) do
				local own = named_texts.property_from_stored_property(one)
				if own.name == this_property.name and named_texts.is_same_property(own, this_property) == is_same then some[#some + 1] = one end
			end
			return some
		end
		local function untag(steps, tags, fail, next_)
			--: is(steps, results.OperationSequence)
			--: is(tags, List(named_texts.StoredProperty))
			--: is(fail, Fail)
			--: is(next_, Function({}, {}))
			--: returns()
			if #tags == 0 then return next_() end
			local arguments = { tmsu.untag.raw("--"), tmsu.untag.raw("./" .. path) }
			for _, one in ipairs(tags) do arguments[#arguments + 1] = tmsu.untag.raw(written(one)) end
			change(steps, tmsu.untag.call(arguments), fail, next_)
		end
		-- is_only: takes the others of this name away
		local function add(this_property, is_only, told)
			--: is(this_property, property.Property)
			--: is(is_only, Boolean)
			--: is(told, results.ResultCallback(Nothing))
			--: returns(Running)
			local new, why = named_texts.stored_property_from_property(this_property)
			if not new then return results.deliver_later(tools, told, results.failed(why or "")) end
			return running.queued(runner, function(steps, tell)
				known(steps, tell, function(tags)
					local function take_others()
						--: returns()
						untag(steps, is_only and some_of(tags, this_property, false) or {}, function(trouble)
							tell({ discriminator = "unclear", error_message = "it has " .. this_property.name .. " now, but maybe also as it was before: " .. results.error_message_from_result(trouble) })
						end, function() tell(results.success_without_value) end)
					end
					if #some_of(tags, this_property, true) > 0 then return take_others() end
					change(steps, tmsu.tag.call({ tmsu.tag.raw("--"), tmsu.tag.raw("./" .. path), tmsu.tag.raw(written(new)) }), tell, take_others)
				end)
			end, told)
		end
		local replace, replace_in_pieces, set_is_program, delete = file.replace, file.replace_in_chunks, file.set_is_program, file.delete_everywhere
		local own = { is_same_as = function(other) return file.is_same_as(originals[other] or other) end, size_bytes = file.size_bytes, changed_at_unix_seconds = file.changed_at_unix_seconds,
			is_program = file.is_program, unpacked_bytes_before_start = file.unpacked_bytes_before_start, data_losses_on_change = file.data_losses_on_change, read = file.read, read_part = file.read_part,
			replace = replace and function(content, told) return replace(content, again(told)) end, is_size_needed_first = file.is_size_needed_first,
			replace_in_chunks = replace_in_pieces and function(coming, told)
				return replace_in_pieces(coming, function(begun)
					if begun.discriminator ~= "done" then return told(begun) end
					local writing = begun.value
					local wrapped = { write = writing.write, cancel = writing.cancel, finish = function(finished) return writing.finish(again(finished)) end } --: is(wrapped, files.FileContentWriter)
					told(results.success(wrapped))
				end)
			end, set_is_program = set_is_program and function(whether, told) return set_is_program(whether, again(told)) end,
			delete_everywhere = delete and function(told)
				return running.queued(runner, function(steps, tell)
					steps.set_current_operation(delete(function(deleted)
						if deleted.discriminator ~= "done" then return tell(deleted) end
						local function forget(paths)
							--: is(paths, List(String))
							--: returns()
							for _, one in ipairs(paths) do
								if one == path then
									return change(steps, tmsu.untag.call({ tmsu.untag.all(), tmsu.untag.raw("./" .. path) }), function(trouble)
										tell({ discriminator = "unclear", error_message = "it was deleted, but TMSU may still have its tags: " .. results.error_message_from_result(trouble) })
									end, function() tell(results.success_without_value) end)
								end
							end
							tell(results.success_without_value)
						end
						tagged(steps, nil, function(trouble) tell({ discriminator = "unclear", error_message = "it was deleted, but TMSU may still have its tags: " .. results.error_message_from_result(trouble) }) end, forget)
					end))
				end, told)
			end,
			list_properties = function(told) return running.queued(runner, function(steps, tell) known(steps, tell, function(tags)
				local properties = {} --: is(properties, List(property.Property))
				for i, one in ipairs(tags) do properties[i] = named_texts.property_from_stored_property(one) end
				tell(results.success(properties))
			end) end, told) end,
			set_property = function(this_property, told) return add(this_property, true, told) end, add_another_property = function(this_property, told) return add(this_property, false, told) end,
			remove_property = function(this_property, told)
				return running.queued(runner, function(steps, tell)
					known(steps, tell, function(tags) untag(steps, some_of(tags, this_property, true), tell, function() tell(results.success_without_value) end) end)
				end, told)
			end } --: is(own, files.File)
		originals[own] = file
		return own
	end

	-- Those that fit, by path.
	--: Described = { file = files.File, properties = List(property.Property), is_shared = Boolean }
	local function find(steps, conditions, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(conditions, List(property.Condition))
		--: is(fail, Fail)
		--: is(next_, Function({ List(Described) }, {}))
		--: returns()
		needed(steps, conditions, fail, function(names) tagged(steps, names, fail, function(paths)
			local found, on_the_way, has_untagged = {}, {}, property.matches_conditions({}, conditions) == true
			--: is(found, Map(String, folders.FileEntry)); is(on_the_way, Set(String))
			if #paths == 0 and not has_untagged then return next_({}) end
			for _, path in ipairs(paths) do
				local up = path:match("^(.*)/")
				while up do
					on_the_way[up] = true
					up = up:match("^(.*)/")
				end
			end
			walk(steps, folder, "", function(path) return has_untagged or on_the_way[path] == true end, found, fail, function()
				local there, is_tagged = {}, {}
				--: is(there, List(String)); is(is_tagged, Set(String))
				for _, path in ipairs(paths) do if found[path] then there[#there + 1], is_tagged[path] = path, true end end
				read_tags(steps, there, fail, function(tags)
					local all = {} --: is(all, List(Described))
					for path, placed in pairs(found) do
						local properties = {} --: is(properties, List(property.Property))
						for i, one in ipairs(tags[path] or {}) do properties[i] = named_texts.property_from_stored_property(one) end
						if (is_tagged[path] or has_untagged) and property.matches_conditions(properties, conditions) then
							all[#all + 1] = { file = M.file(path, placed.file), properties = properties, is_shared = (placed.known_hard_link_count or 1) > 1 }
						end
					end
					next_(all)
				end)
			end)
		end) end)
	end

	local own = { find_items = function(conditions, told)
		return running.queued(runner, function(steps, tell)
			find(steps, conditions, tell, function(all)
				local found, shared = {}, {}
				--: is(found, List(files.File)); is(shared, List(files.File))
				for _, one in ipairs(all) do
					local file, is_known = one.file, false
					if one.is_shared then
						for _, other in ipairs(shared) do is_known = is_known or other.is_same_as(file) end
						if not is_known then shared[#shared + 1] = file end
					end
					if not is_known then found[#found + 1] = file end
				end
				tell(results.success_with_list_page(found, nil))
			end)
		end, told)
	end, list_property_names = function(told)
		return running.queued(runner, function(steps, tell)
			find(steps, {}, tell, function(all)
				local names, seen = {}, {}
				--: is(names, List(String)); is(seen, Set(String))
				for _, one in ipairs(all) do for _, this_property in ipairs(one.properties) do
					if not seen[this_property.name] then names[#names + 1], seen[this_property.name] = this_property.name, true end
				end end
				table.sort(names)
				tell(results.success(names))
			end)
		end, told)
	end } --: is(own, collections.Collection)
	local name_new_file = options.name_new_file
	if name_new_file then
		own.add_file, own.add_file_in_chunks = placing.new({ tools = tools, folder = folder, name_new_file = name_new_file, describe = function(steps, placed, properties, told)
			local file, at = M.file(placed.name, placed.file), 0
			local function go_on()
				--: returns()
				at = at + 1
				local this_property = properties[at]
				local add = file.add_another_property
				if not this_property or not add then return told(results.success(file)) end
				steps.set_current_operation(add(this_property, function(done)
					if done.discriminator ~= "done" then return told(done) end
					go_on()
				end))
			end
			go_on()
		end })
	end
	return own
end
