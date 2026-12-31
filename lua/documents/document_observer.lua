-- From lua/documents/document.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local document = require("documents.document")
local results = require("results")
local call_observer = require("call_observer")

--: Place = OneOf("CitedSource.key", "CitedSource.prefix", "CitedSource.suffix", "CodeBlock.text", "CommentMark.author_name", "CommentMark.text", "DeletionMark.author_name", "Document.author_names", "Document.content", "Document.read_embedded_image", "Document.title", "DocumentWriter.write_document", "EmbedMark.destination", "FormulaMark.source", "GroupBlock.group_role", "HeadingBlock.text", "ImageMark.destination", "ImageMark.title", "InsertionMark.author_name", "LinkMark.destination", "LinkMark.title", "NewDocument.title", "ParagraphBlock.text", "PlaceholderMark.placeholder", "ReplaceTextChange.replacement_text", "SerializedDocument.content", "TagMark.name", "UnknownBlock.description", "UnknownMark.description")
--: LinkMark = { discriminator = "link", start_byte = Number, end_byte = Number, destination = call_observer.ObservedContent, title = Optional(call_observer.ObservedContent) }
--: ImageMark = { discriminator = "image", start_byte = Number, end_byte = Number, destination = call_observer.ObservedContent, title = Optional(call_observer.ObservedContent), html_width = Optional(String), html_height = Optional(String) }
--: FormulaMark = { discriminator = "formula", start_byte = Number, end_byte = Number, notation = document.FormulaNotation, source = call_observer.ObservedContent, is_display = Boolean }
--: FootnoteMark = { discriminator = "footnote", start_byte = Number, end_byte = Number, blocks = List(DocumentBlock) }
--: CitedSource = { key = call_observer.ObservedContent, prefix = call_observer.ObservedContent, suffix = call_observer.ObservedContent }
--: CitationMark = { discriminator = "citation", start_byte = Number, end_byte = Number, cited_sources = List(CitedSource) }
--: InsertionMark = { discriminator = "insertion", start_byte = Number, end_byte = Number, author_name = Optional(call_observer.ObservedContent), suggested_at_unix_seconds = Optional(Number) }
--: DeletionMark = { discriminator = "deletion", start_byte = Number, end_byte = Number, author_name = Optional(call_observer.ObservedContent), suggested_at_unix_seconds = Optional(Number) }
--: CommentMark = { discriminator = "comment", start_byte = Number, end_byte = Number, author_name = Optional(call_observer.ObservedContent), text = call_observer.ObservedContent }
--: TagMark = { discriminator = "tag", start_byte = Number, end_byte = Number, name = call_observer.ObservedContent }
--: EmbedMark = { discriminator = "embed", start_byte = Number, end_byte = Number, destination = call_observer.ObservedContent }
--: PlaceholderMark = { discriminator = "placeholder", start_byte = Number, end_byte = Number, placeholder = call_observer.ObservedContent }
--: UnknownMark = { discriminator = "unknown", start_byte = Number, end_byte = Number, description = call_observer.ObservedContent }
--: InlineMark = OneOf(document.StyleMark, document.CodeMark, LinkMark, ImageMark, FormulaMark, FootnoteMark, CitationMark, InsertionMark, DeletionMark, CommentMark, TagMark, EmbedMark, PlaceholderMark, UnknownMark)
--: ParagraphBlock = { discriminator = "paragraph", text = call_observer.ObservedContent, marks = List(InlineMark) }
--: HeadingBlock = { discriminator = "heading", text = call_observer.ObservedContent, marks = List(InlineMark), level = Number, name = Optional(String) }
--: CodeBlock = { discriminator = "code", text = call_observer.ObservedContent, marks = List(InlineMark), language = Optional(String) }
--: TextBlock = OneOf(ParagraphBlock, HeadingBlock, CodeBlock)
--: ListItem = { blocks = List(DocumentBlock), is_checked = Optional(Boolean) }
--: ListBlock = { discriminator = "list", items = List(ListItem), is_ordered = Boolean, first_item_number = Number }
--: QuoteBlock = { discriminator = "quote", blocks = List(DocumentBlock) }
--: GroupBlock = { discriminator = "group", group_role = call_observer.ObservedContent, blocks = List(DocumentBlock) }
--: DocumentTableCell = { blocks = List(DocumentBlock), is_header = Boolean, align = Optional(String), column_span = Number, row_span = Number }
--: TableBlock = { discriminator = "table", rows = List(List(DocumentTableCell)) }
--: UnknownBlock = { discriminator = "unknown", description = call_observer.ObservedContent }
--: DocumentBlock = OneOf(ParagraphBlock, HeadingBlock, CodeBlock, ListBlock, QuoteBlock, GroupBlock, TableBlock, document.ThematicBreakBlock, UnknownBlock)
--: Passage = { block = TextBlock, start_byte = Number, end_byte = Number }
--: LinkTarget = { link = LinkMark, block = TextBlock }
--: ReplaceTextChange = { discriminator = "replace text", block = TextBlock, start_byte = Number, end_byte = Number, replacement_text = call_observer.ObservedContent }
--: AddMarkChange = { discriminator = "add mark", block = TextBlock, mark = InlineMark }
--: RemoveMarkChange = { discriminator = "remove mark", block = TextBlock, mark = InlineMark }
--: RemoveBlockChange = { discriminator = "remove block", block = DocumentBlock }
--: InsertBlocksChange = { discriminator = "insert blocks", previous_block = Optional(DocumentBlock), blocks = List(DocumentBlock) }
--: AcceptSuggestionChange = { discriminator = "accept suggestion", block = TextBlock, mark = InlineMark }
--: RejectSuggestionChange = { discriminator = "reject suggestion", block = TextBlock, mark = InlineMark }
--: DocumentChange = OneOf(ReplaceTextChange, AddMarkChange, RemoveMarkChange, RemoveBlockChange, InsertBlocksChange, AcceptSuggestionChange, RejectSuggestionChange)
--: SuggestedReplacements = { author_name = String, suggested_at_unix_seconds = Optional(Number), text_replacements = List(ReplaceTextChange) }
--: Document = { format = document.DocumentFormat, content = call_observer.ObservedContent, title = Optional(call_observer.ObservedContent), author_names = List(call_observer.ObservedContent), blocks = List(DocumentBlock), create_changed_document = Optional(Function({ List(document.DocumentChange), results.ResultCallback(results.WithDataLosses(document.Document)) }, { results.Operation })), suggest_changes = Optional(Function({ document.SuggestedReplacements, results.ResultCallback(results.WithDataLosses(document.Document)) }, { results.Operation })), read_embedded_image = Optional(Function({ document.ImageMark, results.ResultCallback(results.Content(String)) }, { results.Operation })), find_source_range = Optional(Function({ document.Passage, results.ResultCallback(document.SourceRange) }, { results.Operation })), link_targets = Optional(List(LinkTarget)) }
--: SerializedDocument = { content = call_observer.ObservedContent, format = document.DocumentFormat }
--: NewDocument = { format = document.DocumentFormat, title = Optional(call_observer.ObservedContent), blocks = List(DocumentBlock) }
--: Document_create_changed_document = { does = "document.Document.create_changed_document", on = Document, given = List(DocumentChange), result = Optional(results.Result(call_observer.ObservedWithDataLosses(Document))) }
--: Document_suggest_changes = { does = "document.Document.suggest_changes", on = Document, given = SuggestedReplacements, result = Optional(results.Result(call_observer.ObservedWithDataLosses(Document))) }
--: Document_read_embedded_image = { does = "document.Document.read_embedded_image", on = Document, given = ImageMark, result = Optional(results.Result(call_observer.ObservedContent)) }
--: Document_find_source_range = { does = "document.Document.find_source_range", on = Document, given = Passage, result = Optional(results.Result(document.SourceRange)) }
--: DocumentReader_read_document = { does = "document.DocumentReader.read_document", on = document.DocumentReader, given = SerializedDocument, result = Optional(results.Result(call_observer.ObservedWithDataLosses(Document))) }
--: DocumentWriter_write_document = { does = "document.DocumentWriter.write_document", on = document.DocumentWriter, given = NewDocument, result = Optional(results.Result(call_observer.ObservedWithDataLosses(call_observer.ObservedContent))) }
--: Call = OneOf(Document_create_changed_document, Document_suggest_changes, Document_read_embedded_image, Document_find_source_range, DocumentReader_read_document, DocumentWriter_write_document)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Document = Optional(Function({ Document }, {})), DocumentReader = Optional(Function({ document.DocumentReader }, {})), DocumentWriter = Optional(Function({ document.DocumentWriter }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Document_originals = weak_map() --: is(Document_originals, Map(document.Document, document.Document))
local DocumentReader_originals = weak_map() --: is(DocumentReader_originals, Map(document.DocumentReader, document.DocumentReader))
local DocumentWriter_originals = weak_map() --: is(DocumentWriter_originals, Map(document.DocumentWriter, document.DocumentWriter))
local Document_whole = weak_map() --: is(Document_whole, Map(Document, document.Document))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.DocumentFormat(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(document.DocumentFormat, document.DocumentFormat))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.DocumentFormat(value)
	--: is(value, document.DocumentFormat)
	--: returns(String)
	return call_observer.format_record("DocumentFormat", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("file_extension", call_observer.quote_text(value.file_extension)))
end

function kinds.InlineStyle(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(document.InlineStyle, document.InlineStyle))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.InlineStyle(value)
	--: is(value, document.InlineStyle)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.FormulaNotation(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(document.FormulaNotation, document.FormulaNotation))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.FormulaNotation(value)
	--: is(value, document.FormulaNotation)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.StyleMark(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(document.StyleMark, document.StyleMark))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.StyleMark(value)
	--: is(value, document.StyleMark)
	--: returns(String)
	return call_observer.format_record("StyleMark", call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)) .. call_observer.format_field("text_style", texts.InlineStyle(value.text_style)))
