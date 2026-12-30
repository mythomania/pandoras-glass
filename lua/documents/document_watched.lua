-- From lua/documents/document.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local document = require("documents.document")
local results = require("results")
local watching = require("watching")

--: Place = OneOf("Cited.after", "Cited.before", "Cited.key", "Code.text", "Comment.by", "Comment.text", "Deletion.by", "Document.author_names", "Document.content", "Document.read_picture", "Document.title", "Embedded.address", "Formula.source", "Group.what", "Heading.text", "Insertion.by", "Link.address", "Link.title", "New.title", "NewText.text", "Original.content", "Paragraph.text", "Picture.address", "Picture.title", "Substituted.written", "Tag.name", "Unknown.what", "UnknownMark.what", "Writer.write")
--: Link = { is = "link", from_byte = Number, to_byte = Number, address = watching.Content, title = Optional(watching.Content) }
--: Picture = { is = "picture", from_byte = Number, to_byte = Number, address = watching.Content, title = Optional(watching.Content) }
--: Formula = { is = "formula", from_byte = Number, to_byte = Number, notation = document.Notation, source = watching.Content, is_alone = Boolean }
--: Note = { is = "note", from_byte = Number, to_byte = Number, blocks = List(Block) }
--: Cited = { key = watching.Content, before = watching.Content, after = watching.Content }
--: Citation = { is = "citation", from_byte = Number, to_byte = Number, cited = List(Cited) }
--: Insertion = { is = "insertion", from_byte = Number, to_byte = Number, by = Optional(watching.Content), at_unix_seconds = Optional(Number) }
--: Deletion = { is = "deletion", from_byte = Number, to_byte = Number, by = Optional(watching.Content), at_unix_seconds = Optional(Number) }
--: Comment = { is = "comment", from_byte = Number, to_byte = Number, by = Optional(watching.Content), text = watching.Content }
--: Tag = { is = "tag", from_byte = Number, to_byte = Number, name = watching.Content }
--: Embedded = { is = "embedded", from_byte = Number, to_byte = Number, address = watching.Content }
--: Substituted = { is = "substituted", from_byte = Number, to_byte = Number, written = watching.Content }
--: UnknownMark = { is = "unknown", from_byte = Number, to_byte = Number, what = watching.Content }
--: Mark = OneOf(document.Look, document.InlineCode, Link, Picture, Formula, Note, Citation, Insertion, Deletion, Comment, Tag, Embedded, Substituted, UnknownMark)
--: Paragraph = { is = "paragraph", text = watching.Content, marks = List(Mark) }
--: Heading = { is = "heading", text = watching.Content, marks = List(Mark), level = Number, name = Optional(String) }
--: Code = { is = "code", text = watching.Content, marks = List(Mark), language = Optional(String) }
--: TextBlock = OneOf(Paragraph, Heading, Code)
--: Item = { blocks = List(Block), is_checked = Optional(Boolean) }
--: ListBlock = { is = "list", items = List(Item), is_numbered = Boolean, first_number = Number }
--: Quote = { is = "quote", blocks = List(Block) }
--: Group = { is = "group", what = watching.Content, blocks = List(Block) }
--: Cell = { blocks = List(Block), is_heading = Boolean, align = Optional(String), columns = Number, rows = Number }
--: TableBlock = { is = "table", rows = List(List(Cell)) }
--: Unknown = { is = "unknown", what = watching.Content }
--: Block = OneOf(Paragraph, Heading, Code, ListBlock, Quote, Group, TableBlock, document.Line, Unknown)
--: Passage = { block = TextBlock, from_byte = Number, to_byte = Number }
--: Lead = { link = Link, block = TextBlock }
--: NewText = { is = "new text", block = TextBlock, from_byte = Number, to_byte = Number, text = watching.Content }
--: Marking = { is = "marking", block = TextBlock, mark = Mark }
--: Unmarking = { is = "unmarking", block = TextBlock, mark = Mark }
--: Removal = { is = "removal", block = Block }
--: Addition = { is = "addition", after = Optional(Block), blocks = List(Block) }
--: Acceptance = { is = "acceptance", block = TextBlock, mark = Mark }
--: Rejection = { is = "rejection", block = TextBlock, mark = Mark }
--: Change = OneOf(NewText, Marking, Unmarking, Removal, Addition, Acceptance, Rejection)
--: Suggestion = { by = String, at_unix_seconds = Optional(Number), texts = List(NewText) }
--: Document = { format = document.Format, content = watching.Content, title = Optional(watching.Content), author_names = List(watching.Content), blocks = List(Block), change = Optional(Function({ List(document.Change), results.Told(results.WithLosses(document.Document)) }, { results.Running })), suggest = Optional(Function({ document.Suggestion, results.Told(results.WithLosses(document.Document)) }, { results.Running })), read_picture = Optional(Function({ document.Picture, results.Told(results.Content(String)) }, { results.Running })), find_in_source = Optional(Function({ document.Passage, results.Told(document.Span) }, { results.Running })), leads_to = Optional(List(Lead)) }
--: Original = { content = watching.Content, format = document.Format }
--: New = { format = document.Format, title = Optional(watching.Content), blocks = List(Block) }
--: Document_change = { does = "document.Document.change", on = Document, given = List(Change), result = Optional(results.Result(watching.SeenWithLosses(Document))) }
--: Document_suggest = { does = "document.Document.suggest", on = Document, given = Suggestion, result = Optional(results.Result(watching.SeenWithLosses(Document))) }
--: Document_read_picture = { does = "document.Document.read_picture", on = Document, given = Picture, result = Optional(results.Result(watching.Content)) }
--: Document_find_in_source = { does = "document.Document.find_in_source", on = Document, given = Passage, result = Optional(results.Result(document.Span)) }
--: Reader_read = { does = "document.Reader.read", on = document.Reader, given = Original, result = Optional(results.Result(watching.SeenWithLosses(Document))) }
--: Writer_write = { does = "document.Writer.write", on = document.Writer, given = New, result = Optional(results.Result(watching.SeenWithLosses(watching.Content))) }
--: Call = OneOf(Document_change, Document_suggest, Document_read_picture, Document_find_in_source, Reader_read, Writer_write)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Document = Optional(Function({ Document }, {})), Reader = Optional(Function({ document.Reader }, {})), Writer = Optional(Function({ document.Writer }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Document_originals = weak_map() --: is(Document_originals, Map(document.Document, document.Document))
local Reader_originals = weak_map() --: is(Reader_originals, Map(document.Reader, document.Reader))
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
	--: returns(watching.Kind(document.Format, document.Format))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
function texts.Format(value)
	--: is(value, document.Format)
	--: returns(String)
	return watching.fields("Format", watching.field("name", watching.quoted(value.name)) .. watching.field("file_extension", watching.quoted(value.file_extension)))
end

function kinds.LookOf(_)
	--: is(_, Watcher)
	--: returns(watching.Kind(document.LookOf, document.LookOf))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
function texts.LookOf(value)
	--: is(value, document.LookOf)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Notation(_)
	--: is(_, Watcher)
	--: returns(watching.Kind(document.Notation, document.Notation))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
function texts.Notation(value)
	--: is(value, document.Notation)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Look(_)
	--: is(_, Watcher)
	--: returns(watching.Kind(document.Look, document.Look))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
function texts.Look(value)
	--: is(value, document.Look)
	--: returns(String)
	return watching.fields("Look", watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("look", texts.LookOf(value.look)))
end

function kinds.InlineCode(_)
	--: is(_, Watcher)
	--: returns(watching.Kind(document.InlineCode, document.InlineCode))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
function texts.InlineCode(value)
	--: is(value, document.InlineCode)
	--: returns(String)
	return watching.fields("InlineCode", watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)))
