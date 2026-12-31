-- From lua/notes/notebook.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local notebook = require("notes.notebook")
local results = require("results")
local call_observer = require("call_observer")
local board = require("boards.board")
local board_observer = require("boards.board_observer")
local days = require("times.days")
local days_observer = require("times.days_observer")
local document = require("documents.document")
local document_observer = require("documents.document_observer")
local property = require("search.property")
local property_observer = require("search.property_observer")
local task = require("tasks.task")
local task_observer = require("tasks.task_observer")

--: Place = OneOf("Address.address", "AttachedFile.read", "CitedSource.key", "CitedSource.prefix", "CitedSource.suffix", "CodeBlock.text", "CommentMark.author_name", "CommentMark.text", "DeletionMark.author_name", "Document.author_names", "Document.content", "Document.read_embedded_image", "Document.title", "DocumentWriter.write_document", "EmbedMark.destination", "File.content", "FileThere.address", "FileThere.subpath", "FormulaMark.source", "Group.text", "GroupBlock.group_role", "HeadingBlock.text", "ImageMark.destination", "ImageMark.title", "InsertionMark.author_name", "ItemMetadata.link", "Line.text", "LinkMark.destination", "LinkMark.title", "NewDocument.title", "NewFile.content", "NewHeading.text", "NewNote.title", "NewTask.notes", "NewTask.title", "NewTitle.title", "Note.title", "Notebook.write_down", "ParagraphBlock.text", "Picture.address", "PlaceholderMark.placeholder", "ReplaceTextChange.replacement_text", "SerializedDocument.content", "Shape.text", "TagMark.name", "Task.notes", "Task.title", "TaskChanges.notes", "TaskChanges.title", "Text.text", "TextContains.text", "TextEquals.text", "TextProperty.text", "ToAddress.address", "ToNote.part", "ToNothing.title", "UnknownBlock.description", "UnknownMark.description", "UnreadText.read")
--: NewFile = { name = String, content = call_observer.ObservedContent }
--: Note = { key = String, title = call_observer.ObservedContent, properties = List(property_observer.Property), day = Optional(days.Day), read = Function({ results.ResultCallback(notebook.Page) }, { results.Operation }), list_links_here = Function({ results.ResultCallback(List(notebook.Reference)) }, { results.Operation }) }
--: Saying = { block = document_observer.DocumentBlock, properties = List(property_observer.Property) }
--: TaskThere = { block = Optional(document_observer.DocumentBlock), task = task_observer.Task }
--: Page = { note = Note, document = document_observer.Document, links = List(Link), sayings = List(Saying), tasks = List(TaskThere), board = Optional(board_observer.File) }
--: ToNote = { discriminator = "note", part = Optional(call_observer.ObservedContent), open = Function({ results.ResultCallback(notebook.Spot) }, { results.Operation }) }
--: ToAddress = { discriminator = "address", address = call_observer.ObservedContent }
--: ToNothing = { discriminator = "nothing yet", title = call_observer.ObservedContent }
--: Target = OneOf(ToNote, notebook.ToFile, ToAddress, ToNothing, notebook.ToUnknown)
--: Link = { block = Optional(document_observer.TextBlock), from_byte = Number, to_byte = Number, property_name = Optional(String), is_embedded = Boolean, to = Target }
--: Spot = { page = Page, block = Optional(document_observer.DocumentBlock), is_part_lost = Boolean }
--: Reference = { page = Page, link = Link }
--: GoalNote = { discriminator = "note", page = Page, block = Optional(document_observer.DocumentBlock) }
--: Goal = OneOf(GoalNote, notebook.ToFile, ToAddress, ToNothing)
--: NewNote = { discriminator = "new note", title = Optional(call_observer.ObservedContent), day = Optional(days.Day), blocks = List(document_observer.DocumentBlock), properties = List(property_observer.Property), board = Optional(board_observer.File), links = Optional(List(NewNoteLink)) }
--: GoalNew = { discriminator = "new note", note = NewNote, block = Optional(document_observer.DocumentBlock) }
--: GoalOfNew = OneOf(GoalNote, notebook.ToFile, ToAddress, ToNothing, GoalNew)
--: NewNoteLink = { block = document_observer.TextBlock, from_byte = Number, to_byte = Number, is_embedded = Boolean, to = GoalOfNew }
--: NewBoard = { discriminator = "new board", page = Page, board = board_observer.File }
--: NewContent = { discriminator = "new content", page = Page, document = document_observer.Document, should_merge = Optional(Boolean) }
--: NewTitle = { discriminator = "new title", note = Note, title = call_observer.ObservedContent }
--: NewProperties = { discriminator = "new properties", note = Note, taken = List(property_observer.Property), put = List(property_observer.Property) }
--: NewHeading = { discriminator = "new heading", page = Page, block = document_observer.TextBlock, text = call_observer.ObservedContent }
--: NewSayings = { discriminator = "new sayings", page = Page, block = document_observer.DocumentBlock, taken = List(property_observer.Property), put = List(property_observer.Property) }
--: NewLink = { discriminator = "new link", page = Page, block = document_observer.TextBlock, from_byte = Number, to_byte = Number, is_embedded = Boolean, to = Goal }
--: Removal = { discriminator = "removal", note = Note }
--: Edit = OneOf(NewNote, NewContent, NewBoard, NewTitle, NewProperties, NewHeading, NewSayings, NewLink, Removal)
--: Changed = { notes = List(Note), count_others = Number, losses = List(results.DataLoss), undo = Function({ results.ResultCallback(results.NoValue) }, { results.Operation }) }
--: Foreseen = { pages = List(Page), count_others = Number, losses = List(results.DataLoss) }
--: NoteAdded = { discriminator = "added", note = Note }
--: NoteChanged = { discriminator = "changed", note = Note }
--: NoteRemoved = { discriminator = "removed", note = Note }
--: Happening = OneOf(NoteAdded, NoteChanged, NoteRemoved)
--: AttachedFile_read = { does = "notebook.AttachedFile.read", on = notebook.AttachedFile, result = Optional(results.Result(call_observer.ObservedContent)) }
--: Note_read = { does = "notebook.Note.read", on = Note, result = Optional(results.Result(Page)) }
--: Note_list_links_here = { does = "notebook.Note.list_links_here", on = Note, result = Optional(results.Result(List(Reference))) }
--: ToNote_open = { does = "notebook.ToNote.open", on = ToNote, result = Optional(results.Result(Spot)) }
--: Changed_undo = { does = "notebook.Changed.undo", on = Changed, result = Optional(results.Result(results.NoValue)) }
--: Notebook_find_one = { does = "notebook.Notebook.find_one", on = notebook.Notebook, given = String, result = Optional(results.Result(Optional(Note))) }
--: Notebook_find_items = { does = "notebook.Notebook.find_items", on = notebook.Notebook, given = List(property_observer.Condition), part = Number, result = Optional(results.Result(call_observer.ObservedListPage(Note))) }
--: Notebook_change = { does = "notebook.Notebook.change", on = notebook.Notebook, given = List(Edit), result = Optional(results.Result(Changed)) }
--: Notebook_foresee = { does = "notebook.Notebook.foresee", on = notebook.Notebook, given = List(Edit), result = Optional(results.Result(Foreseen)) }
--: Notebook_write_down = { does = "notebook.Notebook.write_down", on = notebook.Notebook, given = call_observer.ObservedContent, result = Optional(results.Result(Note)) }
--: Notebook_note_of_day = { does = "notebook.Notebook.note_of_day", on = notebook.Notebook, given = days.Day, result = Optional(results.Result(Note)) }
--: Notebook_add_file = { does = "notebook.Notebook.add_file", on = notebook.Notebook, given = NewFile, result = Optional(results.Result(notebook.AttachedFile)) }
--: Notebook_subscribe_to_changes = { does = "notebook.Notebook.subscribe_to_changes", on = notebook.Notebook, heard = Optional(call_observer.SubscriptionEvent(Happening)) }
--: Call = OneOf(AttachedFile_read, Note_read, Note_list_links_here, ToNote_open, Changed_undo, Notebook_find_one, Notebook_find_items, Notebook_change, Notebook_foresee, Notebook_write_down, Notebook_note_of_day, Notebook_add_file, Notebook_subscribe_to_changes, document_observer.Document_create_changed_document, document_observer.Document_suggest_changes, document_observer.Document_read_embedded_image, document_observer.Document_find_source_range, document_observer.DocumentReader_read_document, document_observer.DocumentWriter_write_document, property_observer.Call, task_observer.Task_finish, task_observer.Task_reopen, task_observer.Task_change, task_observer.Task_add_part, task_observer.Task_remove, task_observer.TaskList_list_tasks, task_observer.TaskList_find_one, task_observer.TaskList_add_task, task_observer.TaskList_subscribe_to_changes, task_observer.TaskList_remove_with_all_tasks, task_observer.TaskAccount_list_task_lists, task_observer.TaskAccount_add_task_list)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { AttachedFile = Optional(Function({ notebook.AttachedFile }, {})), Note = Optional(Function({ Note }, {})), ToNote = Optional(Function({ ToNote }, {})), Changed = Optional(Function({ Changed }, {})), Notebook = Optional(Function({ notebook.Notebook }, {})), Document = Optional(Function({ document_observer.Document }, {})), DocumentReader = Optional(Function({ document.DocumentReader }, {})), DocumentWriter = Optional(Function({ document.DocumentWriter }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), Task = Optional(Function({ task_observer.Task }, {})), TaskList = Optional(Function({ task.TaskList }, {})), TaskAccount = Optional(Function({ task.TaskAccount }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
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
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function board_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(board_observer.Watcher)
	return { keeps_content = watcher.keeps_content }
end
local function kind_board_File(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(board.File, board_observer.File))
	return board_observer.kinds.File(board_watcher(watcher))
end

local function days_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(days_observer.Watcher)
	return {  }
end
local function kind_days_Day(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(days.Day, days.Day))
	return days_observer.kinds.Day(days_watcher(watcher))
end

local function document_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(document_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function document_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(document_observer.Visitor)
	return { Document = visitor.Document, DocumentReader = visitor.DocumentReader, DocumentWriter = visitor.DocumentWriter }
end
local function kind_document_TextBlock(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.TextBlock, document_observer.TextBlock))
	return document_observer.kinds.TextBlock(document_watcher(watcher))
end
local function kind_document_DocumentBlock(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.DocumentBlock, document_observer.DocumentBlock))
	return document_observer.kinds.DocumentBlock(document_watcher(watcher))
end
local function walk_document_Document(value, visitor)
	--: is(value, document_observer.Document)
	--: is(visitor, Visitor)
	--: returns()
	document_observer.walks.Document(value, document_visitor(visitor))
end
local function kind_document_Document(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Document, document_observer.Document))
	return document_observer.kinds.Document(document_watcher(watcher))
end

local function property_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(property_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(property_observer.Visitor)
	return { UnreadText = visitor.UnreadText }
end
local function kind_property_Property(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.Property, property_observer.Property))
	return property_observer.kinds.Property(property_watcher(watcher))
end
local function kind_property_Condition(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.Condition, property_observer.Condition))
	return property_observer.kinds.Condition(property_watcher(watcher))
end

local function task_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(task_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function task_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(task_observer.Visitor)
	return { Task = visitor.Task, TaskList = visitor.TaskList, TaskAccount = visitor.TaskAccount }
end
local function walk_task_Task(value, visitor)
	--: is(value, task_observer.Task)
	--: is(visitor, Visitor)
	--: returns()
	task_observer.walks.Task(value, task_visitor(visitor))
end
local function kind_task_Task(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(task.Task, task_observer.Task))
	return task_observer.kinds.Task(task_watcher(watcher))
end

function kinds.AttachedFile(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.AttachedFile, notebook.AttachedFile))
	local function unwrap(value)
		--: is(value, notebook.AttachedFile)
		--: returns(notebook.AttachedFile)
		return AttachedFile_originals[value] or value
	end
	local function wrap(value)
		--: is(value, notebook.AttachedFile)
		--: returns(notebook.AttachedFile)
		local own_read = value.read
		local kept = {} --: is(kept, List(notebook.AttachedFile))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			is_same_as = call_observer.wrap_comparison(value.is_same_as, kinds.AttachedFile(watcher)),
			read = call_observer.wrap_async_function(own_read, call_observer.create_content_wrapper(keeps(watcher, "AttachedFile.read")), watcher.began, function(result)
				local call = { does = "notebook.AttachedFile.read", on = on(), result = result } --: is(call, AttachedFile_read)
				return call
			end),
		} --: is(wrapped, notebook.AttachedFile)
		kept[1] = wrapped
		AttachedFile_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.AttachedFile(value)
	--: is(value, notebook.AttachedFile)
	--: returns(String)
	return call_observer.format_record("AttachedFile", call_observer.format_field("name", call_observer.quote_text(value.name)))