end

function kinds.CodeMark(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(document.CodeMark, document.CodeMark))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.CodeMark(value)
	--: is(value, document.CodeMark)
	--: returns(String)
	return call_observer.format_record("CodeMark", call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)))
end

function kinds.LinkMark(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.LinkMark, LinkMark))
	local function create_observed_value(value)
		--: is(value, document.LinkMark)
		--: returns(LinkMark)
		local own = { discriminator = "link", start_byte = value.start_byte, end_byte = value.end_byte, destination = call_observer.create_content_wrapper(keeps(watcher, "LinkMark.destination")).create_observed_value(value.destination), title = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "LinkMark.title"))).create_observed_value(value.title) } --: is(own, LinkMark)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.LinkMark(value)
	--: is(value, LinkMark)
	--: returns(String)
	return call_observer.format_record("LinkMark", call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)) .. call_observer.format_field("destination", call_observer.text_from_content(value.destination)) .. call_observer.format_field("title", call_observer.create_optional_formatter(call_observer.text_from_content)(value.title)))
end

function kinds.ImageMark(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.ImageMark, ImageMark))
	local function create_observed_value(value)
		--: is(value, document.ImageMark)
		--: returns(ImageMark)
		local own = { discriminator = "image", start_byte = value.start_byte, end_byte = value.end_byte, destination = call_observer.create_content_wrapper(keeps(watcher, "ImageMark.destination")).create_observed_value(value.destination), title = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "ImageMark.title"))).create_observed_value(value.title), html_width = value.html_width, html_height = value.html_height } --: is(own, ImageMark)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.ImageMark(value)
	--: is(value, ImageMark)
	--: returns(String)
	return call_observer.format_record("ImageMark", call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)) .. call_observer.format_field("destination", call_observer.text_from_content(value.destination)) .. call_observer.format_field("title", call_observer.create_optional_formatter(call_observer.text_from_content)(value.title)) .. call_observer.format_field("html_width", call_observer.create_optional_formatter(call_observer.quote_text)(value.html_width)) .. call_observer.format_field("html_height", call_observer.create_optional_formatter(call_observer.quote_text)(value.html_height)))
end

function kinds.FormulaMark(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.FormulaMark, FormulaMark))
	local function create_observed_value(value)
		--: is(value, document.FormulaMark)
		--: returns(FormulaMark)
		local own = { discriminator = "formula", start_byte = value.start_byte, end_byte = value.end_byte, notation = value.notation, source = call_observer.create_content_wrapper(keeps(watcher, "FormulaMark.source")).create_observed_value(value.source), is_display = value.is_display } --: is(own, FormulaMark)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.FormulaMark(value)
	--: is(value, FormulaMark)
	--: returns(String)
	return call_observer.format_record("FormulaMark", call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)) .. call_observer.format_field("notation", texts.FormulaNotation(value.notation)) .. call_observer.format_field("source", call_observer.text_from_content(value.source)) .. call_observer.format_field("is_display", call_observer.text_from_boolean(value.is_display)))
end

function kinds.FootnoteMark(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.FootnoteMark, FootnoteMark))
	local function create_observed_value(value)
		--: is(value, document.FootnoteMark)
		--: returns(FootnoteMark)
		local own = { discriminator = "footnote", start_byte = value.start_byte, end_byte = value.end_byte, blocks = call_observer.create_list_wrapper(kinds.DocumentBlock(watcher)).create_observed_value(value.blocks) } --: is(own, FootnoteMark)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.FootnoteMark(value)
	--: is(value, FootnoteMark)
	--: returns(String)
	return call_observer.format_record("FootnoteMark", call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)) .. call_observer.format_field("blocks", call_observer.create_list_formatter(texts.DocumentBlock)(value.blocks)))
