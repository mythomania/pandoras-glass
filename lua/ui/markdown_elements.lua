-- A short text in Markdown as elements of the UI, such as the explanation of a name in a program (ui.help_popup).
--
--   marked_up.elements(text, { person, size, ink, line, halo, wide, most_bytes }) -> List(Element), below each other. size: of the letters. ink: their color, and line: that of lines (ARGB). wide: they take all of the width
--
-- documents.short_markdown has the same in words, for a screen reader.
-- Nothing is loaded: a picture is what is said instead of it, and a link is its text alone. HTML is left out.
local layout_functions = require("ui.layout_functions")
local code_colors = require("ui.code_colors")
local syntax_highlighter = require("writing.syntax_highlighter")
local document = require("documents.document")
local elements = require("ui.elements")
local short_markdown = require("documents.short_markdown")
local display_list = require("draw.display_list")

local M = {}

local max, min = math.max, math.min

--: MarkdownElementsOptions = {
--:   user_preferences = elements.UserPreferences, text_size_px = Number, text_color = Number, line_color = Number, text_halo = Optional(display_list.Halo), should_fill_width = Boolean,
--:   most_bytes = Number,
--: }
--: ByteBudget = { remaining_bytes = Number }

-- How the marks are called in code_colors.
local HIGHLIGHT_NAMES_BY_STYLE = { emphasized = "text.emphasis", strong = "text.strong" } --: is(HIGHLIGHT_NAMES_BY_STYLE, Map(String, String))
local QUOTE_BAR_WIDTH_PX, LIST_INDENT_EM = 3, 1.5


local function take_text_within_budget(text, budget)
	--: is(text, String); is(budget, ByteBudget)
	--: returns(String)
	local most = budget.remaining_bytes
	budget.remaining_bytes = most - #text
	return short_markdown.truncate(text, most)
end

