-- Notes that point at each other, whatever keeps them. docs/notes.md has why.
--
--   Notebook: knows what a link in one of its notes means. It can be used as a finding.Findable of Notes
--     find(wanted, told): words are looked for in the title, in what is said about a note, and in what it says
--     find_one(key, told): nil if there is no note with this key now
--     change(edits, told): all of them or none. What is changed in other notes so that links still lead where they did belongs to it
--     foresee(edits, told): what would become of them, and nothing is written. It fails if `change` would
--     write_down(text, told): the Note in which it is now. Where that is, is a habit of whoever keeps the notes. The text is one that is typed: nothing in it is a sign of a format
--     note_of_day(day, told): the one for that day, which is made if there is none, as the app would make it. nil: there are no such notes here
--     add_file(file, told): a file that notes can show. It gets another name if there is one with this name. nil: there are none here
--     subscribe_to_changes(follower): from now on, whoever did it. nil: nobody says so
--   Note: as it was when it was told
--     properties: with a name each, and also: "tag": of the note and in its text. "alias": what else it's called. "folder": what it's in, if there is such a thing; "a/b" is in "a"
--       "day": what a note says in a property of its own is one if it's written as "2026-12-26": it's a text. day: which day a daily note is for
--     key: the same after a change, but after a new name only where notes have an id. A place in a folder is its key where they have none
--     read(told): the Page. Fails if it isn't there any more
--     list_links_here(told): all links to it or to a part of it, also those that show it
--   Page: a note as it is when it's read, and what is in it
--     document: its `change` makes another Document. "new content" puts that where this one was
--     sayings: what is said about a block alone. tasks: those in it, each with the block that it's in; nil: the note as a whole is one
--     board: nil for most. Then the note is that, and its document only says what is written on it, to be searched and linked; the document can't be changed
--   Link: from_byte to before to_byte of a block with a text. is_embedded: what it leads to is to be seen here
--       block: nil: it isn't in the text, but in the property with property_name
--     Target.discriminator: "note": open(told): the Spot. part: what the link calls it, or nil if it's about all of it
--       "file". "address": outside. "nothing yet": there is no such note; one with this title would be it. "unknown": nobody can say what is meant, and why
--   Spot: block: the one that is meant, or nil if it's about all of it, or if there is none like that any more; then is_part_lost
--   Edit, by `discriminator`. Note and Page are as they were told; if anybody has changed that note since, all of the edits fail
--     "new note": title: nil: whoever keeps the notes finds one. If there is one with this title, it fails. day: a daily one, without a title
--       board: nil: it's a text. Else it's that, without blocks; fails if there are no such boards here
--       links: of blocks of its own, as they're told in `blocks`, which have no marks for them. "new note": to one that is in the same edits, known by its `blocks`, so no two share these; block: one of them. One that can't be made is told as lost
--     "new content": of the page's note. "new board": the same for one that is a board, with what the `write` of its reader (boards.reader) made.
--       joins: if somebody else changed the note since, then the content gets the changes of both; fails if they are in the same place. Without it, it fails in any case "new title". "removal"
--     "new properties": taken: exactly these go. put: these come. "folder" is moved with one that is taken and one that is put. Fails for what can't be said there, or only in the text
--     "new heading": the text of a heading, and links to it go along
--     "new sayings": the same as "new properties", about a block. "new link": on a part of a text, or at a place, then with the title as its text. to: a Goal
--   Goal.discriminator: "note": block: of page, or nil for all of it. "file", "address", and "nothing yet": title
--   Foreseen: pages: of the new notes among the edits, in that order, as they would be read. Nothing can be asked of these notes, as they aren't there
--   Changed: notes: those that the edits were about, as they are now, in that order, without removed ones. count_others: in how many others links were changed
--     undo(told): all of it is as it was, or nothing if anybody has changed one of these since
--   Happening.discriminator: "added", "changed", "removed": the note as it is or was. One that somebody else renamed is one that is removed and one that is added
--
-- For any notebook:
--   notebook.add(notebook, note, told), rename(notebook, note, title, told), remove(notebook, note, told), set(notebook, note, property, told): as the only one with that name
--   notebook.list_all_tasks(notebook, told): TaskThere of each. Lost are those in notes that couldn't be read
--   notebook.task_list(notebook): the same as a tasks.task TaskList, to be seen with all others. A task is added by writing it in a note
--   notebook.write_down(notebooks, text, told): in the first of these that can now, such as one on this computer after one that is only there with a network. Only "not now" lets it go on to the next: what
--     is unclear could be written twice. If none can, it's told as the last one did
--   notebook.source(notebook) -> a search.index_source Source of its notes, for search.indexed_source, or nil if it finds by itself
--   notebook.properties_of(note): with the title, as finding has it
local boards = require("boards.board")
local days = require("times.days")
local documents = require("documents.document")
local finding = require("search.searchable")
local property = require("search.property")
local results = require("results")
local sources = require("search.index_source")
local tasks = require("tasks.task")

