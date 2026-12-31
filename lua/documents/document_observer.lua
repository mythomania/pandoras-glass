-- From lua/documents/document.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local document = require("documents.document")
local results = require("results")
local call_observer = require("call_observer")

--: Place = OneOf("Cited.key", "Cited.prefix", "Cited.suffix", "Code.text", "Comment.author_name", "Comment.text", "Deletion.by", "Document.author_names", "Document.content", "Document.read_picture", "Document.title", "Embedded.address", "Formula.source", "Group.group_role", "Heading.text", "Insertion.by", "Link.address", "Link.title", "New.title", "NewText.text", "Original.content", "Paragraph.text", "Picture.address", "Picture.title", "Substituted.placeholder", "Tag.name", "Unknown.description", "UnknownMark.description", "Writer.write")
--: Link = { discriminator = "link", from_byte = Number, to_byte = Number, address = call_observer.ObservedContent, title = Optional(call_observer.ObservedContent) }
--: Picture = { discriminator = "picture", from_byte = Number, to_byte = Number, address = call_observer.ObservedContent, title = Optional(call_observer.ObservedContent), html_width = Optional(String), html_height = Optional(String) }
--: Formula = { discriminator = "formula", from_byte = Number, to_byte = Number, notation = document.Notation, source = call_observer.ObservedContent, is_display = Boolean }
--: Note = { discriminator = "note", from_byte = Number, to_byte = Number, blocks = List(Block) }
--: Cited = { key = call_observer.ObservedContent, prefix = call_observer.ObservedContent, suffix = call_observer.ObservedContent }
--: Citation = { discriminator = "citation", from_byte = Number, to_byte = Number, cited = List(Cited) }
--: Insertion = { discriminator = "insertion", from_byte = Number, to_byte = Number, by = Optional(call_observer.ObservedContent), at_unix_seconds = Optional(Number) }
--: Deletion = { discriminator = "deletion", from_byte = Number, to_byte = Number, by = Optional(call_observer.ObservedContent), at_unix_seconds = Optional(Number) }
--: Comment = { discriminator = "comment", from_byte = Number, to_byte = Number, author_name = Optional(call_observer.ObservedContent), text = call_observer.ObservedContent }
--: Tag = { discriminator = "tag", from_byte = Number, to_byte = Number, name = call_observer.ObservedContent }
--: Embedded = { discriminator = "embedded", from_byte = Number, to_byte = Number, address = call_observer.ObservedContent }
--: Substituted = { discriminator = "substituted", from_byte = Number, to_byte = Number, placeholder = call_observer.ObservedContent }
--: UnknownMark = { discriminator = "unknown", from_byte = Number, to_byte = Number, description = call_observer.ObservedContent }
--: Mark = OneOf(document.Look, document.InlineCode, Link, Picture, Formula, Note, Citation, Insertion, Deletion, Comment, Tag, Embedded, Substituted, UnknownMark)
--: Paragraph = { discriminator = "paragraph", text = call_observer.ObservedContent, marks = List(Mark) }
--: Heading = { discriminator = "heading", text = call_observer.ObservedContent, marks = List(Mark), level = Number, name = Optional(String) }
--: Code = { discriminator = "code", text = call_observer.ObservedContent, marks = List(Mark), language = Optional(String) }
--: TextBlock = OneOf(Paragraph, Heading, Code)
--: Item = { blocks = List(Block), is_checked = Optional(Boolean) }
--: ListBlock = { discriminator = "list", items = List(Item), is_numbered = Boolean, first_number = Number }
--: Quote = { discriminator = "quote", blocks = List(Block) }
--: Group = { discriminator = "group", group_role = call_observer.ObservedContent, blocks = List(Block) }
--: Cell = { blocks = List(Block), is_heading = Boolean, align = Optional(String), columns = Number, rows = Number }
--: TableBlock = { discriminator = "table", rows = List(List(Cell)) }
--: Unknown = { discriminator = "unknown", description = call_observer.ObservedContent }
--: Block = OneOf(Paragraph, Heading, Code, ListBlock, Quote, Group, TableBlock, document.Line, Unknown)
--: Passage = { block = TextBlock, from_byte = Number, to_byte = Number }
--: Lead = { link = Link, block = TextBlock }
--: NewText = { discriminator = "new text", block = TextBlock, from_byte = Number, to_byte = Number, text = call_observer.ObservedContent }
--: Marking = { discriminator = "marking", block = TextBlock, mark = Mark }
--: Unmarking = { discriminator = "unmarking", block = TextBlock, mark = Mark }
--: Removal = { discriminator = "removal", block = Block }
--: Addition = { discriminator = "addition", after = Optional(Block), blocks = List(Block) }
--: Acceptance = { discriminator = "acceptance", block = TextBlock, mark = Mark }
--: Rejection = { discriminator = "rejection", block = TextBlock, mark = Mark }
--: Change = OneOf(NewText, Marking, Unmarking, Removal, Addition, Acceptance, Rejection)
--: Suggestion = { by = String, at_unix_seconds = Optional(Number), texts = List(NewText) }
--: Document = { format = document.Format, content = call_observer.ObservedContent, title = Optional(call_observer.ObservedContent), author_names = List(call_observer.ObservedContent), blocks = List(Block), change = Optional(Function({ List(document.Change), results.ResultCallback(results.WithDataLosses(document.Document)) }, { results.Operation })), suggest = Optional(Function({ document.Suggestion, results.ResultCallback(results.WithDataLosses(document.Document)) }, { results.Operation })), read_picture = Optional(Function({ document.Picture, results.ResultCallback(results.Content(String)) }, { results.Operation })), find_in_source = Optional(Function({ document.Passage, results.ResultCallback(document.Span) }, { results.Operation })), link_targets = Optional(List(Lead)) }
--: Original = { content = call_observer.ObservedContent, format = document.Format }
--: New = { format = document.Format, title = Optional(call_observer.ObservedContent), blocks = List(Block) }
--: Document_change = { does = "document.Document.change", on = Document, given = List(Change), result = Optional(results.Result(call_observer.ObservedWithDataLosses(Document))) }
--: Document_suggest = { does = "document.Document.suggest", on = Document, given = Suggestion, result = Optional(results.Result(call_observer.ObservedWithDataLosses(Document))) }
--: Document_read_picture = { does = "document.Document.read_picture", on = Document, given = Picture, result = Optional(results.Result(call_observer.ObservedContent)) }
--: Document_find_in_source = { does = "document.Document.find_in_source", on = Document, given = Passage, result = Optional(results.Result(document.Span)) }
--: DocumentReader_read = { does = "document.DocumentReader.read", on = document.DocumentReader, given = Original, result = Optional(results.Result(call_observer.ObservedWithDataLosses(Document))) }
--: Writer_write = { does = "document.Writer.write", on = document.Writer, given = New, result = Optional(results.Result(call_observer.ObservedWithDataLosses(call_observer.ObservedContent))) }
--: Call = OneOf(Document_change, Document_suggest, Document_read_picture, Document_find_in_source, DocumentReader_read, Writer_write)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Document = Optional(Function({ Document }, {})), DocumentReader = Optional(Function({ document.DocumentReader }, {})), Writer = Optional(Function({ document.Writer }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Document_originals = weak_map() --: is(Document_originals, Map(document.Document, document.Document))
local DocumentReader_originals = weak_map() --: is(DocumentReader_originals, Map(document.DocumentReader, document.DocumentReader))
local Writer_originals = weak_map() --: is(Writer_originals, Map(document.Writer, document.Writer))
local Document_whole = weak_map() --: is(Document_whole, Map(Document, document.Document))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Format(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(document.Format, document.Format))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Format(value)
	--: is(value, document.Format)
	--: returns(String)
	return call_observer.format_record("Format", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("file_extension", call_observer.quote_text(value.file_extension)))
end

function kinds.LookOf(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(document.LookOf, document.LookOf))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.LookOf(value)
	--: is(value, document.LookOf)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Notation(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(document.Notation, document.Notation))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Notation(value)
	--: is(value, document.Notation)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Look(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(document.Look, document.Look))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Look(value)
	--: is(value, document.Look)
	--: returns(String)
	return call_observer.format_record("Look", call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("text_style", texts.LookOf(value.text_style)))
end

function kinds.InlineCode(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(document.InlineCode, document.InlineCode))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.InlineCode(value)
	--: is(value, document.InlineCode)
	--: returns(String)
	return call_observer.format_record("InlineCode", call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)))