end

function kinds.Link(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Link, Link))
	local function note(value)
		--: is(value, document.Link)
		--: returns(Link)
		local own = { is = "link", from_byte = value.from_byte, to_byte = value.to_byte, address = watching.content(keeps(watcher, "Link.address")).note(value.address), title = watching.optional(watching.content(keeps(watcher, "Link.title"))).note(value.title) } --: is(own, Link)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Link(value)
	--: is(value, Link)
	--: returns(String)
	return watching.fields("Link", watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("address", watching.content_text(value.address)) .. watching.field("title", watching.optional_text(watching.content_text)(value.title)))
end

function kinds.Picture(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Picture, Picture))
	local function note(value)
		--: is(value, document.Picture)
		--: returns(Picture)
		local own = { is = "picture", from_byte = value.from_byte, to_byte = value.to_byte, address = watching.content(keeps(watcher, "Picture.address")).note(value.address), title = watching.optional(watching.content(keeps(watcher, "Picture.title"))).note(value.title) } --: is(own, Picture)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Picture(value)
	--: is(value, Picture)
	--: returns(String)
	return watching.fields("Picture", watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("address", watching.content_text(value.address)) .. watching.field("title", watching.optional_text(watching.content_text)(value.title)))
end

function kinds.Formula(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Formula, Formula))
	local function note(value)
		--: is(value, document.Formula)
		--: returns(Formula)
		local own = { is = "formula", from_byte = value.from_byte, to_byte = value.to_byte, notation = value.notation, source = watching.content(keeps(watcher, "Formula.source")).note(value.source), is_alone = value.is_alone } --: is(own, Formula)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Formula(value)
	--: is(value, Formula)
	--: returns(String)
	return watching.fields("Formula", watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("notation", texts.Notation(value.notation)) .. watching.field("source", watching.content_text(value.source)) .. watching.field("is_alone", watching.boolean_text(value.is_alone)))
end

function kinds.Note(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Note, Note))
	local function note(value)
		--: is(value, document.Note)
		--: returns(Note)
		local own = { is = "note", from_byte = value.from_byte, to_byte = value.to_byte, blocks = watching.list(kinds.Block(watcher)).note(value.blocks) } --: is(own, Note)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Note(value)
	--: is(value, Note)
	--: returns(String)
	return watching.fields("Note", watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("blocks", watching.list_text(texts.Block)(value.blocks)))
end

function kinds.Cited(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Cited, Cited))
	local function note(value)
		--: is(value, document.Cited)
		--: returns(Cited)
		local own = { key = watching.content(keeps(watcher, "Cited.key")).note(value.key), before = watching.content(keeps(watcher, "Cited.before")).note(value.before), after = watching.content(keeps(watcher, "Cited.after")).note(value.after) } --: is(own, Cited)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Cited(value)
	--: is(value, Cited)
	--: returns(String)
	return watching.fields("Cited", watching.field("key", watching.content_text(value.key)) .. watching.field("before", watching.content_text(value.before)) .. watching.field("after", watching.content_text(value.after)))