end
function walks.AttachedFile(value, visitor)
	--: is(value, notebook.AttachedFile)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.AttachedFile
	if take then take(value) end
end

function kinds.NewFile(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.NewFile, NewFile))
	local function create_observed_value(value)
		--: is(value, notebook.NewFile)
		--: returns(NewFile)
		local own = { name = value.name, content = call_observer.create_content_wrapper(keeps(watcher, "NewFile.content")).create_observed_value(value.content) } --: is(own, NewFile)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.NewFile(value)
	--: is(value, NewFile)
	--: returns(String)
	return call_observer.format_record("NewFile", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("content", call_observer.text_from_content(value.content)))
end

function kinds.Note(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.Note, Note))
	local function create_observed_value(value)
		--: is(value, notebook.Note)
		--: returns(Note)
		local own = { key = value.key, title = call_observer.create_content_wrapper(keeps(watcher, "Note.title")).create_observed_value(value.title), properties = call_observer.create_list_wrapper(kind_property_Property(watcher)).create_observed_value(value.properties), day = value.day, read = value.read, list_links_here = value.list_links_here } --: is(own, Note)
		if keeps(watcher, "Note.title") and keeps(watcher, "TextProperty.text") then Note_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.Note)
		--: returns(notebook.Note)
		return Note_originals[value] or value
	end
	local function wrap(value)
		--: is(value, notebook.Note)
		--: returns(notebook.Note)
		local own_read = value.read
		local own_list_links_here = value.list_links_here
		local kept = {} --: is(kept, List(notebook.Note))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			key = value.key,
			title = value.title,
			properties = value.properties,
			day = value.day,
			read = call_observer.wrap_async_function(own_read, kinds.Page(watcher), watcher.began, function(result)
				local call = { does = "notebook.Note.read", on = on(), result = result } --: is(call, Note_read)
				return call
			end),
			list_links_here = call_observer.wrap_async_function(own_list_links_here, call_observer.create_list_wrapper(kinds.Reference(watcher)), watcher.began, function(result)
				local call = { does = "notebook.Note.list_links_here", on = on(), result = result } --: is(call, Note_list_links_here)
				return call
			end),
		} --: is(wrapped, notebook.Note)
		kept[1] = wrapped
		Note_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Note(value)
	--: is(value, Note)
	--: returns(String)
	return call_observer.format_record("Note", call_observer.format_field("key", call_observer.quote_text(value.key)) .. call_observer.format_field("title", call_observer.text_from_content(value.title)) .. call_observer.format_field("properties", call_observer.create_list_formatter(property_observer.texts.Property)(value.properties)) .. call_observer.format_field("day", call_observer.create_optional_formatter(days_observer.texts.Day)(value.day)))
end
function walks.Note(value, visitor)
	--: is(value, Note)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Note
	if take then take(value) end
end

function kinds.Saying(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.Saying, Saying))
	local function create_observed_value(value)
		--: is(value, notebook.Saying)
		--: returns(Saying)
		local own = { block = kind_document_DocumentBlock(watcher).create_observed_value(value.block), properties = call_observer.create_list_wrapper(kind_property_Property(watcher)).create_observed_value(value.properties) } --: is(own, Saying)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Saying(value)
	--: is(value, Saying)
	--: returns(String)
	return call_observer.format_record("Saying", call_observer.format_field("block", document_observer.texts.DocumentBlock(value.block)) .. call_observer.format_field("properties", call_observer.create_list_formatter(property_observer.texts.Property)(value.properties)))
end

function kinds.TaskThere(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.TaskThere, TaskThere))
	local function create_observed_value(value)
		--: is(value, notebook.TaskThere)
		--: returns(TaskThere)
		local own = { block = call_observer.create_optional_wrapper(kind_document_DocumentBlock(watcher)).create_observed_value(value.block), task = kind_task_Task(watcher).create_observed_value(value.task) } --: is(own, TaskThere)
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.TaskThere)
		--: returns(notebook.TaskThere)
		return { block = value.block, task = kind_task_Task(watcher).unwrap(value.task) }
	end
	local function wrap(value)
		--: is(value, notebook.TaskThere)
		--: returns(notebook.TaskThere)
		return {
			block = value.block,
			task = kind_task_Task(watcher).wrap(value.task),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.TaskThere(value)
	--: is(value, TaskThere)
	--: returns(String)
	return call_observer.format_record("TaskThere", call_observer.format_field("block", call_observer.create_optional_formatter(document_observer.texts.DocumentBlock)(value.block)) .. call_observer.format_field("task", task_observer.texts.Task(value.task)))
end
function walks.TaskThere(value, visitor)
	--: is(value, TaskThere)
	--: is(visitor, Visitor)
	--: returns()
	walk_task_Task(value.task, visitor)
end

function kinds.Page(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.Page, Page))
	local function create_observed_value(value)
		--: is(value, notebook.Page)
		--: returns(Page)
		local own = { note = kinds.Note(watcher).create_observed_value(value.note), document = kind_document_Document(watcher).create_observed_value(value.document), links = call_observer.create_list_wrapper(kinds.Link(watcher)).create_observed_value(value.links), sayings = call_observer.create_list_wrapper(kinds.Saying(watcher)).create_observed_value(value.sayings), tasks = call_observer.create_list_wrapper(kinds.TaskThere(watcher)).create_observed_value(value.tasks), board = call_observer.create_optional_wrapper(kind_board_File(watcher)).create_observed_value(value.board) } --: is(own, Page)
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.Page)
		--: returns(notebook.Page)
		return { note = kinds.Note(watcher).unwrap(value.note), document = kind_document_Document(watcher).unwrap(value.document), links = call_observer.create_list_wrapper(kinds.Link(watcher)).unwrap(value.links), sayings = value.sayings, tasks = call_observer.create_list_wrapper(kinds.TaskThere(watcher)).unwrap(value.tasks), board = value.board }
	end
	local function wrap(value)
		--: is(value, notebook.Page)
		--: returns(notebook.Page)
		return {
			note = kinds.Note(watcher).wrap(value.note),
			document = kind_document_Document(watcher).wrap(value.document),
			links = call_observer.create_list_wrapper(kinds.Link(watcher)).wrap(value.links),
			sayings = value.sayings,
			tasks = call_observer.create_list_wrapper(kinds.TaskThere(watcher)).wrap(value.tasks),
			board = value.board,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Page(value)
	--: is(value, Page)
	--: returns(String)
	return call_observer.format_record("Page", call_observer.format_field("note", texts.Note(value.note)) .. call_observer.format_field("document", document_observer.texts.Document(value.document)) .. call_observer.format_field("links", call_observer.create_list_formatter(texts.Link)(value.links)) .. call_observer.format_field("sayings", call_observer.create_list_formatter(texts.Saying)(value.sayings)) .. call_observer.format_field("tasks", call_observer.create_list_formatter(texts.TaskThere)(value.tasks)) .. call_observer.format_field("board", call_observer.create_optional_formatter(board_observer.texts.File)(value.board)))
end
function walks.Page(value, visitor)
	--: is(value, Page)
	--: is(visitor, Visitor)
	--: returns()
	walks.Note(value.note, visitor)
	walk_document_Document(value.document, visitor)
	call_observer.walk_list(walks.Link)(value.links, visitor)
	call_observer.walk_list(walks.TaskThere)(value.tasks, visitor)
end

function kinds.ToNote(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.ToNote, ToNote))
	local function create_observed_value(value)
		--: is(value, notebook.ToNote)
		--: returns(ToNote)
		local own = { discriminator = "note", part = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "ToNote.part"))).create_observed_value(value.part), open = value.open } --: is(own, ToNote)
		if keeps(watcher, "ToNote.part") then ToNote_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.ToNote)
		--: returns(notebook.ToNote)
		return ToNote_originals[value] or value
	end
	local function wrap(value)
		--: is(value, notebook.ToNote)
		--: returns(notebook.ToNote)
		local own_open = value.open
		local kept = {} --: is(kept, List(notebook.ToNote))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			discriminator = "note",
			part = value.part,
			open = call_observer.wrap_async_function(own_open, kinds.Spot(watcher), watcher.began, function(result)
				local call = { does = "notebook.ToNote.open", on = on(), result = result } --: is(call, ToNote_open)
				return call
			end),
		} --: is(wrapped, notebook.ToNote)
		kept[1] = wrapped
		ToNote_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.ToNote(value)
	--: is(value, ToNote)
	--: returns(String)
	return call_observer.format_record("ToNote", call_observer.format_field("part", call_observer.create_optional_formatter(call_observer.text_from_content)(value.part)))
