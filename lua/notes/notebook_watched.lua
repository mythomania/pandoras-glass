-- From lua/notes/notebook.lua. Made by tools/watched/write.lua: don't change it here.
local notebook = require("notes.notebook")
local results = require("results")
local watching = require("watching")
local board = require("boards.board")
local board_watched = require("boards.board_watched")
local days = require("times.days")
local days_watched = require("times.days_watched")
local document = require("documents.document")
local document_watched = require("documents.document_watched")
local property = require("finding.property")
local property_watched = require("finding.property_watched")
local task = require("tasks.task")
local task_watched = require("tasks.task_watched")

--: Place = OneOf("AddressThing.address", "AttachedFile.read", "Board.content", "Cited.after", "Cited.before", "Cited.key", "Code.text", "Comment.by", "Comment.text", "Deletion.by", "Document.author_names", "Document.content", "Document.read_picture", "Document.title", "Embedded.address", "FileThing.address", "FileThing.part", "Formula.source", "Group.what", "GroupThing.text", "Heading.text", "Insertion.by", "Line.text", "Link.address", "Link.title", "New.title", "NewFile.content", "NewHeading.text", "NewLine.text", "NewNote.title", "NewTask.notes", "NewTask.title", "NewText.text", "NewTitle.title", "Note.title", "Notebook.write_down", "Original.content", "Paragraph.text", "Picture.address", "Picture.title", "PictureThing.address", "ShapeThing.text", "Tag.name", "Task.notes", "Task.title", "TaskChanges.notes", "TaskChanges.title", "Text.text", "TextHas.text", "TextIs.text", "TextThing.text", "ToAddress.address", "ToNote.part", "ToNothing.title", "Unknown.what", "UnknownMark.what", "UnreadText.read", "Writer.write")
--: NewFile = { name = String, content = watching.Content }
--: Note = { key = String, title = watching.Content, properties = List(property_watched.Property), day = Optional(days.Day), read = Function({ results.Told(notebook.Page) }, { results.Running }), list_links_here = Function({ results.Told(List(notebook.Reference)) }, { results.Running }) }
--: Saying = { block = document_watched.Block, properties = List(property_watched.Property) }
--: TaskThere = { block = Optional(document_watched.Block), task = task_watched.Task }
--: Page = { note = Note, document = document_watched.Document, links = List(Link), sayings = List(Saying), tasks = List(TaskThere), board = Optional(board_watched.Board) }
--: ToNote = { is = "note", part = Optional(watching.Content), open = Function({ results.Told(notebook.Spot) }, { results.Running }) }
--: ToAddress = { is = "address", address = watching.Content }
--: ToNothing = { is = "nothing yet", title = watching.Content }
--: Target = OneOf(ToNote, notebook.ToFile, ToAddress, ToNothing, notebook.ToUnknown)
--: Link = { block = Optional(document_watched.TextBlock), from_byte = Number, to_byte = Number, property_name = Optional(String), is_embedded = Boolean, to = Target }
--: Spot = { page = Page, block = Optional(document_watched.Block), is_part_lost = Boolean }
--: Reference = { page = Page, link = Link }
--: GoalNote = { is = "note", page = Page, block = Optional(document_watched.Block) }
--: Goal = OneOf(GoalNote, notebook.ToFile, ToAddress, ToNothing)
--: NewNote = { is = "new note", title = Optional(watching.Content), day = Optional(days.Day), blocks = List(document_watched.Block), properties = List(property_watched.Property), board = Optional(board_watched.Board), links = Optional(List(NewNoteLink)) }
--: GoalNew = { is = "new note", note = NewNote, block = Optional(document_watched.Block) }
--: GoalOfNew = OneOf(GoalNote, notebook.ToFile, ToAddress, ToNothing, GoalNew)
--: NewNoteLink = { block = document_watched.TextBlock, from_byte = Number, to_byte = Number, is_embedded = Boolean, to = GoalOfNew }
--: NewBoard = { is = "new board", page = Page, board = board_watched.Board }
--: NewContent = { is = "new content", page = Page, document = document_watched.Document, joins = Optional(Boolean) }
--: NewTitle = { is = "new title", note = Note, title = watching.Content }
--: NewProperties = { is = "new properties", note = Note, taken = List(property_watched.Property), put = List(property_watched.Property) }
--: NewHeading = { is = "new heading", page = Page, block = document_watched.TextBlock, text = watching.Content }
--: NewSayings = { is = "new sayings", page = Page, block = document_watched.Block, taken = List(property_watched.Property), put = List(property_watched.Property) }
--: NewLink = { is = "new link", page = Page, block = document_watched.TextBlock, from_byte = Number, to_byte = Number, is_embedded = Boolean, to = Goal }
--: Removal = { is = "removal", note = Note }
--: Edit = OneOf(NewNote, NewContent, NewBoard, NewTitle, NewProperties, NewHeading, NewSayings, NewLink, Removal)
--: Changed = { notes = List(Note), count_others = Number, losses = List(results.Loss), undo = Function({ results.Told(results.Nothing) }, { results.Running }) }
--: Foreseen = { pages = List(Page), count_others = Number, losses = List(results.Loss) }
--: NoteAdded = { is = "added", note = Note }
--: NoteChanged = { is = "changed", note = Note }
--: NoteRemoved = { is = "removed", note = Note }
--: Happening = OneOf(NoteAdded, NoteChanged, NoteRemoved)
--: AttachedFile_read = { does = "notebook.AttachedFile.read", on = notebook.AttachedFile, result = Optional(results.Result(watching.Content)) }
--: Note_read = { does = "notebook.Note.read", on = Note, result = Optional(results.Result(Page)) }
--: Note_list_links_here = { does = "notebook.Note.list_links_here", on = Note, result = Optional(results.Result(List(Reference))) }
--: ToNote_open = { does = "notebook.ToNote.open", on = ToNote, result = Optional(results.Result(Spot)) }
--: Changed_undo = { does = "notebook.Changed.undo", on = Changed, result = Optional(results.Result(results.Nothing)) }
--: Notebook_find_one = { does = "notebook.Notebook.find_one", on = notebook.Notebook, given = String, result = Optional(results.Result(Optional(Note))) }
--: Notebook_find = { does = "notebook.Notebook.find", on = notebook.Notebook, given = List(property_watched.Condition), part = Number, result = Optional(results.Result(watching.SomeOf(Note))) }
--: Notebook_change = { does = "notebook.Notebook.change", on = notebook.Notebook, given = List(Edit), result = Optional(results.Result(Changed)) }
--: Notebook_foresee = { does = "notebook.Notebook.foresee", on = notebook.Notebook, given = List(Edit), result = Optional(results.Result(Foreseen)) }
--: Notebook_write_down = { does = "notebook.Notebook.write_down", on = notebook.Notebook, given = watching.Content, result = Optional(results.Result(Note)) }
--: Notebook_note_of_day = { does = "notebook.Notebook.note_of_day", on = notebook.Notebook, given = days.Day, result = Optional(results.Result(Note)) }
--: Notebook_add_file = { does = "notebook.Notebook.add_file", on = notebook.Notebook, given = NewFile, result = Optional(results.Result(notebook.AttachedFile)) }
--: Notebook_follow_changes = { does = "notebook.Notebook.follow_changes", on = notebook.Notebook, heard = Optional(watching.Heard(Happening)) }
--: Call = OneOf(AttachedFile_read, Note_read, Note_list_links_here, ToNote_open, Changed_undo, Notebook_find_one, Notebook_find, Notebook_change, Notebook_foresee, Notebook_write_down, Notebook_note_of_day, Notebook_add_file, Notebook_follow_changes, board_watched.Call, document_watched.Document_change, document_watched.Document_suggest, document_watched.Document_read_picture, document_watched.Document_find_in_source, document_watched.Reader_read, document_watched.Writer_write, property_watched.Call, task_watched.Task_finish, task_watched.Task_reopen, task_watched.Task_change, task_watched.Task_add_part, task_watched.Task_remove, task_watched.TaskList_list_tasks, task_watched.TaskList_find_one, task_watched.TaskList_add_task, task_watched.TaskList_follow_changes, task_watched.TaskList_remove_with_all_tasks, task_watched.TaskAccount_list_task_lists, task_watched.TaskAccount_add_task_list)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { AttachedFile = Optional(Function({ notebook.AttachedFile }, {})), Note = Optional(Function({ Note }, {})), ToNote = Optional(Function({ ToNote }, {})), Changed = Optional(Function({ Changed }, {})), Notebook = Optional(Function({ notebook.Notebook }, {})), Board = Optional(Function({ board_watched.Board }, {})), Document = Optional(Function({ document_watched.Document }, {})), Reader = Optional(Function({ document.Reader }, {})), Writer = Optional(Function({ document.Writer }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), Task = Optional(Function({ task_watched.Task }, {})), TaskList = Optional(Function({ task.TaskList }, {})), TaskAccount = Optional(Function({ task.TaskAccount }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local AttachedFile_originals = weak_map() --: is(AttachedFile_originals, Map(notebook.AttachedFile, notebook.AttachedFile))
local Note_originals = weak_map() --: is(Note_originals, Map(notebook.Note, notebook.Note))
local ToNote_originals = weak_map() --: is(ToNote_originals, Map(notebook.ToNote, notebook.ToNote))
local Changed_originals = weak_map() --: is(Changed_originals, Map(notebook.Changed, notebook.Changed))
local Notebook_originals = weak_map() --: is(Notebook_originals, Map(notebook.Notebook, notebook.Notebook))
local Note_whole = weak_map() --: is(Note_whole, Map(Note, notebook.Note))
local ToNote_whole = weak_map() --: is(ToNote_whole, Map(ToNote, notebook.ToNote))
local Changed_whole = weak_map() --: is(Changed_whole, Map(Changed, notebook.Changed))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function board_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(board_watcher, { Watcher }, { board_watched.Watcher })
local function board_visitor(visitor)
	--: is(visitor, Visitor)
	return { Board = visitor.Board }
end
--: is_function(board_visitor, { Visitor }, { board_watched.Visitor })
local function walk_board_Board(value, visitor)
	--: is(value, board_watched.Board)
	--: is(visitor, Visitor)
	board_watched.walks.Board(value, board_visitor(visitor))
end
local function kind_board_Board(watcher)
	--: is(watcher, Watcher)
	return board_watched.kinds.Board(board_watcher(watcher))
end

local function days_watcher(watcher)
	--: is(watcher, Watcher)
	return {  }
end
--: is_function(days_watcher, { Watcher }, { days_watched.Watcher })
local function kind_days_Day(watcher)
	--: is(watcher, Watcher)
	return days_watched.kinds.Day(days_watcher(watcher))
end

local function document_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(document_watcher, { Watcher }, { document_watched.Watcher })
local function document_visitor(visitor)
	--: is(visitor, Visitor)
	return { Document = visitor.Document, Reader = visitor.Reader, Writer = visitor.Writer }
end
--: is_function(document_visitor, { Visitor }, { document_watched.Visitor })
local function kind_document_TextBlock(watcher)
	--: is(watcher, Watcher)
	return document_watched.kinds.TextBlock(document_watcher(watcher))
end
local function kind_document_Block(watcher)
	--: is(watcher, Watcher)
	return document_watched.kinds.Block(document_watcher(watcher))
end
local function walk_document_Document(value, visitor)
	--: is(value, document_watched.Document)
	--: is(visitor, Visitor)
	document_watched.walks.Document(value, document_visitor(visitor))
end
local function kind_document_Document(watcher)
	--: is(watcher, Watcher)
	return document_watched.kinds.Document(document_watcher(watcher))
end

local function property_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(property_watcher, { Watcher }, { property_watched.Watcher })
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	return { UnreadText = visitor.UnreadText }
end
--: is_function(property_visitor, { Visitor }, { property_watched.Visitor })
local function kind_property_Property(watcher)
	--: is(watcher, Watcher)
	return property_watched.kinds.Property(property_watcher(watcher))
end
local function kind_property_Condition(watcher)
	--: is(watcher, Watcher)
	return property_watched.kinds.Condition(property_watcher(watcher))
end

local function task_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(task_watcher, { Watcher }, { task_watched.Watcher })
local function task_visitor(visitor)
	--: is(visitor, Visitor)
	return { Task = visitor.Task, TaskList = visitor.TaskList, TaskAccount = visitor.TaskAccount }
end
--: is_function(task_visitor, { Visitor }, { task_watched.Visitor })
local function walk_task_Task(value, visitor)
	--: is(value, task_watched.Task)
	--: is(visitor, Visitor)
	task_watched.walks.Task(value, task_visitor(visitor))
end
local function kind_task_Task(watcher)
	--: is(watcher, Watcher)
	return task_watched.kinds.Task(task_watcher(watcher))
end

function kinds.AttachedFile(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, notebook.AttachedFile)
		return AttachedFile_originals[value] or value
	end
	--: is_function(unwrap, { notebook.AttachedFile }, { notebook.AttachedFile })
	local function wrap(value)
		--: is(value, notebook.AttachedFile)
		local own_read = value.read
		local kept = {} --: is(kept, List(notebook.AttachedFile))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			is_same_as = watching.compared(value.is_same_as, kinds.AttachedFile(watcher)),
			read = watching.called(own_read, watching.content(keeps(watcher, "AttachedFile.read")), watcher.began, function(result)
				local call = { does = "notebook.AttachedFile.read", on = on(), result = result } --: is(call, AttachedFile_read)
				return call
			end),
		} --: is(wrapped, notebook.AttachedFile)
		kept[1] = wrapped
		AttachedFile_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { notebook.AttachedFile }, { notebook.AttachedFile })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.AttachedFile, { Watcher }, { watching.Kind(notebook.AttachedFile, notebook.AttachedFile) })
function texts.AttachedFile(value)
	--: is(value, notebook.AttachedFile)
	return watching.fields("AttachedFile", watching.field("name", watching.quoted(value.name)))
end
function walks.AttachedFile(value, visitor)
	--: is(value, notebook.AttachedFile)
	--: is(visitor, Visitor)
	local take = visitor.AttachedFile
	if take then take(value) end
end

function kinds.NewFile(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.NewFile)
		local own = { name = value.name, content = watching.content(keeps(watcher, "NewFile.content")).note(value.content) } --: is(own, NewFile)
		return own
	end
	--: is_function(note, { notebook.NewFile }, { NewFile })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.NewFile, { Watcher }, { watching.Kind(notebook.NewFile, NewFile) })
