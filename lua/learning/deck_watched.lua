-- From lua/learning/deck.lua. Made by tools/watched/write.lua: don't change it here.
local deck = require("learning.deck")
local results = require("results")
local watching = require("watching")
local document = require("documents.document")
local document_watched = require("documents.document_watched")
local board = require("boards.board")
local board_watched = require("boards.board_watched")
local days = require("times.days")
local days_watched = require("times.days_watched")
local property = require("finding.property")
local property_watched = require("finding.property_watched")
local task = require("tasks.task")
local task_watched = require("tasks.task_watched")
local notebook = require("notes.notebook")
local notebook_watched = require("notes.notebook_watched")

--: Place = OneOf("AddressThing.address", "AttachedFile.read", "Board.content", "Cited.after", "Cited.before", "Cited.key", "Code.text", "Comment.by", "Comment.text", "Deletion.by", "Document.author_names", "Document.content", "Document.read_picture", "Document.title", "Embedded.address", "FileThing.address", "FileThing.part", "Formula.source", "Group.what", "GroupThing.text", "Heading.text", "Insertion.by", "Line.text", "Link.address", "Link.title", "New.title", "NewFile.content", "NewHeading.text", "NewLine.text", "NewNote.title", "NewTask.notes", "NewTask.title", "NewText.text", "NewTitle.title", "Note.title", "Notebook.write_down", "Original.content", "Paragraph.text", "Picture.address", "Picture.title", "PictureThing.address", "ShapeThing.text", "Tag.name", "Task.notes", "Task.title", "TaskChanges.notes", "TaskChanges.title", "Text.text", "TextHas.text", "TextIs.text", "TextThing.text", "ToAddress.address", "ToNote.part", "ToNothing.title", "Unknown.what", "UnknownMark.what", "UnreadText.read", "Writer.write")
--: NewText = { question = List(document_watched.Block), answer = List(document_watched.Block) }
--: Card = { question = List(document_watched.Block), answer = List(document_watched.Block), properties = List(property_watched.Property), comes_back_at_unix_seconds = Optional(Number), is_due = Boolean, is_same_as = Function({ deck.Card }, { Boolean }), grade = Function({ deck.Grade, results.Told(deck.Card) }, { results.Running }), change = Optional(Function({ deck.NewText, results.Told(deck.Card) }, { results.Running })), remove = Optional(Function({ results.Told(results.Nothing) }, { results.Running })), read_note = Optional(Function({ results.Told(notebook.Page) }, { results.Running })) }
--: NewCard = { question = List(document_watched.Block), answer = List(document_watched.Block), properties = List(property_watched.Property) }
--: Card_grade = { does = "deck.Card.grade", on = Card, given = deck.Grade, result = Optional(results.Result(Card)) }
--: Card_change = { does = "deck.Card.change", on = Card, given = NewText, result = Optional(results.Result(Card)) }
--: Card_remove = { does = "deck.Card.remove", on = Card, result = Optional(results.Result(results.Nothing)) }
--: Card_read_note = { does = "deck.Card.read_note", on = Card, result = Optional(results.Result(notebook_watched.Page)) }
--: Deck_find = { does = "deck.Deck.find", on = deck.Deck, given = List(property_watched.Condition), part = Number, result = Optional(results.Result(watching.SomeOf(Card))) }
--: Deck_list_due = { does = "deck.Deck.list_due", on = deck.Deck, result = Optional(results.Result(List(Card))) }
--: Deck_add_card = { does = "deck.Deck.add_card", on = deck.Deck, given = NewCard, result = Optional(results.Result(Card)) }
--: Call = OneOf(Card_grade, Card_change, Card_remove, Card_read_note, Deck_find, Deck_list_due, Deck_add_card, document_watched.Document_change, document_watched.Document_suggest, document_watched.Document_read_picture, document_watched.Document_find_in_source, document_watched.Reader_read, document_watched.Writer_write, board_watched.Call, property_watched.Call, task_watched.Task_finish, task_watched.Task_reopen, task_watched.Task_change, task_watched.Task_add_part, task_watched.Task_remove, task_watched.TaskList_list_tasks, task_watched.TaskList_find_one, task_watched.TaskList_add_task, task_watched.TaskList_follow_changes, task_watched.TaskList_remove_with_all_tasks, task_watched.TaskAccount_list_task_lists, task_watched.TaskAccount_add_task_list, notebook_watched.AttachedFile_read, notebook_watched.Note_read, notebook_watched.Note_list_links_here, notebook_watched.ToNote_open, notebook_watched.Changed_undo, notebook_watched.Notebook_find_one, notebook_watched.Notebook_find, notebook_watched.Notebook_change, notebook_watched.Notebook_foresee, notebook_watched.Notebook_write_down, notebook_watched.Notebook_note_of_day, notebook_watched.Notebook_add_file, notebook_watched.Notebook_follow_changes)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Card = Optional(Function({ Card }, {})), Deck = Optional(Function({ deck.Deck }, {})), Document = Optional(Function({ document_watched.Document }, {})), Reader = Optional(Function({ document.Reader }, {})), Writer = Optional(Function({ document.Writer }, {})), Board = Optional(Function({ board_watched.Board }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), Task = Optional(Function({ task_watched.Task }, {})), TaskList = Optional(Function({ task.TaskList }, {})), TaskAccount = Optional(Function({ task.TaskAccount }, {})), AttachedFile = Optional(Function({ notebook.AttachedFile }, {})), Note = Optional(Function({ notebook_watched.Note }, {})), ToNote = Optional(Function({ notebook_watched.ToNote }, {})), Changed = Optional(Function({ notebook_watched.Changed }, {})), Notebook = Optional(Function({ notebook.Notebook }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Card_originals = weak_map() --: is(Card_originals, Map(deck.Card, deck.Card))
local Deck_originals = weak_map() --: is(Deck_originals, Map(deck.Deck, deck.Deck))
local Card_whole = weak_map() --: is(Card_whole, Map(Card, deck.Card))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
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
local function kind_document_Block(watcher)
	--: is(watcher, Watcher)
	return document_watched.kinds.Block(document_watcher(watcher))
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

local function days_watcher(watcher)
	--: is(watcher, Watcher)
	return {  }
end
--: is_function(days_watcher, { Watcher }, { days_watched.Watcher })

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

local function notebook_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(notebook_watcher, { Watcher }, { notebook_watched.Watcher })
local function notebook_visitor(visitor)
	--: is(visitor, Visitor)
	return { Board = visitor.Board, Document = visitor.Document, Reader = visitor.Reader, Writer = visitor.Writer, UnreadText = visitor.UnreadText, Task = visitor.Task, TaskList = visitor.TaskList, TaskAccount = visitor.TaskAccount, AttachedFile = visitor.AttachedFile, Note = visitor.Note, ToNote = visitor.ToNote, Changed = visitor.Changed, Notebook = visitor.Notebook }
end
--: is_function(notebook_visitor, { Visitor }, { notebook_watched.Visitor })
local function walk_notebook_Page(value, visitor)
	--: is(value, notebook_watched.Page)
	--: is(visitor, Visitor)
	notebook_watched.walks.Page(value, notebook_visitor(visitor))
end
local function kind_notebook_Page(watcher)
	--: is(watcher, Watcher)
	return notebook_watched.kinds.Page(notebook_watcher(watcher))
end

function kinds.Grade(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Grade, { Watcher }, { watching.Kind(deck.Grade, deck.Grade) })
function texts.Grade(value)
	--: is(value, deck.Grade)
	return watching.quoted(value)
end

function kinds.NewText(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, deck.NewText)
		local own = { question = watching.list(kind_document_Block(watcher)).note(value.question), answer = watching.list(kind_document_Block(watcher)).note(value.answer) } --: is(own, NewText)
		return own
	end
	--: is_function(note, { deck.NewText }, { NewText })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.NewText, { Watcher }, { watching.Kind(deck.NewText, NewText) })
function texts.NewText(value)
	--: is(value, NewText)
	return watching.fields("NewText", watching.field("question", watching.list_text(document_watched.texts.Block)(value.question)) .. watching.field("answer", watching.list_text(document_watched.texts.Block)(value.answer)))
end

function kinds.Card(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, deck.Card)
		local own = { question = watching.list(kind_document_Block(watcher)).note(value.question), answer = watching.list(kind_document_Block(watcher)).note(value.answer), properties = watching.list(kind_property_Property(watcher)).note(value.properties), comes_back_at_unix_seconds = value.comes_back_at_unix_seconds, is_due = value.is_due, is_same_as = value.is_same_as, grade = value.grade, change = value.change, remove = value.remove, read_note = value.read_note } --: is(own, Card)
		if keeps(watcher, "Cited.after") and keeps(watcher, "Cited.before") and keeps(watcher, "Cited.key") and keeps(watcher, "Code.text") and keeps(watcher, "Comment.by") and keeps(watcher, "Comment.text") and keeps(watcher, "Deletion.by") and keeps(watcher, "Embedded.address") and keeps(watcher, "Formula.source") and keeps(watcher, "Group.what") and keeps(watcher, "Heading.text") and keeps(watcher, "Insertion.by") and keeps(watcher, "Link.address") and keeps(watcher, "Link.title") and keeps(watcher, "Paragraph.text") and keeps(watcher, "Picture.address") and keeps(watcher, "Picture.title") and keeps(watcher, "Tag.name") and keeps(watcher, "Text.text") and keeps(watcher, "Unknown.what") and keeps(watcher, "UnknownMark.what") then Card_whole[own] = value end
		return own
	end
	--: is_function(note, { deck.Card }, { Card })
	local function unwrap(value)
		--: is(value, deck.Card)
		return Card_originals[value] or value
	end
	--: is_function(unwrap, { deck.Card }, { deck.Card })
	local function wrap(value)
		--: is(value, deck.Card)
		local own_grade = value.grade
		local own_change = value.change
		local own_remove = value.remove
		local own_read_note = value.read_note
		local kept = {} --: is(kept, List(deck.Card))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			question = value.question,
			answer = value.answer,
			properties = value.properties,
			comes_back_at_unix_seconds = value.comes_back_at_unix_seconds,
			is_due = value.is_due,
			is_same_as = watching.compared(value.is_same_as, kinds.Card(watcher)),
			grade = function(given, told)
			local given_noted = kinds.Grade(watcher).note(given)
			return watching.called(function(own_told) return own_grade(kinds.Grade(watcher).unwrap(given), own_told) end, kinds.Card(watcher), watcher.began, function(result)
				local call = { does = "deck.Card.grade", on = on(), given = given_noted, result = result } --: is(call, Card_grade)
				return call
			end)(told)
		end,
			change = own_change and function(given, told)
			local given_noted = kinds.NewText(watcher).note(given)
			return watching.called(function(own_told) return own_change(kinds.NewText(watcher).unwrap(given), own_told) end, kinds.Card(watcher), watcher.began, function(result)
				local call = { does = "deck.Card.change", on = on(), given = given_noted, result = result } --: is(call, Card_change)
				return call
			end)(told)
		end or nil,
			remove = own_remove and watching.called(own_remove, watching.nothing, watcher.began, function(result)
				local call = { does = "deck.Card.remove", on = on(), result = result } --: is(call, Card_remove)
				return call
			end) or nil,
			read_note = own_read_note and watching.called(own_read_note, kind_notebook_Page(watcher), watcher.began, function(result)
				local call = { does = "deck.Card.read_note", on = on(), result = result } --: is(call, Card_read_note)
				return call
			end) or nil,
		} --: is(wrapped, deck.Card)
		kept[1] = wrapped
		Card_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { deck.Card }, { deck.Card })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Card, { Watcher }, { watching.Kind(deck.Card, Card) })