local M = {}

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: local Document = documents.Document
local AttachedFile = {} --: is_interface(AttachedFile)
AttachedFile.name = {} --: is_interface_field(AttachedFile.name, String)
function AttachedFile.is_same_as(other_attached_file)
	--: is(other_attached_file, AttachedFile)
	--: returns(Boolean)
end
function AttachedFile.read(on_attached_file_read_result)
	--: is(on_attached_file_read_result, results.ResultCallback(results.Content(String)))
	--: returns(Running)
end
--: NewFile = { name = String, content = results.Content(String) }
local Note = {} --: is_interface(Note)
Note.key = {} --: is_interface_field(Note.key, results.Key(String))
Note.title = {} --: is_interface_field(Note.title, results.Content(String))
Note.properties = {} --: is_interface_field(Note.properties, List(property.Property))
Note.day = {} --: is_interface_field(Note.day, Optional(days.Day))
function Note.read(on_note_read_result)
	--: is(on_note_read_result, results.ResultCallback(Page))
	--: returns(Running)
end
function Note.list_links_here(on_note_list_links_here_result)
	--: is(on_note_list_links_here_result, results.ResultCallback(List(Reference)))
	--: returns(Running)
end
--: Saying = { block = documents.DocumentBlock, properties = List(property.Property) }
--: TaskThere = { block = Optional(documents.DocumentBlock), task = tasks.Task }
--: Page = { note = Note, document = Document, links = List(Link), sayings = List(Saying), tasks = List(TaskThere), board = Optional(boards.File) }
local ToNote = {} --: is_interface(ToNote)
ToNote.discriminator = {} --: is_interface_field(ToNote.discriminator, "note")
ToNote.part = {} --: is_interface_field(ToNote.part, Optional(results.Content(String)))
function ToNote.open(on_to_note_open_result)
	--: is(on_to_note_open_result, results.ResultCallback(Spot))
	--: returns(Running)