end
function walks.ToNote(value, visitor)
	--: is(value, ToNote)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.ToNote
	if take then take(value) end
end

function kinds.ToFile(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.ToFile, notebook.ToFile))
	local function unwrap(value)
		--: is(value, notebook.ToFile)
		--: returns(notebook.ToFile)
		return { discriminator = "file", file = kinds.AttachedFile(watcher).unwrap(value.file) }
	end
	local function wrap(value)
		--: is(value, notebook.ToFile)
		--: returns(notebook.ToFile)
		return {
			discriminator = "file",
			file = kinds.AttachedFile(watcher).wrap(value.file),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.ToFile(value)
	--: is(value, notebook.ToFile)
	--: returns(String)
	return call_observer.format_record("ToFile", call_observer.format_field("file", texts.AttachedFile(value.file)))
end
function walks.ToFile(value, visitor)
	--: is(value, notebook.ToFile)
	--: is(visitor, Visitor)
	--: returns()
	walks.AttachedFile(value.file, visitor)
end

function kinds.ToAddress(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.ToAddress, ToAddress))
	local function create_observed_value(value)
		--: is(value, notebook.ToAddress)
		--: returns(ToAddress)
		local own = { discriminator = "address", address = call_observer.create_content_wrapper(keeps(watcher, "ToAddress.address")).create_observed_value(value.address) } --: is(own, ToAddress)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.ToAddress(value)
	--: is(value, ToAddress)
	--: returns(String)
	return call_observer.format_record("ToAddress", call_observer.format_field("address", call_observer.text_from_content(value.address)))
end

function kinds.ToNothing(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.ToNothing, ToNothing))
	local function create_observed_value(value)
		--: is(value, notebook.ToNothing)
		--: returns(ToNothing)
		local own = { discriminator = "nothing yet", title = call_observer.create_content_wrapper(keeps(watcher, "ToNothing.title")).create_observed_value(value.title) } --: is(own, ToNothing)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.ToNothing(value)
	--: is(value, ToNothing)
	--: returns(String)
	return call_observer.format_record("ToNothing", call_observer.format_field("title", call_observer.text_from_content(value.title)))
end

function kinds.ToUnknown(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.ToUnknown, notebook.ToUnknown))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ToUnknown(value)
	--: is(value, notebook.ToUnknown)
	--: returns(String)
	return call_observer.format_record("ToUnknown", call_observer.format_field("why", call_observer.quote_text(value.why)))
end