end

function kinds.Link(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Link, Link))
	local function create_observed_value(value)
		--: is(value, document.Link)
		--: returns(Link)
		local own = { discriminator = "link", from_byte = value.from_byte, to_byte = value.to_byte, address = call_observer.create_content_wrapper(keeps(watcher, "Link.address")).create_observed_value(value.address), title = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "Link.title"))).create_observed_value(value.title) } --: is(own, Link)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Link(value)
	--: is(value, Link)
	--: returns(String)
	return call_observer.format_record("Link", call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("address", call_observer.text_from_content(value.address)) .. call_observer.format_field("title", call_observer.create_optional_formatter(call_observer.text_from_content)(value.title)))
end

function kinds.Picture(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Picture, Picture))
	local function create_observed_value(value)
		--: is(value, document.Picture)
		--: returns(Picture)
		local own = { discriminator = "picture", from_byte = value.from_byte, to_byte = value.to_byte, address = call_observer.create_content_wrapper(keeps(watcher, "Picture.address")).create_observed_value(value.address), title = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "Picture.title"))).create_observed_value(value.title), html_width = value.html_width, html_height = value.html_height } --: is(own, Picture)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Picture(value)
	--: is(value, Picture)
	--: returns(String)
	return call_observer.format_record("Picture", call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("address", call_observer.text_from_content(value.address)) .. call_observer.format_field("title", call_observer.create_optional_formatter(call_observer.text_from_content)(value.title)) .. call_observer.format_field("html_width", call_observer.create_optional_formatter(call_observer.quote_text)(value.html_width)) .. call_observer.format_field("html_height", call_observer.create_optional_formatter(call_observer.quote_text)(value.html_height)))
end

function kinds.Formula(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Formula, Formula))
	local function create_observed_value(value)
		--: is(value, document.Formula)
		--: returns(Formula)
		local own = { discriminator = "formula", from_byte = value.from_byte, to_byte = value.to_byte, notation = value.notation, source = call_observer.create_content_wrapper(keeps(watcher, "Formula.source")).create_observed_value(value.source), is_display = value.is_display } --: is(own, Formula)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Formula(value)
	--: is(value, Formula)
	--: returns(String)
	return call_observer.format_record("Formula", call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("notation", texts.Notation(value.notation)) .. call_observer.format_field("source", call_observer.text_from_content(value.source)) .. call_observer.format_field("is_display", call_observer.text_from_boolean(value.is_display)))
end

function kinds.Note(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Note, Note))
	local function create_observed_value(value)
		--: is(value, document.Note)
		--: returns(Note)
		local own = { discriminator = "note", from_byte = value.from_byte, to_byte = value.to_byte, blocks = call_observer.create_list_wrapper(kinds.Block(watcher)).create_observed_value(value.blocks) } --: is(own, Note)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Note(value)
	--: is(value, Note)
	--: returns(String)
	return call_observer.format_record("Note", call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("blocks", call_observer.create_list_formatter(texts.Block)(value.blocks)))
end

