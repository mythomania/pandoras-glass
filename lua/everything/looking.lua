-- Searches all folders that the user has opened, by name and text content (docs/finding.md). A folder without an index is read again for each search. Results are reported as they're found.
--
--   looking.new({ tools, reach, types, roots, read_properties, folder_at, index }) -> find(words, add, ended) -> a Running. words: as in everything.typed_search
--     read_properties: a files.finding.ReadProperties, or nil
--     folder_at(path), index(path): as in everything.file_search. nil: roots have no path, and what a .gitignore leaves out is found as well
--     roots(): the folders. at: the address. name: its display name. folder: the folder itself. path: on the disk, or nil
--     add(things): more results. ended(): the search is complete, or has found MOST results
--     Found: thing; places: the names of its parent folders, outermost first; line: the matching line or property, if the name doesn't match
local days = require("times.days")
local described = require("web.described")
local files = require("files.file")
local file_finding = require("files.finding")
local finding = require("finding.finding")
local folder_finding = require("folders.finding")
local folders = require("folders.folder")
local folder_indexed = require("folders.indexed")
local file_search = require("everything.file_search")
local left_out = require("folders.left_out")
local property = require("finding.property")
local reaching = require("everything.reach")
local results = require("results")
local text_files = require("everything.text_files")
local thing = require("everything.thing")
local typed_search = require("everything.typed_search")
local words_of = require("everything.words")

local M = {}

--: Root = { at = String, name = String, folder = folders.Folder, path = Optional(String) }
--: Found = { thing = thing.Thing, places = List(String), line = Optional(String) }
--: Options = { tools = results.Tools, reach = reaching.Reach, types = described.Types, roots = Function({}, { List(Root) }), read_properties = Optional(file_finding.ReadProperties), folder_at = Optional(left_out.FolderAt), index = Optional(Function({ String }, { Optional(file_search.Place) })) }
--: Look = Function({ String, Function({ List(Found) }, {}), Function({}, {}) }, { results.Running })

-- MOST_BYTES: larger files are assumed not to be written by people. BEGINS: how much is read to check whether a file is text.
local MOST_BYTES, BEGINS = 4 * 2 ^ 20, 4096
-- The maximum number of results. With this many, the user has to refine the search.
local MOST = 300

