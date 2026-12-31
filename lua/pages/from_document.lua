-- A Document as a page: the same tree that HTML is read into, so that both are shown by the same code.
--
--   from_document.page(document, options) -> Page, sources: which block each element was made from
--   from_document.sheet(look) -> how it looks, as CSS
-- `page` only puts these together. Whoever wants something else puts them together in another way, such as with one more kind of block, or another function for one kind:
--   from_document.create_block_converters(…), create_mark_converters(…) -> what each kind becomes (documents.block_conversion). They are new each time, so one of them can be replaced
--   from_document.create_endnotes(notes, convert_blocks) -> the list of notes at the end
--   from_document.convert_to_nodes(blocks, conversion) -> the nodes, and which block each element was made from. from_document.create_page(nodes) -> Page
--   from_document.create_document_links(link_targets) -> where the links in a document lead
-- What stands in a document is put into the tree as text, never read as HTML.
local block_conversion = require("documents.block_conversion")
local content_kinds = require("documents.content_kinds")
local documents = require("documents.document")
local formulas = require("pages.formulas")
local nested_marks = require("documents.nested_marks")
local numbered_notes = require("documents.numbered_notes")
local results = require("results")
local syntax = require("documents.syntax")
local tree = require("pages.dom_tree")
local unique_names = require("documents.unique_names")

local M = {}

--: local Element = tree.Element
--: local Block = documents.Block
--: local Mark = documents.Mark
-- colored: how the text of a block of code is built, nil: it isn't known, or not yet.
-- instead(address): a link that stands where the picture with that address would be: what it says after the text of the picture, and where it leads, or nil: nowhere; nil: the picture is there. nil: always.
--: Options = { colored = Function({ documents.Code }, { Optional(syntax.Node) }), instead = Optional(GetImageReplacement) }
--: GetImageReplacement = Function({ String }, { Optional(ImageReplacementLink) })
--: ImageReplacementLink = { label = String, target_url = Optional(String) }
-- Colors as #rrggbb or #rrggbbaa. text_px: how large most text is. families: as CSS has them. fixed_part: how large code is, of the text around it, 0.9 if nil. spoken: of what somebody says; nil: as links. is_part: it's shown inside something else, such as a cell, which has the space around it.
--: DocumentStyle = { is_part = Optional(Boolean), spoken = Optional(String), fixed_part = Optional(Number), text = String, faint = String, background_color = String, raised = String, line = String, accent = String, text_px = Number, families = String, fixed_families = String, word = String, number = String, comment = String, name = String, added = String, removed = String, comment_highlight_color = String }

local LOOKS = { emphasized = "em", strong = "strong", struck = "s", underlined = "u", raised = "sup", lowered = "sub" }
--: is(LOOKS, Map(String, String))

