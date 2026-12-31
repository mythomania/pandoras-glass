-- Lays out text: shapes it with an ordered font list at one size, and breaks it into lines. Returns what painting needs (the positioned
-- glyphs of each line), and what editing and input methods need (carets, selection rectangles, and the positions they move to).
--
-- Coordinates are logical pixels, with y down from the top of the first line. Positions in the text are byte offsets into the UTF-8 string,
-- from 0.
--
-- A caret position is a boundary between grapheme clusters (UAX #29). Some are displayed at two places: the end of a wrapped line and the
-- start of the next one, or a boundary between left-to-right and right-to-left text. There, the affinity decides: "down" (the default) puts
-- the caret at the leading edge of the grapheme that starts at the position, "up" at the trailing edge of the one that ends there.
--
-- A paragraph ends after a mandatory line break (UAX #14 classes BK, CR, LF, NL; CR LF is one break) or a paragraph separator (UAX #9 class
-- B). Each is a bidi paragraph, whose base direction is that of the style or follows from rules P2 and P3. Each is analyzed, shaped and
-- broken into lines independently, and is kept when text elsewhere is replaced.
--
-- Within a paragraph, the text is shaped in items, which are maximal runs with one bidi level, one script and one face. Lines break at the
-- opportunities of UAX #14. The part of an item that is on a line uses the glyphs of the item if HarfBuzz says that it's safe to break
-- there (no UNSAFE_TO_BREAK on the cluster after it) and the direction is the same. Otherwise, the part is shaped by itself, and its new
-- width counts for line breaking. The runs of a line are reordered by the rules L1 and L2.
local fonts = require("text.fonts")
local bidi = require("unicode.bidi")
local line_breaking = require("unicode.line_breaking")
local script_properties = require("unicode.scripts")
local segmentation = require("unicode.segmentation")
local utf8 = require("unicode.utf8")

local layout = {}

local floor, huge, max, min = math.floor, math.huge, math.max, math.min
local LINE_BREAK_CLASS = line_breaking.line_break_class_numbers
local BREAK_OPPORTUNITY = line_breaking.BREAK_OPPORTUNITY
local ROUNDING_TOLERANCE = 1e-6
local TAB_CODE_POINT, DEFAULT_TAB_SPACES = 9, 8

-- x0 > x1 if the box is empty.
--: local InkBox = fonts.InkBox
--: local Face = fonts.Face
--: LayoutFonts = { primary = Face, itemize = Method({ List(Number), Map(Number, String), List(Boolean), Optional(String) }, { List(fonts.FaceRun) }), get_emphasized_list = Method({ String }, { LayoutFonts }), explain_face_choice = Method({ Number, Face, Optional(String) }, { fonts.FontSelectionReason }) }
-- font_style: "bold", "italic" or "bold italic". In a list, the ranges are in order and don't overlap.
--: Emphasis = { start_byte = Number, end_byte = Number, font_style = String }
-- min_distance: A tab goes to the next stop if this one is nearer.
--: TabStops = { interval = Number, min_distance = Number, space_width = Number }
--: local BaseDirection = bidi.BaseDirection
-- tab_stops: nil until it is needed.
--: ParagraphStyle = { fonts = LayoutFonts, size = Number, direction = Optional(BaseDirection), language = Optional(String), tab_spaces = Optional(Number), should_indent_wrapped_lines = Boolean, tab_stops = Optional(TabStops) }
-- The beginning of a paragraph that continues in another Paragraph.
--: ParagraphStart = { is_right_to_left = Boolean, indentation_width = Number }

-- A glyph in logical pixels, y down. cluster_offset: The first code point of its cluster, from 0 at the first one that was shaped.
-- drawing_offset: How far from the pen position it is drawn. nil for most glyphs, because a table with four fields takes 160 bytes rather
-- than 256.
--: GlyphOffset = { x = Number, y = Number }
--: PositionedGlyph = { glyph_id = Number, cluster_offset = Number, advance = Number, drawing_offset = Optional(GlyphOffset) }
-- glyphs: In visual order. unsafe_to_break_offsets: The cluster offsets before which the text can't be split without shaping both sides
-- again.
--: ShapedText = { glyphs = List(PositionedGlyph), unsafe_to_break_offsets = List(Number), width = Number }
-- is_reused: The text was shaped before an edit. is_tab: Its width depends on its position in the line.
--: ShapingItem = { first_code_point_index = Number, last_code_point_index = Number, face = Face, embedding_level = Number, is_right_to_left = Boolean, script_tag = Optional(String), shaped_text = ShapedText, is_reused = Boolean, is_tab = Boolean }
-- x: Relative to the line. The offsets are relative to the first code point of the line. cluster_base_offset: What the glyphs' cluster
-- offsets are relative to.
--: GlyphRun = { face = Face, glyphs = List(PositionedGlyph), is_right_to_left = Boolean, x = Number, first_code_point_offset = Number, last_code_point_offset = Number, cluster_base_offset = Number }
-- The bytes are relative to the start of the line. index: In the line, from left to right.
--: Grapheme = { index = Number, start_byte = Number, end_byte = Number, left = Number, right = Number, is_right_to_left = Boolean }
-- grapheme_by_start, grapheme_by_end: By byte offsets.
--: LineGraphemes = { graphemes = List(Grapheme), grapheme_by_start = Map(Number, Grapheme), grapheme_by_end = Map(Number, Grapheme) }

-- Returns the index of the first item for which is_match is true, or the one after the last item. It has to be true for all items after
-- that one, too.
local function find_first_index(list, is_match)
	local previous_index, step = 0, 1
	while step <= #list do step = step * 2 end
	while step >= 1 do
		local item = list[previous_index + step]
		if item and not is_match(item) then previous_index = previous_index + step end
		step = step / 2
	end
	return previous_index + 1
end

-- Returns the last item before is_match becomes true, or the first item. The list can't be empty.
local function get_last_before(list, is_match)
	local item = list[max(1, find_first_index(list, is_match) - 1)]
	if not item then error("nothing to find in an empty list") end
	return item
end

local function is_hard_break(break_class) return break_class == LINE_BREAK_CLASS.BK or break_class == LINE_BREAK_CLASS.CR or break_class == LINE_BREAK_CLASS.LF or break_class == LINE_BREAK_CLASS.NL end
local function is_space_or_hard_break(break_class) return break_class == LINE_BREAK_CLASS.SP or is_hard_break(break_class) end

-- Paragraphs ----------------------------------------------------------------

-- Returns the position (from 1) of the last byte of the first paragraph end at or after a position, or nil. These are LF, VT, FF, CR, CR
-- LF, FS, GS, RS, NEL, LS and PS.
local function find_paragraph_end(text, position)
	--: is(position, Optional(Number))
	--: is(text, String)
	--: returns(Optional(Number))
	while true do
		local break_position = text:find("[\n\r\v\f\28-\30\194\226]", position)
		if not break_position then return nil end
		local character, next_characters = text:sub(break_position, break_position), text:sub(break_position + 1, break_position + 2)
		if character == "\r" then
			return next_characters:sub(1, 1) == "\n" and break_position + 1 or break_position
		elseif character == "\194" then
			if next_characters:sub(1, 1) == "\133" then return break_position + 1 end
		elseif character == "\226" then
			if next_characters == "\128\168" or next_characters == "\128\169" then return break_position + 2 end
		else
			return break_position
		end
		position = break_position + 1
	end
end

-- Returns the text of each paragraph with its break. has_last_paragraph: The text after the last break is a paragraph too, even if it is
-- empty.
local function split_into_paragraphs(text, has_last_paragraph)
	--: is(text, String)
	--: returns(List(String))
	local paragraph_texts, start_position = {}, 1
	local end_position = find_paragraph_end(text, 1)
	while end_position do
		paragraph_texts[#paragraph_texts + 1] = text:sub(start_position, end_position)
		start_position = end_position + 1
		end_position = find_paragraph_end(text, start_position)
	end
	if has_last_paragraph then paragraph_texts[#paragraph_texts + 1] = text:sub(start_position) end
	return paragraph_texts
end

-- Returns the ascent, the descent (positive) and the line gap in pixels. size: Pixels per em.
local function get_face_metrics(face, size)
	--: is(face, Face)
	--: returns(Number, Number, Number)
	local pixels_per_unit = size / face.units_per_em
	return face.ascender * pixels_per_unit, -face.descender * pixels_per_unit, face.line_gap * pixels_per_unit
end

-- By code point index: code_points; byte_offsets; break_classes; line_breaks and grapheme_ends (whether a line may break or a grapheme ends
-- after it); item_by_index; cluster_advances (for the first of each cluster); is_unsafe_to_break (whether the text can't be split before it
-- without shaping again).
-- lines: For the width laid_out_width.
local Paragraph = {}
Paragraph.__index = Paragraph

-- What is needed to draw a line. Other modules can create one too. ascent: From the top to the baseline. first_code_point_index: In
-- code_points. fonts, language: What the faces were chosen with.
--: DrawableLine = { glyph_runs = List(GlyphRun), ascent = Number, ink_box = Optional(InkBox), code_points = List(Number), first_code_point_index = Number, fonts = LayoutFonts, language = Optional(String) }
--: Line = { paragraph = Paragraph, code_points = List(Number), fonts = LayoutFonts, language = Optional(String), first_code_point_index = Number, last_code_point_index = Number, start_in_paragraph = Number, end_in_paragraph = Number, content_end_in_paragraph = Number, width = Number, ascent = Number, descent = Number, height = Number, glyph_runs = List(GlyphRun), line_graphemes = Optional(LineGraphemes), ink_box = Optional(InkBox), indentation_width = Number, index = Number, start_byte = Number, end_byte = Number, content_end_byte = Number, top_in_paragraph = Number, top = Number, baseline = Number, x = Number }
--: extends(Line, DrawableLine)
-- Both offsets are inclusive, and relative to the first code point of the line.
--: LineRange = { first_code_point_offset = Number, last_code_point_offset = Number }
-- A range that is drawn in this color.
--: ColoredRange = { first_code_point_offset = Number, last_code_point_offset = Number, color = Number }
--: extends(ColoredRange, LineRange); extends(GlyphRun, LineRange)
-- The paragraph that another one was edited from, and how many bytes at the start and at the end are the same.
--: EditedParagraph = { paragraph = Paragraph, equal_start_bytes = Number, equal_end_bytes = Number }
-- A part of an item that was shaped by itself.
--: ShapedPiece = { last_code_point_index = Number, item = ShapingItem, shaped_text = ShapedText }
--: WordSegment = { first_code_point_index = Number, last_code_point_index = Number, is_word = Boolean }

-- After the last code point, returns the length of the text.
function Paragraph:get_byte_offset(code_point_index)
	--: is(code_point_index, Number)
	--: returns(Number)
	return self.byte_offsets[code_point_index] or #self.text
end

-- last_index: Inclusive.
function Paragraph:shape_code_points(first_index, last_index, face, is_right_to_left, script_tag)
	--: is(face, Face)
	--: is(is_right_to_left, Boolean)
	--: is(script_tag, Optional(String))
	--: is(first_index, Number); is(last_index, Number)
	--: returns(ShapedText)
	local style = self.style
	local start_byte = self:get_byte_offset(first_index)
	local pixels_per_unit = style.size / face.units_per_em
	local glyphs, unsafe_to_break_offsets, width = {}, {}, 0
	--: is(glyphs, List(PositionedGlyph))
	--: is(unsafe_to_break_offsets, List(Number))
	-- The clusters are in ascending order from left to right, and in descending order from right to left.
	local cluster_index = is_right_to_left and last_index or first_index
	face.harfbuzz_font:shape(self.text, start_byte, self:get_byte_offset(last_index + 1) - start_byte, is_right_to_left, script_tag, style.language,
		function(glyph_id, cluster, advance, x_offset, y_offset, is_unsafe)
			if is_right_to_left then
				while cluster_index > first_index and self:get_byte_offset(cluster_index) > cluster do cluster_index = cluster_index - 1 end
			else
				while cluster_index < last_index and self:get_byte_offset(cluster_index + 1) <= cluster do cluster_index = cluster_index + 1 end
			end
			local scaled_advance = advance * pixels_per_unit
			glyphs[#glyphs + 1] = { glyph_id = glyph_id, cluster_offset = cluster_index - first_index, advance = scaled_advance,
				drawing_offset = (x_offset ~= 0 or y_offset ~= 0) and { x = x_offset * pixels_per_unit, y = -y_offset * pixels_per_unit } or nil }
			if is_unsafe then unsafe_to_break_offsets[#unsafe_to_break_offsets + 1] = cluster_index - first_index end
			width = width + scaled_advance
		end)
	return { glyphs = glyphs, unsafe_to_break_offsets = unsafe_to_break_offsets, width = width }
end


-- HarfBuzz takes up to 5 code points on each side into account. They have at most this many bytes.
local SHAPING_CONTEXT_BYTES = 20

-- Returns the lengths of the longest common prefix and suffix, which don't overlap in the shorter string.
local function get_common_lengths(a, b)
	--: is(a, String)
	--: is(b, String)
	--: returns(Number, Number)
	local max_length = min(#a, #b)
	local low, high = 0, max_length
	while low < high do
		local middle = floor((low + high + 1) / 2)
		if a:sub(1, middle) == b:sub(1, middle) then low = middle else high = middle - 1 end
	end
	local prefix_length = low
	low, high = 0, max_length - prefix_length
	while low < high do
		local middle = floor((low + high + 1) / 2)
		if a:sub(-middle) == b:sub(-middle) then low = middle else high = middle - 1 end
	end
	return prefix_length, low
end

-- Returns what to add to a byte offset to get the one in the origin's paragraph, or nil if the range or the context that it was shaped in
-- changed.
function Paragraph:get_offset_in_origin(origin, start_byte, end_byte)
	--: is(start_byte, Number); is(end_byte, Number)
	--: is(origin, EditedParagraph)
	--: returns(Optional(Number))
	if end_byte + SHAPING_CONTEXT_BYTES <= origin.equal_start_bytes then return 0 end
	if start_byte - SHAPING_CONTEXT_BYTES >= #self.text - origin.equal_end_bytes then return #origin.paragraph.text - #self.text end
	return nil
end

-- At the end of the text, returns the index after the last code point.
function Paragraph:get_code_point_index(byte_offset)
	--: is(byte_offset, Number)
	--: returns(Number)
	return find_first_index(self.byte_offsets, function(offset) return offset > byte_offset end) - 1
end

-- Returns the result of shaping the same text in edited_from, if its context, face, level and script are the same.
function Paragraph:find_reusable_text(first_index, last_index, face, embedding_level, script_tag)
	--: is(first_index, Number); is(last_index, Number); is(face, Face); is(embedding_level, Number); is(script_tag, Optional(String))
	--: returns(Optional(ShapedText))
	local origin = self.edited_from
	if not origin then return nil end
	local start_byte, origin_paragraph = self:get_byte_offset(first_index), origin.paragraph
	local origin_offset = self:get_offset_in_origin(origin, start_byte, self:get_byte_offset(last_index + 1))
	if not origin_offset then return nil end
	local old_item = origin_paragraph.item_by_index[origin_paragraph:get_code_point_index(start_byte + origin_offset)]
	if old_item and origin_paragraph:get_byte_offset(old_item.first_code_point_index) == start_byte + origin_offset and old_item.last_code_point_index - old_item.first_code_point_index == last_index - first_index
		and old_item.face == face and old_item.embedding_level == embedding_level and old_item.script_tag == script_tag then
		return old_item.shaped_text
	end
	return nil
end

function Paragraph:add_item(first_index, last_index, face, embedding_level, script_tag)
	--: is(first_index, Number); is(last_index, Number)
	--: is(face, Face)
	--: is(embedding_level, Number)
	--: is(script_tag, Optional(String))
	--: returns()
	local is_right_to_left = embedding_level % 2 == 1
	if self.code_points[first_index] == TAB_CODE_POINT then
		local shaped_text = { glyphs = {}, unsafe_to_break_offsets = {}, width = 0 }
		--: is(shaped_text, ShapedText)
		local item = { first_code_point_index = first_index, last_code_point_index = last_index, face = face, embedding_level = embedding_level, is_right_to_left = is_right_to_left, script_tag = script_tag, shaped_text = shaped_text, is_reused = true, is_tab = true }
		--: is(item, ShapingItem)
		self.item_by_index[first_index] = item
		return
	end
	local reused_text = self:find_reusable_text(first_index, last_index, face, embedding_level, script_tag)
	local shaped_text = reused_text or self:shape_code_points(first_index, last_index, face, is_right_to_left, script_tag)
	local item = { first_code_point_index = first_index, last_code_point_index = last_index, face = face, embedding_level = embedding_level, is_right_to_left = is_right_to_left, script_tag = script_tag, shaped_text = shaped_text,
		is_reused = reused_text ~= nil, is_tab = false }
	--: is(item, ShapingItem)
	for index = first_index, last_index do self.item_by_index[index] = item end
	for _, glyph in ipairs(shaped_text.glyphs) do
		local cluster_index = first_index + glyph.cluster_offset
		self.cluster_advances[cluster_index] = (self.cluster_advances[cluster_index] or 0) + glyph.advance
	end
	for _, unsafe_offset in ipairs(shaped_text.unsafe_to_break_offsets) do self.is_unsafe_to_break[first_index + unsafe_offset] = true end
end

-- Adds one item for the text, or several if it contains tabs, each of which is an item.
function Paragraph:add_items(first_index, last_index, face, embedding_level, script_tag)
	--: is(first_index, Number); is(last_index, Number)
	--: is(face, Face)
	--: is(embedding_level, Number)
	--: is(script_tag, Optional(String))
	--: returns()
	local code_points, item_start = self.code_points, first_index
	for index = first_index, self.has_tabs and last_index or first_index - 1 do
		if code_points[index] == TAB_CODE_POINT then
			if item_start < index then self:add_item(item_start, index - 1, face, embedding_level, script_tag) end
			self:add_item(index, index, self.style.fonts.primary, embedding_level, script_tag)
			item_start = index + 1
		end
	end
	if item_start <= last_index then self:add_item(item_start, last_index, face, embedding_level, script_tag) end
end

-- A tab goes to the next tab stop. As in browsers (CSS Text 3, 4.2), it skips one that is nearer than half a digit.
local function get_tab_stops(style)
	--: is(style, ParagraphStyle)
	--: returns(TabStops)
	local resolved_tab_stops = style.tab_stops
	if not resolved_tab_stops then
		local face = style.fonts.primary
		local function measure_width(text)
			--: is(text, String)
			--: returns(Number)
			local total_advance = 0
			face.harfbuzz_font:shape(text, 0, #text, false, nil, style.language, function(_, _, advance) total_advance = total_advance + advance end)
			return total_advance * style.size / face.units_per_em
		end
		resolved_tab_stops = { interval = max(measure_width(" ") * (style.tab_spaces or DEFAULT_TAB_SPACES), 1), min_distance = measure_width("0") / 2, space_width = measure_width(" ") }
		--: is(resolved_tab_stops, TabStops)
		style.tab_stops = resolved_tab_stops
	end
	return resolved_tab_stops
end

local function get_x_after_tab(style, x)
	--: is(style, ParagraphStyle)
	--: is(x, Number)
	--: returns(Number)
	local resolved_tab_stops = get_tab_stops(style)
	local tab_stop = (floor(x / resolved_tab_stops.interval + ROUNDING_TOLERANCE) + 1) * resolved_tab_stops.interval
	return tab_stop - x < resolved_tab_stops.min_distance and tab_stop + resolved_tab_stops.interval or tab_stop
end

function Paragraph:get_x_after_tab(x)
	--: is(x, Number)
	--: returns(Number)
	return get_x_after_tab(self.style, x)
end

-- Returns the width of the spaces and tabs at the start of the text.
local function measure_indentation(text, style)
	--: is(text, String)
	--: is(style, ParagraphStyle)
	--: returns(Number)
	local x = 0
	for i = 1, #text do
		local byte = text:byte(i)
		if byte == TAB_CODE_POINT then x = get_x_after_tab(style, x) elseif byte == 32 then x = x + get_tab_stops(style).space_width else break end
	end
	return x
end
layout.measure_indentation = measure_indentation

-- Replaces the faces of emphasized text with bold and italic ones.
function Paragraph:apply_emphasis(face_runs, script_by_index)
	--: is(face_runs, List(fonts.FaceRun))
	--: is(script_by_index, Map(Number, String))
	--: returns(List(fonts.FaceRun))
	local style, face_by_index, faces_by_font_style = self.style, {}, {}
	--: is(face_by_index, Map(Number, Face))
	--: is(faces_by_font_style, Map(String, Map(Number, Face)))
	local function get_face_by_index(runs)
		--: is(runs, List(fonts.FaceRun))
		--: returns(Map(Number, Face))
		local face_by_code_point_index = {}
		--: is(face_by_code_point_index, Map(Number, Face))
		for _, run in ipairs(runs) do for index = run.first_code_point_index, run.last_code_point_index do face_by_code_point_index[index] = run.face end end
		return face_by_code_point_index
	end
	face_by_index = get_face_by_index(face_runs)
	for _, emphasis in ipairs(self.emphasis) do
		local emphasized_faces = faces_by_font_style[emphasis.font_style] or get_face_by_index(style.fonts:get_emphasized_list(emphasis.font_style):itemize(self.code_points, script_by_index, self.grapheme_ends, style.language))
		faces_by_font_style[emphasis.font_style] = emphasized_faces
		for index = self:get_code_point_index(emphasis.start_byte), min(self.code_point_count, self:get_code_point_index(emphasis.end_byte - 1)) do face_by_index[index] = emphasized_faces[index] or face_by_index[index] end
	end
	local emphasized_runs = {}
	--: is(emphasized_runs, List(fonts.FaceRun))
	for index = 1, self.code_point_count do
		local last_run, face = emphasized_runs[#emphasized_runs], face_by_index[index]
		if last_run and last_run.face == face then last_run.last_code_point_index = index elseif face then emphasized_runs[#emphasized_runs + 1] = { first_code_point_index = index, last_code_point_index = index, face = face } end
	end
	return emphasized_runs
end

-- Analyzes and shapes a paragraph. edited_paragraph: Its shaped text and lines are reused where text and context are the same.
-- paragraph_start: If the text is the rest of a longer paragraph.
local function create_paragraph(text, style, edited_paragraph, paragraph_start, emphasis)
	--: is(emphasis, Optional(List(Emphasis)))
	--: is(text, String)
	--: is(style, ParagraphStyle)
	--: is(edited_paragraph, Optional(Paragraph))
	--: is(paragraph_start, Optional(ParagraphStart))
	--: returns(Paragraph)
	local code_points, byte_offsets = utf8.decode_lossy(text)
	local break_classes, grapheme_ends = {}, segmentation.find_grapheme_cluster_boundaries(code_points)
	for index, code_point in ipairs(code_points) do break_classes[index] = line_breaking.get_line_break_class(code_point) end
	local bidi_levels = bidi.resolve_paragraph(code_points, paragraph_start and (paragraph_start.is_right_to_left and "rtl" or "ltr") or style.direction)
	local origin = nil
	if edited_paragraph then
		local equal_start_bytes, equal_end_bytes = get_common_lengths(edited_paragraph.text, text)
		origin = { paragraph = edited_paragraph, equal_start_bytes = equal_start_bytes, equal_end_bytes = equal_end_bytes }
		--: is(origin, EditedParagraph)
	end
	local item_by_index, cluster_advances, is_unsafe_to_break, piece_by_key, emphasis_ranges = {}, {}, {}, {}, emphasis or {}
	--: is(emphasis_ranges, List(Emphasis))
	--: is(item_by_index, List(ShapingItem))
	--: is(cluster_advances, Map(Number, Number))
	--: is(is_unsafe_to_break, Map(Number, Boolean))
	--: is(piece_by_key, Map(Number, ShapedPiece))
	local paragraph = setmetatable({
		text = text, style = style, code_points = code_points, byte_offsets = byte_offsets, code_point_count = #code_points, break_classes = break_classes, line_breaks = line_breaking.find_line_breaks(code_points), grapheme_ends = grapheme_ends,
		word_segments = nil, bidi_levels = bidi_levels, is_right_to_left = bidi_levels.paragraph_level % 2 == 1, item_by_index = item_by_index, cluster_advances = cluster_advances, is_unsafe_to_break = is_unsafe_to_break,
		piece_by_key = piece_by_key, edited_from = origin, lines = nil, laid_out_width = nil, line_by_start_byte = nil, height = 0, cached_max_content_width = nil,
		cached_min_content_width = nil, index = 0, start_byte = 0, top = 0, rows_above_height = 0, hidden_byte_count = 0, emphasis = emphasis_ranges, is_continued = paragraph_start ~= nil,
		indentation_width = style.should_indent_wrapped_lines and (paragraph_start and paragraph_start.indentation_width or not paragraph_start and measure_indentation(text, style)) or 0, has_tabs = text:find("\t", 1, true) ~= nil,
	}, Paragraph)
	-- Scripts are resolved within a run of one level, so a character of the script Common gets the script of text in its own direction.
	local script_by_index, script_runs = {}, {}
	--: ScriptAndLevelRun = { first_code_point_index = Number, last_code_point_index = Number, embedding_level = Number, script_tag = Optional(String) }
	--: is(script_runs, List(ScriptAndLevelRun))
	--: is(script_by_index, Map(Number, String))
	for _, level_run in ipairs(bidi.list_level_runs(bidi_levels, #code_points)) do
		for _, script_run in ipairs(script_properties.split_into_script_runs(code_points, level_run.first_code_point_index, level_run.last_code_point_index)) do
			script_runs[#script_runs + 1] = { first_code_point_index = script_run.first_code_point_index, last_code_point_index = script_run.last_code_point_index, embedding_level = level_run.embedding_level, script_tag = script_run.script_tag }
			for index = script_run.first_code_point_index, script_run.last_code_point_index do script_by_index[index] = script_run.script_tag end
		end
	end
	local face_runs = style.fonts:itemize(code_points, script_by_index, grapheme_ends, style.language)
	if #paragraph.emphasis > 0 then face_runs = paragraph:apply_emphasis(face_runs, script_by_index) end
	local face_run_index = 1
	for _, script_run in ipairs(script_runs) do
		local face_run = face_runs[face_run_index]
		while face_run and face_run.first_code_point_index <= script_run.last_code_point_index do
			paragraph:add_items(max(script_run.first_code_point_index, face_run.first_code_point_index), min(script_run.last_code_point_index, face_run.last_code_point_index), face_run.face, script_run.embedding_level, script_run.script_tag)
			if face_run.last_code_point_index > script_run.last_code_point_index then break end
			face_run_index = face_run_index + 1
			face_run = face_runs[face_run_index]
		end
	end
	return paragraph
end

-- Returns whether the part can use the glyphs of its item: it is safe to break on both sides, and the direction is the same.
function Paragraph:can_reuse_glyphs(item, first_index, last_index, is_right_to_left)
	--: is(first_index, Number); is(last_index, Number); is(is_right_to_left, Boolean)
	--: is(item, ShapingItem)
	--: returns(Boolean)
	return is_right_to_left == item.is_right_to_left and (first_index == item.first_code_point_index or not self.is_unsafe_to_break[first_index]) and (last_index == item.last_code_point_index or not self.is_unsafe_to_break[last_index + 1])
end

-- Shapes a part of an item by itself. The result is kept.
function Paragraph:shape_piece(item, first_index, last_index, is_right_to_left)
	--: is(first_index, Number); is(last_index, Number); is(is_right_to_left, Boolean)
	--: is(item, ShapingItem)
	--: returns(ShapedText)
	local piece_key = first_index * 2 + (is_right_to_left and 1 or 0)
	local piece = self.piece_by_key[piece_key]
	if piece and piece.last_code_point_index == last_index and piece.item == item then return piece.shaped_text end
	piece = { last_code_point_index = last_index, item = item, shaped_text = self:shape_code_points(first_index, last_index, item.face, is_right_to_left, item.script_tag) }
	--: is(piece, ShapedPiece)
	self.piece_by_key[piece_key] = piece
	return piece.shaped_text
end

-- Returns the glyphs, and the index of the code point that their cluster offsets are relative to.
function Paragraph:get_piece_glyphs(item, first_index, last_index, is_right_to_left)
	--: is(first_index, Number); is(last_index, Number); is(is_right_to_left, Boolean)
	--: is(item, ShapingItem)
	--: returns(List(PositionedGlyph), Number)
	if not self:can_reuse_glyphs(item, first_index, last_index, is_right_to_left) then return self:shape_piece(item, first_index, last_index, is_right_to_left).glyphs, first_index end
	local item_glyphs = item.shaped_text.glyphs
	if first_index == item.first_code_point_index and last_index == item.last_code_point_index then return item_glyphs, first_index end
	local first_offset, last_offset = first_index - item.first_code_point_index, last_index - item.first_code_point_index
	local glyphs = {}
	--: is(glyphs, List(PositionedGlyph))
	local glyph_index = find_first_index(item_glyphs, function(glyph)
		if is_right_to_left then return glyph.cluster_offset <= last_offset end
		return glyph.cluster_offset >= first_offset
	end)
	local glyph = item_glyphs[glyph_index]
	while glyph and glyph.cluster_offset >= first_offset and glyph.cluster_offset <= last_offset do
		glyphs[#glyphs + 1] = glyph
		glyph_index = glyph_index + 1
		glyph = item_glyphs[glyph_index]
	end
	return glyphs, item.first_code_point_index
end

function Paragraph:get_piece_width(item, first_index, last_index)
	--: is(first_index, Number); is(last_index, Number)
	--: is(item, ShapingItem)
	--: returns(Number)
	if not self:can_reuse_glyphs(item, first_index, last_index, item.is_right_to_left) then return self:shape_piece(item, first_index, last_index, item.is_right_to_left).width end
	local width, cluster_advances = 0, self.cluster_advances
	for index = first_index, last_index do width = width + (cluster_advances[index] or 0) end
	return width
end

-- Spaces and the break at the end of the line don't count.
function Paragraph:get_line_width(first_index, last_index)
	--: is(first_index, Number); is(last_index, Number)
	--: returns(Number)
	local break_classes = self.break_classes
	while last_index >= first_index and is_space_or_hard_break(break_classes[last_index]) do last_index = last_index - 1 end
	local width = 0
	local item = self.item_by_index[first_index]
	while item and first_index <= last_index do
		width = item.is_tab and self:get_x_after_tab(width) or width + self:get_piece_width(item, first_index, min(last_index, item.last_code_point_index))
		first_index = item.last_code_point_index + 1
		item = self.item_by_index[first_index]
	end
	return width
end

-- Returns the last code point of a line that has to end within a word. The line contains one grapheme at least.
function Paragraph:find_break_in_word(first_index, overflow_index)
	--: is(first_index, Number); is(overflow_index, Number)
	--: returns(Number)
	local grapheme_ends, last_index = self.grapheme_ends, overflow_index - 1
	while last_index >= first_index and not grapheme_ends[last_index] do last_index = last_index - 1 end
	if last_index >= first_index then return last_index end
	last_index = overflow_index
	while last_index < self.code_point_count and not grapheme_ends[last_index] do last_index = last_index + 1 end
	return last_index
end

-- Returns the last code point of the line. It ends at the last opportunity where it fits, and spaces at its end may exceed the width. A
-- word that is wider than the line is split between graphemes, and a cluster that is wider has its own line.
function Paragraph:find_line_end(first_index, max_width)
	--: is(first_index, Number); is(max_width, Number)
	--: returns(Number)
	local code_point_count, cluster_advances, line_breaks, break_classes, code_points = self.code_point_count, self.cluster_advances, self.line_breaks, self.break_classes, self.code_points
	local width, last_index = 0, code_point_count
	-- The last opportunity to break, or 0.
	local break_index = 0
	for index = first_index, code_point_count do
		if is_hard_break(break_classes[index]) then break end
		if code_points[index] == TAB_CODE_POINT then width = self:get_x_after_tab(width) else width = width + (cluster_advances[index] or 0) end
		if index > first_index and width > max_width + ROUNDING_TOLERANCE and not is_space_or_hard_break(break_classes[index]) then
			last_index = break_index > 0 and break_index or self:find_break_in_word(first_index, index)
			break
		end
		if line_breaks[index] == BREAK_OPPORTUNITY then break_index = index end
	end
	-- A part that is shaped by itself can be wider than estimated.
	while max_width < huge and self:get_line_width(first_index, last_index) > max_width + ROUNDING_TOLERANCE do
		local previous_break = last_index - 1
		while previous_break >= first_index and line_breaks[previous_break] ~= BREAK_OPPORTUNITY do previous_break = previous_break - 1 end
		if previous_break < first_index then
			-- A letter can be wider if nothing follows it: "V" is closer to an "A" after it.
			local last_visible_index = last_index
			while is_space_or_hard_break(break_classes[last_visible_index]) do last_visible_index = last_visible_index - 1 end
			previous_break = self:find_break_in_word(first_index, last_visible_index)
			if previous_break >= last_visible_index then break end
		end
		last_index = previous_break
	end
	return last_index
end

-- The runs are in visual order. The offsets in the paragraph end after the line break, and content_end_in_paragraph before it. The position
-- in the text is set by TextLayout:assemble.
function Paragraph:create_line(first_index, last_index)
	--: is(first_index, Number); is(last_index, Number)
	--: returns(Line)
	local style, break_classes = self.style, self.break_classes
	local size = style.size
	local last_drawn_index = last_index
	while last_drawn_index >= first_index and is_hard_break(break_classes[last_drawn_index]) do last_drawn_index = last_drawn_index - 1 end
	local ascent, descent, line_gap = 0, 0, 0
	local item, index = self.item_by_index[first_index], first_index
	if last_drawn_index < first_index then ascent, descent, line_gap = get_face_metrics(style.fonts.primary, size) end
	while item and index <= last_drawn_index do
		local face_ascent, face_descent, face_line_gap = get_face_metrics(item.face, size)
		ascent, descent, line_gap = max(ascent, face_ascent), max(descent, face_descent), max(line_gap, face_line_gap)
		index = item.last_code_point_index + 1
		item = self.item_by_index[index]
	end
	-- The width of a tab depends on the text before it, in logical order.
	local tab_width_by_item, x_before = {}, 0
	--: is(tab_width_by_item, Map(ShapingItem, Number))
	item, index = self.item_by_index[first_index], first_index
	while self.has_tabs and item and index <= last_drawn_index do
		local x_after = item.is_tab and self:get_x_after_tab(x_before) or x_before + self:get_piece_width(item, index, min(last_drawn_index, item.last_code_point_index))
		if item.is_tab then tab_width_by_item[item] = x_after - x_before end
		x_before, index = x_after, item.last_code_point_index + 1
		item = self.item_by_index[index]
	end
	local glyph_runs, pen_x = {}, 0
	--: is(glyph_runs, List(GlyphRun))
	for _, visual_run in ipairs(last_drawn_index >= first_index and bidi.list_visual_runs_of_line(self.bidi_levels, first_index, last_drawn_index) or {}) do
		local is_right_to_left = visual_run.embedding_level % 2 == 1
		local pieces = {}
		local piece_first_index = visual_run.first_code_point_index
		item = self.item_by_index[piece_first_index]
		while item and piece_first_index <= visual_run.last_code_point_index do
			local piece_last_index = min(visual_run.last_code_point_index, item.last_code_point_index)
			table.insert(pieces, is_right_to_left and 1 or #pieces + 1, { item = item, first_index = piece_first_index, last_index = piece_last_index })
			piece_first_index = piece_last_index + 1
			item = self.item_by_index[piece_first_index]
		end
		for _, piece in ipairs(pieces) do
			local tab_width, glyphs, base_index = tab_width_by_item[piece.item], nil, piece.first_index
			--: is(glyphs, Optional(List(PositionedGlyph)))
			if tab_width then glyphs = { { glyph_id = piece.item.face.harfbuzz_font:find_glyph(32) or 0, cluster_offset = 0, advance = tab_width, drawing_offset = nil } }
			else glyphs, base_index = self:get_piece_glyphs(piece.item, piece.first_index, piece.last_index, is_right_to_left) end
			glyph_runs[#glyph_runs + 1] = { face = piece.item.face, glyphs = glyphs, is_right_to_left = is_right_to_left, x = pen_x, first_code_point_offset = piece.first_index - first_index,
				last_code_point_offset = piece.last_index - first_index, cluster_base_offset = base_index - first_index }
			for _, glyph in ipairs(glyphs) do pen_x = pen_x + glyph.advance end
		end
	end
	return { paragraph = self, code_points = self.code_points, fonts = style.fonts, language = style.language, first_code_point_index = first_index, last_code_point_index = last_index, start_in_paragraph = self:get_byte_offset(first_index), end_in_paragraph = self:get_byte_offset(last_index + 1),
		content_end_in_paragraph = self:get_byte_offset(last_drawn_index + 1), width = self:get_line_width(first_index, last_index), ascent = ascent, descent = descent,
		height = ascent + descent + line_gap, glyph_runs = glyph_runs, line_graphemes = nil, ink_box = nil, indentation_width = 0, index = 0, start_byte = 0, end_byte = 0,
		content_end_byte = 0, top_in_paragraph = 0, top = 0, baseline = 0, x = 0 }
end

-- Returns the clusters of a run from left to right.
local function list_clusters(run)
	--: is(run, GlyphRun)
	--: returns(List(GlyphCluster))
	local glyph_clusters, cluster, pen_x = {}, nil, run.x
	--: GlyphCluster = { first_code_point_offset = Number, last_code_point_offset = Number, left = Number, right = Number }
	--: is(glyph_clusters, List(GlyphCluster))
	for _, glyph in ipairs(run.glyphs) do
		local code_point_offset = run.cluster_base_offset + glyph.cluster_offset
		if not cluster or cluster.first_code_point_offset ~= code_point_offset then
			-- A cluster ends before the next one in logical order, which is to the right in left-to-right text, and to the left otherwise.
			local last_offset = cluster and run.is_right_to_left and cluster.first_code_point_offset - 1 or run.last_code_point_offset
			if cluster and not run.is_right_to_left then cluster.last_code_point_offset = code_point_offset - 1 end
			local cluster_index = #glyph_clusters + 1
			glyph_clusters[cluster_index] = { first_code_point_offset = code_point_offset, last_code_point_offset = last_offset, left = pen_x, right = pen_x }
			cluster = glyph_clusters[cluster_index]
		end
		pen_x = pen_x + glyph.advance
		cluster.right = pen_x
	end
	return glyph_clusters
end

-- They are computed when they are first needed, because most lines are only drawn.
local function get_line_graphemes(line)
	--: is(line, Line)
	--: returns(LineGraphemes)
	local cached_graphemes = line.line_graphemes
	if cached_graphemes then return cached_graphemes end
	local paragraph, first_index = line.paragraph, line.first_code_point_index
	local grapheme_list, grapheme_by_start, grapheme_by_end = {}, {}, {}
	--: is(grapheme_list, List(Grapheme))
	--: is(grapheme_by_start, Map(Number, Grapheme))
	--: is(grapheme_by_end, Map(Number, Grapheme))
	for _, run in ipairs(line.glyph_runs) do
		for _, cluster in ipairs(list_clusters(run)) do
			-- The graphemes of a ligature divide its width equally.
			local grapheme_ranges, first_offset = {}, cluster.first_code_point_offset
			for offset = cluster.first_code_point_offset, cluster.last_code_point_offset do
				if offset == cluster.last_code_point_offset or paragraph.grapheme_ends[first_index + offset] then
					table.insert(grapheme_ranges, run.is_right_to_left and 1 or #grapheme_ranges + 1, { first_offset = first_offset, last_offset = offset })
					first_offset = offset + 1
				end
			end
			local grapheme_width = (cluster.right - cluster.left) / #grapheme_ranges
			for part_index, grapheme_range in ipairs(grapheme_ranges) do
				local left, right = cluster.left + (part_index - 1) * grapheme_width, cluster.left + part_index * grapheme_width
				if run.is_right_to_left then left, right = cluster.right - (#grapheme_ranges - part_index + 1) * grapheme_width, cluster.right - (#grapheme_ranges - part_index) * grapheme_width end
				local grapheme = { index = #grapheme_list + 1, start_byte = paragraph:get_byte_offset(first_index + grapheme_range.first_offset) - line.start_in_paragraph,
					end_byte = paragraph:get_byte_offset(first_index + grapheme_range.last_offset + 1) - line.start_in_paragraph, left = left, right = right, is_right_to_left = run.is_right_to_left }
				--: is(grapheme, Grapheme)
				grapheme_list[#grapheme_list + 1], grapheme_by_start[grapheme.start_byte], grapheme_by_end[grapheme.end_byte] = grapheme, grapheme, grapheme
			end
		end
	end
	local line_graphemes = { graphemes = grapheme_list, grapheme_by_start = grapheme_by_start, grapheme_by_end = grapheme_by_end }
	--: is(line_graphemes, LineGraphemes)
	line.line_graphemes = line_graphemes
	return line_graphemes
end

-- Returns the line of edited_from with the same content, moved to this paragraph, or nil.
function Paragraph:take_reusable_line(first_index, last_index, width)
	--: is(first_index, Number); is(last_index, Number); is(width, Number)
	--: returns(Optional(Line))
	local edited_from = self.edited_from
	local old_lines = edited_from and edited_from.paragraph.line_by_start_byte
	if not edited_from or not old_lines or edited_from.paragraph.laid_out_width ~= width or edited_from.paragraph.is_right_to_left ~= self.is_right_to_left or edited_from.paragraph.indentation_width ~= self.indentation_width then return nil end
	local start_byte, end_byte = self:get_byte_offset(first_index), self:get_byte_offset(last_index + 1)
	local origin_offset = self:get_offset_in_origin(edited_from, start_byte, end_byte)
	if not origin_offset then return nil end
	local item = self.item_by_index[first_index]
	while item and item.first_code_point_index <= last_index do
		if not item.is_reused then return nil end
		item = self.item_by_index[item.last_code_point_index + 1]
	end
	local line = old_lines[start_byte + origin_offset]
	if not line or line.end_in_paragraph ~= end_byte + origin_offset or line.last_code_point_index - line.first_code_point_index ~= last_index - first_index then return nil end
	old_lines[start_byte + origin_offset] = nil
	line.paragraph, line.code_points, line.fonts, line.language, line.first_code_point_index, line.last_code_point_index = self, self.code_points, self.style.fonts, self.style.language, first_index, last_index
	line.start_in_paragraph, line.end_in_paragraph, line.content_end_in_paragraph = start_byte, end_byte, line.content_end_in_paragraph - origin_offset
	return line
end

-- A wrapped line is indented like its paragraph, but by half of the width at most.
function Paragraph:get_line_indentation(first_index, width)
	--: is(first_index, Number)
	--: is(width, Number)
	--: returns(Number)
	if first_index == 1 and not self.is_continued then return 0 end
	return min(self.indentation_width, width / 2)
end

-- Returns whether the text breaks into the same lines at this width. Most texts are short, and are laid out without a width before they get
-- one.
function Paragraph:has_same_breaks(lines, width)
	--: is(lines, List(Line))
	--: is(width, Number)
	--: returns(Boolean)
	for _, line in ipairs(lines) do
		if self:find_line_end(line.first_code_point_index, width - self:get_line_indentation(line.first_code_point_index, width)) ~= line.last_code_point_index then return false end
	end
	-- Without a width, lines aren't indented.
	for _, line in ipairs(lines) do line.indentation_width = self:get_line_indentation(line.first_code_point_index, width) end
	return true
end

-- Returns the lines for this width. They are kept until the text breaks elsewhere.
function Paragraph:lay_out(width)
	--: is(width, Number)
	--: returns(List(Line))
	local cached_lines = self.lines
	if cached_lines and (self.laid_out_width == width or self:has_same_breaks(cached_lines, width)) then
		self.laid_out_width = width
		return cached_lines
	end
	local lines, line_by_start_byte, top, first_index = {}, {}, 0, 1
	--: is(lines, List(Line))
	--: is(line_by_start_byte, Map(Number, Line))
	repeat
		local indentation_width = self:get_line_indentation(first_index, width)
		local last_index = self:find_line_end(first_index, width - indentation_width)
		local line = self:take_reusable_line(first_index, last_index, width) or self:create_line(first_index, last_index)
		line.top_in_paragraph, line.indentation_width = top, indentation_width
		top = top + line.height
		lines[#lines + 1], line_by_start_byte[line.start_in_paragraph] = line, line
		first_index = last_index + 1
	until first_index > self.code_point_count
	self.lines, self.laid_out_width, self.height, self.line_by_start_byte = lines, width, top, line_by_start_byte
	self.edited_from = nil
	return lines
end

-- Without the spaces at the end.
function Paragraph:get_max_content_width()
	--: returns(Number)
	local width = self.cached_max_content_width or self:get_line_width(1, self.code_point_count)
	self.cached_max_content_width = width
	return width
end

-- Returns the width of the widest part between two break opportunities.
function Paragraph:get_min_content_width()
	--: returns(Number)
	local widest = self.cached_min_content_width
	if not widest then
		widest = 0
		local width = 0
		for index = 1, self.code_point_count do
			if not is_space_or_hard_break(self.break_classes[index]) then
				if self.code_points[index] == TAB_CODE_POINT then width = self:get_x_after_tab(width) else width = width + (self.cluster_advances[index] or 0) end
				widest = max(widest, width)
			end
			if self.line_breaks[index] ~= line_breaking.PROHIBITED_BREAK then width = 0 end
		end
		self.cached_min_content_width = widest
	end
	return widest
end

-- UAX #29. is_word: Whether a code point in it is a letter or number (segmentation.is_letter_or_number).
function Paragraph:list_word_segments()
	--: returns(List(WordSegment))
	if self.word_segments then return self.word_segments end
	local word_ends = segmentation.find_word_boundaries(self.code_points)
	local word_segments, first_index, is_word = {}, 1, false
	--: is(word_segments, List(WordSegment))
	for index, code_point in ipairs(self.code_points) do
		is_word = is_word or segmentation.is_letter_or_number(code_point)
		if word_ends[index] then
			word_segments[#word_segments + 1] = { first_code_point_index = first_index, last_code_point_index = index, is_word = is_word }
			first_index, is_word = index + 1, false
		end
	end
	self.word_segments = word_segments
	return word_segments
end

local TextLayout = {}
TextLayout.__index = TextLayout

local IS_ALIGNMENT = { left = true, right = true, center = true, start = true, ["end"] = true }

-- Layout ----------------------------------------------------------------------

-- Lays out a text, without a maximum width until set_width is called.
--
-- style:
--   size: Pixels per em.
--   alignment: Where lines are in the box of set_width: "left", "right", "center", "start" (the default) or "end". The start is the left of
--     a left-to-right paragraph and the right of a right-to-left one. As in CSS (Text 3, 6.1), a line that is wider than the box always
--     begins at the start.
--   tab_spaces: How many spaces apart the tab stops are. The default is 8.
--   should_indent_wrapped_lines: Indents them like the first line of their paragraph, if that begins at the edge that the text is aligned
--   to.
--   direction: "ltr" or "rtl". By default, that of each paragraph follows from its text.
--   language: A BCP 47 tag for shaping, or nil.
--
-- emphasis: The bytes that are bold or italic, in order. replace_text_range removes it from the paragraphs that it changes.
function layout.create_layout(text, style, emphasis)
	--: is(emphasis, Optional(List(Emphasis)))
	--: is(text, String)
	--: TextStyle = { fonts = LayoutFonts, size = Number, alignment = Optional(String), direction = Optional(BaseDirection), language = Optional(String), tab_spaces = Optional(Number), should_indent_wrapped_lines = Optional(Boolean) }
	--: is(style, TextStyle)
	--: returns(TextLayout)
	local text_layout = layout.create_partial_layout(style)
	local paragraph_start, next_emphasis_index = 0, 1
	for paragraph_index, paragraph_text in ipairs(split_into_paragraphs(text, true)) do
		local paragraph_emphasis = nil --: is(paragraph_emphasis, Optional(List(Emphasis)))
		while emphasis do
			local emphasis_range = emphasis[next_emphasis_index]
			if not emphasis_range or emphasis_range.start_byte >= paragraph_start + #paragraph_text then break end
			local ranges = paragraph_emphasis or {} --: is(ranges, List(Emphasis))
			paragraph_emphasis = ranges
			ranges[#ranges + 1] = { start_byte = max(0, emphasis_range.start_byte - paragraph_start), end_byte = min(#paragraph_text, emphasis_range.end_byte - paragraph_start), font_style = emphasis_range.font_style }
			-- If it continues in the next paragraph, it is needed there too.
			if emphasis_range.end_byte > paragraph_start + #paragraph_text then break end
			next_emphasis_index = next_emphasis_index + 1
		end
		text_layout.paragraphs[paragraph_index] = create_paragraph(paragraph_text, text_layout.style, nil, nil, paragraph_emphasis)
		paragraph_start = paragraph_start + #paragraph_text
	end
	text_layout.text = text
	text_layout:assemble()
	return text_layout
end

-- Creates an empty layout for a part of a longer text (text.virtualized_layout). The caller sets `paragraphs` with layout.create_paragraph,
-- and start_byte and start_y to the position of the first one, and then calls assemble. All positions are those in the longer text.
-- replace_text_range can't be used, because this layout doesn't have the text.
function layout.create_partial_layout(style)
	--: is(style, TextStyle)
	--: returns(TextLayout)
	local alignment = style.alignment or "start"
	if not IS_ALIGNMENT[alignment] then error("text can't be aligned at " .. alignment, 2) end
	local paragraph_style = { fonts = style.fonts, size = style.size, direction = style.direction, language = style.language, tab_spaces = style.tab_spaces,
		should_indent_wrapped_lines = style.should_indent_wrapped_lines == true and alignment ~= "center", tab_stops = nil }
	--: is(paragraph_style, ParagraphStyle)
	local paragraphs, lines = {}, {}
	--: is(paragraphs, List(Paragraph))
	--: is(lines, List(Line))
	return setmetatable({
		text = "", fonts = style.fonts, size = style.size, alignment = alignment, style = paragraph_style, start_byte = 0, start_y = 0, end_byte = 0,
		paragraphs = paragraphs, lines = lines, max_width = huge, box_width = nil, width = 0, height = 0, cached_ink_box = nil, cached_max_content_width = nil, cached_min_content_width = nil,
	}, TextLayout)
end

layout.create_paragraph = create_paragraph
layout.find_paragraph_end = find_paragraph_end

-- Breaks lines at this width, or only where they have to break if it is nil. box_width: The width that lines are aligned in, if it is
-- another one. Without both, this is the width of the widest line. To make a box as narrow as the lines, call this again with layout.width
-- as box_width; lines aren't broken again then.
function TextLayout:set_width(max_width, box_width)
	--: is(max_width, Optional(Number))
	--: is(box_width, Optional(Number))
	--: returns(TextLayout)
	local new_max_width = max_width or huge
	if new_max_width ~= self.max_width then
		self.max_width, self.box_width = new_max_width, box_width
		self:assemble()
	elseif box_width ~= self.box_width then
		self.box_width, self.cached_ink_box = box_width, nil
		self:align_lines()
	end
	return self
end

-- Lays out the paragraphs, and sets the positions of the paragraphs and lines in the text and in `paragraphs` and `lines`.
function TextLayout:assemble()
	--: returns()
	local lines = {}
	--: is(lines, List(Line))
	local start_byte, top, widest_line_width = self.start_byte, self.start_y, 0
	for i, paragraph in ipairs(self.paragraphs) do
		start_byte, top = start_byte + paragraph.hidden_byte_count, top + paragraph.rows_above_height
		paragraph.index, paragraph.start_byte, paragraph.top = i, start_byte, top
		for _, line in ipairs(paragraph:lay_out(self.max_width)) do
			line.start_byte, line.end_byte, line.content_end_byte = start_byte + line.start_in_paragraph, start_byte + line.end_in_paragraph, start_byte + line.content_end_in_paragraph
			line.top = top + line.top_in_paragraph
			line.baseline = line.top + line.ascent
			widest_line_width = max(widest_line_width, line.width)
			lines[#lines + 1] = line
			line.index = #lines
		end
		start_byte, top = start_byte + #paragraph.text, top + paragraph.height
	end
	self.lines, self.width, self.height, self.end_byte = lines, widest_line_width, top - self.start_y, start_byte
	self.cached_ink_box, self.cached_max_content_width, self.cached_min_content_width = nil, nil, nil
	self:align_lines()
end

function TextLayout:align_lines()
	--: returns()
	local box_width, alignment = self.box_width or self.max_width < huge and self.max_width or self.width, self.alignment
	for _, line in ipairs(self.lines) do
		local is_right_to_left, free_width = line.paragraph.is_right_to_left, box_width - line.width
		if alignment == "center" and free_width > 0 then
			line.x = free_width / 2
		elseif alignment == "right" and free_width > 0 or alignment == "end" and not is_right_to_left and free_width > 0
			or is_right_to_left and (alignment == "start" or free_width < 0) then
			line.x = is_right_to_left and free_width - line.indentation_width or free_width
		else
			line.x = is_right_to_left and 0 or line.indentation_width
		end
	end
end

-- At the end of the text, returns the last paragraph.
function TextLayout:get_paragraph_at(byte_offset)
	--: is(byte_offset, Number)
	--: returns(Paragraph)
	return get_last_before(self.paragraphs, function(paragraph)
		--: is(paragraph, Paragraph)
		return paragraph.start_byte > byte_offset
	end)
end

-- Replaces the bytes from start_byte to before end_byte. Only lays out the paragraphs that change.
function TextLayout:replace_text_range(start_byte, end_byte, inserted_text)
	--: is(start_byte, Number); is(end_byte, Number)
	--: is(inserted_text, String)
	--: returns(TextLayout)
	local paragraphs, old_text = self.paragraphs, self.text
	local first_paragraph, last_paragraph = self:get_paragraph_at(start_byte), self:get_paragraph_at(end_byte)
	-- A break that is inserted at the start of a paragraph can become part of the one before it (CR and then LF).
	if start_byte == first_paragraph.start_byte then first_paragraph = paragraphs[first_paragraph.index - 1] or first_paragraph end
	local changed_text = old_text:sub(first_paragraph.start_byte + 1, start_byte) .. inserted_text .. old_text:sub(end_byte + 1, last_paragraph.start_byte + #last_paragraph.text)
	local paragraph_texts = split_into_paragraphs(changed_text, last_paragraph.index == #paragraphs)
	if #paragraph_texts == 0 then paragraph_texts = { "" } end
	local new_paragraphs, replaced_paragraph_by_text, paragraphs_after = {}, {}, {}
	--: is(new_paragraphs, List(Paragraph))
	--: is(replaced_paragraph_by_text, Map(String, Paragraph))
	--: is(paragraphs_after, List(Paragraph))
	for i, paragraph in ipairs(paragraphs) do
		if i < first_paragraph.index then
			new_paragraphs[#new_paragraphs + 1] = paragraph
		elseif i > last_paragraph.index then
			paragraphs_after[#paragraphs_after + 1] = paragraph
		else
			replaced_paragraph_by_text[paragraph.text] = replaced_paragraph_by_text[paragraph.text] or paragraph
		end
	end
	-- For each new paragraph, the old one with the same text. nil if there is none.
	local reused_paragraph_by_index, is_paragraph_reused = {}, {}
	--: is(reused_paragraph_by_index, Map(Number, Paragraph))
	--: is(is_paragraph_reused, Map(Paragraph, Boolean))
	for text_index, paragraph_text in ipairs(paragraph_texts) do
		local paragraph = replaced_paragraph_by_text[paragraph_text]
		if paragraph then reused_paragraph_by_index[text_index], is_paragraph_reused[paragraph], replaced_paragraph_by_text[paragraph_text] = paragraph, true, nil end
	end
	for text_index, paragraph_text in ipairs(paragraph_texts) do
		local paragraph = reused_paragraph_by_index[text_index]
		if not paragraph then
			-- Reuses what it can of the old paragraph at the same end of the changed range, unless another one does.
			local similar_paragraph = text_index == #paragraph_texts and last_paragraph or first_paragraph
			paragraph = create_paragraph(paragraph_text, self.style, not is_paragraph_reused[similar_paragraph] and similar_paragraph or nil, nil, nil)
			is_paragraph_reused[similar_paragraph] = true
		end
		new_paragraphs[#new_paragraphs + 1] = paragraph
	end
	for _, paragraph in ipairs(paragraphs_after) do new_paragraphs[#new_paragraphs + 1] = paragraph end
	self.text, self.paragraphs = old_text:sub(1, start_byte) .. inserted_text .. old_text:sub(end_byte + 1), new_paragraphs
	self:assemble()
	return self
end

-- Returns the width of the widest line if lines only break where they have to.
function TextLayout:get_max_content_width()
	--: returns(Number)
	local width = self.cached_max_content_width
	if not width then
		width = 0
		for _, paragraph in ipairs(self.paragraphs) do width = max(width, paragraph:get_max_content_width()) end
		self.cached_max_content_width = width
	end
	return width
end

-- Returns the smallest width at which no word has to be split.
function TextLayout:get_min_content_width()
	--: returns(Number)
	local width = self.cached_min_content_width
	if not width then
		width = 0
		for _, paragraph in ipairs(self.paragraphs) do width = max(width, paragraph:get_min_content_width()) end
		self.cached_min_content_width = width
	end
	return width
end

-- Returns the direction of the paragraph that contains the line: "rtl" or "ltr".
function TextLayout:get_line_direction(line)
	--: is(line, Line)
	--: returns(BaseDirection)
	return line.paragraph.is_right_to_left and "rtl" or "ltr"
end

-- Returns the ascent, the descent (positive) and the height of an empty line. size: Pixels per em.
function layout.get_line_metrics(fonts, size)
	--: is(size, Number)
	--: is(fonts, LayoutFonts)
	--: returns(Number, Number, Number)
	local ascent, descent, line_gap = get_face_metrics(fonts.primary, size)
	return ascent, descent, ascent + descent + line_gap
end

-- Lines and positions ---------------------------------------------------------

-- Above the first line and below the last one, returns that line.
function TextLayout:get_line_at_y(y)
	--: is(y, Number)
	--: returns(Line)
	return get_last_before(self.lines, function(line)
		--: is(line, Line)
		return line.top > y
	end)
end

-- Returns the line that displays the caret at this position.
function TextLayout:get_line_at(byte_offset, affinity)
	--: is(byte_offset, Number); is(affinity, Optional(String))
	--: returns(Line)
	local line = get_last_before(self.lines, function(other_line)
		--: is(other_line, Line)
		return other_line.start_byte > byte_offset
	end)
	local previous = self.lines[line.index - 1]
	if affinity == "up" and byte_offset == line.start_byte and previous and (previous.paragraph == line.paragraph or line.paragraph.is_continued) then return previous end
	return line
end

local function get_leading_x(grapheme)
	--: is(grapheme, Grapheme)
	--: returns(Number)
	return grapheme.is_right_to_left and grapheme.right or grapheme.left
end
local function get_trailing_x(grapheme)
	--: is(grapheme, Grapheme)
	--: returns(Number)
	return grapheme.is_right_to_left and grapheme.left or grapheme.right
end

-- Returns the x coordinate of the caret relative to the line.
local function get_caret_x(line, offset_in_line, affinity)
	--: is(line, Line)
	--: returns(Number)
	local line_graphemes = get_line_graphemes(line)
	local next_grapheme, previous_grapheme = line_graphemes.grapheme_by_start[offset_in_line], line_graphemes.grapheme_by_end[offset_in_line]
	if previous_grapheme and (affinity == "up" or not next_grapheme) then return get_trailing_x(previous_grapheme) end
	if next_grapheme then return get_leading_x(next_grapheme) end
	return line.paragraph.is_right_to_left and line.width or 0
end

-- Returns the position, and the affinity with which the caret is on this line: the given one if the line contains the grapheme that it
-- refers to, or else the other one.
local function resolve_affinity(line, byte_offset, affinity)
	--: is(line, Line)
	--: is(byte_offset, Number)
	--: is(affinity, String)
	--: returns(Number, String)
	local line_graphemes, offset_in_line = get_line_graphemes(line), byte_offset - line.start_byte
	local next_grapheme, previous_grapheme = line_graphemes.grapheme_by_start[offset_in_line], line_graphemes.grapheme_by_end[offset_in_line]
	if affinity == "up" and not previous_grapheme and next_grapheme then return byte_offset, "down" end
	if affinity ~= "up" and not next_grapheme and previous_grapheme and offset_in_line ~= 0 then return byte_offset, "up" end
	return byte_offset, affinity
end

-- Returns x, y, width (default 1) and height, which is that of the line.
function TextLayout:get_caret_rectangle(byte_offset, affinity, width)
	--: is(byte_offset, Number)
	--: is(affinity, Optional(String))
	--: is(width, Optional(Number))
	--: returns(Number, Number, Number, Number)
	local line = self:get_line_at(byte_offset, affinity)
	return line.x + get_caret_x(line, byte_offset - line.start_byte, affinity), line.top, width or 1, line.height
end

-- line_offset: 1 for the next line, and negative for lines above. Returns nil if there is no such line.
function TextLayout:get_line_relative_to(byte_offset, affinity, line_offset)
	--: is(byte_offset, Number)
	--: is(affinity, String)
	--: is(line_offset, Number)
	--: returns(Optional(Line))
	return self.lines[self:get_line_at(byte_offset, affinity).index + line_offset]
end

-- Returns the nearest caret position and its affinity.
function TextLayout:find_caret_position(x, y)
	--: is(x, Number); is(y, Number)
	--: returns(Number, String)
	return self:find_caret_position_in_line(self:get_line_at_y(y), x)
end

-- Returns the nearest caret position on this line and its affinity.
function TextLayout:find_caret_position_in_line(line, x)
	--: is(line, Line)
	--: is(x, Number)
	--: returns(Number, String)
	local graphemes = get_line_graphemes(line).graphemes
	if #graphemes == 0 then return line.start_byte, "down" end
	local x_in_line = x - line.x
	local grapheme = get_last_before(graphemes, function(other_grapheme) return other_grapheme.left > x_in_line end)
	if (x_in_line >= (grapheme.left + grapheme.right) / 2) ~= grapheme.is_right_to_left then return resolve_affinity(line, line.start_byte + grapheme.end_byte, "up") end
	return resolve_affinity(line, line.start_byte + grapheme.start_byte, "down")
end

--: LineRectangle = { x = Number, y = Number, width = Number, height = Number, line_index = Number }

-- x: Where the rectangle begins.
local function add_rectangle(rectangles, line, x, width)
	--: is(rectangles, List(LineRectangle))
	--: is(line, Line)
	--: returns()
	rectangles[#rectangles + 1] = { x = x, y = line.top, width = width, height = line.height, line_index = line.index }
end

-- Returns the rectangles that cover the text between two positions, one for adjacent graphemes on a line. A selected line break is as wide
-- as a space.
-- first_line_index, last_line_index: Limit the result to these lines.
function TextLayout:list_selection_rectangles(start_byte, end_byte, first_line_index, last_line_index)
	--: is(start_byte, Number); is(end_byte, Number)
	--: is(first_line_index, Optional(Number))
	--: is(last_line_index, Optional(Number))
	--: returns(List(LineRectangle))
	if start_byte > end_byte then start_byte, end_byte = end_byte, start_byte end
	local rectangles = {}
	--: is(rectangles, List(LineRectangle))
	if start_byte == end_byte then return rectangles end
	local last_index = last_line_index or huge
	local line = self.lines[max(first_line_index or 1, self:get_line_at(start_byte, "down").index)]
	while line and line.index <= last_index and line.start_byte < end_byte do
		local graphemes = get_line_graphemes(line).graphemes
		local start_in_line, end_in_line = start_byte - line.start_byte, end_byte - line.start_byte
		local left, right = huge, -huge
		for _, grapheme in ipairs(graphemes) do
			if grapheme.start_byte >= start_in_line and grapheme.end_byte <= end_in_line then
				if math.abs(grapheme.left - right) >= ROUNDING_TOLERANCE then
					if left <= right then add_rectangle(rectangles, line, line.x + left, right - left) end
					left = grapheme.left
				end
				right = grapheme.right
			end
		end
		if left <= right then add_rectangle(rectangles, line, line.x + left, right - left) end
		if line.content_end_byte < line.end_byte and start_byte <= line.content_end_byte and end_byte > line.content_end_byte then
			local break_width, first_grapheme = self.size / 3, graphemes[1]
			add_rectangle(rectangles, line, line.paragraph.is_right_to_left and line.x + (first_grapheme and first_grapheme.left or 0) - break_width or line.x + line.width, break_width)
		end
		line = self.lines[line.index + 1]
	end
	return rectangles
end

-- Movement --------------------------------------------------------------------

-- Returns the next caret position in logical order. direction: 1, or -1 for the previous one.
function TextLayout:find_next_grapheme_offset(byte_offset, direction)
	--: is(direction, Number)
	--: is(byte_offset, Number)
	--: returns(Number)
	if direction > 0 and byte_offset >= self.end_byte then return self.end_byte end
	if direction < 0 and byte_offset <= 0 then return 0 end
	local paragraph = self:get_paragraph_at(direction < 0 and byte_offset - 1 or byte_offset)
	local grapheme_ends, index = paragraph.grapheme_ends, paragraph:get_code_point_index(byte_offset - paragraph.start_byte)
	if direction > 0 then
		repeat index = index + 1 until index > paragraph.code_point_count or grapheme_ends[index - 1]
	else
		index = max(index - 1, 1)
		while index > 1 and not grapheme_ends[index - 1] do index = index - 1 end
	end
	return paragraph.start_byte + paragraph:get_byte_offset(index)
end

-- Returns the position and affinity at the logical end of the line.
local function get_line_end(line)
	--: is(line, Line)
	return line.content_end_byte, line.content_end_byte == line.end_byte and "up" or "down"
end

-- Returns the position and affinity of the next caret position on the screen to the left (direction -1) or right (1). From the end of a
-- line, it goes to the next or previous line, depending on the direction of the paragraph.
function TextLayout:find_visually_adjacent_position(byte_offset, affinity, direction)
	--: is(direction, Number)
	--: is(byte_offset, Number)
	--: is(affinity, String)
	--: returns(Number, String)
	local line = self:get_line_at(byte_offset, affinity)
	local line_graphemes, offset_in_line = get_line_graphemes(line), byte_offset - line.start_byte
	local next_grapheme, previous_grapheme = line_graphemes.grapheme_by_start[offset_in_line], line_graphemes.grapheme_by_end[offset_in_line]
	-- How many graphemes are to the left of the caret.
	local grapheme_count_to_left = line.paragraph.is_right_to_left and #line_graphemes.graphemes or 0
	if previous_grapheme and (affinity == "up" or not next_grapheme) then
		grapheme_count_to_left = previous_grapheme.is_right_to_left and previous_grapheme.index - 1 or previous_grapheme.index
	elseif next_grapheme then
		grapheme_count_to_left = next_grapheme.is_right_to_left and next_grapheme.index or next_grapheme.index - 1
	end
	local grapheme = line_graphemes.graphemes[direction > 0 and grapheme_count_to_left + 1 or grapheme_count_to_left]
	if grapheme then
		if (direction > 0) ~= grapheme.is_right_to_left then return resolve_affinity(line, line.start_byte + grapheme.end_byte, "up") end
		return resolve_affinity(line, line.start_byte + grapheme.start_byte, "down")
	end
	if (direction > 0) ~= line.paragraph.is_right_to_left then
		local next_line = self.lines[line.index + 1]
		if next_line then return next_line.start_byte, "down" end
	else
		local previous_line = self.lines[line.index - 1]
		if previous_line then return get_line_end(previous_line) end
	end
	return byte_offset, affinity
end

-- Returns the start and the end of the line that displays this position, each as a position and an affinity.
function TextLayout:get_line_bounds(byte_offset, affinity)
	--: is(byte_offset, Number); is(affinity, Optional(String))
	--: returns(Number, String, Number, String)
	local line = self:get_line_at(byte_offset, affinity)
	local end_byte, end_affinity = get_line_end(line)
	return line.start_byte, "down", end_byte, end_affinity
end

local function get_segment_start(paragraph, word_segment)
	--: is(paragraph, Paragraph)
	--: is(word_segment, WordSegment)
	--: returns(Number)
	return paragraph.start_byte + paragraph:get_byte_offset(word_segment.first_code_point_index)
end
local function get_segment_end(paragraph, word_segment)
	--: is(paragraph, Paragraph)
	--: is(word_segment, WordSegment)
	--: returns(Number)
	return paragraph.start_byte + paragraph:get_byte_offset(word_segment.last_code_point_index + 1)
end

-- Returns the next word boundary in logical order. If there is none, returns the end or the start of the text.
--
-- direction: 1, or -1 for the start of the word that starts before the position. word_edge: With direction 1, whether to go to the "end" of
-- the word that ends after the position, or the "start" of the one that starts after it.
function TextLayout:find_word_boundary(byte_offset, direction, word_edge)
	--: is(byte_offset, Number); is(direction, Number); is(word_edge, String)
	--: returns(Number)
	return self:find_word_boundary_in_paragraphs(byte_offset, direction, word_edge) or direction > 0 and self.end_byte or self.start_byte
end

-- Does the same as find_word_boundary, but returns nil if there is none.
function TextLayout:find_word_boundary_in_paragraphs(byte_offset, direction, word_edge)
	--: is(byte_offset, Number)
	--: is(direction, Number); is(word_edge, String)
	--: returns(Optional(Number))
	local get_segment_edge = direction > 0 and word_edge == "end" and get_segment_end or get_segment_start
	local paragraph = self:get_paragraph_at(byte_offset)
	--: is(paragraph, Optional(Paragraph))
	while paragraph do
		local previous_boundary = nil
		for _, word_segment in ipairs(paragraph:list_word_segments()) do
			if word_segment.is_word then
				local boundary = get_segment_edge(paragraph, word_segment)
				if direction > 0 and boundary > byte_offset then return boundary end
				if boundary < byte_offset then previous_boundary = boundary end
			end
		end
		if direction < 0 and previous_boundary then return previous_boundary end
		paragraph = self.paragraphs[paragraph.index + (direction > 0 and 1 or -1)]
	end
	return nil
end

-- Returns the start and end of the word segment (UAX #29) at a position. At a boundary, this is the segment after it, except at the end of
-- a paragraph's content.
function TextLayout:get_word_range(byte_offset)
	--: is(byte_offset, Number)
	--: returns(Number, Number)
	local paragraph = self:get_paragraph_at(byte_offset)
	local index = paragraph:get_code_point_index(byte_offset - paragraph.start_byte)
	while index > paragraph.code_point_count or is_hard_break(paragraph.break_classes[index]) do index = index - 1 end
	for _, word_segment in ipairs(paragraph:list_word_segments()) do
		if index >= word_segment.first_code_point_index and index <= word_segment.last_code_point_index then return get_segment_start(paragraph, word_segment), get_segment_end(paragraph, word_segment) end
	end
	return byte_offset, byte_offset
end

-- Returns the start of the paragraph that contains the position, and its end without the line break.
function TextLayout:get_paragraph_content_range(byte_offset)
	--: is(byte_offset, Number)
	--: returns(Number, Number)
	local paragraph = self:get_paragraph_at(byte_offset)
	local last_index = paragraph.code_point_count
	while is_hard_break(paragraph.break_classes[last_index]) do last_index = last_index - 1 end
	return paragraph.start_byte, paragraph.start_byte + paragraph:get_byte_offset(last_index + 1)
end

-- Ink ---------------------------------------------------------------------------

-- Returns a box that doesn't change another box when they are joined.
local function create_empty_box()
	--: returns(InkBox)
	return { x0 = huge, y0 = huge, x1 = -huge, y1 = -huge }
end

-- In font units, y up.
function layout.get_glyph_ink_box(face, glyph_id)
	--: is(face, Face)
	--: is(glyph_id, Number)
	--: returns(InkBox)
	local box = face.ink_box_by_glyph[glyph_id]
	if box then return box end
	local extents = face.harfbuzz_font:get_glyph_extents(glyph_id)
	box = create_empty_box()
	if extents and extents.width ~= 0 and extents.height ~= 0 then
		box.x0, box.y0 = extents.x_bearing, extents.y_bearing + extents.height
		box.x1, box.y1 = extents.x_bearing + extents.width, extents.y_bearing
	end
	face.ink_box_by_glyph[glyph_id] = box
	return box
end

-- Returns the box around the glyphs of a line, relative to line.x and line.top. It is a pixel larger than the outlines on each side,
-- because vertical hinting moves them by half a pixel at most, and antialiasing makes them larger.
function layout.get_line_ink_box(line, size)
	--: is(line, DrawableLine)
	--: is(size, Number)
	--: returns(InkBox)
	local cached_box = line.ink_box
	if cached_box then return cached_box end
	local min_x, min_y, max_x, max_y = huge, huge, -huge, -huge
	for _, glyph_run in ipairs(line.glyph_runs) do
		local pixels_per_unit, pen_x = size / glyph_run.face.units_per_em, glyph_run.x
		for _, glyph in ipairs(glyph_run.glyphs) do
			local glyph_box, drawing_offset = layout.get_glyph_ink_box(glyph_run.face, glyph.glyph_id), glyph.drawing_offset
			local x, y = pen_x, line.ascent
			if drawing_offset then x, y = x + drawing_offset.x, y + drawing_offset.y end
			min_x, max_x = min(min_x, x + glyph_box.x0 * pixels_per_unit), max(max_x, x + glyph_box.x1 * pixels_per_unit)
			min_y, max_y = min(min_y, y - glyph_box.y1 * pixels_per_unit), max(max_y, y - glyph_box.y0 * pixels_per_unit)
			pen_x = pen_x + glyph.advance
		end
	end
	local box = { x0 = floor(min_x) - 1, y0 = floor(min_y) - 1, x1 = floor(max_x) + 2, y1 = floor(max_y) + 2 }
	--: is(box, InkBox)
	line.ink_box = box
	return box
end

-- Returns the box around all glyphs.
function TextLayout:get_ink_box()
	--: returns(InkBox)
	local cached_box = self.cached_ink_box
	if cached_box then return cached_box end
	local ink_box = create_empty_box()
	for _, line in ipairs(self.lines) do
		local line_box = layout.get_line_ink_box(line, self.size)
		ink_box.x0, ink_box.x1 = min(ink_box.x0, line.x + line_box.x0), max(ink_box.x1, line.x + line_box.x1)
		ink_box.y0, ink_box.y1 = min(ink_box.y0, line.top + line_box.y0), max(ink_box.y1, line.top + line_box.y1)
	end
	self.cached_ink_box = ink_box
	return ink_box
end

return layout