end

function kinds.CitedSource(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.CitedSource, CitedSource))
	local function create_observed_value(value)
		--: is(value, document.CitedSource)
		--: returns(CitedSource)
		local own = { key = call_observer.create_content_wrapper(keeps(watcher, "CitedSource.key")).create_observed_value(value.key), prefix = call_observer.create_content_wrapper(keeps(watcher, "CitedSource.prefix")).create_observed_value(value.prefix), suffix = call_observer.create_content_wrapper(keeps(watcher, "CitedSource.suffix")).create_observed_value(value.suffix) } --: is(own, CitedSource)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.CitedSource(value)
	--: is(value, CitedSource)
	--: returns(String)
	return call_observer.format_record("CitedSource", call_observer.format_field("key", call_observer.text_from_content(value.key)) .. call_observer.format_field("prefix", call_observer.text_from_content(value.prefix)) .. call_observer.format_field("suffix", call_observer.text_from_content(value.suffix)))
end

function kinds.CitationMark(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.CitationMark, CitationMark))
	local function create_observed_value(value)
		--: is(value, document.CitationMark)
		--: returns(CitationMark)
		local own = { discriminator = "citation", start_byte = value.start_byte, end_byte = value.end_byte, cited_sources = call_observer.create_list_wrapper(kinds.CitedSource(watcher)).create_observed_value(value.cited_sources) } --: is(own, CitationMark)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.CitationMark(value)
	--: is(value, CitationMark)
	--: returns(String)
	return call_observer.format_record("CitationMark", call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)) .. call_observer.format_field("cited_sources", call_observer.create_list_formatter(texts.CitedSource)(value.cited_sources)))
end

function kinds.InsertionMark(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.InsertionMark, InsertionMark))
	local function create_observed_value(value)
		--: is(value, document.InsertionMark)
		--: returns(InsertionMark)
		local own = { discriminator = "insertion", start_byte = value.start_byte, end_byte = value.end_byte, author_name = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "InsertionMark.author_name"))).create_observed_value(value.author_name), suggested_at_unix_seconds = value.suggested_at_unix_seconds } --: is(own, InsertionMark)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.InsertionMark(value)
	--: is(value, InsertionMark)
	--: returns(String)
	return call_observer.format_record("InsertionMark", call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)) .. call_observer.format_field("author_name", call_observer.create_optional_formatter(call_observer.text_from_content)(value.author_name)) .. call_observer.format_field("suggested_at_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.suggested_at_unix_seconds)))
end

function kinds.DeletionMark(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.DeletionMark, DeletionMark))
	local function create_observed_value(value)
		--: is(value, document.DeletionMark)
		--: returns(DeletionMark)
		local own = { discriminator = "deletion", start_byte = value.start_byte, end_byte = value.end_byte, author_name = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "DeletionMark.author_name"))).create_observed_value(value.author_name), suggested_at_unix_seconds = value.suggested_at_unix_seconds } --: is(own, DeletionMark)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.DeletionMark(value)
	--: is(value, DeletionMark)
	--: returns(String)
	return call_observer.format_record("DeletionMark", call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)) .. call_observer.format_field("author_name", call_observer.create_optional_formatter(call_observer.text_from_content)(value.author_name)) .. call_observer.format_field("suggested_at_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.suggested_at_unix_seconds)))
end

function kinds.CommentMark(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.CommentMark, CommentMark))
	local function create_observed_value(value)
		--: is(value, document.CommentMark)
		--: returns(CommentMark)
		local own = { discriminator = "comment", start_byte = value.start_byte, end_byte = value.end_byte, author_name = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "CommentMark.author_name"))).create_observed_value(value.author_name), text = call_observer.create_content_wrapper(keeps(watcher, "CommentMark.text")).create_observed_value(value.text) } --: is(own, CommentMark)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.CommentMark(value)
	--: is(value, CommentMark)
	--: returns(String)
	return call_observer.format_record("CommentMark", call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)) .. call_observer.format_field("author_name", call_observer.create_optional_formatter(call_observer.text_from_content)(value.author_name)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)))
end

function kinds.TagMark(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.TagMark, TagMark))
	local function create_observed_value(value)
		--: is(value, document.TagMark)
		--: returns(TagMark)
		local own = { discriminator = "tag", start_byte = value.start_byte, end_byte = value.end_byte, name = call_observer.create_content_wrapper(keeps(watcher, "TagMark.name")).create_observed_value(value.name) } --: is(own, TagMark)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TagMark(value)
	--: is(value, TagMark)
	--: returns(String)
	return call_observer.format_record("TagMark", call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)) .. call_observer.format_field("name", call_observer.text_from_content(value.name)))
end

function kinds.EmbedMark(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.EmbedMark, EmbedMark))
	local function create_observed_value(value)
		--: is(value, document.EmbedMark)
		--: returns(EmbedMark)
		local own = { discriminator = "embed", start_byte = value.start_byte, end_byte = value.end_byte, destination = call_observer.create_content_wrapper(keeps(watcher, "EmbedMark.destination")).create_observed_value(value.destination) } --: is(own, EmbedMark)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.EmbedMark(value)
	--: is(value, EmbedMark)
	--: returns(String)
	return call_observer.format_record("EmbedMark", call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)) .. call_observer.format_field("destination", call_observer.text_from_content(value.destination)))
end

function kinds.PlaceholderMark(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.PlaceholderMark, PlaceholderMark))
	local function create_observed_value(value)
		--: is(value, document.PlaceholderMark)
		--: returns(PlaceholderMark)
		local own = { discriminator = "placeholder", start_byte = value.start_byte, end_byte = value.end_byte, placeholder = call_observer.create_content_wrapper(keeps(watcher, "PlaceholderMark.placeholder")).create_observed_value(value.placeholder) } --: is(own, PlaceholderMark)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.PlaceholderMark(value)
	--: is(value, PlaceholderMark)
	--: returns(String)
	return call_observer.format_record("PlaceholderMark", call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)) .. call_observer.format_field("placeholder", call_observer.text_from_content(value.placeholder)))
end

function kinds.UnknownMark(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.UnknownMark, UnknownMark))
	local function create_observed_value(value)
		--: is(value, document.UnknownMark)
		--: returns(UnknownMark)
		local own = { discriminator = "unknown", start_byte = value.start_byte, end_byte = value.end_byte, description = call_observer.create_content_wrapper(keeps(watcher, "UnknownMark.description")).create_observed_value(value.description) } --: is(own, UnknownMark)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.UnknownMark(value)
	--: is(value, UnknownMark)
	--: returns(String)
	return call_observer.format_record("UnknownMark", call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)) .. call_observer.format_field("description", call_observer.text_from_content(value.description)))