function texts.NewFile(value)
	--: is(value, NewFile)
	return watching.fields("NewFile", watching.field("name", watching.quoted(value.name)) .. watching.field("content", watching.content_text(value.content)))
end

function kinds.Note(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.Note)
		local own = { key = value.key, title = watching.content(keeps(watcher, "Note.title")).note(value.title), properties = watching.list(kind_property_Property(watcher)).note(value.properties), day = value.day, read = value.read, list_links_here = value.list_links_here } --: is(own, Note)
		if keeps(watcher, "Note.title") and keeps(watcher, "Text.text") then Note_whole[own] = value end
		return own
	end
	--: is_function(note, { notebook.Note }, { Note })
	local function unwrap(value)
		--: is(value, notebook.Note)
		return Note_originals[value] or value
	end
	--: is_function(unwrap, { notebook.Note }, { notebook.Note })
	local function wrap(value)
		--: is(value, notebook.Note)
		local own_read = value.read
		local own_list_links_here = value.list_links_here
		local kept = {} --: is(kept, List(notebook.Note))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			key = value.key,
			title = value.title,
			properties = value.properties,
			day = value.day,
			read = watching.called(own_read, kinds.Page(watcher), watcher.began, function(result)
				local call = { does = "notebook.Note.read", on = on(), result = result } --: is(call, Note_read)
				return call
			end),
			list_links_here = watching.called(own_list_links_here, watching.list(kinds.Reference(watcher)), watcher.began, function(result)
				local call = { does = "notebook.Note.list_links_here", on = on(), result = result } --: is(call, Note_list_links_here)
				return call
			end),
		} --: is(wrapped, notebook.Note)
		kept[1] = wrapped
		Note_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { notebook.Note }, { notebook.Note })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Note, { Watcher }, { watching.Kind(notebook.Note, Note) })
function texts.Note(value)
	--: is(value, Note)
	return watching.fields("Note", watching.field("key", watching.quoted(value.key)) .. watching.field("title", watching.content_text(value.title)) .. watching.field("properties", watching.list_text(property_watched.texts.Property)(value.properties)) .. watching.field("day", watching.optional_text(days_watched.texts.Day)(value.day)))
end
function walks.Note(value, visitor)
	--: is(value, Note)
	--: is(visitor, Visitor)
	local take = visitor.Note
	if take then take(value) end
end

function kinds.Saying(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.Saying)
		local own = { block = kind_document_Block(watcher).note(value.block), properties = watching.list(kind_property_Property(watcher)).note(value.properties) } --: is(own, Saying)
		return own
	end
	--: is_function(note, { notebook.Saying }, { Saying })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Saying, { Watcher }, { watching.Kind(notebook.Saying, Saying) })
function texts.Saying(value)
	--: is(value, Saying)
	return watching.fields("Saying", watching.field("block", document_watched.texts.Block(value.block)) .. watching.field("properties", watching.list_text(property_watched.texts.Property)(value.properties)))
end

function kinds.TaskThere(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.TaskThere)
		local own = { block = watching.optional(kind_document_Block(watcher)).note(value.block), task = kind_task_Task(watcher).note(value.task) } --: is(own, TaskThere)
		return own
	end
	--: is_function(note, { notebook.TaskThere }, { TaskThere })
	local function unwrap(value)
		--: is(value, notebook.TaskThere)
		return { block = value.block, task = kind_task_Task(watcher).unwrap(value.task) }
	end
	--: is_function(unwrap, { notebook.TaskThere }, { notebook.TaskThere })
	local function wrap(value)
		--: is(value, notebook.TaskThere)
		return {
			block = value.block,
			task = kind_task_Task(watcher).wrap(value.task),
		}
	end
	--: is_function(wrap, { notebook.TaskThere }, { notebook.TaskThere })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.TaskThere, { Watcher }, { watching.Kind(notebook.TaskThere, TaskThere) })
function texts.TaskThere(value)
	--: is(value, TaskThere)
	return watching.fields("TaskThere", watching.field("block", watching.optional_text(document_watched.texts.Block)(value.block)) .. watching.field("task", task_watched.texts.Task(value.task)))
end
function walks.TaskThere(value, visitor)
	--: is(value, TaskThere)
	--: is(visitor, Visitor)
	walk_task_Task(value.task, visitor)
end

function kinds.Page(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.Page)
		local own = { note = kinds.Note(watcher).note(value.note), document = kind_document_Document(watcher).note(value.document), links = watching.list(kinds.Link(watcher)).note(value.links), sayings = watching.list(kinds.Saying(watcher)).note(value.sayings), tasks = watching.list(kinds.TaskThere(watcher)).note(value.tasks), board = watching.optional(kind_board_Board(watcher)).note(value.board) } --: is(own, Page)
		return own
	end
	--: is_function(note, { notebook.Page }, { Page })
	local function unwrap(value)
		--: is(value, notebook.Page)
		return { note = kinds.Note(watcher).unwrap(value.note), document = kind_document_Document(watcher).unwrap(value.document), links = watching.list(kinds.Link(watcher)).unwrap(value.links), sayings = value.sayings, tasks = watching.list(kinds.TaskThere(watcher)).unwrap(value.tasks), board = watching.optional(kind_board_Board(watcher)).unwrap(value.board) }
	end
	--: is_function(unwrap, { notebook.Page }, { notebook.Page })
	local function wrap(value)
		--: is(value, notebook.Page)
		return {
			note = kinds.Note(watcher).wrap(value.note),
			document = kind_document_Document(watcher).wrap(value.document),
			links = watching.list(kinds.Link(watcher)).wrap(value.links),
			sayings = value.sayings,
			tasks = watching.list(kinds.TaskThere(watcher)).wrap(value.tasks),
			board = watching.optional(kind_board_Board(watcher)).wrap(value.board),
		}
	end
	--: is_function(wrap, { notebook.Page }, { notebook.Page })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Page, { Watcher }, { watching.Kind(notebook.Page, Page) })