end
--: ToFile = { discriminator = "file", file = AttachedFile }
--: ToAddress = { discriminator = "address", address = results.Content(String) }
--: ToNothing = { discriminator = "nothing yet", title = results.Content(String) }
--: ToUnknown = { discriminator = "unknown", why = String }
--: Target = OneOf(ToNote, ToFile, ToAddress, ToNothing, ToUnknown)
--: Link = { block = Optional(documents.TextBlock), from_byte = Number, to_byte = Number, property_name = Optional(String), is_embedded = Boolean, to = Target }
--: Spot = { page = Page, block = Optional(documents.DocumentBlock), is_part_lost = Boolean }
--: Reference = { page = Page, link = Link }
--: GoalNote = { discriminator = "note", page = Page, block = Optional(documents.DocumentBlock) }
--: Goal = OneOf(GoalNote, ToFile, ToAddress, ToNothing)
--: NewNote = { discriminator = "new note", title = Optional(results.Content(String)), day = Optional(days.Day), blocks = List(documents.DocumentBlock), properties = List(property.Property), board = Optional(boards.File), links = Optional(List(NewNoteLink)) }
--: GoalNew = { discriminator = "new note", note = NewNote, block = Optional(documents.DocumentBlock) }
--: GoalOfNew = OneOf(GoalNote, ToFile, ToAddress, ToNothing, GoalNew)
--: NewNoteLink = { block = documents.TextBlock, from_byte = Number, to_byte = Number, is_embedded = Boolean, to = GoalOfNew }
--: NewBoard = { discriminator = "new board", page = Page, board = boards.File }
--: NewContent = { discriminator = "new content", page = Page, document = Document, should_merge = Optional(Boolean) }
--: NewTitle = { discriminator = "new title", note = Note, title = results.Content(String) }
--: NewProperties = { discriminator = "new properties", note = Note, taken = List(property.Property), put = List(property.Property) }
--: NewHeading = { discriminator = "new heading", page = Page, block = documents.TextBlock, text = results.Content(String) }
--: NewSayings = { discriminator = "new sayings", page = Page, block = documents.DocumentBlock, taken = List(property.Property), put = List(property.Property) }
--: NewLink = { discriminator = "new link", page = Page, block = documents.TextBlock, from_byte = Number, to_byte = Number, is_embedded = Boolean, to = Goal }
--: Removal = { discriminator = "removal", note = Note }
--: Edit = OneOf(NewNote, NewContent, NewBoard, NewTitle, NewProperties, NewHeading, NewSayings, NewLink, Removal)
local Changed = {} --: is_interface(Changed)
Changed.notes = {} --: is_interface_field(Changed.notes, List(Note))
Changed.count_others = {} --: is_interface_field(Changed.count_others, Number)
Changed.losses = {} --: is_interface_field(Changed.losses, List(results.DataLoss))
function Changed.undo(on_changed_undo_result)
	--: is(on_changed_undo_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
--: Foreseen = { pages = List(Page), count_others = Number, losses = List(results.DataLoss) }
--: NoteAdded = { discriminator = "added", note = Note }
--: NoteChanged = { discriminator = "changed", note = Note }
--: NoteRemoved = { discriminator = "removed", note = Note }
--: Happening = OneOf(NoteAdded, NoteChanged, NoteRemoved)
local Notebook = {} --: is_interface(Notebook)
function Notebook.find_one(note_key, on_notebook_find_one_result)
	--: is(note_key, results.Key(String))
	--: is(on_notebook_find_one_result, results.ResultCallback(Optional(Note)))
	--: returns(Running)
end
Notebook.name = {} --: is_interface_field(Notebook.name, String)
function Notebook.find_items(search_conditions, on_notebook_find_items_result)
	--: is(search_conditions, List(property.Condition))
	--: is(on_notebook_find_items_result, results.ResultCallback(results.ListPage(Note)))
	--: returns(Running)
end
function Notebook.change(notebook_edits, on_notebook_change_result)
	--: is(notebook_edits, List(Edit))
	--: is(on_notebook_change_result, results.ResultCallback(Changed))
	--: returns(Running)
end
function Notebook.foresee(notebook_edits, on_notebook_foresee_result)
	--: is(notebook_edits, List(Edit))
	--: is(on_notebook_foresee_result, results.ResultCallback(Foreseen))
	--: returns(Running)
end
function Notebook.write_down(new_note_text, on_notebook_write_down_result)
	--: is(new_note_text, results.Content(String))
	--: is(on_notebook_write_down_result, results.ResultCallback(Note))
	--: returns(Running)
end
Notebook.note_of_day = {} --: is_interface_field(Notebook.note_of_day, Optional(Function({ days.Day, results.ResultCallback(Note) }, { Running })))
Notebook.add_file = {} --: is_interface_field(Notebook.add_file, Optional(Function({ NewFile, results.ResultCallback(AttachedFile) }, { Running })))
Notebook.subscribe_to_changes = {} --: is_interface_field(Notebook.subscribe_to_changes, Optional(Function({ results.EventListener(Happening) }, { Running })))
--: extends(Notebook, finding.SearchableSource(Note))

M.names = { alias = "alias", folder = "folder" }

function M.properties_of(note)
	--: is(note, Note)
	--: returns(List(property.Property))
	local all = { property.create_title_property(note.title) }
	--: is(all, List(property.Property))
	for _, one in ipairs(note.properties) do all[#all + 1] = one end
	return all
end

-- For impls: a Source of the notes with their texts. A notebook without one finds by itself.
M.sources = weak_map() --: is(M.sources, Map(Notebook, sources.IndexSource(Note)))

function M.source(notebook)
	--: is(notebook, Notebook)
	--: returns(Optional(sources.IndexSource(Note)))
	return M.sources[notebook]
end

function M.add_note(notebook, note, told)
	--: is(notebook, Notebook); is(note, NewNote); is(told, results.ResultCallback(Changed))
	--: returns(Running)
	return notebook.change({ note }, told)
end

function M.rename(notebook, note, title, told)
	--: is(notebook, Notebook); is(note, Note); is(title, String); is(told, results.ResultCallback(Changed))
	--: returns(Running)
	return notebook.change({ { discriminator = "new title", note = note, title = title } }, told)
end

function M.remove(notebook, note, told)
	--: is(notebook, Notebook); is(note, Note); is(told, results.ResultCallback(Changed))
	--: returns(Running)
	return notebook.change({ { discriminator = "removal", note = note } }, told)
end

function M.set(notebook, note, new, told)
	--: is(notebook, Notebook); is(note, Note); is(new, property.Property); is(told, results.ResultCallback(Changed))
	--: returns(Running)
	local taken = {}
	--: is(taken, List(property.Property))
	for _, one in ipairs(note.properties) do if one.name == new.name then taken[#taken + 1] = one end end
	return notebook.change({ { discriminator = "new properties", note = note, taken = taken, put = { new } } }, told)
end

function M.list_all_tasks(notebook, told)
	--: is(notebook, Notebook); is(told, results.ResultCallback(results.WithDataLosses(List(TaskThere))))
	--: returns(Running)
	local steps = results.create_operation_sequence()
	steps.set_current_operation(results.list_all_ignoring_data_losses(function(hear) return notebook.find_items({}, hear) end, function(listed)
		--: is(listed, results.Result(List(Note)))
		if listed.discriminator ~= "done" then return told(listed) end
		local all, losses, at = {}, {}, 0
		--: is(all, List(TaskThere)); is(losses, List(results.DataLoss))
		local function go_on()
			--: returns()
			at = at + 1
			local note = listed.value[at]
			if not note then return told(results.success_with_data_losses(all, losses)) end
			if steps.is_canceled() then return told({ discriminator = "stopped" }) end
			steps.set_current_operation(note.read(function(page)
				if page.discriminator == "failed" then
					losses[#losses + 1] = { lost_item_description = "the tasks of a note", identifying_content = note.title, reason = page.error_message }
					return go_on()
				end
				if page.discriminator ~= "done" then return told(page) end
				for _, one in ipairs(page.value.tasks) do all[#all + 1] = one end
				go_on()
			end))
		end
		go_on()
	end))
	return steps.operation
end

function M.task_list(notebook)
	--: is(notebook, Notebook)
	--: returns(tasks.TaskList)
	return { name = notebook.name, list_tasks = function(told)
		return M.list_all_tasks(notebook, function(listed)
			--: is(listed, results.Result(results.WithDataLosses(List(TaskThere))))
			if listed.discriminator ~= "done" then return told(listed) end
			local all = {}
			--: is(all, List(tasks.Task))
			for i, one in ipairs(listed.value.value) do all[i] = one.task end
			told(results.success_with_data_losses(all, listed.value.data_losses))
		end)
	end, find_one = function(key, told)
		--: is(key, String); is(told, results.ResultCallback(Optional(tasks.Task)))
		-- As notes.notebook_implementation makes it: which task of the note, and its note.
		local steps = results.create_operation_sequence()
		steps.set_current_operation(notebook.find_one(key:match("^%S+ (.*)$") or "", function(found)
			if found.discriminator ~= "done" then return told(found) end
			local note = found.value
			if not note then return told(results.success(nil)) end
			steps.set_current_operation(note.read(function(page)
				if page.discriminator ~= "done" then return told(page) end
				for _, one in ipairs(page.value.tasks) do if one.task.key == key then return told(results.success(one.task)) end end
				told(results.success(nil))
			end))
		end))
		return steps.operation
	end, add_task = nil, subscribe_to_changes = nil, remove_with_all_tasks = nil }
end

function M.write_down(all, text, told)
	--: is(all, List(Notebook)); is(text, String); is(told, results.ResultCallback(Note))
	--: returns(Running)
	local steps, at = results.create_operation_sequence(), 0
	local function go_on(trouble)
		--: is(trouble, results.ErrorResult)
		--: returns()
		at = at + 1
		local own = all[at]
		if not own then return told(trouble) end
		steps.set_current_operation(own.write_down(text, function(result)
			if result.discriminator == "not now" and not steps.is_canceled() then go_on(result) else told(result) end
		end))
	end
	go_on({ discriminator = "failed", error_message = "there is no notebook to write to" })
	return steps.operation
end

M.AttachedFile, M.Note, M.ToNote, M.Changed, M.Notebook = AttachedFile, Note, ToNote, Changed, Notebook
M.notebook_interface_function_effects = {
	[AttachedFile.read] = { changes_nothing_observable = true },
	[Note.read] = { changes_nothing_observable = true },
	[Note.list_links_here] = { changes_nothing_observable = true },
	[ToNote.open] = { changes_nothing_observable = true },
	[Changed.undo] = { is_safe_to_repeat = true },
	[Notebook.find_one] = { changes_nothing_observable = true },
	[Notebook.find_items] = { changes_nothing_observable = true },
	[Notebook.foresee] = { changes_nothing_observable = true },
	[Notebook.note_of_day] = { is_safe_to_repeat = true },
	[Notebook.subscribe_to_changes] = { changes_nothing_observable = true },
}
--: is(M.notebook_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
