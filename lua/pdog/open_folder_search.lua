-- Searches all folders that the user has opened, by name and text content (docs/finding.md). In a folder without an index, names are read again for each search, and contents only if the user asks for that. Results are reported as they're found.
--
--   looking.new({ tools, reach, types, roots, read_properties, folder_at, index }) -> find(words, add, ended) -> a Running. words: as in pdog.search_query
--     read_properties: a files.file_search.ReadProperties, or nil
--     names (optional): an pdog.file_name_cache KnownNames, which knows the names in a folder that has no index
--       Whoever gives it says that each root is all of the folder at its path. Only then an index answers for names as well; without it names are listed from the root's folder, which can be less than
--       what is at the path, as with what is shared
--     kind_of (optional): as pdog.search_query takes it
--     titled (optional): things are also found by what they're called, where `names` knows that (its Titled); such a root is asked of `names` although it has an index
--     folder_at(path), index(path): as in pdog.file_search. nil: roots have no path, and what a .gitignore leaves out is found as well
--     roots(): the folders. at: the address. name: its display name. folder: the folder itself. path: on the disk, or nil
--     find's fourth parameter, reads: "names": no file is read; "indexed" or nil: contents only from an index, but conditions such as camera: always read files; "all": all contents. add(things): more results; {}: none by name.
--     find's fifth parameter, only: an Only. The search is then about what is at these paths, and finds of it what it would find without this, having looked at
--       nothing else: the folders on the way are listed, and no other file is read. In a folder with an index it reads these files itself, which finds the same
--       (folders.folder_index). nil: about everything in the folders
--       Only: these: paths of things, each by itself: a folder without what is in it. with_inside: paths of things with all that is in them
--     ended(is_left_out): the search is complete, or has found MOST results. is_left_out: there are contents that "all" would search besides
--     Names come before contents, as reading all files can take long. A name also fits if its path has all words and the name at least one of them, such as "text/editor" or "editor text"
--     Found: thing; places: the names of its parent folders, outermost first; line: the matching line or property, if the name doesn't match
local days = require("times.days")
local described = require("web.type_descriptions")
local files = require("files.file")
local file_finding = require("files.file_search")
local finding = require("search.searchable")
local folder_finding = require("folders.folder_search")
local folders = require("folders.folder")
local folder_indexed = require("folders.folder_index")
local file_search = require("pdog.file_search")
local known_names = require("pdog.file_name_cache")
local left_out = require("folders.ignore_rules")
local property = require("search.property")
local property_kind = require("search.property_type")
local reaching = require("pdog.resource_client")
local results = require("results")
local text_files = require("pdog.text_files")
local thing = require("pdog.resource")
local typed_search = require("pdog.search_query")
local unicode_texts = require("unicode.text_operations")
local words_of = require("pdog.display_text")

local M = {}

--: Root = { at = String, name = String, folder = folders.Folder, path = Optional(String) }
-- rank: how well the name fits: 1 for the same, with or without what is behind its last dot, 2 if it begins with it, 3 if it has all words, 4 if only the path has them, 5 for what isn't found by its name
--: Found = { thing = thing.Resource, places = List(String), line = Optional(String), rank = Number }
-- place: the index that knows the root's names, if there is one. known: the names that are kept of it, if it has no index
--: Walk = { root = Root, list = Function({ results.ResultCallback(results.ListPage(folder_finding.FolderSearchResult)) }, { results.Operation }), place = Optional(file_search.Place), known = Optional(known_names.Known) }
--: Options = { tools = results.EventLoop, reach = reaching.ResourceClient, types = described.TypeDescriptions, roots = Function({}, { List(Root) }), read_properties = Optional(file_finding.PropertyReader), folder_at = Optional(left_out.GetFolder), index = Optional(Function({ String }, { Optional(file_search.Place) })), names = Optional(known_names.KnownNames), titled = Optional(Boolean), kind_of = Optional(Function({ String }, { Optional(property_kind.PropertyType) })) }
--: is_data_type(Options)
--: Only = {
--:   these = List(String),
--:   with_inside = List(String),
--: }
--: Look = Function({ String, Function({ List(Found) }, {}), Function({ Boolean }, {}), Optional(String), Optional(Only) }, { results.Operation })
-- What of a folder a search is about. is_meant: the folder itself, as an entry. all: and everything in it. below: by name, what of each of these entries
--: Wanted = {
--:   is_meant = Boolean,
--:   all = Boolean,
--:   below = Map(String, Wanted),
--: }
-- The part of MOST that names can take, so that some is left for contents.
local MOST_NAMES = 200
-- So many names are taken from an index for one search: with more that have a word, the text is too short to say which are meant.
local MOST_KEYS = 5000