function texts.Page(value)
	--: is(value, Page)
	return watching.fields("Page", watching.field("note", texts.Note(value.note)) .. watching.field("document", document_watched.texts.Document(value.document)) .. watching.field("links", watching.list_text(texts.Link)(value.links)) .. watching.field("sayings", watching.list_text(texts.Saying)(value.sayings)) .. watching.field("tasks", watching.list_text(texts.TaskThere)(value.tasks)) .. watching.field("board", watching.optional_text(board_watched.texts.Board)(value.board)))
end
function walks.Page(value, visitor)
	--: is(value, Page)
	--: is(visitor, Visitor)
	walks.Note(value.note, visitor)
	walk_document_Document(value.document, visitor)
	watching.walk_list(walks.Link)(value.links, visitor)
	watching.walk_list(walks.TaskThere)(value.tasks, visitor)
	watching.walk_optional(walk_board_Board)(value.board, visitor)
end

function kinds.ToNote(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.ToNote)
		local own = { is = "note", part = watching.optional(watching.content(keeps(watcher, "ToNote.part"))).note(value.part), open = value.open } --: is(own, ToNote)
		if keeps(watcher, "ToNote.part") then ToNote_whole[own] = value end
		return own
	end
	--: is_function(note, { notebook.ToNote }, { ToNote })
	local function unwrap(value)
		--: is(value, notebook.ToNote)
		return ToNote_originals[value] or value
	end
	--: is_function(unwrap, { notebook.ToNote }, { notebook.ToNote })
	local function wrap(value)
		--: is(value, notebook.ToNote)
		local own_open = value.open
		local kept = {} --: is(kept, List(notebook.ToNote))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			is = "note",
			part = value.part,
			open = watching.called(own_open, kinds.Spot(watcher), watcher.began, function(result)
				local call = { does = "notebook.ToNote.open", on = on(), result = result } --: is(call, ToNote_open)
				return call
			end),
		} --: is(wrapped, notebook.ToNote)
		kept[1] = wrapped
		ToNote_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { notebook.ToNote }, { notebook.ToNote })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.ToNote, { Watcher }, { watching.Kind(notebook.ToNote, ToNote) })
function texts.ToNote(value)
	--: is(value, ToNote)
	return watching.fields("ToNote", watching.field("part", watching.optional_text(watching.content_text)(value.part)))
end
function walks.ToNote(value, visitor)
	--: is(value, ToNote)
	--: is(visitor, Visitor)
	local take = visitor.ToNote
	if take then take(value) end
end

function kinds.ToFile(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, notebook.ToFile)
		return { is = "file", file = kinds.AttachedFile(watcher).unwrap(value.file) }
	end
	--: is_function(unwrap, { notebook.ToFile }, { notebook.ToFile })
	local function wrap(value)
		--: is(value, notebook.ToFile)
		return {
			is = "file",
			file = kinds.AttachedFile(watcher).wrap(value.file),
		}
	end
	--: is_function(wrap, { notebook.ToFile }, { notebook.ToFile })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.ToFile, { Watcher }, { watching.Kind(notebook.ToFile, notebook.ToFile) })
function texts.ToFile(value)
	--: is(value, notebook.ToFile)
	return watching.fields("ToFile", watching.field("file", texts.AttachedFile(value.file)))
end
function walks.ToFile(value, visitor)
	--: is(value, notebook.ToFile)
	--: is(visitor, Visitor)
	walks.AttachedFile(value.file, visitor)
end

function kinds.ToAddress(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.ToAddress)
		local own = { is = "address", address = watching.content(keeps(watcher, "ToAddress.address")).note(value.address) } --: is(own, ToAddress)
		return own
	end
	--: is_function(note, { notebook.ToAddress }, { ToAddress })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.ToAddress, { Watcher }, { watching.Kind(notebook.ToAddress, ToAddress) })
function texts.ToAddress(value)
	--: is(value, ToAddress)
	return watching.fields("ToAddress", watching.field("address", watching.content_text(value.address)))
end

function kinds.ToNothing(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.ToNothing)
		local own = { is = "nothing yet", title = watching.content(keeps(watcher, "ToNothing.title")).note(value.title) } --: is(own, ToNothing)
		return own
	end
	--: is_function(note, { notebook.ToNothing }, { ToNothing })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.ToNothing, { Watcher }, { watching.Kind(notebook.ToNothing, ToNothing) })
function texts.ToNothing(value)
	--: is(value, ToNothing)
	return watching.fields("ToNothing", watching.field("title", watching.content_text(value.title)))
end

function kinds.ToUnknown(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.ToUnknown, { Watcher }, { watching.Kind(notebook.ToUnknown, notebook.ToUnknown) })
function texts.ToUnknown(value)
	--: is(value, notebook.ToUnknown)
	return watching.fields("ToUnknown", watching.field("why", watching.quoted(value.why)))
end

function kinds.Target(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.Target)
		if value.is == "note" then return kinds.ToNote(watcher).note(value)
		elseif value.is == "file" then return kinds.ToFile(watcher).note(value)
		elseif value.is == "address" then return kinds.ToAddress(watcher).note(value)
		elseif value.is == "nothing yet" then return kinds.ToNothing(watcher).note(value)
		else return kinds.ToUnknown(watcher).note(value) end
	end
	local function unwrap(value)
		--: is(value, notebook.Target)
		if value.is == "note" then return kinds.ToNote(watcher).unwrap(value)
		elseif value.is == "file" then return kinds.ToFile(watcher).unwrap(value)
		elseif value.is == "address" then return kinds.ToAddress(watcher).unwrap(value)
		elseif value.is == "nothing yet" then return kinds.ToNothing(watcher).unwrap(value)
		else return kinds.ToUnknown(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, notebook.Target)
		if value.is == "note" then return kinds.ToNote(watcher).wrap(value)
		elseif value.is == "file" then return kinds.ToFile(watcher).wrap(value)
		elseif value.is == "address" then return kinds.ToAddress(watcher).wrap(value)
		elseif value.is == "nothing yet" then return kinds.ToNothing(watcher).wrap(value)
		else return kinds.ToUnknown(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Target, { Watcher }, { watching.Kind(notebook.Target, Target) })
function texts.Target(value)
	--: is(value, Target)
		if value.is == "note" then return texts.ToNote(value)
		elseif value.is == "file" then return texts.ToFile(value)
		elseif value.is == "address" then return texts.ToAddress(value)
		elseif value.is == "nothing yet" then return texts.ToNothing(value)
		else return texts.ToUnknown(value) end
end
function walks.Target(value, visitor)
	--: is(value, Target)
	--: is(visitor, Visitor)
		if value.is == "note" then walks.ToNote(value, visitor)
		elseif value.is == "file" then walks.ToFile(value, visitor)
		elseif value.is == "address" then return
		elseif value.is == "nothing yet" then return
		else return end
end

function kinds.Link(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.Link)
		local own = { block = watching.optional(kind_document_TextBlock(watcher)).note(value.block), from_byte = value.from_byte, to_byte = value.to_byte, property_name = value.property_name, is_embedded = value.is_embedded, to = kinds.Target(watcher).note(value.to) } --: is(own, Link)
		return own
	end
	--: is_function(note, { notebook.Link }, { Link })
	local function unwrap(value)
		--: is(value, notebook.Link)
		return { block = value.block, from_byte = value.from_byte, to_byte = value.to_byte, property_name = value.property_name, is_embedded = value.is_embedded, to = kinds.Target(watcher).unwrap(value.to) }
	end
	--: is_function(unwrap, { notebook.Link }, { notebook.Link })
	local function wrap(value)
		--: is(value, notebook.Link)
		return {
			block = value.block,
			from_byte = value.from_byte,
			to_byte = value.to_byte,
			property_name = value.property_name,
			is_embedded = value.is_embedded,
			to = kinds.Target(watcher).wrap(value.to),
		}
	end
	--: is_function(wrap, { notebook.Link }, { notebook.Link })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Link, { Watcher }, { watching.Kind(notebook.Link, Link) })
function texts.Link(value)
	--: is(value, Link)
	return watching.fields("Link", watching.field("block", watching.optional_text(document_watched.texts.TextBlock)(value.block)) .. watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("property_name", watching.optional_text(watching.quoted)(value.property_name)) .. watching.field("is_embedded", watching.boolean_text(value.is_embedded)) .. watching.field("to", texts.Target(value.to)))
end
function walks.Link(value, visitor)
	--: is(value, Link)
	--: is(visitor, Visitor)
	walks.Target(value.to, visitor)
end

function kinds.Spot(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.Spot)
		local own = { page = kinds.Page(watcher).note(value.page), block = watching.optional(kind_document_Block(watcher)).note(value.block), is_part_lost = value.is_part_lost } --: is(own, Spot)
		return own
	end
	--: is_function(note, { notebook.Spot }, { Spot })
	local function unwrap(value)
		--: is(value, notebook.Spot)
		return { page = kinds.Page(watcher).unwrap(value.page), block = value.block, is_part_lost = value.is_part_lost }
	end
	--: is_function(unwrap, { notebook.Spot }, { notebook.Spot })
	local function wrap(value)
		--: is(value, notebook.Spot)
		return {
			page = kinds.Page(watcher).wrap(value.page),
			block = value.block,
			is_part_lost = value.is_part_lost,
		}
	end
	--: is_function(wrap, { notebook.Spot }, { notebook.Spot })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Spot, { Watcher }, { watching.Kind(notebook.Spot, Spot) })
function texts.Spot(value)
	--: is(value, Spot)
	return watching.fields("Spot", watching.field("page", texts.Page(value.page)) .. watching.field("block", watching.optional_text(document_watched.texts.Block)(value.block)) .. watching.field("is_part_lost", watching.boolean_text(value.is_part_lost)))
end
function walks.Spot(value, visitor)
	--: is(value, Spot)
	--: is(visitor, Visitor)
	walks.Page(value.page, visitor)
end

