-- Shows a text that is being edited (text.edit): its layout, where the caret and the selection are, moving by what is seen,
-- and an input method's preedit. It draws nothing and binds no keys: whoever shows the
-- text says what a key or the pointer does, draws what visible() and
-- caret() give, and scrolls.
--
--   editor.new(on, style) -> ed; on: from text.edit, which only one can show; style: text.layout's
--     One of several lines is laid out only where it is seen (text.virtualized_layout). A password shows a bullet per character (see restyle), and input methods are told of its purpose and not its text.
--   ed.on: the text. What is typed, pasted, selected and undone goes there. ed.layout: a
--     layout to draw the lines of: what shows, so with any preedit in it. ed:shown_text() -> its text
--
--   Positions on the screen are in the layout's coordinates: logical pixels
--   from the top left of the first line.
--
--   ed:set_width(width): wraps lines at width; nil: not at all.
--   ed:restyle(style, revealed): lays the text out in another style;
--     revealed shows a password's text.
--   ed:show(top, bottom) -> by: this part is visible from now on; the content has moved down by so much since the last call (text.virtualized_layout).
--     ed:height(): of all lines
--   ed:visible(top, bottom) -> { first, last (indices in ed.layout.lines),
--     selection, underline, highlight, pair }: what shows between top and bottom, pair being the bracket at the caret and its other one;
--     all four are lists of { x, y, w, h, line }: of the selection, the
--     preedit, and the part of it being converted.
--   ed:compare(comparison): shows what differs from another version (text.comparison): what is only there in rows between the lines, and unchanged parts folded to a row each. nil: not any more
--     ed:visible(...).changes -> { rows, added, words }, or nil: rows are { kind, y, h, sub, words, lines, from }: "removed": sub is a text.layout of what is visible of it, from y + sub_y on, words: the
--     rectangles in it that differ; "fold": so many unchanged lines. added: the y and h of lines that the other version doesn't have; words: rectangles within them
--   ed:fold_with(folding): hides what is folded there (text.folding). ed:fold_marks(first, last) -> which of these lines can be folded or are. A press on such a mark, or in the gap beside the line, folds or opens it. ed:is_on_control(x, y): whether a press there does that, or shows unchanged lines, and changes nothing in the selection
--   ed:point(x, y): the pointer is there, nil: nowhere -> whether something looks otherwise now, and the fold whose sign it is over, or nil. ed:foldable(first, last) -> the y and h of the lines that a press would fold, or nil
--   ed:caret_rect() -> x, y, height, or nil while the input method hides the
--     caret. ed:sees_caret(): whether that is near what is visible; y is only estimated otherwise.
--   ed.coloring: what is known of its colors (writing.live_highlighting), or nil. ed:colors(first, last, colors) -> by the index of a line from first to last, what
--     draw.display_list's text_line takes, where there is anything. colors: by the names of marks: who has none for "function.call" gets that of "function"
--   ed.emphasis: which marks of its colors make text "bold", "italic" or "bold italic", by the names of marks as for colors, or nil
--   ed.found: between(from, to) gives what a search has found there, to be marked (ui.field_search), or nil. ed.wants_sight: the caret is scrolled into view the next time it is drawn, also without the focus
--   ed.tokens: between(from, to) gives the tokens there (ui.text_field's), or nil. ed:token_boxes(first, last) -> where they are in these lines, and where their names are
--   ed.differs: a text.comparison whose differences are only marked beside the lines, or nil. ed:change_marks(first, last) -> for these lines, where they are: kind "added", "changed" or "removed", y, h (0 for "removed")
--   ed.help: marks(from, to) gives the problems to mark (ui.field_help), or nil. ed:problem_marks(first, last) -> what to mark in these lines: kind, rects. ed:folded_problems(first, last) -> the FoldMarks whose hidden lines have problems, and their kinds
--   ed:text_input(x, y, scale) -> the state a window's set_text_input takes,
--     where the layout's origin is at device pixel (x, y).
--
--   ed:carets() -> { x, y, h } of each selection's near what is visible, the main one last; none while the input method hides it
--   ed:press(x, y, unit, extend, adds), then ed:drag(x, y) as the pointer moves:
--     selects by unit "char", "word" or "paragraph"; extend keeps the anchor; adds keeps the other selections, and takes one away where one is.
--   ed:position_at(x, y) -> position and affinity
--   ed:byte_under(x, y) -> the position of the character there, or nil where there is none. ed:place_of(at) -> x, y, height of a caret at this position, or nil if it's folded
--
--   Moving the carets of all selections, with extend the anchors staying where they are:
--   ed:move_left(extend), ed:move_right(extend): by a grapheme cluster on the
--     screen, or without extend to that end of the selection
--   ed:move_word_left(extend), ed:move_word_right(extend): to the start of the
--     word before or the end of the word after in the text's order, left
--     being forward in a right-to-left line
--   ed:move_lines(n, extend): n lines down (negative: up) at the same x, the
--     x kept over consecutive moves; past the first or last line, to the
--     text's start or end
--   ed:move_line_start(extend), ed:move_line_end(extend): of the line as
--     wrapped
--   ed:move_start(extend), ed:move_end(extend): of the text
--
--   ed:add_caret(dir): on the line above the topmost (-1) or below the lowest caret (1), at the same x
--   ed:select_same(): the word at each caret; or if something is selected, also the next text that is the same. -> whether there was more
--     After it has selected a word itself, only whole words are the same
--   ed:select_all_same(): everything that is the same as the main selection, or whole words that are the same as the one at its caret
--
--   ed:delete(direction, unit): deletes the selections, or if all are empty one "char" or
--     "word" before (-1) or after (1) each caret.
--   ed:ime(event): a window's ime event.
--   ed:drop_preedit(): shows no preedit; for when the focus is lost.
local brackets = require("text.brackets")
local comparisons = require("text.comparison")
local colorers = require("writing.syntax_highlighter")
local colorings = require("writing.live_highlighting")
local difference = require("text.difference")
local edits = require("text.edit")
local foldings = require("text.folding")
local helped = require("writing.assisted_text")
local line_edits = require("text.line_edits")
local layout = require("text.layout")
local long = require("text.virtualized_layout")
local pattern = require("text.regular_expression")
local pieces = require("text.piece_tree")
local segment = require("unicode.segmentation")
local utf8 = require("unicode.utf8")

local M = {}

local floor, max, min = math.floor, math.max, math.min
local one_line = edits.collapse_line_breaks

-- About how many bytes of text around the caret the input method is given.
local SURROUNDING = 4000

--: SearchMatchProvider = { list_matches_in_range = Function({ Number, Number }, { List(pattern.Match) }) }
--: ProblemProvider = { marks = Method({ Number, Number }, { List(helped.LocatedProblem) }) }
-- A part of the text that is one thing to who reads it, such as a name with its value in a search: from, to: its bytes, the first and the one after its last, from 0.
-- colon: the byte after its name. All of it stays text that is typed and deleted letter by letter.
--: Token = { start_byte = Number, colon = Number, end_byte = Number }
--: Tokens = { list_tokens_in_range = Function({ Number, Number }, { List(Token) }) }

-- Where the text shows, in positions in the text itself: a layout, or what
-- hides a password behind one.
--: Shown = { line_at_y = Method({ Number }, { layout.Line }), line_of = Method({ Number, Optional(String) }, { layout.Line }), line_direction = Method({ layout.Line }, { String }), caret_rect = Method({ Number, Optional(String), Optional(Number) }, { Number, Number, Number, Number }), hit_test = Method({ Number, Number }, { Number, String }), hit_line = Method({ layout.Line, Number }, { Number, String }), line_from = Method({ Number, String, Number }, { Optional(layout.Line) }), selection_rects = Method({ Number, Number, Optional(Number), Optional(Number) }, { List(layout.Rect) }), move_logical = Method({ Number, Number }, { Number }), move_visual = Method({ Number, String, Number }, { Number, String }), move_word = Method({ Number, Number, String }, { Number }), line_bounds = Method({ Number, String }, { Number, String, Number, String }), word_at = Method({ Number }, { Number, Number }), paragraph_at = Method({ Number }, { Number, Number }), replace = Method({ Number, Number, String }, {}), set_width = Method({ Optional(Number), Optional(Number) }, {}) }

-- What an input method composes. cursor: nil hides the caret. Byte offsets in
-- text.
--: Clause = { start = Number, finish = Number, style = String }
--: Preedit = { text = String, cursor = Optional(Number), segments = List(Clause) }
--: Composed = { text = String, cursor_begin = Optional(Number), segments = Optional(List(Clause)) }
--: Deletion = { before_length = Number, after_length = Number }
--: Update = { preedit = Optional(Composed), commit = Optional(String), delete = Optional(Deletion) }

-- first, last: what was selected by the unit where the pointer went down.
-- In the base: from, to; first, last: the unit that was pressed first. selected, stamp: of the text and the comparison when it was made, as it goes when these change.
--: BaseChosen = { from = Number, to = Number, first = Number, last = Number, unit = String, selected = List(edits.Selection), stamp = Number }
--: Pressed = { unit = String, first = Number, last = Number, others = List(edits.Selection) }

-- The largest code point boundary of s at or before byte offset i.
local function boundary_before(s, i)
	--: is(s, pieces.PieceTree)
	--: returns(Number)
	i = max(0, min(i, s.byte_count))
	while i > 0 and pieces.get_text_range(s, i, i + 1):find("^[\128-\191]") do i = i - 1 end
	return i
end

local function boundary_after(s, i)
	--: is(s, pieces.PieceTree)
	--: returns(Number)
	i = max(0, min(i, s.byte_count))
	while pieces.get_text_range(s, i, i + 1):find("^[\128-\191]") do i = i + 1 end
	return i
end

-- Masked text ---------------------------------------------------------------

-- What a password shows for each grapheme cluster.
local MASK = "\226\128\162"

-- Masked text: value, with shown, the layout of the bullets, one for each
-- grapheme cluster. Words don't show, so word movement goes to the text's
-- ends and a word is the whole text. bounds: the grapheme cluster boundaries
-- in order; bullets: how many bullets are before each.
local Masked = {}
Masked.__index = Masked

function Masked:take(text)
	--: is(text, String)
	--: returns()
	local cps, starts = utf8.decode_lossy(text)
	local breaks = segment.find_grapheme_cluster_boundaries(cps)
	local bounds, bullets = { 0 }, { [0] = 0 }
	--: is(bullets, Map(Number, Number))
	for i, start in ipairs(starts) do
		if i > 1 and (breaks[i - 1] or i > #cps) then
			bullets[start] = #bounds
			bounds[#bounds + 1] = start
		end
	end
	self.value, self.bounds, self.bullets = text, bounds, bullets
	self.shown:replace(0, #self.shown.text, MASK:rep(#bounds - 1))
end

local function masked(text, style)
	local self = setmetatable({ value = "", bounds = { 0 }, bullets = { [0] = 0 }, shown = layout.new("", style) }, Masked)
	self:take(text)
	return self
end

-- The shown position of text position v (a grapheme cluster boundary, else
-- the one before it), and back.
function Masked:to_shown(v)
	--: is(v, Number)
	--: returns(Number)
	local n = self.bullets[v]
	while not n do
		v = v - 1
		n = self.bullets[v]
	end
	return n * #MASK
end

function Masked:to_text(m) return self.bounds[floor(m / #MASK) + 1] or #self.value end

function Masked:set_width(w, box) self.shown:set_width(w, box) end

function Masked:replace(a, b, s) self:take(self.value:sub(1, a) .. s .. self.value:sub(b + 1)) end

function Masked:line_at_y(y) return self.shown:line_at_y(y) end

function Masked:line_direction(line) return self.shown:line_direction(line) end

function Masked:line_of(pos, aff) return self.shown:line_of(self:to_shown(pos), aff) end

function Masked:caret_rect(pos, aff) return self.shown:caret_rect(self:to_shown(pos), aff) end

function Masked:hit_test(x, y)
	local pos, aff = self.shown:hit_test(x, y)
	return self:to_text(pos), aff
end

function Masked:hit_line(line, x)
	local pos, aff = self.shown:hit_line(line, x)
	return self:to_text(pos), aff
end

function Masked:line_from(pos, aff, n) return self.shown:line_from(self:to_shown(pos), aff, n) end

function Masked:selection_rects(a, b, first, last)
	return self.shown:selection_rects(self:to_shown(a), self:to_shown(b), first, last)
end

function Masked:move_logical(pos, dir) return self:to_text(self.shown:move_logical(self:to_shown(pos), dir)) end

function Masked:move_visual(pos, aff, dir)
	local p, a = self.shown:move_visual(self:to_shown(pos), aff, dir)
	return self:to_text(p), a
end

function Masked:move_word(_, dir) return dir > 0 and #self.value or 0 end

function Masked:line_bounds(pos, aff)
	local s, sa, f, fa = self.shown:line_bounds(self:to_shown(pos), aff)
	return self:to_text(s), sa, self:to_text(f), fa
end

function Masked:word_at() return 0, #self.value end

function Masked:paragraph_at() return 0, #self.value end
--: extends(Masked, Shown)
--: extends(layout.Layout, Shown)
--: extends(long.Long, Shown)

-- The editor ------------------------------------------------------------------

-- text and tl (what shows) are the same but for the preedit, which tl also
-- holds, at the caret. There is no selection beside a preedit, and whatever
-- moves the caret or changes the text drops the preedit first.
local Editor = {}
Editor.__index = Editor

-- What shows text, the layout that is drawn, and if it has several lines, what decides which part that is. before: the same in another style
local function lay_out(on, style, revealed, before)
	--: is(on, edits.Text)
	--: is(style, layout.TextStyle)
	--: is(revealed, Boolean)
	--: is(before, Optional(long.Long))
	--: returns(Shown, layout.Layout, Optional(long.Long))
	if on.password and not revealed then
		local mask = masked(on:text(), style)
		return mask, mask.shown, nil
	elseif on.multiline then
		local parts = long.new(on.content, style, before)
		return parts, parts.viewport_layout, parts
	end
	local plain = layout.new(on:text(), style)
	return plain, plain, nil
end

-- editor.named(all, name): what a map has for the name of a mark: who has nothing for "function.call" means it as "function".
local function named(all, name)
	--: is(name, String)
	local found = all[name]
	while not found and name:find(".", 1, true) do
		name = name:match("^(.*)%.") or ""
		found = all[name]
	end
	return found
end
M.named = named

function M.new(on, style)
	--: is(on, edits.Text)
	--: returns(Editor)
	local tl, drawn, parts = lay_out(on, style, false, nil)
	local coloring = nil
	--: is(coloring, Optional(colorings.Coloring))
	local emphasis, marks_seen = nil, nil
	--: is(emphasis, Optional(Map(String, String)))
	--: is(marks_seen, Optional(List(colorers.HighlightedRange)))
	local comparison, removed, compared = nil, {}, -1
	--: is(comparison, Optional(comparisons.Comparison)); is(removed, Map(String, long.Long))
	local differs = nil --: is(differs, Optional(comparisons.Comparison))
	local base_chosen, folding = nil, nil --: is(base_chosen, Optional(BaseChosen)); is(folding, Optional(foldings.Folding))
	local help = nil --: is(help, Optional(ProblemProvider))
	local unit_of = nil --: is(unit_of, Optional(pieces.PieceTree))
	local found, words_selected = nil, nil --: is(found, Optional(SearchMatchProvider)); is(words_selected, Optional(List(edits.Selection)))
	local self = setmetatable({ unit = "    ", unit_of = unit_of, help = help, search_match_provider = found, tokens = nil, words_selected = words_selected, wants_sight = false, edited_text = on, folding = folding, comparison = comparison, differs = differs, removed = removed, compared = compared, is_beside = false, base_by = 0, base_edge = 0, base_chosen = base_chosen, tail = 0, coloring = coloring, emphasis = emphasis, marks_seen = marks_seen, pairs = false, tl = tl, layout = drawn, virtualized_layout = parts, width = nil, preedit = nil, pressed = nil, pointed_fold = nil }, Editor)
	--: is(self.pointed_fold, Optional(Number)); is(self.tokens, Optional(Tokens))
	on.view = {
		on_before_change = function() self:drop_preedit() end,
		on_text_replaced = function(from, to, s) self.tl:replace(from, to, s) end,
		on_content_shared = function(content) if parts then parts.content = content end end,
	}
	self:follow_marks()
	return self
end

-- The marks between two places in what is laid out, which has the preedit that they don't know of. is_seen: whether that is drawn now.
function Editor:marks(first, last, is_seen)
	--: is(first, Number)
	--: is(last, Number)
	--: is(is_seen, Boolean)
	--: returns(List(colorers.HighlightedRange))
	local coloring, pe, caret = self.coloring, self.preedit, self.edited_text.caret
	if not coloring or self.edited_text.password then return {} end
	local longer = pe and #pe.text or 0
	local from = first <= caret and first or max(caret, first - longer)
	local to = last <= caret and last or max(caret, last - longer)
	if is_seen then coloring:request_range(from, to) end
	local marks = coloring:get_ranges_between(from, to)
	return pe and colorers.apply_edits(marks, { { start_byte = caret, removed = 0, added = pe.text } }) or marks
end

function Editor:follow_marks()
	local parts = self.virtualized_layout
	if not parts then return end
	parts.emphasis = function(from, to)
		local out, emphasis = {}, self.emphasis
		--: is(out, List(layout.Emphasis))
		if not emphasis then return out end
		for _, one in ipairs(self:marks(from, to, false)) do
			local kind = named(emphasis, one.name)
			if kind then out[#out + 1] = { start_byte = one.from_byte, end_byte = one.to_byte, font_style = kind } end
		end
		return out
	end
end

-- What draw.display_list's text_line takes for the lines from first to last, by index. by: where the text of the lines begins in the one that the marks are of.
local function color_lines(lines, first, last, marks, by, colors)
	--: is(lines, List(layout.Line)); is(first, Number); is(last, Number); is(marks, List(colorers.HighlightedRange)); is(by, Number); is(colors, Map(String, Number))
	--: returns(Map(Number, List(layout.ColoredRange)))
	local out = {} --: is(out, Map(Number, List(layout.ColoredRange)))
	local i = 1
	for index = first, last do
		local line, list = lines[index], {}
		--: is(list, List(layout.ColoredRange))
		local one = marks[i]
		while line and one and one.from_byte - by < line.finish do
			local color = named(colors, one.name)
			if color and one.to_byte - by > line.start then
				local par, base = line.par, line.start - line.rstart
				local a, b = par:cp_index(max(one.from_byte - by, line.start) - base), par:cp_index(min(one.to_byte - by, line.finish) - 1 - base)
				list[#list + 1] = { first_code_point_offset = a - line.line_start_index, last_code_point_offset = b - line.line_start_index, color = color }
			end
			-- One that goes on in the next line is wanted there again.
			if one.to_byte - by > line.finish then break end
			i = i + 1
			one = marks[i]
		end
		if #list > 0 then out[index] = list end
	end
	return out
end
M.color_lines = color_lines

function Editor:colors(first, last, colors)
	--: is(first, Number)
	--: is(last, Number)
	--: is(colors, Map(String, Number))
	--: returns(Map(Number, List(layout.ColoredRange)))
	local coloring, lines = self.coloring, self.layout.lines
	local top, bottom = lines[first], lines[last]
	if not coloring or not top or not bottom or self.edited_text.password then return {} end
	return color_lines(lines, first, last, self:marks(top.start, bottom.finish, true), 0, colors)
end


-- As ed:colors, for the lines of a removed row.
function Editor:row_colors(row, colors)
	--: is(row, RemovedLines); is(colors, Map(String, Number))
	--: returns(Map(Number, List(layout.ColoredRange)))
	local coloring, lines = self.comparison and self.comparison.coloring, row.removed_text_layout.viewport_layout.lines
	local top, bottom = lines[row.first_line_index], lines[row.last_line_index]
	if not coloring or not top or not bottom then return {} end
	return color_lines(lines, row.first_line_index, row.last_line_index, coloring:get_ranges_between(row.base + top.start, row.base + bottom.finish), row.base, colors)
end

-- As ed:colors, for a line that the base has too, by bytes further on; nil if nothing is known of the base's colors.
function Editor:same_colors(index, by, colors)
	--: is(index, Number); is(by, Number); is(colors, Map(String, Number))
	--: returns(Optional(List(layout.ColoredRange)))
	local coloring, lines = self.comparison and self.comparison.coloring, self.layout.lines
	local line = lines[index]
	if not coloring or not line then return nil end
	return color_lines(lines, index, index, coloring:get_ranges_between(line.start + by, line.finish + by), by, colors)[index]
end

function Editor:restyle(style, revealed)
	--: is(style, layout.TextStyle)
	--: is(revealed, Optional(Boolean))
	--: returns()
	self:drop_preedit()
	self.tl, self.layout, self.virtualized_layout = lay_out(self.edited_text, style, revealed == true, self.virtualized_layout)
	self.removed, self.compared = {}, -1
	self:follow_marks()
	self.tl:set_width(self.width)
end

local MOST_ROUNDS = 8

function Editor:set_visible_range(top, bottom)
	--: is(top, Number)
	--: is(bottom, Number)
	local parts, coloring = self.virtualized_layout, self.coloring
	if not parts then return 0 end
	local marks = coloring and self.emphasis and coloring.marks or nil
	if marks ~= self.marks_seen then
		self.marks_seen = marks
		parts:emphasize()
	end
	if not self.comparison then
		self:show_folds(parts)
		return parts:show(top, bottom)
	end
	self:set_rows(parts)
	local by, rounds, is_other = 0, 0, false
	repeat
		by, rounds = by + parts:show(top + by, bottom + by), rounds + 1
		is_other = self:show_removed(parts, top + by, bottom + by)
		if is_other then
			self.compared = -1
			self:set_rows(parts)
		end
	-- Real heights replace estimated ones, so this ends soon; if not, the rows are right with the next frame.
	until not is_other or rounds == MOST_ROUNDS
	return by
end

-- While it's compared, only unchanged lines are folded.
function Editor:show_folds(parts)
	--: is(parts, long.Long)
	--: returns()
	local folding = self.folding
	if not folding then return end
	folding:open_folds_at_selections()
	if self.compared == folding.revision then return end
	self.compared = folding.revision
	local rows = {} --: is(rows, List(long.Row))
	for i, one in ipairs(folding:list_outermost_folds()) do rows[i] = { start_byte = one.start_byte, to = one.end_byte, height = 0, name = ("fold %d %d"):format(one.hidden_line_count, one.start_byte) } end
	parts:set_rows(rows)
end

function Editor:fold_with(folding)
	--: is(folding, Optional(foldings.Folding))
	--: returns()
	if self.folding == folding then return end
	self.folding, self.compared = folding, -1
	local parts = self.virtualized_layout
	if parts and not folding and not self.comparison then parts:set_rows({}) end
end

-- x, y, w, h: of what stands for the hidden lines after the end of the line; it's only drawn if is_folded. top, ascent: of the first line that it is wrapped to. at: where it begins in the text.
--: FoldMark = { x = Number, y = Number, w = Number, h = Number, ascent = Number, is_folded = Boolean, at = Number, top = Number }
-- The lines from first to last that can be folded, or are.
function Editor:fold_marks(first, last)
	--: is(first, Number); is(last, Number)
	--: returns(List(FoldMark))
	local out, folding, parts, lines = {}, self.folding, self.virtualized_layout, self.layout.lines --: is(out, List(FoldMark))
	if not folding or not parts or self.comparison then return out end
	local size = parts.style.size
	for i = first, last do
		local line, below, before = lines[i], lines[i + 1], lines[i - 1]
		-- The mark stands after the last line of the paragraph, and the sign beside its first.
		if line and not line.par.is_continued and (not before or before.par ~= line.par) then
			local ends = line
			while below and below.par == line.par do ends, below = below, lines[below.index + 1] end
			local is_folded = below ~= nil and below.par.skipped > 0
			if is_folded or folding:can_fold(line.start) then
				local w = size * 1.5
				out[#out + 1] = { x = max(0, min(ends.x + ends.width + size * 0.5, (self.width or math.huge) - w)), y = ends.top, w = w, h = ends.height, ascent = line.ascent, is_folded = is_folded, at = line.start, top = line.top }
			end
		end
	end
	return out
end

-- The start of the lines that a press there folds or opens, or nil.
local function fold_at(self, x, y)
	--: is(self, Editor); is(x, Number); is(y, Number)
	--: returns(Optional(Number))
	local parts, folding = self.virtualized_layout, self.folding
	if not parts or not folding or self.comparison then return nil end
	local index = parts:line_at_y(y).index
	local lines = self.layout.lines
	while index > 1 and (lines[index - 1] or error("no line")).par == (lines[index] or error("no line")).par do index = index - 1 end
	local mark = self:fold_marks(index, index)[1]
	if not mark then return nil end
	local is_on = mark.is_folded and x >= mark.x and x < mark.x + mark.w and y >= mark.y and y < mark.y + mark.h
	local is_beside = x < 0 and x >= -parts.style.size and y >= mark.top and y < mark.y + mark.h
	return (is_on or is_beside) and mark.at or nil
end

function Editor:set_pointer_position(x, y)
	--: is(x, Optional(Number)); is(y, Optional(Number))
	--: returns(Boolean, Optional(foldings.Fold))
	local at = x and y and not self:is_in_base(x) and fold_at(self, x, y) or nil
	local is_new, folding = at ~= self.pointed_fold, self.folding
	self.pointed_fold = at
	return is_new, at and folding and folding:get_fold_below(at) or nil
end

function Editor:foldable(first, last)
	--: is(first, Number); is(last, Number)
	--: returns(Optional(Number), Optional(Number))
	local folding, at, lines = self.folding, self.pointed_fold, self.layout.lines
	local final = lines[last]
	if not folding or not at or not final or folding:get_fold_below(at) or not folding:can_fold(at) then return nil, nil end
	local reach, top, bottom = folding:get_foldable_range(at, final.start), nil, 0 --: is(top, Optional(Number))
	if not reach then return nil, nil end
	for i = first, last do
		local line = lines[i]
		if line and line.start >= reach.start_byte and line.start < reach.end_byte then top, bottom = top or line.top, line.top + line.height end
	end
	return top, top and bottom - top
end

-- The unchanged lines of a comparison that a press there shows, by the first of them, or nil.
local function hidden_at(self, y)
	--: is(self, Editor); is(y, Number)
	--: returns(Optional(Number))
	local parts = self.virtualized_layout
	if not self.comparison or not parts then return nil end
	for _, placed in ipairs(parts:rows_between(y, y + 1)) do if placed.row.to > placed.row.start_byte then return placed.row.start_byte end end
	return nil
end

function Editor:is_on_control(x, y)
	--: is(x, Number); is(y, Number)
	--: returns(Boolean)
	return hidden_at(self, y) ~= nil or not self:is_in_base(x) and fold_at(self, x, y) ~= nil
end

function Editor:compare(comparison)
	--: is(comparison, Optional(comparisons.Comparison))
	--: returns()
	if self.comparison == comparison then return end
	self.comparison, self.removed, self.compared = comparison, {}, -1
	local parts = self.virtualized_layout
	if parts and not comparison then parts:set_rows({}) end
	self.compared = -1
end

-- How high the row of a fold is, in lines.
local FOLD = 1.5

local function name_of(region)
	--: is(region, difference.Region)
	--: returns(String)
	return ("%d %d"):format(region.before_start_byte, region.before_end_byte)
end

-- By how much the removed lines of a region are higher than those that replaced them.
local function gap_of(self, parts, region)
	--: is(self, Editor); is(parts, long.Long); is(region, difference.Region)
	--: returns(Number)
	local sub = self.removed[name_of(region)]
	if not sub then return 0 end
	local from, to = region.after_start_byte, region.after_end_byte
	local added = to > from and parts:y_at(to) - parts:y_at(from) or 0
	-- At the end of a text without a line break nothing stands above.
	if to > from and not self:is_open_end(to) then added = added - parts:above(to) end
	return max(0, sub:height() - added)
end

-- Whether this is the end of a text without a line break there, below which there can't be a row.
function Editor:is_open_end(at)
	--: is(at, Number)
	--: returns(Boolean)
	local content = self.edited_text.content
	return at > 0 and at == content.byte_count and not pieces.get_text_range(content, at - 1, at):find("[\r\n]")
end

-- Whether the base is shown beside the text, rather than what was removed between its lines. by: how far left of the text it is; edge: how far left of the text its column ends.
function Editor:set_beside(is_beside, by, edge)
	--: is(is_beside, Boolean); is(by, Number); is(edge, Number)
	--: returns()
	self.base_by, self.base_edge = by, edge
	if self.is_beside == is_beside then return end
	self.is_beside, self.compared, self.base_chosen = is_beside, -1, nil
end

-- Whether a place, relative to the text, lies in the column of the base.
function Editor:is_in_base(x)
	--: is(x, Number)
	--: returns(Boolean)
	return self.is_beside and self.comparison ~= nil and x < -self.base_edge
end

-- How much further in the base is what follows a region, or what precedes all of them.
local function shift_of(region)
	--: is(region, Optional(difference.Region))
	--: returns(Number)
	return region and region.before_end_byte - region.after_end_byte or 0
end

-- The place in the base at x, y in its column, and where the unit around it begins and ends.
local function base_at(self, x, y, unit)
	--: is(self, Editor); is(x, Number); is(y, Number); is(unit, String)
	--: returns(Number, Number, Number)
	local comparison, parts = self.comparison, self.virtualized_layout
	if not comparison or not parts then return 0, 0, 0 end
	local tl, inner_y, shift = parts, y, 0
	local block = self:removed_between(y, y + 0.01)[1]
	if block then
		tl, inner_y, shift = block.sub, y - block.y, block.region.before_start_byte
	else
		local line = parts:line_at_y(y)
		local index = comparison:get_first_region_index(line.start)
		local one = comparison.regions[index]
		-- Beside added lines there is nothing in the base.
		if one and one.after_start_byte <= line.start and one.after_end_byte > line.start then return one.before_end_byte, one.before_end_byte, one.before_end_byte end
		if one and one.after_end_byte == line.start then index = index + 1 end
		shift = shift_of(comparison.regions[index - 1])
	end
	local at = tl:hit_test(x, inner_y)
	local from, to = at, at
	if unit == "word" then from, to = tl:word_at(at) elseif unit ~= "char" then from, to = tl:paragraph_at(at) end
	return at + shift, from + shift, to + shift
end

local function press_base(self, x, y, unit, extend)
	--: is(self, Editor); is(x, Number); is(y, Number); is(unit, String); is(extend, Boolean)
	--: returns()
	local comparison, on, before = self.comparison, self.edited_text, self:chosen_in_base()
	if not comparison then return end
	self:drop_preedit()
	on:select(on.caret, on.caret)
	local _, from, to = base_at(self, x + self.base_by, y, unit)
	if extend and before then from, to = min(before.from, from), max(before.to, to) end
	local chosen = { from = from, to = to, first = from, last = to, unit = unit, selected = on.selected, stamp = comparison.revision } --: is(chosen, BaseChosen)
	self.base_chosen = chosen
end

-- What is selected in the base, until something is selected or changed in the text.
function Editor:chosen_in_base()
	--: returns(Optional(BaseChosen))
	local chosen, comparison = self.base_chosen, self.comparison
	if chosen and comparison and chosen.selected == self.edited_text.selected and chosen.stamp == comparison.revision then return chosen end
	return nil
end

-- The text that is selected, in the base or here, or nil; and whether it is in the base.
function Editor:selected_text()
	--: returns(Optional(String), Boolean)
	local chosen, comparison = self:chosen_in_base(), self.comparison
	if chosen and comparison and chosen.from < chosen.to then return pieces.get_text_range(comparison.base, chosen.from, chosen.to), true end
	return self.edited_text:selected_text(), false
end

-- The rows of the comparison, if anything of it has changed. Their names: "fold", how many lines it stands for, and where it begins; the place of a region in the base, for its removed lines; "gap" and that
-- place for what they need below the added ones when they are beside these.
function Editor:set_rows(parts)
	--: is(parts, long.Long)
	--: returns()
	local comparison, caret = self.comparison, self.edited_text.caret
	if not comparison or self.compared == comparison.revision and not parts:is_hidden(caret) then return end
	self.compared = comparison.revision
	local rows, folds, next_fold, before = {}, comparison:list_unchanged_runs(), 1, self.removed
	--: is(rows, List(long.Row))
	local function add_folds(upto)
		--: is(upto, Number)
		--: returns()
		local one = folds[next_fold]
		while one and one.start_byte < upto do
			rows[#rows + 1] = { start_byte = one.start_byte, to = one.end_byte, height = parts.line_height * FOLD, name = ("fold %d %d"):format(one.hidden_line_count, one.start_byte) }
			next_fold = next_fold + 1
			one = folds[next_fold]
		end
	end
	self.removed, self.tail = {}, 0
	for _, one in ipairs(comparison.regions) do
		if one.before_end_byte > one.before_start_byte then
			add_folds(one.after_start_byte)
			local name = name_of(one)
			local sub = before[name] or long.new(pieces.from_text(comparison:get_base_text(one)), parts.style, nil)
			sub:set_width(self.width)
			self.removed[name] = sub
			if self.is_beside then
				local gap = gap_of(self, parts, one)
				if self:is_open_end(one.after_end_byte) then self.tail = gap
				elseif gap > 0 then rows[#rows + 1] = { start_byte = one.after_end_byte, to = one.after_end_byte, height = gap, name = "gap " .. name } end
			elseif self:is_open_end(one.after_start_byte) then self.tail = sub:height()
			else
				rows[#rows + 1] = { start_byte = one.after_start_byte, to = one.after_start_byte, height = sub:height(), name = name }
			end
		end
	end
	add_folds(math.huge)
	parts:set_rows(rows)
end

--: Block = { region = difference.Region, sub = long.Long, y = Number, h = Number }

-- The regions that have something between top and bottom.
function Editor:regions_between(top, bottom)
	--: is(top, Number); is(bottom, Number)
	--: returns(List(difference.Region))
	local out, comparison, parts = {}, self.comparison, self.virtualized_layout
	--: is(out, List(difference.Region))
	if not comparison or not parts then return out end
	local from, to = parts:line_at_y(top).start, parts:line_at_y(bottom).finish
	-- What was removed right above the first line belongs to a region that ends there.
	local index = max(1, comparison:get_first_region_index(from) - 1)
	local one = comparison.regions[index]
	while one and one.after_start_byte <= to do
		out[#out + 1] = one
		index = index + 1
		one = comparison.regions[index]
	end
	return out
end

-- The removed lines that are visible between top and bottom.
function Editor:removed_between(top, bottom)
	--: is(top, Number); is(bottom, Number)
	--: returns(List(Block))
	local out, parts = {}, self.virtualized_layout
	--: is(out, List(Block))
	if not parts then return out end
	for _, one in ipairs(self:regions_between(top, bottom)) do
		local sub = self.removed[name_of(one)]
		if sub then
			local h = sub:height()
			local y = parts:y_at(one.after_start_byte)
			if not self.is_beside or one.after_end_byte == one.after_start_byte and not self:is_open_end(one.after_end_byte) then y = y - parts:above(one.after_start_byte) end
			if y < bottom and y + h > top and h > 0 then out[#out + 1] = { region = one, sub = sub, y = y, h = h } end
		end
	end
	return out
end

-- Lays out the removed lines between top and bottom, and says whether the rows are of another height by that.
function Editor:show_removed(parts, top, bottom)
	--: is(parts, long.Long); is(top, Number); is(bottom, Number)
	--: returns(Boolean)
	local high, is_other = bottom - top, false
	for _, one in ipairs(self:removed_between(top - high, bottom + high)) do
		local sub, region = one.sub, one.region
		sub:show(max(0, top - one.y), min(one.h, bottom - one.y))
		if self.is_beside then
			local wanted = gap_of(self, parts, region)
			local known = self:is_open_end(region.after_end_byte) and self.tail or parts:above(region.after_end_byte)
			is_other = is_other or math.abs(wanted - known) > 0.01
		else
			is_other = is_other or sub:height() ~= one.h
		end
	end
	return is_other
end

-- base: where its text begins in the base; number: of its first line there.
--: RemovedLines = { discriminator = "removed", base = Number, number = Number, y = Number, h = Number, removed_text_layout = long.Long, removed_word_rects = List(layout.Rect), first_line_index = Number, last_line_index = Number }
--: FoldedLines = { discriminator = "fold", y = Number, h = Number, lines = Number, from = Number }
--: ShownRow = OneOf(RemovedLines, FoldedLines)
--: Across = { y = Number, h = Number }
-- same: the lines that both texts have, by index, with the number of each in the base and how much further its bytes are there; only if that is shown beside the text.
--: SameLine = { number = Number, base_byte_delta = Number }
-- base_selection: what is selected in the base, relative to its column.
--: Changes = { base_selection = List(layout.Rect), rows = List(ShownRow), added = List(Across), added_word_rects = List(layout.Rect), unchanged_lines_by_index = Optional(Map(Number, SameLine)) }

-- How much of the base is asked for its colors at once: what is visible of it can be far apart, as unchanged lines between are folded.
local MOST_COLORED = 262144

-- What the comparison has to show between top and bottom, where the lines from first to last are.
function Editor:changes(top, bottom, first, last)
	--: is(top, Number); is(bottom, Number); is(first, Number); is(last, Number)
	--: returns(Optional(Changes))
	local comparison, parts, lines = self.comparison, self.virtualized_layout, self.layout.lines
	if not comparison or not parts then return nil end
	local out = { base_selection = {}, rows = {}, added = {}, added_word_rects = {}, unchanged_lines_by_index = nil } --: is(out, Changes)
	local start, finish = lines[first], lines[last]
	if not start or not finish then return out end
	local index = comparison:get_first_region_index(start.start)
	local one = comparison.regions[index]
	while one and one.after_start_byte <= finish.finish do
		if one.after_end_byte > one.after_start_byte then
			local _, words = comparison:get_changed_words(one)
			for _, word in ipairs(words or {}) do
				for _, r in ipairs(parts:selection_rects(one.after_start_byte + word.from_byte, one.after_start_byte + word.to_byte, first, last)) do out.added_word_rects[#out.added_word_rects + 1] = r end
			end
		end
		index = index + 1
		one = comparison.regions[index]
	end
	index = comparison:get_first_region_index(start.start)
	one = comparison.regions[index]
	local function line_in(content, at)
		--: is(content, pieces.PieceTree); is(at, Number)
		--: returns(Number)
		return (pieces.get_measured_values_before(content, at, pieces.line_and_utf16_measure)[1] or 0) + 1
	end
	-- By how much the number of an unchanged line is higher in the base.
	local function shift_after(region)
		--: is(region, Optional(difference.Region))
		--: returns(Number)
		return region and line_in(comparison.base, region.before_end_byte) - line_in(comparison.compared_content, region.after_end_byte) or 0
	end
	local same = {} --: is(same, Map(Number, SameLine))
	local base_from, base_to = math.huge, 0
	local shift, bytes = shift_after(comparison.regions[index - 1]), shift_of(comparison.regions[index - 1])
	local chosen, selection = self:chosen_in_base(), out.base_selection
	for i = first, last do
		local line = lines[i]
		while line and one and one.after_end_byte <= line.start do
			shift, bytes = shift_after(one), shift_of(one)
			index = index + 1
			one = comparison.regions[index]
		end
		if line then
			if one and line.start >= one.after_start_byte and one.after_end_byte > one.after_start_byte then out.added[#out.added + 1] = { y = line.top, h = line.height }
			elseif self.is_beside then
				same[i] = { number = parts:line_number(line.start) + shift, base_byte_delta = bytes }
				base_from, base_to = min(base_from, line.start + bytes), max(base_to, line.finish + bytes)
				local from, to = max(line.start, (chosen and chosen.from or 0) - bytes), min(line.finish, (chosen and chosen.to or 0) - bytes)
				if chosen and from < to then for _, r in ipairs(parts:selection_rects(from, to, i, i)) do selection[#selection + 1] = r end end
			end
		end
	end
	if self.is_beside then out.unchanged_lines_by_index = same end
	for _, block in ipairs(self:removed_between(top, bottom)) do
		local sub, y, h, base = block.sub, block.y, block.h, block.region.before_start_byte
		sub:show(max(0, top - y), min(h, bottom - y))
		local layout_lines = sub.viewport_layout.lines
		local from, to = sub:line_at_y(max(0, top - y)).index, sub:line_at_y(min(h, bottom - y)).index
		local words = {} --: is(words, List(layout.Rect))
		if #layout_lines > 0 then
			for _, word in ipairs((comparison:get_changed_words(block.region)) or {}) do for _, r in ipairs(sub:selection_rects(word.from_byte, word.to_byte, from, to)) do words[#words + 1] = r end end
		end
		if chosen and #layout_lines > 0 then
			local a, b = max(0, chosen.from - base), min(sub.content.byte_count, chosen.to - base)
			if a < b then for _, r in ipairs(sub:selection_rects(a, b, from, to)) do selection[#selection + 1] = { x = r.x, y = r.y + y, w = r.w, h = r.h, line = r.line } end end
		end
		local above, below = layout_lines[from], layout_lines[to]
		if above and below then base_from, base_to = min(base_from, base + above.start), max(base_to, base + below.finish) end
		out.rows[#out.rows + 1] = { discriminator = "removed", base = base, number = line_in(comparison.base, base), y = y, h = h, removed_text_layout = sub, removed_word_rects = words, first_line_index = from, last_line_index = to }
	end
	for _, placed in ipairs(parts:rows_between(top, bottom)) do
		local count = placed.row.name:match("^fold (%d+)")
		if count then out.rows[#out.rows + 1] = { discriminator = "fold", y = placed.y, h = placed.row.height, lines = tonumber(count) or 0, from = placed.row.start_byte } end
	end
	table.sort(out.rows, function(a, b) return a.y < b.y end)
	local coloring = comparison.coloring
	if coloring and base_from < base_to then coloring:request_range(base_from, min(base_to, base_from + MOST_COLORED)) end
	return out
end

--: ChangeMark = { change_category = String, y = Number, h = Number }
function Editor:change_marks(first, last)
	--: is(first, Number); is(last, Number)
	--: returns(List(ChangeMark))
	local out, marks, lines = {}, self.differs, self.layout.lines --: is(out, List(ChangeMark))
	-- A comparison that is shown says more.
	if not marks or self.comparison or #marks.regions == 0 then return out end
	local before, before_kind = nil, "" --: is(before, Optional(difference.Region))
	for i = first, last do
		local line, below = lines[i], lines[i + 1]
		local from, to = line and line.start or 0, below and below.start or self.edited_text.content.byte_count + 1
		local index = marks:get_first_region_index(from)
		local one, kind = marks.regions[index], ""
		if line and one and one.after_start_byte < to then
			local next_one = marks.regions[index + 1]
			if one.after_end_byte == one.after_start_byte then kind = "removed" elseif one.before_end_byte == one.before_start_byte then kind = "added" else kind = "changed" end
			-- Lines that are folded here have others, or something is missing beside what was added.
			if next_one and next_one.after_start_byte < to and next_one.after_end_byte > next_one.after_start_byte then kind = "changed" end
			local above = out[#out]
			if kind == "removed" then out[#out + 1] = { change_category = kind, y = one.after_start_byte > from and line.top + line.height or line.top, h = 0 }
			elseif above and before == one and before_kind == kind then above.h = line.top + line.height - above.y
			else out[#out + 1] = { change_category = kind, y = line.top, h = line.height } end
		end
		before, before_kind = one, kind
	end
	return out
end

function Editor:height()
	local parts = self.virtualized_layout
	if parts then return parts:height() + (self.comparison and self.tail or 0) end
	return self.layout.height
end

function Editor:shown_text()
	local parts = self.virtualized_layout
	if parts then return pieces.get_text(parts.content) end
	return self.layout.text
end

function Editor:sees_caret()
	local parts = self.virtualized_layout
	return not parts or parts:is_laid_out(self.edited_text.caret)
end

function Editor:set_width(width)
	--: is(width, Optional(Number))
	--: returns()
	-- Removed lines wrap at it, too.
	if width ~= self.width then self.compared = -1 end
	self.width = width
	self.tl:set_width(width)
end

function Editor:visible(top, bottom)
	local tl = self.tl
	-- This may lay out others.
	local first = tl:line_at_y(top).index
	local lines, last = self.layout.lines, first
	local below = lines[last + 1]
	while below and below.top < bottom do
		last = last + 1
		below = lines[last + 1]
	end
	local a, b = self.edited_text:selection()
	local underline, highlight = {}, {}
	--: is(underline, List(layout.Rect))
	--: is(highlight, List(layout.Rect))
	local pe = self.preedit
	if pe then
		underline = tl:selection_rects(a, a + #pe.text, first, last)
		for _, clause in ipairs(pe.segments) do
			if clause.style == "highlight" then
				for _, r in ipairs(tl:selection_rects(a + clause.start, a + clause.finish, first, last)) do
					highlight[#highlight + 1] = r
				end
			end
		end
	end
	local selection, start, finish = {}, lines[first], lines[last]
	--: is(selection, List(layout.Rect))
	for _, one in ipairs(self.edited_text.selected) do
		local from, to = min(one.anchor, one.caret), max(one.anchor, one.caret)
		if from < to and (#self.edited_text.selected == 1 or start and finish and from < finish.finish and to > start.start) then
			for _, r in ipairs(tl:selection_rects(from, to, first, last)) do selection[#selection + 1] = r end
		end
	end
	return { first = first, last = last, selection = selection, underline = underline, highlight = highlight, pair = self:pair(first, last), changes = self:changes(top, bottom, first, last) }
end

-- What a search has found in these lines, besides what is selected.
function Editor:found_boxes(first, last)
	--: is(first, Number); is(last, Number)
	--: returns(List(layout.Rect))
	local out, found, lines = {}, self.search_match_provider, self.layout.lines --: is(out, List(layout.Rect))
	local start, finish = lines[first], lines[last]
	if not found or not start or not finish or self.preedit then return out end
	for _, one in ipairs(found.list_matches_in_range(start.start, finish.finish)) do
		if not self.virtualized_layout or self.virtualized_layout:is_laid_out(one.start_byte) then
			for _, r in ipairs(self.tl:selection_rects(one.start_byte, one.end_byte, first, last)) do out[#out + 1] = r end
		end
	end
	return out
end

-- The tokens in these lines: where each is, and where its name is.
function Editor:token_boxes(first, last)
	--: is(first, Number); is(last, Number)
	--: returns(List(layout.Rect), List(layout.Rect))
	local whole, names, tokens, lines = {}, {}, self.tokens, self.layout.lines --: is(whole, List(layout.Rect)); is(names, List(layout.Rect))
	local start, finish = lines[first], lines[last]
	if not tokens or not start or not finish or self.preedit then return whole, names end
	for _, one in ipairs(tokens.list_tokens_in_range(start.start, finish.finish)) do
		for _, r in ipairs(self.tl:selection_rects(one.start_byte, one.end_byte, first, last)) do whole[#whole + 1] = r end
		for _, r in ipairs(self.tl:selection_rects(one.start_byte, one.colon, first, last)) do names[#names + 1] = r end
	end
	return whole, names
end

-- Text that is selected on one line is marked in other places, too, up to this many bytes. If it's a whole word, only as one.
local MOST_SAME = 200
local function is_word_byte(byte)
	--: is(byte, Optional(Number))
	--: returns(Boolean)
	return byte ~= nil and (byte >= 128 or byte == 95 or byte >= 48 and byte <= 57 or byte >= 65 and byte <= 90 or byte >= 97 and byte <= 122)
end

function Editor:same_boxes(first, last)
	--: is(first, Number); is(last, Number)
	--: returns(List(layout.Rect))
	local out, on, lines = {}, self.edited_text, self.layout.lines --: is(out, List(layout.Rect))
	local start, finish = lines[first], lines[last]
	local from, to = on:selection()
	if not start or not finish or self.preedit or #on.selected ~= 1 or to <= from or to - from > MOST_SAME then return out end
	local wanted = pieces.get_text_range(on.content, from, to)
	if not wanted:find("%S") or wanted:find("[\r\n]") then return out end
	local begins = max(0, start.start - 1)
	local text = pieces.get_text_range(on.content, begins, min(on.content.byte_count, finish.finish + 1))
	local function is_alone(a, b)
		--: is(a, Number); is(b, Number)
		--: returns(Boolean)
		return (not is_word_byte(text:byte(a)) or not is_word_byte(text:byte(a - 1))) and (not is_word_byte(text:byte(b)) or not is_word_byte(text:byte(b + 1)))
	end
	local around = pieces.get_text_range(on.content, max(0, from - 1), min(on.content.byte_count, to + 1))
	local shift = from > 0 and 1 or 0
	local is_whole = not wanted:find("[^%w_\128-\255]") and not is_word_byte(from > 0 and around:byte(1) or nil) and not is_word_byte(around:byte(shift + #wanted + 1))
	local at = 1
	while true do
		local a, b = text:find(wanted, at, true)
		if not a or not b then return out end
		local place = begins + a - 1
		if place ~= from and (not is_whole or is_alone(a, b)) and (not self.virtualized_layout or self.virtualized_layout:is_laid_out(place)) then
			for _, r in ipairs(self.tl:selection_rects(place, place + #wanted, first, last)) do out[#out + 1] = r end
		end
		at = b + 1
	end
end

-- Longer indentation isn't looked at (bytes).
local MOST_INDENT = 200
-- Where the levels of indentation begin, as vertical lines. A line without text goes along with the shallower one of its neighbors.
function Editor:guides(first, last)
	--: is(first, Number); is(last, Number)
	--: returns(List(layout.Rect))
	-- What a text is indented with is decided by its beginning, so it's only looked at again after an edit.
	if self.unit_of ~= self.edited_text.content then self.unit, self.unit_of = line_edits.detect_indentation_unit(self.edited_text.content) or "    ", self.edited_text.content end
	local unit = self.unit
	local lines, out, places, is_empty = self.layout.lines, {}, {}, {} --: is(out, List(layout.Rect)); is(places, List(List(Number))); is(is_empty, List(Boolean))
	local spaces, before, none = unit == "\t" and 0 or #unit, nil, {} --: is(before, Optional(layout.Para)); is(none, List(Number)); is(spaces, Number)
	for i = first, last do
		local line, n = lines[i], i - first + 1
		places[n], is_empty[n] = none, false
		if not line then continue end
		if line.par == before or line.rstart > 0 or line.par.is_continued then
			-- Wrapped: like the line that it belongs to.
			places[n], is_empty[n] = places[n - 1] or none, is_empty[n - 1] or false
			before = line.par
			continue
		end
		before = line.par
		local text = pieces.get_text_range(self.edited_text.content, line.start, min(line.content_end, line.start + MOST_INDENT))
		local indent, all, wide = text:match("^[ \t]*") or "", {}, 0 --: is(all, List(Number)); is(wide, Number)
		if indent == text then
			is_empty[n] = true
			continue
		end
		for j = 1, #indent do
			local is_tab = indent:byte(j) == 9
			if is_tab or spaces > 0 and wide % spaces == 0 then
				local x = self.tl:caret_rect(line.start + j - 1, "down")
				all[#all + 1] = x
			end
			wide = is_tab and 0 or wide + 1
		end
		places[n] = all
	end
	local count = last - first + 1
	for n = 1, count do
		if not is_empty[n] then continue end
		local a, b = n - 1, n + 1
		while b <= count and is_empty[b] do b = b + 1 end
		local above, below = places[a] or none, places[b] or none
		places[n], is_empty[n] = #above < #below and above or below, false
	end
	for n = 1, count do
		local line = lines[first + n - 1]
		if line then for _, x in ipairs(places[n] or none) do out[#out + 1] = { x = x, y = line.top, w = 1, h = line.height, line = first + n - 1 } end end
	end
	return out
end

-- Spaces and tabs in these lines. is_tab: whether it's a tab
--: Blank = { x = Number, y = Number, w = Number, h = Number, is_tab = Boolean }
function Editor:blanks(first, last)
	--: is(first, Number); is(last, Number)
	--: returns(List(Blank))
	local out, lines = {}, self.layout.lines --: is(out, List(Blank))
	if self.preedit then return out end
	for i = first, last do
		local line = lines[i]
		if not line then continue end
		local text = pieces.get_text_range(self.edited_text.content, line.start, line.finish)
		local at = 1
		while true do
			local a = text:find("[ \t]", at)
			if not a then break end
			for _, r in ipairs(self.tl:selection_rects(line.start + a - 1, line.start + a, i, i)) do out[#out + 1] = { x = r.x, y = r.y, w = r.w, h = r.h, is_tab = text:byte(a) == 9 } end
			at = a + 1
		end
	end
	return out
end

--: MarkBox = { x = Number, y = Number, w = Number, h = Number }
--: Marked = { problem_severity = String, text_rects = List(MarkBox) }
function Editor:problem_marks(first, last)
	--: is(first, Number); is(last, Number)
	--: returns(List(Marked))
	local out, help, lines = {}, self.help, self.layout.lines --: is(out, List(Marked))
	local start, finish = lines[first], lines[last]
	if not help or not start or not finish or self.preedit then return out end
	for _, one in ipairs(help:marks(start.start, finish.finish)) do
		-- What is folded has its mark on the line that stays.
		if one.marked_end_byte >= start.start and (not self.virtualized_layout or self.virtualized_layout:is_laid_out(one.from_byte)) then
			local rects = {} --: is(rects, List(MarkBox))
			for i, r in ipairs(self.tl:selection_rects(one.from_byte, max(one.marked_end_byte, one.from_byte), first, last)) do rects[i] = { x = r.x, y = r.y, w = r.w, h = r.h } end
			if one.marked_end_byte <= one.from_byte then
				local x, y, _, h = self.tl:caret_rect(one.from_byte, "down")
				rects[1] = { x = x, y = y, w = 0, h = h }
			end
			out[#out + 1] = { problem_severity = one.problem.diagnostic_severity, text_rects = rects }
		end
	end
	return out
end

--: FoldedProblem = { fold_mark = FoldMark, problem_severity = String }
function Editor:folded_problems(first, last)
	--: is(first, Number); is(last, Number)
	--: returns(List(FoldedProblem))
	local out, help, folding = {}, self.help, self.folding --: is(out, List(FoldedProblem))
	if not help or not folding or #folding.folds == 0 or self.comparison then return out end
	local folds = folding:list_outermost_folds()
	for _, mark in ipairs(self:fold_marks(first, last)) do
		if not mark.is_folded then continue end
		for _, fold in ipairs(folds) do
			if fold.start_byte <= mark.at then continue end
			local worst = nil --: is(worst, Optional(String))
			for _, one in ipairs(help:marks(fold.start_byte, fold.end_byte - 1)) do
				local kind = one.problem.diagnostic_severity
				if kind == "mistake" or not worst or worst == "hint" then worst = kind end
			end
			if worst then out[#out + 1] = { fold_mark = mark, problem_severity = worst } end
			break
		end
	end
	return out
end

-- How far away the other bracket is looked for each time the caret moves.
local NEAR = 65536

-- The bracket at the caret and the one that belongs to it, as far as they are in these lines.
function Editor:pair(first, last)
	--: is(first, Number)
	--: is(last, Number)
	--: returns(List(layout.Rect))
	local out, on, lines = {}, self.edited_text, self.layout.lines
	--: is(out, List(layout.Rect))
	local start, finish = lines[first], lines[last]
	if not self.pairs or self.preedit or on.anchor ~= on.caret or not start or not finish then return out end
	local at = brackets.find_adjacent_bracket(on.content, on.caret)
	local other = at and brackets.find_partner(on.content, at, self.coloring, NEAR)
	if not at or not other then return out end
	for _, place in ipairs({ at, other }) do
		if place >= start.start and place < finish.finish then
			for _, r in ipairs(self.tl:selection_rects(place, place + 1, first, last)) do out[#out + 1] = r end
		end
	end
	return out
end

local function caret_place(self)
	--: is(self, Editor)
	--: returns(Number, Number, Number)
	local pe = self.preedit
	local pos = pe and self.edited_text.caret + (pe.cursor or #pe.text) or self.edited_text.caret
	local x, y, _, h = self.tl:caret_rect(pos, pe and "down" or self.edited_text.affinity)
	return x, y, h
end

function Editor:caret_rect()
	if self.preedit and not self.preedit.cursor then return nil end
	return caret_place(self)
end

--: Caret = { x = Number, y = Number, h = Number }
function Editor:carets()
	--: returns(List(Caret))
	local out, parts = {}, self.virtualized_layout
	--: is(out, List(Caret))
	if not self.preedit then
		for i, one in ipairs(self.edited_text.selected) do
			if i < #self.edited_text.selected and (not parts or parts:is_laid_out(one.caret)) then
				local x, y, _, h = self.tl:caret_rect(one.caret, one.affinity or "down")
				out[#out + 1] = { x = x, y = y, h = h }
			end
		end
	end
	local x, y, h = self:caret_rect()
	if x and y and h and self:sees_caret() then out[#out + 1] = { x = x, y = y, h = h } end
	return out
end

-- cursor, anchor: byte offsets in text. rect: the caret, device pixels.
--: Rect = { x = Number, y = Number, w = Number, h = Number }
--: Input = { text = String, cursor = Number, anchor = Number, rect = Rect, multiline = Optional(Boolean), purpose = Optional(String) }
function Editor:text_input(ox, oy, scale)
	--: is(ox, Number); is(oy, Number); is(scale, Number)
	--: returns(Input)
	local x, y, h = caret_place(self)
	local rect = { x = ox + x * scale, y = oy + y * scale, w = scale, h = h * scale }
	--: is(rect, Rect)
	if self.edited_text.password then return { text = "", cursor = 0, anchor = 0, rect = rect, purpose = "password" } end
	local content = self.edited_text.content
	local a = boundary_before(content, self.edited_text.caret - SURROUNDING / 2)
	local b = boundary_before(content, a + SURROUNDING)
	return { text = self.edited_text:get_text_range(a, b), cursor = self.edited_text.caret - a, anchor = min(max(self.edited_text.anchor, a), b) - a, rect = rect,
		multiline = self.edited_text.multiline }
end

-- Moving and selecting ----------------------------------------------------------

-- Moves the caret of each selection to where to(selection) says.
local function move(self, extend, to)
	--: is(self, Editor)
	--: is(extend, Optional(Boolean))
	--: is(to, Function({ edits.Selection }, { Number, String }))
	--: returns()
	self:drop_preedit()
	local all = {}
	--: is(all, List(edits.Selection))
	for i, one in ipairs(self.edited_text.selected) do
		local pos, affinity = to(one)
		all[i] = { anchor = extend and one.anchor or pos, caret = pos, affinity = affinity }
	end
	self.edited_text:select_ranges(all)
end

-- The same as one selection beside the others that were there when the pointer went down.
local function choose(self, others, anchor, caret, affinity)
	--: is(self, Editor)
	--: is(others, List(edits.Selection))
	--: is(anchor, Number)
	--: is(caret, Number)
	--: is(affinity, Optional(String))
	--: returns()
	local all = {}
	--: is(all, List(edits.Selection))
	for i, one in ipairs(others) do all[i] = one end
	all[#all + 1] = { anchor = anchor, caret = caret, affinity = affinity }
	self.edited_text:select_ranges(all)
end

function Editor:position_at(x, y)
	local pos, affinity = self.tl:hit_test(x, y)
	local pe = self.preedit
	if pe and pos > self.edited_text.caret then pos = max(self.edited_text.caret, pos - #pe.text) end
	return pos, affinity
end

function Editor:byte_under(x, y)
	--: is(x, Number); is(y, Number)
	--: returns(Optional(Number))
	if y < 0 or y > self:height() then return nil end
	local size = 0
	local line = self.tl:line_at_y(y)
	if self.virtualized_layout then size = self.virtualized_layout.style.size end
	if x < line.x - size / 2 or x > line.x + line.width + size / 2 then return nil end
	return (self:position_at(x, y))
end

function Editor:find_caret_position(at)
	--: is(at, Number)
	--: returns(Optional(Number), Optional(Number), Optional(Number))
	local parts = self.virtualized_layout
	if parts and not parts:is_laid_out(at) then return nil, nil, nil end
	local x, y, _, h = self.tl:caret_rect(at, "down")
	return x, y, h
end

local function unit_at(self, pos, unit)
	--: is(self, Editor)
	if unit == "word" then return self.tl:word_at(pos) end
	return self.tl:paragraph_at(pos)
end

function Editor:press(x, y, unit, extend, adds)
	--: is(unit, String)
	--: is(extend, Optional(Boolean))
	--: is(adds, Optional(Boolean))
	local comparison, hidden = self.comparison, hidden_at(self, y)
	if comparison and hidden then
		self.pressed = nil
		return comparison:show_unchanged_run(hidden)
	end
	if self:is_in_base(x) then
		self.pressed = nil
		return press_base(self, x, y, unit, extend == true)
	end
	self.base_chosen = nil
	local folding, foldable = self.folding, unit == "char" and not extend and not adds and fold_at(self, x, y)
	if folding and foldable and folding:toggle(foldable) then
		self.pressed = nil
		return
	end
	local pos, affinity = self:position_at(x, y)
	self:drop_preedit()
	local others, s, f = {}, pos, pos
	--: is(others, List(edits.Selection))
	-- A double click has made one with its first press already.
	if adds then for i, one in ipairs(self.edited_text.selected) do if unit == "char" or i < #self.edited_text.selected then others[#others + 1] = one end end end
	if unit == "char" then
		local left = {}
		--: is(left, List(edits.Selection))
		for _, one in ipairs(others) do
			if pos < min(one.anchor, one.caret) or pos > max(one.anchor, one.caret) then left[#left + 1] = one end
		end
		if #left > 0 and #left < #others then
			self.edited_text:select_ranges(left)
			self.pressed = nil
			return
		end
		choose(self, others, extend and self.edited_text.anchor or pos, pos, affinity)
	else
		s, f = unit_at(self, pos, unit)
		if extend then s, f = min(s, self.edited_text.anchor), max(f, self.edited_text.anchor) end
		choose(self, others, s, f)
	end
	self.pressed = { unit = unit, first = s, last = f, others = others }
end

function Editor:drag(x, y)
	local p, chosen = self.pressed, self:chosen_in_base()
	if chosen then
		local _, from, to = base_at(self, x + self.base_by, y, chosen.unit)
		chosen.from, chosen.to = min(chosen.first, from), max(chosen.last, to)
		return
	end
	if not p then return end
	local pos, affinity = self:position_at(x, y)
	if p.unit == "char" then return choose(self, p.others, self.edited_text.anchor, pos, affinity) end
	local s, f = unit_at(self, pos, p.unit)
	if s < p.first then
		choose(self, p.others, p.last, s)
	else
		choose(self, p.others, p.first, max(f, p.last))
	end
end

local function right_to_left(self, one)
	--: is(self, Editor)
	--: is(one, edits.Selection)
	return self.tl:line_direction(self.tl:line_of(one.caret, one.affinity or "down")) == "rtl"
end

local function move_char(self, dir, extend)
	--: is(self, Editor)
	--: is(dir, Number)
	--: is(extend, Optional(Boolean))
	move(self, extend, function(one)
		if one.anchor ~= one.caret and not extend then
			return ((dir > 0) ~= right_to_left(self, one) and max or min)(one.anchor, one.caret), "down"
		end
		return self.tl:move_visual(one.caret, one.affinity or "down", dir)
	end)
end

function Editor:move_left(extend) move_char(self, -1, extend) end

function Editor:move_right(extend) move_char(self, 1, extend) end

local function move_word(self, dir, extend)
	--: is(self, Editor)
	--: is(extend, Optional(Boolean))
	move(self, extend, function(one) return self.tl:move_word(one.caret, right_to_left(self, one) and -dir or dir, "end"), "down" end)
end

function Editor:move_word_left(extend) move_word(self, -1, extend) end

function Editor:move_word_right(extend) move_word(self, 1, extend) end

function Editor:move_lines(n, extend)
	--: is(extend, Optional(Boolean))
	self:drop_preedit()
	local all = {}
	--: is(all, List(edits.Selection))
	for i, one in ipairs(self.edited_text.selected) do
		local pos, affinity, goal = self:beside(one, n)
		if not pos then pos = n < 0 and 0 or self.edited_text:length() end
		all[i] = { anchor = extend and one.anchor or pos, caret = pos, affinity = affinity, preferred_x = goal }
	end
	self.edited_text:select_ranges(all)
end

-- The place n lines below a caret (negative: above), or nil if there is none; its affinity; and the x that it keeps.
function Editor:beside(one, n)
	--: is(one, edits.Selection)
	--: is(n, Number)
	--: returns(Optional(Number), String, Number)
	local tl, affinity = self.tl, one.affinity or "down"
	local goal = one.preferred_x or (tl:caret_rect(one.caret, affinity))
	local line = tl:line_from(one.caret, affinity, n)
	if not line then return nil, "down", goal end
	local pos, other = tl:hit_line(line, goal)
	return pos, other, goal
end

function Editor:move_line_start(extend)
	move(self, extend, function(one)
		local pos, affinity = self.tl:line_bounds(one.caret, one.affinity or "down")
		return pos, affinity
	end)
end

function Editor:move_line_end(extend)
	move(self, extend, function(one)
		local _, _, pos, affinity = self.tl:line_bounds(one.caret, one.affinity or "down")
		return pos, affinity
	end)
end

function Editor:move_start(extend) move(self, extend, function() return 0, "down" end) end

function Editor:move_end(extend) move(self, extend, function() return self.edited_text:length(), "down" end) end

function Editor:add_caret(dir)
	--: is(dir, Number)
	if not self.edited_text.multiline then return end
	self:drop_preedit()
	local all = self.edited_text:list_selections_in_order()
	local outer = dir < 0 and all[1] or all[#all]
	if not outer then return end
	local pos, affinity, goal = self:beside(outer, dir)
	if not pos then return end
	local with = {}
	--: is(with, List(edits.Selection))
	for i, one in ipairs(self.edited_text.selected) do with[i] = one end
	with[#with + 1] = { anchor = pos, caret = pos, affinity = affinity, preferred_x = goal }
	self.edited_text:select_ranges(with)
end

-- The first place at or after `from` where this text is; is_word: not within a longer word.
local function next_same(content, text, from, is_word)
	--: is(content, pieces.PieceTree); is(text, String); is(from, Number); is(is_word, Boolean)
	--: returns(Optional(Number))
	local at = pieces.search(content, text, from)
	while at and is_word and (pieces.get_text_range(content, at - 1, at) .. " " .. pieces.get_text_range(content, at + #text, at + #text + 1)):find("[%w_\128-\255]") do
		at = pieces.search(content, text, at + #text)
	end
	return at
end

function Editor:select_same()
	self:drop_preedit()
	local on = self.edited_text
	if on.password then return false end
	local all, is_new = {}, false
	--: is(all, List(edits.Selection))
	for i, one in ipairs(on.selected) do
		all[i] = one
		if one.anchor == one.caret then
			local from, to = self.tl:word_at(one.caret)
			if from < to then all[i], is_new = { anchor = from, caret = to }, true end
		end
	end
	if is_new then
		on:select_ranges(all)
		self.words_selected = on.selected
		return true
	end
	local is_word = self.words_selected == on.selected
	local main = on.selected[#on.selected]
	if not main or main.anchor == main.caret then return false end
	local text, from = on:get_text_range(min(main.anchor, main.caret), max(main.anchor, main.caret)), max(main.anchor, main.caret)
	local taken = {}
	--: is(taken, Set(Number))
	for _, one in ipairs(on.selected) do taken[min(one.anchor, one.caret)] = true end
	-- From the main one on, and from the start again.
	local at = next_same(on.content, text, from, is_word)
	while at and taken[at] do at = next_same(on.content, text, at + #text, is_word) end
	if not at then
		at = next_same(on.content, text, 0, is_word)
		while at and taken[at] do at = next_same(on.content, text, at + #text, is_word) end
	end
	if not at then return false end
	all[#all + 1] = { anchor = at, caret = at + #text }
	on:select_ranges(all)
	if is_word then self.words_selected = on.selected end
	return true
end

function Editor:select_all_same()
	self:drop_preedit()
	local on = self.edited_text
	local from, to = on:selection()
	if on.password then return end
	local is_word = from == to or self.words_selected == on.selected
	if from == to then from, to = self.tl:word_at(on.caret) end
	if from == to then return end
	local text, all = on:get_text_range(from, to), {}
	--: is(all, List(edits.Selection))
	local at = next_same(on.content, text, 0, is_word)
	while at do
		if at ~= from then all[#all + 1] = { anchor = at, caret = at + #text } end
		at = next_same(on.content, text, at + #text, is_word)
	end
	all[#all + 1] = { anchor = from, caret = to }
	on:select_ranges(all)
end

-- Editing ---------------------------------------------------------------------

function Editor:delete(direction, unit)
	--: is(direction, Number)
	if not self.edited_text.can_change then return end
	self:drop_preedit()
	local on = self.edited_text
	for _, one in ipairs(on.selected) do if one.anchor ~= one.caret then return on:replace_selections({ "" }, "delete") end end
	local parts, after, shift, main = {}, {}, 0, on.caret
	--: is(parts, List(edits.TextReplacement))
	--: is(after, List(edits.Selection))
	local last_to, main_at = 0, 1
	for _, one in ipairs(on:list_selections_in_order()) do
		local to = unit == "word" and self.tl:move_word(one.caret, direction, "end") or self.tl:move_logical(one.caret, direction)
		-- What two of them reach goes once.
		local from, upto = max(last_to, min(to, one.caret)), max(to, one.caret)
		if from < upto then parts[#parts + 1] = { pos = from, removed = on:get_text_range(from, upto), inserted = "" } end
		after[#after + 1] = { anchor = from - shift, caret = from - shift }
		if one.caret == main then main_at = #after end
		shift, last_to = shift + max(0, upto - from), max(last_to, upto)
	end
	local last = after[main_at]
	if #parts == 0 or not last then return end
	table.remove(after, main_at)
	after[#after + 1] = last
	on:replace_ranges(parts, direction < 0 and "delete_before" or "delete_after", after)
end

-- Input methods -----------------------------------------------------------------

function Editor:drop_preedit()
	local pe = self.preedit
	if not pe then return end
	self.preedit = nil
	self.tl:replace(self.edited_text.caret, self.edited_text.caret + #pe.text, "")
end

function Editor:ime(e)
	--: is(e, Update)
	if not self.edited_text.can_change then return end
	self:drop_preedit()
	local deletion, composed = e.delete, e.preedit
	if deletion then
		local a, b = self.edited_text:selection()
		local from = boundary_before(self.edited_text.content, a - deletion.before_length)
		local to = boundary_after(self.edited_text.content, b + deletion.after_length)
		if from < a or to > b then
			local shift = from - a
			self.edited_text:replace(from, to, self.edited_text:get_text_range(a, b), "ime", self.edited_text.anchor + shift, self.edited_text.caret + shift)
		end
	end
	if e.commit and e.commit ~= "" then self.edited_text:compose(e.commit) end
	if composed and composed.text ~= "" then
		self.edited_text:compose("")
		-- The input method's text as it is shown, up to position i of it.
		local function upto(i)
			local text = composed.text:sub(1, boundary_before(pieces.from_text(composed.text), i))
			return self.edited_text.multiline and text or one_line(text)
		end
		local segments = {}
		--: is(segments, List(Clause))
		for i, clause in ipairs(composed.segments or {}) do
			segments[i] = { start = #upto(clause.start), finish = #upto(clause.finish), style = clause.style }
		end
		local text, cursor = upto(#composed.text), composed.cursor_begin
		self.preedit = { text = text, cursor = cursor and #upto(cursor), segments = segments }
		self.tl:replace(self.edited_text.caret, self.edited_text.caret, text)
	end
end

return M