function kinds.Target(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.Target, Target))
	local function create_observed_value(value)
		--: is(value, notebook.Target)
		--: returns(Target)
		if value.discriminator == "note" then return kinds.ToNote(watcher).create_observed_value(value)
		elseif value.discriminator == "file" then return kinds.ToFile(watcher).create_observed_value(value)
		elseif value.discriminator == "address" then return kinds.ToAddress(watcher).create_observed_value(value)
		elseif value.discriminator == "nothing yet" then return kinds.ToNothing(watcher).create_observed_value(value)
		else return kinds.ToUnknown(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, notebook.Target)
		--: returns(notebook.Target)
		if value.discriminator == "note" then return kinds.ToNote(watcher).unwrap(value)
		elseif value.discriminator == "file" then return kinds.ToFile(watcher).unwrap(value)
		elseif value.discriminator == "address" then return kinds.ToAddress(watcher).unwrap(value)
		elseif value.discriminator == "nothing yet" then return kinds.ToNothing(watcher).unwrap(value)
		else return kinds.ToUnknown(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, notebook.Target)
		--: returns(notebook.Target)
		if value.discriminator == "note" then return kinds.ToNote(watcher).wrap(value)
		elseif value.discriminator == "file" then return kinds.ToFile(watcher).wrap(value)
		elseif value.discriminator == "address" then return kinds.ToAddress(watcher).wrap(value)
		elseif value.discriminator == "nothing yet" then return kinds.ToNothing(watcher).wrap(value)
		else return kinds.ToUnknown(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Target(value)
	--: is(value, Target)
	--: returns(String)
		if value.discriminator == "note" then return texts.ToNote(value)
		elseif value.discriminator == "file" then return texts.ToFile(value)
		elseif value.discriminator == "address" then return texts.ToAddress(value)
		elseif value.discriminator == "nothing yet" then return texts.ToNothing(value)
		else return texts.ToUnknown(value) end
end
function walks.Target(value, visitor)
	--: is(value, Target)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "note" then walks.ToNote(value, visitor)
		elseif value.discriminator == "file" then walks.ToFile(value, visitor)
		elseif value.discriminator == "address" then return
		elseif value.discriminator == "nothing yet" then return
		else return end
end

function kinds.Link(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.Link, Link))
	local function create_observed_value(value)
		--: is(value, notebook.Link)
		--: returns(Link)
		local own = { block = call_observer.create_optional_wrapper(kind_document_TextBlock(watcher)).create_observed_value(value.block), from_byte = value.from_byte, to_byte = value.to_byte, property_name = value.property_name, is_embedded = value.is_embedded, to = kinds.Target(watcher).create_observed_value(value.to) } --: is(own, Link)
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.Link)
		--: returns(notebook.Link)
		return { block = value.block, from_byte = value.from_byte, to_byte = value.to_byte, property_name = value.property_name, is_embedded = value.is_embedded, to = kinds.Target(watcher).unwrap(value.to) }
	end
	local function wrap(value)
		--: is(value, notebook.Link)
		--: returns(notebook.Link)
		return {
			block = value.block,
			from_byte = value.from_byte,
			to_byte = value.to_byte,
			property_name = value.property_name,
			is_embedded = value.is_embedded,
			to = kinds.Target(watcher).wrap(value.to),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Link(value)
	--: is(value, Link)
	--: returns(String)
	return call_observer.format_record("Link", call_observer.format_field("block", call_observer.create_optional_formatter(document_observer.texts.TextBlock)(value.block)) .. call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("property_name", call_observer.create_optional_formatter(call_observer.quote_text)(value.property_name)) .. call_observer.format_field("is_embedded", call_observer.text_from_boolean(value.is_embedded)) .. call_observer.format_field("to", texts.Target(value.to)))
end
function walks.Link(value, visitor)
	--: is(value, Link)
	--: is(visitor, Visitor)
	--: returns()
	walks.Target(value.to, visitor)
end

function kinds.Spot(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.Spot, Spot))
	local function create_observed_value(value)
		--: is(value, notebook.Spot)
		--: returns(Spot)
		local own = { page = kinds.Page(watcher).create_observed_value(value.page), block = call_observer.create_optional_wrapper(kind_document_DocumentBlock(watcher)).create_observed_value(value.block), is_part_lost = value.is_part_lost } --: is(own, Spot)
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.Spot)
		--: returns(notebook.Spot)
		return { page = kinds.Page(watcher).unwrap(value.page), block = value.block, is_part_lost = value.is_part_lost }
	end
	local function wrap(value)
		--: is(value, notebook.Spot)
		--: returns(notebook.Spot)
		return {
			page = kinds.Page(watcher).wrap(value.page),
			block = value.block,
			is_part_lost = value.is_part_lost,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Spot(value)
	--: is(value, Spot)
	--: returns(String)
	return call_observer.format_record("Spot", call_observer.format_field("page", texts.Page(value.page)) .. call_observer.format_field("block", call_observer.create_optional_formatter(document_observer.texts.DocumentBlock)(value.block)) .. call_observer.format_field("is_part_lost", call_observer.text_from_boolean(value.is_part_lost)))
end
function walks.Spot(value, visitor)
	--: is(value, Spot)
	--: is(visitor, Visitor)
	--: returns()
	walks.Page(value.page, visitor)
end

function kinds.Reference(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.Reference, Reference))
	local function create_observed_value(value)
		--: is(value, notebook.Reference)
		--: returns(Reference)
		local own = { page = kinds.Page(watcher).create_observed_value(value.page), link = kinds.Link(watcher).create_observed_value(value.link) } --: is(own, Reference)
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.Reference)
		--: returns(notebook.Reference)
		return { page = kinds.Page(watcher).unwrap(value.page), link = kinds.Link(watcher).unwrap(value.link) }
	end
	local function wrap(value)
		--: is(value, notebook.Reference)
		--: returns(notebook.Reference)
		return {
			page = kinds.Page(watcher).wrap(value.page),
			link = kinds.Link(watcher).wrap(value.link),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Reference(value)
	--: is(value, Reference)
	--: returns(String)
	return call_observer.format_record("Reference", call_observer.format_field("page", texts.Page(value.page)) .. call_observer.format_field("link", texts.Link(value.link)))
end
function walks.Reference(value, visitor)
	--: is(value, Reference)
	--: is(visitor, Visitor)
	--: returns()
	walks.Page(value.page, visitor)
	walks.Link(value.link, visitor)
end

function kinds.GoalNote(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.GoalNote, GoalNote))
	local function create_observed_value(value)
		--: is(value, notebook.GoalNote)
		--: returns(GoalNote)
		local own = { discriminator = "note", page = kinds.Page(watcher).create_observed_value(value.page), block = call_observer.create_optional_wrapper(kind_document_DocumentBlock(watcher)).create_observed_value(value.block) } --: is(own, GoalNote)
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.GoalNote)
		--: returns(notebook.GoalNote)
		return { discriminator = "note", page = kinds.Page(watcher).unwrap(value.page), block = value.block }
	end
	local function wrap(value)
		--: is(value, notebook.GoalNote)
		--: returns(notebook.GoalNote)
		return {
			discriminator = "note",
			page = kinds.Page(watcher).wrap(value.page),
			block = value.block,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.GoalNote(value)
	--: is(value, GoalNote)
	--: returns(String)
	return call_observer.format_record("GoalNote", call_observer.format_field("page", texts.Page(value.page)) .. call_observer.format_field("block", call_observer.create_optional_formatter(document_observer.texts.DocumentBlock)(value.block)))
end
function walks.GoalNote(value, visitor)
	--: is(value, GoalNote)
	--: is(visitor, Visitor)
	--: returns()
	walks.Page(value.page, visitor)
end

function kinds.Goal(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.Goal, Goal))
	local function create_observed_value(value)
		--: is(value, notebook.Goal)
		--: returns(Goal)
		if value.discriminator == "note" then return kinds.GoalNote(watcher).create_observed_value(value)
		elseif value.discriminator == "file" then return kinds.ToFile(watcher).create_observed_value(value)
		elseif value.discriminator == "address" then return kinds.ToAddress(watcher).create_observed_value(value)
		else return kinds.ToNothing(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, notebook.Goal)
		--: returns(notebook.Goal)
		if value.discriminator == "note" then return kinds.GoalNote(watcher).unwrap(value)
		elseif value.discriminator == "file" then return kinds.ToFile(watcher).unwrap(value)
		elseif value.discriminator == "address" then return kinds.ToAddress(watcher).unwrap(value)
		else return kinds.ToNothing(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, notebook.Goal)
		--: returns(notebook.Goal)
		if value.discriminator == "note" then return kinds.GoalNote(watcher).wrap(value)
		elseif value.discriminator == "file" then return kinds.ToFile(watcher).wrap(value)
		elseif value.discriminator == "address" then return kinds.ToAddress(watcher).wrap(value)
		else return kinds.ToNothing(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Goal(value)
	--: is(value, Goal)
	--: returns(String)
		if value.discriminator == "note" then return texts.GoalNote(value)
		elseif value.discriminator == "file" then return texts.ToFile(value)
		elseif value.discriminator == "address" then return texts.ToAddress(value)
		else return texts.ToNothing(value) end
end
function walks.Goal(value, visitor)
	--: is(value, Goal)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "note" then walks.GoalNote(value, visitor)
		elseif value.discriminator == "file" then walks.ToFile(value, visitor)
		elseif value.discriminator == "address" then return
		else return end
end

function kinds.NewNote(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.NewNote, NewNote))
	local function create_observed_value(value)
		--: is(value, notebook.NewNote)
		--: returns(NewNote)
		local own = { discriminator = "new note", title = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "NewNote.title"))).create_observed_value(value.title), day = value.day, blocks = call_observer.create_list_wrapper(kind_document_DocumentBlock(watcher)).create_observed_value(value.blocks), properties = call_observer.create_list_wrapper(kind_property_Property(watcher)).create_observed_value(value.properties), board = call_observer.create_optional_wrapper(kind_board_File(watcher)).create_observed_value(value.board), links = call_observer.create_optional_wrapper(call_observer.create_list_wrapper(kinds.NewNoteLink(watcher))).create_observed_value(value.links) } --: is(own, NewNote)
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.NewNote)
		--: returns(notebook.NewNote)
		return { discriminator = "new note", title = value.title, day = value.day, blocks = value.blocks, properties = value.properties, board = value.board, links = call_observer.create_optional_wrapper(call_observer.create_list_wrapper(kinds.NewNoteLink(watcher))).unwrap(value.links) }
	end
	local function wrap(value)
		--: is(value, notebook.NewNote)
		--: returns(notebook.NewNote)
		return {
			discriminator = "new note",
			title = value.title,
			day = value.day,
			blocks = value.blocks,
			properties = value.properties,
			board = value.board,
			links = call_observer.create_optional_wrapper(call_observer.create_list_wrapper(kinds.NewNoteLink(watcher))).wrap(value.links),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.NewNote(value)
	--: is(value, NewNote)
	--: returns(String)
	return call_observer.format_record("NewNote", call_observer.format_field("title", call_observer.create_optional_formatter(call_observer.text_from_content)(value.title)) .. call_observer.format_field("day", call_observer.create_optional_formatter(days_observer.texts.Day)(value.day)) .. call_observer.format_field("blocks", call_observer.create_list_formatter(document_observer.texts.DocumentBlock)(value.blocks)) .. call_observer.format_field("properties", call_observer.create_list_formatter(property_observer.texts.Property)(value.properties)) .. call_observer.format_field("board", call_observer.create_optional_formatter(board_observer.texts.File)(value.board)) .. call_observer.format_field("links", call_observer.create_optional_formatter(call_observer.create_list_formatter(texts.NewNoteLink))(value.links)))
end
function walks.NewNote(value, visitor)
	--: is(value, NewNote)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_optional(call_observer.walk_list(walks.NewNoteLink))(value.links, visitor)
end

function kinds.GoalNew(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.GoalNew, GoalNew))
	local function create_observed_value(value)
		--: is(value, notebook.GoalNew)
		--: returns(GoalNew)
		local own = { discriminator = "new note", note = kinds.NewNote(watcher).create_observed_value(value.note), block = call_observer.create_optional_wrapper(kind_document_DocumentBlock(watcher)).create_observed_value(value.block) } --: is(own, GoalNew)
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.GoalNew)
		--: returns(notebook.GoalNew)
		return { discriminator = "new note", note = kinds.NewNote(watcher).unwrap(value.note), block = value.block }
	end
	local function wrap(value)
		--: is(value, notebook.GoalNew)
		--: returns(notebook.GoalNew)
		return {
			discriminator = "new note",
			note = kinds.NewNote(watcher).wrap(value.note),
			block = value.block,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.GoalNew(value)
	--: is(value, GoalNew)
	--: returns(String)
	return call_observer.format_record("GoalNew", call_observer.format_field("note", texts.NewNote(value.note)) .. call_observer.format_field("block", call_observer.create_optional_formatter(document_observer.texts.DocumentBlock)(value.block)))
end
function walks.GoalNew(value, visitor)
	--: is(value, GoalNew)
	--: is(visitor, Visitor)
	--: returns()
	walks.NewNote(value.note, visitor)
end

function kinds.GoalOfNew(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.GoalOfNew, GoalOfNew))
	local function create_observed_value(value)
		--: is(value, notebook.GoalOfNew)
		--: returns(GoalOfNew)
		if value.discriminator == "note" then return kinds.GoalNote(watcher).create_observed_value(value)
		elseif value.discriminator == "file" then return kinds.ToFile(watcher).create_observed_value(value)
		elseif value.discriminator == "address" then return kinds.ToAddress(watcher).create_observed_value(value)
		elseif value.discriminator == "nothing yet" then return kinds.ToNothing(watcher).create_observed_value(value)
		else return kinds.GoalNew(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, notebook.GoalOfNew)
		--: returns(notebook.GoalOfNew)
		if value.discriminator == "note" then return kinds.GoalNote(watcher).unwrap(value)
		elseif value.discriminator == "file" then return kinds.ToFile(watcher).unwrap(value)
		elseif value.discriminator == "address" then return kinds.ToAddress(watcher).unwrap(value)
		elseif value.discriminator == "nothing yet" then return kinds.ToNothing(watcher).unwrap(value)
		else return kinds.GoalNew(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, notebook.GoalOfNew)
		--: returns(notebook.GoalOfNew)
		if value.discriminator == "note" then return kinds.GoalNote(watcher).wrap(value)
		elseif value.discriminator == "file" then return kinds.ToFile(watcher).wrap(value)
		elseif value.discriminator == "address" then return kinds.ToAddress(watcher).wrap(value)
		elseif value.discriminator == "nothing yet" then return kinds.ToNothing(watcher).wrap(value)
		else return kinds.GoalNew(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.GoalOfNew(value)
	--: is(value, GoalOfNew)
	--: returns(String)
		if value.discriminator == "note" then return texts.GoalNote(value)
		elseif value.discriminator == "file" then return texts.ToFile(value)
		elseif value.discriminator == "address" then return texts.ToAddress(value)
		elseif value.discriminator == "nothing yet" then return texts.ToNothing(value)
		else return texts.GoalNew(value) end
end
function walks.GoalOfNew(value, visitor)
	--: is(value, GoalOfNew)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "note" then walks.GoalNote(value, visitor)
		elseif value.discriminator == "file" then walks.ToFile(value, visitor)
		elseif value.discriminator == "address" then return
		elseif value.discriminator == "nothing yet" then return
		else walks.GoalNew(value, visitor) end
end

function kinds.NewNoteLink(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.NewNoteLink, NewNoteLink))
	local function create_observed_value(value)
		--: is(value, notebook.NewNoteLink)
		--: returns(NewNoteLink)
		local own = { block = kind_document_TextBlock(watcher).create_observed_value(value.block), from_byte = value.from_byte, to_byte = value.to_byte, is_embedded = value.is_embedded, to = kinds.GoalOfNew(watcher).create_observed_value(value.to) } --: is(own, NewNoteLink)
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.NewNoteLink)
		--: returns(notebook.NewNoteLink)
		return { block = value.block, from_byte = value.from_byte, to_byte = value.to_byte, is_embedded = value.is_embedded, to = kinds.GoalOfNew(watcher).unwrap(value.to) }
	end
	local function wrap(value)
		--: is(value, notebook.NewNoteLink)
		--: returns(notebook.NewNoteLink)
		return {
			block = value.block,
			from_byte = value.from_byte,
			to_byte = value.to_byte,
			is_embedded = value.is_embedded,
			to = kinds.GoalOfNew(watcher).wrap(value.to),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.NewNoteLink(value)
	--: is(value, NewNoteLink)
	--: returns(String)
	return call_observer.format_record("NewNoteLink", call_observer.format_field("block", document_observer.texts.TextBlock(value.block)) .. call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("is_embedded", call_observer.text_from_boolean(value.is_embedded)) .. call_observer.format_field("to", texts.GoalOfNew(value.to)))
end
function walks.NewNoteLink(value, visitor)
	--: is(value, NewNoteLink)
	--: is(visitor, Visitor)
	--: returns()
	walks.GoalOfNew(value.to, visitor)
end

function kinds.NewBoard(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.NewBoard, NewBoard))
	local function create_observed_value(value)
		--: is(value, notebook.NewBoard)
		--: returns(NewBoard)
		local own = { discriminator = "new board", page = kinds.Page(watcher).create_observed_value(value.page), board = kind_board_File(watcher).create_observed_value(value.board) } --: is(own, NewBoard)
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.NewBoard)
		--: returns(notebook.NewBoard)
		return { discriminator = "new board", page = kinds.Page(watcher).unwrap(value.page), board = value.board }
	end
	local function wrap(value)
		--: is(value, notebook.NewBoard)
		--: returns(notebook.NewBoard)
		return {
			discriminator = "new board",
			page = kinds.Page(watcher).wrap(value.page),
			board = value.board,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.NewBoard(value)
	--: is(value, NewBoard)
	--: returns(String)
	return call_observer.format_record("NewBoard", call_observer.format_field("page", texts.Page(value.page)) .. call_observer.format_field("board", board_observer.texts.File(value.board)))
end
function walks.NewBoard(value, visitor)
	--: is(value, NewBoard)
	--: is(visitor, Visitor)
	--: returns()
	walks.Page(value.page, visitor)
end

function kinds.NewContent(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.NewContent, NewContent))
	local function create_observed_value(value)
		--: is(value, notebook.NewContent)
		--: returns(NewContent)
		local own = { discriminator = "new content", page = kinds.Page(watcher).create_observed_value(value.page), document = kind_document_Document(watcher).create_observed_value(value.document), should_merge = value.should_merge } --: is(own, NewContent)
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.NewContent)
		--: returns(notebook.NewContent)
		return { discriminator = "new content", page = kinds.Page(watcher).unwrap(value.page), document = kind_document_Document(watcher).unwrap(value.document), should_merge = value.should_merge }
	end
	local function wrap(value)
		--: is(value, notebook.NewContent)
		--: returns(notebook.NewContent)
		return {
			discriminator = "new content",
			page = kinds.Page(watcher).wrap(value.page),
			document = kind_document_Document(watcher).wrap(value.document),
			should_merge = value.should_merge,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.NewContent(value)
	--: is(value, NewContent)
	--: returns(String)
	return call_observer.format_record("NewContent", call_observer.format_field("page", texts.Page(value.page)) .. call_observer.format_field("document", document_observer.texts.Document(value.document)) .. call_observer.format_field("should_merge", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.should_merge)))