end

function kinds.InlineMark(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.InlineMark, InlineMark))
	local function create_observed_value(value)
		--: is(value, document.InlineMark)
		--: returns(InlineMark)
		if value.discriminator == "style" then return kinds.StyleMark(watcher).create_observed_value(value)
		elseif value.discriminator == "code" then return kinds.CodeMark(watcher).create_observed_value(value)
		elseif value.discriminator == "link" then return kinds.LinkMark(watcher).create_observed_value(value)
		elseif value.discriminator == "image" then return kinds.ImageMark(watcher).create_observed_value(value)
		elseif value.discriminator == "formula" then return kinds.FormulaMark(watcher).create_observed_value(value)
		elseif value.discriminator == "footnote" then return kinds.FootnoteMark(watcher).create_observed_value(value)
		elseif value.discriminator == "citation" then return kinds.CitationMark(watcher).create_observed_value(value)
		elseif value.discriminator == "insertion" then return kinds.InsertionMark(watcher).create_observed_value(value)
		elseif value.discriminator == "deletion" then return kinds.DeletionMark(watcher).create_observed_value(value)
		elseif value.discriminator == "comment" then return kinds.CommentMark(watcher).create_observed_value(value)
		elseif value.discriminator == "tag" then return kinds.TagMark(watcher).create_observed_value(value)
		elseif value.discriminator == "embed" then return kinds.EmbedMark(watcher).create_observed_value(value)
		elseif value.discriminator == "placeholder" then return kinds.PlaceholderMark(watcher).create_observed_value(value)
		else return kinds.UnknownMark(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.InlineMark(value)
	--: is(value, InlineMark)
	--: returns(String)
		if value.discriminator == "style" then return texts.StyleMark(value)
		elseif value.discriminator == "code" then return texts.CodeMark(value)
		elseif value.discriminator == "link" then return texts.LinkMark(value)
		elseif value.discriminator == "image" then return texts.ImageMark(value)
		elseif value.discriminator == "formula" then return texts.FormulaMark(value)
		elseif value.discriminator == "footnote" then return texts.FootnoteMark(value)
		elseif value.discriminator == "citation" then return texts.CitationMark(value)
		elseif value.discriminator == "insertion" then return texts.InsertionMark(value)
		elseif value.discriminator == "deletion" then return texts.DeletionMark(value)
		elseif value.discriminator == "comment" then return texts.CommentMark(value)
		elseif value.discriminator == "tag" then return texts.TagMark(value)
		elseif value.discriminator == "embed" then return texts.EmbedMark(value)
		elseif value.discriminator == "placeholder" then return texts.PlaceholderMark(value)
		else return texts.UnknownMark(value) end
end

function kinds.ParagraphBlock(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.ParagraphBlock, ParagraphBlock))
	local function create_observed_value(value)
		--: is(value, document.ParagraphBlock)
		--: returns(ParagraphBlock)
		local own = { discriminator = "paragraph", text = call_observer.create_content_wrapper(keeps(watcher, "ParagraphBlock.text")).create_observed_value(value.text), marks = call_observer.create_list_wrapper(kinds.InlineMark(watcher)).create_observed_value(value.marks) } --: is(own, ParagraphBlock)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.ParagraphBlock(value)
	--: is(value, ParagraphBlock)
	--: returns(String)
	return call_observer.format_record("ParagraphBlock", call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("marks", call_observer.create_list_formatter(texts.InlineMark)(value.marks)))
end

function kinds.HeadingBlock(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.HeadingBlock, HeadingBlock))
	local function create_observed_value(value)
		--: is(value, document.HeadingBlock)
		--: returns(HeadingBlock)
		local own = { discriminator = "heading", text = call_observer.create_content_wrapper(keeps(watcher, "HeadingBlock.text")).create_observed_value(value.text), marks = call_observer.create_list_wrapper(kinds.InlineMark(watcher)).create_observed_value(value.marks), level = value.level, name = value.name } --: is(own, HeadingBlock)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.HeadingBlock(value)
	--: is(value, HeadingBlock)
	--: returns(String)
	return call_observer.format_record("HeadingBlock", call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("marks", call_observer.create_list_formatter(texts.InlineMark)(value.marks)) .. call_observer.format_field("level", call_observer.text_from_number(value.level)) .. call_observer.format_field("name", call_observer.create_optional_formatter(call_observer.quote_text)(value.name)))
end

function kinds.CodeBlock(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.CodeBlock, CodeBlock))
	local function create_observed_value(value)
		--: is(value, document.CodeBlock)
		--: returns(CodeBlock)
		local own = { discriminator = "code", text = call_observer.create_content_wrapper(keeps(watcher, "CodeBlock.text")).create_observed_value(value.text), marks = call_observer.create_list_wrapper(kinds.InlineMark(watcher)).create_observed_value(value.marks), language = value.language } --: is(own, CodeBlock)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.CodeBlock(value)
	--: is(value, CodeBlock)
	--: returns(String)
	return call_observer.format_record("CodeBlock", call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("marks", call_observer.create_list_formatter(texts.InlineMark)(value.marks)) .. call_observer.format_field("language", call_observer.create_optional_formatter(call_observer.quote_text)(value.language)))
end

function kinds.TextBlock(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.TextBlock, TextBlock))
	local function create_observed_value(value)
		--: is(value, document.TextBlock)
		--: returns(TextBlock)
		if value.discriminator == "paragraph" then return kinds.ParagraphBlock(watcher).create_observed_value(value)
		elseif value.discriminator == "heading" then return kinds.HeadingBlock(watcher).create_observed_value(value)
		else return kinds.CodeBlock(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TextBlock(value)
	--: is(value, TextBlock)
	--: returns(String)
		if value.discriminator == "paragraph" then return texts.ParagraphBlock(value)
		elseif value.discriminator == "heading" then return texts.HeadingBlock(value)
		else return texts.CodeBlock(value) end
end

function kinds.ListItem(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.ListItem, ListItem))
	local function create_observed_value(value)
		--: is(value, document.ListItem)
		--: returns(ListItem)
		local own = { blocks = call_observer.create_list_wrapper(kinds.DocumentBlock(watcher)).create_observed_value(value.blocks), is_checked = value.is_checked } --: is(own, ListItem)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.ListItem(value)
	--: is(value, ListItem)
	--: returns(String)
	return call_observer.format_record("ListItem", call_observer.format_field("blocks", call_observer.create_list_formatter(texts.DocumentBlock)(value.blocks)) .. call_observer.format_field("is_checked", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_checked)))
end

