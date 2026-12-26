-- Notes as the files that they are, for the search window (everything.notes_source, everything.task_source): which files of a notebook's folder are notes, what a note is called, and what tasks it has.
-- No notebook (notes.kept) is opened for this: one keeps every note read and parsed, about 50 times the notes' size, for links and changes, which a search doesn't ask for.
--
--   Kind: "obsidian": files of Markdown, as Obsidian has them. "logseq": a graph of Logseq. "org": files of Org
--   note_files.is_note(kind, path): path: from the notebook's folder. What is hidden is left out by whoever lists
--   note_files.title(folder, path, content): path: from the folder. content: nil if the file wasn't read. Only Org says a title in the file
--     Folder.days: how a graph of Logseq calls the pages of days: the formats of their titles and files, as its settings have them (notes.logseq's settings), and their folder, "" if that is the folder itself. nil: a page is called as its file
--   note_files.reads_title(kind): whether `title` needs the content
--   note_files.tasks(tools, clock, boards) -> tasks_of(kind, path, content) -> the title of the note and its tasks; nil if it can't be read as a note
--     What the notebook's own settings say isn't asked: in Obsidian and Logseq they're about links, days and new notes, not about what a task is
local day_names = require("notes.day_names")
local known_names = require("everything.known_names")
local keepings = require("notes.keeping")
local readers = require("boards.reader")
local results = require("results")

local M = {}

--: Kind = OneOf("obsidian", "logseq", "org")
--: Days = { title = String, file = String, folder = String }
--: Folder = { path = String, name = String, kind = Kind, days = Optional(Days) }
--: TasksOf = Function({ Kind, String, String }, { Optional(String), List(keepings.RawTask) })

function M.is_note(kind, path)
	--: is(kind, Kind); is(path, String)
	local lower = path:lower()
	if kind == "org" then return lower:find("%.org$") ~= nil end
	-- Logseq keeps earlier versions of pages in "logseq/bak".
	if kind == "logseq" and lower:sub(1, 7) == "logseq/" then return false end
	return lower:find("%.md$") ~= nil
end
--: is_function(M.is_note, { Kind, String }, { Boolean })

function M.reads_title(kind)
	--: is(kind, Kind)
	return kind == "org"
end
--: is_function(M.reads_title, { Kind }, { Boolean })

-- By format. false: it can't be read.
local names_of = {} --: is(names_of, Map(String, day_names.Names))
local function names(format)
	--: is(format, String)
	local known = names_of[format]
	if not known then
		known = day_names.java(format)
		if known then names_of[format] = known end
	end
	return known
end
--: is_function(names, { String }, { Optional(day_names.Names) })

function M.title(folder, path, content)
	--: is(folder, Folder); is(path, String); is(content, Optional(String))
	local kind, name, days = folder.kind, path:match("[^/]*$") or path, folder.days
	if kind == "logseq" then
		if days and (days.folder == "" and not path:find("/", 1, true) or path:sub(1, #days.folder + 1) == days.folder .. "/") then
			local files, titles = names(days.file), names(days.title)
			local day = files and files.read((name:gsub("%.md$", "")))
			if day and titles then return titles.write(day) end
		end
		return require("notes.logseq").title(name)
	end
	local said = kind == "org" and content and ("\n" .. content):match("\n#%+[Tt][Ii][Tt][Ll][Ee]:[ \t]*([^\n]-)[ \t\r]*\n")
	if said and said ~= "" then return said end
	return (name:gsub("%.[^.]*$", ""))
end
--: is_function(M.title, { Folder, String, Optional(String) }, { String })

-- everything.known_names' Titled for the notes of a folder, or nil where every note is called as its file: paths are from the folder.
function M.titled(folder)
	--: is(folder, Folder)
	local kind = folder.kind
	if kind == "logseq" then
		return { of = function(path) return M.is_note(kind, path) and M.title(folder, path, nil) or nil end, reads = function(_) return false end, read = function(_, _) return nil end }
	elseif kind == "org" then
		return { of = function(_) return nil end, reads = function(path) return M.is_note(kind, path) end, read = function(path, content)
			local title = M.title(folder, path, content)
			return title ~= M.title(folder, path, nil) and title or nil
		end }
	else return nil end
end
--: is_function(M.titled, { Folder }, { Optional(known_names.Titled) })

function M.tasks(tools, clock, boards)
	--: is(tools, results.Tools); is(clock, day_names.Clock); is(boards, readers.Reader)
	local notations = {} --: is(notations, Map(String, keepings.Notation))
	local function tasks_of(kind, path, content)
		--: is(kind, Kind); is(path, String); is(content, String)
		local notation = notations[kind]
		if not notation then
			if kind == "logseq" then notation = require("notes.logseq").notation({ tools = tools, clock = clock, settings = "" })
			elseif kind == "org" then notation = require("notes.org").notation({ tools = tools, clock = clock, habits = nil })
			else notation = require("notes.obsidian").notation({ tools = tools, clock = clock, settings = {}, boards = boards }) end
			notations[kind] = notation
		end
		local read = notation.read(path, content)
		if not read then return nil, {} end
		return read.title, read.tasks
	end
	--: is(tasks_of, TasksOf)
	return tasks_of
end
--: is_function(M.tasks, { results.Tools, day_names.Clock, readers.Reader }, { TasksOf })

return M