-- MOST_BYTES: larger files are assumed not to be written by people. BEGINS: how much is read to check whether a file is text.
local MOST_BYTES, BEGINS = 4 * 2 ^ 20, 4096
-- The maximum number of results. With this many, the user has to refine the search.
local MOST = 300

-- Skips hidden entries, at any depth: those that the system marks as hidden, and names that begin with a dot.
local seen = nil --: is(seen, Optional(Function({ folders.Folder }, { folders.Folder })))
local function without(told)
	--: is(told, results.ResultCallback(results.ListPage(folders.Entry)))
	--: returns(results.ResultCallback(results.ListPage(folders.Entry)))
	local function hear(listed)
		--: is(listed, results.Result(results.ListPage(folders.Entry)))
		if listed.discriminator ~= "done" then return told(listed) end
		local out, more = {}, listed.value.list_more
		--: is(out, List(folders.Entry))
		for _, one in ipairs(listed.value.items) do
			if one.name:sub(1, 1) == "." or one.is_hidden then continue end
			if one.discriminator == "folder" and seen then
				out[#out + 1] = folders.subfolder_from_folder(one.name, seen(one), { changed_at_unix_seconds = one.changed_at_unix_seconds, entity_tag = one.entity_tag, is_same_as = one.is_same_as, has_same_path = one.has_same_path })
			else out[#out + 1] = one end
		end
		local list_more = nil --: is(list_more, Optional(Function({ results.ResultCallback(results.ListPage(folders.Entry)) }, { results.Operation })))
		if more then list_more = function(told_more) return more(without(told_more)) end end
		told(results.success_with_list_page(out, list_more, listed.value.data_losses))
	end
	--: is(hear, results.ResultCallback(results.ListPage(folders.Entry)))
	return hear
end
local function visible(folder)
	--: is(folder, folders.Folder)
	--: returns(folders.Folder)
	return { list = function(told) return folder.list(without(told)) end, find_entry_by_name = folder.find_entry_by_name }
end
seen = visible

-- The part of a folder that `wanted` names. It lists the folder, so what the folder leaves out stays left out. A folder on the way to something is an entry of it
-- as well, as there is no other way to what is in it; whoever asked takes of what is found only what was asked about.
local function only_these(tools, folder, wanted)
	--: is(tools, results.EventLoop); is(folder, folders.Folder); is(wanted, Wanted)
	--: returns(folders.Folder)
	local function some(told)
		--: is(told, results.ResultCallback(results.ListPage(folders.Entry)))
		--: returns(results.ResultCallback(results.ListPage(folders.Entry)))
		local function hear(listed)
			--: is(listed, results.Result(results.ListPage(folders.Entry)))
			if listed.discriminator ~= "done" then return told(listed) end
			local out, more = {}, listed.value.list_more --: is(out, List(folders.Entry))
			for _, one in ipairs(listed.value.items) do
				local below = wanted.below[one.name]
				if not below then continue end
				if below.all or below.is_meant and one.discriminator ~= "folder" then out[#out + 1] = one
				elseif one.discriminator == "folder" then
					-- A folder that is meant by itself isn't listed.
					local empty = { list = function(hear) return results.deliver_later(tools, hear, results.success_with_list_page({}, nil, {})) end, find_entry_by_name = one.find_entry_by_name } --: is(empty, folders.Folder)
					local inside = next(below.below) and only_these(tools, one, below) or empty
					out[#out + 1] = folders.subfolder_from_folder(one.name, inside, { changed_at_unix_seconds = one.changed_at_unix_seconds, entity_tag = one.entity_tag, is_same_as = one.is_same_as, has_same_path = one.has_same_path })
				else continue end
			end
			local list_more = nil --: is(list_more, Optional(Function({ results.ResultCallback(results.ListPage(folders.Entry)) }, { results.Operation })))
			if more then list_more = function(told_more) return more(some(told_more)) end end
			told(results.success_with_list_page(out, list_more, listed.value.data_losses))
		end
		--: is(hear, results.ResultCallback(results.ListPage(folders.Entry)))
		return hear
	end
	return { list = function(told) return folder.list(some(told)) end, find_entry_by_name = folder.find_entry_by_name }
end

-- What of the folder at `root` these paths name; nil: nothing.
local function wanted_below(top, root, only, with_inside)
	--: is(top, Optional(Wanted)); is(root, String); is(only, List(String)); is(with_inside, Boolean)
	--: returns(Optional(Wanted))
	local base = root:sub(-1) == "/" and root or root .. "/"
	for _, path in ipairs(only) do
		if path:sub(1, #base) ~= base then continue end
		local first = top or { is_meant = false, all = false, below = {} } --: is(first, Wanted)
		local at = first
		for name in path:sub(#base + 1):gmatch("[^/]+") do
			local below = at.below
			local next_ = below[name] or { is_meant = false, all = false, below = {} } --: is(next_, Wanted)
			below[name] = next_
			at = below[name]
		end
		if at ~= first then top, at.is_meant, at.all = first, true, at.all or with_inside end
	end
	return top
end

local function line_with(text, word)
	--: is(text, String)
	--: is(word, Optional(String))
	--: returns(Optional(String))
	local first = word and word:lower()
	if not first then return nil end
	local at = text:lower():find(first, 1, true)
	if not at then return nil end
	local from = at
	while from > 1 and text:byte(from - 1) ~= 10 and at - from < 40 do from = from - 1 end
	while from < at and (text:byte(from) or 0) >= 128 and (text:byte(from) or 0) < 192 do from = from + 1 end
	return words_of.line(text:sub(from, from + 200):gsub("[\192-\255]?[\128-\191]*$", ""))
end

local function has_all(text, words)
	--: is(text, String); is(words, List(String))
	--: returns(Boolean)
	for _, word in ipairs(words) do if not text:find(word, 1, true) then return false end end
	return true
end

-- folded: the words as in unicode.text_operations' fold. names: of the folders around it. nil: it doesn't fit
local function rank_of(name, names, folded)
	--: is(name, String); is(names, List(String)); is(folded, List(String))
	--: returns(Optional(Number))
	local own, first = unicode_texts.lowercase_ascii(name), folded[1]
	if not first then return nil end
	local whole = table.concat(folded, " ")
	-- A file that is called as the text is that one, whatever kind of file it is: "notes" is "notes.txt".
	if own == whole or own:match("^(.+)%.[^./ ]*$") == whole then return 1 end
	if has_all(own, folded) then return own:sub(1, #first) == first and 2 or 3 end
	local is_in_name = false
	for _, word in ipairs(folded) do is_in_name = is_in_name or own:find(word:match("[^/]*$") or word, 1, true) ~= nil end
	if not is_in_name then return nil end
	return has_all(unicode_texts.lowercase_ascii(table.concat(names, "/")) .. "/" .. own, folded) and 4 or nil
end

function M.new(o)
	--: is(o, Options)
	--: returns(Look)
	local reach = o.reach
	return function(words, add, told_end, reads_what, only)
		--: is(told_end, Function({ Boolean }, {})); is(reads_what, Optional(String)); is(only, Optional(Only))
		local lines = weak_map() --: is(lines, Map(files.File, String))
		local conditions, sought = typed_search(words, o.kind_of)
		-- Only says why a file was found, so any of the properties that fit will do.
		local function line_of(all)
			--: is(all, List(property.Property))
			--: returns(Optional(String))
			for _, wanted in ipairs(conditions) do
				local name = wanted.discriminator ~= "not" and wanted.discriminator ~= "any of" and wanted.name or nil
				for _, one in ipairs(all) do
					if name and one.name ~= name or not property.matches_conditions({ one }, { wanted }) then continue end
					if one.discriminator == "text" then return line_with(one.text, sought[1]) or words_of.line(one.text:sub(1, 200):gsub("[\192-\255]?[\128-\191]*$", "")) end
					if one.discriminator == "time" then
						local day = days.date_and_time_from_clock(one.unix_seconds)
						return ("Taken %04d-%02d-%02d"):format(day.year, day.month, day.day)
					end
				end
			end
			return nil
		end
		local reads, read_properties = o.read_properties, nil --: is(read_properties, Optional(file_finding.PropertyReader))
		if reads then
			read_properties = { reader_version = reads.reader_version, read_properties = function(file, name, told)
				return reads.read_properties(file, name, function(read)
					local all = read.discriminator == "done" and read.value or nil
					if all then lines[file] = line_of(all) end
					told(read)
				end)
			end }
		end
		local function read_text(file, _, told)
			--: is(file, files.File)
			--: is(told, results.ResultCallback(Optional(results.Content(String))))
			local size = file.size_bytes
			if not size or size > MOST_BYTES then return results.deliver_later(o.tools, told, results.success(nil)) end
			local steps = results.create_operation_sequence()
			steps.set_current_operation(file.read_part({ from_byte = 0, byte_count = BEGINS }, function(begun)
				if begun.discriminator ~= "done" then return told(begun) end
				local id = text_files.recognized(begun.value, nil, BEGINS)
				if not id then return told(results.success(nil)) end
				steps.set_current_operation(file.read(function(read)
					if read.discriminator ~= "done" then return told(read) end
					-- What comes later in it can say more.
					local text = text_files.decoded(read.value, text_files.recognized(read.value, nil, nil) or id)
					lines[file] = line_with(text, sought[1])
					told(results.success(text))
				end))
			end))
			return steps.operation
		end
		--: is(read_text, file_finding.ReadText)
		-- The words that a name can have. `sought` also has the values that are typed for one property, such as the "x100" of camera:x100, which no name answers for.
		local plain = {} --: is(plain, List(String))
		for _, one in ipairs(conditions) do if one.discriminator == "text has" then if not one.name then plain[#plain + 1] = one.text end else continue end end
		-- Whether some word is about more than names.
		local has_conditions = #conditions > #plain
		local reads_all, only_names, is_left_out = reads_what == "all" or has_conditions, reads_what == "names", false --: is(is_left_out, Boolean)
		local function ended() told_end(is_left_out) end
		local sources, by_name, walks, all_indexed = {}, {}, {}, true
		--: is(sources, List(finding.NamedSource(folder_finding.FolderSearchResult))); is(by_name, Map(String, Root)); is(walks, List(Walk)); is(all_indexed, Boolean)
		for i, root in ipairs(o.roots()) do
			local name = tostring(i)
			by_name[name] = root
			local folder_at, path, index, names = o.folder_at, root.path, o.index, o.names
			-- Without a path it's a folder that somebody else shares, and what is around it isn't to be read.
			local shown, rules = visible(root.folder), nil --: is(rules, Optional(left_out.GetIgnoreRulesText))
			local among = only and path and wanted_below(wanted_below(nil, path, only.these, false), path, only.with_inside, true) or nil
			if only and not among then continue end
			if folder_at and path then shown, rules = left_out.create_filtered_folder(o.tools, folder_at, path) end
			if among then shown = only_these(o.tools, shown, among) end
			local walk = folder_finding.create_searchable_source(o.tools, shown, read_text, read_properties)
			local place = index and path and index(path)
			-- An index and the kept names answer for the whole folder: a part of it is read.
			local asked = not among and place or nil
			walks[#walks + 1] = { root = root, list = folder_finding.create_recursive_lister(o.tools, shown), place = asked, known = not among and names and path and (not place or o.titled and names.is_titled(path)) and names.of(path, shown, rules) or nil }
			if not place then
				all_indexed = false
				if not reads_all then
					is_left_out = not only_names
					continue
				end
			end
			sources[#sources + 1] = { name = name, searchable_source = place and asked and folder_indexed.create_searchable_source({ event_loop = o.tools, index = place.index, path_prefix = place.below, unindexed_source = walk, read_text = read_text, read_properties = read_properties }) or walk }
		end
		local steps, count, taken = results.create_operation_sequence(), 0, {} --: is(taken, Set(String))
		local folded = {} --: is(folded, List(String))
		for i, word in ipairs(plain) do folded[i] = unicode_texts.lowercase_ascii(word) end
		local function found_of(root, entry, names, rank)
			--: is(root, Root); is(entry, folders.Entry); is(names, List(String)); is(rank, Number)
			--: returns(Optional(Found))
			local at, places = root.at, { root.name } --: is(at, String); is(places, List(String))
			for _, name in ipairs(names) do at, places[#places + 1] = thing.in_folder(reach, at, name), name end
			local type_ = entry.discriminator == "folder" and "folders.folder.Subfolder" or entry.discriminator == "file" and "folders.folder.FileEntry" or nil
			local there = thing.in_folder(reach, at, entry.name)
			if not type_ or taken[there] then return nil end
			taken[there] = true
			local own = { address = there, versioned_address = there, type_name = type_, name = entry.name, value = {}, can = {} } --: is(own, thing.Resource)
			return { thing = own, places = places, line = entry.discriminator == "file" and lines[entry.file] or nil, rank = rank }
		end
		-- The same of a name that is kept. Whether it's a file or something else that isn't a folder shows when it's opened.
		local function found_by_name(root, hit, rank)
			--: is(root, Root); is(hit, known_names.Hit); is(rank, Number)
			--: returns(Optional(Found))
			local at, places = root.at, { root.name } --: is(at, String); is(places, List(String))
			for _, name in ipairs(hit.folder_names) do at, places[#places + 1] = thing.in_folder(reach, at, name), name end
			local there = thing.in_folder(reach, at, hit.name)
			if taken[there] then return nil end
			taken[there] = true
			local own = { address = there, versioned_address = there, type_name = hit.is_folder and "folders.folder.Subfolder" or "folders.folder.FileEntry", name = hit.name, value = {}, can = {} } --: is(own, thing.Resource)
			local found = { thing = own, places = places, line = nil, rank = rank } --: is(found, Found)
			return found
		end
		-- By names alone, one folder after the other.
		local function find_names(next_)
			--: is(next_, Function({}, {}))
			--: returns()
			-- The limit is for each rank, so that a name that is the text isn't left out because many poorer ones came before it.
			local at, counts, by_words = 0, { 0, 0, 0, 0 }, #folded > 0 and not has_conditions
			--: is(counts, List(Number))
			local function next_walk()
				at = at + 1
				local walk = walks[at]
				if not walk or not by_words then return next_() end
				-- An index that is whole knows the names, so the work is for those that fit, not for all that the folder has. What changed since and isn't in it yet is found by its text's search.
				local place = walk.place
				if place and o.names and not walk.known and place.index.get_index_state().has_completed_pass then
					return steps.set_current_operation(place.index.find_paths_by_name_words(place.below, plain, MOST_KEYS, function(listed)
						if listed.discriminator == "stopped" then return end
						if listed.discriminator ~= "done" then return next_walk() end
						local paths, ranks = {}, {} --: is(paths, List(String)); is(ranks, Map(String, Number))
						for _, path in ipairs(listed.value.keys) do
							local names = {} --: is(names, List(String))
							for name in path:gmatch("[^/]+") do names[#names + 1] = name end
							local name = table.remove(names) or ""
							local rank = rank_of(name, names, folded)
							if rank and (counts[rank] or 0) < MOST_NAMES then paths[#paths + 1], ranks[path], counts[rank] = path, rank, (counts[rank] or 0) + 1 end
						end
						if #paths == 0 then return next_walk() end
						steps.set_current_operation(place.index.find_entries_by_paths(place.below, paths, function(fetched)
							if fetched.discriminator == "stopped" then return end
							local out = {} --: is(out, List(Found))
							for _, one in ipairs(fetched.discriminator == "done" and fetched.value or {}) do
								local path = (#one.folder_names > 0 and table.concat(one.folder_names, "/") .. "/" or "") .. one.entry.name
								local found = found_of(walk.root, one.entry, one.folder_names, ranks[path] or 3)
								if found then out[#out + 1] = found end
							end
							if #out > 0 then
								count = count + #out
								add(out)
							end
							next_walk()
						end))
					end))
				end
				-- Names that are kept answer at once.
				local known = walk.known
				local function from_known(own)
					--: is(own, known_names.Known)
					--: returns()
					local out = {} --: is(out, List(Found))
					for _, hit in ipairs(own.find(folded, o.titled)) do
						local rank, title = rank_of(hit.name, hit.folder_names, folded), hit.title
						local by_title = title and rank_of(title, hit.folder_names, folded) or nil
						if by_title and (not rank or by_title < rank) then rank = by_title end
						local found = rank and (counts[rank] or 0) < MOST_NAMES and found_by_name(walk.root, hit, rank)
						if found and rank then out[#out + 1], counts[rank] = found, (counts[rank] or 0) + 1 end
					end
					if #out > 0 then
						count = count + #out
						add(out)
					end
					return next_walk()
				end
				if known and known.is_whole() then return from_known(known) end
				local function heard_names(told)
					--: is(told, results.Result(results.ListPage(folder_finding.FolderSearchResult)))
					if told.discriminator == "stopped" then return end
					if told.discriminator ~= "done" then return next_walk() end
					local out = {} --: is(out, List(Found))
					for _, one in ipairs(told.value.items) do
						local rank = rank_of(one.entry.name, one.folder_names, folded)
						local found = rank and (counts[rank] or 0) < MOST_NAMES and found_of(walk.root, one.entry, one.folder_names, rank)
						if found and rank then out[#out + 1], counts[rank] = found, (counts[rank] or 0) + 1 end
					end
					if #out > 0 then
						count = count + #out
						add(out)
					end
					local more = told.value.list_more
					if more then steps.set_current_operation(more(heard_names)) else next_walk() end
				end
				--: is(heard_names, results.ResultCallback(results.ListPage(folder_finding.FolderSearchResult)))
				-- Walking while the names are listed for the first time would list the folder twice at once.
				if known then return steps.set_current_operation(known.whole(function(is_whole) if is_whole then from_known(known) else steps.set_current_operation(walk.list(heard_names)) end end)) end
				steps.set_current_operation(walk.list(heard_names))
			end
			next_walk()
		end
		-- An index says that a file fits, but not why.
		local function add_lines(out, entries, next_)
			--: is(out, List(Found)); is(entries, List(folders.Entry)); is(next_, Function({}, {}))
			--: returns()
			local at = 0
			local function go_on()
				at = at + 1
				local found, entry = out[at], entries[at]
				if not found or not entry then return next_() end
				local word = sought[1]
				if entry.discriminator ~= "file" or lines[entry.file] or word and entry.name:lower():find(word:lower(), 1, true) then return go_on() end
				local file = entry.file
				local function done()
					found.line = lines[file]
					go_on()
				end
				local function by_text()
					if lines[file] or not word then return done() end
					steps.set_current_operation(read_text(file, entry.name, function(read) if read.discriminator == "stopped" then return else done() end end))
				end
				if not read_properties then return by_text() end
				steps.set_current_operation(read_properties.read_properties(file, entry.name, function(read) if read.discriminator == "stopped" then return else by_text() end end))
			end
			go_on()
		end
		local after_contents = ended
		local function heard(told)
			--: is(told, results.Result(results.ListPage(finding.CombinedSearchResult(folder_finding.FolderSearchResult))))
			if told.discriminator ~= "done" then return after_contents() end
			local out, entries = {}, {} --: is(out, List(Found)); is(entries, List(folders.Entry))
			for _, one in ipairs(told.value.items) do
				local root = by_name[one.source_name]
				if one.discriminator == "found" and root then
					local entry = one.item.entry
					local found = found_of(root, entry, one.item.folder_names, rank_of(entry.name, one.item.folder_names, folded) or 5)
					if found then entries[#entries + 1], out[#out + 1] = entry, found end
				else continue end
			end
			count = count + #out
			local more = told.value.list_more
			add_lines(out, entries, function()
				add(out)
				if more and count < MOST then steps.set_current_operation(more(heard)) else after_contents() end
			end)
		end
		--: is(heard, results.ResultCallback(results.ListPage(finding.CombinedSearchResult(folder_finding.FolderSearchResult))))
		local function find_contents(next_)
			--: is(next_, Function({}, {}))
			--: returns()
			after_contents = next_
			if only_names and #folded > 0 or #sources == 0 then return next_() end
			steps.set_current_operation(finding.combine_sources(o.tools, sources).find_items(conditions, heard))
		end
		if all_indexed then find_contents(function() find_names(ended) end)
		else
			find_names(function()
				if count == 0 then add({}) end
				find_contents(ended)
			end)
		end
		return steps.operation
	end
end

return M