function M.sheet(look)
	--: is(look, DocumentStyle)
	--: returns(String, Number)
	return ([[
html { color: TEXT; background: BACK; font: SIZEpx/1.5 FAMILIES }
body { margin: 0 auto; max-width: 46em; padding: AROUND }
h1, h2, h3, h4, h5, h6 { line-height: 1.25; margin: 1.4em 0 0.6em }
h1 { font-size: 1.8em } h2 { font-size: 1.45em } h3 { font-size: 1.2em } h4 { font-size: 1em } h5, h6 { font-size: 0.9em }
p, ul, ol, pre, table, blockquote { margin: 0.8em 0 }
li > ul, li > ol { margin: 0.2em 0 }
li { margin: 0.2em 0 }
a { color: ACCENT }
blockquote { padding: 0 0 0 1em; border-left: 3px solid LINE; color: FAINT }
code, pre { font-family: FIXED; font-size: PARTem }
code { background: RAISED; border-radius: 3px; padding: 0.1em 0.3em }
pre { background: RAISED; border-radius: 6px; padding: 0.8em 1em; overflow-x: auto; direction: ltr; text-align: left }
pre code { background: none; padding: 0; font-size: 1em }
table { border-collapse: collapse }
td, th { border: 1px solid LINE; padding: 0.3em 0.7em; vertical-align: top }
td:not([align]), th:not([align]) { text-align: start }
th { background: RAISED }
hr { border: 0; border-top: 1px solid LINE; margin: 1.5em 0 }
img { max-width: 100% }
ins { text-decoration-color: ADDED; background: ADDED }
del { background: REMOVED }
.comment-on { background: MARKED }
.said { color: FAINT; font-size: 0.9em }
.spoken { color: SPOKEN }
.substituted { display: inline-block; border-bottom: 1px dotted FAINT }
details { margin: 0.8em 0 }
summary { cursor: pointer; color: FAINT }
summary > p { display: inline; margin: 0 }
.unknown { color: FAINT; border: 1px dashed LINE; padding: 0.3em 0.7em }
.notes { border-top: 1px solid LINE; margin-top: 2em; font-size: 0.9em }
.task { list-style-type: none }
.s-text { color: WORD } .s-number { color: NUMBER } .s-comment { color: COMMENT; font-style: italic } .s-name { color: NAME }
INSIDE]]):gsub("%u%u%u%u+", { AROUND = look.is_part and "0" or "1.5em", INSIDE = look.is_part and "body > :first-child { margin-top: 0 }\nbody > :last-child { margin-bottom: 0 }\n" or "", PART = ("%g"):format(look.fixed_part or 0.9), TEXT = look.text, BACK = look.background_color, SIZE = ("%g"):format(look.text_px), FAMILIES = look.families, ACCENT = look.accent, LINE = look.line, FAINT = look.faint, SPOKEN = look.spoken or look.accent, FIXED = look.fixed_families, RAISED = look.raised, ADDED = look.added,
		REMOVED = look.removed, MARKED = look.comment_highlight_color, WORD = look.word, NUMBER = look.number, COMMENT = look.comment, NAME = look.name })
end

-- For what has blocks inside.
--: function InnerBlocksContext(B) return { convert_blocks = Function({ List(B) }, { List(tree.Node) }) } end
-- What a mark becomes depends on more than the mark. get_covered_text: gives all that is under it. convert_inner_nodes: gives what the text under it becomes.
--: function MarkContext(B) return { get_covered_text = Function({}, { String }), convert_inner_nodes = Function({}, { List(tree.Node) }), get_note_number = Function({ documents.NoteOf(B) }, { Number }), convert_blocks = Function({ List(B) }, { List(tree.Node) }) } end
--: extends(MarkContext(B), InnerBlocksContext(B))
-- convert_text: a text with its marks; the function says what a part without marks becomes. note_source(element, block): that this element shows the text of this block, for one that has no element of its own.
--: function BlockContext(B, K) return { convert_blocks = Function({ List(B) }, { List(tree.Node) }), convert_text = Function({ String, List(K), Function({ String }, { List(tree.Node) }) }, { List(tree.Node) }), note_source = Function({ Element, B }, {}), get_built_in_block = Function({ B }, { Optional(documents.BuiltInBlock(B, K)) }) } end
--: extends(BlockContext(B, K), InnerBlocksContext(B)); extends(BlockContext(B, K), content_kinds.BuiltInBlockGetter(B, K))
-- All that depends on which kinds there are.
--: function PageConversion(B, K) return { page_content_kinds = content_kinds.ContentKinds(B, K), convert_block_to_element = Function({ B, BlockContext(B, K) }, { Element }), convert_mark_to_node = Function({ K, MarkContext(B) }, { tree.Node }), convert_endnotes = Function({ List(documents.NoteOf(B)), Function({ List(B) }, { List(tree.Node) }) }, { List(tree.Node) }) } end

local function new(name, attributes)
	--: is(name, String); is(attributes, Optional(Map(String, String)))
	--: returns(Element)
	return tree.element(name, attributes or {}, -1)
end

local function create_element_around(name, attributes, nodes)
	--: is(name, String); is(attributes, Map(String, String)); is(nodes, List(tree.Node))
	--: returns(Element)
	local element = new(name, attributes)
	for _, node in ipairs(nodes) do tree.append_child(element, node) end
	return element
end

-- Marks ----------------------------------------------------------------------------------------------