function kinds.Cited(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Cited, Cited))
	local function create_observed_value(value)
		--: is(value, document.Cited)
		--: returns(Cited)
		local own = { key = call_observer.create_content_wrapper(keeps(watcher, "Cited.key")).create_observed_value(value.key), prefix = call_observer.create_content_wrapper(keeps(watcher, "Cited.prefix")).create_observed_value(value.prefix), suffix = call_observer.create_content_wrapper(keeps(watcher, "Cited.suffix")).create_observed_value(value.suffix) } --: is(own, Cited)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Cited(value)
	--: is(value, Cited)
	--: returns(String)
	return call_observer.format_record("Cited", call_observer.format_field("key", call_observer.text_from_content(value.key)) .. call_observer.format_field("prefix", call_observer.text_from_content(value.prefix)) .. call_observer.format_field("suffix", call_observer.text_from_content(value.suffix)))
end

function kinds.Citation(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Citation, Citation))
	local function create_observed_value(value)
		--: is(value, document.Citation)
		--: returns(Citation)
		local own = { discriminator = "citation", from_byte = value.from_byte, to_byte = value.to_byte, cited = call_observer.create_list_wrapper(kinds.Cited(watcher)).create_observed_value(value.cited) } --: is(own, Citation)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Citation(value)
	--: is(value, Citation)
	--: returns(String)
	return call_observer.format_record("Citation", call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("cited", call_observer.create_list_formatter(texts.Cited)(value.cited)))
end

function kinds.Insertion(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Insertion, Insertion))
	local function create_observed_value(value)
		--: is(value, document.Insertion)
		--: returns(Insertion)
		local own = { discriminator = "insertion", from_byte = value.from_byte, to_byte = value.to_byte, by = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "Insertion.by"))).create_observed_value(value.by), at_unix_seconds = value.at_unix_seconds } --: is(own, Insertion)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Insertion(value)
	--: is(value, Insertion)
	--: returns(String)
	return call_observer.format_record("Insertion", call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("by", call_observer.create_optional_formatter(call_observer.text_from_content)(value.by)) .. call_observer.format_field("at_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.at_unix_seconds)))
end

function kinds.Deletion(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Deletion, Deletion))
	local function create_observed_value(value)
		--: is(value, document.Deletion)
		--: returns(Deletion)
		local own = { discriminator = "deletion", from_byte = value.from_byte, to_byte = value.to_byte, by = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "Deletion.by"))).create_observed_value(value.by), at_unix_seconds = value.at_unix_seconds } --: is(own, Deletion)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Deletion(value)
	--: is(value, Deletion)
	--: returns(String)
	return call_observer.format_record("Deletion", call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("by", call_observer.create_optional_formatter(call_observer.text_from_content)(value.by)) .. call_observer.format_field("at_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.at_unix_seconds)))
end

function kinds.Comment(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Comment, Comment))
	local function create_observed_value(value)
		--: is(value, document.Comment)
		--: returns(Comment)
		local own = { discriminator = "comment", from_byte = value.from_byte, to_byte = value.to_byte, author_name = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "Comment.author_name"))).create_observed_value(value.author_name), text = call_observer.create_content_wrapper(keeps(watcher, "Comment.text")).create_observed_value(value.text) } --: is(own, Comment)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Comment(value)
	--: is(value, Comment)
	--: returns(String)
	return call_observer.format_record("Comment", call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("author_name", call_observer.create_optional_formatter(call_observer.text_from_content)(value.author_name)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)))
end

function kinds.Tag(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Tag, Tag))
	local function create_observed_value(value)
		--: is(value, document.Tag)
		--: returns(Tag)
		local own = { discriminator = "tag", from_byte = value.from_byte, to_byte = value.to_byte, name = call_observer.create_content_wrapper(keeps(watcher, "Tag.name")).create_observed_value(value.name) } --: is(own, Tag)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Tag(value)
	--: is(value, Tag)
	--: returns(String)
	return call_observer.format_record("Tag", call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("name", call_observer.text_from_content(value.name)))
end

function kinds.Embedded(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Embedded, Embedded))
	local function create_observed_value(value)
		--: is(value, document.Embedded)
		--: returns(Embedded)
		local own = { discriminator = "embedded", from_byte = value.from_byte, to_byte = value.to_byte, address = call_observer.create_content_wrapper(keeps(watcher, "Embedded.address")).create_observed_value(value.address) } --: is(own, Embedded)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Embedded(value)
	--: is(value, Embedded)
	--: returns(String)
	return call_observer.format_record("Embedded", call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("address", call_observer.text_from_content(value.address)))
end

function kinds.Substituted(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Substituted, Substituted))
	local function create_observed_value(value)
		--: is(value, document.Substituted)
		--: returns(Substituted)
		local own = { discriminator = "substituted", from_byte = value.from_byte, to_byte = value.to_byte, placeholder = call_observer.create_content_wrapper(keeps(watcher, "Substituted.placeholder")).create_observed_value(value.placeholder) } --: is(own, Substituted)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Substituted(value)
	--: is(value, Substituted)
	--: returns(String)
	return call_observer.format_record("Substituted", call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("placeholder", call_observer.text_from_content(value.placeholder)))
end

function kinds.UnknownMark(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.UnknownMark, UnknownMark))
	local function create_observed_value(value)
		--: is(value, document.UnknownMark)
		--: returns(UnknownMark)
		local own = { discriminator = "unknown", from_byte = value.from_byte, to_byte = value.to_byte, description = call_observer.create_content_wrapper(keeps(watcher, "UnknownMark.description")).create_observed_value(value.description) } --: is(own, UnknownMark)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.UnknownMark(value)
	--: is(value, UnknownMark)
	--: returns(String)
	return call_observer.format_record("UnknownMark", call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("description", call_observer.text_from_content(value.description)))
end

