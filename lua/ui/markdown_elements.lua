-- Displays a short Markdown text as elements, such as the explanation of a name in ui.help_popup. It loads nothing: pictures are replaced
-- by their alternative text, and links only show their text. HTML is left out. documents.short_markdown creates plain text from the same
-- Markdown, for screen readers.
local layout_functions = require("ui.layout_functions")
local code_colors = require("ui.code_colors")
local syntax_highlighter = require("writing.syntax_highlighter")
local document = require("documents.document")
local elements = require("ui.elements")
local short_markdown = require("documents.short_markdown")
local display_lists = require("draw.display_list")

local M = {}

local max, min = math.max, math.min

-- line_color: the color of lines. should_fill_width: the elements use the whole available width.
--: MarkdownElementsOptions = {
--:   user_preferences = elements.UserPreferences, text_size_px = Number, text_color = Number, line_color = Number, text_halo = Optional(display_lists.Halo), should_fill_width = Boolean,
--:   max_bytes = Number,
--: }
--: ByteBudget = { remaining_bytes = Number }

-- The names in ui.code_colors.
local HIGHLIGHT_NAMES_BY_STYLE = { emphasized = "text.emphasis", strong = "text.strong" } --: is(HIGHLIGHT_NAMES_BY_STYLE, Map(String, String))
local QUOTE_BAR_WIDTH_PX, LIST_INDENT_EM = 3, 1.5


local function take_text_within_budget(text, budget)
	--: is(text, String); is(budget, ByteBudget)
	--: returns(String)
	local remaining_bytes = budget.remaining_bytes
	budget.remaining_bytes = remaining_bytes - #text
	return short_markdown.truncate(text, remaining_bytes)
end

local function create_highlighted_ranges(marks, length, name)
	--: is(marks, List(document.InlineMark)); is(length, Number); is(name, Optional(String))
	--: returns(List(syntax_highlighter.HighlightedRange))
	local highlighted_ranges = {} --: is(highlighted_ranges, List(syntax_highlighter.HighlightedRange))
	if name then highlighted_ranges[1] = { start_byte = 0, end_byte = length, highlight_name = name } return highlighted_ranges end
	local sorted = {} --: is(sorted, List(document.InlineMark))
	for i, mark in ipairs(marks) do sorted[i] = mark end
	table.sort(sorted, function(a, b) return a.start_byte < b.start_byte end)
	local covered_end = 0
	for _, mark in ipairs(sorted) do
		local kind = mark.discriminator == "style" and HIGHLIGHT_NAMES_BY_STYLE[mark.text_style] or mark.discriminator == "code" and "text.literal" or mark.discriminator == "link" and "markup.link.url" or nil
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

local create_block_elements = nil --: is(create_block_elements, Optional(Function({ List(document.DocumentBlock), MarkdownElementsOptions, ByteBudget }, { List(elements.Element) })))
local function create_group_element(blocks, options, budget, layout_manager)
	--: is(blocks, List(document.DocumentBlock)); is(options, MarkdownElementsOptions); is(budget, ByteBudget); is(layout_manager, elements.LayoutManager)
	--: returns(elements.Element)
	local block_elements = create_block_elements
	return { discriminator = "group", layout_manager = layout_manager, children = block_elements and block_elements(blocks, options, budget) or {} }
end

create_block_elements = function(blocks, options, budget)
	local block_elements, user_preferences = {}, options.user_preferences --: is(block_elements, List(elements.Element))
	local function add_text(text, text_marks, highlight_name, text_size_px, font_family)
		--: is(text, String); is(text_marks, List(document.InlineMark)); is(highlight_name, Optional(String)); is(text_size_px, Number); is(font_family, Optional(String))
		--: returns()
		if not text:find("%S") then return end
		local find_text_style_in_font, shown_text = user_preferences.find_text_style_in_font, take_text_within_budget(text, budget)
		block_elements[#block_elements + 1] = { discriminator = "text", text = shown_text, style = font_family and find_text_style_in_font and find_text_style_in_font(text_size_px, font_family) or user_preferences.get_text_style(text_size_px), color = options.text_color, text_halo = options.text_halo, should_fill_width = options.should_fill_width,
			highlighted_ranges = not font_family and create_highlighted_ranges(text_marks, min(#text, #shown_text), highlight_name) or nil, highlight_colors = code_colors.get_syntax_colors(options.text_color) }
	end
	for _, block in ipairs(blocks) do
		if budget.remaining_bytes <= 0 then break end
		if block.discriminator == "paragraph" then add_text(block.text, block.marks, nil, options.text_size_px, nil)
		elseif block.discriminator == "heading" then add_text(block.text, block.marks, "text.strong", options.text_size_px + max(0, 3 - block.level), nil)
		elseif block.discriminator == "code" then add_text(block.text:gsub("\n+$", ""), block.marks, nil, options.text_size_px - 1, "fixed")
		elseif block.discriminator == "thematic break" then block_elements[#block_elements + 1] = { discriminator = "drawing", width = 0, height = 1, draw = draw_bar, draw_arguments = { options.line_color } }
		elseif block.discriminator == "quote" then
			block_elements[#block_elements + 1] = { discriminator = "group", layout_manager = QUOTE_LAYOUT, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_bar, draw_arguments = { options.line_color } }, create_group_element(block.blocks, options, budget, BLOCKS_LAYOUT) } }
		elseif block.discriminator == "group" then block_elements[#block_elements + 1] = create_group_element(block.blocks, options, budget, BLOCKS_LAYOUT)
		elseif block.discriminator == "list" then
			local width = options.text_size_px * (block.is_ordered and 1.5 + 0.5 * #tostring(block.first_item_number + #block.items) or LIST_INDENT_EM * 0.75)
			local layout_manager = list_item_layouts_by_width[width] or create_indented_layout(width, false)
			list_item_layouts_by_width[width] = layout_manager
			local rows = {} --: is(rows, List(elements.Element))
			for i, item in ipairs(block.items) do
				if budget.remaining_bytes <= 0 then break end
				local marker_text = item.is_checked ~= nil and (item.is_checked and "☑" or "☐") or block.is_ordered and (block.first_item_number + i - 1) .. "." or "•"
				rows[i] = { discriminator = "group", layout_manager = layout_manager, children = { { discriminator = "text", text = marker_text, style = user_preferences.get_text_style(options.text_size_px), color = options.text_color, text_halo = options.text_halo, is_single_line = true }, create_group_element(item.blocks, options, budget, LIST_LAYOUT) } }
			end
			block_elements[#block_elements + 1] = { discriminator = "group", layout_manager = LIST_LAYOUT, children = rows }
		elseif block.discriminator == "table" then
			-- Each table row is a line of text, because the popups are too narrow for more.
			for _, row in ipairs(block.rows) do
				local cells, is_heading = {}, false --: is(cells, List(String)); is(is_heading, Boolean)
				for i, cell in ipairs(row) do cells[i], is_heading = document.plain_text_from_blocks(cell.blocks):gsub("\n", " "), is_heading or cell.is_header end
				add_text(table.concat(cells, " · "), {}, is_heading and "text.strong" or nil, options.text_size_px, nil)
			end
		else end
	end
	return block_elements
end

-- Returns elements that are placed below each other.
function M.create_elements(markdown, options)
	--: is(markdown, String); is(options, MarkdownElementsOptions)
	--: returns(List(elements.Element))
	local block_elements = create_block_elements
	return block_elements and block_elements(short_markdown.parse_blocks(markdown), options, { remaining_bytes = options.max_bytes }) or {}
end


return M
