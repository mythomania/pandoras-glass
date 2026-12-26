-- Notes as the files that they are, for the search window (everything.notes_source, everything.task_source): which files of a notebook's folder are notes, what a note is called, and what tasks it has.
-- No notebook (notes.kept) is opened for this: one keeps every note read and parsed, about 50 times the notes' size, for links and changes, which a search doesn't ask for.
--
--   Kind: "obsidian": files of Markdown, as Obsidian has them. "logseq": a graph of Logseq. "org": files of Org
--   note_files.is_note(kind, path): path: from the notebook's folder. What is hidden is left out by whoever lists
--   note_files.title(kind, name, content): content: nil if the file wasn't read. Only Org says a title in the file
--   note_files.reads_title(kind): whether `title` needs the content
--   note_files.tasks(tools, clock, boards) -> tasks_of(kind, path, content) -> the title of the note and its tasks; nil if it can't be read as a note
--     What the notebook's own settings say isn't asked: in Obsidian and Logseq they're about links, days and new notes, not about what a task is
local day_names = require("notes.day_names")
local keepings = require("notes.keeping")
local readers = require("boards.reader")
local results = require("results")

local M = {}

--: Kind = OneOf("obsidian", "logseq", "org")
--: Folder = { path = String, name = String, kind = Kind }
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

function M.title(kind, name, content)
	--: is(kind, Kind); is(name, String); is(content, Optional(String))
	if kind == "logseq" then return require("notes.logseq").title(name) end
	local said = kind == "org" and content and ("\n" .. content):match("\n#%+[Tt][Ii][Tt][Ll][Ee]:[ \t]*([^\n]-)[ \t\r]*\n")
	if said and said ~= "" then return said end
	return (name:gsub("%.[^.]*$", ""))
end
--: is_function(M.title, { Kind, String, Optional(String) }, { String })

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
