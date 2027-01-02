-- Converts between the JSON of pandoc's syntax tree (pandoc-types 1.23) and document blocks.
local timestamps = require("documents.timestamps")
local documents = require("documents.document")
local json = require("web.json")
local nested_markup = require("documents.nested_markup")
local json_schema = require("net.json_schema")

local M = {}

--: local Block = documents.DocumentBlock
--: local TextBlock = documents.TextBlock
--: local Mark = documents.InlineMark
--: local Json = json.Json
-- serialize_pandoc_document(blocks, title, report_data_loss): Returns the document as the JSON that pandoc reads.
--: PandocDocumentSerializer = Function({ List(Block), Optional(String), nested_markup.DataLossCallback }, { String })
--: PandocDocument = { blocks = List(Block), title = Optional(String), author_names = List(String) }
--: TextWithMarks = { text = String, marks = List(Mark) }

-- The default limit of web.json is meant for data from strangers. Every table and list adds several levels here.
M.MAX_JSON_DEPTH = 400
local STYLE_BY_NODE_TYPE = { Emph = "emphasized", Strong = "strong", Strikeout = "struck", Underline = "underlined", Superscript = "raised", Subscript = "lowered" }
--: is(STYLE_BY_NODE_TYPE, Map(String, documents.InlineStyle))
local NODE_TYPE_BY_STYLE = { emphasized = "Emph", strong = "Strong", struck = "Strikeout", underlined = "Underline", raised = "Superscript", lowered = "Subscript" }
--: is(NODE_TYPE_BY_STYLE, Map(documents.InlineStyle, String))
local CHECKED_BOX, UNCHECKED_BOX = "\226\152\146", "\226\152\144"

local get_fields, get_items, get_text, get_number = json_schema.fields_from_json, json_schema.items_from_json, json_schema.text_from_json, json_schema.number_from_json
local function get_items_or_empty(value)
	--: is(value, Optional(Json))
	--: returns(List(Json))
	return get_items(value) or {}
end

-- Returns the node's type and content.
local function get_node(value)
	--: is(value, Optional(Json))
	--: returns(String, Optional(Json))
	local node_fields = get_fields(value)
	return node_fields and get_text(node_fields.t) or "", node_fields and node_fields.c
end