end

function kinds.Citation(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Citation, Citation))
	local function note(value)
		--: is(value, document.Citation)
		--: returns(Citation)
		local own = { is = "citation", from_byte = value.from_byte, to_byte = value.to_byte, cited = watching.list(kinds.Cited(watcher)).note(value.cited) } --: is(own, Citation)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Citation(value)
	--: is(value, Citation)
	--: returns(String)
	return watching.fields("Citation", watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("cited", watching.list_text(texts.Cited)(value.cited)))
end

function kinds.Insertion(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Insertion, Insertion))
	local function note(value)
		--: is(value, document.Insertion)
		--: returns(Insertion)
		local own = { is = "insertion", from_byte = value.from_byte, to_byte = value.to_byte, by = watching.optional(watching.content(keeps(watcher, "Insertion.by"))).note(value.by), at_unix_seconds = value.at_unix_seconds } --: is(own, Insertion)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Insertion(value)
	--: is(value, Insertion)
	--: returns(String)
	return watching.fields("Insertion", watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("by", watching.optional_text(watching.content_text)(value.by)) .. watching.field("at_unix_seconds", watching.optional_text(watching.number_text)(value.at_unix_seconds)))
end

function kinds.Deletion(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Deletion, Deletion))
	local function note(value)
		--: is(value, document.Deletion)
		--: returns(Deletion)
		local own = { is = "deletion", from_byte = value.from_byte, to_byte = value.to_byte, by = watching.optional(watching.content(keeps(watcher, "Deletion.by"))).note(value.by), at_unix_seconds = value.at_unix_seconds } --: is(own, Deletion)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Deletion(value)
	--: is(value, Deletion)
	--: returns(String)
	return watching.fields("Deletion", watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("by", watching.optional_text(watching.content_text)(value.by)) .. watching.field("at_unix_seconds", watching.optional_text(watching.number_text)(value.at_unix_seconds)))
end

function kinds.Comment(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Comment, Comment))
	local function note(value)
		--: is(value, document.Comment)
		--: returns(Comment)
		local own = { is = "comment", from_byte = value.from_byte, to_byte = value.to_byte, by = watching.optional(watching.content(keeps(watcher, "Comment.by"))).note(value.by), text = watching.content(keeps(watcher, "Comment.text")).note(value.text) } --: is(own, Comment)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Comment(value)
	--: is(value, Comment)
	--: returns(String)
	return watching.fields("Comment", watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("by", watching.optional_text(watching.content_text)(value.by)) .. watching.field("text", watching.content_text(value.text)))
end

function kinds.Tag(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Tag, Tag))
	local function note(value)
		--: is(value, document.Tag)
		--: returns(Tag)
		local own = { is = "tag", from_byte = value.from_byte, to_byte = value.to_byte, name = watching.content(keeps(watcher, "Tag.name")).note(value.name) } --: is(own, Tag)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Tag(value)
	--: is(value, Tag)
	--: returns(String)
	return watching.fields("Tag", watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("name", watching.content_text(value.name)))
end

function kinds.Embedded(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Embedded, Embedded))
	local function note(value)
		--: is(value, document.Embedded)
		--: returns(Embedded)
		local own = { is = "embedded", from_byte = value.from_byte, to_byte = value.to_byte, address = watching.content(keeps(watcher, "Embedded.address")).note(value.address) } --: is(own, Embedded)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Embedded(value)
	--: is(value, Embedded)
	--: returns(String)
	return watching.fields("Embedded", watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("address", watching.content_text(value.address)))
end

function kinds.Substituted(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Substituted, Substituted))
	local function note(value)
		--: is(value, document.Substituted)
		--: returns(Substituted)
		local own = { is = "substituted", from_byte = value.from_byte, to_byte = value.to_byte, written = watching.content(keeps(watcher, "Substituted.written")).note(value.written) } --: is(own, Substituted)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Substituted(value)
	--: is(value, Substituted)
	--: returns(String)
	return watching.fields("Substituted", watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("written", watching.content_text(value.written)))
end

function kinds.UnknownMark(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.UnknownMark, UnknownMark))
	local function note(value)
		--: is(value, document.UnknownMark)
		--: returns(UnknownMark)
		local own = { is = "unknown", from_byte = value.from_byte, to_byte = value.to_byte, what = watching.content(keeps(watcher, "UnknownMark.what")).note(value.what) } --: is(own, UnknownMark)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.UnknownMark(value)
	--: is(value, UnknownMark)
	--: returns(String)
	return watching.fields("UnknownMark", watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("what", watching.content_text(value.what)))
end