function kinds.ListBlock(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.ListBlock, ListBlock))
	local function create_observed_value(value)
		--: is(value, document.ListBlock)
		--: returns(ListBlock)
		local own = { discriminator = "list", items = call_observer.create_list_wrapper(kinds.ListItem(watcher)).create_observed_value(value.items), is_ordered = value.is_ordered, first_item_number = value.first_item_number } --: is(own, ListBlock)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.ListBlock(value)
	--: is(value, ListBlock)
	--: returns(String)
	return call_observer.format_record("ListBlock", call_observer.format_field("items", call_observer.create_list_formatter(texts.ListItem)(value.items)) .. call_observer.format_field("is_ordered", call_observer.text_from_boolean(value.is_ordered)) .. call_observer.format_field("first_item_number", call_observer.text_from_number(value.first_item_number)))
end

function kinds.QuoteBlock(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.QuoteBlock, QuoteBlock))
	local function create_observed_value(value)
		--: is(value, document.QuoteBlock)
		--: returns(QuoteBlock)
		local own = { discriminator = "quote", blocks = call_observer.create_list_wrapper(kinds.DocumentBlock(watcher)).create_observed_value(value.blocks) } --: is(own, QuoteBlock)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.QuoteBlock(value)
	--: is(value, QuoteBlock)
	--: returns(String)
	return call_observer.format_record("QuoteBlock", call_observer.format_field("blocks", call_observer.create_list_formatter(texts.DocumentBlock)(value.blocks)))
end

function kinds.GroupBlock(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.GroupBlock, GroupBlock))
	local function create_observed_value(value)
		--: is(value, document.GroupBlock)
		--: returns(GroupBlock)
		local own = { discriminator = "group", group_role = call_observer.create_content_wrapper(keeps(watcher, "GroupBlock.group_role")).create_observed_value(value.group_role), blocks = call_observer.create_list_wrapper(kinds.DocumentBlock(watcher)).create_observed_value(value.blocks) } --: is(own, GroupBlock)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.GroupBlock(value)
	--: is(value, GroupBlock)
	--: returns(String)
	return call_observer.format_record("GroupBlock", call_observer.format_field("group_role", call_observer.text_from_content(value.group_role)) .. call_observer.format_field("blocks", call_observer.create_list_formatter(texts.DocumentBlock)(value.blocks)))
end

function kinds.DocumentTableCell(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.DocumentTableCell, DocumentTableCell))
	local function create_observed_value(value)
		--: is(value, document.DocumentTableCell)
		--: returns(DocumentTableCell)
		local own = { blocks = call_observer.create_list_wrapper(kinds.DocumentBlock(watcher)).create_observed_value(value.blocks), is_header = value.is_header, align = value.align, column_span = value.column_span, row_span = value.row_span } --: is(own, DocumentTableCell)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.DocumentTableCell(value)
	--: is(value, DocumentTableCell)
	--: returns(String)
	return call_observer.format_record("DocumentTableCell", call_observer.format_field("blocks", call_observer.create_list_formatter(texts.DocumentBlock)(value.blocks)) .. call_observer.format_field("is_header", call_observer.text_from_boolean(value.is_header)) .. call_observer.format_field("align", call_observer.create_optional_formatter(call_observer.quote_text)(value.align)) .. call_observer.format_field("column_span", call_observer.text_from_number(value.column_span)) .. call_observer.format_field("row_span", call_observer.text_from_number(value.row_span)))
end

function kinds.TableBlock(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.TableBlock, TableBlock))
	local function create_observed_value(value)
		--: is(value, document.TableBlock)
		--: returns(TableBlock)
		local own = { discriminator = "table", rows = call_observer.create_list_wrapper(call_observer.create_list_wrapper(kinds.DocumentTableCell(watcher))).create_observed_value(value.rows) } --: is(own, TableBlock)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TableBlock(value)
	--: is(value, TableBlock)
	--: returns(String)
	return call_observer.format_record("TableBlock", call_observer.format_field("rows", call_observer.create_list_formatter(call_observer.create_list_formatter(texts.DocumentTableCell))(value.rows)))
end

function kinds.ThematicBreakBlock(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(document.ThematicBreakBlock, document.ThematicBreakBlock))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ThematicBreakBlock(_)
	--: is(_, document.ThematicBreakBlock)
	--: returns(String)
	return "ThematicBreakBlock"
end

function kinds.UnknownBlock(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.UnknownBlock, UnknownBlock))
	local function create_observed_value(value)
		--: is(value, document.UnknownBlock)
		--: returns(UnknownBlock)
		local own = { discriminator = "unknown", description = call_observer.create_content_wrapper(keeps(watcher, "UnknownBlock.description")).create_observed_value(value.description) } --: is(own, UnknownBlock)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.UnknownBlock(value)
	--: is(value, UnknownBlock)
	--: returns(String)
	return call_observer.format_record("UnknownBlock", call_observer.format_field("description", call_observer.text_from_content(value.description)))
end

function kinds.DocumentBlock(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.DocumentBlock, DocumentBlock))
	local function create_observed_value(value)
		--: is(value, document.DocumentBlock)
		--: returns(DocumentBlock)
		if value.discriminator == "paragraph" then return kinds.ParagraphBlock(watcher).create_observed_value(value)
		elseif value.discriminator == "heading" then return kinds.HeadingBlock(watcher).create_observed_value(value)
		elseif value.discriminator == "code" then return kinds.CodeBlock(watcher).create_observed_value(value)
		elseif value.discriminator == "list" then return kinds.ListBlock(watcher).create_observed_value(value)
		elseif value.discriminator == "quote" then return kinds.QuoteBlock(watcher).create_observed_value(value)
		elseif value.discriminator == "group" then return kinds.GroupBlock(watcher).create_observed_value(value)
		elseif value.discriminator == "table" then return kinds.TableBlock(watcher).create_observed_value(value)
		elseif value.discriminator == "thematic break" then return kinds.ThematicBreakBlock(watcher).create_observed_value(value)
		else return kinds.UnknownBlock(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.DocumentBlock(value)
	--: is(value, DocumentBlock)
	--: returns(String)
		if value.discriminator == "paragraph" then return texts.ParagraphBlock(value)
		elseif value.discriminator == "heading" then return texts.HeadingBlock(value)
		elseif value.discriminator == "code" then return texts.CodeBlock(value)
		elseif value.discriminator == "list" then return texts.ListBlock(value)
		elseif value.discriminator == "quote" then return texts.QuoteBlock(value)
		elseif value.discriminator == "group" then return texts.GroupBlock(value)
		elseif value.discriminator == "table" then return texts.TableBlock(value)
		elseif value.discriminator == "thematic break" then return texts.ThematicBreakBlock(value)
		else return texts.UnknownBlock(value) end
end

function kinds.Passage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Passage, Passage))
	local function create_observed_value(value)
		--: is(value, document.Passage)
		--: returns(Passage)
		local own = { block = kinds.TextBlock(watcher).create_observed_value(value.block), start_byte = value.start_byte, end_byte = value.end_byte } --: is(own, Passage)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Passage(value)
	--: is(value, Passage)
	--: returns(String)
	return call_observer.format_record("Passage", call_observer.format_field("block", texts.TextBlock(value.block)) .. call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)))
