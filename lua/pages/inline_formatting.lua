-- Lays out inline formatting contexts (CSS 2.2, 9.4.2 and 10.8), with the supported parts of CSS Text 3 and CSS Inline 3. All lengths are
-- in CSS pixels; y starts at the top of the first line box.
local bidi = require("unicode.bidi")
local text_transform = require("pages.text_transform")
local text_fonts = require("text.fonts")
local page_fonts = require("pages.fonts")
local text_layout = require("text.layout")
local line_breaking = require("unicode.line_breaking")
local properties = require("pages.properties")
local scripts = require("unicode.scripts")
local segmentation = require("unicode.segmentation")
local dom_tree = require("pages.dom_tree")
local utf8 = require("unicode.utf8")
local values = require("pages.css_values")

local M = {}

local floor, max, min, huge = math.floor, math.max, math.min, math.huge
-- The precision of layout in browsers.
local LAYOUT_UNIT = 1 / 64

--: local Style = properties.Style
--: local Element = dom_tree.Element
--: local Length = values.Length
-- Of the margin box. baseline: from its top.
--: AtomicInlineSize = { width = Number, height = Number, baseline = Number }
-- measure: the min-content and max-content width. layout: gets the available width.
--: AtomicInline = { measure = Function({}, { Number, Number }), layout = Function({ Number }, { AtomicInlineSize }) }
--: is_data_type(AtomicInline)
-- is_wbr: from a <wbr>, so that spaces before and after it still collapse with each other.
--: TextItem = { discriminator = "text", text = String, style = Style, element = Optional(Element), is_wbr = Boolean }
-- is_first_fragment, is_last_fragment: false if the inline box is split there by a block in it.
--: BoxStartItem = { discriminator = "box_start", style = Style, element = Optional(Element), is_first_fragment = Boolean }
--: BoxEndItem = { discriminator = "box_end", is_last_fragment = Boolean }
--: AtomicInlineItem = { discriminator = "atomic_inline", style = Style, element = Optional(Element), atomic_inline = AtomicInline }
--: ForcedBreakItem = { discriminator = "forced_break", element = Optional(Element) }
--: InlineItem = OneOf(TextItem, BoxStartItem, BoxEndItem, AtomicInlineItem, ForcedBreakItem)
-- has_quirky_line_height: for quirks and limited-quirks mode, where a line box without text of the root inline box can be lower than
-- line-height ("line height calculation quirk").
--: Options = { fonts = page_fonts.Fonts, has_quirky_line_height = Boolean, get_language = Function({ Optional(Element) }, { Optional(String) }) }
--: is_data_type(Options)

-- has_start_edge, has_end_edge: false if the box continues in another block there.
--: InlineBox = { style = Style, element = Optional(Element), parent = Optional(InlineBox), has_start_edge = Boolean, has_end_edge = Boolean, font = page_fonts.Font, font_size = Number }
-- The properties of consecutive code points. inline_box: the innermost, or nil for the root inline box. common_style: that of the innermost
-- box that also contains the code point before. is_control: the code points aren't from the document, but are for bidi isolation or empty
-- inline boxes.
--: Span = { style = Style, inline_box = Optional(InlineBox), atomic_inline = Optional(AtomicInline), element = Optional(Element), font = page_fonts.Font, font_size = Number, common_style = Style, is_control = Boolean, is_wbr = Boolean, language = Optional(String) }
--: ShapedRun = { glyphs = List(text_layout.PositionedGlyph), unsafe_to_break = Map(Number, Boolean), width = Number }
-- Code points with the same span, embedding level, script and face. face: nil for atomic inlines and control characters.
--: TextRun = { first_code_point_index = Number, last_code_point_index = Number, span = Span, face = Optional(text_fonts.Face), embedding_level = Number, script_tag = Optional(String), glyphs = List(text_layout.PositionedGlyph) }
-- Text up to a forced line break. byte_offsets: of each code point in `text`, and one more for the end. advances, unsafe_to_break,
-- line_breaks,
-- grapheme_boundaries: by code point index; the last two are for the position after it. starting_boxes, ending_boxes: the inline boxes that
-- start before or end after a code point, from the outermost to the innermost. start_byte: in the text of the formatting context.
--: ShapedParagraph = { code_points = List(Number), byte_offsets = List(Number), text = String, spans = List(Span), runs = List(TextRun), run_by_code_point = List(TextRun), advances = Map(Number, Number), unsafe_to_break = Map(Number, Boolean), line_breaks = List(Number), grapheme_boundaries = List(Boolean), bidi_paragraph = bidi.BidiParagraph, starting_boxes = Map(Number, List(InlineBox)), ending_boxes = Map(Number, List(InlineBox)), start_byte = Number, has_forced_break = Boolean }

-- The following byte offsets are in the text of the formatting context.
--: TextFragment = { x = Number, baseline = Number, width = Number, style = Style, element = Optional(Element), font = page_fonts.Font, font_size = Number, drawable_line = text_layout.DrawableLine, is_rtl = Boolean, paragraph = ShapedParagraph, first_code_point_index = Number, last_code_point_index = Number, start_byte = Number, end_byte = Number }
-- x, y, width, height: of the margin box.
--: AtomicInlineFragment = { x = Number, y = Number, width = Number, height = Number, atomic_inline = AtomicInline, element = Optional(Element), start_byte = Number }
-- x, y, width, height: of the border box. has_left_edge, has_right_edge: false if the box continues in another line there. depth: of nested
-- inline boxes, from 1.
--: InlineBoxFragment = { x = Number, y = Number, width = Number, height = Number, style = Style, element = Optional(Element), has_left_edge = Boolean, has_right_edge = Boolean, depth = Number }
-- baseline: from the top of the first line box.
--: LineBox = { top = Number, height = Number, baseline = Number, x = Number, width = Number, text_fragments = List(TextFragment), atomic_fragments = List(AtomicInlineFragment), box_fragments = List(InlineBoxFragment), start_byte = Number, end_byte = Number, is_rtl = Boolean }
-- first_baseline, last_baseline: nil if there are no lines.
--: InlineLayout = { available_width = Number, height = Number, content_width = Number, lines = List(LineBox), first_baseline = Optional(Number), last_baseline = Optional(Number) }
-- text: after white space processing and text-transform, with "\n" for a forced line break, U+FFFC for an atomic inline, and control
-- characters that remove_control_characters removes. is_empty: it has no line boxes. measure: the min-content and max-content width.
-- layout: gets the available width.
--: InlineFormattingContext = { text = String, is_empty = Boolean, measure = Function({}, { Number, Number }), layout = Function({ Number }, { InlineLayout }) }
--: Rectangle = { x = Number, y = Number, width = Number, height = Number }

local TAB, NEWLINE, SPACE, NBSP, SHY, ZWSP, OBJECT_REPLACEMENT_CHARACTER = 0x09, 0x0A, 0x20, 0xA0, 0xAD, 0x200B, 0xFFFC
local LRI, RLI, FSI, PDI, LRM = 0x2066, 0x2067, 0x2068, 0x2069, 0x200E
local BREAK_OPPORTUNITY = line_breaking.BREAK_OPPORTUNITY

local function is_isolate_control(code_point) return code_point >= LRI and code_point <= PDI end

-- Removes the characters of a formatting context's text that aren't for people: isolate controls, soft hyphens and zero-width spaces.
function M.remove_control_characters(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("\226\129[\166-\169]", ""):gsub("\194\173", ""):gsub("\226\128\139", ""))
end

local function allows_wrapping(style)
	--: is(style, Style)
	--: returns(Boolean)
	return style.white_space ~= "nowrap" and style.white_space ~= "pre"
end
local function collapses_spaces(style)
	--: is(style, Style)
	--: returns(Boolean)
	return style.white_space ~= "pre" and style.white_space ~= "pre-wrap"
end

local function resolve_length(length, percentage_base)
	--: is(length, Optional(Length)); is(percentage_base, Number)
	--: returns(Number)
	if not length then return 0 end
	return length.px + length.percentage * percentage_base / 100
end

-- Returns the width of the margin, border and padding on one side of an inline box, and that of the margin alone.
local function get_edge_widths(style, is_left, percentage_base)
	--: is(style, Style); is(is_left, Boolean); is(percentage_base, Number)
	--: returns(Number, Number)
	local border_side = is_left and style.border_left or style.border_right
	local border_width = (border_side.style == "none" or border_side.style == "hidden") and 0 or border_side.width
	if is_left then return resolve_length(style.margin_left, percentage_base) + border_width + resolve_length(style.padding_left, percentage_base), resolve_length(style.margin_left, percentage_base) end
	return resolve_length(style.margin_right, percentage_base) + border_width + resolve_length(style.padding_right, percentage_base), resolve_length(style.margin_right, percentage_base)
end

-- Returns the extent of an inline box above and below its baseline, with half-leading, and their sum.
local function get_line_height_extents(style, font, font_size)
	--: is(style, Style); is(font, page_fonts.Font); is(font_size, Number)
	--: returns(Number, Number, Number)
	local metrics = font.get_metrics(font_size)
	local line_height = style.line_height_px or style.line_height_factor and style.line_height_factor * font_size or metrics.ascent + metrics.descent + floor(metrics.line_gap + 0.5)
	local ascent = metrics.ascent + floor((line_height - metrics.ascent - metrics.descent) / 2)
	return ascent, line_height - ascent, line_height
end