function kinds.Mark(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Mark, Mark))
	local function note(value)
		--: is(value, document.Mark)
		--: returns(Mark)
		if value.is == "look" then return kinds.Look(watcher).note(value)
		elseif value.is == "code" then return kinds.InlineCode(watcher).note(value)
		elseif value.is == "link" then return kinds.Link(watcher).note(value)
		elseif value.is == "picture" then return kinds.Picture(watcher).note(value)
		elseif value.is == "formula" then return kinds.Formula(watcher).note(value)
		elseif value.is == "note" then return kinds.Note(watcher).note(value)
		elseif value.is == "citation" then return kinds.Citation(watcher).note(value)
		elseif value.is == "insertion" then return kinds.Insertion(watcher).note(value)
		elseif value.is == "deletion" then return kinds.Deletion(watcher).note(value)
		elseif value.is == "comment" then return kinds.Comment(watcher).note(value)
		elseif value.is == "tag" then return kinds.Tag(watcher).note(value)
		elseif value.is == "embedded" then return kinds.Embedded(watcher).note(value)
		elseif value.is == "substituted" then return kinds.Substituted(watcher).note(value)
		else return kinds.UnknownMark(watcher).note(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Mark(value)
	--: is(value, Mark)
	--: returns(String)
		if value.is == "look" then return texts.Look(value)
		elseif value.is == "code" then return texts.InlineCode(value)
		elseif value.is == "link" then return texts.Link(value)
		elseif value.is == "picture" then return texts.Picture(value)
		elseif value.is == "formula" then return texts.Formula(value)
		elseif value.is == "note" then return texts.Note(value)
		elseif value.is == "citation" then return texts.Citation(value)
		elseif value.is == "insertion" then return texts.Insertion(value)
		elseif value.is == "deletion" then return texts.Deletion(value)
		elseif value.is == "comment" then return texts.Comment(value)
		elseif value.is == "tag" then return texts.Tag(value)
		elseif value.is == "embedded" then return texts.Embedded(value)
		elseif value.is == "substituted" then return texts.Substituted(value)
		else return texts.UnknownMark(value) end
end

function kinds.Paragraph(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Paragraph, Paragraph))
	local function note(value)
		--: is(value, document.Paragraph)
		--: returns(Paragraph)
		local own = { is = "paragraph", text = watching.content(keeps(watcher, "Paragraph.text")).note(value.text), marks = watching.list(kinds.Mark(watcher)).note(value.marks) } --: is(own, Paragraph)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Paragraph(value)
	--: is(value, Paragraph)
	--: returns(String)
	return watching.fields("Paragraph", watching.field("text", watching.content_text(value.text)) .. watching.field("marks", watching.list_text(texts.Mark)(value.marks)))
end

function kinds.Heading(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Heading, Heading))
	local function note(value)
		--: is(value, document.Heading)
		--: returns(Heading)
		local own = { is = "heading", text = watching.content(keeps(watcher, "Heading.text")).note(value.text), marks = watching.list(kinds.Mark(watcher)).note(value.marks), level = value.level, name = value.name } --: is(own, Heading)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Heading(value)
	--: is(value, Heading)
	--: returns(String)
	return watching.fields("Heading", watching.field("text", watching.content_text(value.text)) .. watching.field("marks", watching.list_text(texts.Mark)(value.marks)) .. watching.field("level", watching.number_text(value.level)) .. watching.field("name", watching.optional_text(watching.quoted)(value.name)))
end

function kinds.Code(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Code, Code))
	local function note(value)
		--: is(value, document.Code)
		--: returns(Code)
		local own = { is = "code", text = watching.content(keeps(watcher, "Code.text")).note(value.text), marks = watching.list(kinds.Mark(watcher)).note(value.marks), language = value.language } --: is(own, Code)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Code(value)
	--: is(value, Code)
	--: returns(String)
	return watching.fields("Code", watching.field("text", watching.content_text(value.text)) .. watching.field("marks", watching.list_text(texts.Mark)(value.marks)) .. watching.field("language", watching.optional_text(watching.quoted)(value.language)))
end

function kinds.TextBlock(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.TextBlock, TextBlock))
	local function note(value)
		--: is(value, document.TextBlock)
		--: returns(TextBlock)
		if value.is == "paragraph" then return kinds.Paragraph(watcher).note(value)
		elseif value.is == "heading" then return kinds.Heading(watcher).note(value)
		else return kinds.Code(watcher).note(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.TextBlock(value)
	--: is(value, TextBlock)
	--: returns(String)
		if value.is == "paragraph" then return texts.Paragraph(value)
		elseif value.is == "heading" then return texts.Heading(value)
		else return texts.Code(value) end
end

function kinds.Item(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Item, Item))
	local function note(value)
		--: is(value, document.Item)
		--: returns(Item)
		local own = { blocks = watching.list(kinds.Block(watcher)).note(value.blocks), is_checked = value.is_checked } --: is(own, Item)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Item(value)
	--: is(value, Item)
	--: returns(String)
	return watching.fields("Item", watching.field("blocks", watching.list_text(texts.Block)(value.blocks)) .. watching.field("is_checked", watching.optional_text(watching.boolean_text)(value.is_checked)))
end

function kinds.ListBlock(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.ListBlock, ListBlock))
	local function note(value)
		--: is(value, document.ListBlock)
		--: returns(ListBlock)
		local own = { is = "list", items = watching.list(kinds.Item(watcher)).note(value.items), is_numbered = value.is_numbered, first_number = value.first_number } --: is(own, ListBlock)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.ListBlock(value)
	--: is(value, ListBlock)
	--: returns(String)
	return watching.fields("ListBlock", watching.field("items", watching.list_text(texts.Item)(value.items)) .. watching.field("is_numbered", watching.boolean_text(value.is_numbered)) .. watching.field("first_number", watching.number_text(value.first_number)))