-- get_link_url(link): where it leads on the page or elsewhere. get_image_replacement: as `instead` in Options
function M.create_mark_converters(get_link_url, get_image_replacement)
	--: is(get_link_url, Function({ documents.LinkOf(A) }, { String })); is(get_image_replacement, Optional(GetImageReplacement))
	--: returns(block_conversion.MarkConverters(A, B, MarkContext(B), tree.Node))
	return {
		convert_look = function(mark, context) return create_element_around(mark.text_style == "spoken" and "span" or LOOKS[mark.text_style] or "span", mark.text_style == "spoken" and { class = "spoken" } or {}, context.convert_inner_nodes()) end,
		convert_inline_code = function(_, context) return create_element_around("code", {}, context.convert_inner_nodes()) end,
		convert_link = function(mark, context) return create_element_around("a", { href = get_link_url(mark), title = mark.title }, context.convert_inner_nodes()) end,
		convert_picture = function(mark, context)
			local text = context.get_covered_text()
			local replacement = get_image_replacement and get_image_replacement(mark.address)
			if not replacement then return new("img", { src = mark.address, alt = text, title = mark.title }) end
			local url = replacement.target_url
			return create_element_around(url and "a" or "span", url and { href = url, title = mark.address } or { class = "said", title = mark.address }, { tree.text((text ~= "" and text .. " · " or "") .. replacement.label) })
		end,
		-- As it's written, as long as we can't read it.
		convert_formula = function(mark) return formulas.read(mark.source, mark.notation, mark.is_display) or create_element_around("code", {}, { tree.text(mark.source) }) end,
		convert_note = function(mark, context)
			local number = ("%d"):format(context.get_note_number(mark))
			return create_element_around("sup", {}, { create_element_around("a", { href = "#note-" .. number, id = "note-back-" .. number, role = "doc-noteref" }, { tree.text(number) }) })
		end,
		convert_citation = function(mark)
			local parts = {}
			--: is(parts, List(String))
			for i, one in ipairs(mark.cited) do parts[i] = (one.prefix ~= "" and one.prefix .. " " or "") .. one.key .. (one.suffix ~= "" and " " .. one.suffix or "") end
			return create_element_around("span", { class = "said" }, { tree.text("[" .. table.concat(parts, "; ") .. "]") })
		end,
		convert_insertion = function(_, context) return create_element_around("ins", {}, context.convert_inner_nodes()) end,
		convert_deletion = function(_, context) return create_element_around("del", {}, context.convert_inner_nodes()) end,
		convert_comment = function(mark, context) return create_element_around("span", { class = "comment-on", title = mark.text }, context.convert_inner_nodes()) end,
		convert_tag = function(mark, context) return create_element_around("span", { class = "said", title = mark.name }, context.convert_inner_nodes()) end,
		convert_embedded = function(mark, context) return create_element_around("span", { class = "said", title = mark.address }, context.convert_inner_nodes()) end,
		-- data-written: what copying gives instead of the text in it (pages.document_view, page/pdog/drawing_documents.js).
		convert_substituted = function(mark, context) return create_element_around("span", { class = "substituted", title = mark.placeholder, ["data-written"] = mark.placeholder }, context.convert_inner_nodes()) end,
		convert_unknown_mark = function(mark, context) return create_element_around("span", { class = "said", title = mark.description }, context.convert_inner_nodes()) end,
	}
end

-- Blocks ---------------------------------------------------------------------------------------------

local function create_text_nodes(text)
	--: is(text, String)
	--: returns(List(tree.Node))
	return { tree.text(text) }
end

