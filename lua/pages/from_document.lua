-- Creates a page from a document, so that the same code shows documents and HTML.
-- The text of a document becomes text nodes and is never parsed as HTML.
local documents = require("documents.document")
local formulas = require("pages.formulas")
local results = require("results")
local syntax = require("documents.syntax")
local dom_tree = require("pages.dom_tree")

local M = {}

--: local Element = dom_tree.Element
--: local Block = documents.DocumentBlock
--: local Mark = documents.InlineMark
-- get_syntax_tree: returns nil if the code can't be highlighted, or not yet.
-- get_image_replacement: without it, all images are shown.
--: Options = { get_syntax_tree = Function({ documents.CodeBlock }, { Optional(syntax.SyntaxNode) }), get_image_replacement = Optional(GetImageReplacement) }
--: is_data_type(Options)
-- Gets the address of an image. Returns what to show instead of it, or nil to show the image.
--: GetImageReplacement = Function({ String }, { Optional(ImageReplacementLink) })
-- label: comes after the text alternative of the image. target_url: without it, the replacement is plain text.
--: ImageReplacementLink = { label = String, target_url = Optional(String) }
-- Colors as CSS colors, font families as CSS font-family values.
-- is_embedded: the document is shown inside something else, such as a table cell, which has its own padding.
-- speech_color: for spoken text. Without it, spoken text has the accent color.
-- code_font_size_ratio: size of code relative to the text around it. Without it, 0.9.
--: DocumentStyle = { is_embedded = Optional(Boolean), speech_color = Optional(String), code_font_size_ratio = Optional(Number), text_color = String, secondary_text_color = String, background_color = String, raised_background_color = String, border_color = String, accent_color = String, font_size_px = Number, font_families = String, monospace_font_families = String, string_color = String, number_color = String, comment_color = String, name_color = String, insertion_color = String, deletion_color = String, comment_highlight_color = String }

local ELEMENTS_BY_TEXT_STYLE = { emphasized = "em", strong = "strong", struck = "s", underlined = "u", raised = "sup", lowered = "sub" }
--: is(ELEMENTS_BY_TEXT_STYLE, Map(String, String))

function M.create_style_sheet(document_style)
	--: is(document_style, DocumentStyle)
	--: returns(String)
	return (([[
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
INSIDE]]):gsub("%u%u%u%u+", { AROUND = document_style.is_embedded and "0" or "1.5em", INSIDE = document_style.is_embedded and "body > :first-child { margin-top: 0 }\nbody > :last-child { margin-bottom: 0 }\n" or "", PART = ("%g"):format(document_style.code_font_size_ratio or 0.9), TEXT = document_style.text_color, BACK = document_style.background_color, SIZE = ("%g"):format(document_style.font_size_px), FAMILIES = document_style.font_families, ACCENT = document_style.accent_color, LINE = document_style.border_color, FAINT = document_style.secondary_text_color, SPOKEN = document_style.speech_color or document_style.accent_color, FIXED = document_style.monospace_font_families, RAISED = document_style.raised_background_color, ADDED = document_style.insertion_color,
		REMOVED = document_style.deletion_color, MARKED = document_style.comment_highlight_color, WORD = document_style.string_color, NUMBER = document_style.number_color, COMMENT = document_style.comment_color, NAME = document_style.name_color }))
end

local function create_element(name, attributes)
	--: is(name, String); is(attributes, Optional(Map(String, String)))
	--: returns(Element)
	return dom_tree.create_element(name, attributes or {}, -1)
end