end

function kinds.Quote(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Quote, Quote))
	local function note(value)
		--: is(value, document.Quote)
		--: returns(Quote)
		local own = { is = "quote", blocks = watching.list(kinds.Block(watcher)).note(value.blocks) } --: is(own, Quote)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Quote(value)
	--: is(value, Quote)
	--: returns(String)
	return watching.fields("Quote", watching.field("blocks", watching.list_text(texts.Block)(value.blocks)))
end

function kinds.Group(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Group, Group))
	local function note(value)
		--: is(value, document.Group)
		--: returns(Group)
		local own = { is = "group", what = watching.content(keeps(watcher, "Group.what")).note(value.what), blocks = watching.list(kinds.Block(watcher)).note(value.blocks) } --: is(own, Group)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Group(value)
	--: is(value, Group)
	--: returns(String)
	return watching.fields("Group", watching.field("what", watching.content_text(value.what)) .. watching.field("blocks", watching.list_text(texts.Block)(value.blocks)))
end

function kinds.Cell(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Cell, Cell))
	local function note(value)
		--: is(value, document.Cell)
		--: returns(Cell)
		local own = { blocks = watching.list(kinds.Block(watcher)).note(value.blocks), is_heading = value.is_heading, align = value.align, columns = value.columns, rows = value.rows } --: is(own, Cell)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Cell(value)
	--: is(value, Cell)
	--: returns(String)
	return watching.fields("Cell", watching.field("blocks", watching.list_text(texts.Block)(value.blocks)) .. watching.field("is_heading", watching.boolean_text(value.is_heading)) .. watching.field("align", watching.optional_text(watching.quoted)(value.align)) .. watching.field("columns", watching.number_text(value.columns)) .. watching.field("rows", watching.number_text(value.rows)))
end

function kinds.TableBlock(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.TableBlock, TableBlock))
	local function note(value)
		--: is(value, document.TableBlock)
		--: returns(TableBlock)
		local own = { is = "table", rows = watching.list(watching.list(kinds.Cell(watcher))).note(value.rows) } --: is(own, TableBlock)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.TableBlock(value)
	--: is(value, TableBlock)
	--: returns(String)
	return watching.fields("TableBlock", watching.field("rows", watching.list_text(watching.list_text(texts.Cell))(value.rows)))
end

function kinds.Line(_)
	--: is(_, Watcher)
	--: returns(watching.Kind(document.Line, document.Line))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
function texts.Line(_)
	--: is(_, document.Line)
	--: returns(String)
	return "Line"
end

function kinds.Unknown(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Unknown, Unknown))
	local function note(value)
		--: is(value, document.Unknown)
		--: returns(Unknown)
		local own = { is = "unknown", what = watching.content(keeps(watcher, "Unknown.what")).note(value.what) } --: is(own, Unknown)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Unknown(value)
	--: is(value, Unknown)
	--: returns(String)
	return watching.fields("Unknown", watching.field("what", watching.content_text(value.what)))
end

function kinds.Block(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Block, Block))
	local function note(value)
		--: is(value, document.Block)
		--: returns(Block)
		if value.is == "paragraph" then return kinds.Paragraph(watcher).note(value)
		elseif value.is == "heading" then return kinds.Heading(watcher).note(value)
		elseif value.is == "code" then return kinds.Code(watcher).note(value)
		elseif value.is == "list" then return kinds.ListBlock(watcher).note(value)
		elseif value.is == "quote" then return kinds.Quote(watcher).note(value)
		elseif value.is == "group" then return kinds.Group(watcher).note(value)
		elseif value.is == "table" then return kinds.TableBlock(watcher).note(value)
		elseif value.is == "line" then return kinds.Line(watcher).note(value)
		else return kinds.Unknown(watcher).note(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Block(value)
	--: is(value, Block)
	--: returns(String)
		if value.is == "paragraph" then return texts.Paragraph(value)
		elseif value.is == "heading" then return texts.Heading(value)
		elseif value.is == "code" then return texts.Code(value)
		elseif value.is == "list" then return texts.ListBlock(value)
		elseif value.is == "quote" then return texts.Quote(value)
		elseif value.is == "group" then return texts.Group(value)
		elseif value.is == "table" then return texts.TableBlock(value)
		elseif value.is == "line" then return texts.Line(value)
		else return texts.Unknown(value) end
end

function kinds.Passage(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Passage, Passage))
	local function note(value)
		--: is(value, document.Passage)
		--: returns(Passage)
		local own = { block = kinds.TextBlock(watcher).note(value.block), from_byte = value.from_byte, to_byte = value.to_byte } --: is(own, Passage)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Passage(value)
	--: is(value, Passage)
	--: returns(String)
	return watching.fields("Passage", watching.field("block", texts.TextBlock(value.block)) .. watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)))
end

function kinds.Span(_)
	--: is(_, Watcher)
	--: returns(watching.Kind(document.Span, document.Span))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
function texts.Span(value)
	--: is(value, document.Span)
	--: returns(String)
	return watching.fields("Span", watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)))