function texts.Card(value)
	--: is(value, Card)
	return watching.fields("Card", watching.field("question", watching.list_text(document_watched.texts.Block)(value.question)) .. watching.field("answer", watching.list_text(document_watched.texts.Block)(value.answer)) .. watching.field("properties", watching.list_text(property_watched.texts.Property)(value.properties)) .. watching.field("comes_back_at_unix_seconds", watching.optional_text(watching.number_text)(value.comes_back_at_unix_seconds)) .. watching.field("is_due", watching.boolean_text(value.is_due)))
end
function walks.Card(value, visitor)
	--: is(value, Card)
	--: is(visitor, Visitor)
	local take = visitor.Card
	if take then take(value) end
end

function kinds.NewCard(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, deck.NewCard)
		local own = { question = watching.list(kind_document_Block(watcher)).note(value.question), answer = watching.list(kind_document_Block(watcher)).note(value.answer), properties = watching.list(kind_property_Property(watcher)).note(value.properties) } --: is(own, NewCard)
		return own
	end
	--: is_function(note, { deck.NewCard }, { NewCard })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.NewCard, { Watcher }, { watching.Kind(deck.NewCard, NewCard) })
function texts.NewCard(value)
	--: is(value, NewCard)
	return watching.fields("NewCard", watching.field("question", watching.list_text(document_watched.texts.Block)(value.question)) .. watching.field("answer", watching.list_text(document_watched.texts.Block)(value.answer)) .. watching.field("properties", watching.list_text(property_watched.texts.Property)(value.properties)))