local function create_highlighted_ranges(all, length, name)
	--: is(all, List(document.Mark)); is(length, Number); is(name, Optional(String))
	--: returns(List(syntax_highlighter.HighlightedRange))
	local highlighted_ranges = {} --: is(highlighted_ranges, List(syntax_highlighter.HighlightedRange))
	if name then highlighted_ranges[1] = { from_byte = 0, to_byte = length, name = name } return highlighted_ranges end
	local sorted = {} --: is(sorted, List(document.Mark))
	for i, one in ipairs(all) do sorted[i] = one end
	table.sort(sorted, function(a, b) return a.from_byte < b.from_byte end)
	local at = 0
	for _, one in ipairs(sorted) do
		local kind = one.discriminator == "look" and HIGHLIGHT_NAMES_BY_STYLE[one.text_style] or one.discriminator == "code" and "text.literal" or one.discriminator == "link" and "markup.link.url" or nil
		-- They don't overlap for whoever draws them: of several the outermost counts.
		if kind and one.from_byte >= at and one.from_byte < min(one.to_byte, length) then
			at = min(one.to_byte, length)
			highlighted_ranges[#highlighted_ranges + 1] = { from_byte = one.from_byte, to_byte = at, name = kind }
		end
	end
	return highlighted_ranges
end

local function draw_bar(list, w, h, args) list:fill(0, 0, w, h, args[1] or 0) end
--: is(draw_bar, elements.DrawFunction)
-- The first child in a column of this width, and the second beside it.
local function create_indented_layout(width, high)
	--: is(width, Number); is(high, Boolean)
	--: returns(elements.LayoutManager)
	return { measure_intrinsic_widths = function(children)
		local narrow, wide = children.get_child(2):measure_intrinsic_widths()
		return narrow + width, wide + width
	end, place_children = function(children, room)
		local sign, inner = children.get_child(1), children.get_child(2)
		local w, h = inner:measure(max(1, room.width - width), nil)
		inner:set_position(width, 0)
		local _, sign_h = sign:measure(high and QUOTE_BAR_WIDTH_PX or width, high and h or nil)
		sign:set_position(0, 0)
		return w + width, max(h, high and 0 or sign_h)
	end }
end
local QUOTE_LAYOUT, BLOCKS_LAYOUT, LIST_LAYOUT = create_indented_layout(12, true), layout_functions.create_column_layout(6), layout_functions.create_column_layout(2)
local list_item_layouts_by_width = {} --: is(list_item_layouts_by_width, Map(Number, elements.LayoutManager))

local create_block_elements = nil --: is(create_block_elements, Optional(Function({ List(document.Block), MarkdownElementsOptions, ByteBudget }, { List(elements.Element) })))
local function create_group_element(blocks, o, budget, how)
	--: is(blocks, List(document.Block)); is(o, MarkdownElementsOptions); is(budget, ByteBudget); is(how, elements.LayoutManager)
	--: returns(elements.Element)
	local known = create_block_elements
	return { discriminator = "group", layout_manager = how, children = known and known(blocks, o, budget) or {} }
end

create_block_elements = function(blocks, o, budget)
	local out, person = {}, o.user_preferences --: is(out, List(elements.Element))
	local function words(text, marks, name, size, letters)
		--: is(text, String); is(marks, List(document.Mark)); is(name, Optional(String)); is(size, Number); is(letters, Optional(String))
		--: returns()
		if not text:find("%S") then return end
		local lettered, shown = person.find_text_style_in_font, take_text_within_budget(text, budget)
		out[#out + 1] = { discriminator = "text", text = shown, style = letters and lettered and lettered(size, letters) or person.get_text_style(size), color = o.text_color, text_halo = o.text_halo, should_fill_width = o.should_fill_width,
			highlighted_ranges = not letters and create_highlighted_ranges(marks, min(#text, #shown), name) or nil, highlight_colors = code_colors.get_syntax_colors(o.text_color) }
	end
	for _, block in ipairs(blocks) do
		if budget.remaining_bytes <= 0 then break end
		if block.discriminator == "paragraph" then words(block.text, block.marks, nil, o.text_size_px, nil)
		elseif block.discriminator == "heading" then words(block.text, block.marks, "text.strong", o.text_size_px + max(0, 3 - block.level), nil)
		elseif block.discriminator == "code" then words(block.text:gsub("\n+$", ""), block.marks, nil, o.text_size_px - 1, "fixed")
		elseif block.discriminator == "line" then out[#out + 1] = { discriminator = "drawing", width = 0, height = 1, draw = draw_bar, draw_arguments = { o.line_color } }
		elseif block.discriminator == "quote" then
			out[#out + 1] = { discriminator = "group", layout_manager = QUOTE_LAYOUT, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_bar, draw_arguments = { o.line_color } }, create_group_element(block.blocks, o, budget, BLOCKS_LAYOUT) } }
		elseif block.discriminator == "group" then out[#out + 1] = create_group_element(block.blocks, o, budget, BLOCKS_LAYOUT)
		elseif block.discriminator == "list" then
			local width = o.text_size_px * (block.is_numbered and 1.5 + 0.5 * #tostring(block.first_number + #block.items) or LIST_INDENT_EM * 0.75)
			local how = list_item_layouts_by_width[width] or create_indented_layout(width, false)
			list_item_layouts_by_width[width] = how
			local rows = {} --: is(rows, List(elements.Element))
			for i, item in ipairs(block.items) do
				if budget.remaining_bytes <= 0 then break end
				local sign = item.is_checked ~= nil and (item.is_checked and "☑" or "☐") or block.is_numbered and (block.first_number + i - 1) .. "." or "•"
				rows[i] = { discriminator = "group", layout_manager = how, children = { { discriminator = "text", text = sign, style = person.get_text_style(o.text_size_px), color = o.text_color, text_halo = o.text_halo, is_single_line = true }, create_group_element(item.blocks, o, budget, LIST_LAYOUT) } }
			end
			out[#out + 1] = { discriminator = "group", layout_manager = LIST_LAYOUT, children = rows }
		elseif block.discriminator == "table" then
			-- A line for each row, as the popups that this is for are too narrow for more.
			for _, row in ipairs(block.rows) do
				local cells, is_heading = {}, false --: is(cells, List(String)); is(is_heading, Boolean)
				for i, cell in ipairs(row) do cells[i], is_heading = document.plain(cell.blocks):gsub("\n", " "), is_heading or cell.is_heading end
				words(table.concat(cells, " · "), {}, is_heading and "text.strong" or nil, o.text_size_px, nil)
			end
		else end
	end
	return out
end

function M.create_elements(markdown, options)
	--: is(markdown, String); is(options, MarkdownElementsOptions)
	--: returns(List(elements.Element))
	local known = create_block_elements
	return known and known(short_markdown.blocks(markdown), options, { remaining_bytes = options.most_bytes }) or {}
end


return M
