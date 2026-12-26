-- Searching for a text in many documents.
--
--   searching.find(tools, folder, search, told): the files of a folder and of those in it, one after the other, in the order of their names. They come in parts, each as soon as something is found, and only what is asked for is read
--     search: wanted, ignores_case: as in document.find. reader: what reads them. format_of(name): the format of a file with this name, or nil if it isn't to be looked at
--       most_bytes: larger files are told as "not searched"
--   searching.by_name(formats) -> a format_of that goes by the end of the name
--   Each is, by `is`:
--     "found": document, and all passages in it. "not searched": why. placed: the file, as a folder has it. folder_names: the folders in which it is, from the outside in
--
-- There is no index: each search reads everything again. Links aren't followed. What stands in pictures isn't found, unless the reader reads them.
local documents = require("documents.document")
local folders = require("folders.folder")
local results = require("results")

local M = {}

--: Search = { wanted = String, ignores_case = Boolean, reader = documents.Reader, format_of = Function({ String }, { Optional(documents.Format) }), most_bytes = Number }
--: Found = { is = "found", placed = folders.PlacedFile, folder_names = List(String), document = documents.Document, passages = List(documents.Passage) }
--: NotSearched = { is = "not searched", placed = folders.PlacedFile, folder_names = List(String), why = String }
--: SearchResult = OneOf(Found, NotSearched)
--: Waiting = { entry = folders.Entry, folder_names = List(String) }

function M.by_name(formats)
	--: is(formats, List(documents.Format))
	return function(name)
		--: is(name, String)
		local ending = (name:match("%.([^.]+)$") or ""):lower()
		for _, one in ipairs(formats) do if ending ~= "" and one.file_extension == ending then return one end end
		return nil
	end
end
--: is_function(M.by_name, { List(documents.Format) }, { Function({ String }, { Optional(documents.Format) }) })

function M.find(tools, folder, search, told)
	--: is(tools, results.Tools); is(folder, folders.Folder); is(search, Search); is(told, results.Told(results.Part(SearchResult)))
	if search.wanted == "" then return results.later(tools, told, results.failed("there is nothing to search for")) end
	-- The entries of a folder, before those that are waiting already.
	local function with(entries, folder_names, waiting)
		--: is(entries, List(folders.Entry)); is(folder_names, List(String)); is(waiting, List(Waiting))
		local all = {}
		--: is(all, List(Waiting))
		table.sort(entries, function(a, b) return a.name < b.name end)
		for i, entry in ipairs(entries) do all[i] = { entry = entry, folder_names = folder_names } end
		for i = 1, #waiting do all[#all + 1] = waiting[i] end
		return all
	end
	--: is_function(with, { List(folders.Entry), List(String), List(Waiting) }, { List(Waiting) })
	local go_on = nil
	--: is(go_on, Optional(Function({ List(Waiting), results.Told(results.Part(SearchResult)) }, { results.Running })))
	-- waiting is copied by whoever changes it, as the same part can be asked for twice.
	local function look(given, hear)
		--: is(given, List(Waiting)); is(hear, results.Told(results.Part(SearchResult)))
		local steps, waiting, at = results.steps(), given, 0
		local function next_one()
			if steps.is_stopped() then return hear({ is = "stopped" }) end
			at = at + 1
			local one = waiting[at]
			if not one then return hear(results.part({}, nil)) end
			local entry, folder_names = one.entry, one.folder_names
			local function rest()
				local left = {}
				--: is(left, List(Waiting))
				for i = at + 1, #waiting do left[#left + 1] = waiting[i] end
				return left
			end
			--: is_function(rest, {}, { List(Waiting) })
			local function tell(result)
				--: is(result, SearchResult)
				local left, again = rest(), go_on
				hear(results.part({ result }, #left > 0 and again and function(more) return again(left, more) end or nil))
			end
			--: is_function(tell, { SearchResult }, {})
			if entry.is == "folder" then
				steps.now(results.list_all(entry.list, function(listed)
					--: is(listed, results.Result(List(folders.Entry)))
					if listed.is ~= "done" then return hear(listed) end
					local names = {}
					--: is(names, List(String))
					for i, name in ipairs(folder_names) do names[i] = name end
					names[#names + 1] = entry.name
					waiting, at = with(listed.value, names, rest()), 0
					next_one()
				end))
			elseif entry.is == "file" then
				local format = search.format_of(entry.name)
				if not format then return tools.wake(next_one, tools.now_ms()) end
				local function skip(why)
					--: is(why, String)
					local result = { is = "not searched", placed = entry, folder_names = folder_names, why = why } --: is(result, SearchResult)
					tell(result)
				end
				--: is_function(skip, { String }, {})
				local size = entry.file.size_bytes
				if not size then return skip("nobody knows how large it is") end
				if size > search.most_bytes then return skip("it's too large") end
				steps.now(entry.file.read(function(content)
					if content.is == "stopped" then return hear(content) end
					if content.is ~= "done" then return skip(results.why(content)) end
					steps.now(search.reader.read({ content = content.value, format = format }, function(read)
						if read.is == "stopped" then return hear(read) end
						if read.is ~= "done" then return skip(results.why(read)) end
						local document = read.value.value
						local passages = documents.find(document.blocks, search.wanted, search.ignores_case)
						if #passages == 0 then return next_one() end
						local result = { is = "found", placed = entry, folder_names = folder_names, document = document, passages = passages } --: is(result, SearchResult)
						tell(result)
					end))
				end))
			else tools.wake(next_one, tools.now_ms()) end
		end
		--: is_function(next_one, {}, {})
		next_one()
		return steps.running
	end
	--: is_function(look, { List(Waiting), results.Told(results.Part(SearchResult)) }, { results.Running })
	go_on = look
	local steps = results.steps()
	steps.now(results.list_all(folder.list, function(listed)
		--: is(listed, results.Result(List(folders.Entry)))
		if listed.is ~= "done" then return told(listed) end
		local none, names = {}, {}
		--: is(none, List(Waiting)); is(names, List(String))
		steps.now(look(with(listed.value, names, none), told))
	end))
	return steps.running
end
--: is_function(M.find, { results.Tools, folders.Folder, Search, results.Told(results.Part(SearchResult)) }, { results.Running })

return M
