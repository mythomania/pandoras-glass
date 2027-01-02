-- Converters from the blocks and marks of a document to the HTML of a formatted text (ui.page_description.FormattedTextElement), for
-- documents.document_conversion. Pages contain this HTML, and ui.formatted_text_view lays it out in windows. This file is also compiled to
-- JavaScript (ui.markup).
local document_block_converters = require("documents.document_block_converters")
local code_colors = require("ui.code_colors")
local document_content_kinds = require("documents.document_content_kinds")
local document_conversion = require("documents.document_conversion")
local documents = require("documents.document")
local footnote_numbering = require("documents.footnote_numbering")
local markup = require("ui.markup")
local nested_text_marks = require("documents.nested_text_marks")
local page_description = require("ui.page_description")
local results = require("results")
local syntax_highlighter = require("writing.syntax_highlighter")
local text_operations = require("unicode.text_operations")
local unique_names = require("documents.unique_names")

local M = {}

--: local HtmlNode = markup.HtmlNode
-- Returns the highlighted ranges of a code block in the order of the text, or nil if the code can't be highlighted, or not yet.
--: GetHighlightedRanges = Function({ documents.CodeBlock }, { Optional(List(syntax_highlighter.HighlightedRange)) })

local ELEMENTS_BY_TEXT_STYLE = { emphasized = "em", strong = "strong", struck = "s", underlined = "u", raised = "sup", lowered = "sub", highlighted = "mark" }
--: is(ELEMENTS_BY_TEXT_STYLE, Map(String, String))

-- marked_text_nodes: the list of the child nodes of mark_node to which the marked text is added, or nil if the node replaces that text.
-- note_after_mark: a text after the last piece of the mark, for what HTML can't express.
--: FormattedTextMarkMarkup = { mark_node = HtmlNode, marked_text_nodes = Optional(List(HtmlNode)), note_after_mark = Optional(String) }

local function create_mark_element(tag, attributes, note_after_mark)
	--: is(tag, String); is(attributes, List(markup.Attribute)); is(note_after_mark, Optional(String))
	--: returns(FormattedTextMarkMarkup)
	local marked_text_nodes = {} --: is(marked_text_nodes, List(HtmlNode))
	return { mark_node = markup.create_element(tag, attributes, marked_text_nodes), marked_text_nodes = marked_text_nodes, note_after_mark = note_after_mark }
end

local function create_mark_replacement(replacement_node)
	--: is(replacement_node, HtmlNode)
	--: returns(FormattedTextMarkMarkup)
	return { mark_node = replacement_node, marked_text_nodes = nil, note_after_mark = nil }
end

