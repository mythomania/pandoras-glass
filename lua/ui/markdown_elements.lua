-- A short text in Markdown as elements of the UI, such as the explanation of a name in a program (ui.help_popup).
--
--   marked_up.elements(text, { person, size, ink, line, halo, wide, most_bytes }) -> List(Element), below each other. size: of the letters. ink: their color, and line: that of lines (ARGB). wide: they take all of the width
--
-- documents.short_markdown has the same in words, for a screen reader.
-- Nothing is loaded: a picture is what is said instead of it, and a link is its text alone. HTML is left out.
local arrange = require("ui.layout_functions")
local code_colors = require("ui.code_colors")
local colorer = require("writing.syntax_highlighter")
local documents = require("documents.document")
local elements = require("ui.elements")
local short_markdown = require("documents.short_markdown")
local display = require("draw.display_list")

local M = {}

local max, min = math.max, math.min

--: Options = {
--:   person = elements.UserPreferences, size = Number, ink = Number, line = Number, halo = Optional(display.Halo), wide = Boolean,
--:   most_bytes = Number,
--: }
--: Budget = { left = Number }

-- How the marks are called in code_colors.
local LOOKS = { emphasized = "text.emphasis", strong = "text.strong" } --: is(LOOKS, Map(String, String))
local BAR, STEP = 3, 1.5


local function cut(text, budget)
	--: is(text, String); is(budget, Budget)
	--: returns(String)
	local most = budget.left
	budget.left = most - #text
	return short_markdown.truncate(text, most)
end

local function marks_of(all, length, name)
	--: is(all, List(documents.Mark)); is(length, Number); is(name, Optional(String))
	--: returns(List(colorer.HighlightedRange))
	local highlighted_ranges = {} --: is(highlighted_ranges, List(colorer.HighlightedRange))
	if name then highlighted_ranges[1] = { from_byte = 0, to_byte = length, name = name } return highlighted_ranges end
	local sorted = {} --: is(sorted, List(documents.Mark))
	for i, one in ipairs(all) do sorted[i] = one end
	table.sort(sorted, function(a, b) return a.from_byte < b.from_byte end)
	local at = 0
	for _, one in ipairs(sorted) do
		local kind = one.discriminator == "look" and LOOKS[one.text_style] or one.discriminator == "code" and "text.literal" or one.discriminator == "link" and "markup.link.url" or nil
		-- They don't overlap for whoever draws them: of several the outermost counts.
		if kind and one.from_byte >= at and one.from_byte < min(one.to_byte, length) then
			at = min(one.to_byte, length)
			highlighted_ranges[#highlighted_ranges + 1] = { from_byte = one.from_byte, to_byte = at, name = kind }
		end
	end
	return highlighted_ranges
end

local function bar(list, w, h, args) list:fill(0, 0, w, h, args[1] or 0) end
--: is(bar, elements.DrawFunction)
-- The first child in a column of this width, and the second beside it.
local function beside(width, high)
	--: is(width, Number); is(high, Boolean)
	--: returns(elements.LayoutManager)
	return { measure_intrinsic_widths = function(children)
		local narrow, wide = children.get_child(2):measure_intrinsic_widths()
		return narrow + width, wide + width
	end, place_children = function(children, room)
		local sign, inner = children.get_child(1), children.get_child(2)
		local w, h = inner:measure(max(1, room.width - width), nil)
		inner:set_position(width, 0)
		local _, sign_h = sign:measure(high and BAR or width, high and h or nil)
		sign:set_position(0, 0)
		return w + width, max(h, high and 0 or sign_h)
	end }
end
local QUOTED, COLUMN, CLOSE = beside(12, true), arrange.create_column_layout(6), arrange.create_column_layout(2)
local LISTS = {} --: is(LISTS, Map(Number, elements.LayoutManager))

local described = nil --: is(described, Optional(Function({ List(documents.Block), Options, Budget }, { List(elements.Element) })))
local function group(blocks, o, budget, how)
	--: is(blocks, List(documents.Block)); is(o, Options); is(budget, Budget); is(how, elements.LayoutManager)
	--: returns(elements.Element)
	local known = described
	return { discriminator = "group", layout_manager = how, children = known and known(blocks, o, budget) or {} }
end

described = function(blocks, o, budget)
	local out, person = {}, o.person --: is(out, List(elements.Element))
	local function words(text, marks, name, size, letters)
		--: is(text, String); is(marks, List(documents.Mark)); is(name, Optional(String)); is(size, Number); is(letters, Optional(String))
		--: returns()
		if not text:find("%S") then return end
		local lettered, shown = person.find_text_style_in_font, cut(text, budget)
		out[#out + 1] = { discriminator = "text", text = shown, style = letters and lettered and lettered(size, letters) or person.get_text_style(size), color = o.ink, text_halo = o.halo, should_fill_width = o.wide,
			highlighted_ranges = not letters and marks_of(marks, min(#text, #shown), name) or nil, highlight_colors = code_colors.get_syntax_colors(o.ink) }
	end
	for _, block in ipairs(blocks) do
		if budget.left <= 0 then break end
		if block.discriminator == "paragraph" then words(block.text, block.marks, nil, o.size, nil)
		elseif block.discriminator == "heading" then words(block.text, block.marks, "text.strong", o.size + max(0, 3 - block.level), nil)
		elseif block.discriminator == "code" then words(block.text:gsub("\n+$", ""), block.marks, nil, o.size - 1, "fixed")
		elseif block.discriminator == "line" then out[#out + 1] = { discriminator = "drawing", width = 0, height = 1, draw = bar, draw_arguments = { o.line } }
		elseif block.discriminator == "quote" then
			out[#out + 1] = { discriminator = "group", layout_manager = QUOTED, children = { { discriminator = "drawing", width = 0, height = 0, draw = bar, draw_arguments = { o.line } }, group(block.blocks, o, budget, COLUMN) } }
		elseif block.discriminator == "group" then out[#out + 1] = group(block.blocks, o, budget, COLUMN)
		elseif block.discriminator == "list" then
			local width = o.size * (block.is_numbered and 1.5 + 0.5 * #tostring(block.first_number + #block.items) or STEP * 0.75)
			local how = LISTS[width] or beside(width, false)
			LISTS[width] = how
			local rows = {} --: is(rows, List(elements.Element))
			for i, item in ipairs(block.items) do
				if budget.left <= 0 then break end
				local sign = item.is_checked ~= nil and (item.is_checked and "☑" or "☐") or block.is_numbered and (block.first_number + i - 1) .. "." or "•"
				rows[i] = { discriminator = "group", layout_manager = how, children = { { discriminator = "text", text = sign, style = person.get_text_style(o.size), color = o.ink, text_halo = o.halo, is_single_line = true }, group(item.blocks, o, budget, CLOSE) } }
			end
			out[#out + 1] = { discriminator = "group", layout_manager = CLOSE, children = rows }
		elseif block.discriminator == "table" then
			-- A line for each row, as the popups that this is for are too narrow for more.
			for _, row in ipairs(block.rows) do
				local cells, is_heading = {}, false --: is(cells, List(String)); is(is_heading, Boolean)
				for i, cell in ipairs(row) do cells[i], is_heading = documents.plain(cell.blocks):gsub("\n", " "), is_heading or cell.is_heading end
				words(table.concat(cells, " · "), {}, is_heading and "text.strong" or nil, o.size, nil)
			end
		else end
	end
	return out
end

function M.elements(text, o)
	--: is(text, String); is(o, Options)
	--: returns(List(elements.Element))
	local known = described
	return known and known(short_markdown.blocks(text), o, { left = o.most_bytes }) or {}
end


return M