end

function kinds.SourceRange(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(document.SourceRange, document.SourceRange))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.SourceRange(value)
	--: is(value, document.SourceRange)
	--: returns(String)
	return call_observer.format_record("SourceRange", call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)))
end

function kinds.LinkTarget(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.LinkTarget, LinkTarget))
	local function create_observed_value(value)
		--: is(value, document.LinkTarget)
		--: returns(LinkTarget)
		local own = { link = kinds.LinkMark(watcher).create_observed_value(value.link), block = kinds.TextBlock(watcher).create_observed_value(value.block) } --: is(own, LinkTarget)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.LinkTarget(value)
	--: is(value, LinkTarget)
	--: returns(String)
	return call_observer.format_record("LinkTarget", call_observer.format_field("link", texts.LinkMark(value.link)) .. call_observer.format_field("block", texts.TextBlock(value.block)))
end

function kinds.ReplaceTextChange(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.ReplaceTextChange, ReplaceTextChange))
	local function create_observed_value(value)
		--: is(value, document.ReplaceTextChange)
		--: returns(ReplaceTextChange)
		local own = { discriminator = "replace text", block = kinds.TextBlock(watcher).create_observed_value(value.block), start_byte = value.start_byte, end_byte = value.end_byte, replacement_text = call_observer.create_content_wrapper(keeps(watcher, "ReplaceTextChange.replacement_text")).create_observed_value(value.replacement_text) } --: is(own, ReplaceTextChange)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.ReplaceTextChange(value)
	--: is(value, ReplaceTextChange)
	--: returns(String)
	return call_observer.format_record("ReplaceTextChange", call_observer.format_field("block", texts.TextBlock(value.block)) .. call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)) .. call_observer.format_field("replacement_text", call_observer.text_from_content(value.replacement_text)))
end

function kinds.AddMarkChange(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.AddMarkChange, AddMarkChange))
	local function create_observed_value(value)
		--: is(value, document.AddMarkChange)
		--: returns(AddMarkChange)
		local own = { discriminator = "add mark", block = kinds.TextBlock(watcher).create_observed_value(value.block), mark = kinds.InlineMark(watcher).create_observed_value(value.mark) } --: is(own, AddMarkChange)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.AddMarkChange(value)
	--: is(value, AddMarkChange)
	--: returns(String)
	return call_observer.format_record("AddMarkChange", call_observer.format_field("block", texts.TextBlock(value.block)) .. call_observer.format_field("mark", texts.InlineMark(value.mark)))
end

function kinds.RemoveMarkChange(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.RemoveMarkChange, RemoveMarkChange))
	local function create_observed_value(value)
		--: is(value, document.RemoveMarkChange)
		--: returns(RemoveMarkChange)
		local own = { discriminator = "remove mark", block = kinds.TextBlock(watcher).create_observed_value(value.block), mark = kinds.InlineMark(watcher).create_observed_value(value.mark) } --: is(own, RemoveMarkChange)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.RemoveMarkChange(value)
	--: is(value, RemoveMarkChange)
	--: returns(String)
	return call_observer.format_record("RemoveMarkChange", call_observer.format_field("block", texts.TextBlock(value.block)) .. call_observer.format_field("mark", texts.InlineMark(value.mark)))
end

function kinds.RemoveBlockChange(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.RemoveBlockChange, RemoveBlockChange))
	local function create_observed_value(value)
		--: is(value, document.RemoveBlockChange)
		--: returns(RemoveBlockChange)
		local own = { discriminator = "remove block", block = kinds.DocumentBlock(watcher).create_observed_value(value.block) } --: is(own, RemoveBlockChange)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.RemoveBlockChange(value)
	--: is(value, RemoveBlockChange)
	--: returns(String)
	return call_observer.format_record("RemoveBlockChange", call_observer.format_field("block", texts.DocumentBlock(value.block)))
end

function kinds.InsertBlocksChange(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.InsertBlocksChange, InsertBlocksChange))
	local function create_observed_value(value)
		--: is(value, document.InsertBlocksChange)
		--: returns(InsertBlocksChange)
		local own = { discriminator = "insert blocks", previous_block = call_observer.create_optional_wrapper(kinds.DocumentBlock(watcher)).create_observed_value(value.previous_block), blocks = call_observer.create_list_wrapper(kinds.DocumentBlock(watcher)).create_observed_value(value.blocks) } --: is(own, InsertBlocksChange)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.InsertBlocksChange(value)
	--: is(value, InsertBlocksChange)
	--: returns(String)
	return call_observer.format_record("InsertBlocksChange", call_observer.format_field("previous_block", call_observer.create_optional_formatter(texts.DocumentBlock)(value.previous_block)) .. call_observer.format_field("blocks", call_observer.create_list_formatter(texts.DocumentBlock)(value.blocks)))
end

function kinds.AcceptSuggestionChange(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.AcceptSuggestionChange, AcceptSuggestionChange))
	local function create_observed_value(value)
		--: is(value, document.AcceptSuggestionChange)
		--: returns(AcceptSuggestionChange)
		local own = { discriminator = "accept suggestion", block = kinds.TextBlock(watcher).create_observed_value(value.block), mark = kinds.InlineMark(watcher).create_observed_value(value.mark) } --: is(own, AcceptSuggestionChange)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.AcceptSuggestionChange(value)
	--: is(value, AcceptSuggestionChange)
	--: returns(String)
	return call_observer.format_record("AcceptSuggestionChange", call_observer.format_field("block", texts.TextBlock(value.block)) .. call_observer.format_field("mark", texts.InlineMark(value.mark)))
end

function kinds.RejectSuggestionChange(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.RejectSuggestionChange, RejectSuggestionChange))
	local function create_observed_value(value)
		--: is(value, document.RejectSuggestionChange)
		--: returns(RejectSuggestionChange)
		local own = { discriminator = "reject suggestion", block = kinds.TextBlock(watcher).create_observed_value(value.block), mark = kinds.InlineMark(watcher).create_observed_value(value.mark) } --: is(own, RejectSuggestionChange)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.RejectSuggestionChange(value)
	--: is(value, RejectSuggestionChange)
	--: returns(String)
	return call_observer.format_record("RejectSuggestionChange", call_observer.format_field("block", texts.TextBlock(value.block)) .. call_observer.format_field("mark", texts.InlineMark(value.mark)))
