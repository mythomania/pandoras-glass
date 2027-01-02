-- The unfinished tasks that are written in the person's notes, as a source of the search window (pdog.palette_sources). Picking one opens its note.
--
--   task_source({ id, label, scope, folders, look, path_of, read, open, tasks_of }) -> a sources.Source: all as pdog.notes_source has them. tasks_of: note_files.tasks'
--   Nothing knows the tasks of a notebook without reading its notes, so only the note files that the search finds for the typed words are read, the first MOST_NOTES, and of their
--   tasks those are listed whose own text has the words. Nothing that was read is kept.
local looking = require("pdog.open_folder_search")
local keepings = require("notes.notebook_backend")
local note_files = require("pdog.note_files")
local notes_source = require("pdog.notes_source")
local results = require("results")
local sources = require("pdog.palette_sources")
local texts = require("unicode.text_operations")

--: local Folder = note_files.Folder
--: Options = { id = String, label = String, scope = List(String), folders = Function({}, { List(Folder) }), look = looking.Look, path_of = Function({ String }, { Optional(String) }), read = notes_source.Read, open = Function({ String, String }, {}), tasks_of = note_files.TasksOf }
--: is_data_type(Options)

local MOST_NOTES, MOST = 30, 20

local function new(o)
	--: is(o, Options)
	--: returns(sources.Source)
	return { id = o.id, label = o.label, scope = o.scope, activation_condition = "always", open = function(_)
		return { ask = function(words, add, ended)
			--: is(words, String); is(add, Function({ List(sources.Entry) }, {})); is(ended, Function({ Optional(String) }, {}))
			local folders = words:find("%S") and o.folders() or {}
			if #folders == 0 then
				ended(nil)
				return nil
			end
			local folded = {} --: is(folded, List(String))
			for word in words:gmatch("%S+") do folded[#folded + 1] = texts.lowercase_ascii(word) end
			local notes_read, count, reading, is_over, is_stopped, is_told, stops = 0, 0, 0, false, false, false, {}
			--: is(stops, List(results.Operation))
			local function maybe_end()
				--: returns()
				if not is_over or reading > 0 or is_stopped or is_told then return end
				is_told = true
				ended(nil)
			end
			-- With as many as are listed, nothing more is looked for: the work is for what is shown, not for all that is there.
			local function enough()
				--: returns()
				local looked = stops[1]
				if is_over or not looked or notes_read < MOST_NOTES and count < MOST then return end
				looked.cancel()
				is_over = true
				maybe_end()
			end
			local looked = o.look(words, function(found)
				if is_stopped then return end
				local notes = notes_source.notes(folders, o.path_of, found, MOST_NOTES - notes_read)
				notes_read = notes_read + #notes
				local by_folder = {} --: is(by_folder, Map(Folder, List(notes_source.NoteFile)))
				for _, note in ipairs(notes) do
					local some = by_folder[note.folder] or {}
					by_folder[note.folder], some[#some + 1] = some, note
				end
				for folder, some in pairs(by_folder) do
					local paths = {} --: is(paths, List(String))
					for i, note in ipairs(some) do paths[i] = note.from end
					reading = reading + 1
					stops[#stops + 1] = o.read(folder, paths, function(read)
						if is_stopped then return end
						reading = reading - 1
						local out = {} --: is(out, List(sources.Entry))
						for _, note in ipairs(some) do
							local content, at = read.discriminator == "done" and read.value[note.from] or nil, note.found.thing.address
							local said, tasks = nil, {} --: is(said, Optional(String)); is(tasks, List(keepings.RawTask))
							if content then said, tasks = o.tasks_of(folder.kind, note.from, content) end
							local title = said or note_files.title(folder, note.from, content)
							for i, task in ipairs(tasks) do
								local fit = not task.is_done and count < MOST and sources.fit(task.title, folded) or nil
								if fit then
									count = count + 1
									out[#out + 1] = { item = { key = "task " .. i .. " " .. at, label = task.title, secondary_text = "Task · " .. title .. " · " .. folder.name, run = function() o.open(at, title) end }, fit = fit, opens = at }
								end
							end
						end
						if #out > 0 then add(out) end
						maybe_end()
					end)
				end
				enough()
			end, function(_)
				is_over = true
				maybe_end()
			end, "indexed")
			stops[1] = looked
			enough()
			return { cancel = function()
				is_stopped = true
				for _, one in ipairs(stops) do one.cancel() end
			end }
		end }, nil
	end }
end

return new