end

function kinds.Lead(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Lead, Lead))
	local function note(value)
		--: is(value, document.Lead)
		--: returns(Lead)
		local own = { link = kinds.Link(watcher).note(value.link), block = kinds.TextBlock(watcher).note(value.block) } --: is(own, Lead)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Lead(value)
	--: is(value, Lead)
	--: returns(String)
	return watching.fields("Lead", watching.field("link", texts.Link(value.link)) .. watching.field("block", texts.TextBlock(value.block)))
end

function kinds.NewText(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.NewText, NewText))
	local function note(value)
		--: is(value, document.NewText)
		--: returns(NewText)
		local own = { is = "new text", block = kinds.TextBlock(watcher).note(value.block), from_byte = value.from_byte, to_byte = value.to_byte, text = watching.content(keeps(watcher, "NewText.text")).note(value.text) } --: is(own, NewText)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.NewText(value)
	--: is(value, NewText)
	--: returns(String)
	return watching.fields("NewText", watching.field("block", texts.TextBlock(value.block)) .. watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("text", watching.content_text(value.text)))
end

function kinds.Marking(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Marking, Marking))
	local function note(value)
		--: is(value, document.Marking)
		--: returns(Marking)
		local own = { is = "marking", block = kinds.TextBlock(watcher).note(value.block), mark = kinds.Mark(watcher).note(value.mark) } --: is(own, Marking)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Marking(value)
	--: is(value, Marking)
	--: returns(String)
	return watching.fields("Marking", watching.field("block", texts.TextBlock(value.block)) .. watching.field("mark", texts.Mark(value.mark)))
end

function kinds.Unmarking(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Unmarking, Unmarking))
	local function note(value)
		--: is(value, document.Unmarking)
		--: returns(Unmarking)
		local own = { is = "unmarking", block = kinds.TextBlock(watcher).note(value.block), mark = kinds.Mark(watcher).note(value.mark) } --: is(own, Unmarking)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Unmarking(value)
	--: is(value, Unmarking)
	--: returns(String)
	return watching.fields("Unmarking", watching.field("block", texts.TextBlock(value.block)) .. watching.field("mark", texts.Mark(value.mark)))
end

function kinds.Removal(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Removal, Removal))
	local function note(value)
		--: is(value, document.Removal)
		--: returns(Removal)
		local own = { is = "removal", block = kinds.Block(watcher).note(value.block) } --: is(own, Removal)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Removal(value)
	--: is(value, Removal)
	--: returns(String)
	return watching.fields("Removal", watching.field("block", texts.Block(value.block)))
end

function kinds.Addition(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Addition, Addition))
	local function note(value)
		--: is(value, document.Addition)
		--: returns(Addition)
		local own = { is = "addition", after = watching.optional(kinds.Block(watcher)).note(value.after), blocks = watching.list(kinds.Block(watcher)).note(value.blocks) } --: is(own, Addition)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Addition(value)
	--: is(value, Addition)
	--: returns(String)
	return watching.fields("Addition", watching.field("after", watching.optional_text(texts.Block)(value.after)) .. watching.field("blocks", watching.list_text(texts.Block)(value.blocks)))
end

function kinds.Acceptance(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Acceptance, Acceptance))
	local function note(value)
		--: is(value, document.Acceptance)
		--: returns(Acceptance)
		local own = { is = "acceptance", block = kinds.TextBlock(watcher).note(value.block), mark = kinds.Mark(watcher).note(value.mark) } --: is(own, Acceptance)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Acceptance(value)
	--: is(value, Acceptance)
	--: returns(String)
	return watching.fields("Acceptance", watching.field("block", texts.TextBlock(value.block)) .. watching.field("mark", texts.Mark(value.mark)))
end

function kinds.Rejection(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Rejection, Rejection))
	local function note(value)
		--: is(value, document.Rejection)
		--: returns(Rejection)
		local own = { is = "rejection", block = kinds.TextBlock(watcher).note(value.block), mark = kinds.Mark(watcher).note(value.mark) } --: is(own, Rejection)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Rejection(value)
	--: is(value, Rejection)
	--: returns(String)
	return watching.fields("Rejection", watching.field("block", texts.TextBlock(value.block)) .. watching.field("mark", texts.Mark(value.mark)))
end

function kinds.Change(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Change, Change))
	local function note(value)
		--: is(value, document.Change)
		--: returns(Change)
		if value.is == "new text" then return kinds.NewText(watcher).note(value)
		elseif value.is == "marking" then return kinds.Marking(watcher).note(value)
		elseif value.is == "unmarking" then return kinds.Unmarking(watcher).note(value)
		elseif value.is == "removal" then return kinds.Removal(watcher).note(value)
		elseif value.is == "addition" then return kinds.Addition(watcher).note(value)
		elseif value.is == "acceptance" then return kinds.Acceptance(watcher).note(value)
		else return kinds.Rejection(watcher).note(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Change(value)
	--: is(value, Change)
	--: returns(String)
		if value.is == "new text" then return texts.NewText(value)
		elseif value.is == "marking" then return texts.Marking(value)
		elseif value.is == "unmarking" then return texts.Unmarking(value)
		elseif value.is == "removal" then return texts.Removal(value)
		elseif value.is == "addition" then return texts.Addition(value)
		elseif value.is == "acceptance" then return texts.Acceptance(value)
		else return texts.Rejection(value) end
end

function kinds.Suggestion(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Suggestion, Suggestion))
	local function note(value)
		--: is(value, document.Suggestion)
		--: returns(Suggestion)
		local own = { by = value.by, at_unix_seconds = value.at_unix_seconds, texts = watching.list(kinds.NewText(watcher)).note(value.texts) } --: is(own, Suggestion)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Suggestion(value)
	--: is(value, Suggestion)
	--: returns(String)
	return watching.fields("Suggestion", watching.field("by", watching.quoted(value.by)) .. watching.field("at_unix_seconds", watching.optional_text(watching.number_text)(value.at_unix_seconds)) .. watching.field("texts", watching.list_text(texts.NewText)(value.texts)))
