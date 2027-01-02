-- Converters from the blocks and marks of a short Markdown text to elements, such as the explanation of a name in ui.help_popup. They load
-- nothing: pictures are replaced by their alternative text, and links only show their text. HTML is left out. documents.short_markdown
-- creates plain text from the same Markdown, for screen readers.
local layout_functions = require("ui.layout_functions")
local code_colors = require("ui.code_colors")
local syntax_highlighter = require("writing.syntax_highlighter")
local document_block_converters = require("documents.document_block_converters")
local document_conversion = require("documents.document_conversion")
local documents = require("documents.document")
local elements = require("ui.elements")
local results = require("results")
local short_markdown = require("documents.short_markdown")
local display_lists = require("draw.display_list")

local M = {}

local max, min = math.max, math.min

-- line_color: the color of lines. should_fill_width: the elements use the whole available width.
--: MarkdownElementsOptions = {
--:   user_preferences = elements.UserPreferences, text_size_px = Number, text_color = Number, line_color = Number, text_halo = Optional(display_lists.Halo), should_fill_width = Boolean,
--:   max_bytes = Number,
--: }
--: is_data_type(MarkdownElementsOptions)
-- Creates elements that are placed below each other.
--: CreateMarkdownElements = Function({ String, MarkdownElementsOptions }, { List(elements.Element) })
-- For options of constructors that use it.
--: MarkdownElementsDependency = { create_markdown_elements = CreateMarkdownElements }
--: is_data_type(MarkdownElementsDependency)
-- What is left of max_bytes. Each converter subtracts the text that it shows.
--: TextByteBudget = { remaining_bytes = Number }
--: ElementConversionContext = document_conversion.BlockConversionContext(documents.DocumentBlock, documents.InlineMark, elements.Element)
--: ElementBlockConverters = document_block_converters.DocumentBlockConverters(documents.DocumentBlock, documents.InlineMark, ElementConversionContext, List(elements.Element))
-- Returns the name of the highlighting for a mark (ui.code_colors), or nil if its text looks like the text around it.
--: GetMarkHighlightName = Function({ documents.InlineMark }, { Optional(String) })

-- The names in ui.code_colors.
local HIGHLIGHT_NAMES_BY_STYLE = { emphasized = "text.emphasis", strong = "text.strong" } --: is(HIGHLIGHT_NAMES_BY_STYLE, Map(String, String))
local QUOTE_BAR_WIDTH_PX, LIST_INDENT_EM = 3, 1.5

local function take_text_within_budget(text, budget)
	--: is(text, String); is(budget, TextByteBudget)
	--: returns(String)
	local remaining_bytes = budget.remaining_bytes
	budget.remaining_bytes = remaining_bytes - #text
	return short_markdown.truncate(text, remaining_bytes)
end