end
function walks.NewContent(value, visitor)
	--: is(value, NewContent)
	--: is(visitor, Visitor)
	--: returns()
	walks.Page(value.page, visitor)
	walk_document_Document(value.document, visitor)
end

function kinds.NewTitle(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.NewTitle, NewTitle))
	local function create_observed_value(value)
		--: is(value, notebook.NewTitle)
		--: returns(NewTitle)
		local own = { discriminator = "new title", note = kinds.Note(watcher).create_observed_value(value.note), title = call_observer.create_content_wrapper(keeps(watcher, "NewTitle.title")).create_observed_value(value.title) } --: is(own, NewTitle)
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.NewTitle)
		--: returns(notebook.NewTitle)
		return { discriminator = "new title", note = kinds.Note(watcher).unwrap(value.note), title = value.title }
	end
	local function wrap(value)
		--: is(value, notebook.NewTitle)
		--: returns(notebook.NewTitle)
		return {
			discriminator = "new title",
			note = kinds.Note(watcher).wrap(value.note),
			title = value.title,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.NewTitle(value)
	--: is(value, NewTitle)
	--: returns(String)
	return call_observer.format_record("NewTitle", call_observer.format_field("note", texts.Note(value.note)) .. call_observer.format_field("title", call_observer.text_from_content(value.title)))
end
function walks.NewTitle(value, visitor)
	--: is(value, NewTitle)
	--: is(visitor, Visitor)
	--: returns()
	walks.Note(value.note, visitor)
end

function kinds.NewProperties(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.NewProperties, NewProperties))
	local function create_observed_value(value)
		--: is(value, notebook.NewProperties)
		--: returns(NewProperties)
		local own = { discriminator = "new properties", note = kinds.Note(watcher).create_observed_value(value.note), taken = call_observer.create_list_wrapper(kind_property_Property(watcher)).create_observed_value(value.taken), put = call_observer.create_list_wrapper(kind_property_Property(watcher)).create_observed_value(value.put) } --: is(own, NewProperties)
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.NewProperties)
		--: returns(notebook.NewProperties)
		return { discriminator = "new properties", note = kinds.Note(watcher).unwrap(value.note), taken = value.taken, put = value.put }
	end
	local function wrap(value)
		--: is(value, notebook.NewProperties)
		--: returns(notebook.NewProperties)
		return {
			discriminator = "new properties",
			note = kinds.Note(watcher).wrap(value.note),
			taken = value.taken,
			put = value.put,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.NewProperties(value)
	--: is(value, NewProperties)
	--: returns(String)
	return call_observer.format_record("NewProperties", call_observer.format_field("note", texts.Note(value.note)) .. call_observer.format_field("taken", call_observer.create_list_formatter(property_observer.texts.Property)(value.taken)) .. call_observer.format_field("put", call_observer.create_list_formatter(property_observer.texts.Property)(value.put)))
end
function walks.NewProperties(value, visitor)
	--: is(value, NewProperties)
	--: is(visitor, Visitor)
	--: returns()
	walks.Note(value.note, visitor)
end

function kinds.NewHeading(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.NewHeading, NewHeading))
	local function create_observed_value(value)
		--: is(value, notebook.NewHeading)
		--: returns(NewHeading)
		local own = { discriminator = "new heading", page = kinds.Page(watcher).create_observed_value(value.page), block = kind_document_TextBlock(watcher).create_observed_value(value.block), text = call_observer.create_content_wrapper(keeps(watcher, "NewHeading.text")).create_observed_value(value.text) } --: is(own, NewHeading)
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.NewHeading)
		--: returns(notebook.NewHeading)
		return { discriminator = "new heading", page = kinds.Page(watcher).unwrap(value.page), block = value.block, text = value.text }
	end
	local function wrap(value)
		--: is(value, notebook.NewHeading)
		--: returns(notebook.NewHeading)
		return {
			discriminator = "new heading",
			page = kinds.Page(watcher).wrap(value.page),
			block = value.block,
			text = value.text,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.NewHeading(value)
	--: is(value, NewHeading)
	--: returns(String)
	return call_observer.format_record("NewHeading", call_observer.format_field("page", texts.Page(value.page)) .. call_observer.format_field("block", document_observer.texts.TextBlock(value.block)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)))
end
function walks.NewHeading(value, visitor)
	--: is(value, NewHeading)
	--: is(visitor, Visitor)
	--: returns()
	walks.Page(value.page, visitor)
end