-- Skips hidden entries, at any depth: those that the system marks as hidden, and names that begin with a dot.
local seen = nil --: is(seen, Optional(Function({ folders.Folder }, { folders.Folder })))
local function without(told)
	--: is(told, results.Told(results.Part(folders.Entry)))
	local function hear(listed)
		--: is(listed, results.Result(results.Part(folders.Entry)))
		if listed.is ~= "done" then return told(listed) end
		local out, more = {}, listed.value.list_more
		--: is(out, List(folders.Entry))
		for _, one in ipairs(listed.value.items) do
			if one.name:sub(1, 1) == "." or one.is_hidden then continue end
			if one.is == "folder" and seen then
				out[#out + 1] = folders.subfolder(one.name, seen(one), { told_by = one.told_by, is_same_as = one.is_same_as, is_same_place = one.is_same_place })
			else out[#out + 1] = one end
		end
		local list_more = nil --: is(list_more, Optional(Function({ results.Told(results.Part(folders.Entry)) }, { results.Running })))
		if more then list_more = function(told_more) return more(without(told_more)) end end
		told(results.part(out, list_more, listed.value.losses))
	end
	--: is(hear, results.Told(results.Part(folders.Entry)))
	return hear
end
--: is_function(without, { results.Told(results.Part(folders.Entry)) }, { results.Told(results.Part(folders.Entry)) })
local function visible(folder)
	--: is(folder, folders.Folder)
	return { list = function(told) return folder.list(without(told)) end, find_one = folder.find_one }
end
--: is_function(visible, { folders.Folder }, { folders.Folder })
seen = visible

local function line_with(text, word)
	--: is(text, String)
	--: is(word, Optional(String))
	local first = word and word:lower()
	if not first then return nil end
	local at = text:lower():find(first, 1, true)
	if not at then return nil end
	local from = at
	while from > 1 and text:byte(from - 1) ~= 10 and at - from < 40 do from = from - 1 end
	while from < at and (text:byte(from) or 0) >= 128 and (text:byte(from) or 0) < 192 do from = from + 1 end
	return words_of.line(text:sub(from, from + 200):gsub("[\192-\255]?[\128-\191]*$", ""))
end
--: is_function(line_with, { String, Optional(String) }, { Optional(String) })

function M.new(o)
	--: is(o, Options)
	local reach = o.reach
	return function(words, add, ended)
		local lines = weak_map() --: is(lines, Map(files.File, String))
		local conditions, sought = typed_search(words)
		-- Only says why a file was found, so any of the properties that fit will do.
		local function line_of(all)
			--: is(all, List(property.Property))
			for _, wanted in ipairs(conditions) do
				local name = wanted.is ~= "not" and wanted.is ~= "any of" and wanted.name or nil
				for _, one in ipairs(all) do
					if name and one.name ~= name or not property.fits({ one }, { wanted }) then continue end
					if one.is == "text" then return line_with(one.text, sought[1]) or words_of.line(one.text:sub(1, 200):gsub("[\192-\255]?[\128-\191]*$", "")) end
					if one.is == "time" then
						local day = days.parts(one.unix_seconds)
						return ("Taken %04d-%02d-%02d"):format(day.year, day.month, day.day)
					end
				end
			end
			return nil
		end
		--: is_function(line_of, { List(property.Property) }, { Optional(String) })
		local reads, read_properties = o.read_properties, nil --: is(read_properties, Optional(file_finding.ReadProperties))
		if reads then
			read_properties = { version = reads.version, read = function(file, name, told)
				return reads.read(file, name, function(read)
					local all = read.is == "done" and read.value or nil
					if all then lines[file] = line_of(all) end
					told(read)
				end)
			end }
		end
		local function read_text(file, _, told)
			--: is(file, files.File)
			--: is(told, results.Told(Optional(results.Content(String))))
			local size = file.size_bytes
			if not size or size > MOST_BYTES then return results.later(o.tools, told, results.done(nil)) end
			local steps = results.steps()
			steps.now(file.read_part({ from_byte = 0, count_bytes = BEGINS }, function(begun)
				if begun.is ~= "done" then return told(begun) end
				local id = text_files.recognized(begun.value, nil, BEGINS)
				if not id then return told(results.done(nil)) end
				steps.now(file.read(function(read)
					if read.is ~= "done" then return told(read) end
					-- What comes later in it can say more.
					local text = text_files.decoded(read.value, text_files.recognized(read.value, nil, nil) or id)
					lines[file] = line_with(text, sought[1])
					told(results.done(text))
				end))
			end))
			return steps.running
		end
		--: is(read_text, file_finding.ReadText)
		local sources, by_name = {}, {}
		--: is(sources, List(finding.Source(folder_finding.Found))); is(by_name, Map(String, Root))
		for i, root in ipairs(o.roots()) do
			local name = tostring(i)
			by_name[name] = root
			local folder_at, path, index = o.folder_at, root.path, o.index
			-- Without a path it's a folder that somebody else shares, and what is around it isn't to be read.
			local walk = folder_finding.findable(o.tools, folder_at and path and left_out.without(o.tools, folder_at, path) or visible(root.folder), read_text, read_properties)
			local place = index and path and index(path)
			sources[i] = { name = name, findable = place and folder_indexed.findable({ tools = o.tools, index = place.index, below = place.below, walk = walk, read_text = read_text, read_properties = read_properties }) or walk }
		end
		local steps, count = results.steps(), 0
		-- An index says that a file fits, but not why.
		local function add_lines(out, entries, next_)
			--: is(out, List(Found)); is(entries, List(folders.Entry)); is(next_, Function({}, {}))
			local at = 0
			local function go_on()
				at = at + 1
				local found, entry = out[at], entries[at]
				if not found or not entry then return next_() end
				local word = sought[1]
				if entry.is ~= "file" or lines[entry.file] or word and entry.name:lower():find(word:lower(), 1, true) then return go_on() end
				local file = entry.file
				local function done()
					found.line = lines[file]
					go_on()
				end
				local function by_text()
					if lines[file] or not word then return done() end
					steps.now(read_text(file, entry.name, function(read) if read.is == "stopped" then return else done() end end))
				end
				if not read_properties then return by_text() end
				steps.now(read_properties.read(file, entry.name, function(read) if read.is == "stopped" then return else by_text() end end))
			end
			go_on()
		end
		--: is_function(add_lines, { List(Found), List(folders.Entry), Function({}, {}) }, {})
		local function heard(told)
			--: is(told, results.Result(results.Part(finding.Arrival(folder_finding.Found))))
			if told.is ~= "done" then return ended() end
			local out, entries = {}, {} --: is(out, List(Found)); is(entries, List(folders.Entry))
			for _, one in ipairs(told.value.items) do
				local root = by_name[one.source_name]
				if one.is == "found" and root then
					local entry, at, places = one.thing.entry, root.at, { root.name }
					--: is(at, String); is(places, List(String))
					for _, name in ipairs(one.thing.folder_names) do at, places[#places + 1] = thing.in_folder(reach, at, name), name end
					local type_ = entry.is == "folder" and "folders.folder.Subfolder" or entry.is == "file" and "folders.folder.PlacedFile" or nil
					if type_ then
						local there = thing.in_folder(reach, at, entry.name)
						local own = { at = there, seen = there, type = type_, name = entry.name, value = {}, can = {} } --: is(own, thing.Thing)
						entries[#entries + 1] = entry
						out[#out + 1] = { thing = own, places = places, line = entry.is == "file" and lines[entry.file] or nil }
					end
				else continue end
			end
			count = count + #out
			local more = told.value.list_more
			add_lines(out, entries, function()
				add(out)
				if more and count < MOST then steps.now(more(heard)) else ended() end
			end)
		end
		--: is(heard, results.Told(results.Part(finding.Arrival(folder_finding.Found))))
		steps.now(finding.all(o.tools, sources).find(conditions, heard))
		return steps.running
	end
end
--: is_function(M.new, { Options }, { Look })

return M