function kinds.Mark(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Mark, Mark))
	local function create_observed_value(value)
		--: is(value, document.Mark)
		--: returns(Mark)
		if value.discriminator == "look" then return kinds.Look(watcher).create_observed_value(value)
		elseif value.discriminator == "code" then return kinds.InlineCode(watcher).create_observed_value(value)
		elseif value.discriminator == "link" then return kinds.Link(watcher).create_observed_value(value)
		elseif value.discriminator == "picture" then return kinds.Picture(watcher).create_observed_value(value)
		elseif value.discriminator == "formula" then return kinds.Formula(watcher).create_observed_value(value)
		elseif value.discriminator == "note" then return kinds.Note(watcher).create_observed_value(value)
		elseif value.discriminator == "citation" then return kinds.Citation(watcher).create_observed_value(value)
		elseif value.discriminator == "insertion" then return kinds.Insertion(watcher).create_observed_value(value)
		elseif value.discriminator == "deletion" then return kinds.Deletion(watcher).create_observed_value(value)
		elseif value.discriminator == "comment" then return kinds.Comment(watcher).create_observed_value(value)
		elseif value.discriminator == "tag" then return kinds.Tag(watcher).create_observed_value(value)
		elseif value.discriminator == "embedded" then return kinds.Embedded(watcher).create_observed_value(value)
		elseif value.discriminator == "substituted" then return kinds.Substituted(watcher).create_observed_value(value)
		else return kinds.UnknownMark(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Mark(value)
	--: is(value, Mark)
	--: returns(String)
		if value.discriminator == "look" then return texts.Look(value)
		elseif value.discriminator == "code" then return texts.InlineCode(value)
		elseif value.discriminator == "link" then return texts.Link(value)
		elseif value.discriminator == "picture" then return texts.Picture(value)
		elseif value.discriminator == "formula" then return texts.Formula(value)
		elseif value.discriminator == "note" then return texts.Note(value)
		elseif value.discriminator == "citation" then return texts.Citation(value)
		elseif value.discriminator == "insertion" then return texts.Insertion(value)
		elseif value.discriminator == "deletion" then return texts.Deletion(value)
		elseif value.discriminator == "comment" then return texts.Comment(value)
		elseif value.discriminator == "tag" then return texts.Tag(value)
		elseif value.discriminator == "embedded" then return texts.Embedded(value)
		elseif value.discriminator == "substituted" then return texts.Substituted(value)
		else return texts.UnknownMark(value) end
end

function kinds.Paragraph(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Paragraph, Paragraph))
	local function create_observed_value(value)
		--: is(value, document.Paragraph)
		--: returns(Paragraph)
		local own = { discriminator = "paragraph", text = call_observer.create_content_wrapper(keeps(watcher, "Paragraph.text")).create_observed_value(value.text), marks = call_observer.create_list_wrapper(kinds.Mark(watcher)).create_observed_value(value.marks) } --: is(own, Paragraph)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Paragraph(value)
	--: is(value, Paragraph)
	--: returns(String)
	return call_observer.format_record("Paragraph", call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("marks", call_observer.create_list_formatter(texts.Mark)(value.marks)))
end

function kinds.Heading(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Heading, Heading))
	local function create_observed_value(value)
		--: is(value, document.Heading)
		--: returns(Heading)
		local own = { discriminator = "heading", text = call_observer.create_content_wrapper(keeps(watcher, "Heading.text")).create_observed_value(value.text), marks = call_observer.create_list_wrapper(kinds.Mark(watcher)).create_observed_value(value.marks), level = value.level, name = value.name } --: is(own, Heading)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Heading(value)
	--: is(value, Heading)
	--: returns(String)
	return call_observer.format_record("Heading", call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("marks", call_observer.create_list_formatter(texts.Mark)(value.marks)) .. call_observer.format_field("level", call_observer.text_from_number(value.level)) .. call_observer.format_field("name", call_observer.create_optional_formatter(call_observer.quote_text)(value.name)))
end

function kinds.Code(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Code, Code))
	local function create_observed_value(value)
		--: is(value, document.Code)
		--: returns(Code)
		local own = { discriminator = "code", text = call_observer.create_content_wrapper(keeps(watcher, "Code.text")).create_observed_value(value.text), marks = call_observer.create_list_wrapper(kinds.Mark(watcher)).create_observed_value(value.marks), language = value.language } --: is(own, Code)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Code(value)
	--: is(value, Code)
	--: returns(String)
	return call_observer.format_record("Code", call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("marks", call_observer.create_list_formatter(texts.Mark)(value.marks)) .. call_observer.format_field("language", call_observer.create_optional_formatter(call_observer.quote_text)(value.language)))
end

function kinds.TextBlock(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.TextBlock, TextBlock))
	local function create_observed_value(value)
		--: is(value, document.TextBlock)
		--: returns(TextBlock)
		if value.discriminator == "paragraph" then return kinds.Paragraph(watcher).create_observed_value(value)
		elseif value.discriminator == "heading" then return kinds.Heading(watcher).create_observed_value(value)
		else return kinds.Code(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TextBlock(value)
	--: is(value, TextBlock)
	--: returns(String)
		if value.discriminator == "paragraph" then return texts.Paragraph(value)
		elseif value.discriminator == "heading" then return texts.Heading(value)
		else return texts.Code(value) end
end

function kinds.Item(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Item, Item))
	local function create_observed_value(value)
		--: is(value, document.Item)
		--: returns(Item)
		local own = { blocks = call_observer.create_list_wrapper(kinds.Block(watcher)).create_observed_value(value.blocks), is_checked = value.is_checked } --: is(own, Item)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Item(value)
	--: is(value, Item)
	--: returns(String)
	return call_observer.format_record("Item", call_observer.format_field("blocks", call_observer.create_list_formatter(texts.Block)(value.blocks)) .. call_observer.format_field("is_checked", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_checked)))
end

function kinds.ListBlock(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.ListBlock, ListBlock))
	local function create_observed_value(value)
		--: is(value, document.ListBlock)
		--: returns(ListBlock)
		local own = { discriminator = "list", items = call_observer.create_list_wrapper(kinds.Item(watcher)).create_observed_value(value.items), is_numbered = value.is_numbered, first_number = value.first_number } --: is(own, ListBlock)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.ListBlock(value)
	--: is(value, ListBlock)
	--: returns(String)
	return call_observer.format_record("ListBlock", call_observer.format_field("items", call_observer.create_list_formatter(texts.Item)(value.items)) .. call_observer.format_field("is_numbered", call_observer.text_from_boolean(value.is_numbered)) .. call_observer.format_field("first_number", call_observer.text_from_number(value.first_number)))