function kinds.Reference(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.Reference)
		local own = { page = kinds.Page(watcher).note(value.page), link = kinds.Link(watcher).note(value.link) } --: is(own, Reference)
		return own
	end
	--: is_function(note, { notebook.Reference }, { Reference })
	local function unwrap(value)
		--: is(value, notebook.Reference)
		return { page = kinds.Page(watcher).unwrap(value.page), link = kinds.Link(watcher).unwrap(value.link) }
	end
	--: is_function(unwrap, { notebook.Reference }, { notebook.Reference })
	local function wrap(value)
		--: is(value, notebook.Reference)
		return {
			page = kinds.Page(watcher).wrap(value.page),
			link = kinds.Link(watcher).wrap(value.link),
		}
	end
	--: is_function(wrap, { notebook.Reference }, { notebook.Reference })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Reference, { Watcher }, { watching.Kind(notebook.Reference, Reference) })
function texts.Reference(value)
	--: is(value, Reference)
	return watching.fields("Reference", watching.field("page", texts.Page(value.page)) .. watching.field("link", texts.Link(value.link)))
end
function walks.Reference(value, visitor)
	--: is(value, Reference)
	--: is(visitor, Visitor)
	walks.Page(value.page, visitor)
	walks.Link(value.link, visitor)
end

function kinds.GoalNote(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.GoalNote)
		local own = { is = "note", page = kinds.Page(watcher).note(value.page), block = watching.optional(kind_document_Block(watcher)).note(value.block) } --: is(own, GoalNote)
		return own
	end
	--: is_function(note, { notebook.GoalNote }, { GoalNote })
	local function unwrap(value)
		--: is(value, notebook.GoalNote)
		return { is = "note", page = kinds.Page(watcher).unwrap(value.page), block = value.block }
	end
	--: is_function(unwrap, { notebook.GoalNote }, { notebook.GoalNote })
	local function wrap(value)
		--: is(value, notebook.GoalNote)
		return {
			is = "note",
			page = kinds.Page(watcher).wrap(value.page),
			block = value.block,
		}
	end
	--: is_function(wrap, { notebook.GoalNote }, { notebook.GoalNote })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.GoalNote, { Watcher }, { watching.Kind(notebook.GoalNote, GoalNote) })
function texts.GoalNote(value)
	--: is(value, GoalNote)
	return watching.fields("GoalNote", watching.field("page", texts.Page(value.page)) .. watching.field("block", watching.optional_text(document_watched.texts.Block)(value.block)))
end
function walks.GoalNote(value, visitor)
	--: is(value, GoalNote)
	--: is(visitor, Visitor)
	walks.Page(value.page, visitor)
end

function kinds.Goal(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.Goal)
		if value.is == "note" then return kinds.GoalNote(watcher).note(value)
		elseif value.is == "file" then return kinds.ToFile(watcher).note(value)
		elseif value.is == "address" then return kinds.ToAddress(watcher).note(value)
		else return kinds.ToNothing(watcher).note(value) end
	end
	local function unwrap(value)
		--: is(value, notebook.Goal)
		if value.is == "note" then return kinds.GoalNote(watcher).unwrap(value)
		elseif value.is == "file" then return kinds.ToFile(watcher).unwrap(value)
		elseif value.is == "address" then return kinds.ToAddress(watcher).unwrap(value)
		else return kinds.ToNothing(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, notebook.Goal)
		if value.is == "note" then return kinds.GoalNote(watcher).wrap(value)
		elseif value.is == "file" then return kinds.ToFile(watcher).wrap(value)
		elseif value.is == "address" then return kinds.ToAddress(watcher).wrap(value)
		else return kinds.ToNothing(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Goal, { Watcher }, { watching.Kind(notebook.Goal, Goal) })
function texts.Goal(value)
	--: is(value, Goal)
		if value.is == "note" then return texts.GoalNote(value)
		elseif value.is == "file" then return texts.ToFile(value)
		elseif value.is == "address" then return texts.ToAddress(value)
		else return texts.ToNothing(value) end
end
function walks.Goal(value, visitor)
	--: is(value, Goal)
	--: is(visitor, Visitor)
		if value.is == "note" then walks.GoalNote(value, visitor)
		elseif value.is == "file" then walks.ToFile(value, visitor)
		elseif value.is == "address" then return
		else return end
end

function kinds.NewNote(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.NewNote)
		local own = { is = "new note", title = watching.optional(watching.content(keeps(watcher, "NewNote.title"))).note(value.title), day = value.day, blocks = watching.list(kind_document_Block(watcher)).note(value.blocks), properties = watching.list(kind_property_Property(watcher)).note(value.properties), board = watching.optional(kind_board_Board(watcher)).note(value.board), links = watching.optional(watching.list(kinds.NewNoteLink(watcher))).note(value.links) } --: is(own, NewNote)
		return own
	end
	--: is_function(note, { notebook.NewNote }, { NewNote })
	local function unwrap(value)
		--: is(value, notebook.NewNote)
		return { is = "new note", title = value.title, day = value.day, blocks = value.blocks, properties = value.properties, board = watching.optional(kind_board_Board(watcher)).unwrap(value.board), links = watching.optional(watching.list(kinds.NewNoteLink(watcher))).unwrap(value.links) }
	end
	--: is_function(unwrap, { notebook.NewNote }, { notebook.NewNote })
	local function wrap(value)
		--: is(value, notebook.NewNote)
		return {
			is = "new note",
			title = value.title,
			day = value.day,
			blocks = value.blocks,
			properties = value.properties,
			board = watching.optional(kind_board_Board(watcher)).wrap(value.board),
			links = watching.optional(watching.list(kinds.NewNoteLink(watcher))).wrap(value.links),
		}
	end
	--: is_function(wrap, { notebook.NewNote }, { notebook.NewNote })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.NewNote, { Watcher }, { watching.Kind(notebook.NewNote, NewNote) })
function texts.NewNote(value)
	--: is(value, NewNote)
	return watching.fields("NewNote", watching.field("title", watching.optional_text(watching.content_text)(value.title)) .. watching.field("day", watching.optional_text(days_watched.texts.Day)(value.day)) .. watching.field("blocks", watching.list_text(document_watched.texts.Block)(value.blocks)) .. watching.field("properties", watching.list_text(property_watched.texts.Property)(value.properties)) .. watching.field("board", watching.optional_text(board_watched.texts.Board)(value.board)) .. watching.field("links", watching.optional_text(watching.list_text(texts.NewNoteLink))(value.links)))
end
function walks.NewNote(value, visitor)
	--: is(value, NewNote)
	--: is(visitor, Visitor)
	watching.walk_optional(walk_board_Board)(value.board, visitor)
	watching.walk_optional(watching.walk_list(walks.NewNoteLink))(value.links, visitor)
end

function kinds.GoalNew(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.GoalNew)
		local own = { is = "new note", note = kinds.NewNote(watcher).note(value.note), block = watching.optional(kind_document_Block(watcher)).note(value.block) } --: is(own, GoalNew)
		return own
	end
	--: is_function(note, { notebook.GoalNew }, { GoalNew })
	local function unwrap(value)
		--: is(value, notebook.GoalNew)
		return { is = "new note", note = kinds.NewNote(watcher).unwrap(value.note), block = value.block }
	end
	--: is_function(unwrap, { notebook.GoalNew }, { notebook.GoalNew })
	local function wrap(value)
		--: is(value, notebook.GoalNew)
		return {
			is = "new note",
			note = kinds.NewNote(watcher).wrap(value.note),
			block = value.block,
		}
	end
	--: is_function(wrap, { notebook.GoalNew }, { notebook.GoalNew })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.GoalNew, { Watcher }, { watching.Kind(notebook.GoalNew, GoalNew) })
function texts.GoalNew(value)
	--: is(value, GoalNew)
	return watching.fields("GoalNew", watching.field("note", texts.NewNote(value.note)) .. watching.field("block", watching.optional_text(document_watched.texts.Block)(value.block)))
end
function walks.GoalNew(value, visitor)
	--: is(value, GoalNew)
	--: is(visitor, Visitor)
	walks.NewNote(value.note, visitor)
end

function kinds.GoalOfNew(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.GoalOfNew)
		if value.is == "note" then return kinds.GoalNote(watcher).note(value)
		elseif value.is == "file" then return kinds.ToFile(watcher).note(value)
		elseif value.is == "address" then return kinds.ToAddress(watcher).note(value)
		elseif value.is == "nothing yet" then return kinds.ToNothing(watcher).note(value)
		else return kinds.GoalNew(watcher).note(value) end
	end
	local function unwrap(value)
		--: is(value, notebook.GoalOfNew)
		if value.is == "note" then return kinds.GoalNote(watcher).unwrap(value)
		elseif value.is == "file" then return kinds.ToFile(watcher).unwrap(value)
		elseif value.is == "address" then return kinds.ToAddress(watcher).unwrap(value)
		elseif value.is == "nothing yet" then return kinds.ToNothing(watcher).unwrap(value)
		else return kinds.GoalNew(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, notebook.GoalOfNew)
		if value.is == "note" then return kinds.GoalNote(watcher).wrap(value)
		elseif value.is == "file" then return kinds.ToFile(watcher).wrap(value)
		elseif value.is == "address" then return kinds.ToAddress(watcher).wrap(value)
		elseif value.is == "nothing yet" then return kinds.ToNothing(watcher).wrap(value)
		else return kinds.GoalNew(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.GoalOfNew, { Watcher }, { watching.Kind(notebook.GoalOfNew, GoalOfNew) })
function texts.GoalOfNew(value)
	--: is(value, GoalOfNew)
		if value.is == "note" then return texts.GoalNote(value)
		elseif value.is == "file" then return texts.ToFile(value)
		elseif value.is == "address" then return texts.ToAddress(value)
		elseif value.is == "nothing yet" then return texts.ToNothing(value)
		else return texts.GoalNew(value) end
end
function walks.GoalOfNew(value, visitor)
	--: is(value, GoalOfNew)
	--: is(visitor, Visitor)
		if value.is == "note" then walks.GoalNote(value, visitor)
		elseif value.is == "file" then walks.ToFile(value, visitor)
		elseif value.is == "address" then return
		elseif value.is == "nothing yet" then return
		else walks.GoalNew(value, visitor) end
end