function kinds.NewSayings(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.NewSayings, NewSayings))
	local function create_observed_value(value)
		--: is(value, notebook.NewSayings)
		--: returns(NewSayings)
		local own = { discriminator = "new sayings", page = kinds.Page(watcher).create_observed_value(value.page), block = kind_document_DocumentBlock(watcher).create_observed_value(value.block), taken = call_observer.create_list_wrapper(kind_property_Property(watcher)).create_observed_value(value.taken), put = call_observer.create_list_wrapper(kind_property_Property(watcher)).create_observed_value(value.put) } --: is(own, NewSayings)
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.NewSayings)
		--: returns(notebook.NewSayings)
		return { discriminator = "new sayings", page = kinds.Page(watcher).unwrap(value.page), block = value.block, taken = value.taken, put = value.put }
	end
	local function wrap(value)
		--: is(value, notebook.NewSayings)
		--: returns(notebook.NewSayings)
		return {
			discriminator = "new sayings",
			page = kinds.Page(watcher).wrap(value.page),
			block = value.block,
			taken = value.taken,
			put = value.put,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.NewSayings(value)
	--: is(value, NewSayings)
	--: returns(String)
	return call_observer.format_record("NewSayings", call_observer.format_field("page", texts.Page(value.page)) .. call_observer.format_field("block", document_observer.texts.DocumentBlock(value.block)) .. call_observer.format_field("taken", call_observer.create_list_formatter(property_observer.texts.Property)(value.taken)) .. call_observer.format_field("put", call_observer.create_list_formatter(property_observer.texts.Property)(value.put)))
end
function walks.NewSayings(value, visitor)
	--: is(value, NewSayings)
	--: is(visitor, Visitor)
	--: returns()
	walks.Page(value.page, visitor)
end

function kinds.NewLink(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.NewLink, NewLink))
	local function create_observed_value(value)
		--: is(value, notebook.NewLink)
		--: returns(NewLink)
		local own = { discriminator = "new link", page = kinds.Page(watcher).create_observed_value(value.page), block = kind_document_TextBlock(watcher).create_observed_value(value.block), from_byte = value.from_byte, to_byte = value.to_byte, is_embedded = value.is_embedded, to = kinds.Goal(watcher).create_observed_value(value.to) } --: is(own, NewLink)
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.NewLink)
		--: returns(notebook.NewLink)
		return { discriminator = "new link", page = kinds.Page(watcher).unwrap(value.page), block = value.block, from_byte = value.from_byte, to_byte = value.to_byte, is_embedded = value.is_embedded, to = kinds.Goal(watcher).unwrap(value.to) }
	end
	local function wrap(value)
		--: is(value, notebook.NewLink)
		--: returns(notebook.NewLink)
		return {
			discriminator = "new link",
			page = kinds.Page(watcher).wrap(value.page),
			block = value.block,
			from_byte = value.from_byte,
			to_byte = value.to_byte,
			is_embedded = value.is_embedded,
			to = kinds.Goal(watcher).wrap(value.to),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.NewLink(value)
	--: is(value, NewLink)
	--: returns(String)
	return call_observer.format_record("NewLink", call_observer.format_field("page", texts.Page(value.page)) .. call_observer.format_field("block", document_observer.texts.TextBlock(value.block)) .. call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("is_embedded", call_observer.text_from_boolean(value.is_embedded)) .. call_observer.format_field("to", texts.Goal(value.to)))
end
function walks.NewLink(value, visitor)
	--: is(value, NewLink)
	--: is(visitor, Visitor)
	--: returns()
	walks.Page(value.page, visitor)
	walks.Goal(value.to, visitor)
end

function kinds.Removal(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.Removal, Removal))
	local function create_observed_value(value)
		--: is(value, notebook.Removal)
		--: returns(Removal)
		local own = { discriminator = "removal", note = kinds.Note(watcher).create_observed_value(value.note) } --: is(own, Removal)
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.Removal)
		--: returns(notebook.Removal)
		return { discriminator = "removal", note = kinds.Note(watcher).unwrap(value.note) }
	end
	local function wrap(value)
		--: is(value, notebook.Removal)
		--: returns(notebook.Removal)
		return {
			discriminator = "removal",
			note = kinds.Note(watcher).wrap(value.note),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Removal(value)
	--: is(value, Removal)
	--: returns(String)
	return call_observer.format_record("Removal", call_observer.format_field("note", texts.Note(value.note)))
end
function walks.Removal(value, visitor)
	--: is(value, Removal)
	--: is(visitor, Visitor)
	--: returns()
	walks.Note(value.note, visitor)
end

function kinds.Edit(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.Edit, Edit))
	local function create_observed_value(value)
		--: is(value, notebook.Edit)
		--: returns(Edit)
		if value.discriminator == "new note" then return kinds.NewNote(watcher).create_observed_value(value)
		elseif value.discriminator == "new content" then return kinds.NewContent(watcher).create_observed_value(value)
		elseif value.discriminator == "new board" then return kinds.NewBoard(watcher).create_observed_value(value)
		elseif value.discriminator == "new title" then return kinds.NewTitle(watcher).create_observed_value(value)
		elseif value.discriminator == "new properties" then return kinds.NewProperties(watcher).create_observed_value(value)
		elseif value.discriminator == "new heading" then return kinds.NewHeading(watcher).create_observed_value(value)
		elseif value.discriminator == "new sayings" then return kinds.NewSayings(watcher).create_observed_value(value)
		elseif value.discriminator == "new link" then return kinds.NewLink(watcher).create_observed_value(value)
		else return kinds.Removal(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, notebook.Edit)
		--: returns(notebook.Edit)
		if value.discriminator == "new note" then return kinds.NewNote(watcher).unwrap(value)
		elseif value.discriminator == "new content" then return kinds.NewContent(watcher).unwrap(value)
		elseif value.discriminator == "new board" then return kinds.NewBoard(watcher).unwrap(value)
		elseif value.discriminator == "new title" then return kinds.NewTitle(watcher).unwrap(value)
		elseif value.discriminator == "new properties" then return kinds.NewProperties(watcher).unwrap(value)
		elseif value.discriminator == "new heading" then return kinds.NewHeading(watcher).unwrap(value)
		elseif value.discriminator == "new sayings" then return kinds.NewSayings(watcher).unwrap(value)
		elseif value.discriminator == "new link" then return kinds.NewLink(watcher).unwrap(value)
		else return kinds.Removal(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, notebook.Edit)
		--: returns(notebook.Edit)
		if value.discriminator == "new note" then return kinds.NewNote(watcher).wrap(value)
		elseif value.discriminator == "new content" then return kinds.NewContent(watcher).wrap(value)
		elseif value.discriminator == "new board" then return kinds.NewBoard(watcher).wrap(value)
		elseif value.discriminator == "new title" then return kinds.NewTitle(watcher).wrap(value)
		elseif value.discriminator == "new properties" then return kinds.NewProperties(watcher).wrap(value)
		elseif value.discriminator == "new heading" then return kinds.NewHeading(watcher).wrap(value)
		elseif value.discriminator == "new sayings" then return kinds.NewSayings(watcher).wrap(value)
		elseif value.discriminator == "new link" then return kinds.NewLink(watcher).wrap(value)
		else return kinds.Removal(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Edit(value)
	--: is(value, Edit)
	--: returns(String)
		if value.discriminator == "new note" then return texts.NewNote(value)
		elseif value.discriminator == "new content" then return texts.NewContent(value)
		elseif value.discriminator == "new board" then return texts.NewBoard(value)
		elseif value.discriminator == "new title" then return texts.NewTitle(value)
		elseif value.discriminator == "new properties" then return texts.NewProperties(value)
		elseif value.discriminator == "new heading" then return texts.NewHeading(value)
		elseif value.discriminator == "new sayings" then return texts.NewSayings(value)
		elseif value.discriminator == "new link" then return texts.NewLink(value)
		else return texts.Removal(value) end
end
function walks.Edit(value, visitor)
	--: is(value, Edit)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "new note" then walks.NewNote(value, visitor)
		elseif value.discriminator == "new content" then walks.NewContent(value, visitor)
		elseif value.discriminator == "new board" then walks.NewBoard(value, visitor)
		elseif value.discriminator == "new title" then walks.NewTitle(value, visitor)
		elseif value.discriminator == "new properties" then walks.NewProperties(value, visitor)
		elseif value.discriminator == "new heading" then walks.NewHeading(value, visitor)
		elseif value.discriminator == "new sayings" then walks.NewSayings(value, visitor)
		elseif value.discriminator == "new link" then walks.NewLink(value, visitor)
		else walks.Removal(value, visitor) end
end

function kinds.Changed(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.Changed, Changed))
	local function create_observed_value(value)
		--: is(value, notebook.Changed)
		--: returns(Changed)
		local own = { notes = call_observer.create_list_wrapper(kinds.Note(watcher)).create_observed_value(value.notes), count_others = value.count_others, losses = value.losses, undo = value.undo } --: is(own, Changed)
		if keeps(watcher, "Note.title") and keeps(watcher, "TextProperty.text") then Changed_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.Changed)
		--: returns(notebook.Changed)
		return Changed_originals[value] or value
	end
	local function wrap(value)
		--: is(value, notebook.Changed)
		--: returns(notebook.Changed)
		local own_undo = value.undo
		local kept = {} --: is(kept, List(notebook.Changed))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			notes = call_observer.create_list_wrapper(kinds.Note(watcher)).wrap(value.notes),
			count_others = value.count_others,
			losses = value.losses,
			undo = call_observer.wrap_async_function(own_undo, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "notebook.Changed.undo", on = on(), result = result } --: is(call, Changed_undo)
				return call
			end),
		} --: is(wrapped, notebook.Changed)
		kept[1] = wrapped
		Changed_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Changed(value)
	--: is(value, Changed)
	--: returns(String)
	return call_observer.format_record("Changed", call_observer.format_field("notes", call_observer.create_list_formatter(texts.Note)(value.notes)) .. call_observer.format_field("count_others", call_observer.text_from_number(value.count_others)) .. call_observer.format_field("losses", call_observer.create_list_formatter(call_observer.text_from_data_loss)(value.losses)))
end
function walks.Changed(value, visitor)
	--: is(value, Changed)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Changed
	if take then take(value) end
	call_observer.walk_list(walks.Note)(value.notes, visitor)
end