end

function kinds.Quote(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Quote, Quote))
	local function create_observed_value(value)
		--: is(value, document.Quote)
		--: returns(Quote)
		local own = { discriminator = "quote", blocks = call_observer.create_list_wrapper(kinds.Block(watcher)).create_observed_value(value.blocks) } --: is(own, Quote)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Quote(value)
	--: is(value, Quote)
	--: returns(String)
	return call_observer.format_record("Quote", call_observer.format_field("blocks", call_observer.create_list_formatter(texts.Block)(value.blocks)))
end

function kinds.Group(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Group, Group))
	local function create_observed_value(value)
		--: is(value, document.Group)
		--: returns(Group)
		local own = { discriminator = "group", group_role = call_observer.create_content_wrapper(keeps(watcher, "Group.group_role")).create_observed_value(value.group_role), blocks = call_observer.create_list_wrapper(kinds.Block(watcher)).create_observed_value(value.blocks) } --: is(own, Group)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Group(value)
	--: is(value, Group)
	--: returns(String)
	return call_observer.format_record("Group", call_observer.format_field("group_role", call_observer.text_from_content(value.group_role)) .. call_observer.format_field("blocks", call_observer.create_list_formatter(texts.Block)(value.blocks)))
end

function kinds.Cell(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Cell, Cell))
	local function create_observed_value(value)
		--: is(value, document.Cell)
		--: returns(Cell)
		local own = { blocks = call_observer.create_list_wrapper(kinds.Block(watcher)).create_observed_value(value.blocks), is_heading = value.is_heading, align = value.align, columns = value.columns, rows = value.rows } --: is(own, Cell)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Cell(value)
	--: is(value, Cell)
	--: returns(String)
	return call_observer.format_record("Cell", call_observer.format_field("blocks", call_observer.create_list_formatter(texts.Block)(value.blocks)) .. call_observer.format_field("is_heading", call_observer.text_from_boolean(value.is_heading)) .. call_observer.format_field("align", call_observer.create_optional_formatter(call_observer.quote_text)(value.align)) .. call_observer.format_field("columns", call_observer.text_from_number(value.columns)) .. call_observer.format_field("rows", call_observer.text_from_number(value.rows)))
end

function kinds.TableBlock(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.TableBlock, TableBlock))
	local function create_observed_value(value)
		--: is(value, document.TableBlock)
		--: returns(TableBlock)
		local own = { discriminator = "table", rows = call_observer.create_list_wrapper(call_observer.create_list_wrapper(kinds.Cell(watcher))).create_observed_value(value.rows) } --: is(own, TableBlock)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TableBlock(value)
	--: is(value, TableBlock)
	--: returns(String)
	return call_observer.format_record("TableBlock", call_observer.format_field("rows", call_observer.create_list_formatter(call_observer.create_list_formatter(texts.Cell))(value.rows)))
end

function kinds.Line(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(document.Line, document.Line))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Line(_)
	--: is(_, document.Line)
	--: returns(String)
	return "Line"
end

function kinds.Unknown(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Unknown, Unknown))
	local function create_observed_value(value)
		--: is(value, document.Unknown)
		--: returns(Unknown)
		local own = { discriminator = "unknown", description = call_observer.create_content_wrapper(keeps(watcher, "Unknown.description")).create_observed_value(value.description) } --: is(own, Unknown)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Unknown(value)
	--: is(value, Unknown)
	--: returns(String)
	return call_observer.format_record("Unknown", call_observer.format_field("description", call_observer.text_from_content(value.description)))
end

function kinds.Block(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Block, Block))
	local function create_observed_value(value)
		--: is(value, document.Block)
		--: returns(Block)
		if value.discriminator == "paragraph" then return kinds.Paragraph(watcher).create_observed_value(value)
		elseif value.discriminator == "heading" then return kinds.Heading(watcher).create_observed_value(value)
		elseif value.discriminator == "code" then return kinds.Code(watcher).create_observed_value(value)
		elseif value.discriminator == "list" then return kinds.ListBlock(watcher).create_observed_value(value)
		elseif value.discriminator == "quote" then return kinds.Quote(watcher).create_observed_value(value)
		elseif value.discriminator == "group" then return kinds.Group(watcher).create_observed_value(value)
		elseif value.discriminator == "table" then return kinds.TableBlock(watcher).create_observed_value(value)
		elseif value.discriminator == "line" then return kinds.Line(watcher).create_observed_value(value)
		else return kinds.Unknown(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Block(value)
	--: is(value, Block)
	--: returns(String)
		if value.discriminator == "paragraph" then return texts.Paragraph(value)
		elseif value.discriminator == "heading" then return texts.Heading(value)
		elseif value.discriminator == "code" then return texts.Code(value)
		elseif value.discriminator == "list" then return texts.ListBlock(value)
		elseif value.discriminator == "quote" then return texts.Quote(value)
		elseif value.discriminator == "group" then return texts.Group(value)
		elseif value.discriminator == "table" then return texts.TableBlock(value)
		elseif value.discriminator == "line" then return texts.Line(value)
		else return texts.Unknown(value) end
end

function kinds.Passage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Passage, Passage))
	local function create_observed_value(value)
		--: is(value, document.Passage)
		--: returns(Passage)
		local own = { block = kinds.TextBlock(watcher).create_observed_value(value.block), from_byte = value.from_byte, to_byte = value.to_byte } --: is(own, Passage)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Passage(value)
	--: is(value, Passage)
	--: returns(String)
	return call_observer.format_record("Passage", call_observer.format_field("block", texts.TextBlock(value.block)) .. call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)))
end

function kinds.Span(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(document.Span, document.Span))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Span(value)
	--: is(value, document.Span)
	--: returns(String)
	return call_observer.format_record("Span", call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)))
end