function kinds.NewNoteLink(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.NewNoteLink)
		local own = { block = kind_document_TextBlock(watcher).note(value.block), from_byte = value.from_byte, to_byte = value.to_byte, is_embedded = value.is_embedded, to = kinds.GoalOfNew(watcher).note(value.to) } --: is(own, NewNoteLink)
		return own
	end
	--: is_function(note, { notebook.NewNoteLink }, { NewNoteLink })
	local function unwrap(value)
		--: is(value, notebook.NewNoteLink)
		return { block = value.block, from_byte = value.from_byte, to_byte = value.to_byte, is_embedded = value.is_embedded, to = kinds.GoalOfNew(watcher).unwrap(value.to) }
	end
	--: is_function(unwrap, { notebook.NewNoteLink }, { notebook.NewNoteLink })
	local function wrap(value)
		--: is(value, notebook.NewNoteLink)
		return {
			block = value.block,
			from_byte = value.from_byte,
			to_byte = value.to_byte,
			is_embedded = value.is_embedded,
			to = kinds.GoalOfNew(watcher).wrap(value.to),
		}
	end
	--: is_function(wrap, { notebook.NewNoteLink }, { notebook.NewNoteLink })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.NewNoteLink, { Watcher }, { watching.Kind(notebook.NewNoteLink, NewNoteLink) })
function texts.NewNoteLink(value)
	--: is(value, NewNoteLink)
	return watching.fields("NewNoteLink", watching.field("block", document_watched.texts.TextBlock(value.block)) .. watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("is_embedded", watching.boolean_text(value.is_embedded)) .. watching.field("to", texts.GoalOfNew(value.to)))
end
function walks.NewNoteLink(value, visitor)
	--: is(value, NewNoteLink)
	--: is(visitor, Visitor)
	walks.GoalOfNew(value.to, visitor)
end

function kinds.NewBoard(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.NewBoard)
		local own = { is = "new board", page = kinds.Page(watcher).note(value.page), board = kind_board_Board(watcher).note(value.board) } --: is(own, NewBoard)
		return own
	end
	--: is_function(note, { notebook.NewBoard }, { NewBoard })
	local function unwrap(value)
		--: is(value, notebook.NewBoard)
		return { is = "new board", page = kinds.Page(watcher).unwrap(value.page), board = kind_board_Board(watcher).unwrap(value.board) }
	end
	--: is_function(unwrap, { notebook.NewBoard }, { notebook.NewBoard })
	local function wrap(value)
		--: is(value, notebook.NewBoard)
		return {
			is = "new board",
			page = kinds.Page(watcher).wrap(value.page),
			board = kind_board_Board(watcher).wrap(value.board),
		}
	end
	--: is_function(wrap, { notebook.NewBoard }, { notebook.NewBoard })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.NewBoard, { Watcher }, { watching.Kind(notebook.NewBoard, NewBoard) })
function texts.NewBoard(value)
	--: is(value, NewBoard)
	return watching.fields("NewBoard", watching.field("page", texts.Page(value.page)) .. watching.field("board", board_watched.texts.Board(value.board)))
end
function walks.NewBoard(value, visitor)
	--: is(value, NewBoard)
	--: is(visitor, Visitor)
	walks.Page(value.page, visitor)
	walk_board_Board(value.board, visitor)
end

function kinds.NewContent(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.NewContent)
		local own = { is = "new content", page = kinds.Page(watcher).note(value.page), document = kind_document_Document(watcher).note(value.document), joins = value.joins } --: is(own, NewContent)
		return own
	end
	--: is_function(note, { notebook.NewContent }, { NewContent })
	local function unwrap(value)
		--: is(value, notebook.NewContent)
		return { is = "new content", page = kinds.Page(watcher).unwrap(value.page), document = kind_document_Document(watcher).unwrap(value.document), joins = value.joins }
	end
	--: is_function(unwrap, { notebook.NewContent }, { notebook.NewContent })
	local function wrap(value)
		--: is(value, notebook.NewContent)
		return {
			is = "new content",
			page = kinds.Page(watcher).wrap(value.page),
			document = kind_document_Document(watcher).wrap(value.document),
			joins = value.joins,
		}
	end
	--: is_function(wrap, { notebook.NewContent }, { notebook.NewContent })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.NewContent, { Watcher }, { watching.Kind(notebook.NewContent, NewContent) })
function texts.NewContent(value)
	--: is(value, NewContent)
	return watching.fields("NewContent", watching.field("page", texts.Page(value.page)) .. watching.field("document", document_watched.texts.Document(value.document)) .. watching.field("joins", watching.optional_text(watching.boolean_text)(value.joins)))
end
function walks.NewContent(value, visitor)
	--: is(value, NewContent)
	--: is(visitor, Visitor)
	walks.Page(value.page, visitor)
	walk_document_Document(value.document, visitor)
end

function kinds.NewTitle(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.NewTitle)
		local own = { is = "new title", note = kinds.Note(watcher).note(value.note), title = watching.content(keeps(watcher, "NewTitle.title")).note(value.title) } --: is(own, NewTitle)
		return own
	end
	--: is_function(note, { notebook.NewTitle }, { NewTitle })
	local function unwrap(value)
		--: is(value, notebook.NewTitle)
		return { is = "new title", note = kinds.Note(watcher).unwrap(value.note), title = value.title }
	end
	--: is_function(unwrap, { notebook.NewTitle }, { notebook.NewTitle })
	local function wrap(value)
		--: is(value, notebook.NewTitle)
		return {
			is = "new title",
			note = kinds.Note(watcher).wrap(value.note),
			title = value.title,
		}
	end
	--: is_function(wrap, { notebook.NewTitle }, { notebook.NewTitle })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.NewTitle, { Watcher }, { watching.Kind(notebook.NewTitle, NewTitle) })
function texts.NewTitle(value)
	--: is(value, NewTitle)
	return watching.fields("NewTitle", watching.field("note", texts.Note(value.note)) .. watching.field("title", watching.content_text(value.title)))
end
function walks.NewTitle(value, visitor)
	--: is(value, NewTitle)
	--: is(visitor, Visitor)
	walks.Note(value.note, visitor)
end

function kinds.NewProperties(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.NewProperties)
		local own = { is = "new properties", note = kinds.Note(watcher).note(value.note), taken = watching.list(kind_property_Property(watcher)).note(value.taken), put = watching.list(kind_property_Property(watcher)).note(value.put) } --: is(own, NewProperties)
		return own
	end
	--: is_function(note, { notebook.NewProperties }, { NewProperties })
	local function unwrap(value)
		--: is(value, notebook.NewProperties)
		return { is = "new properties", note = kinds.Note(watcher).unwrap(value.note), taken = value.taken, put = value.put }
	end
	--: is_function(unwrap, { notebook.NewProperties }, { notebook.NewProperties })
	local function wrap(value)
		--: is(value, notebook.NewProperties)
		return {
			is = "new properties",
			note = kinds.Note(watcher).wrap(value.note),
			taken = value.taken,
			put = value.put,
		}
	end
	--: is_function(wrap, { notebook.NewProperties }, { notebook.NewProperties })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.NewProperties, { Watcher }, { watching.Kind(notebook.NewProperties, NewProperties) })
function texts.NewProperties(value)
	--: is(value, NewProperties)
	return watching.fields("NewProperties", watching.field("note", texts.Note(value.note)) .. watching.field("taken", watching.list_text(property_watched.texts.Property)(value.taken)) .. watching.field("put", watching.list_text(property_watched.texts.Property)(value.put)))
end
function walks.NewProperties(value, visitor)
	--: is(value, NewProperties)
	--: is(visitor, Visitor)
	walks.Note(value.note, visitor)
end

function kinds.NewHeading(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.NewHeading)
		local own = { is = "new heading", page = kinds.Page(watcher).note(value.page), block = kind_document_TextBlock(watcher).note(value.block), text = watching.content(keeps(watcher, "NewHeading.text")).note(value.text) } --: is(own, NewHeading)
		return own
	end
	--: is_function(note, { notebook.NewHeading }, { NewHeading })
	local function unwrap(value)
		--: is(value, notebook.NewHeading)
		return { is = "new heading", page = kinds.Page(watcher).unwrap(value.page), block = value.block, text = value.text }
	end
	--: is_function(unwrap, { notebook.NewHeading }, { notebook.NewHeading })
	local function wrap(value)
		--: is(value, notebook.NewHeading)
		return {
			is = "new heading",
			page = kinds.Page(watcher).wrap(value.page),
			block = value.block,
			text = value.text,
		}
	end
	--: is_function(wrap, { notebook.NewHeading }, { notebook.NewHeading })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.NewHeading, { Watcher }, { watching.Kind(notebook.NewHeading, NewHeading) })
function texts.NewHeading(value)
	--: is(value, NewHeading)
	return watching.fields("NewHeading", watching.field("page", texts.Page(value.page)) .. watching.field("block", document_watched.texts.TextBlock(value.block)) .. watching.field("text", watching.content_text(value.text)))
end
function walks.NewHeading(value, visitor)
	--: is(value, NewHeading)
	--: is(visitor, Visitor)
	walks.Page(value.page, visitor)
end

function kinds.NewSayings(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.NewSayings)
		local own = { is = "new sayings", page = kinds.Page(watcher).note(value.page), block = kind_document_Block(watcher).note(value.block), taken = watching.list(kind_property_Property(watcher)).note(value.taken), put = watching.list(kind_property_Property(watcher)).note(value.put) } --: is(own, NewSayings)
		return own
	end
	--: is_function(note, { notebook.NewSayings }, { NewSayings })
	local function unwrap(value)
		--: is(value, notebook.NewSayings)
		return { is = "new sayings", page = kinds.Page(watcher).unwrap(value.page), block = value.block, taken = value.taken, put = value.put }
	end
	--: is_function(unwrap, { notebook.NewSayings }, { notebook.NewSayings })
	local function wrap(value)
		--: is(value, notebook.NewSayings)
		return {
			is = "new sayings",
			page = kinds.Page(watcher).wrap(value.page),
			block = value.block,
			taken = value.taken,
			put = value.put,
		}
	end
	--: is_function(wrap, { notebook.NewSayings }, { notebook.NewSayings })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.NewSayings, { Watcher }, { watching.Kind(notebook.NewSayings, NewSayings) })