end

function kinds.Document(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Document, Document))
	local function note(value)
		--: is(value, document.Document)
		--: returns(Document)
		local own = { format = value.format, content = watching.content(keeps(watcher, "Document.content")).note(value.content), title = watching.optional(watching.content(keeps(watcher, "Document.title"))).note(value.title), author_names = watching.list(watching.content(keeps(watcher, "Document.author_names"))).note(value.author_names), blocks = watching.list(kinds.Block(watcher)).note(value.blocks), change = value.change, suggest = value.suggest, read_picture = value.read_picture, find_in_source = value.find_in_source, leads_to = watching.optional(watching.list(kinds.Lead(watcher))).note(value.leads_to) } --: is(own, Document)
		if keeps(watcher, "Cited.after") and keeps(watcher, "Cited.before") and keeps(watcher, "Cited.key") and keeps(watcher, "Code.text") and keeps(watcher, "Comment.by") and keeps(watcher, "Comment.text") and keeps(watcher, "Deletion.by") and keeps(watcher, "Document.author_names") and keeps(watcher, "Document.content") and keeps(watcher, "Document.title") and keeps(watcher, "Embedded.address") and keeps(watcher, "Formula.source") and keeps(watcher, "Group.what") and keeps(watcher, "Heading.text") and keeps(watcher, "Insertion.by") and keeps(watcher, "Link.address") and keeps(watcher, "Link.title") and keeps(watcher, "Paragraph.text") and keeps(watcher, "Picture.address") and keeps(watcher, "Picture.title") and keeps(watcher, "Substituted.written") and keeps(watcher, "Tag.name") and keeps(watcher, "Unknown.what") and keeps(watcher, "UnknownMark.what") then Document_whole[own] = value end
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
		local function on() return note(kept[1] or value) end
		local wrapped = {
			format = value.format,
			content = value.content,
			title = value.title,
			author_names = value.author_names,
			blocks = value.blocks,
			change = own_change and function(given, told)
			local given_noted = watching.list(kinds.Change(watcher)).note(given)
			return watching.called(function(own_told) return own_change(watching.list(kinds.Change(watcher)).unwrap(given), own_told) end, watching.with_losses(kinds.Document(watcher)), watcher.began, function(result)
				local call = { does = "document.Document.change", on = on(), given = given_noted, result = result } --: is(call, Document_change)
				return call
			end)(told)
		end or nil,
			suggest = own_suggest and function(given, told)
			local given_noted = kinds.Suggestion(watcher).note(given)
			return watching.called(function(own_told) return own_suggest(kinds.Suggestion(watcher).unwrap(given), own_told) end, watching.with_losses(kinds.Document(watcher)), watcher.began, function(result)
				local call = { does = "document.Document.suggest", on = on(), given = given_noted, result = result } --: is(call, Document_suggest)
				return call
			end)(told)
		end or nil,
			read_picture = own_read_picture and function(given, told)
			local given_noted = kinds.Picture(watcher).note(given)
			return watching.called(function(own_told) return own_read_picture(kinds.Picture(watcher).unwrap(given), own_told) end, watching.content(keeps(watcher, "Document.read_picture")), watcher.began, function(result)
				local call = { does = "document.Document.read_picture", on = on(), given = given_noted, result = result } --: is(call, Document_read_picture)
				return call
			end)(told)
		end or nil,
			find_in_source = own_find_in_source and function(given, told)
			local given_noted = kinds.Passage(watcher).note(given)
			return watching.called(function(own_told) return own_find_in_source(kinds.Passage(watcher).unwrap(given), own_told) end, kinds.Span(watcher), watcher.began, function(result)
				local call = { does = "document.Document.find_in_source", on = on(), given = given_noted, result = result } --: is(call, Document_find_in_source)
				return call
			end)(told)
		end or nil,
			leads_to = value.leads_to,
		} --: is(wrapped, document.Document)
		kept[1] = wrapped
		Document_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, note = note }
