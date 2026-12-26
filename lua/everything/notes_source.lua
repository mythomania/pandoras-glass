-- The person's notes as a source of the search window (everything.sources): the note files in the folders that they named as notebooks, found by the search that files have (everything.looking).
-- Names are found at once, and texts from the folder's index, if it has one (docs/finding.md, "Indexed folders"); nothing of a notebook is kept here.
--
--   notes_source.new({ id, label, scope, folders, look, has_texts, path_of, read, open }) -> a sources.Source
--     folders() -> note_files.Folder each: the folders that are notebooks now. Read at every search, so that one that is named or taken away counts at once
--     has_texts(path): whether the folder there has an index, so that texts are found in it
--     look: everything.looking's find, with those folders as its roots. path_of(at) -> where a found file is on the disk, or nil
--     read(folder, paths, told): the contents of those files of the folder, by path from there (notes.in_folder's read). Only asked for the rows of a kind that says its titles in the files
--     open(at, title): shows the note that is this file. A row has the file's path as its key, as the rows of files have, so that a note and its file are one row
local looking = require("everything.looking")
local note_files = require("everything.note_files")
local results = require("results")
local sources = require("everything.sources")

--: local Folder = note_files.Folder
--: Read = Function({ Folder, List(String), results.Told(Map(String, String)) }, { results.Running })
--: Options = { id = String, label = String, scope = List(String), folders = Function({}, { List(Folder) }), look = looking.Look, has_texts = Function({ String }, { Boolean }), path_of = Function({ String }, { Optional(String) }), read = Read, open = Function({ String, String }, {}) }
-- from: the path from its notebook's folder
--: NoteFile = { found = looking.Found, folder = Folder, from = String }

local M = {}

-- So many notes are listed of each kind of fit.
local MOST = 20

-- The notebook that a file is in, the innermost if one is in another, and its path from there.
function M.place(folders, path)
	--: is(folders, List(Folder)); is(path, String)
	local best = nil --: is(best, Optional(Folder))
	for _, one in ipairs(folders) do
		if path:sub(1, #one.path + 1) == one.path .. "/" and (not best or #one.path > #best.path) then best = one end
	end
	if not best then return nil, "" end
	return best, path:sub(#best.path + 2)
end
--: is_function(M.place, { List(Folder), String }, { Optional(Folder), String })

-- Of what was found, the notes: at most `most`.
function M.notes(folders, path_of, found, most)
	--: is(folders, List(Folder)); is(path_of, Function({ String }, { Optional(String) })); is(found, List(looking.Found)); is(most, Number)
	local out = {} --: is(out, List(NoteFile))
	for _, one in ipairs(found) do
		if #out >= most then break end
		local path = one.thing.type ~= "folders.folder.Subfolder" and path_of(one.thing.at) or nil
		if path then
			local folder, from = M.place(folders, path)
			if folder and note_files.is_note(folder.kind, from) then out[#out + 1] = { found = one, folder = folder, from = from } end
		end
	end
	return out
end
--: is_function(M.notes, { List(Folder), Function({ String }, { Optional(String) }), List(looking.Found), Number }, { List(NoteFile) })

function M.new(o)
	--: is(o, Options)
	local function entry(note, content)
		--: is(note, NoteFile); is(content, Optional(String))
		local found, inside = note.found, note.from:match("^(.*)/[^/]*$")
		local title = note_files.title(note.folder, note.from, content)
		return { item = { key = o.path_of(found.thing.at) or found.thing.at, label = title, note = (inside and inside .. " · " or "") .. note.folder.name, run = function() o.open(found.thing.at, title) end, replaces = true }, fit = found.rank >= 4 and found.rank or nil, opens = found.thing.at }
	end
	--: is_function(entry, { NoteFile, Optional(String) }, { sources.Entry })
	return { id = o.id, label = o.label, scope = o.scope, asked = "always", open = function(_)
		return { ask = function(words, add, ended)
			--: is(words, String); is(add, Function({ List(sources.Entry) }, {})); is(ended, Function({ Optional(String) }, {}))
			local folders = words:find("%S") and o.folders() or {}
			if #folders == 0 then
				ended(nil)
				return nil
			end
			-- left: how many searches still go on. counts: the rows of each kind of fit, looking.Found's rank, with 4 for all that don't fit by their names.
			local left, reading, is_stopped, is_told, stops, taken, counts = 0, 0, false, false, {}, {}, { 0, 0, 0, 0 }
			--: is(stops, List(results.Running)); is(taken, Set(String)); is(counts, List(Number))
			local function maybe_end()
				if left > 0 or reading > 0 or is_stopped or is_told then return end
				is_told = true
				ended(nil)
			end
			--: is_function(maybe_end, {}, {})
			local function heard(found)
				--: is(found, List(looking.Found))
				if is_stopped then return end
				local now, later = {}, {}
				--: is(now, List(sources.Entry)); is(later, Map(Folder, List(NoteFile)))
				for _, note in ipairs(M.notes(folders, o.path_of, found, #found)) do
					local at, fit = note.found.thing.at, math.min(note.found.rank, 4)
					if taken[at] or (counts[fit] or 0) >= MOST then continue end
					taken[at], counts[fit] = true, (counts[fit] or 0) + 1
					if note_files.reads_title(note.folder.kind) then
						local some = later[note.folder] or {}
						later[note.folder], some[#some + 1] = some, note
					else now[#now + 1] = entry(note, nil) end
				end
				if #now > 0 then add(now) end
				for folder, some in pairs(later) do
					local paths = {} --: is(paths, List(String))
					for i, note in ipairs(some) do paths[i] = note.from end
					reading = reading + 1
					stops[#stops + 1] = o.read(folder, paths, function(read)
						if is_stopped then return end
						reading = reading - 1
						local out = {} --: is(out, List(sources.Entry))
						-- One that can't be read keeps the name of its file.
						for i, note in ipairs(some) do out[i] = entry(note, read.is == "done" and read.value[note.from] or nil) end
						add(out)
						maybe_end()
					end)
				end
			end
			--: is_function(heard, { List(looking.Found) }, {})
			-- Two searches. By names, to its end and with a limit for each kind of fit, so that the note that is called as the text isn't left out because many others have the word.
			-- And in the texts, where a folder has an index: it tells its notes in no order, and is stopped when enough of them are listed, as the work is for what is shown, not for all that is there.
			local function over()
				left = left - 1
				maybe_end()
			end
			--: is_function(over, {}, {})
			left = 1
			stops[#stops + 1] = o.look(words, heard, function(_) over() end, "names")
			local has_texts = false
			for _, folder in ipairs(folders) do has_texts = has_texts or o.has_texts(folder.path) end
			if has_texts then
				local in_texts, is_enough = nil, false --: is(in_texts, Optional(results.Running))
				local function enough()
					if is_enough or not in_texts or (counts[4] or 0) < MOST then return end
					is_enough = true
					in_texts.stop()
					over()
				end
				--: is_function(enough, {}, {})
				left = left + 1
				in_texts = o.look(words, function(found)
					heard(found)
					enough()
				end, function(_) if not is_enough then over() end end, "indexed")
				stops[#stops + 1] = in_texts
				enough()
			end
			return { stop = function()
				is_stopped = true
				for _, one in ipairs(stops) do one.stop() end
			end }
		end }, nil
	end }
end
--: is_function(M.new, { Options }, { sources.Source })

return M