function texts.NewSayings(value)
	--: is(value, NewSayings)
	return watching.fields("NewSayings", watching.field("page", texts.Page(value.page)) .. watching.field("block", document_watched.texts.Block(value.block)) .. watching.field("taken", watching.list_text(property_watched.texts.Property)(value.taken)) .. watching.field("put", watching.list_text(property_watched.texts.Property)(value.put)))
end
function walks.NewSayings(value, visitor)
	--: is(value, NewSayings)
	--: is(visitor, Visitor)
	walks.Page(value.page, visitor)
end

function kinds.NewLink(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.NewLink)
		local own = { is = "new link", page = kinds.Page(watcher).note(value.page), block = kind_document_TextBlock(watcher).note(value.block), from_byte = value.from_byte, to_byte = value.to_byte, is_embedded = value.is_embedded, to = kinds.Goal(watcher).note(value.to) } --: is(own, NewLink)
		return own
	end
	--: is_function(note, { notebook.NewLink }, { NewLink })
	local function unwrap(value)
		--: is(value, notebook.NewLink)
		return { is = "new link", page = kinds.Page(watcher).unwrap(value.page), block = value.block, from_byte = value.from_byte, to_byte = value.to_byte, is_embedded = value.is_embedded, to = kinds.Goal(watcher).unwrap(value.to) }
	end
	--: is_function(unwrap, { notebook.NewLink }, { notebook.NewLink })
	local function wrap(value)
		--: is(value, notebook.NewLink)
		return {
			is = "new link",
			page = kinds.Page(watcher).wrap(value.page),
			block = value.block,
			from_byte = value.from_byte,
			to_byte = value.to_byte,
			is_embedded = value.is_embedded,
			to = kinds.Goal(watcher).wrap(value.to),
		}
	end
	--: is_function(wrap, { notebook.NewLink }, { notebook.NewLink })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.NewLink, { Watcher }, { watching.Kind(notebook.NewLink, NewLink) })
function texts.NewLink(value)
	--: is(value, NewLink)
	return watching.fields("NewLink", watching.field("page", texts.Page(value.page)) .. watching.field("block", document_watched.texts.TextBlock(value.block)) .. watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("is_embedded", watching.boolean_text(value.is_embedded)) .. watching.field("to", texts.Goal(value.to)))
end
function walks.NewLink(value, visitor)
	--: is(value, NewLink)
	--: is(visitor, Visitor)
	walks.Page(value.page, visitor)
	walks.Goal(value.to, visitor)
end

function kinds.Removal(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.Removal)
		local own = { is = "removal", note = kinds.Note(watcher).note(value.note) } --: is(own, Removal)
		return own
	end
	--: is_function(note, { notebook.Removal }, { Removal })
	local function unwrap(value)
		--: is(value, notebook.Removal)
		return { is = "removal", note = kinds.Note(watcher).unwrap(value.note) }
	end
	--: is_function(unwrap, { notebook.Removal }, { notebook.Removal })
	local function wrap(value)
		--: is(value, notebook.Removal)
		return {
			is = "removal",
			note = kinds.Note(watcher).wrap(value.note),
		}
	end
	--: is_function(wrap, { notebook.Removal }, { notebook.Removal })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Removal, { Watcher }, { watching.Kind(notebook.Removal, Removal) })
function texts.Removal(value)
	--: is(value, Removal)
	return watching.fields("Removal", watching.field("note", texts.Note(value.note)))
end
function walks.Removal(value, visitor)
	--: is(value, Removal)
	--: is(visitor, Visitor)
	walks.Note(value.note, visitor)
end

function kinds.Edit(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.Edit)
		if value.is == "new note" then return kinds.NewNote(watcher).note(value)
		elseif value.is == "new content" then return kinds.NewContent(watcher).note(value)
		elseif value.is == "new board" then return kinds.NewBoard(watcher).note(value)
		elseif value.is == "new title" then return kinds.NewTitle(watcher).note(value)
		elseif value.is == "new properties" then return kinds.NewProperties(watcher).note(value)
		elseif value.is == "new heading" then return kinds.NewHeading(watcher).note(value)
		elseif value.is == "new sayings" then return kinds.NewSayings(watcher).note(value)
		elseif value.is == "new link" then return kinds.NewLink(watcher).note(value)
		else return kinds.Removal(watcher).note(value) end
	end
	local function unwrap(value)
		--: is(value, notebook.Edit)
		if value.is == "new note" then return kinds.NewNote(watcher).unwrap(value)
		elseif value.is == "new content" then return kinds.NewContent(watcher).unwrap(value)
		elseif value.is == "new board" then return kinds.NewBoard(watcher).unwrap(value)
		elseif value.is == "new title" then return kinds.NewTitle(watcher).unwrap(value)
		elseif value.is == "new properties" then return kinds.NewProperties(watcher).unwrap(value)
		elseif value.is == "new heading" then return kinds.NewHeading(watcher).unwrap(value)
		elseif value.is == "new sayings" then return kinds.NewSayings(watcher).unwrap(value)
		elseif value.is == "new link" then return kinds.NewLink(watcher).unwrap(value)
		else return kinds.Removal(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, notebook.Edit)
		if value.is == "new note" then return kinds.NewNote(watcher).wrap(value)
		elseif value.is == "new content" then return kinds.NewContent(watcher).wrap(value)
		elseif value.is == "new board" then return kinds.NewBoard(watcher).wrap(value)
		elseif value.is == "new title" then return kinds.NewTitle(watcher).wrap(value)
		elseif value.is == "new properties" then return kinds.NewProperties(watcher).wrap(value)
		elseif value.is == "new heading" then return kinds.NewHeading(watcher).wrap(value)
		elseif value.is == "new sayings" then return kinds.NewSayings(watcher).wrap(value)
		elseif value.is == "new link" then return kinds.NewLink(watcher).wrap(value)
		else return kinds.Removal(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Edit, { Watcher }, { watching.Kind(notebook.Edit, Edit) })
function texts.Edit(value)
	--: is(value, Edit)
		if value.is == "new note" then return texts.NewNote(value)
		elseif value.is == "new content" then return texts.NewContent(value)
		elseif value.is == "new board" then return texts.NewBoard(value)
		elseif value.is == "new title" then return texts.NewTitle(value)
		elseif value.is == "new properties" then return texts.NewProperties(value)
		elseif value.is == "new heading" then return texts.NewHeading(value)
		elseif value.is == "new sayings" then return texts.NewSayings(value)
		elseif value.is == "new link" then return texts.NewLink(value)
		else return texts.Removal(value) end
end
function walks.Edit(value, visitor)
	--: is(value, Edit)
	--: is(visitor, Visitor)
		if value.is == "new note" then walks.NewNote(value, visitor)
		elseif value.is == "new content" then walks.NewContent(value, visitor)
		elseif value.is == "new board" then walks.NewBoard(value, visitor)
		elseif value.is == "new title" then walks.NewTitle(value, visitor)
		elseif value.is == "new properties" then walks.NewProperties(value, visitor)
		elseif value.is == "new heading" then walks.NewHeading(value, visitor)
		elseif value.is == "new sayings" then walks.NewSayings(value, visitor)
		elseif value.is == "new link" then walks.NewLink(value, visitor)
		else walks.Removal(value, visitor) end
end

function kinds.Changed(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.Changed)
		local own = { notes = watching.list(kinds.Note(watcher)).note(value.notes), count_others = value.count_others, losses = value.losses, undo = value.undo } --: is(own, Changed)
		if keeps(watcher, "Note.title") and keeps(watcher, "Text.text") then Changed_whole[own] = value end
		return own
	end
	--: is_function(note, { notebook.Changed }, { Changed })
	local function unwrap(value)
		--: is(value, notebook.Changed)
		return Changed_originals[value] or value
	end
	--: is_function(unwrap, { notebook.Changed }, { notebook.Changed })
	local function wrap(value)
		--: is(value, notebook.Changed)
		local own_undo = value.undo
		local kept = {} --: is(kept, List(notebook.Changed))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			notes = watching.list(kinds.Note(watcher)).wrap(value.notes),
			count_others = value.count_others,
			losses = value.losses,
			undo = watching.called(own_undo, watching.nothing, watcher.began, function(result)
				local call = { does = "notebook.Changed.undo", on = on(), result = result } --: is(call, Changed_undo)
				return call
			end),
		} --: is(wrapped, notebook.Changed)
		kept[1] = wrapped
		Changed_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { notebook.Changed }, { notebook.Changed })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Changed, { Watcher }, { watching.Kind(notebook.Changed, Changed) })
function texts.Changed(value)
	--: is(value, Changed)
	return watching.fields("Changed", watching.field("notes", watching.list_text(texts.Note)(value.notes)) .. watching.field("count_others", watching.number_text(value.count_others)) .. watching.field("losses", watching.list_text(watching.loss_text)(value.losses)))
end
function walks.Changed(value, visitor)
	--: is(value, Changed)
	--: is(visitor, Visitor)
	local take = visitor.Changed
	if take then take(value) end
	watching.walk_list(walks.Note)(value.notes, visitor)
end

function kinds.Foreseen(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.Foreseen)
		local own = { pages = watching.list(kinds.Page(watcher)).note(value.pages), count_others = value.count_others, losses = value.losses } --: is(own, Foreseen)
		return own
	end
	--: is_function(note, { notebook.Foreseen }, { Foreseen })
	local function unwrap(value)
		--: is(value, notebook.Foreseen)
		return { pages = watching.list(kinds.Page(watcher)).unwrap(value.pages), count_others = value.count_others, losses = value.losses }
	end
	--: is_function(unwrap, { notebook.Foreseen }, { notebook.Foreseen })
	local function wrap(value)
		--: is(value, notebook.Foreseen)
		return {
			pages = watching.list(kinds.Page(watcher)).wrap(value.pages),
			count_others = value.count_others,
			losses = value.losses,
		}
	end
	--: is_function(wrap, { notebook.Foreseen }, { notebook.Foreseen })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Foreseen, { Watcher }, { watching.Kind(notebook.Foreseen, Foreseen) })