end
function texts.Document(value)
	--: is(value, Document)
	--: returns(String)
	return watching.fields("Document", watching.field("format", texts.Format(value.format)) .. watching.field("content", watching.content_text(value.content)) .. watching.field("title", watching.optional_text(watching.content_text)(value.title)) .. watching.field("author_names", watching.list_text(watching.content_text)(value.author_names)) .. watching.field("blocks", watching.list_text(texts.Block)(value.blocks)) .. watching.field("leads_to", watching.optional_text(watching.list_text(texts.Lead))(value.leads_to)))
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
	--: returns(watching.Kind(document.Original, Original))
	local function note(value)
		--: is(value, document.Original)
		--: returns(Original)
		local own = { content = watching.content(keeps(watcher, "Original.content")).note(value.content), format = value.format } --: is(own, Original)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Original(value)
	--: is(value, Original)
	--: returns(String)
	return watching.fields("Original", watching.field("content", watching.content_text(value.content)) .. watching.field("format", texts.Format(value.format)))
end

function kinds.Reader(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Reader, document.Reader))
	local function unwrap(value)
		--: is(value, document.Reader)
		--: returns(document.Reader)
		return Reader_originals[value] or value
	end
	local function wrap(value)
		--: is(value, document.Reader)
		--: returns(document.Reader)
		local own_read = value.read
		local kept = {} --: is(kept, List(document.Reader))
		local function on() return kept[1] or value end
		local wrapped = {
			formats = value.formats,
			read = function(given, told)
			local given_noted = kinds.Original(watcher).note(given)
			return watching.called(function(own_told) return own_read(kinds.Original(watcher).unwrap(given), own_told) end, watching.with_losses(kinds.Document(watcher)), watcher.began, function(result)
				local call = { does = "document.Reader.read", on = on(), given = given_noted, result = result } --: is(call, Reader_read)
				return call
			end)(told)
		end,
		} --: is(wrapped, document.Reader)
		kept[1] = wrapped
		Reader_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
function texts.Reader(value)
	--: is(value, document.Reader)
	--: returns(String)
	return watching.fields("Reader", watching.field("formats", watching.list_text(texts.Format)(value.formats)))
end
function walks.Reader(value, visitor)
	--: is(value, document.Reader)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Reader
	if take then take(value) end
end

function kinds.New(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.New, New))
	local function note(value)
		--: is(value, document.New)
		--: returns(New)
		local own = { format = value.format, title = watching.optional(watching.content(keeps(watcher, "New.title"))).note(value.title), blocks = watching.list(kinds.Block(watcher)).note(value.blocks) } --: is(own, New)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.New(value)
	--: is(value, New)
	--: returns(String)
	return watching.fields("New", watching.field("format", texts.Format(value.format)) .. watching.field("title", watching.optional_text(watching.content_text)(value.title)) .. watching.field("blocks", watching.list_text(texts.Block)(value.blocks)))
end

function kinds.Writer(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(document.Writer, document.Writer))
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
			local given_noted = kinds.New(watcher).note(given)
			return watching.called(function(own_told) return own_write(kinds.New(watcher).unwrap(given), own_told) end, watching.with_losses(watching.content(keeps(watcher, "Writer.write"))), watcher.began, function(result)
				local call = { does = "document.Writer.write", on = on(), given = given_noted, result = result } --: is(call, Writer_write)
				return call
			end)(told)
		end,
		} --: is(wrapped, document.Writer)
		kept[1] = wrapped
		Writer_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
function texts.Writer(value)
	--: is(value, document.Writer)
	--: returns(String)
	return watching.fields("Writer", watching.field("formats", watching.list_text(texts.Format)(value.formats)))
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

function M.Reader(value, watcher)
	--: is(value, document.Reader)
	--: is(watcher, Watcher)
	--: returns(document.Reader)
	return kinds.Reader(watcher).wrap(value)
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
		watching.walk_result(watching.walk_losses(walks.Document))(call.result, visitor)
	elseif call.does == "document.Document.suggest" then
		walks.Document(call.on, visitor)
		watching.walk_result(watching.walk_losses(walks.Document))(call.result, visitor)
	elseif call.does == "document.Document.read_picture" then
		walks.Document(call.on, visitor)
	elseif call.does == "document.Document.find_in_source" then
		walks.Document(call.on, visitor)
	elseif call.does == "document.Reader.read" then
		walks.Reader(call.on, visitor)
		watching.walk_result(watching.walk_losses(walks.Document))(call.result, visitor)
	else
		walks.Writer(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "document.Document.change" then
		return texts.Document(call.on) .. ": change(" .. watching.list_text(texts.Change)(call.given) .. ")" .. watching.result_text(watching.losses_text(texts.Document))(call.result)
	elseif call.does == "document.Document.suggest" then
		return texts.Document(call.on) .. ": suggest(" .. texts.Suggestion(call.given) .. ")" .. watching.result_text(watching.losses_text(texts.Document))(call.result)
	elseif call.does == "document.Document.read_picture" then
		return texts.Document(call.on) .. ": read_picture(" .. texts.Picture(call.given) .. ")" .. watching.result_text(watching.content_text)(call.result)
	elseif call.does == "document.Document.find_in_source" then
		return texts.Document(call.on) .. ": find_in_source(" .. texts.Passage(call.given) .. ")" .. watching.result_text(texts.Span)(call.result)
	elseif call.does == "document.Reader.read" then
		return texts.Reader(call.on) .. ": read(" .. texts.Original(call.given) .. ")" .. watching.result_text(watching.losses_text(texts.Document))(call.result)
	else
		return texts.Writer(call.on) .. ": write(" .. texts.New(call.given) .. ")" .. watching.result_text(watching.losses_text(watching.content_text))(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
