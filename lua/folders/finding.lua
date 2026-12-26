-- Finding in a folder and in those in it, wherever it is.
--
--   finding.findable(tools, folder, read_text) -> a finding.Findable(Found) (docs/finding.md). read_text: a files.finding.ReadText for what is written in files; nil: they aren't found by that
--     Found: entry: a folders.Entry. folder_names: the folders in which it is, from the outside in
--     Properties: "title": its name. "is_folder". Of files "size_bytes", "changed_at", "is_program", what is said about them, and "text"
--   finding.list_below(tools, folder) -> a function that tells parts of all that is in it: of each folder what is directly in it, by name, before what is in the folders there
--
-- Links are found, but not followed. A folder in it that can't be listed is a loss.
local file_finding = require("files.finding")
local finding = require("finding.finding")
local folders = require("folders.folder")
local property = require("finding.property")
local results = require("results")

local M = {}

--: local Running = results.Running
--: Found = { entry = folders.Entry, folder_names = List(String) }
--: List_ = Function({ results.Told(results.Part(folders.Entry)) }, { Running })
-- What is left: a folder to be listed, or things of one that are known already, from `at` on. Nothing in it is changed, so that a Part can be asked for its next more than once.
--: Left = { folder_names = List(String), list = Optional(List_), known = List(Found), at = Number, below = Optional(Left) }

-- Files are read one after the other, so with few in a part, what is found is told soon.
local PIECE = 8

function M.list_below(tools, folder)
	--: is(tools, results.Tools); is(folder, folders.Folder)
	local walk = nil
	--: is(walk, Optional(Function({ Left, results.Told(results.Part(Found)) }, { Running })))
	local function part_of(left, losses)
		--: is(left, Optional(Left)); is(losses, List(results.Loss))
		local items, again = {}, walk
		--: is(items, List(Found))
		if left and not left.list then
			for i = left.at, math.min(left.at + PIECE - 1, #left.known) do items[#items + 1] = left.known[i] end
			if left.at + PIECE > #left.known then left = left.below
			else left = { folder_names = left.folder_names, list = nil, known = left.known, at = left.at + PIECE, below = left.below } end
		end
		local next_left = left
		return results.part(items, next_left and again and function(more) return again(next_left, more) end or nil, losses)
	end
	--: is_function(part_of, { Optional(Left), List(results.Loss) }, { results.Result(results.Part(Found)) })
	walk = function(left, told)
		local list, names, none = left.list, left.folder_names, {}
		--: is(none, List(results.Loss))
		if not list then return results.later(tools, told, part_of(left, none)) end
		return list(function(listed)
			--: is(listed, results.Result(results.Part(folders.Entry)))
			if listed.is == "stopped" then return told(listed) end
			if listed.is ~= "done" then
				if #names == 0 then return told(listed) end
				return told(part_of(left.below, { { what = "what is in a folder", content = table.concat(names, "/"), why = results.why(listed) } }))
			end
			local listing = listed.value
			--: is(listing, results.Part(folders.Entry))
			local entries, known, below, list_more = {}, {}, left.below, listing.list_more
			--: is(entries, List(folders.Entry)); is(known, List(Found)); is(below, Optional(Left))
			for i, entry in ipairs(listing.items) do entries[i] = entry end
			table.sort(entries, function(a, b) return a.name < b.name end)
			for i = #entries, 1, -1 do
				local entry = entries[i]
				if entry then
					known[i] = { entry = entry, folder_names = names }
					if entry.is == "folder" then
						local inner = {}
						--: is(inner, List(String))
						for k, name in ipairs(names) do inner[k] = name end
						inner[#inner + 1] = entry.name
						below = { folder_names = inner, list = function(told_inner) return entry.list(told_inner) end, known = {}, at = 1, below = below }
					else continue end
				end
			end
			if list_more then below = { folder_names = names, list = function(hear) return list_more(hear) end, known = {}, at = 1, below = below } end
			told(part_of({ folder_names = names, list = nil, known = known, at = 1, below = below }, listing.losses))
		end)
	end
	local all = walk
	return function(told) return all({ folder_names = {}, list = function(told_first) return folder.list(told_first) end, known = {}, at = 1, below = nil }, told) end
end
--: is_function(M.list_below, { results.Tools, folders.Folder }, { Function({ results.Told(results.Part(Found)) }, { Running }) })

function M.findable(tools, folder, read_text)
	--: is(tools, results.Tools); is(folder, folders.Folder); is(read_text, Optional(file_finding.ReadText))
	return finding.by_asking(M.list_below(tools, folder), function(steps, one, fail, next_)
		--: is(steps, results.Steps); is(one, Found); is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ List(property.Property), Optional(List(property.UnreadText)) }, {}))
		local entry = one.entry
		local own = { property.title(entry.name), { is = "yes or no", name = "is_folder", is_so = entry.is == "folder" } }
		--: is(own, List(property.Property))
		if entry.is ~= "file" then return next_(own, nil) end
		local file = entry.file
		local size, changed_at, is_program = file.size_bytes, file.changed_at_unix_seconds, file.is_program
		if size then own[#own + 1] = { is = "number", name = "size_bytes", number = size } end
		if changed_at then own[#own + 1] = { is = "time", name = "changed_at", unix_seconds = changed_at } end
		if is_program ~= nil then own[#own + 1] = { is = "yes or no", name = "is_program", is_so = is_program } end
		return file_finding.ask_for(steps, file, entry.name, read_text, fail, function(said, unread)
			for _, more in ipairs(said) do own[#own + 1] = more end
			return next_(own, unread)
		end)
	end)
end
--: is_function(M.findable, { results.Tools, folders.Folder, Optional(file_finding.ReadText) }, { finding.Findable(Found) })

return M