function kinds.Lead(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Lead, Lead))
	local function create_observed_value(value)
		--: is(value, document.Lead)
		--: returns(Lead)
		local own = { link = kinds.Link(watcher).create_observed_value(value.link), block = kinds.TextBlock(watcher).create_observed_value(value.block) } --: is(own, Lead)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Lead(value)
	--: is(value, Lead)
	--: returns(String)
	return call_observer.format_record("Lead", call_observer.format_field("link", texts.Link(value.link)) .. call_observer.format_field("block", texts.TextBlock(value.block)))
end

function kinds.NewText(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.NewText, NewText))
	local function create_observed_value(value)
		--: is(value, document.NewText)
		--: returns(NewText)
		local own = { discriminator = "new text", block = kinds.TextBlock(watcher).create_observed_value(value.block), from_byte = value.from_byte, to_byte = value.to_byte, text = call_observer.create_content_wrapper(keeps(watcher, "NewText.text")).create_observed_value(value.text) } --: is(own, NewText)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.NewText(value)
	--: is(value, NewText)
	--: returns(String)
	return call_observer.format_record("NewText", call_observer.format_field("block", texts.TextBlock(value.block)) .. call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)))
end

function kinds.Marking(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Marking, Marking))
	local function create_observed_value(value)
		--: is(value, document.Marking)
		--: returns(Marking)
		local own = { discriminator = "marking", block = kinds.TextBlock(watcher).create_observed_value(value.block), mark = kinds.Mark(watcher).create_observed_value(value.mark) } --: is(own, Marking)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Marking(value)
	--: is(value, Marking)
	--: returns(String)
	return call_observer.format_record("Marking", call_observer.format_field("block", texts.TextBlock(value.block)) .. call_observer.format_field("mark", texts.Mark(value.mark)))
end

function kinds.Unmarking(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Unmarking, Unmarking))
	local function create_observed_value(value)
		--: is(value, document.Unmarking)
		--: returns(Unmarking)
		local own = { discriminator = "unmarking", block = kinds.TextBlock(watcher).create_observed_value(value.block), mark = kinds.Mark(watcher).create_observed_value(value.mark) } --: is(own, Unmarking)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Unmarking(value)
	--: is(value, Unmarking)
	--: returns(String)
	return call_observer.format_record("Unmarking", call_observer.format_field("block", texts.TextBlock(value.block)) .. call_observer.format_field("mark", texts.Mark(value.mark)))
end

function kinds.Removal(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Removal, Removal))
	local function create_observed_value(value)
		--: is(value, document.Removal)
		--: returns(Removal)
		local own = { discriminator = "removal", block = kinds.Block(watcher).create_observed_value(value.block) } --: is(own, Removal)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Removal(value)
	--: is(value, Removal)
	--: returns(String)
	return call_observer.format_record("Removal", call_observer.format_field("block", texts.Block(value.block)))
end

function kinds.Addition(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Addition, Addition))
	local function create_observed_value(value)
		--: is(value, document.Addition)
		--: returns(Addition)
		local own = { discriminator = "addition", after = call_observer.create_optional_wrapper(kinds.Block(watcher)).create_observed_value(value.after), blocks = call_observer.create_list_wrapper(kinds.Block(watcher)).create_observed_value(value.blocks) } --: is(own, Addition)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Addition(value)
	--: is(value, Addition)
	--: returns(String)
	return call_observer.format_record("Addition", call_observer.format_field("after", call_observer.create_optional_formatter(texts.Block)(value.after)) .. call_observer.format_field("blocks", call_observer.create_list_formatter(texts.Block)(value.blocks)))
end

function kinds.Acceptance(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Acceptance, Acceptance))
	local function create_observed_value(value)
		--: is(value, document.Acceptance)
		--: returns(Acceptance)
		local own = { discriminator = "acceptance", block = kinds.TextBlock(watcher).create_observed_value(value.block), mark = kinds.Mark(watcher).create_observed_value(value.mark) } --: is(own, Acceptance)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Acceptance(value)
	--: is(value, Acceptance)
	--: returns(String)
	return call_observer.format_record("Acceptance", call_observer.format_field("block", texts.TextBlock(value.block)) .. call_observer.format_field("mark", texts.Mark(value.mark)))
end

function kinds.Rejection(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Rejection, Rejection))
	local function create_observed_value(value)
		--: is(value, document.Rejection)
		--: returns(Rejection)
		local own = { discriminator = "rejection", block = kinds.TextBlock(watcher).create_observed_value(value.block), mark = kinds.Mark(watcher).create_observed_value(value.mark) } --: is(own, Rejection)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Rejection(value)
	--: is(value, Rejection)
	--: returns(String)
	return call_observer.format_record("Rejection", call_observer.format_field("block", texts.TextBlock(value.block)) .. call_observer.format_field("mark", texts.Mark(value.mark)))
end