-- A line break in the text of a paragraph is one that is to be seen.
local function create_text_nodes_with_line_breaks(text)
	--: is(text, String)
	--: returns(List(tree.Node))
	local nodes = {}
	--: is(nodes, List(tree.Node))
	for line, ends in text:gmatch("([^\n]*)(\n?)") do
		if line ~= "" then nodes[#nodes + 1] = tree.text(line) end
		if ends ~= "" then nodes[#nodes + 1] = new("br") end
	end
	return nodes
end

-- What of a program's text has a color, from its first byte on.
local function create_colored_nodes(text, node)
	--: is(text, String); is(node, syntax.Node)
	--: returns(List(tree.Node))
	local nodes, at = {}, 0
	--: is(nodes, List(tree.Node))
	local function put(from, to, class)
		--: is(from, Number); is(to, Number); is(class, String)
		--: returns()
		if from < at or to <= from or to > #text then return end
		if from > at then nodes[#nodes + 1] = tree.text(text:sub(at + 1, from)) end
		nodes[#nodes + 1] = create_element_around("span", { class = class }, { tree.text(text:sub(from + 1, to)) })
		at = to
	end
	local function walk(one, depth)
		--: is(one, syntax.Node); is(depth, Number)
		--: returns()
		if one.node_type == "text" or one.node_type == "number" or one.node_type == "comment" then put(one.from_byte, one.to_byte, "s-" .. one.node_type) return end
		if one.node_type == "function" or one.node_type == "type" then
			local name = one.name and one.name
			local found = name and name ~= "" and text:find(name, one.from_byte + 1, true)
			if name and found and found + #name - 1 <= one.to_byte then put(found - 1, found - 1 + #name, "s-name") end
		end
		-- As deep as somebody writes by hand.
		if depth < 200 then for _, inner in ipairs(one.nodes) do walk(inner, depth + 1) end end
	end
	walk(node, 0)
	if at < #text then nodes[#nodes + 1] = tree.text(text:sub(at + 1)) end
	return nodes
end

-- Without room between the items if none of them has more than one text.
local function is_tight_list(block, get_built_in_block)
	--: is(block, documents.ListBlockOf(B)); is(get_built_in_block, Function({ B }, { Optional(documents.BuiltInBlock(B, K)) }))
	--: returns(Boolean)
	local is_tight = true
	for _, item in ipairs(block.items) do
		for i, inner_block in ipairs(item.blocks) do
			local one = get_built_in_block(inner_block)
			local is_plain = one ~= nil and (one.discriminator == "list" or one.discriminator == "paragraph" and i == 1)
			is_tight = is_tight and is_plain
		end
	end
	return is_tight
end

local function append_all(element, nodes)
	--: is(element, Element); is(nodes, List(tree.Node))
	--: returns()
	for _, node in ipairs(nodes) do tree.append_child(element, node) end
end

-- get_heading_id(heading): what links call it. get_syntax_node: as `colored` in Options
function M.create_block_converters(get_heading_id, get_syntax_node)
	--: is(get_heading_id, Function({ documents.HeadingOf(K) }, { String })); is(get_syntax_node, Function({ documents.CodeOf(K) }, { Optional(syntax.Node) }))
	--: returns(block_conversion.BlockConverters(B, K, BlockContext(B, K), Element))
	return {
		convert_paragraph = function(block, context) return create_element_around("p", { dir = "auto" }, context.convert_text(block.text, block.marks, create_text_nodes_with_line_breaks)) end,
		convert_heading = function(block, context)
			-- Before its text, as a link in that can lead to another heading with the same name.
			local id = get_heading_id(block)
			return create_element_around("h" .. math.max(1, math.min(6, block.level)), { dir = "auto", id = id }, context.convert_text(block.text, block.marks, create_text_nodes_with_line_breaks))
		end,
		convert_code_block = function(block, context)
			local language, syntax_node = block.language, get_syntax_node(block)
			local nodes = syntax_node and #block.marks == 0 and create_colored_nodes(block.text, syntax_node) or context.convert_text(block.text, block.marks, create_text_nodes)
			return create_element_around("pre", {}, { create_element_around("code", { class = language and "language-" .. language }, nodes) })
		end,
		convert_list = function(block, context)
			local list, is_tight = new(block.is_numbered and "ol" or "ul", { start = block.is_numbered and block.first_number ~= 1 and ("%d"):format(block.first_number) or nil }), is_tight_list(block, context.get_built_in_block)
			for _, item in ipairs(block.items) do
				local has_checkbox = item.is_checked ~= nil
				local list_item = new("li", { dir = "auto", class = has_checkbox and "task" or nil })
				tree.append_child(list, list_item)
				if has_checkbox then append_all(list_item, { new("input", { type = "checkbox", disabled = "", checked = item.is_checked and "" or nil }), tree.text(" ") }) end
				for i, inner_block in ipairs(item.blocks) do
					local one = i == 1 and (is_tight or has_checkbox) and context.get_built_in_block(inner_block) or nil
					if one and one.discriminator == "paragraph" then
						append_all(list_item, context.convert_text(one.text, one.marks, create_text_nodes_with_line_breaks))
						context.note_source(list_item, inner_block)
					else append_all(list_item, context.convert_blocks({ inner_block })) end
				end
			end
			return list
		end,
		convert_quote = function(block, context) return create_element_around("blockquote", {}, context.convert_blocks(block.blocks)) end,
		convert_group = function(block, context)
			-- A browser folds <details> itself, and so does pages.box_tree.
			local is_folded = block.group_role == "details" or block.group_role == "summary"
			return create_element_around(is_folded and block.group_role or "div", is_folded and {} or { class = "group", title = block.group_role }, context.convert_blocks(block.blocks))
		end,
		convert_table = function(block, context)
			local element = new("table")
			for _, row in ipairs(block.rows) do
				local row_element = new("tr")
				tree.append_child(element, row_element)
				for _, cell in ipairs(row) do
					local cell_element = new(cell.is_heading and "th" or "td", { dir = "auto", align = cell.align, colspan = cell.columns > 1 and ("%d"):format(cell.columns) or nil, rowspan = cell.rows > 1 and ("%d"):format(cell.rows) or nil })
					tree.append_child(row_element, cell_element)
					local first_block = cell.blocks[1]
					local only = nil
					--: is(only, Optional(documents.BuiltInBlock(B, K)))
					if first_block and #cell.blocks == 1 then only = context.get_built_in_block(first_block) end
					if first_block and only and only.discriminator == "paragraph" then
						append_all(cell_element, context.convert_text(only.text, only.marks, create_text_nodes_with_line_breaks))
						context.note_source(cell_element, first_block)
					else append_all(cell_element, context.convert_blocks(cell.blocks)) end
				end
			end
			return element
		end,
		convert_line = function() return new("hr") end,
		convert_unknown_block = function(block) return create_element_around("p", { class = "unknown" }, { tree.text(block.description) }) end,
	}
end

-- Pages ----------------------------------------------------------------------------------------------

-- What links call a heading: its own name, or else the one that GitHub and most others give it, so that a list of contents works.
function M.get_heading_name(heading)
	--: is(heading, documents.HeadingOf(K))
	--: returns(String)
	return heading.name or (heading.text:lower():gsub("[%z\1-\31!-,./:-@%[-%^`{-~]", ""):gsub(" ", "-"))
end

-- Each leads back to where it belongs.
function M.create_endnotes(notes, convert_blocks)
	--: is(notes, List(documents.NoteOf(B))); is(convert_blocks, Function({ List(B) }, { List(tree.Node) }))
	--: returns(List(tree.Node))
	local list = new("ol")
	for i, note in ipairs(notes) do
		local number = ("%d"):format(i)
		local item = create_element_around("li", { id = "note-" .. number }, convert_blocks(note.blocks))
		tree.append_child(list, item)
		local last = item.nodes[#item.nodes]
		append_all(last and last.discriminator == "element" and last.name == "p" and last or item, { tree.text(" "), create_element_around("a", { href = "#note-back-" .. number, role = "doc-backlink" }, { tree.text("↩") }) })
	end
	return { create_element_around("div", { class = "notes", role = "doc-endnotes" }, { list }) }
end

function M.convert_to_nodes(blocks, conversion)
	--: is(blocks, List(B)); is(conversion, PageConversion(B, K))
	--: returns(List(tree.Node), Map(Element, B))
	local kinds, sources = conversion.page_content_kinds, {}
	--: is(sources, Map(Element, B))
	local numbered = numbered_notes.number_notes(blocks, kinds)
	local function get_note_number(note)
		--: is(note, documents.NoteOf(B))
		--: returns(Number)
		return numbered.note_numbers[note] or error("a note without a number", 0)
	end
	local convert_blocks = nil
	--: is(convert_blocks, Optional(Function({ List(B) }, { List(tree.Node) })))
	local function convert_inner_blocks(inner_blocks)
		--: is(inner_blocks, List(B))
		--: returns(List(tree.Node))
		local convert = convert_blocks
		return convert and convert(inner_blocks) or {}
	end
	local function convert_text(text, marks, convert_plain_text)
		--: is(text, String); is(marks, List(K)); is(convert_plain_text, Function({ String }, { List(tree.Node) }))
		--: returns(List(tree.Node))
		if #marks == 0 then return text ~= "" and convert_plain_text(text) or {} end
		local pieces = nested_marks.nest_marks(text, nested_marks.sort_marks_outermost_first(marks, kinds.get_mark_span), kinds.get_mark_span, kinds.is_text_replaced)
		return nested_marks.convert_pieces(nested_marks.drop_empty_pieces(pieces, kinds.get_mark_span, kinds.is_text_replaced), function(piece) return convert_plain_text(piece.piece_text) end, function(piece, convert_inner_nodes)
			return { conversion.convert_mark_to_node(piece.piece_mark, { get_covered_text = function() return nested_marks.get_covered_text(text, kinds.get_mark_span(piece.piece_mark)) end, convert_inner_nodes = convert_inner_nodes, get_note_number = get_note_number, convert_blocks = convert_inner_blocks }) }
		end)
	end
	local function note_source(element, block)
		--: is(element, Element); is(block, B)
		--: returns()
		sources[element] = block
	end
	local context = { convert_blocks = convert_inner_blocks, convert_text = convert_text, note_source = note_source, get_built_in_block = kinds.get_built_in_block }
	--: is(context, BlockContext(B, K))
	convert_blocks = function(inner_blocks)
		local nodes = {}
		--: is(nodes, List(tree.Node))
		for _, block in ipairs(inner_blocks) do
			local element = conversion.convert_block_to_element(block, context)
			note_source(element, block)
			nodes[#nodes + 1] = element
		end
		return nodes
	end
	local nodes = convert_inner_blocks(blocks)
	if #numbered.ordered_notes > 0 then
		for _, node in ipairs(conversion.convert_endnotes(numbered.ordered_notes, convert_inner_blocks)) do nodes[#nodes + 1] = node end
	end
	return nodes, sources
end

function M.create_page(nodes)
	--: is(nodes, List(tree.Node))
	--: returns(tree.Page)
	local page = { root = create_element_around("html", {}, { new("head"), create_element_around("body", { dir = "auto" }, nodes) }), quirks = "no" }
	--: is(page, tree.Page)
	return page
end

-- For links that a reader knows the target of. get_block_id: what links call this block. set_target_ids: gives the elements of the blocks that links lead to their IDs, once all links are converted, as a link can lead to what is before it.
--: DocumentLinks = { get_document_link_url = Function({ documents.Link }, { String }), get_block_id = Function({ documents.TextBlock }, { String }), set_target_ids = Function({ Map(Element, Block) }, {}) }

function M.create_document_links(link_targets)
	--: is(link_targets, List(documents.Lead))
	--: returns(DocumentLinks)
	local blocks_by_link, ids, get_unique_name = {}, {}, unique_names.create_unique_names()
	--: is(blocks_by_link, Map(documents.Link, documents.TextBlock)); is(ids, Map(Block, String))
	for _, one in ipairs(link_targets) do blocks_by_link[one.link] = one.block end
	local function get_block_id(block)
		--: is(block, documents.TextBlock)
		--: returns(String)
		local id = ids[block] or get_unique_name(block.discriminator == "heading" and M.get_heading_name(block) or "place")
		ids[block] = id
		return id
	end
	return { get_block_id = get_block_id, get_document_link_url = function(link)
		local target = blocks_by_link[link]
		return target and "#" .. get_block_id(target) or link.address
	end, set_target_ids = function(sources)
		for element, block in pairs(sources) do element.attributes.id = element.attributes.id or ids[block] end
	end }
end

function M.page(document, options)
	--: is(document, documents.Document); is(options, Options)
	--: returns(tree.Page, Map(Element, Block))
	local links = M.create_document_links(document.link_targets or {})
	local block_converters, mark_converters = M.create_block_converters(links.get_block_id, options.colored), M.create_mark_converters(links.get_document_link_url, options.instead)
	local nodes, sources = M.convert_to_nodes(document.blocks, {
		page_content_kinds = content_kinds.built_in,
		convert_block_to_element = function(block, context) return block_conversion.convert_block(block, block_converters, context) end,
		convert_mark_to_node = function(mark, context) return block_conversion.convert_mark(mark, mark_converters, context) end,
		convert_endnotes = M.create_endnotes,
	})
	links.set_target_ids(sources)
	return M.create_page(nodes), sources
end

return M
