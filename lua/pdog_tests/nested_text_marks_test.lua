-- Nesting the marks of a text (lua/documents/nested_text_marks.lua), and a kind of mark that isn't in the library, in each output.
local document_block_converters = require("documents.document_block_converters")
local document_content_kinds = require("documents.document_content_kinds")
local document_conversion = require("documents.document_conversion")
local formatted_text_markup = require("ui.formatted_text_markup")
local from_document = require("pages.from_document")
local html = require("documents.html")
local markup = require("ui.markup")
local nested_markup = require("documents.nested_markup")
local nested_markup_writer = require("documents.nested_markup_writer")
local nested_text_marks = require("documents.nested_text_marks")
local page_html = require("pages.html")
local support = ...
local eq = support.eq

-- name: the events show it. replaced: whether something is shown in place of the text.
local function nest(text, marks)
	local events = {}
	nested_text_marks.nest_marks(text, marks, function(mark) return mark end, function(mark) return mark.replaced == true end, {
		start_inline_mark_piece = function(mark) events[#events + 1] = "<" .. mark.name .. ">" end,
		add_text_segment = function(segment_text, segment_start_byte) events[#events + 1] = segment_text .. segment_start_byte end,
		end_inline_mark_piece = function(mark, is_first_piece_of_mark, is_last_piece_of_mark) events[#events + 1] = "</" .. mark.name .. (is_first_piece_of_mark and " first" or "") .. (is_last_piece_of_mark and " last" or "") .. ">" end,
	})
	return table.concat(events)
end

local PRESSED_KEY_BLOCKS = { { discriminator = "paragraph", text = "Press Ctrl now", marks = { { discriminator = "pressed key", start_byte = 6, end_byte = 10 }, { discriminator = "style", text_style = "strong", start_byte = 8, end_byte = 14 } } } }
local KINDS = setmetatable({
	is_marked_text_replaced = function(mark) return mark.discriminator ~= "pressed key" and document_content_kinds.is_built_in_marked_text_replaced(mark) end,
	get_footnote_mark = function(mark) if mark.discriminator ~= "pressed key" then return document_content_kinds.get_built_in_footnote_mark(mark) end end,
}, { __index = document_content_kinds.built_in })
local function none() end
local function convert(block_converters, create_marked_text_handler)
	return document_conversion.convert_document_blocks(PRESSED_KEY_BLOCKS, {
		document_content_kinds = KINDS, create_marked_text_handler = create_marked_text_handler, convert_footnotes = none,
		convert_block = function(block, context) return { (document_block_converters.convert_document_block(block, block_converters, context)) } end,
	})
end

return {
	marks_that_overlap = function()
		eq(nest("abcdef", {}), "abcdef0", "no marks")
		eq(nest("", {}), "", "nothing")
		eq(nest("abcdef", { { name = "a", start_byte = 0, end_byte = 4 }, { name = "b", start_byte = 2, end_byte = 6 } }), "<a>ab0<b>cd2</b first></a first last><b>ef4</b last>", "overlapping")
		eq(nest("abcdef", { { name = "a", start_byte = 0, end_byte = 6 }, { name = "b", start_byte = 0, end_byte = 2 }, { name = "c", start_byte = 2, end_byte = 2 } }), "<a><b>ab0</b first last><c></c first last>cdef2</a first last>", "nested and empty")
		eq(nest("abcdef", { { name = "a", start_byte = 0, end_byte = 2 }, { name = "b", start_byte = 1, end_byte = 4 }, { name = "c", start_byte = 1, end_byte = 6 } }), "<a>a0<b><c>b1</c first></b first></a first last><b><c>cd2</c></b last><c>ef4</c last>", "three")
	end,
	marks_in_a_replaced_text = function()
		eq(nest("abcdef", { { name = "a", start_byte = 1, end_byte = 4, replaced = true }, { name = "b", start_byte = 2, end_byte = 3 }, { name = "c", start_byte = 3, end_byte = 6 } }), "a0<a></a first last><c>ef4</c first last>", "starting inside")
		eq(nest("abcdef", { { name = "a", start_byte = 0, end_byte = 3 }, { name = "b", start_byte = 1, end_byte = 4 }, { name = "c", start_byte = 2, end_byte = 6, replaced = true } }), "<a>a0<b>b1<c></c first last></b first></a first last><b></b last>", "a piece without content")
	end,
	added_kind_in_a_page = function()
		local mark_converters = from_document.create_dom_mark_converters(none, nil)
		local nodes = convert(from_document.create_dom_block_converters(none, none, none), function(text_nodes, convert_text_segment, context)
			return from_document.create_dom_marked_text_handler(text_nodes, convert_text_segment, function(mark)
				if mark.discriminator == "pressed key" then return require("pages.dom_tree").create_element("kbd", {}, -1) end
				return document_block_converters.convert_inline_mark(mark, mark_converters, context)
			end)
		end)
		eq(page_html.serialize(nodes[1]), '<p dir="auto">Press <kbd>Ct<strong>rl</strong></kbd><strong> now</strong></p>', "page")
	end,
	added_kind_in_a_formatted_text = function()
		local mark_converters = formatted_text_markup.create_formatted_text_mark_converters("text", none, none)
		local nodes = convert(formatted_text_markup.create_formatted_text_block_converters(none, none), function(text_nodes, convert_text_segment, context)
			return formatted_text_markup.create_formatted_text_marked_text_handler(text_nodes, convert_text_segment, function(mark)
				if mark.discriminator ~= "pressed key" then return document_block_converters.convert_inline_mark(mark, mark_converters, context) end
				local key_nodes = {}
				return { mark_node = markup.create_element("kbd", {}, key_nodes), marked_text_nodes = key_nodes }
			end)
		end)
		local function write(node) if node.text then return node.text end local parts = {} for i, child in ipairs(node.children) do parts[i] = write(child) end return "<" .. node.tag .. ">" .. table.concat(parts) .. "</" .. node.tag .. ">" end
		eq(write(nodes[1]), "<p>Press <kbd>Ct<strong>rl</strong></kbd><strong> now</strong></p>", "formatted text")
	end,
	added_kind_in_an_html_file = function()
		local block_converters, mark_converters = html.create_html_block_converters(none), html.create_html_mark_converters(none)
		eq(html.serialize_blocks_as_html(PRESSED_KEY_BLOCKS, {
			serialize_text_with_marks = function(text, marks, escape_text, create_mark_markup) return nested_markup.serialize_nested_marks(nested_markup_writer.create_nested_markup_writer, text, marks, function(mark) return mark end, escape_text, create_mark_markup) end,
			footnote_serializers = html.create_html_footnote_serializers(),
			serialize_html_block = function(block, context) return document_block_converters.convert_document_block(block, block_converters, context) end,
			create_html_mark_markup = function(mark, context)
				if mark.discriminator == "pressed key" then return { opening = "<kbd>", closing = "</kbd>" } end
				return document_block_converters.convert_inline_mark(mark, mark_converters, context)
			end,
		}, 1), "<p>Press <kbd>Ct<strong>rl</strong></kbd><strong> now</strong></p>\n", "HTML file")
	end,
}