function kinds.Change(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Change, Change))
	local function create_observed_value(value)
		--: is(value, document.Change)
		--: returns(Change)
		if value.discriminator == "new text" then return kinds.NewText(watcher).create_observed_value(value)
		elseif value.discriminator == "marking" then return kinds.Marking(watcher).create_observed_value(value)
		elseif value.discriminator == "unmarking" then return kinds.Unmarking(watcher).create_observed_value(value)
		elseif value.discriminator == "removal" then return kinds.Removal(watcher).create_observed_value(value)
		elseif value.discriminator == "addition" then return kinds.Addition(watcher).create_observed_value(value)
		elseif value.discriminator == "acceptance" then return kinds.Acceptance(watcher).create_observed_value(value)
		else return kinds.Rejection(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Change(value)
	--: is(value, Change)
	--: returns(String)
		if value.discriminator == "new text" then return texts.NewText(value)
		elseif value.discriminator == "marking" then return texts.Marking(value)
		elseif value.discriminator == "unmarking" then return texts.Unmarking(value)
		elseif value.discriminator == "removal" then return texts.Removal(value)
		elseif value.discriminator == "addition" then return texts.Addition(value)
		elseif value.discriminator == "acceptance" then return texts.Acceptance(value)
		else return texts.Rejection(value) end
end

function kinds.Suggestion(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Suggestion, Suggestion))
	local function create_observed_value(value)
		--: is(value, document.Suggestion)
		--: returns(Suggestion)
		local own = { by = value.by, at_unix_seconds = value.at_unix_seconds, texts = call_observer.create_list_wrapper(kinds.NewText(watcher)).create_observed_value(value.texts) } --: is(own, Suggestion)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Suggestion(value)
	--: is(value, Suggestion)
	--: returns(String)
	return call_observer.format_record("Suggestion", call_observer.format_field("by", call_observer.quote_text(value.by)) .. call_observer.format_field("at_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.at_unix_seconds)) .. call_observer.format_field("texts", call_observer.create_list_formatter(texts.NewText)(value.texts)))
end

function kinds.Document(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Document, Document))
	local function create_observed_value(value)
		--: is(value, document.Document)
		--: returns(Document)
		local own = { format = value.format, content = call_observer.create_content_wrapper(keeps(watcher, "Document.content")).create_observed_value(value.content), title = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "Document.title"))).create_observed_value(value.title), author_names = call_observer.create_list_wrapper(call_observer.create_content_wrapper(keeps(watcher, "Document.author_names"))).create_observed_value(value.author_names), blocks = call_observer.create_list_wrapper(kinds.Block(watcher)).create_observed_value(value.blocks), change = value.change, suggest = value.suggest, read_picture = value.read_picture, find_in_source = value.find_in_source, link_targets = call_observer.create_optional_wrapper(call_observer.create_list_wrapper(kinds.Lead(watcher))).create_observed_value(value.link_targets) } --: is(own, Document)
		if keeps(watcher, "Cited.key") and keeps(watcher, "Cited.prefix") and keeps(watcher, "Cited.suffix") and keeps(watcher, "Code.text") and keeps(watcher, "Comment.author_name") and keeps(watcher, "Comment.text") and keeps(watcher, "Deletion.by") and keeps(watcher, "Document.author_names") and keeps(watcher, "Document.content") and keeps(watcher, "Document.title") and keeps(watcher, "Embedded.address") and keeps(watcher, "Formula.source") and keeps(watcher, "Group.group_role") and keeps(watcher, "Heading.text") and keeps(watcher, "Insertion.by") and keeps(watcher, "Link.address") and keeps(watcher, "Link.title") and keeps(watcher, "Paragraph.text") and keeps(watcher, "Picture.address") and keeps(watcher, "Picture.title") and keeps(watcher, "Substituted.placeholder") and keeps(watcher, "Tag.name") and keeps(watcher, "Unknown.description") and keeps(watcher, "UnknownMark.description") then Document_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, document.Document)
		--: returns(document.Document)
		return Document_originals[value] or value
	end
	local function wrap(value)
		--: is(value, document.Document)
		--: returns(document.Document)
		local own_change = value.change
		local own_suggest = value.suggest
		local own_read_picture = value.read_picture
		local own_find_in_source = value.find_in_source
		local kept = {} --: is(kept, List(document.Document))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			format = value.format,
			content = value.content,
			title = value.title,
			author_names = value.author_names,
			blocks = value.blocks,
			change = own_change and function(given, told)
			local given_noted = call_observer.create_list_wrapper(kinds.Change(watcher)).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_change(call_observer.create_list_wrapper(kinds.Change(watcher)).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(kinds.Document(watcher)), watcher.began, function(result)
				local call = { does = "document.Document.change", on = on(), given = given_noted, result = result } --: is(call, Document_change)
				return call
			end)(told)
		end or nil,
			suggest = own_suggest and function(given, told)
			local given_noted = kinds.Suggestion(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_suggest(kinds.Suggestion(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(kinds.Document(watcher)), watcher.began, function(result)
				local call = { does = "document.Document.suggest", on = on(), given = given_noted, result = result } --: is(call, Document_suggest)
				return call
			end)(told)
		end or nil,
			read_picture = own_read_picture and function(given, told)
			local given_noted = kinds.Picture(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_read_picture(kinds.Picture(watcher).unwrap(given), own_told) end, call_observer.create_content_wrapper(keeps(watcher, "Document.read_picture")), watcher.began, function(result)
				local call = { does = "document.Document.read_picture", on = on(), given = given_noted, result = result } --: is(call, Document_read_picture)
				return call
			end)(told)
		end or nil,
			find_in_source = own_find_in_source and function(given, told)
			local given_noted = kinds.Passage(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_in_source(kinds.Passage(watcher).unwrap(given), own_told) end, kinds.Span(watcher), watcher.began, function(result)
				local call = { does = "document.Document.find_in_source", on = on(), given = given_noted, result = result } --: is(call, Document_find_in_source)
				return call
			end)(told)
		end or nil,
			link_targets = value.link_targets,
		} --: is(wrapped, document.Document)
		kept[1] = wrapped
		Document_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Document(value)
	--: is(value, Document)
	--: returns(String)
	return call_observer.format_record("Document", call_observer.format_field("format", texts.Format(value.format)) .. call_observer.format_field("content", call_observer.text_from_content(value.content)) .. call_observer.format_field("title", call_observer.create_optional_formatter(call_observer.text_from_content)(value.title)) .. call_observer.format_field("author_names", call_observer.create_list_formatter(call_observer.text_from_content)(value.author_names)) .. call_observer.format_field("blocks", call_observer.create_list_formatter(texts.Block)(value.blocks)) .. call_observer.format_field("link_targets", call_observer.create_optional_formatter(call_observer.create_list_formatter(texts.Lead))(value.link_targets)))
end
function walks.Document(value, visitor)
	--: is(value, Document)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Document
	if take then take(value) end
end

function kinds.Original(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Original, Original))
	local function create_observed_value(value)
		--: is(value, document.Original)
		--: returns(Original)
		local own = { content = call_observer.create_content_wrapper(keeps(watcher, "Original.content")).create_observed_value(value.content), format = value.format } --: is(own, Original)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Original(value)
	--: is(value, Original)
	--: returns(String)
	return call_observer.format_record("Original", call_observer.format_field("content", call_observer.text_from_content(value.content)) .. call_observer.format_field("format", texts.Format(value.format)))
