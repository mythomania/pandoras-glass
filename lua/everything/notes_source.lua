-- The person's notes as a source of the search window (everything.sources): the notebooks that they named, each a notes.notebook.Notebook, asked by what is typed (everything.typed_search).
--
--   notes_source({ id, label, scope, folders, notebooks, open, at_of }) -> a sources.Source
--     folders() -> { path, name } each: the folders that are notebooks now. Read at every search, so that one that is named or taken away counts at once
--     notebooks: everything.kept_notebooks' with, which opens each folder once
--     open(path, title): shows the note that is this file. at_of(path) -> its address, by which the row of a note and that of its file are one row: whichever comes first is shown
--   A note is a file in its notebook's folder, and its key the path from there (notes.in_folder), so picking one opens that file.
local kept_notebooks = require("everything.kept_notebooks")
local notebooks = require("notes.notebook")
local results = require("results")
local sources = require("everything.sources")
local typed_search = require("everything.typed_search")

--: local Folder = kept_notebooks.Folder
--: Options = { id = String, label = String, scope = List(String), folders = Function({}, { List(Folder) }), notebooks = kept_notebooks.With, open = Function({ String, String }, {}), at_of = Function({ String }, { String }) }

-- So many notes of each notebook are listed.
local MOST = 20

return function(o)
	--: is(o, Options)
	local with = o.notebooks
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
				with(folder, function(notebook, trouble)
					if is_stopped then return end
					if not notebook then return one_ended(folder.name, trouble) end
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