end

function kinds.Deck(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, deck.Deck)
		return Deck_originals[value] or value
	end
	--: is_function(unwrap, { deck.Deck }, { deck.Deck })
	local function wrap(value)
		--: is(value, deck.Deck)
		local own_find = value.find
		local own_list_due = value.list_due
		local own_add_card = value.add_card
		local kept = {} --: is(kept, List(deck.Deck))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			find = function(given, told)
			local given_noted = watching.list(kind_property_Condition(watcher)).note(given)
			return watching.listed(function(own_told) return own_find(watching.list(kind_property_Condition(watcher)).unwrap(given), own_told) end, kinds.Card(watcher), watcher.began, function(part, result)
				local call = { does = "deck.Deck.find", on = on(), given = given_noted, part = part, result = result } --: is(call, Deck_find)
				return call
			end, 1)(told)
		end,
			list_due = watching.called(own_list_due, watching.list(kinds.Card(watcher)), watcher.began, function(result)
				local call = { does = "deck.Deck.list_due", on = on(), result = result } --: is(call, Deck_list_due)
				return call
			end),
			add_card = own_add_card and function(given, told)
			local given_noted = kinds.NewCard(watcher).note(given)
			return watching.called(function(own_told) return own_add_card(kinds.NewCard(watcher).unwrap(given), own_told) end, kinds.Card(watcher), watcher.began, function(result)
				local call = { does = "deck.Deck.add_card", on = on(), given = given_noted, result = result } --: is(call, Deck_add_card)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, deck.Deck)
		kept[1] = wrapped
		Deck_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { deck.Deck }, { deck.Deck })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Deck, { Watcher }, { watching.Kind(deck.Deck, deck.Deck) })
