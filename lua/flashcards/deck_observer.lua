-- From lua/flashcards/deck.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local deck = require("flashcards.deck")
local results = require("results")
local call_observer = require("call_observer")
local document = require("documents.document")
local document_observer = require("documents.document_observer")
local board = require("boards.board")
local board_observer = require("boards.board_observer")
local days = require("times.days")
local days_observer = require("times.days_observer")
local property = require("search.property")
local property_observer = require("search.property_observer")
local task = require("tasks.task")
local task_observer = require("tasks.task_observer")
local notebook = require("notes.notebook")
local notebook_observer = require("notes.notebook_observer")

--: Place = OneOf("Address.address", "AttachedFile.read", "CitedSource.key", "CitedSource.prefix", "CitedSource.suffix", "CodeBlock.text", "CommentMark.author_name", "CommentMark.text", "DeletionMark.author_name", "Document.author_names", "Document.content", "Document.read_embedded_image", "Document.title", "DocumentWriter.write_document", "EmbedMark.destination", "File.content", "FileThere.address", "FileThere.subpath", "FormulaMark.source", "Group.text", "GroupBlock.group_role", "HeadingBlock.text", "ImageMark.destination", "ImageMark.title", "InsertionMark.author_name", "ItemMetadata.link", "Line.text", "LinkMark.destination", "LinkMark.title", "NewDocument.title", "NewFile.content", "NewHeading.text", "NewNote.title", "NewTask.notes", "NewTask.title", "NewTitle.title", "Note.title", "Notebook.write_down", "ParagraphBlock.text", "Picture.address", "PlaceholderMark.placeholder", "ReplaceTextChange.replacement_text", "SerializedDocument.content", "Shape.text", "TagMark.name", "Task.notes", "Task.title", "TaskChanges.notes", "TaskChanges.title", "Text.text", "TextContains.text", "TextEquals.text", "TextProperty.text", "ToAddress.address", "ToNote.part", "ToNothing.title", "UnknownBlock.description", "UnknownMark.description", "UnreadText.read")
--: NewText = { question = List(document_observer.DocumentBlock), answer = List(document_observer.DocumentBlock) }
--: Card = { question = List(document_observer.DocumentBlock), answer = List(document_observer.DocumentBlock), properties = List(property_observer.Property), comes_back_at_unix_seconds = Optional(Number), is_due = Boolean, is_same_as = Function({ deck.Card }, { Boolean }), grade = Function({ deck.Grade, results.ResultCallback(deck.Card) }, { results.Operation }), change = Optional(Function({ deck.NewText, results.ResultCallback(deck.Card) }, { results.Operation })), remove = Optional(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })), read_note = Optional(Function({ results.ResultCallback(notebook.Page) }, { results.Operation })) }
--: NewCard = { question = List(document_observer.DocumentBlock), answer = List(document_observer.DocumentBlock), properties = List(property_observer.Property) }
--: Card_grade = { does = "deck.Card.grade", on = Card, given = deck.Grade, result = Optional(results.Result(Card)) }
--: Card_change = { does = "deck.Card.change", on = Card, given = NewText, result = Optional(results.Result(Card)) }
--: Card_remove = { does = "deck.Card.remove", on = Card, result = Optional(results.Result(results.NoValue)) }
--: Card_read_note = { does = "deck.Card.read_note", on = Card, result = Optional(results.Result(notebook_observer.Page)) }
--: Deck_find_items = { does = "deck.Deck.find_items", on = deck.Deck, given = List(property_observer.Condition), part = Number, result = Optional(results.Result(call_observer.ObservedListPage(Card))) }
--: Deck_list_due = { does = "deck.Deck.list_due", on = deck.Deck, result = Optional(results.Result(List(Card))) }
--: Deck_add_flashcard = { does = "deck.Deck.add_flashcard", on = deck.Deck, given = NewCard, result = Optional(results.Result(Card)) }
--: Call = OneOf(Card_grade, Card_change, Card_remove, Card_read_note, Deck_find_items, Deck_list_due, Deck_add_flashcard, document_observer.Document_create_changed_document, document_observer.Document_suggest_changes, document_observer.Document_read_embedded_image, document_observer.Document_find_source_range, document_observer.DocumentReader_read_document, document_observer.DocumentWriter_write_document, property_observer.Call, task_observer.Task_finish, task_observer.Task_reopen, task_observer.Task_change, task_observer.Task_add_part, task_observer.Task_remove, task_observer.TaskList_list_tasks, task_observer.TaskList_find_one, task_observer.TaskList_add_task, task_observer.TaskList_subscribe_to_changes, task_observer.TaskList_remove_with_all_tasks, task_observer.TaskAccount_list_task_lists, task_observer.TaskAccount_add_task_list, notebook_observer.AttachedFile_read, notebook_observer.Note_read, notebook_observer.Note_list_links_here, notebook_observer.ToNote_open, notebook_observer.Changed_undo, notebook_observer.Notebook_find_one, notebook_observer.Notebook_find_items, notebook_observer.Notebook_change, notebook_observer.Notebook_foresee, notebook_observer.Notebook_write_down, notebook_observer.Notebook_note_of_day, notebook_observer.Notebook_add_file, notebook_observer.Notebook_subscribe_to_changes)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Card = Optional(Function({ Card }, {})), Deck = Optional(Function({ deck.Deck }, {})), Document = Optional(Function({ document_observer.Document }, {})), DocumentReader = Optional(Function({ document.DocumentReader }, {})), DocumentWriter = Optional(Function({ document.DocumentWriter }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), Task = Optional(Function({ task_observer.Task }, {})), TaskList = Optional(Function({ task.TaskList }, {})), TaskAccount = Optional(Function({ task.TaskAccount }, {})), AttachedFile = Optional(Function({ notebook.AttachedFile }, {})), Note = Optional(Function({ notebook_observer.Note }, {})), ToNote = Optional(Function({ notebook_observer.ToNote }, {})), Changed = Optional(Function({ notebook_observer.Changed }, {})), Notebook = Optional(Function({ notebook.Notebook }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Card_originals = weak_map() --: is(Card_originals, Map(deck.Card, deck.Card))
local Deck_originals = weak_map() --: is(Deck_originals, Map(deck.Deck, deck.Deck))
local Card_whole = weak_map() --: is(Card_whole, Map(Card, deck.Card))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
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
local function kind_document_DocumentBlock(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.DocumentBlock, document_observer.DocumentBlock))
	return document_observer.kinds.DocumentBlock(document_watcher(watcher))
end

local function board_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(board_observer.Watcher)
	return { keeps_content = watcher.keeps_content }
end

local function days_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(days_observer.Watcher)
	return {  }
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

local function notebook_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(notebook_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function notebook_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(notebook_observer.Visitor)
	return { Document = visitor.Document, DocumentReader = visitor.DocumentReader, DocumentWriter = visitor.DocumentWriter, UnreadText = visitor.UnreadText, Task = visitor.Task, TaskList = visitor.TaskList, TaskAccount = visitor.TaskAccount, AttachedFile = visitor.AttachedFile, Note = visitor.Note, ToNote = visitor.ToNote, Changed = visitor.Changed, Notebook = visitor.Notebook }
end
local function walk_notebook_Page(value, visitor)
	--: is(value, notebook_observer.Page)
	--: is(visitor, Visitor)
	--: returns()
	notebook_observer.walks.Page(value, notebook_visitor(visitor))
end
local function kind_notebook_Page(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(notebook.Page, notebook_observer.Page))
	return notebook_observer.kinds.Page(notebook_watcher(watcher))
end

function kinds.Grade(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(deck.Grade, deck.Grade))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Grade(value)
	--: is(value, deck.Grade)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.NewText(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(deck.NewText, NewText))
	local function create_observed_value(value)
		--: is(value, deck.NewText)
		--: returns(NewText)
		local own = { question = call_observer.create_list_wrapper(kind_document_DocumentBlock(watcher)).create_observed_value(value.question), answer = call_observer.create_list_wrapper(kind_document_DocumentBlock(watcher)).create_observed_value(value.answer) } --: is(own, NewText)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.NewText(value)
	--: is(value, NewText)
	--: returns(String)
	return call_observer.format_record("NewText", call_observer.format_field("question", call_observer.create_list_formatter(document_observer.texts.DocumentBlock)(value.question)) .. call_observer.format_field("answer", call_observer.create_list_formatter(document_observer.texts.DocumentBlock)(value.answer)))
end

function kinds.Card(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(deck.Card, Card))
	local function create_observed_value(value)
		--: is(value, deck.Card)
		--: returns(Card)
		local own = { question = call_observer.create_list_wrapper(kind_document_DocumentBlock(watcher)).create_observed_value(value.question), answer = call_observer.create_list_wrapper(kind_document_DocumentBlock(watcher)).create_observed_value(value.answer), properties = call_observer.create_list_wrapper(kind_property_Property(watcher)).create_observed_value(value.properties), comes_back_at_unix_seconds = value.comes_back_at_unix_seconds, is_due = value.is_due, is_same_as = value.is_same_as, grade = value.grade, change = value.change, remove = value.remove, read_note = value.read_note } --: is(own, Card)
		if keeps(watcher, "CitedSource.key") and keeps(watcher, "CitedSource.prefix") and keeps(watcher, "CitedSource.suffix") and keeps(watcher, "CodeBlock.text") and keeps(watcher, "CommentMark.author_name") and keeps(watcher, "CommentMark.text") and keeps(watcher, "DeletionMark.author_name") and keeps(watcher, "EmbedMark.destination") and keeps(watcher, "FormulaMark.source") and keeps(watcher, "GroupBlock.group_role") and keeps(watcher, "HeadingBlock.text") and keeps(watcher, "ImageMark.destination") and keeps(watcher, "ImageMark.title") and keeps(watcher, "InsertionMark.author_name") and keeps(watcher, "LinkMark.destination") and keeps(watcher, "LinkMark.title") and keeps(watcher, "ParagraphBlock.text") and keeps(watcher, "PlaceholderMark.placeholder") and keeps(watcher, "TagMark.name") and keeps(watcher, "TextProperty.text") and keeps(watcher, "UnknownBlock.description") and keeps(watcher, "UnknownMark.description") then Card_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, deck.Card)
		--: returns(deck.Card)
		return Card_originals[value] or value
	end
	local function wrap(value)
		--: is(value, deck.Card)
		--: returns(deck.Card)
		local own_grade = value.grade
		local own_change = value.change
		local own_remove = value.remove
		local own_read_note = value.read_note
		local kept = {} --: is(kept, List(deck.Card))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			question = value.question,
			answer = value.answer,
			properties = value.properties,
			comes_back_at_unix_seconds = value.comes_back_at_unix_seconds,
			is_due = value.is_due,
			is_same_as = call_observer.wrap_comparison(value.is_same_as, kinds.Card(watcher)),
			grade = function(given, told)
			local given_noted = kinds.Grade(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_grade(kinds.Grade(watcher).unwrap(given), own_told) end, kinds.Card(watcher), watcher.began, function(result)
				local call = { does = "deck.Card.grade", on = on(), given = given_noted, result = result } --: is(call, Card_grade)
				return call
			end)(told)
		end,
			change = own_change and function(given, told)
			local given_noted = kinds.NewText(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_change(kinds.NewText(watcher).unwrap(given), own_told) end, kinds.Card(watcher), watcher.began, function(result)
				local call = { does = "deck.Card.change", on = on(), given = given_noted, result = result } --: is(call, Card_change)
				return call
			end)(told)
		end or nil,
			remove = own_remove and call_observer.wrap_async_function(own_remove, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "deck.Card.remove", on = on(), result = result } --: is(call, Card_remove)
				return call
			end) or nil,
			read_note = own_read_note and call_observer.wrap_async_function(own_read_note, kind_notebook_Page(watcher), watcher.began, function(result)
				local call = { does = "deck.Card.read_note", on = on(), result = result } --: is(call, Card_read_note)
				return call
			end) or nil,
		} --: is(wrapped, deck.Card)
		kept[1] = wrapped
		Card_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Card(value)
	--: is(value, Card)
	--: returns(String)
	return call_observer.format_record("Card", call_observer.format_field("question", call_observer.create_list_formatter(document_observer.texts.DocumentBlock)(value.question)) .. call_observer.format_field("answer", call_observer.create_list_formatter(document_observer.texts.DocumentBlock)(value.answer)) .. call_observer.format_field("properties", call_observer.create_list_formatter(property_observer.texts.Property)(value.properties)) .. call_observer.format_field("comes_back_at_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.comes_back_at_unix_seconds)) .. call_observer.format_field("is_due", call_observer.text_from_boolean(value.is_due)))
end
function walks.Card(value, visitor)
	--: is(value, Card)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Card
	if take then take(value) end
end

function kinds.NewCard(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(deck.NewCard, NewCard))
	local function create_observed_value(value)
		--: is(value, deck.NewCard)
		--: returns(NewCard)
		local own = { question = call_observer.create_list_wrapper(kind_document_DocumentBlock(watcher)).create_observed_value(value.question), answer = call_observer.create_list_wrapper(kind_document_DocumentBlock(watcher)).create_observed_value(value.answer), properties = call_observer.create_list_wrapper(kind_property_Property(watcher)).create_observed_value(value.properties) } --: is(own, NewCard)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.NewCard(value)
	--: is(value, NewCard)
	--: returns(String)
	return call_observer.format_record("NewCard", call_observer.format_field("question", call_observer.create_list_formatter(document_observer.texts.DocumentBlock)(value.question)) .. call_observer.format_field("answer", call_observer.create_list_formatter(document_observer.texts.DocumentBlock)(value.answer)) .. call_observer.format_field("properties", call_observer.create_list_formatter(property_observer.texts.Property)(value.properties)))
end

function kinds.Deck(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(deck.Deck, deck.Deck))
	local function unwrap(value)
		--: is(value, deck.Deck)
		--: returns(deck.Deck)
		return Deck_originals[value] or value
	end
	local function wrap(value)
		--: is(value, deck.Deck)
		--: returns(deck.Deck)
		local own_find_items = value.find_items
		local own_list_due = value.list_due
		local own_add_flashcard = value.add_flashcard
		local kept = {} --: is(kept, List(deck.Deck))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			find_items = function(given, told)
			local given_noted = call_observer.create_list_wrapper(kind_property_Condition(watcher)).create_observed_value(given)
			return call_observer.wrap_list_function(function(own_told) return own_find_items(call_observer.create_list_wrapper(kind_property_Condition(watcher)).unwrap(given), own_told) end, kinds.Card(watcher), watcher.began, function(part, result)
				local call = { does = "deck.Deck.find_items", on = on(), given = given_noted, part = part, result = result } --: is(call, Deck_find_items)
				return call
			end, 1)(told)
		end,
			list_due = call_observer.wrap_async_function(own_list_due, call_observer.create_list_wrapper(kinds.Card(watcher)), watcher.began, function(result)
				local call = { does = "deck.Deck.list_due", on = on(), result = result } --: is(call, Deck_list_due)
				return call
			end),
			add_flashcard = own_add_flashcard and function(given, told)
			local given_noted = kinds.NewCard(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_flashcard(kinds.NewCard(watcher).unwrap(given), own_told) end, kinds.Card(watcher), watcher.began, function(result)
				local call = { does = "deck.Deck.add_flashcard", on = on(), given = given_noted, result = result } --: is(call, Deck_add_flashcard)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, deck.Deck)
		kept[1] = wrapped
		Deck_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Deck(value)
	--: is(value, deck.Deck)
	--: returns(String)
	return call_observer.format_record("Deck", call_observer.format_field("name", call_observer.quote_text(value.name)))
end
function walks.Deck(value, visitor)
	--: is(value, deck.Deck)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Deck
	if take then take(value) end
end

function M.Card(value, watcher)
	--: is(value, deck.Card)
	--: is(watcher, Watcher)
	--: returns(deck.Card)
	return kinds.Card(watcher).wrap(value)
end

function M.Deck(value, watcher)
	--: is(value, deck.Deck)
	--: is(watcher, Watcher)
	--: returns(deck.Deck)
	return kinds.Deck(watcher).wrap(value)
end

function M.whole_Card(value)
	--: is(value, Card)
	--: returns(Optional(deck.Card))
	return Card_whole[value]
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
		notebook_observer.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.Note.read" then
		notebook_observer.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.Note.list_links_here" then
		notebook_observer.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.ToNote.open" then
		notebook_observer.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.Changed.undo" then
		notebook_observer.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.Notebook.find_one" then
		notebook_observer.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.Notebook.find_items" then
		notebook_observer.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.Notebook.change" then
		notebook_observer.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.Notebook.foresee" then
		notebook_observer.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.Notebook.write_down" then
		notebook_observer.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.Notebook.note_of_day" then
		notebook_observer.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.Notebook.add_file" then
		notebook_observer.visit(call, notebook_visitor(visitor))
	elseif call.does == "notebook.Notebook.subscribe_to_changes" then
		notebook_observer.visit(call, notebook_visitor(visitor))
	elseif call.does == "deck.Card.grade" then
		walks.Card(call.on, visitor)
		call_observer.walk_result(walks.Card)(call.result, visitor)
	elseif call.does == "deck.Card.change" then
		walks.Card(call.on, visitor)
		call_observer.walk_result(walks.Card)(call.result, visitor)
	elseif call.does == "deck.Card.remove" then
		walks.Card(call.on, visitor)
	elseif call.does == "deck.Card.read_note" then
		walks.Card(call.on, visitor)
		call_observer.walk_result(walk_notebook_Page)(call.result, visitor)
	elseif call.does == "deck.Deck.find_items" then
		walks.Deck(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list_page(walks.Card))(call.result, visitor)
	elseif call.does == "deck.Deck.list_due" then
		walks.Deck(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Card))(call.result, visitor)
	else
		walks.Deck(call.on, visitor)
		call_observer.walk_result(walks.Card)(call.result, visitor)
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
		return notebook_observer.to_text(call)
	elseif call.does == "notebook.Note.read" then
		return notebook_observer.to_text(call)
	elseif call.does == "notebook.Note.list_links_here" then
		return notebook_observer.to_text(call)
	elseif call.does == "notebook.ToNote.open" then
		return notebook_observer.to_text(call)
	elseif call.does == "notebook.Changed.undo" then
		return notebook_observer.to_text(call)
	elseif call.does == "notebook.Notebook.find_one" then
		return notebook_observer.to_text(call)
	elseif call.does == "notebook.Notebook.find_items" then
		return notebook_observer.to_text(call)
	elseif call.does == "notebook.Notebook.change" then
		return notebook_observer.to_text(call)
	elseif call.does == "notebook.Notebook.foresee" then
		return notebook_observer.to_text(call)
	elseif call.does == "notebook.Notebook.write_down" then
		return notebook_observer.to_text(call)
	elseif call.does == "notebook.Notebook.note_of_day" then
		return notebook_observer.to_text(call)
	elseif call.does == "notebook.Notebook.add_file" then
		return notebook_observer.to_text(call)
	elseif call.does == "notebook.Notebook.subscribe_to_changes" then
		return notebook_observer.to_text(call)
	elseif call.does == "deck.Card.grade" then
		return texts.Card(call.on) .. ": grade(" .. texts.Grade(call.given) .. ")" .. call_observer.create_result_formatter(texts.Card)(call.result)
	elseif call.does == "deck.Card.change" then
		return texts.Card(call.on) .. ": change(" .. texts.NewText(call.given) .. ")" .. call_observer.create_result_formatter(texts.Card)(call.result)
	elseif call.does == "deck.Card.remove" then
		return texts.Card(call.on) .. ": remove()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "deck.Card.read_note" then
		return texts.Card(call.on) .. ": read_note()" .. call_observer.create_result_formatter(notebook_observer.texts.Page)(call.result)
	elseif call.does == "deck.Deck.find_items" then
		return texts.Deck(call.on) .. ": find_items(" .. call_observer.create_list_formatter(property_observer.texts.Condition)(call.given) .. ", part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.Card))(call.result)
	elseif call.does == "deck.Deck.list_due" then
		return texts.Deck(call.on) .. ": list_due()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Card))(call.result)
	else
		return texts.Deck(call.on) .. ": add_flashcard(" .. texts.NewCard(call.given) .. ")" .. call_observer.create_result_formatter(texts.Card)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