--: Attributes = { id = String, classes = List(String), value_by_name = Map(String, String) }
local function parse_attributes(value)
	--: is(value, Optional(Json))
	--: returns(Attributes)
	local attribute_items, classes, value_by_name = get_items_or_empty(value), {}, {}
	--: is(classes, List(String)); is(value_by_name, Map(String, String))
	for _, class in ipairs(get_items_or_empty(attribute_items[2])) do classes[#classes + 1] = get_text(class) end
	for _, key_value_pair in ipairs(get_items_or_empty(attribute_items[3])) do
		local key_and_value = get_items_or_empty(key_value_pair)
		value_by_name[get_text(key_and_value[1]) or ""] = get_text(key_and_value[2])
	end
	return { id = get_text(attribute_items[1]) or "", classes = classes, value_by_name = value_by_name }
end

local parse_blocks = nil
--: is(parse_blocks, Optional(Function({ List(Json) }, { List(Block) })))

local function parse_inlines(inline_nodes)
	--: is(inline_nodes, List(Json))
	--: returns(TextWithMarks)
	local text_parts, marks, byte_length = {}, {}, 0
	--: is(text_parts, List(String)); is(marks, List(Mark))
	local comment_by_id = {}
	--: is(comment_by_id, Map(String, documents.CommentMark))
	local function add_text(text)
		--: is(text, String)
		--: returns()
		text_parts[#text_parts + 1] = text
		byte_length = byte_length + #text
	end
	local add_inlines = nil
	--: is(add_inlines, Optional(Function({ List(Json) }, {})))
	local function add_inline(value)
		--: is(value, Json)
		--: returns()
		local node_type, node_content = get_node(value)
		local content_items, start_byte = get_items_or_empty(node_content), byte_length
		local function add_child_inlines(child_nodes)
			--: is(child_nodes, List(Json))
			--: returns()
			if add_inlines then add_inlines(child_nodes) end
		end
		local inline_style = STYLE_BY_NODE_TYPE[node_type]
		if inline_style then
			add_child_inlines(content_items)
			marks[#marks + 1] = { discriminator = "style", start_byte = start_byte, end_byte = byte_length, text_style = inline_style }
		elseif node_type == "Str" then add_text(get_text(node_content) or "")
		elseif node_type == "Space" or node_type == "SoftBreak" then add_text(" ")
		elseif node_type == "LineBreak" then add_text("\n")
		elseif node_type == "SmallCaps" then add_child_inlines(content_items)
		elseif node_type == "Quoted" then
			local is_single = get_node(content_items[1]) == "SingleQuote"
			add_text(is_single and "\226\128\152" or "\226\128\156")
			add_child_inlines(get_items_or_empty(content_items[2]))
			add_text(is_single and "\226\128\153" or "\226\128\157")
		elseif node_type == "Code" then
			add_text(get_text(content_items[2]) or "")
			marks[#marks + 1] = { discriminator = "code", start_byte = start_byte, end_byte = byte_length }
		elseif node_type == "Math" then
			add_text(get_text(content_items[2]) or "")
			marks[#marks + 1] = { discriminator = "formula", start_byte = start_byte, end_byte = byte_length, notation = "TeX", source = get_text(content_items[2]) or "", is_display = get_node(content_items[1]) == "DisplayMath" }
		elseif node_type == "RawInline" then marks[#marks + 1] = { discriminator = "unknown", start_byte = start_byte, end_byte = start_byte, description = (get_text(content_items[1]) or "") .. ": " .. (get_text(content_items[2]) or "") }
		elseif node_type == "Link" or node_type == "Image" then
			add_child_inlines(get_items_or_empty(content_items[2]))
			local link_target = get_items_or_empty(content_items[3])
			local destination, title = get_text(link_target[1]) or "", get_text(link_target[2]) or ""
			if node_type == "Link" then marks[#marks + 1] = { discriminator = "link", start_byte = start_byte, end_byte = byte_length, destination = destination, title = title ~= "" and title or nil }
			else
				local value_by_name = parse_attributes(content_items[1]).value_by_name
				marks[#marks + 1] = { discriminator = "image", start_byte = start_byte, end_byte = byte_length, destination = destination, title = title ~= "" and title or nil, html_width = value_by_name.width, html_height = value_by_name.height }
			end
		elseif node_type == "Note" then
			local note_blocks = parse_blocks and parse_blocks(content_items) or {}
			marks[#marks + 1] = { discriminator = "footnote", start_byte = start_byte, end_byte = start_byte, blocks = note_blocks }
		elseif node_type == "Cite" then
			add_child_inlines(get_items_or_empty(content_items[2]))
			local cited_sources = {}
			--: is(cited_sources, List(documents.CitedSource))
			for _, citation in ipairs(get_items_or_empty(content_items[1])) do
				local citation_fields = get_fields(citation)
				if citation_fields then cited_sources[#cited_sources + 1] = { key = get_text(citation_fields.citationId) or "", prefix = parse_inlines(get_items_or_empty(citation_fields.citationPrefix)).text, suffix = parse_inlines(get_items_or_empty(citation_fields.citationSuffix)).text:match("^,?%s*(.-)%s*$") or "" } end
			end
			marks[#marks + 1] = { discriminator = "citation", start_byte = start_byte, end_byte = byte_length, cited_sources = cited_sources }
		elseif node_type == "Span" then
			local span_attributes = parse_attributes(content_items[1])
			local class, id = span_attributes.classes[1] or "", span_attributes.value_by_name.id or ""
			local author_name, changed_at_unix_seconds = span_attributes.value_by_name.author, timestamps.parse(span_attributes.value_by_name.date or "")
			if class == "comment-start" then comment_by_id[id] = { discriminator = "comment", start_byte = byte_length, end_byte = byte_length, author_name = author_name, text = parse_inlines(get_items_or_empty(content_items[2])).text }
			elseif class == "comment-end" then
				local comment = comment_by_id[id]
				if comment then
					comment.end_byte = byte_length
					marks[#marks + 1] = comment
				end
			else
				add_child_inlines(get_items_or_empty(content_items[2]))
				if class == "insertion" then marks[#marks + 1] = { discriminator = "insertion", start_byte = start_byte, end_byte = byte_length, author_name = author_name, suggested_at_unix_seconds = changed_at_unix_seconds }
				elseif class == "deletion" then marks[#marks + 1] = { discriminator = "deletion", start_byte = start_byte, end_byte = byte_length, author_name = author_name, suggested_at_unix_seconds = changed_at_unix_seconds }
				elseif class == "mark" then marks[#marks + 1] = { discriminator = "style", start_byte = start_byte, end_byte = byte_length, text_style = "highlighted" } end
			end
		end
	end
	add_inlines = function(nodes) for _, value in ipairs(nodes) do add_inline(value) end end
	add_inlines(inline_nodes)
	return { text = table.concat(text_parts), marks = marks }
end

local function add_table_rows(row_nodes, is_header, header_column_count, table_rows)
	--: is(row_nodes, List(Json)); is(is_header, Boolean); is(header_column_count, Number); is(table_rows, List(List(documents.DocumentTableCell)))
	--: returns()
	for _, row in ipairs(row_nodes) do
		local cells = {}
		--: is(cells, List(documents.DocumentTableCell))
		for i, cell_node in ipairs(get_items_or_empty(get_items_or_empty(row)[2])) do
			local cell_items = get_items_or_empty(cell_node)
			cells[i] = { blocks = parse_blocks and parse_blocks(get_items_or_empty(cell_items[5])) or {}, is_header = is_header or i <= header_column_count, row_span = get_number(cell_items[3]) or 1, column_span = get_number(cell_items[4]) or 1 }
		end
		table_rows[#table_rows + 1] = cells
	end
end

local function add_block(value, block_list)
	--: is(value, Json); is(block_list, List(Block))
	--: returns()
	local node_type, node_content = get_node(value)
	local content_items = get_items_or_empty(node_content)
	local function parse_child_blocks(block_nodes)
		--: is(block_nodes, List(Json))
		--: returns(List(Block))
		return parse_blocks and parse_blocks(block_nodes) or {}
	end
	local function add_group(group_role, blocks)
		--: is(group_role, String); is(blocks, List(Block))
		--: returns()
		if #blocks > 0 then block_list[#block_list + 1] = { discriminator = "group", group_role = group_role, blocks = blocks } end
	end
	if node_type == "Para" or node_type == "Plain" then
		local inline_content = parse_inlines(content_items)
		block_list[#block_list + 1] = { discriminator = "paragraph", text = inline_content.text, marks = inline_content.marks }
	elseif node_type == "LineBlock" then
		local inline_nodes = {}
		--: is(inline_nodes, List(Json))
		for i, line in ipairs(content_items) do
			if i > 1 then inline_nodes[#inline_nodes + 1] = { discriminator = "object", fields = { t = "LineBreak" } } end
			for _, inline_node in ipairs(get_items_or_empty(line)) do inline_nodes[#inline_nodes + 1] = inline_node end
		end
		local inline_content = parse_inlines(inline_nodes)
		block_list[#block_list + 1] = { discriminator = "paragraph", text = inline_content.text, marks = inline_content.marks }
	elseif node_type == "Header" then
		local inline_content, id = parse_inlines(get_items_or_empty(content_items[3])), parse_attributes(content_items[2]).id
		block_list[#block_list + 1] = { discriminator = "heading", text = inline_content.text, marks = inline_content.marks, level = get_number(content_items[1]) or 1, name = id ~= "" and id or nil }
	elseif node_type == "CodeBlock" then block_list[#block_list + 1] = { discriminator = "code", text = get_text(content_items[2]) or "", marks = {}, language = parse_attributes(content_items[1]).classes[1] }
	elseif node_type == "RawBlock" then block_list[#block_list + 1] = { discriminator = "unknown", description = (get_text(content_items[1]) or "") .. ": " .. (get_text(content_items[2]) or "") }
	elseif node_type == "BlockQuote" then block_list[#block_list + 1] = { discriminator = "quote", blocks = parse_child_blocks(content_items) }
	elseif node_type == "BulletList" or node_type == "OrderedList" then
		local list_items = {}
		--: is(list_items, List(documents.ListItem))
		for i, item_node in ipairs(node_type == "BulletList" and content_items or get_items_or_empty(content_items[2])) do
			local blocks, is_checked = parse_child_blocks(get_items_or_empty(item_node)), nil
			--: is(is_checked, Optional(Boolean))
			local first_block = blocks[1]
			local first_text_block = first_block and documents.text_block_from_block(first_block)
			local checkbox = first_text_block and first_text_block.text:sub(1, 4)
			if first_text_block and (checkbox == CHECKED_BOX .. " " or checkbox == UNCHECKED_BOX .. " ") then
				is_checked = checkbox == CHECKED_BOX .. " "
				first_text_block.text = first_text_block.text:sub(5)
				for _, mark in ipairs(first_text_block.marks) do mark.start_byte, mark.end_byte = math.max(0, mark.start_byte - 4), math.max(0, mark.end_byte - 4) end
			end
			list_items[i] = { blocks = blocks, is_checked = is_checked }
		end
		block_list[#block_list + 1] = { discriminator = "list", items = list_items, is_ordered = node_type == "OrderedList", first_item_number = node_type == "OrderedList" and get_number(get_items_or_empty(content_items[1])[1]) or 1 }
	elseif node_type == "DefinitionList" then
		local blocks = {}
		--: is(blocks, List(Block))
		for _, definition_node in ipairs(content_items) do
			local term_and_definitions = get_items_or_empty(definition_node)
			local term_content = parse_inlines(get_items_or_empty(term_and_definitions[1]))
			blocks[#blocks + 1] = { discriminator = "group", group_role = "term", blocks = { { discriminator = "paragraph", text = term_content.text, marks = term_content.marks } } }
			for _, definition in ipairs(get_items_or_empty(term_and_definitions[2])) do blocks[#blocks + 1] = { discriminator = "group", group_role = "definition", blocks = parse_child_blocks(get_items_or_empty(definition)) } end
		end
		add_group("definitions", blocks)
	elseif node_type == "HorizontalRule" then block_list[#block_list + 1] = { discriminator = "thematic break" }
	elseif node_type == "Table" then
		local rows = {}
		--: is(rows, List(List(documents.DocumentTableCell)))
		add_table_rows(get_items_or_empty(get_items_or_empty(content_items[4])[2]), true, 0, rows)
		for _, body_node in ipairs(get_items_or_empty(content_items[5])) do
			local body_items = get_items_or_empty(body_node)
			add_table_rows(get_items_or_empty(body_items[3]), true, 0, rows)
			add_table_rows(get_items_or_empty(body_items[4]), false, get_number(body_items[2]) or 0, rows)
		end
		add_table_rows(get_items_or_empty(get_items_or_empty(content_items[6])[2]), false, 0, rows)
		block_list[#block_list + 1] = { discriminator = "table", rows = rows }
		add_group("caption", parse_child_blocks(get_items_or_empty(get_items_or_empty(content_items[2])[2])))
	elseif node_type == "Figure" then
		local blocks = parse_child_blocks(get_items_or_empty(content_items[3]))
		local caption = parse_child_blocks(get_items_or_empty(get_items_or_empty(content_items[2])[2]))
		-- The caption is often the alt text as well.
		if #caption > 0 and documents.plain_text_from_blocks(caption) ~= documents.plain_text_from_blocks(blocks) then blocks[#blocks + 1] = { discriminator = "group", group_role = "caption", blocks = caption } end
		add_group("figure", blocks)
	elseif node_type == "Div" then add_group(parse_attributes(content_items[1]).classes[1] or "part", parse_child_blocks(get_items_or_empty(content_items[2])))
	elseif node_type ~= "Null" then block_list[#block_list + 1] = { discriminator = "unknown", description = node_type } end
end
parse_blocks = function(block_nodes)
	--: is(block_nodes, List(Json))
	--: returns(List(Block))
	local block_list = {}
	--: is(block_list, List(Block))
	for _, block_node in ipairs(block_nodes) do add_block(block_node, block_list) end
	return block_list
end

local function get_metadata_text(value)
	--: is(value, Optional(Json))
	--: returns(String)
	local node_type, node_content = get_node(value)
	if node_type == "MetaInlines" then return parse_inlines(get_items_or_empty(node_content)).text
	elseif node_type == "MetaString" then return get_text(node_content) or ""
	elseif node_type == "MetaBlocks" then return documents.plain_text_from_blocks(parse_blocks and parse_blocks(get_items_or_empty(node_content)) or {}) else return "" end
end

function M.parse(text)
	--: is(text, String)
	--: returns(Optional(PandocDocument), Optional(String))
	local value, error_message = json.parse(text, M.MAX_JSON_DEPTH)
	local document_fields = get_fields(value)
	if not document_fields or not document_fields.blocks then return nil, error_message or "this isn't what pandoc writes" end
	local metadata, author_names = get_fields(document_fields.meta), {}
	--: is(author_names, List(String))
	local author_value = metadata and metadata.author
	local node_type, node_content = get_node(author_value)
	for _, author_node in ipairs(node_type == "MetaList" and get_items_or_empty(node_content) or { author_value }) do
		local author_name = get_metadata_text(author_node)
		if author_name ~= "" then author_names[#author_names + 1] = author_name end
	end
	local title = get_metadata_text(metadata and metadata.title)
	return { blocks = parse_blocks and parse_blocks(get_items_or_empty(document_fields.blocks)) or {}, title = title ~= "" and title or nil, author_names = author_names }, nil
end

-- Lists the fields of all image nodes. Changing them changes the tree. The address is the first item of the third item of `c`.
function M.list_image_nodes(value)
	--: is(value, Json)
	--: returns(List(json_schema.Fields))
	local image_nodes = {}
	--: is(image_nodes, List(json_schema.Fields))
	local function search(json_value)
		--: is(json_value, Json)
		--: returns()
		local array_items, object_fields = get_items(json_value), get_fields(json_value)
		if array_items then for _, child_value in ipairs(array_items) do search(child_value) end
		elseif object_fields then
			if object_fields.t == "Image" then image_nodes[#image_nodes + 1] = object_fields end
			for _, child_value in pairs(object_fields) do search(child_value) end
		end
	end
	search(value)
	return image_nodes
end

-- Ends each serialized node and becomes the comma between two nodes. JSON text never contains this byte unescaped.
local NODE_SEPARATOR = "\1"
local function serialize_array(text)
	--: is(text, String)
	--: returns(String)
	return "[" .. (text:gsub("\1$", ""):gsub("\1%]", "]"):gsub("\1", ",")) .. "]"
end
local function serialize_node(node_type, serialized_content)
	--: is(node_type, String); is(serialized_content, Optional(String))
	--: returns(String)
	return '{"t":"' .. node_type .. '"' .. (serialized_content and ',"c":' .. serialized_content or "") .. "}" .. NODE_SEPARATOR
end
local function serialize_attributes(id, class, key_value_pairs)
	--: is(id, String); is(class, Optional(String)); is(key_value_pairs, Optional(List(List(String))))
	--: returns(String)
	local serialized_pairs = {}
	--: is(serialized_pairs, List(String))
	for i, key_value_pair in ipairs(key_value_pairs or {}) do serialized_pairs[i] = "[" .. json.serialize_text(key_value_pair[1] or "") .. "," .. json.serialize_text(key_value_pair[2] or "") .. "]" end
	return "[" .. json.serialize_text(id) .. ",[" .. (class and json.serialize_text(class) or "") .. "],[" .. table.concat(serialized_pairs, ",") .. "]]"
end

local function serialize_plain_text(text)
	--: is(text, String)
	--: returns(String)
	local serialized_nodes, position = {}, 1
	--: is(serialized_nodes, List(String))
	while position <= #text do
		local text_part = text:match("^[^ \n\t]+", position) or text:match("^[ \t]+", position) or text:sub(position, position)
		if text_part == "\n" then serialized_nodes[#serialized_nodes + 1] = serialize_node("LineBreak")
		elseif text_part == " " then serialized_nodes[#serialized_nodes + 1] = serialize_node("Space")
		else serialized_nodes[#serialized_nodes + 1] = serialize_node("Str", json.serialize_text(text_part)) end
		position = position + #text_part
	end
	return table.concat(serialized_nodes)
end

local function serialize_pandoc_document(serialize_text_with_marks, blocks, title, report_data_loss)
	--: is(serialize_text_with_marks, nested_markup.TextWithMarksSerializer(Mark))
	--: is(blocks, List(Block)); is(title, Optional(String)); is(report_data_loss, nested_markup.DataLossCallback)
	--: returns(String)
	local comment_count, serialize_blocks = 0, nil
	--: is(serialize_blocks, Optional(Function({ List(Block) }, { String })))
	local function serialize_child_blocks(blocks_to_write)
		--: is(blocks_to_write, List(Block))
		--: returns(String)
		return serialize_blocks and serialize_blocks(blocks_to_write) or ""
	end
	local function create_node_markup(node_type, serialized_attributes)
		--: is(node_type, String); is(serialized_attributes, Optional(String))
		--: returns(nested_markup.MarkMarkup)
		return { opening = '{"t":"' .. node_type .. '","c":' .. (serialized_attributes and "[" .. serialized_attributes .. "," or "") .. "[", closing = "]" .. (serialized_attributes and "]" or "") .. "}" .. NODE_SEPARATOR, replacement = nil }
	end
	local function create_change_attributes(author_name, changed_at_unix_seconds, id)
		--: is(author_name, Optional(String)); is(changed_at_unix_seconds, Optional(Number)); is(id, Optional(String))
		--: returns(List(List(String)))
		local key_value_pairs = {}
		--: is(key_value_pairs, List(List(String)))
		if id then key_value_pairs[1] = { "id", id } end
		if author_name then key_value_pairs[#key_value_pairs + 1] = { "author", author_name } end
		if changed_at_unix_seconds then key_value_pairs[#key_value_pairs + 1] = { "date", timestamps.serialize(changed_at_unix_seconds) } end
		return key_value_pairs
	end
	local function serialize_inlines(block)
		--: is(block, TextBlock)
		--: returns(String)
		local text = serialize_text_with_marks(block.text, block.marks, serialize_plain_text, function(mark, marked_text)
			if mark.discriminator == "style" and mark.text_style == "highlighted" then return create_node_markup("Span", serialize_attributes("", "mark"))
			elseif mark.discriminator == "style" then return create_node_markup(NODE_TYPE_BY_STYLE[mark.text_style] or "Emph")
			elseif mark.discriminator == "code" then return { opening = "", closing = "", replacement = serialize_node("Code", "[" .. serialize_attributes("") .. "," .. json.serialize_text(marked_text) .. "]") }
			elseif mark.discriminator == "link" or mark.discriminator == "image" then
				local size_attributes = {}
				--: is(size_attributes, List(List(String)))
				if mark.discriminator == "image" then
					local width, height = mark.html_width, mark.html_height
					if width then size_attributes[1] = { "width", width } end
					if height then size_attributes[#size_attributes + 1] = { "height", height } end
				else end
				local node_markup = create_node_markup(mark.discriminator == "link" and "Link" or "Image", serialize_attributes("", nil, size_attributes))
				return { opening = node_markup.opening, closing = "],[" .. json.serialize_text(mark.destination) .. "," .. json.serialize_text(mark.title or "") .. "]]}" .. NODE_SEPARATOR, replacement = nil }
			elseif mark.discriminator == "formula" then
				if mark.notation ~= "TeX" then
					report_data_loss("a formula", "it isn't in TeX", marked_text)
					return nil
				end
				return { opening = "", closing = "", replacement = serialize_node("Math", '[{"t":"' .. (mark.is_display and "DisplayMath" or "InlineMath") .. '"},' .. json.serialize_text(mark.source) .. "]") }
			elseif mark.discriminator == "footnote" then return { opening = serialize_node("Note", serialize_array(serialize_child_blocks(mark.blocks))), closing = "", replacement = nil }
			elseif mark.discriminator == "citation" then
				local serialized_citations = {}
				--: is(serialized_citations, List(String))
				for i, cited_source in ipairs(mark.cited_sources) do
					serialized_citations[i] = '{"citationId":' .. json.serialize_text(cited_source.key) .. ',"citationPrefix":' .. serialize_array(serialize_plain_text(cited_source.prefix)) .. ',"citationSuffix":' .. serialize_array(serialize_plain_text(cited_source.suffix ~= "" and ", " .. cited_source.suffix or "")) ..
						',"citationMode":{"t":"NormalCitation"},"citationNoteNum":1,"citationHash":0}'
				end
				return create_node_markup("Cite", "[" .. table.concat(serialized_citations, ",") .. "]")
			elseif mark.discriminator == "insertion" then return create_node_markup("Span", serialize_attributes("", "insertion", create_change_attributes(mark.author_name, mark.suggested_at_unix_seconds, nil)))
			elseif mark.discriminator == "deletion" then return create_node_markup("Span", serialize_attributes("", "deletion", create_change_attributes(mark.author_name, mark.suggested_at_unix_seconds, nil)))
			elseif mark.discriminator == "comment" then
				comment_count = comment_count + 1
				local id = tostring(comment_count)
				return { opening = serialize_node("Span", "[" .. serialize_attributes("", "comment-start", create_change_attributes(mark.author_name or "", nil, id)) .. "," .. serialize_array(serialize_plain_text(mark.text)) .. "]"), closing = serialize_node("Span", "[" .. serialize_attributes("", "comment-end", create_change_attributes(nil, nil, id)) .. ",[]]"), replacement = nil }
			elseif mark.discriminator == "tag" then
				report_data_loss("that " .. mark.name .. " is a tag", "pandoc has none")
				return nil
			elseif mark.discriminator == "embed" then
				report_data_loss("the embedded content of " .. mark.destination, "it can't be found without the original location")
				return nil
			elseif mark.discriminator == "placeholder" then
				report_data_loss("that a placeholder was written", "pandoc has nothing for that", mark.placeholder)
				return nil
			else
				report_data_loss("something", "it wasn't understood when it was read", mark.description)
				return nil
			end
		end)
		return text
	end
	-- A "Plain" node has no space around it, unlike "Para".
	local function serialize_tight_blocks(blocks_to_write)
		--: is(blocks_to_write, List(Block))
		--: returns(String)
		local first_block = blocks_to_write[1]
		if first_block and first_block.discriminator == "paragraph" then
			local other_blocks = {}
			--: is(other_blocks, List(Block))
			for i = 2, #blocks_to_write do other_blocks[#other_blocks + 1] = blocks_to_write[i] end
			return serialize_array(serialize_node("Plain", serialize_array(serialize_inlines(first_block))) .. serialize_child_blocks(other_blocks))
		end
		return serialize_array(serialize_child_blocks(blocks_to_write))
	end
	serialize_blocks = function(blocks_to_write)
		--: is(blocks_to_write, List(Block))
		--: returns(String)
		local serialized_blocks = {}
		--: is(serialized_blocks, List(String))
		for _, block in ipairs(blocks_to_write) do
			if block.discriminator == "paragraph" then serialized_blocks[#serialized_blocks + 1] = serialize_node("Para", serialize_array(serialize_inlines(block)))
			elseif block.discriminator == "heading" then serialized_blocks[#serialized_blocks + 1] = serialize_node("Header", "[" .. block.level .. "," .. serialize_attributes(block.name or "") .. "," .. serialize_array(serialize_inlines(block)) .. "]")
			elseif block.discriminator == "code" then
				for _, mark in ipairs(block.marks) do report_data_loss(documents.get_type_label(mark.discriminator) .. " in code", "pandoc has nothing for this") end
				serialized_blocks[#serialized_blocks + 1] = serialize_node("CodeBlock", "[" .. serialize_attributes("", block.language) .. "," .. json.serialize_text(block.text:gsub("\n$", "")) .. "]")
			elseif block.discriminator == "quote" then serialized_blocks[#serialized_blocks + 1] = serialize_node("BlockQuote", serialize_array(serialize_child_blocks(block.blocks)))
			elseif block.discriminator == "thematic break" then serialized_blocks[#serialized_blocks + 1] = serialize_node("HorizontalRule")
			elseif block.discriminator == "unknown" then report_data_loss("something", "it wasn't understood when it was read", block.description)
			elseif block.discriminator == "list" then
				local serialized_items = {}
				--: is(serialized_items, List(String))
				for i, item in ipairs(block.items) do
					local item_blocks = item.blocks
					if item.is_checked ~= nil then
						local first_block, checkbox = item_blocks[1], (item.is_checked and CHECKED_BOX or UNCHECKED_BOX) .. " "
						local first_text_block = first_block and documents.text_block_from_block(first_block)
						local blocks_with_checkbox = { { discriminator = "paragraph", text = checkbox .. (first_text_block and first_text_block.text or ""), marks = {} } }
						--: is(blocks_with_checkbox, List(Block))
						for block_index = first_text_block and 2 or 1, #item_blocks do blocks_with_checkbox[#blocks_with_checkbox + 1] = item_blocks[block_index] end
						if first_text_block and #first_text_block.marks > 0 then
							-- The checkbox is a separate node because the marks count from the start of the text.
							serialized_items[i] = serialize_array(serialize_node("Plain", serialize_array(serialize_plain_text(checkbox) .. serialize_inlines(first_text_block))) .. serialize_child_blocks({ unpack(item_blocks, 2) }))
						else serialized_items[i] = serialize_tight_blocks(blocks_with_checkbox) end
					else serialized_items[i] = serialize_tight_blocks(item_blocks) end
				end
				if block.is_ordered then serialized_blocks[#serialized_blocks + 1] = serialize_node("OrderedList", "[[" .. block.first_item_number .. ',{"t":"Decimal"},{"t":"Period"}],[' .. table.concat(serialized_items, ",") .. "]]")
				else serialized_blocks[#serialized_blocks + 1] = serialize_node("BulletList", "[" .. table.concat(serialized_items, ",") .. "]") end
			elseif block.discriminator == "table" then
				local column_count, header_rows, body_rows = 0, {}, {}
				--: is(header_rows, List(String)); is(body_rows, List(String))
				for _, row in ipairs(block.rows) do
					local serialized_cells, row_width, is_header_row = {}, 0, #row > 0 and #body_rows == 0
					--: is(serialized_cells, List(String))
					for i, cell in ipairs(row) do
						is_header_row, row_width = is_header_row and cell.is_header, row_width + cell.column_span
						serialized_cells[i] = "[" .. serialize_attributes("") .. ',{"t":"AlignDefault"},' .. cell.row_span .. "," .. cell.column_span .. "," .. serialize_tight_blocks(cell.blocks) .. "]"
					end
					column_count = math.max(column_count, row_width)
					local serialized_row = "[" .. serialize_attributes("") .. ",[" .. table.concat(serialized_cells, ",") .. "]]"
					if is_header_row then header_rows[#header_rows + 1] = serialized_row else body_rows[#body_rows + 1] = serialized_row end
				end
				local column_specifications = {}
				--: is(column_specifications, List(String))
				for i = 1, column_count do column_specifications[i] = '[{"t":"AlignDefault"},{"t":"ColWidthDefault"}]' end
				serialized_blocks[#serialized_blocks + 1] = serialize_node("Table", "[" .. serialize_attributes("") .. ",[null,[]],[" .. table.concat(column_specifications, ",") .. "],[" .. serialize_attributes("") .. ",[" .. table.concat(header_rows, ",") .. "]],[[" .. serialize_attributes("") .. ",0,[],[" .. table.concat(body_rows, ",") .. "]]],[" .. serialize_attributes("") .. ",[]]]")
			elseif block.discriminator == "group" then serialized_blocks[#serialized_blocks + 1] = serialize_node("Div", "[" .. serialize_attributes("", block.group_role) .. "," .. serialize_array(serialize_child_blocks(block.blocks)) .. "]")
			else continue end
		end
		return table.concat(serialized_blocks)
	end
	local metadata = title and '{"title":{"t":"MetaString","c":' .. json.serialize_text(title) .. "}}" or "{}"
	local serialized_content = serialize_array(serialize_child_blocks(blocks))
	return '{"pandoc-api-version":[1,23,1],"meta":' .. metadata .. ',"blocks":' .. serialized_content .. "}"
end

function M.create_pandoc_document_serializer(serialize_text_with_marks)
	--: is(serialize_text_with_marks, nested_markup.TextWithMarksSerializer(Mark))
	--: returns(PandocDocumentSerializer)
	return function(blocks, title, report_data_loss) return serialize_pandoc_document(serialize_text_with_marks, blocks, title, report_data_loss) end
end

return M