-- Between ASCII characters, Chromium breaks lines by a table instead of UAX #14. It keeps URLs together, except after a "?".
local OPENING_BRACKET_PATTERN = "[%(<%[{]"
local function allows_ascii_break(code_point_before, left_code_point, right_code_point)
	--: is(code_point_before, Number); is(left_code_point, Number); is(right_code_point, Number)
	--: returns(Boolean)
	local left, right = string.char(left_code_point), string.char(right_code_point)
	if left == "-" then
		if right:find("%d") then return code_point_before < 0x80 and string.char(code_point_before):find("%w") ~= nil end
		return not right:find("[!$%),%./:;%?%]}]")
	elseif left == "?" then return not right:find("[!\"'%),%./:;%?%]}]") end
	return left:find("[!\"#%%&%)%*%+,%.:;=>\\%]|}~]") ~= nil and right:find(OPENING_BRACKET_PATTERN) ~= nil
end

local shape_run

-- root_style: that of the block container.
function M.create_formatting_context(items, root_style, options)
	--: is(items, List(InlineItem)); is(root_style, Style); is(options, Options)
	--: returns(InlineFormattingContext)
	local function find_font(style)
		--: is(style, Style)
		--: returns(page_fonts.Font)
		return options.fonts.find_font(style.font_families, style.font_weight, style.is_italic)
	end
	local root_font, root_font_size = find_font(root_style), properties.get_used_font_size(root_style)
	local paragraphs = {}
	--: is(paragraphs, List(ShapedParagraph))

	-- The current paragraph.
	local code_points, spans, starting_boxes, ending_boxes, pending_boxes = {}, {}, {}, {}, {}
	--: is(code_points, List(Number)); is(spans, List(Span)); is(starting_boxes, Map(Number, List(InlineBox))); is(ending_boxes, Map(Number, List(InlineBox))); is(pending_boxes, List(InlineBox))
	local current_box, common_style, has_edged_empty_box = nil, root_style, false
	-- For text-transform, as a word can continue in another element.
	local previous_character = ""
	--: is(current_box, Optional(InlineBox))
	-- Whether a collapsible space here is removed: after another one or at the start of a paragraph.
	local is_after_space, start_byte = true, 0

	local function finish_paragraph(has_forced_break)
		--: is(has_forced_break, Boolean)
		--: returns()
		local characters = {}
		--: is(characters, List(String))
		for i, code_point in ipairs(code_points) do characters[i] = utf8.encode_code_point(code_point) end
		local paragraph_text = table.concat(characters)
		local _, byte_offsets = utf8.decode_lossy(paragraph_text)
		local empty_bidi_paragraph = bidi.resolve_paragraph({}, "ltr")
		paragraphs[#paragraphs + 1] = { code_points = code_points, byte_offsets = byte_offsets, text = paragraph_text, spans = spans, runs = {}, run_by_code_point = {}, advances = {}, unsafe_to_break = {}, line_breaks = {}, grapheme_boundaries = {}, bidi_paragraph = empty_bidi_paragraph, starting_boxes = starting_boxes, ending_boxes = ending_boxes, start_byte = start_byte, has_forced_break = has_forced_break }
		start_byte = start_byte + #paragraph_text + (has_forced_break and 1 or 0)
		code_points, spans, starting_boxes, ending_boxes = {}, {}, {}, {}
		is_after_space = true
	end

	local function add_code_point(code_point, span)
		--: is(code_point, Number); is(span, Span)
		--: returns()
		code_points[#code_points + 1], spans[#spans + 1] = code_point, span
		if #pending_boxes > 0 then
			starting_boxes[#code_points] = pending_boxes
			pending_boxes = {}
		end
		common_style = current_box and current_box.style or root_style
	end
	local is_wbr = false
	local function create_span(style, element, atomic_inline, is_control)
		--: is(style, Style); is(element, Optional(Element)); is(atomic_inline, Optional(AtomicInline)); is(is_control, Boolean)
		--: returns(Span)
		return { style = style, inline_box = current_box, atomic_inline = atomic_inline, element = element, font = find_font(style), font_size = properties.get_used_font_size(style), common_style = common_style, is_control = is_control, is_wbr = is_wbr, language = options.get_language(element) }
	end

	for _, item in ipairs(items) do
		if item.discriminator == "text" then
			local style = item.style
			local text = text_transform.apply(item.text, style.text_transform, options.get_language(item.element), previous_character)
			previous_character = item.text:match("[%z\1-\127\194-\244][\128-\191]*$") or previous_character
			local has_collapsible_spaces, preserves_newlines = collapses_spaces(style), style.white_space ~= "normal" and style.white_space ~= "nowrap"
			is_wbr = item.is_wbr
			local span = create_span(style, item.element, nil, false)
			is_wbr = false
			for _, code_point in ipairs((utf8.decode_lossy(text))) do
				if code_point == 0x0D then code_point = NEWLINE end
				if code_point == NEWLINE and preserves_newlines then
					-- A collapsible space before a forced line break is removed.
					local last_index = #code_points
					local last_span = spans[last_index]
					if has_collapsible_spaces and last_span and code_points[last_index] == SPACE and collapses_spaces(last_span.style) and not ending_boxes[last_index] and not starting_boxes[last_index] then code_points[last_index], spans[last_index] = nil, nil end
					finish_paragraph(true)
					span = create_span(style, item.element, nil, false)
				elseif (code_point == SPACE or code_point == NEWLINE or code_point == TAB) and has_collapsible_spaces then
					if not is_after_space then
						add_code_point(SPACE, span)
						if span.common_style ~= common_style then span = create_span(style, item.element, nil, false) end
						is_after_space = true
					end
				elseif code_point ~= 0x0C or not has_collapsible_spaces then
					add_code_point(code_point, span)
					if span.common_style ~= common_style then span = create_span(style, item.element, nil, false) end
					is_after_space = is_after_space and item.is_wbr
				end
			end
		elseif item.discriminator == "box_start" then
			local style = item.style
			local new_box = { style = style, element = item.element, parent = current_box, has_start_edge = item.is_first_fragment, has_end_edge = false, font = find_font(style), font_size = properties.get_used_font_size(style) }
			--: is(new_box, InlineBox)
			local index = #pending_boxes + 1
			pending_boxes[index] = new_box
			current_box = pending_boxes[index]
			if style.unicode_bidi == "isolate" then add_code_point(style.is_rtl and RLI or LRI, create_span(style, item.element, nil, true)) elseif style.unicode_bidi == "plaintext" then add_code_point(FSI, create_span(style, item.element, nil, true)) end
		elseif item.discriminator == "box_end" then
			local closed_box = current_box
			if closed_box then
				if closed_box.style.unicode_bidi ~= "normal" then add_code_point(PDI, create_span(closed_box.style, closed_box.element, nil, true)) end
				closed_box.has_end_edge = item.is_last_fragment
				local is_pending = false
				for i, pending_box in ipairs(pending_boxes) do is_pending = is_pending or pending_box == closed_box and i > 0 end
				-- An empty inline box only matters if it has edges or can change the height of the line box. U+2060 represents it then.
				if is_pending then
					local style, parent_style = closed_box.style, closed_box.parent and closed_box.parent.style or root_style
					local has_edge_widths = get_edge_widths(style, true, 0) ~= 0 or get_edge_widths(style, false, 0) ~= 0
					if has_edge_widths then has_edged_empty_box = true end
					if has_edge_widths or style.vertical_align ~= "baseline" or style.font_size ~= parent_style.font_size or style.line_height_px ~= parent_style.line_height_px or style.line_height_factor ~= parent_style.line_height_factor then add_code_point(0x2060, create_span(closed_box.style, closed_box.element, nil, true)) else pending_boxes[#pending_boxes] = nil end
				end
				if #code_points > 0 and not is_pending or starting_boxes[#code_points] then
					local boxes = ending_boxes[#code_points] or {}
					table.insert(boxes, 1, closed_box)
					ending_boxes[#code_points] = boxes
				end
				current_box = closed_box.parent
				common_style = current_box and current_box.style or root_style
			end
		elseif item.discriminator == "atomic_inline" then
			previous_character = ""
			add_code_point(OBJECT_REPLACEMENT_CHARACTER, create_span(item.style, item.element, item.atomic_inline, false))
			is_after_space = false
		else
			previous_character = ""
			-- Makes the inline box that contains the <br> count for the height of the line box, even if there's nothing else in the line.
			local enclosing_box = current_box
			if enclosing_box then add_code_point(PDI, create_span(enclosing_box.style, enclosing_box.element, nil, true)) end
			finish_paragraph(true)
		end
	end
	if #code_points > 0 or #paragraphs == 0 then finish_paragraph(false) end

	local paragraph_texts = {}
	--: is(paragraph_texts, List(String))
	for i, paragraph in ipairs(paragraphs) do paragraph_texts[i] = paragraph.text .. (paragraph.has_forced_break and "\n" or "") end

	-- Analysis ----------------------------------------------------------------------------------------------------------------

	-- Whether two spans only differ in common_style, so that a ligature across them stays whole.
	local function are_shaped_together(first, second)
		--: is(first, Span); is(second, Optional(Span))
		--: returns(Boolean)
		return second ~= nil and first.inline_box == second.inline_box and first.style == second.style and first.element == second.element and first.is_wbr == second.is_wbr and not first.atomic_inline and not second.atomic_inline
			and not first.is_control and not second.is_control
	end
	local is_empty = true
	for _, paragraph in ipairs(paragraphs) do
		if paragraph.has_forced_break or has_edged_empty_box then is_empty = false end
		for i, code_point in ipairs(paragraph.code_points) do
			local span = paragraph.spans[i]
			if code_point ~= 0x2060 or not span or not span.is_control then is_empty = false end
		end
	end
	-- Finds line breaks and bidi levels, and shapes the text. This is deferred until layout, as `text` doesn't need it.
	local function analyze(paragraph)
		--: is(paragraph, ShapedParagraph)
		--: returns()
		local paragraph_code_points, breaking_code_points = paragraph.code_points, {}
		--: is(breaking_code_points, List(Number))
		for i, code_point in ipairs(paragraph_code_points) do
			local span = paragraph.spans[i]
			-- For `word-break: break-all`, letters are treated like ideographs.
			breaking_code_points[i] = span and span.style.word_break == "break-all" and segmentation.is_letter_or_number(code_point) and 0x4E00 or code_point
		end
		paragraph.grapheme_boundaries = segmentation.find_grapheme_cluster_boundaries(paragraph_code_points)
		local line_breaks = line_breaking.find_line_breaks(breaking_code_points)
		for i in ipairs(paragraph_code_points) do
			local left_span, right_span = paragraph.spans[i], paragraph.spans[i + 1]
			local line_break = line_breaks[i] or line_breaking.PROHIBITED_BREAK
			local left_code_point, right_code_point = breaking_code_points[i] or 0, breaking_code_points[i + 1] or 0
			if left_code_point > SPACE and left_code_point < 0x7F and right_code_point > SPACE and right_code_point < 0x7F then line_break = allows_ascii_break(breaking_code_points[i - 1] or 0, left_code_point, right_code_point) and BREAK_OPPORTUNITY or line_breaking.PROHIBITED_BREAK end
			if left_span and right_span then
				local shared_style = left_span.style
				if left_span ~= right_span then shared_style = right_span.common_style end
				if not allows_wrapping(shared_style) then line_break = line_breaking.PROHIBITED_BREAK end
				if paragraph_code_points[i] == SHY and left_span.style.hyphens == "none" then line_break = line_breaking.PROHIBITED_BREAK end
			end
			line_breaks[i] = line_break
		end
		paragraph.line_breaks = line_breaks
		local base_direction = root_style.unicode_bidi ~= "plaintext" and (root_style.is_rtl and "rtl" or "ltr") or nil
		paragraph.bidi_paragraph = bidi.resolve_paragraph(paragraph_code_points, base_direction)
		-- Split the text into runs.
		for _, level_run in ipairs(bidi.list_level_runs(paragraph.bidi_paragraph, #paragraph_code_points)) do
			for _, script_run in ipairs(scripts.split_into_script_runs(paragraph_code_points, level_run.first_code_point_index, level_run.last_code_point_index)) do
				local first = script_run.first_code_point_index
				while first <= script_run.last_code_point_index do
					local span, last = paragraph.spans[first], first
					if not span then break end
					while last < script_run.last_code_point_index and are_shaped_together(span, paragraph.spans[last + 1]) do last = last + 1 end
					if span.atomic_inline or span.is_control then
						for index = first, last do
							local text_run = { first_code_point_index = index, last_code_point_index = index, span = span, face = nil, embedding_level = level_run.embedding_level, script_tag = nil, glyphs = {} }
							--: is(text_run, TextRun)
							paragraph.runs[#paragraph.runs + 1], paragraph.run_by_code_point[index] = text_run, text_run
						end
					else
						local run_code_points, script_tags, is_cluster_end = {}, {}, {}
						--: is(run_code_points, List(Number)); is(script_tags, Map(Number, String)); is(is_cluster_end, List(Boolean))
						for index = first, last do
							run_code_points[#run_code_points + 1] = paragraph_code_points[index] or SPACE
							script_tags[#run_code_points] = script_run.script_tag
							is_cluster_end[#run_code_points] = paragraph.grapheme_boundaries[index] or false
						end
						for _, font_run in ipairs(span.font.font_list:itemize(run_code_points, script_tags, is_cluster_end, span.language)) do
							local text_run = { first_code_point_index = first + font_run.first_code_point_index - 1, last_code_point_index = first + font_run.last_code_point_index - 1, span = span, face = font_run.face, embedding_level = level_run.embedding_level, script_tag = script_run.script_tag, glyphs = {} }
							--: is(text_run, TextRun)
							paragraph.runs[#paragraph.runs + 1] = text_run
							for index = text_run.first_code_point_index, text_run.last_code_point_index do paragraph.run_by_code_point[index] = text_run end
						end
					end
					first = last + 1
				end
			end
		end
		-- Text is shaped across inline boxes with the same font, unless a margin, border or padding separates them.
		local function can_shape_together(left_run, right_run)
			--: is(left_run, TextRun); is(right_run, TextRun)
			--: returns(Boolean)
			local left_span, right_span = left_run.span, right_run.span
			if not left_run.face or left_run.face ~= right_run.face or left_run.embedding_level ~= right_run.embedding_level or left_run.script_tag ~= right_run.script_tag or right_run.first_code_point_index ~= left_run.last_code_point_index + 1 then return false end
			if left_span.font_size ~= right_span.font_size or left_span.language ~= right_span.language or left_span.style.letter_spacing ~= right_span.style.letter_spacing or left_span.style.word_spacing ~= right_span.style.word_spacing then return false end
			for _, ending_box in ipairs(paragraph.ending_boxes[left_run.last_code_point_index] or {}) do if get_edge_widths(ending_box.style, ending_box.style.is_rtl, 0) ~= 0 then return false end end
			for _, starting_box in ipairs(paragraph.starting_boxes[right_run.first_code_point_index] or {}) do if get_edge_widths(starting_box.style, not starting_box.style.is_rtl, 0) ~= 0 then return false end end
			return true
		end
		local run_index = 1
		while run_index <= #paragraph.runs do
			local first_run, last_run_index = paragraph.runs[run_index], run_index
			if not first_run then break end
			while true do
				local left_run, right_run = paragraph.runs[last_run_index], paragraph.runs[last_run_index + 1]
				if not left_run or not right_run or not can_shape_together(left_run, right_run) then break end
				last_run_index = last_run_index + 1
			end
			local last_run = paragraph.runs[last_run_index] or first_run
			local shaped = shape_run(paragraph, first_run, first_run.first_code_point_index, last_run.last_code_point_index, first_run.embedding_level % 2 == 1)
			for _, glyph in ipairs(shaped.glyphs) do
				local code_point_index = first_run.first_code_point_index + glyph.cluster_offset
				paragraph.advances[code_point_index] = (paragraph.advances[code_point_index] or 0) + glyph.advance
				local text_run = paragraph.run_by_code_point[code_point_index]
				if text_run then text_run.glyphs[#text_run.glyphs + 1] = { glyph_id = glyph.glyph_id, cluster_offset = code_point_index - text_run.first_code_point_index, advance = glyph.advance, drawing_offset = glyph.drawing_offset } end
			end
			for code_point_index in pairs(shaped.unsafe_to_break) do paragraph.unsafe_to_break[code_point_index] = true end
			run_index = last_run_index + 1
		end
	end

	local is_analyzed = false
	local function ensure_analyzed()
		if is_analyzed then return end
		is_analyzed = true
		for _, paragraph in ipairs(paragraphs) do analyze(paragraph) end
	end

	-- Line breaking -----------------------------------------------------------------------------------------------------------

	local function is_space_at(paragraph, index)
		--: is(paragraph, ShapedParagraph); is(index, Number)
		--: returns(Boolean)
		local code_point = paragraph.code_points[index]
		local span = paragraph.spans[index]
		return code_point == SPACE or code_point == TAB or code_point == ZWSP and span ~= nil and span.is_wbr
	end
	local function has_collapsible_spaces_at(paragraph, index)
		--: is(paragraph, ShapedParagraph); is(index, Number)
		--: returns(Boolean)
		local span = paragraph.spans[index]
		return collapses_spaces(span and span.style or root_style)
	end
	local function sum_edge_widths(boxes, is_start, percentage_base)
		--: is(boxes, Optional(List(InlineBox))); is(is_start, Boolean); is(percentage_base, Number)
		--: returns(Number)
		local width = 0
		for _, inline_box in ipairs(boxes or {}) do
			if is_start and inline_box.has_start_edge or not is_start and inline_box.has_end_edge then width = width + (get_edge_widths(inline_box.style, is_start ~= inline_box.style.is_rtl, percentage_base)) end
		end
		return width
	end
	-- Returns the advance of a tab at x. The interval is the tab-size of the element times the advance of a space in the block container
	-- (CSS Text 3, 4.2).
	local function get_tab_width(style, x)
		--: is(style, Style); is(x, Number)
		--: returns(Number)
		local metrics = root_font.get_metrics(root_font_size)
		local tab_interval = style.tab_size_px or style.tab_size * (metrics.space_width + root_style.letter_spacing + root_style.word_spacing)
		if tab_interval <= 0 then return 0 end
		local tab_width = (floor(x / tab_interval + LAYOUT_UNIT) + 1) * tab_interval - x
		-- If the tab stop is less than half the advance of "0" away, the next one is used.
		if tab_width < metrics.zero_width / 2 then tab_width = tab_width + tab_interval end
		return tab_width
	end
	local hyphens_by_span = {}
	--: is(hyphens_by_span, Map(Span, ShapedRun))
	local function get_hyphen(span)
		--: is(span, Span)
		--: returns(ShapedRun)
		local shaped = hyphens_by_span[span]
		if not shaped then
			local code_point = span.font.primary_face.harfbuzz_font:find_glyph(0x2010) and 0x2010 or 0x2D
			local text, face, glyphs, width = utf8.encode_code_point(code_point), span.font.primary_face, {}, 0
			--: is(glyphs, List(text_layout.PositionedGlyph))
			face.harfbuzz_font:shape(text, 0, #text, false, "Latn", nil, function(glyph_id, _, advance)
				glyphs[#glyphs + 1] = { glyph_id = glyph_id, cluster_offset = 0, advance = advance * span.font_size / face.units_per_em, drawing_offset = nil }
				width = width + advance * span.font_size / face.units_per_em
			end)
			shaped = { glyphs = glyphs, unsafe_to_break = {}, width = width }
			--: is(shaped, ShapedRun)
			hyphens_by_span[span] = shaped
		end
		return shaped
	end

	local atomic_inline_sizes = {}
	--: is(atomic_inline_sizes, Map(AtomicInline, AtomicInlineSize))

	-- Returns the advance of a code point at x.
	local function get_advance(paragraph, index, x, percentage_base)
		--: is(paragraph, ShapedParagraph); is(index, Number); is(x, Number); is(percentage_base, Number)
		--: returns(Number)
		local span = paragraph.spans[index]
		if not span then return 0 end
		local atomic_inline = span.atomic_inline
		if atomic_inline then
			local size = atomic_inline_sizes[atomic_inline]
			if not size then
				size = atomic_inline.layout(percentage_base)
				atomic_inline_sizes[atomic_inline] = size
			end
			return size.width
		end
		if paragraph.code_points[index] == TAB then return get_tab_width(span.style, x) end
		return paragraph.advances[index] or 0
	end

	-- Returns the index of the last code point of the line that starts at `first`.
	local function find_line_end(paragraph, first, available_width, percentage_base, indent)
		--: is(paragraph, ShapedParagraph); is(first, Number); is(available_width, Number); is(percentage_base, Number); is(indent, Number)
		--: returns(Number)
		local code_point_count, x, pending_space_width, last_break_index = #paragraph.code_points, indent, 0, 0
		local has_content = false
		for index = first, code_point_count do
			local span = paragraph.spans[index]
			local style = span and span.style or root_style
			local start_edge_width, end_edge_width = sum_edge_widths(paragraph.starting_boxes[index], true, percentage_base), sum_edge_widths(paragraph.ending_boxes[index], false, percentage_base)
			local code_point_width = get_advance(paragraph, index, x + pending_space_width + start_edge_width, percentage_base)
			if is_space_at(paragraph, index) then
				-- Collapsible spaces at the start of a line are removed.
				if has_content or not collapses_spaces(style) then pending_space_width = pending_space_width + code_point_width end
				x = x + start_edge_width + end_edge_width
			elseif span and span.is_control and code_point_width + start_edge_width + end_edge_width == 0 then
				-- It has no width, so the spaces before it hang if nothing else follows.
			else
				if x + pending_space_width + start_edge_width + code_point_width + end_edge_width > available_width + LAYOUT_UNIT and index > first then
					if last_break_index > 0 then return last_break_index end
					local can_break_anywhere = style.overflow_wrap ~= "normal" or style.word_break == "break-word"
					if can_break_anywhere and allows_wrapping(style) then
						local cluster_end = index - 1
						while cluster_end >= first and not paragraph.grapheme_boundaries[cluster_end] do cluster_end = cluster_end - 1 end
						if cluster_end >= first and has_content then return cluster_end end
					end
				end
				x, pending_space_width, has_content = x + pending_space_width + start_edge_width + code_point_width + end_edge_width, 0, true
			end
			if paragraph.line_breaks[index] == BREAK_OPPORTUNITY and index < code_point_count then
				if paragraph.code_points[index] ~= SHY or not span or x + get_hyphen(span).width <= available_width + LAYOUT_UNIT then last_break_index = index end
				-- The line overflows, and this is the first break opportunity.
				if x > available_width + LAYOUT_UNIT then return index end
			end
		end
		return code_point_count
	end

	--: PlacedRun = { text_run = TextRun, first_code_point_index = Number, last_code_point_index = Number, is_rtl = Boolean, x = Number, left = Number, width = Number, right = Number, glyphs = List(text_layout.PositionedGlyph) }

	-- Returns the glyphs of a part of a text run and their width, without collapsed spaces. The part is shaped again if it can't be cut
	-- from the run's glyphs.
	local function list_glyphs(paragraph, text_run, first, last, is_rtl, justification_space, is_collapsed, line_first, line_last)
		--: is(line_first, Number); is(line_last, Number); is(paragraph, ShapedParagraph); is(text_run, TextRun); is(first, Number); is(last, Number); is(is_rtl, Boolean); is(justification_space, Number); is(is_collapsed, Function({ Number }, { Boolean }))
		--: returns(List(text_layout.PositionedGlyph), Number)
		local run_glyphs, glyphs_first = text_run.glyphs, text_run.first_code_point_index
		if is_rtl ~= (text_run.embedding_level % 2 == 1) or (first > text_run.first_code_point_index or first == line_first) and paragraph.unsafe_to_break[first] or (last < text_run.last_code_point_index or last == line_last) and paragraph.unsafe_to_break[last + 1] then
			run_glyphs, glyphs_first = shape_run(paragraph, text_run, first, last, is_rtl).glyphs, first
		end
		local glyphs, width = {}, 0
		--: is(glyphs, List(text_layout.PositionedGlyph))
		for _, glyph in ipairs(run_glyphs) do
			local code_point_index = glyphs_first + glyph.cluster_offset
			if code_point_index >= first and code_point_index <= last and not is_collapsed(code_point_index) then
				local justified_advance = glyph.advance + ((paragraph.code_points[code_point_index] == SPACE or paragraph.code_points[code_point_index] == NBSP) and justification_space or 0)
				glyphs[#glyphs + 1] = { glyph_id = glyph.glyph_id, cluster_offset = code_point_index - first, advance = justified_advance, drawing_offset = glyph.drawing_offset }
				width = width + justified_advance
			end
		end
		return glyphs, width
	end

	-- Lays out the code points from `line_first` to `line_last` in a line box. is_last: the line is the last one of the paragraph.
	local function create_line_box(paragraph, line_first, line_last, available_width, percentage_base, indent, is_last, top)
		--: is(paragraph, ShapedParagraph); is(line_first, Number); is(line_last, Number); is(available_width, Number); is(percentage_base, Number); is(indent, Number); is(is_last, Boolean); is(top, Number)
		--: returns(LineBox)
		-- Find the collapsible spaces at both ends, which are removed, and the preserved ones at the end, which hang.
		local first_visible, last_visible = line_first, line_last
		while first_visible <= line_last and (paragraph.code_points[first_visible] == SPACE and has_collapsible_spaces_at(paragraph, first_visible) or is_isolate_control(paragraph.code_points[first_visible] or 0)) do first_visible = first_visible + 1 end
		while last_visible >= first_visible and (is_space_at(paragraph, last_visible) and has_collapsible_spaces_at(paragraph, last_visible) or is_isolate_control(paragraph.code_points[last_visible] or 0)) do last_visible = last_visible - 1 end
		local last_non_hanging = last_visible
		while last_non_hanging >= first_visible and (is_space_at(paragraph, last_non_hanging) or is_isolate_control(paragraph.code_points[last_non_hanging] or 0)) do last_non_hanging = last_non_hanging - 1 end
		local function is_collapsed(index)
			--: is(index, Number)
			--: returns(Boolean)
			return (index < first_visible or index > last_visible) and paragraph.code_points[index] == SPACE
		end
		local is_rtl_paragraph = paragraph.bidi_paragraph.paragraph_level % 2 == 1
		-- Preserved spaces before a forced line break only hang if they don't fit (CSS Text 3, 4.1.3).
		local has_conditionally_hanging_spaces = is_last and last_visible > last_non_hanging

		local visual_runs = {}
		--: is(visual_runs, List({ text_run = TextRun, first_code_point_index = Number, last_code_point_index = Number, is_rtl = Boolean }))
		do
			for _, level_run in ipairs(line_last >= line_first and bidi.list_visual_runs_of_line(paragraph.bidi_paragraph, line_first, line_last) or {}) do
				local is_rtl = level_run.embedding_level % 2 == 1
				local level_parts = {}
				--: is(level_parts, List({ text_run = TextRun, first_code_point_index = Number, last_code_point_index = Number }))
				local part_first = level_run.first_code_point_index
				while part_first <= level_run.last_code_point_index do
					local text_run = paragraph.run_by_code_point[part_first]
					if not text_run then break end
					local part_last = min(level_run.last_code_point_index, text_run.last_code_point_index)
					-- A tab gets its own run, as its advance depends on its position.
					if paragraph.code_points[part_first] == TAB then part_last = part_first else for tab_index = part_first + 1, part_last do if paragraph.code_points[tab_index] == TAB then part_last = tab_index - 1 break end end end
					if is_rtl then table.insert(level_parts, 1, { text_run = text_run, first_code_point_index = part_first, last_code_point_index = part_last }) else level_parts[#level_parts + 1] = { text_run = text_run, first_code_point_index = part_first, last_code_point_index = part_last } end
					part_first = part_last + 1
				end
				for _, part in ipairs(level_parts) do visual_runs[#visual_runs + 1] = { text_run = part.text_run, first_code_point_index = part.first_code_point_index, last_code_point_index = part.last_code_point_index, is_rtl = is_rtl } end
			end
		end
		-- Find the runs with the left and right edges of inline boxes. Which edge is at the start depends on the direction of the box, not
		-- of its text (CSS 2.2, 8.6).
		local left_edges_by_run, right_edges_by_run = {}, {}
		--: is(left_edges_by_run, Map(Number, Set(InlineBox))); is(right_edges_by_run, Map(Number, Set(InlineBox)))
		if next(paragraph.starting_boxes) or next(paragraph.ending_boxes) then
			local is_started, is_ended = {}, {}
			--: is(is_started, Set(InlineBox)); is(is_ended, Set(InlineBox))
			for index = line_first, line_last do
				for _, inline_box in ipairs(paragraph.starting_boxes[index] or {}) do if inline_box.has_start_edge then is_started[inline_box] = true end end
				for _, inline_box in ipairs(paragraph.ending_boxes[index] or {}) do if inline_box.has_end_edge then is_ended[inline_box] = true end end
			end
			local leftmost_run, rightmost_run = {}, {}
			--: is(leftmost_run, Map(InlineBox, Number)); is(rightmost_run, Map(InlineBox, Number))
			for run_index, visual_run in ipairs(visual_runs) do
				local ancestor = visual_run.text_run.span.inline_box
				while ancestor do
					leftmost_run[ancestor], rightmost_run[ancestor] = leftmost_run[ancestor] or run_index, run_index
					ancestor = ancestor.parent
				end
			end
			local function add_edge(edges_by_run, run_index, inline_box)
				--: is(edges_by_run, Map(Number, Set(InlineBox))); is(run_index, Number); is(inline_box, InlineBox)
				--: returns()
				local boxes = edges_by_run[run_index] or {}
				boxes[inline_box] = true
				edges_by_run[run_index] = boxes
			end
			for inline_box, run_index in pairs(leftmost_run) do if inline_box.style.is_rtl and is_ended[inline_box] or not inline_box.style.is_rtl and is_started[inline_box] then add_edge(left_edges_by_run, run_index, inline_box) end end
			for inline_box, run_index in pairs(rightmost_run) do if inline_box.style.is_rtl and is_started[inline_box] or not inline_box.style.is_rtl and is_ended[inline_box] then add_edge(right_edges_by_run, run_index, inline_box) end end
		end
		local function sum_run_edge_widths(boxes, is_left)
			--: is(boxes, Optional(Set(InlineBox))); is(is_left, Boolean)
			--: returns(Number)
			local edge_sum = 0
			if boxes then for inline_box in pairs(boxes) do edge_sum = edge_sum + (get_edge_widths(inline_box.style, is_left, percentage_base)) end end
			return edge_sum
		end

		local placed_runs = {}
		--: is(placed_runs, List(PlacedRun))
		local function place_runs(justification_space)
			--: is(justification_space, Number)
			--: returns(Number, Number)
			placed_runs = {}
			local x, hanging_width = 0, 0
			for run_index, visual_run in ipairs(visual_runs) do
				do
					local text_run, first, last, is_rtl = visual_run.text_run, visual_run.first_code_point_index, visual_run.last_code_point_index, visual_run.is_rtl
					local left = x
					x = x + sum_run_edge_widths(left_edges_by_run[run_index], true)
					local glyphs, run_width = {}, 0
					--: is(glyphs, List(text_layout.PositionedGlyph))
					if text_run.span.atomic_inline then run_width = get_advance(paragraph, first, x, percentage_base)
					elseif paragraph.code_points[first] == TAB then run_width = is_collapsed(first) and 0 or get_advance(paragraph, first, x + indent, percentage_base)
					elseif text_run.face then glyphs, run_width = list_glyphs(paragraph, text_run, first, last, is_rtl, justification_space, is_collapsed, line_first, line_last) end
					if (last > last_non_hanging and first <= last_non_hanging or first > last_non_hanging) and not has_conditionally_hanging_spaces then
						-- Measure what hangs.
						for _, glyph in ipairs(glyphs) do if first + glyph.cluster_offset > last_non_hanging then hanging_width = hanging_width + glyph.advance end end
						if paragraph.code_points[first] == TAB then hanging_width = hanging_width + run_width end
					end
					local run_x = x
					x = x + run_width
					if last == line_last and (paragraph.code_points[last] == SHY or paragraph.code_points[last_visible] == SHY and last_visible >= first) and not is_last and text_run.face then
						local shaped_hyphen = get_hyphen(text_run.span)
						local glyphs_with_hyphen = {}
						--: is(glyphs_with_hyphen, List(text_layout.PositionedGlyph))
						for _, glyph in ipairs(glyphs) do glyphs_with_hyphen[#glyphs_with_hyphen + 1] = glyph end
						for _, glyph in ipairs(shaped_hyphen.glyphs) do table.insert(glyphs_with_hyphen, is_rtl and 1 or #glyphs_with_hyphen + 1, { glyph_id = glyph.glyph_id, cluster_offset = (paragraph.code_points[last] == SHY and last or last_visible) - first, advance = glyph.advance, drawing_offset = nil }) end
						glyphs, run_width, x = glyphs_with_hyphen, run_width + shaped_hyphen.width, x + shaped_hyphen.width
					end
					x = x + sum_run_edge_widths(right_edges_by_run[run_index], false)
					local placed_run = { text_run = text_run, first_code_point_index = first, last_code_point_index = last, is_rtl = is_rtl, x = run_x, left = left, width = run_width, right = x, glyphs = glyphs }
					--: is(placed_run, PlacedRun)
					placed_runs[#placed_runs + 1] = placed_run
				end
			end
			return x, hanging_width
		end
		local total_width, hanging_width = place_runs(0)
		if has_conditionally_hanging_spaces and total_width > available_width - indent then
			local preserved_width = 0
			for index = last_non_hanging + 1, last_visible do preserved_width = preserved_width + get_advance(paragraph, index, 0, percentage_base) end
			hanging_width = min(preserved_width, total_width - (available_width - indent))
		end
		local line_width = total_width - hanging_width
		local text_align, free_width = root_style.text_align, available_width - indent - line_width
		if text_align == "justify" then
			if not is_last and free_width > 0 then
				local gap_count = 0
				for index = first_visible, last_non_hanging do if paragraph.code_points[index] == SPACE or paragraph.code_points[index] == NBSP then gap_count = gap_count + 1 end end
				if gap_count > 0 then
					total_width, hanging_width = place_runs(free_width / gap_count)
					line_width, free_width = available_width - indent, 0
				end
			end
			text_align = "start"
		end
		if text_align == "start" then text_align = is_rtl_paragraph and "right" or "left" elseif text_align == "end" then text_align = is_rtl_paragraph and "left" or "right" end
		local line_left = 0
		-- A line that overflows is aligned to the start.
		if free_width < 0 then line_left = is_rtl_paragraph and free_width or 0
		elseif text_align == "right" then line_left = free_width elseif text_align == "center" then line_left = free_width / 2 end
		if not is_rtl_paragraph then line_left = line_left + indent end
		if is_rtl_paragraph then line_left = line_left - hanging_width end

		-- Vertical alignment.
		local has_text = false
		for _, placed_run in ipairs(placed_runs) do has_text = has_text or #placed_run.glyphs > 0 and placed_run.text_run.span.inline_box == nil end
		--: Extents = { ascent = Number, descent = Number }
		-- baseline_shifts: from the line's baseline downwards. A box with `vertical-align: top` or `bottom` has its own entry in
		-- aligned_box_extents, which includes the boxes in it and is aligned with the line box at the end.
		local baseline_shifts, aligned_box_extents, aligned_boxes = {}, {}, {}
		--: is(baseline_shifts, Map(InlineBox, Number)); is(aligned_box_extents, Map(InlineBox, Extents)); is(aligned_boxes, List(InlineBox))
		local line_extents = { ascent = 0, descent = 0 }
		--: is(line_extents, Extents)
		local has_line_extents = false
		local function get_extents(inline_box)
			--: is(inline_box, Optional(InlineBox))
			--: returns(Extents)
			while inline_box do
				local extents = aligned_box_extents[inline_box]
				if extents then return extents end
				inline_box = inline_box.parent
			end
			return line_extents
		end
		local function extend_line(inline_box, ascent, descent)
			--: is(inline_box, Optional(InlineBox)); is(ascent, Number); is(descent, Number)
			--: returns()
			local extents = get_extents(inline_box)
			if extents == line_extents then
				if has_line_extents then line_extents.ascent, line_extents.descent = max(line_extents.ascent, ascent), max(line_extents.descent, descent) else line_extents.ascent, line_extents.descent, has_line_extents = ascent, descent, true end
			else extents.ascent, extents.descent = max(extents.ascent, ascent), max(extents.descent, descent) end
		end
		local function get_vertical_align_shift(style, ascent, descent, parent_style, parent_font, parent_font_size, line_height)
			--: is(style, Style); is(ascent, Number); is(descent, Number); is(parent_style, Style); is(parent_font, page_fonts.Font); is(parent_font_size, Number); is(line_height, Number)
			--: returns(Number)
			local vertical_align = style.vertical_align
			if vertical_align == "baseline" then return 0 end
			local metrics = parent_font.get_metrics(parent_font_size)
			if vertical_align == "sub" then return parent_font_size / 5 + 1
			elseif vertical_align == "super" then return -parent_font_size / 3 - 1
			elseif vertical_align == "middle" then return ascent - (ascent + descent) / 2 - metrics.x_height / 2
			elseif vertical_align == "text-top" then return ascent - metrics.ascent
			elseif vertical_align == "text-bottom" then return metrics.descent - descent
			elseif vertical_align == "length" then return -(style.vertical_align_offset.px + style.vertical_align_offset.percentage * line_height / 100) end
			return 0
		end
		local function get_baseline_shift(inline_box)
			--: is(inline_box, Optional(InlineBox))
			--: returns(Number)
			if not inline_box then return 0 end
			local known_shift = baseline_shifts[inline_box]
			if known_shift then return known_shift end
			local parent = inline_box.parent
			local parent_shift = get_baseline_shift(parent)
			local ascent, descent, line_height = get_line_height_extents(inline_box.style, inline_box.font, inline_box.font_size)
			local vertical_align = inline_box.style.vertical_align
			if vertical_align == "top" or vertical_align == "bottom" then
				baseline_shifts[inline_box], aligned_box_extents[inline_box] = 0, { ascent = ascent, descent = descent }
				aligned_boxes[#aligned_boxes + 1] = inline_box
				return 0
			end
			local shift = parent_shift + get_vertical_align_shift(inline_box.style, ascent, descent, parent and parent.style or root_style, parent and parent.font or root_font, parent and parent.font_size or root_font_size, line_height)
			baseline_shifts[inline_box] = shift
			if not options.has_quirky_line_height then extend_line(inline_box, ascent - shift, descent + shift) end
			return shift
		end
		local root_ascent, root_descent = get_line_height_extents(root_style, root_font, root_font_size)
		if not options.has_quirky_line_height or has_text or is_last and paragraph.has_forced_break then extend_line(nil, root_ascent, root_descent) end
		--: LineAlignedAtomicInline = { fragment = AtomicInlineFragment, is_top = Boolean }
		local text_fragments, atomic_fragments, line_aligned_fragments = {}, {}, {}
		--: is(text_fragments, List(TextFragment)); is(atomic_fragments, List(AtomicInlineFragment)); is(line_aligned_fragments, List(LineAlignedAtomicInline))
		local inline_box_by_text, atomic_inline_offsets = {}, {}
		--: is(inline_box_by_text, Map(TextFragment, InlineBox)); is(atomic_inline_offsets, Map(AtomicInlineFragment, { offset = Number, inline_box = Optional(InlineBox) }))
		for _, placed_run in ipairs(placed_runs) do
			local text_run = placed_run.text_run
			local span = text_run.span
			local inline_box = span.inline_box
			local shift = get_baseline_shift(inline_box)
			local atomic_inline = span.atomic_inline
			if atomic_inline then
				local size = atomic_inline_sizes[atomic_inline] or atomic_inline.layout(percentage_base)
				local fragment = { x = line_left + placed_run.x, y = 0, width = size.width, height = size.height, atomic_inline = atomic_inline, element = span.element, start_byte = paragraph.start_byte + (paragraph.byte_offsets[placed_run.first_code_point_index] or 0) }
				--: is(fragment, AtomicInlineFragment)
				atomic_fragments[#atomic_fragments + 1] = fragment
				local vertical_align = span.style.vertical_align
				if vertical_align == "top" or vertical_align == "bottom" then line_aligned_fragments[#line_aligned_fragments + 1] = { fragment = fragment, is_top = vertical_align == "top" }
				else
					local ascent, descent = size.baseline, size.height - size.baseline
					local _, _, line_height = get_line_height_extents(span.style, span.font, span.font_size)
					local atomic_shift = shift + get_vertical_align_shift(span.style, ascent, descent, inline_box and inline_box.style or root_style, inline_box and inline_box.font or root_font, inline_box and inline_box.font_size or root_font_size, line_height)
					extend_line(inline_box, ascent - atomic_shift, descent + atomic_shift)
					atomic_inline_offsets[fragment] = { offset = atomic_shift - ascent, inline_box = inline_box }
				end
			elseif text_run.face and #placed_run.glyphs > 0 then
				local face = text_run.face
				if options.has_quirky_line_height and inline_box then
					local ascent, descent = get_line_height_extents(inline_box.style, inline_box.font, inline_box.font_size)
					extend_line(inline_box, ascent - shift, descent + shift)
				end
				-- With `line-height: normal`, a fallback font also extends the line box.
				if face ~= span.font.primary_face and not span.style.line_height_px and not span.style.line_height_factor then
					local scale = span.font_size / face.units_per_em
					local ascent, descent, line_gap = floor(face.ascender * scale + 0.5), floor(-face.descender * scale + 0.5), floor(face.line_gap * scale + 0.5)
					local half_leading = floor(line_gap / 2)
					extend_line(inline_box, ascent + half_leading - shift, descent + line_gap - half_leading + shift)
				end
				local glyph_run = { face = face, glyphs = placed_run.glyphs, is_right_to_left = placed_run.is_rtl, x = 0, first_code_point_offset = 0, last_code_point_offset = placed_run.last_code_point_index - placed_run.first_code_point_index, cluster_base_offset = 0 }
				--: is(glyph_run, text_layout.GlyphRun)
				local last_drawn = placed_run.last_code_point_index
				while last_drawn > placed_run.first_code_point_index and is_collapsed(last_drawn) do last_drawn = last_drawn - 1 end
				local fragment = { x = line_left + placed_run.x, baseline = shift, width = placed_run.width, style = span.style, element = span.element, font = span.font, font_size = span.font_size, drawable_line = { glyph_runs = { glyph_run }, ascent = 0, ink_box = nil, code_points = paragraph.code_points, first_code_point_index = placed_run.first_code_point_index, fonts = span.font.font_list, language = span.language }, is_rtl = placed_run.is_rtl, paragraph = paragraph, first_code_point_index = placed_run.first_code_point_index,
					last_code_point_index = last_drawn, start_byte = paragraph.start_byte + (paragraph.byte_offsets[placed_run.first_code_point_index] or 0), end_byte = paragraph.start_byte + (paragraph.byte_offsets[last_drawn + 1] or #paragraph.text) }
				--: is(fragment, TextFragment)
				text_fragments[#text_fragments + 1] = fragment
				if inline_box then inline_box_by_text[fragment] = inline_box end
			end
		end
		-- Boxes that are aligned with the top or bottom extend the line box if they are higher.
		local line_ascent, line_descent = line_extents.ascent, line_extents.descent
		for _, line_aligned in ipairs(line_aligned_fragments) do
			local excess = line_aligned.fragment.height - (line_ascent + line_descent)
			if excess > 0 then if line_aligned.is_top then line_descent = line_descent + excess else line_ascent = line_ascent + excess end end
		end
		for _, inline_box in ipairs(aligned_boxes) do
			local extents = aligned_box_extents[inline_box]
			local excess = extents and extents.ascent + extents.descent - (line_ascent + line_descent) or 0
			if excess > 0 then if inline_box.style.vertical_align == "top" then line_descent = line_descent + excess else line_ascent = line_ascent + excess end end
		end
		local baseline = top + line_ascent
		for _, inline_box in ipairs(aligned_boxes) do
			local extents = aligned_box_extents[inline_box]
			if extents then baseline_shifts[inline_box] = inline_box.style.vertical_align == "top" and extents.ascent - line_ascent or line_descent - extents.descent end
		end
		-- Returns the distance from the line's baseline to that of an inline box. The shifts in a box with `vertical-align: top` or
		-- `bottom` are relative to it.
		local function get_total_shift(inline_box)
			--: is(inline_box, Optional(InlineBox))
			--: returns(Number)
			local shift, ancestor = 0, inline_box
			while ancestor do
				if aligned_box_extents[ancestor] then return (ancestor == inline_box and 0 or baseline_shifts[inline_box or ancestor] or 0) + (baseline_shifts[ancestor] or 0) end
				ancestor = ancestor.parent
			end
			shift = inline_box and baseline_shifts[inline_box] or 0
			return shift
		end
		for _, fragment in ipairs(text_fragments) do fragment.baseline = baseline + get_total_shift(inline_box_by_text[fragment]) end
		for _, fragment in ipairs(atomic_fragments) do
			local offset = atomic_inline_offsets[fragment]
			if offset then fragment.y = baseline + offset.offset + (get_total_shift(offset.inline_box) - get_baseline_shift(offset.inline_box)) end
		end
		for _, line_aligned in ipairs(line_aligned_fragments) do line_aligned.fragment.y = line_aligned.is_top and top or top + line_ascent + line_descent - line_aligned.fragment.height end

		-- Create the fragments of the inline boxes.
		local box_fragments = {}
		--: is(box_fragments, List(InlineBoxFragment))
		--: OpenFragment = { left = Number, right = Number, last_run_index = Number, has_left_edge = Boolean, has_right_edge = Boolean, depth = Number }
		local open_fragments = {}
		--: is(open_fragments, Map(InlineBox, OpenFragment))
		local box_order = {}
		--: is(box_order, List(InlineBox))
		local function finish_box_fragment(inline_box)
			--: is(inline_box, InlineBox)
			--: returns()
			local open_fragment = open_fragments[inline_box]
			if not open_fragment then return end
			local style, metrics = inline_box.style, inline_box.font.get_metrics(inline_box.font_size)
			local top_edge_width = (style.border_top.style == "none" or style.border_top.style == "hidden") and 0 or style.border_top.width
			local bottom_edge_width = (style.border_bottom.style == "none" or style.border_bottom.style == "hidden") and 0 or style.border_bottom.width
			top_edge_width, bottom_edge_width = top_edge_width + resolve_length(style.padding_top, percentage_base), bottom_edge_width + resolve_length(style.padding_bottom, percentage_base)
			local top_y = baseline + get_total_shift(inline_box) - metrics.ascent - top_edge_width
			box_fragments[#box_fragments + 1] = { x = line_left + open_fragment.left, y = top_y, width = open_fragment.right - open_fragment.left, height = metrics.ascent + metrics.descent + top_edge_width + bottom_edge_width, style = style, element = inline_box.element, has_left_edge = open_fragment.has_left_edge, has_right_edge = open_fragment.has_right_edge, depth = open_fragment.depth }
			open_fragments[inline_box] = nil
		end
		for run_index, placed_run in ipairs(placed_runs) do
			local enclosing_boxes = {}
			--: is(enclosing_boxes, List(InlineBox))
			local ancestor = placed_run.text_run.span.inline_box
			while ancestor do
				table.insert(enclosing_boxes, 1, ancestor)
				ancestor = ancestor.parent
			end
			local box_left, box_right = placed_run.left, placed_run.right
			-- From the outermost to the innermost, with the edges of each subtracted.
			local left_edges, right_edges = left_edges_by_run[run_index], right_edges_by_run[run_index]
			for depth, inline_box in ipairs(enclosing_boxes) do
				local has_left_edge, has_right_edge = left_edges ~= nil and left_edges[inline_box] == true, right_edges ~= nil and right_edges[inline_box] == true
				local open_fragment = open_fragments[inline_box]
				if not open_fragment or open_fragment.last_run_index ~= run_index - 1 then
					if open_fragment then finish_box_fragment(inline_box) else box_order[#box_order + 1] = inline_box end
					open_fragment = { left = box_left, right = box_right, last_run_index = run_index, has_left_edge = false, has_right_edge = false, depth = depth }
					--: is(open_fragment, OpenFragment)
				end
				if has_left_edge then
					local edge_width, margin = get_edge_widths(inline_box.style, true, percentage_base)
					open_fragment.left, open_fragment.has_left_edge = box_left + margin, true
					box_left = box_left + edge_width
				end
				open_fragment.right, open_fragment.last_run_index = box_right, run_index
				if has_right_edge then
					local edge_width, margin = get_edge_widths(inline_box.style, false, percentage_base)
					open_fragment.right, open_fragment.has_right_edge = box_right - margin, true
					box_right = box_right - edge_width
				end
				open_fragments[inline_box] = open_fragment
			end
		end
		for _, inline_box in ipairs(box_order) do finish_box_fragment(inline_box) end
		table.sort(box_fragments, function(first_fragment, second_fragment)
			--: is(first_fragment, InlineBoxFragment); is(second_fragment, InlineBoxFragment)
			if first_fragment.depth ~= second_fragment.depth then return first_fragment.depth < second_fragment.depth end
			return first_fragment.x < second_fragment.x
		end)
		return { top = top, height = line_ascent + line_descent, baseline = baseline, x = line_left, width = line_width, text_fragments = text_fragments, atomic_fragments = atomic_fragments, box_fragments = box_fragments, start_byte = paragraph.start_byte + (paragraph.byte_offsets[line_first] or 0), end_byte = paragraph.start_byte + (line_last >= line_first and paragraph.byte_offsets[line_last + 1] or #paragraph.text), is_rtl = is_rtl_paragraph }
	end

	local function layout(available_width)
		--: is(available_width, Number)
		--: returns(InlineLayout)
		ensure_analyzed()
		atomic_inline_sizes = {}
		local lines, top, content_width = {}, 0, 0
		--: is(lines, List(LineBox))
		local percentage_base = available_width == huge and 0 or available_width
		if is_empty then return { available_width = available_width, height = 0, content_width = 0, lines = lines, first_baseline = nil, last_baseline = nil } end
		for paragraph_index, paragraph in ipairs(paragraphs) do
			local first, code_point_count = 1, #paragraph.code_points
			if code_point_count > 0 or paragraph.has_forced_break then
				repeat
					local indent = paragraph_index == 1 and first == 1 and resolve_length(root_style.text_indent, percentage_base) or 0
					local last = find_line_end(paragraph, first, available_width, percentage_base, indent)
					local line = create_line_box(paragraph, first, last, available_width, percentage_base, indent, last >= code_point_count, top)
					-- After it's cut, text can be slightly wider than before, as it's shaped again.
					local tries = 0
					while line.width + indent > available_width + 0.5 and tries < 4 and available_width < huge do
						local shorter_last = last - 1
						while shorter_last >= first and paragraph.line_breaks[shorter_last] ~= BREAK_OPPORTUNITY do shorter_last = shorter_last - 1 end
						if shorter_last < first then break end
						last, tries = shorter_last, tries + 1
						line = create_line_box(paragraph, first, last, available_width, percentage_base, indent, last >= code_point_count, top)
					end
					-- A line that only has collapsed spaces doesn't create a line box.
					if #line.text_fragments > 0 or #line.atomic_fragments > 0 or #line.box_fragments > 0 or paragraph.has_forced_break then
						lines[#lines + 1] = line
						top, content_width = top + line.height, max(content_width, line.x + line.width)
					end
					first = last + 1
				until first > code_point_count
			end
		end
		local first_line, last_line = lines[1], lines[#lines]
		return { available_width = available_width, height = top, content_width = content_width, lines = lines, first_baseline = first_line and first_line.baseline, last_baseline = last_line and last_line.baseline }
	end

	local known_min_width, known_max_width = nil, 0
	--: is(known_min_width, Optional(Number))
	local function measure()
		--: returns(Number, Number)
		ensure_analyzed()
		if known_min_width then return known_min_width, known_max_width end
		local min_width, max_width = 0, 0
		for paragraph_index, paragraph in ipairs(paragraphs) do
			local indent = paragraph_index == 1 and root_style.text_indent.px or 0
			-- unbreakable_width: since the last break opportunity.
			local x, pending_space_width, unbreakable_width, held_space_width, has_content = indent, 0, indent, 0, false
			for index in ipairs(paragraph.code_points) do
				local span = paragraph.spans[index]
				local style = span and span.style or root_style
				local start_edge_width, end_edge_width = sum_edge_widths(paragraph.starting_boxes[index], true, 0), sum_edge_widths(paragraph.ending_boxes[index], false, 0)
				local atomic_inline = span and span.atomic_inline
				local own_min_width, own_max_width = 0, 0
				if atomic_inline then own_min_width, own_max_width = atomic_inline.measure()
				else
					own_max_width = paragraph.code_points[index] == TAB and span and get_tab_width(style, x + pending_space_width) or paragraph.advances[index] or 0
					own_min_width = own_max_width
				end
				if span and span.is_control and own_max_width == 0 then x, unbreakable_width = x + start_edge_width + end_edge_width, unbreakable_width + start_edge_width + end_edge_width
				elseif is_space_at(paragraph, index) and collapses_spaces(style) then
					if has_content then pending_space_width = pending_space_width + own_max_width end
					x, unbreakable_width = x + start_edge_width + end_edge_width, unbreakable_width + start_edge_width + end_edge_width
					if has_content then held_space_width = held_space_width + own_max_width end
				elseif is_space_at(paragraph, index) and allows_wrapping(style) then
					-- Preserved spaces hang at the end of a line, so they only count for the max-content width (CSS Text 3, 4.1.3).
					x, has_content = x + pending_space_width + start_edge_width + own_max_width + end_edge_width, true
					pending_space_width = 0
					unbreakable_width, held_space_width = unbreakable_width + start_edge_width + end_edge_width, held_space_width + own_min_width
				else
					x, has_content = x + pending_space_width + start_edge_width + own_max_width + end_edge_width, true
					pending_space_width = 0
					if (style.overflow_wrap == "anywhere" or style.word_break == "break-word") and allows_wrapping(style) and index > 1 and paragraph.grapheme_boundaries[index - 1] then
						min_width = max(min_width, unbreakable_width)
						unbreakable_width = 0
					end
					unbreakable_width, held_space_width = unbreakable_width + held_space_width + start_edge_width + own_min_width + end_edge_width, 0
				end
				min_width = max(min_width, unbreakable_width)
				if paragraph.line_breaks[index] == BREAK_OPPORTUNITY then
					if paragraph.code_points[index] == SHY and span and not atomic_inline then min_width = max(min_width, unbreakable_width + get_hyphen(span).width) end
					unbreakable_width, held_space_width = 0, 0
				end
			end
			max_width = max(max_width, x)
		end
		known_min_width, known_max_width = min_width, max(min_width, max_width)
		return known_min_width, known_max_width
	end

	return { text = table.concat(paragraph_texts), is_empty = is_empty, measure = measure, layout = layout }
end

local IS_CURSIVE_SCRIPT = { Arab = true, Syrc = true, Nkoo = true, Mong = true, Mand = true, Phag = true, Rohg = true }
--: is(IS_CURSIVE_SCRIPT, Set(String))

-- Shapes a part of a text run. Text with letter-spacing gets no ligatures.
function shape_run(paragraph, text_run, first, last, is_rtl)
	--: is(paragraph, ShapedParagraph); is(text_run, TextRun); is(first, Number); is(last, Number); is(is_rtl, Boolean)
	--: returns(ShapedRun)
	local span, face = text_run.span, text_run.face
	local glyphs, unsafe_to_break, width = {}, {}, 0
	--: is(glyphs, List(text_layout.PositionedGlyph)); is(unsafe_to_break, Map(Number, Boolean))
	if not face then return { glyphs = glyphs, unsafe_to_break = unsafe_to_break, width = 0 } end
	local style, byte_offsets = span.style, paragraph.byte_offsets
	local scale = span.font_size / face.units_per_em
	local function shape_range(first_index, last_index, output_glyphs)
		--: is(first_index, Number); is(last_index, Number); is(output_glyphs, List(text_layout.PositionedGlyph))
		--: returns()
		local start_byte = byte_offsets[first_index] or 0
		local code_point_index = is_rtl and last_index or first_index
		face.harfbuzz_font:shape(paragraph.text, start_byte, (byte_offsets[last_index + 1] or #paragraph.text) - start_byte, is_rtl, text_run.script_tag, span.language, function(glyph_id, cluster, advance, offset_x, offset_y, is_unsafe)
			if is_rtl then while code_point_index > first_index and (byte_offsets[code_point_index] or 0) > cluster do code_point_index = code_point_index - 1 end else while code_point_index < last_index and (byte_offsets[code_point_index + 1] or huge) <= cluster do code_point_index = code_point_index + 1 end end
			output_glyphs[#output_glyphs + 1] = { glyph_id = glyph_id, cluster_offset = code_point_index - first, advance = advance * scale, drawing_offset = (offset_x ~= 0 or offset_y ~= 0) and { x = offset_x * scale, y = -offset_y * scale } or nil }
			if is_unsafe then unsafe_to_break[code_point_index] = true end
		end)
	end
	shape_range(first, last, glyphs)
	-- letter-spacing isn't applied to cursive scripts (CSS Text 3, 8.2.1).
	local letter_spacing = IS_CURSIVE_SCRIPT[text_run.script_tag or ""] and 0 or style.letter_spacing
	if letter_spacing ~= 0 or style.word_spacing ~= 0 then
		-- Only splits the text inside of ligatures, so that kerning is kept elsewhere.
		local function shape_without_ligatures(first_index, last_index)
			--: is(first_index, Number); is(last_index, Number)
			--: returns()
			local range_glyphs, has_glyph = {}, {}
			--: is(range_glyphs, List(text_layout.PositionedGlyph)); is(has_glyph, Set(Number))
			shape_range(first_index, last_index, range_glyphs)
			for _, glyph in ipairs(range_glyphs) do has_glyph[first + glyph.cluster_offset] = true end
			local part_first = first_index
			for index = first_index, last_index - 1 do
				if paragraph.grapheme_boundaries[index] and not has_glyph[index + 1] then
					shape_without_ligatures(part_first, index)
					part_first = index + 1
				end
			end
			if part_first > first_index then return shape_without_ligatures(part_first, last_index) end
			for i, glyph in ipairs(range_glyphs) do if is_rtl then table.insert(glyphs, i, glyph) else glyphs[#glyphs + 1] = glyph end end
		end
		if letter_spacing ~= 0 then
			glyphs = {}
			shape_without_ligatures(first, last)
		end
		-- Add the spacing after each cluster.
		for i, glyph in ipairs(glyphs) do
			local next_glyph = glyphs[i + 1]
			if not next_glyph or next_glyph.cluster_offset ~= glyph.cluster_offset then
				local code_point = paragraph.code_points[first + glyph.cluster_offset]
				local spacing = letter_spacing
				if code_point == ZWSP or code_point == SHY then spacing = 0 end
				if code_point == SPACE or code_point == NBSP then spacing = spacing + style.word_spacing end
				glyphs[i] = { glyph_id = glyph.glyph_id, cluster_offset = glyph.cluster_offset, advance = glyph.advance + spacing, drawing_offset = glyph.drawing_offset }
			end
		end
	end
	for _, glyph in ipairs(glyphs) do width = width + glyph.advance end
	return { glyphs = glyphs, unsafe_to_break = unsafe_to_break, width = width }
end

-- Positions ----------------------------------------------------------------------------------------------------------------------

-- A grapheme cluster on screen.
--: ClusterPosition = { start_byte = Number, end_byte = Number, left = Number, right = Number }
local clusters_by_fragment = weak_map()
--: is(clusters_by_fragment, Map(TextFragment, List(ClusterPosition)))
-- Lists the clusters of a text fragment from left to right.
local function list_clusters(fragment)
	--: is(fragment, TextFragment)
	--: returns(List(ClusterPosition))
	local known_clusters = clusters_by_fragment[fragment]
	if known_clusters then return known_clusters end
	local paragraph, clusters, x = fragment.paragraph, {}, fragment.x
	--: is(clusters, List(ClusterPosition))
	local glyph_run = fragment.drawable_line.glyph_runs[1]
	local glyph_clusters = {}
	--: is(glyph_clusters, List({ code_point_offset = Number, left = Number, right = Number }))
	for _, glyph in ipairs(glyph_run and glyph_run.glyphs or {}) do
		local last_cluster = glyph_clusters[#glyph_clusters]
		if last_cluster and last_cluster.code_point_offset == glyph.cluster_offset then last_cluster.right = x + glyph.advance else glyph_clusters[#glyph_clusters + 1] = { code_point_offset = glyph.cluster_offset, left = x, right = x + glyph.advance } end
		x = x + glyph.advance
	end
	for i, glyph_cluster in ipairs(glyph_clusters) do
		local next_cluster = glyph_clusters[fragment.is_rtl and i - 1 or i + 1]
		local first, last = fragment.first_code_point_index + glyph_cluster.code_point_offset, next_cluster and fragment.first_code_point_index + next_cluster.code_point_offset - 1 or fragment.last_code_point_index
		-- Collapsed spaces at the end aren't part of a cluster.
		while last > first and paragraph.code_points[last] == SPACE do last = last - 1 end
		-- The width of a ligature is divided equally among its clusters.
		local parts, part_first = {}, first
		--: is(parts, List({ first_code_point_index = Number, last_code_point_index = Number }))
		for index = first, last do
			if paragraph.grapheme_boundaries[index] or index == last then
				parts[#parts + 1] = { first_code_point_index = part_first, last_code_point_index = index }
				part_first = index + 1
			end
		end
		local part_width = (glyph_cluster.right - glyph_cluster.left) / max(1, #parts)
		for part_index = 1, #parts do
			local part = parts[fragment.is_rtl and #parts + 1 - part_index or part_index]
			if part then clusters[#clusters + 1] = { start_byte = paragraph.start_byte + (paragraph.byte_offsets[part.first_code_point_index] or 0), end_byte = paragraph.start_byte + (paragraph.byte_offsets[part.last_code_point_index + 1] or #paragraph.text), left = glyph_cluster.left + (part_index - 1) * part_width, right = glyph_cluster.left + part_index * part_width } end
		end
	end
	clusters_by_fragment[fragment] = clusters
	return clusters
end

-- Returns the offset of the cluster boundary that is nearest to a point.
function M.find_byte_at_point(inline_layout, x, y)
	--: is(inline_layout, InlineLayout); is(x, Number); is(y, Number)
	--: returns(Number)
	local line_box = inline_layout.lines[1]
	for _, candidate in ipairs(inline_layout.lines) do if candidate.top <= y then line_box = candidate end end
	if not line_box then return 0 end
	local nearest_byte, nearest_distance = line_box.start_byte, huge
	local function consider(byte, byte_x)
		--: is(byte, Number); is(byte_x, Number)
		--: returns()
		local distance = math.abs(byte_x - x)
		if distance < nearest_distance then nearest_byte, nearest_distance = byte, distance end
	end
	for _, fragment in ipairs(line_box.text_fragments) do
		for _, cluster in ipairs(list_clusters(fragment)) do
			consider(fragment.is_rtl and cluster.end_byte or cluster.start_byte, cluster.left)
			consider(fragment.is_rtl and cluster.start_byte or cluster.end_byte, cluster.right)
		end
	end
	for _, fragment in ipairs(line_box.atomic_fragments) do
		consider(fragment.start_byte, fragment.x)
		consider(fragment.start_byte + 3, fragment.x + fragment.width)
	end
	return nearest_byte
end

--: Interval = { left = Number, right = Number }
function M.get_range_rectangles(inline_layout, start_byte, end_byte)
	--: is(inline_layout, InlineLayout); is(start_byte, Number); is(end_byte, Number)
	--: returns(List(Rectangle))
	local rectangles = {}
	--: is(rectangles, List(Rectangle))
	for _, line_box in ipairs(inline_layout.lines) do
		if line_box.end_byte > start_byte and line_box.start_byte < end_byte then
			local intervals = {}
			--: is(intervals, List(Interval))
			for _, fragment in ipairs(line_box.text_fragments) do
				if fragment.end_byte > start_byte and fragment.start_byte < end_byte then
					for _, cluster in ipairs(list_clusters(fragment)) do if cluster.start_byte < end_byte and cluster.end_byte > start_byte then intervals[#intervals + 1] = { left = cluster.left, right = cluster.right } end end
				end
			end
			for _, fragment in ipairs(line_box.atomic_fragments) do if fragment.start_byte >= start_byte and fragment.start_byte < end_byte then intervals[#intervals + 1] = { left = fragment.x, right = fragment.x + fragment.width } end end
			table.sort(intervals, function(first, second)
				--: is(first, Interval); is(second, Interval)
				return first.left < second.left
			end)
			local current = nil
			--: is(current, Optional(Rectangle))
			for _, interval in ipairs(intervals) do
				if current and interval.left <= current.x + current.width + 0.5 then current.width = max(current.width, interval.right - current.x)
				else
					local index = #rectangles + 1
					rectangles[index] = { x = interval.left, y = line_box.top, width = interval.right - interval.left, height = line_box.height }
					current = rectangles[index]
				end
			end
		end
	end
	return rectangles
end
M.list_clusters = list_clusters

return M