function texts.Foreseen(value)
	--: is(value, Foreseen)
	return watching.fields("Foreseen", watching.field("pages", watching.list_text(texts.Page)(value.pages)) .. watching.field("count_others", watching.number_text(value.count_others)) .. watching.field("losses", watching.list_text(watching.loss_text)(value.losses)))
end
function walks.Foreseen(value, visitor)
	--: is(value, Foreseen)
	--: is(visitor, Visitor)
	watching.walk_list(walks.Page)(value.pages, visitor)
end

function kinds.NoteAdded(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.NoteAdded)
		local own = { is = "added", note = kinds.Note(watcher).note(value.note) } --: is(own, NoteAdded)
		return own
	end
	--: is_function(note, { notebook.NoteAdded }, { NoteAdded })
	local function unwrap(value)
		--: is(value, notebook.NoteAdded)
		return { is = "added", note = kinds.Note(watcher).unwrap(value.note) }
	end
	--: is_function(unwrap, { notebook.NoteAdded }, { notebook.NoteAdded })
	local function wrap(value)
		--: is(value, notebook.NoteAdded)
		return {
			is = "added",
			note = kinds.Note(watcher).wrap(value.note),
		}
	end
	--: is_function(wrap, { notebook.NoteAdded }, { notebook.NoteAdded })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.NoteAdded, { Watcher }, { watching.Kind(notebook.NoteAdded, NoteAdded) })
function texts.NoteAdded(value)
	--: is(value, NoteAdded)
	return watching.fields("NoteAdded", watching.field("note", texts.Note(value.note)))
end
function walks.NoteAdded(value, visitor)
	--: is(value, NoteAdded)
	--: is(visitor, Visitor)
	walks.Note(value.note, visitor)
end

function kinds.NoteChanged(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.NoteChanged)
		local own = { is = "changed", note = kinds.Note(watcher).note(value.note) } --: is(own, NoteChanged)
		return own
	end
	--: is_function(note, { notebook.NoteChanged }, { NoteChanged })
	local function unwrap(value)
		--: is(value, notebook.NoteChanged)
		return { is = "changed", note = kinds.Note(watcher).unwrap(value.note) }
	end
	--: is_function(unwrap, { notebook.NoteChanged }, { notebook.NoteChanged })
	local function wrap(value)
		--: is(value, notebook.NoteChanged)
		return {
			is = "changed",
			note = kinds.Note(watcher).wrap(value.note),
		}
	end
	--: is_function(wrap, { notebook.NoteChanged }, { notebook.NoteChanged })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.NoteChanged, { Watcher }, { watching.Kind(notebook.NoteChanged, NoteChanged) })
function texts.NoteChanged(value)
	--: is(value, NoteChanged)
	return watching.fields("NoteChanged", watching.field("note", texts.Note(value.note)))
end
function walks.NoteChanged(value, visitor)
	--: is(value, NoteChanged)
	--: is(visitor, Visitor)
	walks.Note(value.note, visitor)
end

function kinds.NoteRemoved(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.NoteRemoved)
		local own = { is = "removed", note = kinds.Note(watcher).note(value.note) } --: is(own, NoteRemoved)
		return own
	end
	--: is_function(note, { notebook.NoteRemoved }, { NoteRemoved })
	local function unwrap(value)
		--: is(value, notebook.NoteRemoved)
		return { is = "removed", note = kinds.Note(watcher).unwrap(value.note) }
	end
	--: is_function(unwrap, { notebook.NoteRemoved }, { notebook.NoteRemoved })
	local function wrap(value)
		--: is(value, notebook.NoteRemoved)
		return {
			is = "removed",
			note = kinds.Note(watcher).wrap(value.note),
		}
	end
	--: is_function(wrap, { notebook.NoteRemoved }, { notebook.NoteRemoved })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.NoteRemoved, { Watcher }, { watching.Kind(notebook.NoteRemoved, NoteRemoved) })
function texts.NoteRemoved(value)
	--: is(value, NoteRemoved)
	return watching.fields("NoteRemoved", watching.field("note", texts.Note(value.note)))
end
function walks.NoteRemoved(value, visitor)
	--: is(value, NoteRemoved)
	--: is(visitor, Visitor)
	walks.Note(value.note, visitor)
end

function kinds.Happening(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, notebook.Happening)
		if value.is == "added" then return kinds.NoteAdded(watcher).note(value)
		elseif value.is == "changed" then return kinds.NoteChanged(watcher).note(value)
		else return kinds.NoteRemoved(watcher).note(value) end
	end
	local function unwrap(value)
		--: is(value, notebook.Happening)
		if value.is == "added" then return kinds.NoteAdded(watcher).unwrap(value)
		elseif value.is == "changed" then return kinds.NoteChanged(watcher).unwrap(value)
		else return kinds.NoteRemoved(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, notebook.Happening)
		if value.is == "added" then return kinds.NoteAdded(watcher).wrap(value)
		elseif value.is == "changed" then return kinds.NoteChanged(watcher).wrap(value)
		else return kinds.NoteRemoved(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Happening, { Watcher }, { watching.Kind(notebook.Happening, Happening) })
function texts.Happening(value)
	--: is(value, Happening)
		if value.is == "added" then return texts.NoteAdded(value)
		elseif value.is == "changed" then return texts.NoteChanged(value)
		else return texts.NoteRemoved(value) end
end
function walks.Happening(value, visitor)
	--: is(value, Happening)
	--: is(visitor, Visitor)
		if value.is == "added" then walks.NoteAdded(value, visitor)
		elseif value.is == "changed" then walks.NoteChanged(value, visitor)
		else walks.NoteRemoved(value, visitor) end
end

function kinds.Notebook(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, notebook.Notebook)
		return Notebook_originals[value] or value
	end
	--: is_function(unwrap, { notebook.Notebook }, { notebook.Notebook })
	local function wrap(value)
		--: is(value, notebook.Notebook)
		local own_find_one = value.find_one
		local own_find = value.find
		local own_change = value.change
		local own_foresee = value.foresee
		local own_write_down = value.write_down
		local own_note_of_day = value.note_of_day
		local own_add_file = value.add_file
		local own_follow_changes = value.follow_changes
		local kept = {} --: is(kept, List(notebook.Notebook))
		local function on() return kept[1] or value end
		local wrapped = {
			find_one = function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_find_one(watching.text.unwrap(given), own_told) end, watching.optional(kinds.Note(watcher)), watcher.began, function(result)
				local call = { does = "notebook.Notebook.find_one", on = on(), given = given_noted, result = result } --: is(call, Notebook_find_one)
				return call
			end)(told)
		end,
			name = value.name,
			find = function(given, told)
			local given_noted = watching.list(kind_property_Condition(watcher)).note(given)
			return watching.listed(function(own_told) return own_find(watching.list(kind_property_Condition(watcher)).unwrap(given), own_told) end, kinds.Note(watcher), watcher.began, function(part, result)
				local call = { does = "notebook.Notebook.find", on = on(), given = given_noted, part = part, result = result } --: is(call, Notebook_find)
				return call
			end, 1)(told)
		end,
			change = function(given, told)
			local given_noted = watching.list(kinds.Edit(watcher)).note(given)
			return watching.called(function(own_told) return own_change(watching.list(kinds.Edit(watcher)).unwrap(given), own_told) end, kinds.Changed(watcher), watcher.began, function(result)
				local call = { does = "notebook.Notebook.change", on = on(), given = given_noted, result = result } --: is(call, Notebook_change)
				return call
			end)(told)
		end,
			foresee = function(given, told)
			local given_noted = watching.list(kinds.Edit(watcher)).note(given)
			return watching.called(function(own_told) return own_foresee(watching.list(kinds.Edit(watcher)).unwrap(given), own_told) end, kinds.Foreseen(watcher), watcher.began, function(result)
				local call = { does = "notebook.Notebook.foresee", on = on(), given = given_noted, result = result } --: is(call, Notebook_foresee)
				return call
			end)(told)
		end,
			write_down = function(given, told)
			local given_noted = watching.content(keeps(watcher, "Notebook.write_down")).note(given)
			return watching.called(function(own_told) return own_write_down(watching.content(keeps(watcher, "Notebook.write_down")).unwrap(given), own_told) end, kinds.Note(watcher), watcher.began, function(result)
				local call = { does = "notebook.Notebook.write_down", on = on(), given = given_noted, result = result } --: is(call, Notebook_write_down)
				return call
			end)(told)
		end,
			note_of_day = own_note_of_day and function(given, told)
			local given_noted = kind_days_Day(watcher).note(given)
			return watching.called(function(own_told) return own_note_of_day(kind_days_Day(watcher).unwrap(given), own_told) end, kinds.Note(watcher), watcher.began, function(result)
				local call = { does = "notebook.Notebook.note_of_day", on = on(), given = given_noted, result = result } --: is(call, Notebook_note_of_day)
				return call
			end)(told)
		end or nil,
			add_file = own_add_file and function(given, told)
			local given_noted = kinds.NewFile(watcher).note(given)
			return watching.called(function(own_told) return own_add_file(kinds.NewFile(watcher).unwrap(given), own_told) end, kinds.AttachedFile(watcher), watcher.began, function(result)
				local call = { does = "notebook.Notebook.add_file", on = on(), given = given_noted, result = result } --: is(call, Notebook_add_file)
				return call
			end)(told)
		end or nil,
			follow_changes = own_follow_changes and watching.followed(own_follow_changes, kinds.Happening(watcher), watcher.began, function(heard)
				local call = { does = "notebook.Notebook.follow_changes", on = on(), heard = heard } --: is(call, Notebook_follow_changes)
				return call
			end) or nil,
		} --: is(wrapped, notebook.Notebook)
		kept[1] = wrapped
		Notebook_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { notebook.Notebook }, { notebook.Notebook })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Notebook, { Watcher }, { watching.Kind(notebook.Notebook, notebook.Notebook) })
function texts.Notebook(value)
	--: is(value, notebook.Notebook)
	return watching.fields("Notebook", watching.field("name", watching.quoted(value.name)))
end
function walks.Notebook(value, visitor)
	--: is(value, notebook.Notebook)
	--: is(visitor, Visitor)
	local take = visitor.Notebook
	if take then take(value) end
end