-- Adds the nodes of a marked text to the list. A mark without text gets no element. create_mark_markup: called for each piece of a mark.
function M.create_formatted_text_marked_text_handler(text_nodes, convert_text_segment, create_mark_markup)
	--: is(text_nodes, List(HtmlNode)); is(convert_text_segment, Function({ String, Number }, { List(HtmlNode) })); is(create_mark_markup, Function({ K }, { FormattedTextMarkMarkup }))
	--: returns(nested_text_marks.MarkedTextHandler(K))
	local open_marks = {} --: is(open_marks, List(FormattedTextMarkMarkup))
	local function add_node(node)
		--: is(node, HtmlNode)
		--: returns()
		local innermost_mark = open_marks[#open_marks]
		local sibling_nodes = innermost_mark and innermost_mark.marked_text_nodes or text_nodes
		sibling_nodes[#sibling_nodes + 1] = node
	end
	return {
		start_inline_mark_piece = function(mark) open_marks[#open_marks + 1] = create_mark_markup(mark) end,
		add_text_segment = function(segment_text, segment_start_byte)
			for _, node in ipairs(convert_text_segment(segment_text, segment_start_byte)) do add_node(node) end
		end,
		end_inline_mark_piece = function(_, is_first_piece_of_mark, is_last_piece_of_mark)
			local ended_mark = table.remove(open_marks)
			if not ended_mark then return end
			local marked_text_nodes, note = ended_mark.marked_text_nodes, ended_mark.note_after_mark
			local has_content = not marked_text_nodes or #marked_text_nodes > 0
			if has_content then add_node(ended_mark.mark_node) end
			if note and is_last_piece_of_mark and (has_content or is_first_piece_of_mark) then add_node(markup.create_text_node(" [" .. note .. "]")) end
		end,
	}
end

-- get_link_url: returns the value of href.
function M.create_formatted_text_mark_converters(formatted_text_id, get_link_url, create_image_node)
	--: is(formatted_text_id, String); is(get_link_url, Function({ documents.LinkMarkWithDestination(D) }, { String })); is(create_image_node, markup.CreateImageNode)
	--: returns(document_block_converters.InlineMarkConverters(D, B, document_conversion.MarkConversionContext(B, HtmlNode), FormattedTextMarkMarkup))
	return {
		convert_style_mark = function(mark, context) return create_mark_element(ELEMENTS_BY_TEXT_STYLE[mark.text_style] or "span", {}, nil) end,
		convert_code_mark = function(_, context) return create_mark_element("code", {}, nil) end,
		convert_link_mark = function(mark, context) return create_mark_element("a", markup.create_attribute_list():add("href", get_link_url(mark)):add("title", mark.title).list, nil) end,
		convert_image_mark = function(mark, context) return create_mark_replacement((create_image_node(mark.destination, context.get_marked_text(mark), mark.title))) end,
		convert_formula_mark = function(mark) return create_mark_replacement((markup.create_element("code", {}, { markup.create_text_node("[formula: " .. mark.source .. "]") }))) end,
		convert_footnote_mark = function(mark, context)
			local footnote_number = ("%d"):format(context.get_footnote_number(mark))
			return create_mark_replacement((markup.create_element("sup", {}, { markup.create_element("a", { { "href", "#" .. formatted_text_id .. "//note-" .. footnote_number }, { "id", formatted_text_id .. "//note-back-" .. footnote_number }, { "role", "doc-noteref" } }, { markup.create_text_node(footnote_number) }) })))
		end,
		convert_citation_mark = function(mark)
			local citation_texts = {}
			--: is(citation_texts, List(String))
			for i, cited_source in ipairs(mark.cited_sources) do
				citation_texts[i] = (cited_source.prefix ~= "" and cited_source.prefix .. " " or "") .. cited_source.key .. (cited_source.suffix ~= "" and " " .. cited_source.suffix or "")
			end
			return create_mark_replacement((markup.create_text_node("[" .. table.concat(citation_texts, "; ") .. "]")))
		end,
		convert_insertion_mark = function(_, context) return create_mark_element("ins", {}, nil) end,
		convert_deletion_mark = function(_, context) return create_mark_element("del", {}, nil) end,
		convert_comment_mark = function(mark, context) return create_mark_element("span", {}, "comment: " .. mark.text) end,
		convert_tag_mark = function(_, context) return create_mark_element("span", {}, nil) end,
		convert_embed_mark = function(mark, context) return create_mark_element("span", {}, "embedded: " .. mark.destination) end,
		convert_placeholder_mark = function(_, context) return create_mark_element("span", {}, nil) end,
		convert_unknown_mark = function(mark, context) return create_mark_element("span", {}, mark.description) end,
	}
end

local function create_plain_text_nodes(text)
	--: is(text, String)
	--: returns(List(HtmlNode))
	return { markup.create_text_node(text) }
end

-- Each highlighted range gets an element with its syntax style kind (ui.code_colors). highlighted_ranges: in the order of the text.
local function create_highlighted_text_nodes(segment_text, segment_start_byte, highlighted_ranges)
	--: is(segment_text, String); is(segment_start_byte, Number); is(highlighted_ranges, List(syntax_highlighter.HighlightedRange))
	--: returns(List(HtmlNode))
	local segment_length, cuts, kinds_before_cuts, last_cut = text_operations.utf8_byte_count(segment_text), {}, {}, 0
	--: is(cuts, List(Number)); is(kinds_before_cuts, List(String))
	for _, highlighted_range in ipairs(highlighted_ranges) do
		local syntax_style_kind = code_colors.get_syntax_style_kind(highlighted_range.highlight_name)
		-- A mark can start or end inside a range.
		local range_start, range_end = math.max(highlighted_range.start_byte - segment_start_byte, last_cut), math.min(highlighted_range.end_byte - segment_start_byte, segment_length)
		if syntax_style_kind and range_end > range_start then
			cuts[#cuts + 1], kinds_before_cuts[#kinds_before_cuts + 1] = range_start, ""
			cuts[#cuts + 1], kinds_before_cuts[#kinds_before_cuts + 1] = range_end, syntax_style_kind
			last_cut = range_end
		end
	end
	local nodes = {}
	--: is(nodes, List(HtmlNode))
	for i, part in ipairs(text_operations.split_at_utf8_byte_offsets(segment_text, cuts)) do
		local syntax_style_kind, text_node = kinds_before_cuts[i] or "", markup.create_text_node(part)
		if part ~= "" then nodes[#nodes + 1] = syntax_style_kind ~= "" and markup.create_element("span", { { "data-syntax", syntax_style_kind } }, { text_node }) or text_node end
	end
	return nodes
end

-- get_heading_id: returns the id of the element, which links lead to.
function M.create_formatted_text_block_converters(get_heading_id, get_highlighted_ranges)
	--: is(get_heading_id, Function({ documents.HeadingBlockWithMarks(K) }, { String })); is(get_highlighted_ranges, Function({ documents.CodeBlockWithMarks(K) }, { Optional(List(syntax_highlighter.HighlightedRange)) }))
	--: returns(document_block_converters.DocumentBlockConverters(B, K, document_conversion.BlockConversionContext(B, K, HtmlNode), HtmlNode))
	return {
		convert_paragraph_block = function(block, context) return markup.create_element("p", {}, context.convert_marked_text(block.text, block.marks, create_plain_text_nodes)) end,
		convert_heading_block = function(block, context) return markup.create_element(("h%d"):format(math.max(1, math.min(6, block.level))), { { "id", get_heading_id(block) } }, context.convert_marked_text(block.text, block.marks, create_plain_text_nodes)) end,
		convert_code_block = function(block, context)
			local language, highlighted_ranges = block.language, get_highlighted_ranges(block) or {}
			return markup.create_element("pre", {}, { markup.create_element("code", markup.create_attribute_list():add("class", language and "language-" .. language:gsub("%s.*$", "")).list, context.convert_marked_text(block.text, block.marks, function(segment_text, segment_start_byte) return create_highlighted_text_nodes(segment_text, segment_start_byte, highlighted_ranges) end)) })
		end,
		convert_list_block = function(block, context)
			local item_nodes = {}
			--: is(item_nodes, List(HtmlNode))
			for i, list_item in ipairs(block.items) do
				local is_checked, child_nodes = list_item.is_checked, context.convert_inner_blocks(list_item.blocks)
				if is_checked ~= nil then
					local checkbox, first_child = markup.create_element("input", markup.create_attribute_list():add("type", "checkbox"):add_if("checked", is_checked):add("disabled", "").list, {}), child_nodes[1]
					if first_child and first_child.discriminator == "element" and first_child.tag == "p" then table.insert(first_child.children, 1, checkbox)
					else table.insert(child_nodes, 1, (markup.create_element("p", {}, { checkbox }))) end
				end
				item_nodes[i] = markup.create_element("li", markup.create_attribute_list():add("data-checked", is_checked ~= nil and (is_checked and "true" or "false") or nil).list, child_nodes)
			end
			return markup.create_element(block.is_ordered and "ol" or "ul", markup.create_attribute_list():add("start", block.is_ordered and block.first_item_number ~= 1 and ("%d"):format(block.first_item_number) or nil).list, item_nodes)
		end,
		convert_quote_block = function(block, context) return markup.create_element("blockquote", {}, context.convert_inner_blocks(block.blocks)) end,
		convert_group_block = function(block, context)
			local is_collapsible = block.group_role == "details" or block.group_role == "summary"
			return markup.create_element(is_collapsible and block.group_role or "div", is_collapsible and {} or { { "title", block.group_role } }, context.convert_inner_blocks(block.blocks))
		end,
		convert_table_block = function(block, context)
			local row_nodes = {}
			--: is(row_nodes, List(HtmlNode))
			for row_index, row in ipairs(block.rows) do
				local cell_nodes = {}
				--: is(cell_nodes, List(HtmlNode))
				for cell_index, cell in ipairs(row) do
					-- data-align: the Content-Security-Policy of lua/web/server.lua doesn't allow `style` attributes.
					local attributes = markup.create_attribute_list():add("scope", cell.is_header and (row_index == 1 and "col" or "row") or nil):add("colspan", cell.column_span > 1 and ("%d"):format(cell.column_span) or nil)
						:add("rowspan", cell.row_span > 1 and ("%d"):format(cell.row_span) or nil):add("data-align", cell.align)
					cell_nodes[cell_index] = markup.create_element(cell.is_header and "th" or "td", attributes.list, context.convert_inner_blocks(cell.blocks))
				end
				row_nodes[row_index] = markup.create_element("tr", {}, cell_nodes)
			end
			return markup.create_element("table", {}, { markup.create_element("tbody", {}, row_nodes) })
		end,
		convert_thematic_break_block = function() return markup.create_element("hr", {}, {}) end,
		convert_unknown_block = function(block) return markup.create_element("p", {}, { markup.create_text_node("[" .. block.description .. "]") }) end,
	}
end

-- Returns the list of footnotes at the end of the text, each with a link back to its reference.
function M.create_formatted_text_footnote_nodes(formatted_text_id, footnotes, convert_inner_blocks)
	--: is(formatted_text_id, String); is(footnotes, List(documents.FootnoteMarkWithBlocks(B))); is(convert_inner_blocks, Function({ List(B) }, { List(HtmlNode) }))
	--: returns(List(HtmlNode))
	local item_nodes = {}
	--: is(item_nodes, List(HtmlNode))
	for i, footnote in ipairs(footnotes) do
		local footnote_number, child_nodes = ("%d"):format(i), convert_inner_blocks(footnote.blocks)
		local back_link, last_child = markup.create_element("a", { { "href", "#" .. formatted_text_id .. "//note-back-" .. footnote_number }, { "role", "doc-backlink" }, { "aria-label", "Back to the text" } }, { markup.create_text_node("↩") }), child_nodes[#child_nodes]
		if last_child and last_child.discriminator == "element" and last_child.tag == "p" then
			local paragraph_nodes = last_child.children
			paragraph_nodes[#paragraph_nodes + 1] = markup.create_text_node(" ")
			paragraph_nodes[#paragraph_nodes + 1] = back_link
		else child_nodes[#child_nodes + 1] = markup.create_element("p", {}, { back_link }) end
		item_nodes[i] = markup.create_element("li", { { "id", formatted_text_id .. "//note-" .. footnote_number } }, child_nodes)
	end
	return { markup.create_element("div", { { "role", "doc-endnotes" } }, { markup.create_element("ol", {}, item_nodes) }) }
end

-- The ids of the headings in a formatted text, and the links to them.
--: FormattedTextHeadingLinks = { get_heading_id = Function({ documents.HeadingBlock }, { String }), get_formatted_text_link_url = Function({ documents.LinkMark }, { String }) }

-- Headings without a name get one by the same rules as on GitHub, so that links in a table of contents work.
function M.create_formatted_text_heading_links(formatted_text_id, blocks)
	--: is(formatted_text_id, String); is(blocks, List(documents.DocumentBlock))
	--: returns(FormattedTextHeadingLinks)
	local create_unique_name, names_by_heading, is_heading_name = unique_names.create_unique_name_generator(), {}, {}
	--: is(names_by_heading, Map(documents.HeadingBlock, String)); is(is_heading_name, Set(String))
	local function add_headings(inner_blocks)
		--: is(inner_blocks, List(documents.DocumentBlock))
		--: returns()
		for _, block in ipairs(inner_blocks) do
			if block.discriminator == "heading" then
				local heading_name = create_unique_name(block.name or (text_operations.lowercase_ascii(block.text):gsub("[%c!-,./:-@%[-%^`{-~]", ""):gsub(" ", "-")))
				names_by_heading[block], is_heading_name[heading_name] = heading_name, true
			else document_content_kinds.visit_built_in_document_block_content(block, add_headings, function() end) end
		end
	end
	add_headings(blocks)
	for _, footnote in ipairs(footnote_numbering.number_footnotes(blocks, document_content_kinds.built_in).footnotes_in_order) do add_headings(footnote.blocks) end
	local function create_heading_id(heading_name)
		--: is(heading_name, String)
		--: returns(String)
		return formatted_text_id .. "/" .. markup.encode_key(heading_name)
	end
	return { get_heading_id = function(heading_block) return create_heading_id(names_by_heading[heading_block] or "") end, get_formatted_text_link_url = function(link_mark)
		local heading_name = text_operations.strip_prefix(link_mark.destination, "#")
		if heading_name and is_heading_name[heading_name] then return "#" .. create_heading_id(heading_name) end
		if not page_description.is_allowed_link_url(link_mark.destination) then error("a link can't lead to " .. link_mark.destination, 0) end
		return link_mark.destination
	end }
end

return M
