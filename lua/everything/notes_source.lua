-- The person's notes as a source of the search window (everything.sources): the notebooks that they named, each a notes.notebook.Notebook, asked by what is typed (everything.typed_search).
--
--   notes_source({ id, label, scope, folders, open_notebook, open }) -> a sources.Source
--     folders() -> { path, name } each: the folders that are notebooks now. Read at every search, so that one that is named or taken away counts at once
--     open_notebook(path, name, told): tells the Notebook of that folder. Called once for each, when it's first searched
--     open(path, title): shows the note that is this file. at_of(path) -> its address, by which the row of a note and that of its file are one row: whichever comes first is shown
--   A note is a file in its notebook's folder, and its key the path from there (notes.in_folder), so picking one opens that file.
local notebooks = require("notes.notebook")
local results = require("results")
local sources = require("everything.sources")
local typed_search = require("everything.typed_search")

--: Folder = { path = String, name = String }
--: Options = { id = String, label = String, scope = List(String), folders = Function({}, { List(Folder) }), open_notebook = Function({ String, String, results.Told(notebooks.Notebook) }, { results.Running }), open = Function({ String, String }, {}), at_of = Function({ String }, { String }) }

-- So many notes of each notebook are listed.
local MOST = 20

return function(o)
	--: is(o, Options)
	local known, whys, waiting = {}, {}, {}
	--: is(known, Map(String, notebooks.Notebook)); is(whys, Map(String, String)); is(waiting, Map(String, List(Function({}, {}))))
	local function with(folder, go_on)
		--: is(folder, Folder); is(go_on, Function({}, {}))
		if known[folder.path] or whys[folder.path] then return go_on() end
		local queue = waiting[folder.path]
		if queue then
			queue[#queue + 1] = go_on
			return
		end
		waiting[folder.path] = { go_on }
		o.open_notebook(folder.path, folder.name, function(opened)
			if opened.is == "done" then known[folder.path] = opened.value else whys[folder.path] = results.why(opened) end
			local some = waiting[folder.path] or {}
			waiting[folder.path] = nil
			for _, one in ipairs(some) do one() end
		end)
	end
	--: is_function(with, { Folder, Function({}, {}) }, {})
	return { id = o.id, label = o.label, scope = o.scope, asked = "always", open = function(_)
		return { ask = function(words, add, ended)
			--: is(words, String); is(add, Function({ List(sources.Entry) }, {})); is(ended, Function({ Optional(String) }, {}))
			local folders = words:find("%S") and o.folders() or {}
			local left, troubles, stops, is_stopped = #folders, {}, {}, false
			--: is(troubles, List(String)); is(stops, List(results.Running))
			if left == 0 then
				ended(nil)
				return nil
			end
			local conditions = typed_search(words)
			local function one_ended(name, why)
				--: is(name, String); is(why, Optional(String))
				if why then troubles[#troubles + 1] = name .. ": " .. why end
				left = left - 1
				if left == 0 and not is_stopped then ended(#troubles > 0 and table.concat(troubles, "; ") or nil) end
			end
			--: is_function(one_ended, { String, Optional(String) }, {})
			for _, folder in ipairs(folders) do
				with(folder, function()
					local notebook = known[folder.path]
					if is_stopped then return end
					if not notebook then return one_ended(folder.name, whys[folder.path]) end
					stops[#stops + 1] = sources.found(notebook, conditions, MOST, function(note)
						--: is(note, notebooks.Note)
						local path = folder.path .. "/" .. note.key
						local inside = note.key:match("^(.*)/[^/]*$")
						return { item = { key = o.at_of(path), label = note.title, note = (inside and inside .. " · " or "") .. folder.name, run = function() o.open(path, note.title) end }, fit = nil }
					end, add, function(why) one_ended(folder.name, why) end)
				end)
			end
			return { stop = function()
				is_stopped = true
				for _, one in ipairs(stops) do one.stop() end
			end }
		end }, nil
	end }
end