function M.AttachedFile(value, watcher)
	--: is(value, notebook.AttachedFile)
	--: is(watcher, Watcher)
	return kinds.AttachedFile(watcher).wrap(value)
end
--: is_function(M.AttachedFile, { notebook.AttachedFile, Watcher }, { notebook.AttachedFile })

function M.Note(value, watcher)
	--: is(value, notebook.Note)
	--: is(watcher, Watcher)
	return kinds.Note(watcher).wrap(value)
end
--: is_function(M.Note, { notebook.Note, Watcher }, { notebook.Note })

function M.ToNote(value, watcher)
	--: is(value, notebook.ToNote)
	--: is(watcher, Watcher)
	return kinds.ToNote(watcher).wrap(value)
end
--: is_function(M.ToNote, { notebook.ToNote, Watcher }, { notebook.ToNote })

function M.Changed(value, watcher)
	--: is(value, notebook.Changed)
	--: is(watcher, Watcher)
	return kinds.Changed(watcher).wrap(value)
end
--: is_function(M.Changed, { notebook.Changed, Watcher }, { notebook.Changed })

function M.Notebook(value, watcher)
	--: is(value, notebook.Notebook)
	--: is(watcher, Watcher)
	return kinds.Notebook(watcher).wrap(value)
end
--: is_function(M.Notebook, { notebook.Notebook, Watcher }, { notebook.Notebook })

function M.whole_Note(value)
	--: is(value, Note)
	return Note_whole[value]
end
--: is_function(M.whole_Note, { Note }, { Optional(notebook.Note) })

function M.whole_ToNote(value)
	--: is(value, ToNote)
	return ToNote_whole[value]
end
--: is_function(M.whole_ToNote, { ToNote }, { Optional(notebook.ToNote) })

function M.whole_Changed(value)
	--: is(value, Changed)
	return Changed_whole[value]
end
--: is_function(M.whole_Changed, { Changed }, { Optional(notebook.Changed) })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "board.Board.change" then
		board_watched.visit(call, board_visitor(visitor))
	elseif call.does == "document.Document.change" then
		document_watched.visit(call, document_visitor(visitor))
	elseif call.does == "document.Document.suggest" then
		document_watched.visit(call, document_visitor(visitor))
	elseif call.does == "document.Document.read_picture" then
		document_watched.visit(call, document_visitor(visitor))
	elseif call.does == "document.Document.find_in_source" then
		document_watched.visit(call, document_visitor(visitor))
	elseif call.does == "document.Reader.read" then
		document_watched.visit(call, document_visitor(visitor))
	elseif call.does == "document.Writer.write" then
		document_watched.visit(call, document_visitor(visitor))
	elseif call.does == "property.UnreadText.read" then
		property_watched.visit(call, property_visitor(visitor))
	elseif call.does == "task.Task.finish" then
		task_watched.visit(call, task_visitor(visitor))
	elseif call.does == "task.Task.reopen" then
		task_watched.visit(call, task_visitor(visitor))
	elseif call.does == "task.Task.change" then
		task_watched.visit(call, task_visitor(visitor))
	elseif call.does == "task.Task.add_part" then
		task_watched.visit(call, task_visitor(visitor))
	elseif call.does == "task.Task.remove" then
		task_watched.visit(call, task_visitor(visitor))
	elseif call.does == "task.TaskList.list_tasks" then
		task_watched.visit(call, task_visitor(visitor))
	elseif call.does == "task.TaskList.find_one" then
		task_watched.visit(call, task_visitor(visitor))
	elseif call.does == "task.TaskList.add_task" then
		task_watched.visit(call, task_visitor(visitor))
	elseif call.does == "task.TaskList.follow_changes" then
		task_watched.visit(call, task_visitor(visitor))
	elseif call.does == "task.TaskList.remove_with_all_tasks" then
		task_watched.visit(call, task_visitor(visitor))
	elseif call.does == "task.TaskAccount.list_task_lists" then
		task_watched.visit(call, task_visitor(visitor))
	elseif call.does == "task.TaskAccount.add_task_list" then
		task_watched.visit(call, task_visitor(visitor))
	elseif call.does == "notebook.AttachedFile.read" then
		walks.AttachedFile(call.on, visitor)
	elseif call.does == "notebook.Note.read" then
		walks.Note(call.on, visitor)
		watching.walk_result(walks.Page)(call.result, visitor)
	elseif call.does == "notebook.Note.list_links_here" then
		walks.Note(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Reference))(call.result, visitor)
	elseif call.does == "notebook.ToNote.open" then
		walks.ToNote(call.on, visitor)
		watching.walk_result(walks.Spot)(call.result, visitor)
	elseif call.does == "notebook.Changed.undo" then
		walks.Changed(call.on, visitor)
	elseif call.does == "notebook.Notebook.find_one" then
		walks.Notebook(call.on, visitor)
		watching.walk_result(watching.walk_optional(walks.Note))(call.result, visitor)
	elseif call.does == "notebook.Notebook.find" then
		walks.Notebook(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Note))(call.result, visitor)
	elseif call.does == "notebook.Notebook.change" then
		walks.Notebook(call.on, visitor)
		watching.walk_list(walks.Edit)(call.given, visitor)
		watching.walk_result(walks.Changed)(call.result, visitor)
	elseif call.does == "notebook.Notebook.foresee" then
		walks.Notebook(call.on, visitor)
		watching.walk_list(walks.Edit)(call.given, visitor)
		watching.walk_result(walks.Foreseen)(call.result, visitor)
	elseif call.does == "notebook.Notebook.write_down" then
		walks.Notebook(call.on, visitor)
		watching.walk_result(walks.Note)(call.result, visitor)
	elseif call.does == "notebook.Notebook.note_of_day" then
		walks.Notebook(call.on, visitor)
		watching.walk_result(walks.Note)(call.result, visitor)
	elseif call.does == "notebook.Notebook.add_file" then
		walks.Notebook(call.on, visitor)
		watching.walk_result(walks.AttachedFile)(call.result, visitor)
	else
		walks.Notebook(call.on, visitor)
		watching.walk_heard(walks.Happening)(call.heard, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "board.Board.change" then
		return board_watched.to_text(call)
	elseif call.does == "document.Document.change" then
		return document_watched.to_text(call)
	elseif call.does == "document.Document.suggest" then
		return document_watched.to_text(call)
	elseif call.does == "document.Document.read_picture" then
		return document_watched.to_text(call)
	elseif call.does == "document.Document.find_in_source" then
		return document_watched.to_text(call)
	elseif call.does == "document.Reader.read" then
		return document_watched.to_text(call)
	elseif call.does == "document.Writer.write" then
		return document_watched.to_text(call)
	elseif call.does == "property.UnreadText.read" then
		return property_watched.to_text(call)
	elseif call.does == "task.Task.finish" then
		return task_watched.to_text(call)
	elseif call.does == "task.Task.reopen" then
		return task_watched.to_text(call)
	elseif call.does == "task.Task.change" then
		return task_watched.to_text(call)
	elseif call.does == "task.Task.add_part" then
		return task_watched.to_text(call)
	elseif call.does == "task.Task.remove" then
		return task_watched.to_text(call)
	elseif call.does == "task.TaskList.list_tasks" then
		return task_watched.to_text(call)
	elseif call.does == "task.TaskList.find_one" then
		return task_watched.to_text(call)
	elseif call.does == "task.TaskList.add_task" then
		return task_watched.to_text(call)
	elseif call.does == "task.TaskList.follow_changes" then
		return task_watched.to_text(call)
	elseif call.does == "task.TaskList.remove_with_all_tasks" then
		return task_watched.to_text(call)
	elseif call.does == "task.TaskAccount.list_task_lists" then
		return task_watched.to_text(call)
	elseif call.does == "task.TaskAccount.add_task_list" then
		return task_watched.to_text(call)
	elseif call.does == "notebook.AttachedFile.read" then
		return texts.AttachedFile(call.on) .. ": read()" .. watching.result_text(watching.content_text)(call.result)
	elseif call.does == "notebook.Note.read" then
		return texts.Note(call.on) .. ": read()" .. watching.result_text(texts.Page)(call.result)
	elseif call.does == "notebook.Note.list_links_here" then
		return texts.Note(call.on) .. ": list_links_here()" .. watching.result_text(watching.list_text(texts.Reference))(call.result)
	elseif call.does == "notebook.ToNote.open" then
		return texts.ToNote(call.on) .. ": open()" .. watching.result_text(texts.Spot)(call.result)
	elseif call.does == "notebook.Changed.undo" then
		return texts.Changed(call.on) .. ": undo()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "notebook.Notebook.find_one" then
		return texts.Notebook(call.on) .. ": find_one(" .. watching.quoted(call.given) .. ")" .. watching.result_text(watching.optional_text(texts.Note))(call.result)
	elseif call.does == "notebook.Notebook.find" then
		return texts.Notebook(call.on) .. ": find(" .. watching.list_text(property_watched.texts.Condition)(call.given) .. ", part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Note))(call.result)
	elseif call.does == "notebook.Notebook.change" then
		return texts.Notebook(call.on) .. ": change(" .. watching.list_text(texts.Edit)(call.given) .. ")" .. watching.result_text(texts.Changed)(call.result)
	elseif call.does == "notebook.Notebook.foresee" then
		return texts.Notebook(call.on) .. ": foresee(" .. watching.list_text(texts.Edit)(call.given) .. ")" .. watching.result_text(texts.Foreseen)(call.result)
	elseif call.does == "notebook.Notebook.write_down" then
		return texts.Notebook(call.on) .. ": write_down(" .. watching.content_text(call.given) .. ")" .. watching.result_text(texts.Note)(call.result)
	elseif call.does == "notebook.Notebook.note_of_day" then
		return texts.Notebook(call.on) .. ": note_of_day(" .. days_watched.texts.Day(call.given) .. ")" .. watching.result_text(texts.Note)(call.result)
	elseif call.does == "notebook.Notebook.add_file" then
		return texts.Notebook(call.on) .. ": add_file(" .. texts.NewFile(call.given) .. ")" .. watching.result_text(texts.AttachedFile)(call.result)
	else
		return texts.Notebook(call.on) .. ": follow_changes()" .. watching.heard_text(texts.Happening)(call.heard)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