local function create_highlighted_ranges(marks, length, name, get_mark_highlight_name)
	--: is(marks, List(documents.InlineMark)); is(length, Number); is(name, Optional(String)); is(get_mark_highlight_name, GetMarkHighlightName)
	--: returns(List(syntax_highlighter.HighlightedRange))
	local highlighted_ranges = {} --: is(highlighted_ranges, List(syntax_highlighter.HighlightedRange))
	if name then highlighted_ranges[1] = { start_byte = 0, end_byte = length, highlight_name = name } return highlighted_ranges end
	local sorted = {} --: is(sorted, List(documents.InlineMark))
	for i, mark in ipairs(marks) do sorted[i] = mark end
	table.sort(sorted, function(a, b) return a.start_byte < b.start_byte end)
	local covered_end = 0
	for _, mark in ipairs(sorted) do
		local kind = get_mark_highlight_name(mark)
		-- The ranges must not overlap when they are drawn, so only the outermost ones count.
		if kind and mark.start_byte >= covered_end and mark.start_byte < min(mark.end_byte, length) then
			covered_end = min(mark.end_byte, length)
			highlighted_ranges[#highlighted_ranges + 1] = { start_byte = mark.start_byte, end_byte = covered_end, highlight_name = kind }
		end
	end
	return highlighted_ranges
end

local function draw_bar(display_list, width, height, args) display_list:fill(0, 0, width, height, args[1] or 0) end
--: is(draw_bar, elements.DrawFunction)
-- Returns a layout that places the first child in a column of this width, and the second beside it.
local function create_indented_layout(indent_px, has_full_height)
	--: is(indent_px, Number); is(has_full_height, Boolean)
	--: returns(elements.LayoutManager)
	return { measure_intrinsic_widths = function(children)
		local min_width, max_width = children.get_child(2):measure_intrinsic_widths()
		return min_width + indent_px, max_width + indent_px
	end, place_children = function(children, available_space)
		local marker, content = children.get_child(1), children.get_child(2)
		local content_width, height = content:measure(max(1, available_space.width - indent_px), nil)
		content:set_position(indent_px, 0)
		local _, marker_height = marker:measure(has_full_height and QUOTE_BAR_WIDTH_PX or indent_px, has_full_height and height or nil)
		marker:set_position(0, 0)
		return content_width + indent_px, max(height, has_full_height and 0 or marker_height)
	end }
end
local QUOTE_LAYOUT, BLOCKS_LAYOUT, LIST_LAYOUT = create_indented_layout(12, true), layout_functions.create_column_layout(6), layout_functions.create_column_layout(2)
local list_item_layouts_by_width = {} --: is(list_item_layouts_by_width, Map(Number, elements.LayoutManager))

local function get_no_highlight_name() return nil end

-- For document_block_converters.convert_inline_mark.
M.mark_highlight_name_converters = {
	convert_style_mark = function(mark) return HIGHLIGHT_NAMES_BY_STYLE[mark.text_style] end, convert_code_mark = function() return "text.literal" end, convert_link_mark = function() return "markup.link.url" end,
	convert_image_mark = get_no_highlight_name, convert_formula_mark = get_no_highlight_name, convert_footnote_mark = get_no_highlight_name, convert_citation_mark = get_no_highlight_name,
	convert_insertion_mark = get_no_highlight_name, convert_deletion_mark = get_no_highlight_name, convert_comment_mark = get_no_highlight_name, convert_tag_mark = get_no_highlight_name,
	convert_embed_mark = get_no_highlight_name, convert_placeholder_mark = get_no_highlight_name, convert_unknown_mark = get_no_highlight_name,
}
--: is(M.mark_highlight_name_converters, document_block_converters.InlineMarkConverters(results.Content(String), documents.DocumentBlock, Nil, Optional(String)))

local function create_group_element(layout_manager, children)
	--: is(layout_manager, elements.LayoutManager); is(children, List(elements.Element))
	--: returns(elements.Element)
	return { discriminator = "group", layout_manager = layout_manager, children = children }
end

function M.create_element_block_converters(options, text_byte_budget, get_mark_highlight_name)
	--: is(options, MarkdownElementsOptions); is(text_byte_budget, TextByteBudget); is(get_mark_highlight_name, GetMarkHighlightName)
	--: returns(ElementBlockConverters)
	local user_preferences, text_size_px = options.user_preferences, options.text_size_px
	local function create_text_elements(text, marks, highlight_name, block_text_size_px, font_family)
		--: is(text, String); is(marks, List(documents.InlineMark)); is(highlight_name, Optional(String)); is(block_text_size_px, Number); is(font_family, Optional(String))
		--: returns(List(elements.Element))
		if not text:find("%S") then return {} end
		local find_text_style_in_font, shown_text = user_preferences.find_text_style_in_font, take_text_within_budget(text, text_byte_budget)
		return { { discriminator = "text", text = shown_text, style = font_family and find_text_style_in_font and find_text_style_in_font(block_text_size_px, font_family) or user_preferences.get_text_style(block_text_size_px), color = options.text_color, text_halo = options.text_halo, should_fill_width = options.should_fill_width,
			highlighted_ranges = not font_family and create_highlighted_ranges(marks, min(#text, #shown_text), highlight_name, get_mark_highlight_name) or nil, highlight_colors = code_colors.get_syntax_colors(options.text_color) } }
	end
	return {
		convert_paragraph_block = function(block) return create_text_elements(block.text, block.marks, nil, text_size_px, nil) end,
		convert_heading_block = function(block) return create_text_elements(block.text, block.marks, "text.strong", text_size_px + max(0, 3 - block.level), nil) end,
		convert_code_block = function(block) return create_text_elements((block.text:gsub("\n+$", "")), block.marks, nil, text_size_px - 1, "fixed") end,
		convert_list_block = function(block, context)
			local width = text_size_px * (block.is_ordered and 1.5 + 0.5 * #tostring(block.first_item_number + #block.items) or LIST_INDENT_EM * 0.75)
			local layout_manager = list_item_layouts_by_width[width] or create_indented_layout(width, false)
			list_item_layouts_by_width[width] = layout_manager
			local rows = {} --: is(rows, List(elements.Element))
			for i, item in ipairs(block.items) do
				if text_byte_budget.remaining_bytes <= 0 then break end
				local marker_text = item.is_checked ~= nil and (item.is_checked and "☑" or "☐") or block.is_ordered and (block.first_item_number + i - 1) .. "." or "•"
				local marker = { discriminator = "text", text = marker_text, style = user_preferences.get_text_style(text_size_px), color = options.text_color, text_halo = options.text_halo, is_single_line = true } --: is(marker, elements.Element)
				rows[i] = create_group_element(layout_manager, { marker, create_group_element(LIST_LAYOUT, context.convert_inner_blocks(item.blocks)) })
			end
			return { create_group_element(LIST_LAYOUT, rows) }
		end,
		convert_quote_block = function(block, context)
			local bar = { discriminator = "drawing", width = 0, height = 0, draw = draw_bar, draw_arguments = { options.line_color } } --: is(bar, elements.Element)
			return { create_group_element(QUOTE_LAYOUT, { bar, create_group_element(BLOCKS_LAYOUT, context.convert_inner_blocks(block.blocks)) }) }
		end,
		convert_group_block = function(block, context) return { create_group_element(BLOCKS_LAYOUT, context.convert_inner_blocks(block.blocks)) } end,
		-- Each table row is a line of text, because the popups are too narrow for more.
		convert_table_block = function(block)
			local row_elements = {} --: is(row_elements, List(elements.Element))
			for _, row in ipairs(block.rows) do
				local cells, is_heading = {}, false --: is(cells, List(String)); is(is_heading, Boolean)
				for i, cell in ipairs(row) do cells[i], is_heading = documents.plain_text_from_blocks(cell.blocks):gsub("\n", " "), is_heading or cell.is_header end
				for _, row_element in ipairs(create_text_elements(table.concat(cells, " · "), {}, is_heading and "text.strong" or nil, text_size_px, nil)) do row_elements[#row_elements + 1] = row_element end
			end
			return row_elements
		end,
		convert_thematic_break_block = function() return { { discriminator = "drawing", width = 0, height = 1, draw = draw_bar, draw_arguments = { options.line_color } } } end,
		convert_unknown_block = function() return {} end,
	}
end

return M