end

function kinds.DocumentReader(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.DocumentReader, document.DocumentReader))
	local function unwrap(value)
		--: is(value, document.DocumentReader)
		--: returns(document.DocumentReader)
		return DocumentReader_originals[value] or value
	end
	local function wrap(value)
		--: is(value, document.DocumentReader)
		--: returns(document.DocumentReader)
		local own_read = value.read
		local kept = {} --: is(kept, List(document.DocumentReader))
		local function on() return kept[1] or value end
		local wrapped = {
			formats = value.formats,
			read = function(given, told)
			local given_noted = kinds.Original(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_read(kinds.Original(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(kinds.Document(watcher)), watcher.began, function(result)
				local call = { does = "document.DocumentReader.read", on = on(), given = given_noted, result = result } --: is(call, DocumentReader_read)
				return call
			end)(told)
		end,
		} --: is(wrapped, document.DocumentReader)
		kept[1] = wrapped
		DocumentReader_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.DocumentReader(value)
	--: is(value, document.DocumentReader)
	--: returns(String)
	return call_observer.format_record("DocumentReader", call_observer.format_field("formats", call_observer.create_list_formatter(texts.Format)(value.formats)))
end
function walks.DocumentReader(value, visitor)
	--: is(value, document.DocumentReader)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.DocumentReader
	if take then take(value) end
end

function kinds.New(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.New, New))
	local function create_observed_value(value)
		--: is(value, document.New)
		--: returns(New)
		local own = { format = value.format, title = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "New.title"))).create_observed_value(value.title), blocks = call_observer.create_list_wrapper(kinds.Block(watcher)).create_observed_value(value.blocks) } --: is(own, New)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.New(value)
	--: is(value, New)
	--: returns(String)
	return call_observer.format_record("New", call_observer.format_field("format", texts.Format(value.format)) .. call_observer.format_field("title", call_observer.create_optional_formatter(call_observer.text_from_content)(value.title)) .. call_observer.format_field("blocks", call_observer.create_list_formatter(texts.Block)(value.blocks)))
end

function kinds.Writer(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Writer, document.Writer))
	local function unwrap(value)
		--: is(value, document.Writer)
		--: returns(document.Writer)
		return Writer_originals[value] or value
	end
	local function wrap(value)
		--: is(value, document.Writer)
		--: returns(document.Writer)
		local own_write = value.write
		local kept = {} --: is(kept, List(document.Writer))
		local function on() return kept[1] or value end
		local wrapped = {
			formats = value.formats,
			write = function(given, told)
			local given_noted = kinds.New(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_write(kinds.New(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(call_observer.create_content_wrapper(keeps(watcher, "Writer.write"))), watcher.began, function(result)
				local call = { does = "document.Writer.write", on = on(), given = given_noted, result = result } --: is(call, Writer_write)
				return call
			end)(told)
		end,
		} --: is(wrapped, document.Writer)
		kept[1] = wrapped
		Writer_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Writer(value)
	--: is(value, document.Writer)
	--: returns(String)
	return call_observer.format_record("Writer", call_observer.format_field("formats", call_observer.create_list_formatter(texts.Format)(value.formats)))
end
function walks.Writer(value, visitor)
	--: is(value, document.Writer)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Writer
	if take then take(value) end
end

function M.Document(value, watcher)
	--: is(value, document.Document)
	--: is(watcher, Watcher)
	--: returns(document.Document)
	return kinds.Document(watcher).wrap(value)
end

function M.DocumentReader(value, watcher)
	--: is(value, document.DocumentReader)
	--: is(watcher, Watcher)
	--: returns(document.DocumentReader)
	return kinds.DocumentReader(watcher).wrap(value)
end

function M.Writer(value, watcher)
	--: is(value, document.Writer)
	--: is(watcher, Watcher)
	--: returns(document.Writer)
	return kinds.Writer(watcher).wrap(value)
end

function M.whole_Document(value)
	--: is(value, Document)
	--: returns(Optional(document.Document))
	return Document_whole[value]
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "document.Document.change" then
		walks.Document(call.on, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(walks.Document))(call.result, visitor)
	elseif call.does == "document.Document.suggest" then
		walks.Document(call.on, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(walks.Document))(call.result, visitor)
	elseif call.does == "document.Document.read_picture" then
		walks.Document(call.on, visitor)
	elseif call.does == "document.Document.find_in_source" then
		walks.Document(call.on, visitor)
	elseif call.does == "document.DocumentReader.read" then
		walks.DocumentReader(call.on, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(walks.Document))(call.result, visitor)
	else
		walks.Writer(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "document.Document.change" then
		return texts.Document(call.on) .. ": change(" .. call_observer.create_list_formatter(texts.Change)(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(texts.Document))(call.result)
	elseif call.does == "document.Document.suggest" then
		return texts.Document(call.on) .. ": suggest(" .. texts.Suggestion(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(texts.Document))(call.result)
	elseif call.does == "document.Document.read_picture" then
		return texts.Document(call.on) .. ": read_picture(" .. texts.Picture(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_content)(call.result)
	elseif call.does == "document.Document.find_in_source" then
		return texts.Document(call.on) .. ": find_in_source(" .. texts.Passage(call.given) .. ")" .. call_observer.create_result_formatter(texts.Span)(call.result)
	elseif call.does == "document.DocumentReader.read" then
		return texts.DocumentReader(call.on) .. ": read(" .. texts.Original(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(texts.Document))(call.result)
	else
		return texts.Writer(call.on) .. ": write(" .. texts.New(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(call_observer.text_from_content))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