function texts.Deck(value)
	--: is(value, deck.Deck)
	return watching.fields("Deck", watching.field("name", watching.quoted(value.name)))
end
function walks.Deck(value, visitor)
	--: is(value, deck.Deck)
	--: is(visitor, Visitor)
	local take = visitor.Deck
	if take then take(value) end
end

function M.Card(value, watcher)
	--: is(value, deck.Card)
	--: is(watcher, Watcher)
	return kinds.Card(watcher).wrap(value)
end
--: is_function(M.Card, { deck.Card, Watcher }, { deck.Card })

function M.Deck(value, watcher)
	--: is(value, deck.Deck)
	--: is(watcher, Watcher)
	return kinds.Deck(watcher).wrap(value)
end
--: is_function(M.Deck, { deck.Deck, Watcher }, { deck.Deck })

function M.whole_Card(value)
	--: is(value, Card)
	return Card_whole[value]
end
--: is_function(M.whole_Card, { Card }, { Optional(deck.Card) })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "document.Document.change" then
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
	elseif call.does == "board.Board.change" then
		board_watched.visit(call, board_visitor(visitor))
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
		notebook_watched.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.Note.read" then
		notebook_watched.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.Note.list_links_here" then
		notebook_watched.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.ToNote.open" then
		notebook_watched.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.Changed.undo" then
		notebook_watched.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.Notebook.find_one" then
		notebook_watched.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.Notebook.find" then
		notebook_watched.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.Notebook.change" then
		notebook_watched.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.Notebook.foresee" then
		notebook_watched.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.Notebook.write_down" then
		notebook_watched.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.Notebook.note_of_day" then
		notebook_watched.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.Notebook.add_file" then
		notebook_watched.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.Notebook.follow_changes" then
		notebook_watched.visit(call, notebook_visitor(visitor))
	elseif call.does == "deck.Card.grade" then
		walks.Card(call.on, visitor)
		watching.walk_result(walks.Card)(call.result, visitor)
	elseif call.does == "deck.Card.change" then
		walks.Card(call.on, visitor)
		watching.walk_result(walks.Card)(call.result, visitor)
	elseif call.does == "deck.Card.remove" then
		walks.Card(call.on, visitor)
	elseif call.does == "deck.Card.read_note" then
		walks.Card(call.on, visitor)
		watching.walk_result(walk_notebook_Page)(call.result, visitor)
	elseif call.does == "deck.Deck.find" then
		walks.Deck(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Card))(call.result, visitor)
	elseif call.does == "deck.Deck.list_due" then
		walks.Deck(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Card))(call.result, visitor)
	else
		walks.Deck(call.on, visitor)
		watching.walk_result(walks.Card)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "document.Document.change" then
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
	elseif call.does == "board.Board.change" then
		return board_watched.to_text(call)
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
		return notebook_watched.to_text(call)
	elseif call.does == "notebook.Note.read" then
		return notebook_watched.to_text(call)
	elseif call.does == "notebook.Note.list_links_here" then
		return notebook_watched.to_text(call)
	elseif call.does == "notebook.ToNote.open" then
		return notebook_watched.to_text(call)
	elseif call.does == "notebook.Changed.undo" then
		return notebook_watched.to_text(call)
	elseif call.does == "notebook.Notebook.find_one" then
		return notebook_watched.to_text(call)
	elseif call.does == "notebook.Notebook.find" then
		return notebook_watched.to_text(call)
	elseif call.does == "notebook.Notebook.change" then
		return notebook_watched.to_text(call)
	elseif call.does == "notebook.Notebook.foresee" then
		return notebook_watched.to_text(call)
	elseif call.does == "notebook.Notebook.write_down" then
		return notebook_watched.to_text(call)
	elseif call.does == "notebook.Notebook.note_of_day" then
		return notebook_watched.to_text(call)
	elseif call.does == "notebook.Notebook.add_file" then
		return notebook_watched.to_text(call)
	elseif call.does == "notebook.Notebook.follow_changes" then
		return notebook_watched.to_text(call)
	elseif call.does == "deck.Card.grade" then
		return texts.Card(call.on) .. ": grade(" .. texts.Grade(call.given) .. ")" .. watching.result_text(texts.Card)(call.result)
	elseif call.does == "deck.Card.change" then
		return texts.Card(call.on) .. ": change(" .. texts.NewText(call.given) .. ")" .. watching.result_text(texts.Card)(call.result)
	elseif call.does == "deck.Card.remove" then
		return texts.Card(call.on) .. ": remove()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "deck.Card.read_note" then
		return texts.Card(call.on) .. ": read_note()" .. watching.result_text(notebook_watched.texts.Page)(call.result)
	elseif call.does == "deck.Deck.find" then
		return texts.Deck(call.on) .. ": find(" .. watching.list_text(property_watched.texts.Condition)(call.given) .. ", part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Card))(call.result)
	elseif call.does == "deck.Deck.list_due" then
		return texts.Deck(call.on) .. ": list_due()" .. watching.result_text(watching.list_text(texts.Card))(call.result)
	else
		return texts.Deck(call.on) .. ": add_card(" .. texts.NewCard(call.given) .. ")" .. watching.result_text(texts.Card)(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