function kinds.Foreseen(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.Foreseen, Foreseen))
	local function create_observed_value(value)
		--: is(value, notebook.Foreseen)
		--: returns(Foreseen)
		local own = { pages = call_observer.create_list_wrapper(kinds.Page(watcher)).create_observed_value(value.pages), count_others = value.count_others, losses = value.losses } --: is(own, Foreseen)
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.Foreseen)
		--: returns(notebook.Foreseen)
		return { pages = call_observer.create_list_wrapper(kinds.Page(watcher)).unwrap(value.pages), count_others = value.count_others, losses = value.losses }
	end
	local function wrap(value)
		--: is(value, notebook.Foreseen)
		--: returns(notebook.Foreseen)
		return {
			pages = call_observer.create_list_wrapper(kinds.Page(watcher)).wrap(value.pages),
			count_others = value.count_others,
			losses = value.losses,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Foreseen(value)
	--: is(value, Foreseen)
	--: returns(String)
	return call_observer.format_record("Foreseen", call_observer.format_field("pages", call_observer.create_list_formatter(texts.Page)(value.pages)) .. call_observer.format_field("count_others", call_observer.text_from_number(value.count_others)) .. call_observer.format_field("losses", call_observer.create_list_formatter(call_observer.text_from_data_loss)(value.losses)))
end
function walks.Foreseen(value, visitor)
	--: is(value, Foreseen)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_list(walks.Page)(value.pages, visitor)
end

function kinds.NoteAdded(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.NoteAdded, NoteAdded))
	local function create_observed_value(value)
		--: is(value, notebook.NoteAdded)
		--: returns(NoteAdded)
		local own = { discriminator = "added", note = kinds.Note(watcher).create_observed_value(value.note) } --: is(own, NoteAdded)
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.NoteAdded)
		--: returns(notebook.NoteAdded)
		return { discriminator = "added", note = kinds.Note(watcher).unwrap(value.note) }
	end
	local function wrap(value)
		--: is(value, notebook.NoteAdded)
		--: returns(notebook.NoteAdded)
		return {
			discriminator = "added",
			note = kinds.Note(watcher).wrap(value.note),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.NoteAdded(value)
	--: is(value, NoteAdded)
	--: returns(String)
	return call_observer.format_record("NoteAdded", call_observer.format_field("note", texts.Note(value.note)))
end
function walks.NoteAdded(value, visitor)
	--: is(value, NoteAdded)
	--: is(visitor, Visitor)
	--: returns()
	walks.Note(value.note, visitor)
end

function kinds.NoteChanged(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.NoteChanged, NoteChanged))
	local function create_observed_value(value)
		--: is(value, notebook.NoteChanged)
		--: returns(NoteChanged)
		local own = { discriminator = "changed", note = kinds.Note(watcher).create_observed_value(value.note) } --: is(own, NoteChanged)
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.NoteChanged)
		--: returns(notebook.NoteChanged)
		return { discriminator = "changed", note = kinds.Note(watcher).unwrap(value.note) }
	end
	local function wrap(value)
		--: is(value, notebook.NoteChanged)
		--: returns(notebook.NoteChanged)
		return {
			discriminator = "changed",
			note = kinds.Note(watcher).wrap(value.note),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.NoteChanged(value)
	--: is(value, NoteChanged)
	--: returns(String)
	return call_observer.format_record("NoteChanged", call_observer.format_field("note", texts.Note(value.note)))
end
function walks.NoteChanged(value, visitor)
	--: is(value, NoteChanged)
	--: is(visitor, Visitor)
	--: returns()
	walks.Note(value.note, visitor)
end

function kinds.NoteRemoved(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.NoteRemoved, NoteRemoved))
	local function create_observed_value(value)
		--: is(value, notebook.NoteRemoved)
		--: returns(NoteRemoved)
		local own = { discriminator = "removed", note = kinds.Note(watcher).create_observed_value(value.note) } --: is(own, NoteRemoved)
		return own
	end
	local function unwrap(value)
		--: is(value, notebook.NoteRemoved)
		--: returns(notebook.NoteRemoved)
		return { discriminator = "removed", note = kinds.Note(watcher).unwrap(value.note) }
	end
	local function wrap(value)
		--: is(value, notebook.NoteRemoved)
		--: returns(notebook.NoteRemoved)
		return {
			discriminator = "removed",
			note = kinds.Note(watcher).wrap(value.note),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.NoteRemoved(value)
	--: is(value, NoteRemoved)
	--: returns(String)
	return call_observer.format_record("NoteRemoved", call_observer.format_field("note", texts.Note(value.note)))
end
function walks.NoteRemoved(value, visitor)
	--: is(value, NoteRemoved)
	--: is(visitor, Visitor)
	--: returns()
	walks.Note(value.note, visitor)
end

function kinds.Happening(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.Happening, Happening))
	local function create_observed_value(value)
		--: is(value, notebook.Happening)
		--: returns(Happening)
		if value.discriminator == "added" then return kinds.NoteAdded(watcher).create_observed_value(value)
		elseif value.discriminator == "changed" then return kinds.NoteChanged(watcher).create_observed_value(value)
		else return kinds.NoteRemoved(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, notebook.Happening)
		--: returns(notebook.Happening)
		if value.discriminator == "added" then return kinds.NoteAdded(watcher).unwrap(value)
		elseif value.discriminator == "changed" then return kinds.NoteChanged(watcher).unwrap(value)
		else return kinds.NoteRemoved(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, notebook.Happening)
		--: returns(notebook.Happening)
		if value.discriminator == "added" then return kinds.NoteAdded(watcher).wrap(value)
		elseif value.discriminator == "changed" then return kinds.NoteChanged(watcher).wrap(value)
		else return kinds.NoteRemoved(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Happening(value)
	--: is(value, Happening)
	--: returns(String)
		if value.discriminator == "added" then return texts.NoteAdded(value)
		elseif value.discriminator == "changed" then return texts.NoteChanged(value)
		else return texts.NoteRemoved(value) end
end
function walks.Happening(value, visitor)
	--: is(value, Happening)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "added" then walks.NoteAdded(value, visitor)
		elseif value.discriminator == "changed" then walks.NoteChanged(value, visitor)
		else walks.NoteRemoved(value, visitor) end
end

function kinds.Notebook(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.Notebook, notebook.Notebook))
	local function unwrap(value)
		--: is(value, notebook.Notebook)
		--: returns(notebook.Notebook)
		return Notebook_originals[value] or value
	end
	local function wrap(value)
		--: is(value, notebook.Notebook)
		--: returns(notebook.Notebook)
		local own_find_one = value.find_one
		local own_find_items = value.find_items
		local own_change = value.change
		local own_foresee = value.foresee
		local own_write_down = value.write_down
		local own_note_of_day = value.note_of_day
		local own_add_file = value.add_file
		local own_subscribe_to_changes = value.subscribe_to_changes
		local kept = {} --: is(kept, List(notebook.Notebook))
		local function on() return kept[1] or value end
		local wrapped = {
			find_one = function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_one(call_observer.text_wrapper.unwrap(given), own_told) end, call_observer.create_optional_wrapper(kinds.Note(watcher)), watcher.began, function(result)
				local call = { does = "notebook.Notebook.find_one", on = on(), given = given_noted, result = result } --: is(call, Notebook_find_one)
				return call
			end)(told)
		end,
			name = value.name,
			find_items = function(given, told)
			local given_noted = call_observer.create_list_wrapper(kind_property_Condition(watcher)).create_observed_value(given)
			return call_observer.wrap_list_function(function(own_told) return own_find_items(call_observer.create_list_wrapper(kind_property_Condition(watcher)).unwrap(given), own_told) end, kinds.Note(watcher), watcher.began, function(part, result)
				local call = { does = "notebook.Notebook.find_items", on = on(), given = given_noted, part = part, result = result } --: is(call, Notebook_find_items)
				return call
			end, 1)(told)
		end,
			change = function(given, told)
			local given_noted = call_observer.create_list_wrapper(kinds.Edit(watcher)).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_change(call_observer.create_list_wrapper(kinds.Edit(watcher)).unwrap(given), own_told) end, kinds.Changed(watcher), watcher.began, function(result)
				local call = { does = "notebook.Notebook.change", on = on(), given = given_noted, result = result } --: is(call, Notebook_change)
				return call
			end)(told)
		end,
			foresee = function(given, told)
			local given_noted = call_observer.create_list_wrapper(kinds.Edit(watcher)).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_foresee(call_observer.create_list_wrapper(kinds.Edit(watcher)).unwrap(given), own_told) end, kinds.Foreseen(watcher), watcher.began, function(result)
				local call = { does = "notebook.Notebook.foresee", on = on(), given = given_noted, result = result } --: is(call, Notebook_foresee)
				return call
			end)(told)
		end,
			write_down = function(given, told)
			local given_noted = call_observer.create_content_wrapper(keeps(watcher, "Notebook.write_down")).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_write_down(call_observer.create_content_wrapper(keeps(watcher, "Notebook.write_down")).unwrap(given), own_told) end, kinds.Note(watcher), watcher.began, function(result)
				local call = { does = "notebook.Notebook.write_down", on = on(), given = given_noted, result = result } --: is(call, Notebook_write_down)
				return call
			end)(told)
		end,
			note_of_day = own_note_of_day and function(given, told)
			local given_noted = kind_days_Day(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_note_of_day(kind_days_Day(watcher).unwrap(given), own_told) end, kinds.Note(watcher), watcher.began, function(result)
				local call = { does = "notebook.Notebook.note_of_day", on = on(), given = given_noted, result = result } --: is(call, Notebook_note_of_day)
				return call
			end)(told)
		end or nil,
			add_file = own_add_file and function(given, told)
			local given_noted = kinds.NewFile(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_file(kinds.NewFile(watcher).unwrap(given), own_told) end, kinds.AttachedFile(watcher), watcher.began, function(result)
				local call = { does = "notebook.Notebook.add_file", on = on(), given = given_noted, result = result } --: is(call, Notebook_add_file)
				return call
			end)(told)
		end or nil,
			subscribe_to_changes = own_subscribe_to_changes and call_observer.wrap_subscription(own_subscribe_to_changes, kinds.Happening(watcher), watcher.began, function(heard)
				local call = { does = "notebook.Notebook.subscribe_to_changes", on = on(), heard = heard } --: is(call, Notebook_subscribe_to_changes)
				return call
			end) or nil,
		} --: is(wrapped, notebook.Notebook)
		kept[1] = wrapped
		Notebook_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Notebook(value)
	--: is(value, notebook.Notebook)
	--: returns(String)
	return call_observer.format_record("Notebook", call_observer.format_field("name", call_observer.quote_text(value.name)))
end
function walks.Notebook(value, visitor)
	--: is(value, notebook.Notebook)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Notebook
	if take then take(value) end
end