-- Also returns the block that each element was created from.
function M.create_page(document, options)
	--: is(document, documents.Document); is(options, Options)
	--: returns(dom_tree.Page, Map(Element, Block))
	local blocks_by_element, notes, is_name_used = {}, {}, {}
	--: is(is_name_used, Set(String))
	--: is(blocks_by_element, Map(Element, Block)); is(notes, List(documents.FootnoteMark))
	local add_blocks
	local target_blocks_by_link, ids_by_block = {}, {} --: is(target_blocks_by_link, Map(Mark, documents.TextBlock)); is(ids_by_block, Map(Block, String))
	for _, link_target in ipairs(document.link_targets or {}) do target_blocks_by_link[link_target.link] = link_target.block end

	local function create_unique_name(base_name)
		--: is(base_name, String)
		--: returns(String)
		local name, count = base_name, 0
		while is_name_used[name] do
			count = count + 1
			name = base_name .. "-" .. count
		end
		is_name_used[name] = true
		return name
	end
	-- For headings without a name. Uses the same rules as GitHub, so that links in a table of contents work.
	local function create_heading_id(text)
		--: is(text, String)
		--: returns(String)
		local base_name = text:lower():gsub("[%z\1-\31!-,./:-@%[-%^`{-~]", ""):gsub(" ", "-")
		return create_unique_name(base_name)
	end
	local function get_block_id(block)
		--: is(block, documents.TextBlock)
		--: returns(String)
		local id = ids_by_block[block]
		if id then return id end
		local new_id = "place"
		if block.discriminator == "heading" then
			local name = block.name
			new_id = name and create_unique_name(name) or create_heading_id(block.text)
		else new_id = create_unique_name(new_id) end
		ids_by_block[block] = new_id
		return new_id
	end

	-- Returns the element and whether it replaces the text of the mark. Otherwise the text goes into the element.
	local function create_mark_element(mark, text)
		--: is(mark, Mark); is(text, String)
		--: returns(Element, Boolean)
		if mark.discriminator == "style" then return mark.text_style == "spoken" and create_element("span", { class = "spoken" }) or create_element(ELEMENTS_BY_TEXT_STYLE[mark.text_style] or "span"), false
		-- data-written: pages.document_view and page/pdog/drawing_documents.js copy this text instead of the element's text.
		elseif mark.discriminator == "placeholder" then return create_element("span", { class = "substituted", title = mark.placeholder, ["data-written"] = mark.placeholder }), false
		elseif mark.discriminator == "code" then return create_element("code"), false
		elseif mark.discriminator == "link" then
			local title = mark.title
			local target_block = target_blocks_by_link[mark]
			local attributes = { href = target_block and "#" .. get_block_id(target_block) or mark.destination }
			--: is(attributes, Map(String, String))
			if title then attributes.title = title end
			return create_element("a", attributes), false
		elseif mark.discriminator == "image" then
			local title, get_image_replacement = mark.title, options.get_image_replacement
			local replacement = get_image_replacement and get_image_replacement(mark.destination)
			if replacement then
				local target_url = replacement.target_url
				local link = target_url and create_element("a", { href = target_url, title = mark.destination }) or create_element("span", { class = "said", title = mark.destination })
				dom_tree.append_child(link, dom_tree.create_text((text ~= "" and text .. " · " or "") .. replacement.label))
				return link, true
			end
			local attributes, width, height = { src = mark.destination, alt = text }, mark.html_width, mark.html_height
			--: is(attributes, Map(String, String))
			if title then attributes.title = title end
			if width then attributes.width = width end
			if height then attributes.height = height end
			return create_element("img", attributes), true
		elseif mark.discriminator == "formula" then
			local source = mark.source
			local formula = formulas.parse_formula(source, mark.notation, mark.is_display)
			if formula then return formula, true end
			-- pages.formulas can't parse it, so its source is shown.
			local code = create_element("code")
			dom_tree.append_child(code, dom_tree.create_text(source))
			return code, true
		elseif mark.discriminator == "footnote" then
			notes[#notes + 1] = mark
			local note_number = ("%d"):format(#notes)
			local superscript, link = create_element("sup"), create_element("a", { href = "#note-" .. note_number, id = "note-back-" .. note_number, role = "doc-noteref" })
			dom_tree.append_child(link, dom_tree.create_text(note_number))
			dom_tree.append_child(superscript, link)
			return superscript, true
		elseif mark.discriminator == "citation" then
			local citation_texts = {}
			--: is(citation_texts, List(String))
			for i, citation in ipairs(mark.cited_sources) do
				local prefix, suffix = citation.prefix, citation.suffix
				citation_texts[i] = (prefix ~= "" and prefix .. " " or "") .. citation.key .. (suffix ~= "" and " " .. suffix or "")
			end
			local span = create_element("span", { class = "said" })
			dom_tree.append_child(span, dom_tree.create_text("[" .. table.concat(citation_texts, "; ") .. "]"))
			return span, true
		elseif mark.discriminator == "insertion" then return create_element("ins"), false
		elseif mark.discriminator == "deletion" then return create_element("del"), false
		elseif mark.discriminator == "comment" then return create_element("span", { class = "comment-on", title = mark.text }), false
		elseif mark.discriminator == "tag" then return create_element("span", { class = "said", title = mark.name }), false
		elseif mark.discriminator == "embed" then return create_element("span", { class = "said", title = mark.destination }), false
		else return create_element("span", { class = "said", title = mark.description }), false end
	end

	-- Marks can overlap without one containing the other. Elements can't, so such a mark gets several elements.
	local function add_text(container, text, marks)
		--: is(container, Element); is(text, String); is(marks, List(Mark))
		--: returns()
		-- Line breaks in the text of a paragraph are forced line breaks.
		local function add_text_with_breaks(parent_element, part)
			--: is(parent_element, Element); is(part, String)
			--: returns()
			if container.name == "code" then return dom_tree.append_child(parent_element, dom_tree.create_text(part)) end
			for line, line_break in part:gmatch("([^\n]*)(\n?)") do
				if line ~= "" then dom_tree.append_child(parent_element, dom_tree.create_text(line)) end
				if line_break ~= "" then dom_tree.append_child(parent_element, create_element("br")) end
			end
		end
		local boundaries, is_boundary = {}, {}
		--: is(boundaries, List(Number)); is(is_boundary, Set(Number))
		local function add_boundary(byte_offset)
			--: is(byte_offset, Number)
			--: returns()
			if not is_boundary[byte_offset] then
				is_boundary[byte_offset] = true
				boundaries[#boundaries + 1] = byte_offset
			end
		end
		add_boundary(0)
		add_boundary(#text)
		for _, mark in ipairs(marks) do
			add_boundary(mark.start_byte)
			add_boundary(mark.end_byte)
		end
		table.sort(boundaries)
		-- Outer marks come before the marks in them.
		local ordered_marks, mark_index = {}, {}
		--: is(ordered_marks, List(Mark)); is(mark_index, Map(Mark, Number))
		for i, mark in ipairs(marks) do ordered_marks[i], mark_index[mark] = mark, i end
		table.sort(ordered_marks, function(first, second)
			--: is(first, Mark); is(second, Mark)
			if first.start_byte ~= second.start_byte then return first.start_byte < second.start_byte end
			if first.end_byte ~= second.end_byte then return first.end_byte > second.end_byte end
			return (mark_index[first] or 0) < (mark_index[second] or 0)
		end)
		--: OpenMark = { mark = Mark, element = Element }
		local open_marks, replaced_end = {}, 0
		--: is(open_marks, List(OpenMark))
		for i, start_byte in ipairs(boundaries) do
			local end_byte = boundaries[i + 1] or start_byte
			-- An element can only continue if all elements around it do.
			local kept_count = 0
			for k, open_mark in ipairs(open_marks) do
				if open_mark.mark.end_byte > start_byte then if kept_count == k - 1 then kept_count = k end end
			end
			for k = #open_marks, kept_count + 1, -1 do open_marks[k] = nil end
			local is_open = {}
			--: is(is_open, Set(Mark))
			for _, open_mark in ipairs(open_marks) do is_open[open_mark.mark] = true end
			for _, mark in ipairs(ordered_marks) do
				local is_empty = mark.start_byte == mark.end_byte and mark.start_byte == start_byte
				if is_empty or mark.start_byte <= start_byte and mark.end_byte > start_byte and not is_open[mark] then
					local last_open_mark = open_marks[#open_marks]
					local parent = last_open_mark and last_open_mark.element or container
					if start_byte >= replaced_end then
						local element, replaces_text = create_mark_element(mark, text:sub(mark.start_byte + 1, mark.end_byte))
						dom_tree.append_child(parent, element)
						if replaces_text then replaced_end = math.max(replaced_end, mark.end_byte) elseif not is_empty then open_marks[#open_marks + 1] = { mark = mark, element = element } end
					end
				end
			end
			if end_byte > start_byte and start_byte >= replaced_end then
				local last_open_mark = open_marks[#open_marks]
				add_text_with_breaks(last_open_mark and last_open_mark.element or container, text:sub(start_byte + 1, end_byte))
			end
		end
	end

	local function add_highlighted_code(parent, text, syntax_node)
		--: is(parent, Element); is(text, String); is(syntax_node, syntax.SyntaxNode)
		--: returns()
		local end_of_added = 0
		local function add_span(start_byte, end_byte, class)
			--: is(start_byte, Number); is(end_byte, Number); is(class, String)
			--: returns()
			if start_byte < end_of_added or end_byte <= start_byte or end_byte > #text then return end
			if start_byte > end_of_added then dom_tree.append_child(parent, dom_tree.create_text(text:sub(end_of_added + 1, start_byte))) end
			local span = create_element("span", { class = class })
			dom_tree.append_child(span, dom_tree.create_text(text:sub(start_byte + 1, end_byte)))
			dom_tree.append_child(parent, span)
			end_of_added = end_byte
		end
		local function walk(descendant, depth)
			--: is(descendant, syntax.SyntaxNode); is(depth, Number)
			--: returns()
			if descendant.node_type == "text" or descendant.node_type == "number" or descendant.node_type == "comment" then add_span(descendant.start_byte, descendant.end_byte, "s-" .. descendant.node_type) return end
			if descendant.node_type == "function" or descendant.node_type == "type" then
				local defined_name = descendant.name and descendant.name
				local name_position = defined_name and defined_name ~= "" and text:find(defined_name, descendant.start_byte + 1, true)
				if defined_name and name_position and name_position + #defined_name - 1 <= descendant.end_byte then add_span(name_position - 1, name_position - 1 + #defined_name, "s-name") end
			end
			-- Limits the recursion. Code written by hand isn't nested this deeply.
			if depth < 200 then for _, child_node in ipairs(descendant.child_nodes) do walk(child_node, depth + 1) end end
		end
		walk(syntax_node, 0)
		if end_of_added < #text then dom_tree.append_child(parent, dom_tree.create_text(text:sub(end_of_added + 1))) end
	end

	local function add_block(parent, block)
		--: is(parent, Element); is(block, Block)
		--: returns()
		local element = nil
		--: is(element, Optional(Element))
		if block.discriminator == "paragraph" then
			element = create_element("p", { dir = "auto" })
			add_text(element, block.text, block.marks)
		elseif block.discriminator == "heading" then
			element = create_element("h" .. math.max(1, math.min(6, block.level)), { dir = "auto" })
			element.attributes.id = get_block_id(block)
			add_text(element, block.text, block.marks)
		elseif block.discriminator == "code" then
			element = create_element("pre")
			local code, language = create_element("code"), block.language
			if language then code.attributes.class = "language-" .. language end
			dom_tree.append_child(element, code)
			local text, node = block.text, options.get_syntax_tree(block)
			if node and #block.marks == 0 then add_highlighted_code(code, text, node) else add_text(code, text, block.marks) end
		elseif block.discriminator == "list" then
			element = create_element(block.is_ordered and "ol" or "ul")
			if block.is_ordered and block.first_item_number ~= 1 then element.attributes.start = ("%d"):format(block.first_item_number) end
			-- A tight list, as in CommonMark: its items have no paragraphs of their own.
			local is_tight = true
			for _, item in ipairs(block.items) do
				for i, item_block in ipairs(item.blocks) do
					local is_plain = item_block.discriminator == "list" or item_block.discriminator == "paragraph" and i == 1
					is_tight = is_tight and is_plain
				end
			end
			for _, list_item in ipairs(block.items) do
				local li = create_element("li", { dir = "auto" })
				dom_tree.append_child(element, li)
				if list_item.is_checked ~= nil then
					li.attributes.class = "task"
					local box = create_element("input", { type = "checkbox", disabled = "" })
					if list_item.is_checked then box.attributes.checked = "" end
					dom_tree.append_child(li, box)
					dom_tree.append_child(li, dom_tree.create_text(" "))
				end
				for i, item_block in ipairs(list_item.blocks) do
					if item_block.discriminator == "paragraph" and i == 1 and (is_tight or list_item.is_checked ~= nil) then
						add_text(li, item_block.text, item_block.marks)
						blocks_by_element[li] = item_block
					else add_block(li, item_block) end
				end
			end
		elseif block.discriminator == "quote" then
			element = create_element("blockquote")
			add_blocks(element, block.blocks)
		elseif block.discriminator == "group" then
			-- Browsers and pages.box_tree collapse <details> by themselves.
			if block.group_role == "details" or block.group_role == "summary" then element = create_element(block.group_role) else element = create_element("div", { class = "group", title = block.group_role }) end
			add_blocks(element, block.blocks)
		elseif block.discriminator == "table" then
			element = create_element("table")
			for _, row in ipairs(block.rows) do
				local tr = create_element("tr")
				dom_tree.append_child(element, tr)
				for _, cell in ipairs(row) do
					local td = create_element(cell.is_header and "th" or "td", { dir = "auto" })
					local align = cell.align
					if align then td.attributes.align = align end
					if cell.column_span > 1 then td.attributes.colspan = ("%d"):format(cell.column_span) end
					if cell.row_span > 1 then td.attributes.rowspan = ("%d"):format(cell.row_span) end
					dom_tree.append_child(tr, td)
					local only_block = cell.blocks[1]
					if only_block and #cell.blocks == 1 and only_block.discriminator == "paragraph" then
						add_text(td, only_block.text, only_block.marks)
						blocks_by_element[td] = only_block
					else add_blocks(td, cell.blocks) end
				end
			end
		elseif block.discriminator == "thematic break" then element = create_element("hr")
		else
			element = create_element("p", { class = "unknown" })
			dom_tree.append_child(element, dom_tree.create_text(block.description))
		end
		blocks_by_element[element] = block
		dom_tree.append_child(parent, element)
	end
	function add_blocks(parent, blocks)
		--: is(parent, Element); is(blocks, List(Block))
		--: returns()
		for _, block in ipairs(blocks) do add_block(parent, block) end
	end

	local root, body = create_element("html"), create_element("body", { dir = "auto" })
	dom_tree.append_child(root, create_element("head"))
	dom_tree.append_child(root, body)
	add_blocks(body, document.blocks)
	if #notes > 0 then
		local section, list = create_element("div", { class = "notes", role = "doc-endnotes" }), create_element("ol")
		dom_tree.append_child(section, list)
		dom_tree.append_child(body, section)
		local note_index = 1
		-- A note can contain notes, which are added to the list meanwhile.
		while notes[note_index] do
			local note = notes[note_index]
			if not note then break end
			local note_number = ("%d"):format(note_index)
			local li = create_element("li", { id = "note-" .. note_number })
			dom_tree.append_child(list, li)
			add_blocks(li, note.blocks)
			local back_link = create_element("a", { href = "#note-back-" .. note_number, role = "doc-backlink" })
			dom_tree.append_child(back_link, dom_tree.create_text("↩"))
			local last_child = li.child_nodes[#li.child_nodes]
			local back_link_parent = li
			if last_child and last_child.discriminator == "element" and last_child.name == "p" then back_link_parent = last_child else end
			dom_tree.append_child(back_link_parent, dom_tree.create_text(" "))
			dom_tree.append_child(back_link_parent, back_link)
			note_index = note_index + 1
		end
	end
	-- Only now, as links can lead to later blocks.
	for element, block in pairs(blocks_by_element) do element.attributes.id = element.attributes.id or ids_by_block[block] end
	local page = { root = root, quirks_mode = "no" }
	--: is(page, dom_tree.Page)
	return page, blocks_by_element
end

return M