end

function kinds.DocumentChange(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.DocumentChange, DocumentChange))
	local function create_observed_value(value)
		--: is(value, document.DocumentChange)
		--: returns(DocumentChange)
		if value.discriminator == "replace text" then return kinds.ReplaceTextChange(watcher).create_observed_value(value)
		elseif value.discriminator == "add mark" then return kinds.AddMarkChange(watcher).create_observed_value(value)
		elseif value.discriminator == "remove mark" then return kinds.RemoveMarkChange(watcher).create_observed_value(value)
		elseif value.discriminator == "remove block" then return kinds.RemoveBlockChange(watcher).create_observed_value(value)
		elseif value.discriminator == "insert blocks" then return kinds.InsertBlocksChange(watcher).create_observed_value(value)
		elseif value.discriminator == "accept suggestion" then return kinds.AcceptSuggestionChange(watcher).create_observed_value(value)
		else return kinds.RejectSuggestionChange(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.DocumentChange(value)
	--: is(value, DocumentChange)
	--: returns(String)
		if value.discriminator == "replace text" then return texts.ReplaceTextChange(value)
		elseif value.discriminator == "add mark" then return texts.AddMarkChange(value)
		elseif value.discriminator == "remove mark" then return texts.RemoveMarkChange(value)
		elseif value.discriminator == "remove block" then return texts.RemoveBlockChange(value)
		elseif value.discriminator == "insert blocks" then return texts.InsertBlocksChange(value)
		elseif value.discriminator == "accept suggestion" then return texts.AcceptSuggestionChange(value)
		else return texts.RejectSuggestionChange(value) end
end

function kinds.SuggestedReplacements(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.SuggestedReplacements, SuggestedReplacements))
	local function create_observed_value(value)
		--: is(value, document.SuggestedReplacements)
		--: returns(SuggestedReplacements)
		local own = { author_name = value.author_name, suggested_at_unix_seconds = value.suggested_at_unix_seconds, text_replacements = call_observer.create_list_wrapper(kinds.ReplaceTextChange(watcher)).create_observed_value(value.text_replacements) } --: is(own, SuggestedReplacements)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.SuggestedReplacements(value)
	--: is(value, SuggestedReplacements)
	--: returns(String)
	return call_observer.format_record("SuggestedReplacements", call_observer.format_field("author_name", call_observer.quote_text(value.author_name)) .. call_observer.format_field("suggested_at_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.suggested_at_unix_seconds)) .. call_observer.format_field("text_replacements", call_observer.create_list_formatter(texts.ReplaceTextChange)(value.text_replacements)))
end

function kinds.Document(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.Document, Document))
	local function create_observed_value(value)
		--: is(value, document.Document)
		--: returns(Document)
		local own = { format = value.format, content = call_observer.create_content_wrapper(keeps(watcher, "Document.content")).create_observed_value(value.content), title = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "Document.title"))).create_observed_value(value.title), author_names = call_observer.create_list_wrapper(call_observer.create_content_wrapper(keeps(watcher, "Document.author_names"))).create_observed_value(value.author_names), blocks = call_observer.create_list_wrapper(kinds.DocumentBlock(watcher)).create_observed_value(value.blocks), create_changed_document = value.create_changed_document, suggest_changes = value.suggest_changes, read_embedded_image = value.read_embedded_image, find_source_range = value.find_source_range, link_targets = call_observer.create_optional_wrapper(call_observer.create_list_wrapper(kinds.LinkTarget(watcher))).create_observed_value(value.link_targets) } --: is(own, Document)
		if keeps(watcher, "CitedSource.key") and keeps(watcher, "CitedSource.prefix") and keeps(watcher, "CitedSource.suffix") and keeps(watcher, "CodeBlock.text") and keeps(watcher, "CommentMark.author_name") and keeps(watcher, "CommentMark.text") and keeps(watcher, "DeletionMark.author_name") and keeps(watcher, "Document.author_names") and keeps(watcher, "Document.content") and keeps(watcher, "Document.title") and keeps(watcher, "EmbedMark.destination") and keeps(watcher, "FormulaMark.source") and keeps(watcher, "GroupBlock.group_role") and keeps(watcher, "HeadingBlock.text") and keeps(watcher, "ImageMark.destination") and keeps(watcher, "ImageMark.title") and keeps(watcher, "InsertionMark.author_name") and keeps(watcher, "LinkMark.destination") and keeps(watcher, "LinkMark.title") and keeps(watcher, "ParagraphBlock.text") and keeps(watcher, "PlaceholderMark.placeholder") and keeps(watcher, "TagMark.name") and keeps(watcher, "UnknownBlock.description") and keeps(watcher, "UnknownMark.description") then Document_whole[own] = value end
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
		local own_create_changed_document = value.create_changed_document
		local own_suggest_changes = value.suggest_changes
		local own_read_embedded_image = value.read_embedded_image
		local own_find_source_range = value.find_source_range
		local kept = {} --: is(kept, List(document.Document))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			format = value.format,
			content = value.content,
			title = value.title,
			author_names = value.author_names,
			blocks = value.blocks,
			create_changed_document = own_create_changed_document and function(given, told)
			local given_noted = call_observer.create_list_wrapper(kinds.DocumentChange(watcher)).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_create_changed_document(call_observer.create_list_wrapper(kinds.DocumentChange(watcher)).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(kinds.Document(watcher)), watcher.began, function(result)
				local call = { does = "document.Document.create_changed_document", on = on(), given = given_noted, result = result } --: is(call, Document_create_changed_document)
				return call
			end)(told)
		end or nil,
			suggest_changes = own_suggest_changes and function(given, told)
			local given_noted = kinds.SuggestedReplacements(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_suggest_changes(kinds.SuggestedReplacements(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(kinds.Document(watcher)), watcher.began, function(result)
				local call = { does = "document.Document.suggest_changes", on = on(), given = given_noted, result = result } --: is(call, Document_suggest_changes)
				return call
			end)(told)
		end or nil,
			read_embedded_image = own_read_embedded_image and function(given, told)
			local given_noted = kinds.ImageMark(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_read_embedded_image(kinds.ImageMark(watcher).unwrap(given), own_told) end, call_observer.create_content_wrapper(keeps(watcher, "Document.read_embedded_image")), watcher.began, function(result)
				local call = { does = "document.Document.read_embedded_image", on = on(), given = given_noted, result = result } --: is(call, Document_read_embedded_image)
				return call
			end)(told)
		end or nil,
			find_source_range = own_find_source_range and function(given, told)
			local given_noted = kinds.Passage(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_source_range(kinds.Passage(watcher).unwrap(given), own_told) end, kinds.SourceRange(watcher), watcher.began, function(result)
				local call = { does = "document.Document.find_source_range", on = on(), given = given_noted, result = result } --: is(call, Document_find_source_range)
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
	return call_observer.format_record("Document", call_observer.format_field("format", texts.DocumentFormat(value.format)) .. call_observer.format_field("content", call_observer.text_from_content(value.content)) .. call_observer.format_field("title", call_observer.create_optional_formatter(call_observer.text_from_content)(value.title)) .. call_observer.format_field("author_names", call_observer.create_list_formatter(call_observer.text_from_content)(value.author_names)) .. call_observer.format_field("blocks", call_observer.create_list_formatter(texts.DocumentBlock)(value.blocks)) .. call_observer.format_field("link_targets", call_observer.create_optional_formatter(call_observer.create_list_formatter(texts.LinkTarget))(value.link_targets)))
end
function walks.Document(value, visitor)
	--: is(value, Document)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Document
	if take then take(value) end
end

function kinds.SerializedDocument(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.SerializedDocument, SerializedDocument))
	local function create_observed_value(value)
		--: is(value, document.SerializedDocument)
		--: returns(SerializedDocument)
		local own = { content = call_observer.create_content_wrapper(keeps(watcher, "SerializedDocument.content")).create_observed_value(value.content), format = value.format } --: is(own, SerializedDocument)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.SerializedDocument(value)
	--: is(value, SerializedDocument)
	--: returns(String)
	return call_observer.format_record("SerializedDocument", call_observer.format_field("content", call_observer.text_from_content(value.content)) .. call_observer.format_field("format", texts.DocumentFormat(value.format)))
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
		local own_read_document = value.read_document
		local kept = {} --: is(kept, List(document.DocumentReader))
		local function on() return kept[1] or value end
		local wrapped = {
			supported_formats = value.supported_formats,
			read_document = function(given, told)
			local given_noted = kinds.SerializedDocument(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_read_document(kinds.SerializedDocument(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(kinds.Document(watcher)), watcher.began, function(result)
				local call = { does = "document.DocumentReader.read_document", on = on(), given = given_noted, result = result } --: is(call, DocumentReader_read_document)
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
	return call_observer.format_record("DocumentReader", call_observer.format_field("supported_formats", call_observer.create_list_formatter(texts.DocumentFormat)(value.supported_formats)))
end
function walks.DocumentReader(value, visitor)
	--: is(value, document.DocumentReader)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.DocumentReader
	if take then take(value) end
end

function kinds.NewDocument(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.NewDocument, NewDocument))
	local function create_observed_value(value)
		--: is(value, document.NewDocument)
		--: returns(NewDocument)
		local own = { format = value.format, title = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "NewDocument.title"))).create_observed_value(value.title), blocks = call_observer.create_list_wrapper(kinds.DocumentBlock(watcher)).create_observed_value(value.blocks) } --: is(own, NewDocument)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.NewDocument(value)
	--: is(value, NewDocument)
	--: returns(String)
	return call_observer.format_record("NewDocument", call_observer.format_field("format", texts.DocumentFormat(value.format)) .. call_observer.format_field("title", call_observer.create_optional_formatter(call_observer.text_from_content)(value.title)) .. call_observer.format_field("blocks", call_observer.create_list_formatter(texts.DocumentBlock)(value.blocks)))
end

function kinds.DocumentWriter(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(document.DocumentWriter, document.DocumentWriter))
	local function unwrap(value)
		--: is(value, document.DocumentWriter)
		--: returns(document.DocumentWriter)
		return DocumentWriter_originals[value] or value
	end
	local function wrap(value)
		--: is(value, document.DocumentWriter)
		--: returns(document.DocumentWriter)
		local own_write_document = value.write_document
		local kept = {} --: is(kept, List(document.DocumentWriter))
		local function on() return kept[1] or value end
		local wrapped = {
			supported_formats = value.supported_formats,
			write_document = function(given, told)
			local given_noted = kinds.NewDocument(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_write_document(kinds.NewDocument(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(call_observer.create_content_wrapper(keeps(watcher, "DocumentWriter.write_document"))), watcher.began, function(result)
				local call = { does = "document.DocumentWriter.write_document", on = on(), given = given_noted, result = result } --: is(call, DocumentWriter_write_document)
				return call
			end)(told)
		end,
		} --: is(wrapped, document.DocumentWriter)
		kept[1] = wrapped
		DocumentWriter_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.DocumentWriter(value)
	--: is(value, document.DocumentWriter)
	--: returns(String)
	return call_observer.format_record("DocumentWriter", call_observer.format_field("supported_formats", call_observer.create_list_formatter(texts.DocumentFormat)(value.supported_formats)))
end
function walks.DocumentWriter(value, visitor)
	--: is(value, document.DocumentWriter)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.DocumentWriter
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

function M.DocumentWriter(value, watcher)
	--: is(value, document.DocumentWriter)
	--: is(watcher, Watcher)
	--: returns(document.DocumentWriter)
	return kinds.DocumentWriter(watcher).wrap(value)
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
	if call.does == "document.Document.create_changed_document" then
		walks.Document(call.on, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(walks.Document))(call.result, visitor)
	elseif call.does == "document.Document.suggest_changes" then
		walks.Document(call.on, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(walks.Document))(call.result, visitor)
	elseif call.does == "document.Document.read_embedded_image" then
		walks.Document(call.on, visitor)
	elseif call.does == "document.Document.find_source_range" then
		walks.Document(call.on, visitor)
	elseif call.does == "document.DocumentReader.read_document" then
		walks.DocumentReader(call.on, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(walks.Document))(call.result, visitor)
	else
		walks.DocumentWriter(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "document.Document.create_changed_document" then
		return texts.Document(call.on) .. ": create_changed_document(" .. call_observer.create_list_formatter(texts.DocumentChange)(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(texts.Document))(call.result)
	elseif call.does == "document.Document.suggest_changes" then
		return texts.Document(call.on) .. ": suggest_changes(" .. texts.SuggestedReplacements(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(texts.Document))(call.result)
	elseif call.does == "document.Document.read_embedded_image" then
		return texts.Document(call.on) .. ": read_embedded_image(" .. texts.ImageMark(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_content)(call.result)
	elseif call.does == "document.Document.find_source_range" then
		return texts.Document(call.on) .. ": find_source_range(" .. texts.Passage(call.given) .. ")" .. call_observer.create_result_formatter(texts.SourceRange)(call.result)
	elseif call.does == "document.DocumentReader.read_document" then
		return texts.DocumentReader(call.on) .. ": read_document(" .. texts.SerializedDocument(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(texts.Document))(call.result)
	else
		return texts.DocumentWriter(call.on) .. ": write_document(" .. texts.NewDocument(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(call_observer.text_from_content))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