function M.AttachedFile(value, watcher)
	--: is(value, notebook.AttachedFile)
	--: is(watcher, Watcher)
	--: returns(notebook.AttachedFile)
	return kinds.AttachedFile(watcher).wrap(value)
end

function M.Note(value, watcher)
	--: is(value, notebook.Note)
	--: is(watcher, Watcher)
	--: returns(notebook.Note)
	return kinds.Note(watcher).wrap(value)
end

function M.ToNote(value, watcher)
	--: is(value, notebook.ToNote)
	--: is(watcher, Watcher)
	--: returns(notebook.ToNote)
	return kinds.ToNote(watcher).wrap(value)
end

function M.Changed(value, watcher)
	--: is(value, notebook.Changed)
	--: is(watcher, Watcher)
	--: returns(notebook.Changed)
	return kinds.Changed(watcher).wrap(value)
end

function M.Notebook(value, watcher)
	--: is(value, notebook.Notebook)
	--: is(watcher, Watcher)
	--: returns(notebook.Notebook)
	return kinds.Notebook(watcher).wrap(value)
end

function M.whole_Note(value)
	--: is(value, Note)
	--: returns(Optional(notebook.Note))
	return Note_whole[value]
end

function M.whole_ToNote(value)
	--: is(value, ToNote)
	--: returns(Optional(notebook.ToNote))
	return ToNote_whole[value]
end

function M.whole_Changed(value)
	--: is(value, Changed)
	--: returns(Optional(notebook.Changed))
	return Changed_whole[value]
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "document.Document.create_changed_document" then
		document_observer.visit(call, document_visitor(visitor))
	elseif call.does == "document.Document.suggest_changes" then
		document_observer.visit(call, document_visitor(visitor))
	elseif call.does == "document.Document.read_embedded_image" then
		document_observer.visit(call, document_visitor(visitor))
	elseif call.does == "document.Document.find_source_range" then
		document_observer.visit(call, document_visitor(visitor))
	elseif call.does == "document.DocumentReader.read_document" then
		document_observer.visit(call, document_visitor(visitor))
	elseif call.does == "document.DocumentWriter.write_document" then
		document_observer.visit(call, document_visitor(visitor))
	elseif call.does == "property.UnreadText.read" then
		property_observer.visit(call, property_visitor(visitor))
	elseif call.does == "task.Task.finish" then
		task_observer.visit(call, task_visitor(visitor))
	elseif call.does == "task.Task.reopen" then
		task_observer.visit(call, task_visitor(visitor))
	elseif call.does == "task.Task.change" then
		task_observer.visit(call, task_visitor(visitor))
	elseif call.does == "task.Task.add_part" then
		task_observer.visit(call, task_visitor(visitor))
	elseif call.does == "task.Task.remove" then
		task_observer.visit(call, task_visitor(visitor))
	elseif call.does == "task.TaskList.list_tasks" then
		task_observer.visit(call, task_visitor(visitor))
	elseif call.does == "task.TaskList.find_one" then
		task_observer.visit(call, task_visitor(visitor))
	elseif call.does == "task.TaskList.add_task" then
		task_observer.visit(call, task_visitor(visitor))
	elseif call.does == "task.TaskList.subscribe_to_changes" then
		task_observer.visit(call, task_visitor(visitor))
	elseif call.does == "task.TaskList.remove_with_all_tasks" then
		task_observer.visit(call, task_visitor(visitor))
	elseif call.does == "task.TaskAccount.list_task_lists" then
		task_observer.visit(call, task_visitor(visitor))
	elseif call.does == "task.TaskAccount.add_task_list" then
		task_observer.visit(call, task_visitor(visitor))
	elseif call.does == "notebook.AttachedFile.read" then
		walks.AttachedFile(call.on, visitor)
	elseif call.does == "notebook.Note.read" then
		walks.Note(call.on, visitor)
		call_observer.walk_result(walks.Page)(call.result, visitor)
	elseif call.does == "notebook.Note.list_links_here" then
		walks.Note(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Reference))(call.result, visitor)
	elseif call.does == "notebook.ToNote.open" then
		walks.ToNote(call.on, visitor)
		call_observer.walk_result(walks.Spot)(call.result, visitor)
	elseif call.does == "notebook.Changed.undo" then
		walks.Changed(call.on, visitor)
	elseif call.does == "notebook.Notebook.find_one" then
		walks.Notebook(call.on, visitor)
		call_observer.walk_result(call_observer.walk_optional(walks.Note))(call.result, visitor)
	elseif call.does == "notebook.Notebook.find_items" then
		walks.Notebook(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list_page(walks.Note))(call.result, visitor)
	elseif call.does == "notebook.Notebook.change" then
		walks.Notebook(call.on, visitor)
		call_observer.walk_list(walks.Edit)(call.given, visitor)
		call_observer.walk_result(walks.Changed)(call.result, visitor)
	elseif call.does == "notebook.Notebook.foresee" then
		walks.Notebook(call.on, visitor)
		call_observer.walk_list(walks.Edit)(call.given, visitor)
		call_observer.walk_result(walks.Foreseen)(call.result, visitor)
	elseif call.does == "notebook.Notebook.write_down" then
		walks.Notebook(call.on, visitor)
		call_observer.walk_result(walks.Note)(call.result, visitor)
	elseif call.does == "notebook.Notebook.note_of_day" then
		walks.Notebook(call.on, visitor)
		call_observer.walk_result(walks.Note)(call.result, visitor)
	elseif call.does == "notebook.Notebook.add_file" then
		walks.Notebook(call.on, visitor)
		call_observer.walk_result(walks.AttachedFile)(call.result, visitor)
	else
		walks.Notebook(call.on, visitor)
		call_observer.walk_subscription_event(walks.Happening)(call.heard, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "document.Document.create_changed_document" then
		return document_observer.to_text(call)
	elseif call.does == "document.Document.suggest_changes" then
		return document_observer.to_text(call)
	elseif call.does == "document.Document.read_embedded_image" then
		return document_observer.to_text(call)
	elseif call.does == "document.Document.find_source_range" then
		return document_observer.to_text(call)
	elseif call.does == "document.DocumentReader.read_document" then
		return document_observer.to_text(call)
	elseif call.does == "document.DocumentWriter.write_document" then
		return document_observer.to_text(call)
	elseif call.does == "property.UnreadText.read" then
		return property_observer.to_text(call)
	elseif call.does == "task.Task.finish" then
		return task_observer.to_text(call)
	elseif call.does == "task.Task.reopen" then
		return task_observer.to_text(call)
	elseif call.does == "task.Task.change" then
		return task_observer.to_text(call)
	elseif call.does == "task.Task.add_part" then
		return task_observer.to_text(call)
	elseif call.does == "task.Task.remove" then
		return task_observer.to_text(call)
	elseif call.does == "task.TaskList.list_tasks" then
		return task_observer.to_text(call)
	elseif call.does == "task.TaskList.find_one" then
		return task_observer.to_text(call)
	elseif call.does == "task.TaskList.add_task" then
		return task_observer.to_text(call)
	elseif call.does == "task.TaskList.subscribe_to_changes" then
		return task_observer.to_text(call)
	elseif call.does == "task.TaskList.remove_with_all_tasks" then
		return task_observer.to_text(call)
	elseif call.does == "task.TaskAccount.list_task_lists" then
		return task_observer.to_text(call)
	elseif call.does == "task.TaskAccount.add_task_list" then
		return task_observer.to_text(call)
	elseif call.does == "notebook.AttachedFile.read" then
		return texts.AttachedFile(call.on) .. ": read()" .. call_observer.create_result_formatter(call_observer.text_from_content)(call.result)
	elseif call.does == "notebook.Note.read" then
		return texts.Note(call.on) .. ": read()" .. call_observer.create_result_formatter(texts.Page)(call.result)
	elseif call.does == "notebook.Note.list_links_here" then
		return texts.Note(call.on) .. ": list_links_here()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Reference))(call.result)
	elseif call.does == "notebook.ToNote.open" then
		return texts.ToNote(call.on) .. ": open()" .. call_observer.create_result_formatter(texts.Spot)(call.result)
	elseif call.does == "notebook.Changed.undo" then
		return texts.Changed(call.on) .. ": undo()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "notebook.Notebook.find_one" then
		return texts.Notebook(call.on) .. ": find_one(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_optional_formatter(texts.Note))(call.result)
	elseif call.does == "notebook.Notebook.find_items" then
		return texts.Notebook(call.on) .. ": find_items(" .. call_observer.create_list_formatter(property_observer.texts.Condition)(call.given) .. ", part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.Note))(call.result)
	elseif call.does == "notebook.Notebook.change" then
		return texts.Notebook(call.on) .. ": change(" .. call_observer.create_list_formatter(texts.Edit)(call.given) .. ")" .. call_observer.create_result_formatter(texts.Changed)(call.result)
	elseif call.does == "notebook.Notebook.foresee" then
		return texts.Notebook(call.on) .. ": foresee(" .. call_observer.create_list_formatter(texts.Edit)(call.given) .. ")" .. call_observer.create_result_formatter(texts.Foreseen)(call.result)
	elseif call.does == "notebook.Notebook.write_down" then
		return texts.Notebook(call.on) .. ": write_down(" .. call_observer.text_from_content(call.given) .. ")" .. call_observer.create_result_formatter(texts.Note)(call.result)
	elseif call.does == "notebook.Notebook.note_of_day" then
		return texts.Notebook(call.on) .. ": note_of_day(" .. days_observer.texts.Day(call.given) .. ")" .. call_observer.create_result_formatter(texts.Note)(call.result)
	elseif call.does == "notebook.Notebook.add_file" then
		return texts.Notebook(call.on) .. ": add_file(" .. texts.NewFile(call.given) .. ")" .. call_observer.create_result_formatter(texts.AttachedFile)(call.result)
	else
		return texts.Notebook(call.on) .. ": subscribe_to_changes()" .. call_observer.create_subscription_event_formatter(texts.Happening)(call.heard)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
