-- The unfinished tasks that are written in the person's notes, as a source of the search window (everything.sources). Picking one opens its note.
--
--   task_source({ id, label, scope, folders, notebooks, open, at_of }) -> a sources.Source: all as everything.notes_source has them
--   Nothing knows the tasks of a notebook without reading its notes, so only the notes that have the typed words are read, the first MOST_NOTES of each notebook, and of their
--   tasks those are listed whose own text has the words.
local kept_notebooks = require("everything.kept_notebooks")
local notebooks = require("notes.notebook")
local results = require("results")
local sources = require("everything.sources")
local texts = require("unicode.texts")
local typed_search = require("everything.typed_search")

--: local Folder = kept_notebooks.Folder
--: Options = { id = String, label = String, scope = List(String), folders = Function({}, { List(Folder) }), notebooks = kept_notebooks.With, open = Function({ String, String }, {}), at_of = Function({ String }, { String }) }

local MOST_NOTES, MOST = 30, 20

return function(o)
	--: is(o, Options)
	-- The tasks of one notebook that fit. ended(why) once, unless it's stopped.
	local function ask_one(notebook, folder, words, add, ended)
		--: is(notebook, notebooks.Notebook); is(folder, Folder); is(words, String); is(add, Function({ List(sources.Entry) }, {})); is(ended, Function({ Optional(String) }, {}))
		local steps = results.steps()
		local read, count = 0, 0
		local folded = {} --: is(folded, List(String))
		for word in words:gmatch("%S+") do folded[#folded + 1] = texts.fold(word) end
		local function tasks_of(notes, at, go_on)
			--: is(notes, List(notebooks.Note)); is(at, Number); is(go_on, Function({}, {}))
			local note = notes[at]
			if not note or read >= MOST_NOTES or count >= MOST then return go_on() end
			read = read + 1
			steps.now(note.read(function(page)
				if steps.is_stopped() then return end
				-- A note that can't be read has no tasks to show; the notes source says what is wrong with it.
				local out = {} --: is(out, List(sources.Entry))
				for _, one in ipairs(page.is == "done" and page.value.tasks or {}) do
					local task = one.task
					local fit = not task.is_done and count < MOST and sources.fit(task.title, folded) or nil
					if fit then
						count = count + 1
						local path = folder.path .. "/" .. note.key
						out[#out + 1] = { item = { key = "task " .. o.at_of(path) .. " " .. task.key, label = task.title, note = "Task · " .. note.title .. " · " .. folder.name, run = function() o.open(path, note.title) end }, fit = fit }
					end
				end
				if #out > 0 then add(out) end
				tasks_of(notes, at + 1, go_on)
			end))
		end
		--: is_function(tasks_of, { List(notebooks.Note), Number, Function({}, {}) }, {})
		local function hear(part)
			--: is(part, results.Result(results.Part(notebooks.Note)))
			if steps.is_stopped() then return end
			if part.is ~= "done" then return ended(results.why(part)) end
			tasks_of(part.value.items, 1, function()
				local more = part.value.list_more
				if more and read < MOST_NOTES and count < MOST then steps.now(more(hear)) else ended(nil) end
			end)
		end
		--: is(hear, results.Told(results.Part(notebooks.Note)))
		steps.now(notebook.find(typed_search(words), hear))
		return steps.running
	end
	--: is_function(ask_one, { notebooks.Notebook, Folder, String, Function({ List(sources.Entry) }, {}), Function({ Optional(String) }, {}) }, { results.Running })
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
			local function one_ended(name, why)
				--: is(name, String); is(why, Optional(String))
				if why then troubles[#troubles + 1] = name .. ": " .. why end
				left = left - 1
				if left == 0 and not is_stopped then ended(#troubles > 0 and table.concat(troubles, "; ") or nil) end
			end
			--: is_function(one_ended, { String, Optional(String) }, {})
			for _, folder in ipairs(folders) do
				o.notebooks(folder, function(notebook, trouble)
					if is_stopped then return end
					if not notebook then return one_ended(folder.name, trouble) end
					stops[#stops + 1] = ask_one(notebook, folder, words, add, function(why) one_ended(folder.name, why) end)
				end)
			end
			return { stop = function()
				is_stopped = true
				for _, one in ipairs(stops) do one.stop() end
			end }
		end }, nil
	end }
end
