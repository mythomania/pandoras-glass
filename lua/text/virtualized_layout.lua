-- The layout of a text of any length: only what is near the viewport is laid out, and the height of the rest is estimated. It answers the same
-- questions as text.layout, about positions anywhere in the text.
--
--   long.new(content, style, before) -> all. content: from text.piece_tree; style: text.layout's. before: another layout of the same text, whose
--     scroll position it takes over, or nil
--   all.seen: a text.layout of what is near the viewport, to be drawn from: its lines, sizes and coordinates. Always the same table; its lines
--     and their indices change with show, replace and set_width
--   all:show(top, bottom) -> by: lays out this part and as much again on both sides. y coordinates are corrected as soon as real heights replace estimated
--     ones above them: by is how far the content has moved down since the last call, so whoever scrolls it moves the viewport down as much
--     all:top() -> Top: the first visible line and how far it begins below the top of what was shown last. all:begin_at(top): the next call of show scrolls there, whatever it's called with.
--     A place in pixels isn't the same one in another layout of the text, as most heights are estimated
--   all:height(): of the whole text, partly estimated
--   all:replace(from, to, text), all:set_width(width): the first visible line stays where it is, except for what show then returns
--   all:line_number(at): of the line with the byte at `at`, from 1
--   all.emphasis(from, to) -> which bytes between these are bold or italic, in order; nil until somebody sets it. all:emphasize(): that says something else now
--
--   all:set_rows(rows): what isn't text but takes room between paragraphs, and what is hidden. Row: height, in place of the paragraphs from the byte `from` to before `to`; with from == to it only
--     stands above the paragraph there. name: for whoever set them. In order, and not overlapping; both ends have to be starts of paragraphs, or the row is left out. Edits move them, and take
--     away those that they reach into. The first visible line stays where it is
--     Up and down go over hidden paragraphs, but a step by a character or a word goes into them: otherwise deleting backwards from the paragraph below would take all of them
--   all:rows_between(top, bottom) -> { row, y } of those that are visible there
--   all:y_at(at): where the paragraph that begins at the byte `at` begins, below the rows above it; at the end of a text without a line break there, where the last one ends. Estimated where nothing is laid out
--   all:above(at): how high the rows right above that paragraph are
--   all:is_hidden(at): whether the byte is in a paragraph that a row stands for
--
-- Estimates come from sums over the pieces of the text (text.piece_tree), so none of this depends on how long the text is.
--
-- A paragraph of more than LONG bytes is laid out in chunks, which are cut where a line may break; so a line can end early at a cut, and bidi
-- reordering ends there. Where the cuts are depends on where the paragraph was first shown.
local layout = require("text.layout")
local linebreak = require("unicode.line_breaking")
local bidi = require("unicode.bidi")
local pieces = require("text.piece_tree")
local segment = require("unicode.segmentation")
local utf8 = require("unicode.utf8")

local M = {}

--: Top = { line_start_byte = Number, offset_from_viewport_top_px = Number }

local floor, huge, max, min = math.floor, math.huge, math.max, math.min
local byte = string.byte

local LONG, CHUNK, SHORT = 6144, 4096, 1024
-- Where a chunk is cut is looked for in this many bytes.
local CUT = 1024
-- So many bytes at the start of a paragraph decide its direction and indentation.
local BEGINNING = 1024
-- Before anything was shown, or with a tiny viewport.
local LEAST_HEIGHT = 400
-- What is further than this many viewports away is dropped.
local KEPT = 4

-- Estimates -------------------------------------------------------------------

-- Of a text: how many paragraphs end in it, and for each of these widths in columns, how many lines are added by wrapping.
local COLUMNS = { 32, 64, 128, 256, 512, 1024, 2048 }

-- The last byte of a paragraph end that begins at byte i (1-based) and lies before `to`, or nil. The same ends as layout.paragraph_end's
local function end_at(text, i, to)
	--: is(text, String); is(i, Number); is(to, Number)
	--: returns(Optional(Number))
	local one = byte(text, i) or 0
	if one >= 10 and one <= 12 or one >= 28 and one <= 30 then return i end
	if one == 13 then return i < to and byte(text, i + 1) == 10 and i + 1 or i end
	if one == 0xC2 then return i < to and byte(text, i + 1) == 0x85 and i + 1 or nil end
	if one == 0xE2 and i + 1 < to and byte(text, i + 1) == 0x80 then
		local last = byte(text, i + 2)
		if last == 0xA8 or last == 0xA9 then return i + 2 end
	end
	return nil
end

local sizes = pieces.create_measure(function(text, first, to)
	--: is(text, String); is(first, Number); is(to, Number)
	local out = { 0, 0, 0, 0, 0, 0, 0, 0 } --: is(out, List(Number))
	local from, breaks = first + 1, 0
	local function add(length)
		--: is(length, Number)
		--: returns()
		for k, columns in ipairs(COLUMNS) do
			if length <= columns then break end
			out[k + 1] = (out[k + 1] or 0) + floor((length - 1) / columns)
		end
	end
	local i = from
	while i <= to do
		local one = byte(text, i) or 0
		-- Most bytes can't begin an end.
		local last = (one < 32 or one == 0xC2 or one == 0xE2) and end_at(text, i, to) or nil
		if last then
			add(last - from)
			breaks, from, i = breaks + 1, last + 1, last
		end
		i = i + 1
	end
	if breaks == 0 then
		-- Part of a longer paragraph, where rounding down would add up.
		for k, columns in ipairs(COLUMNS) do out[k + 1] = (to - first) / columns end
	else add(to - from + 1) end
	out[1] = breaks
	return out
end)

-- How many lines a text with these sizes takes at a width in columns, not counting the paragraph that ends beyond it.
local function lines_in(sums, columns)
	--: is(sums, List(Number)); is(columns, Number)
	--: returns(Number)
	local breaks, first, last = sums[1] or 0, sums[2] or 0, sums[#COLUMNS + 1] or 0
	local narrowest, widest = COLUMNS[1] or 1, COLUMNS[#COLUMNS] or 1
	if columns <= narrowest then return breaks + first * narrowest / max(1, columns) end
	if columns >= widest then return breaks + last * widest / columns end
	local k = 1
	while (COLUMNS[k + 1] or huge) <= columns do k = k + 1 end
	local a, b, more, fewer = COLUMNS[k] or 1, COLUMNS[k + 1] or 1, sums[k + 1] or 0, sums[k + 2] or 0
	-- It goes with the inverse of the width.
	return breaks + fewer + (more - fewer) * (1 / columns - 1 / b) / (1 / a - 1 / b)
end

-- Text it samples the width of a letter from.
local SAMPLE = "the quick brown fox jumps over the lazy dog, "

-- The layout ------------------------------------------------------------------

local Long = {}
Long.__index = Long

-- anchor: the first visible line begins at this byte and at y. moved: what show has yet to tell. asked: the last position looked at outside of what is seen, in `other`
--: Anchor = { at = Number, y = Number }
--: Row = { start_byte = Number, to = Number, height = Number, name = String }
--: PlacedRow = { row = Row, y = Number }
-- y: where the row begins, estimated; shift: by how much less than without rows everything after it is down.
--: KnownRow = { y = Number, shift = Number }

function M.new(content, style, before)
	--: is(content, pieces.PieceTree)
	--: is(style, layout.TextStyle)
	--: is(before, Optional(Long))
	--: returns(Long)
	local ascent, descent, line = layout.metrics(style.fonts, style.size)
	local sample = layout.new(SAMPLE:rep(4), { fonts = style.fonts, size = style.size, language = style.language })
	local other = nil --: is(other, Optional(layout.Layout))
	local anchor = { at = before and before.anchor.at or 0, y = before and before.anchor.y or 0 } --: is(anchor, Anchor)
	local width = nil --: is(width, Optional(Number))
	local emphasis = nil --: is(emphasis, Optional(Function({ Number, Number }, { List(layout.Emphasis) })))
	local rows, known_rows, spare = {}, nil, {}
	--: is(rows, List(Row)); is(known_rows, Optional(List(KnownRow))); is(spare, Map(Number, layout.Para))
	local wanted = nil --: is(wanted, Optional(Top))
	return setmetatable({ content = content, wanted = wanted, over = 0, rows = rows, known_rows = known_rows, spare = spare, emphasis = emphasis, style = style, viewport_layout = layout.create_partial_layout(style), other = other, asked = 0, width = width,
		line_height = line or ascent + descent, letter = sample:intrinsic_width() / (#SAMPLE * 4 - 1), anchor = anchor, moved = 0, high = LEAST_HEIGHT }, Long)
end

local function estimate(self, sums)
	--: is(self, Long); is(sums, List(Number))
	--: returns(Number)
	local width = self.width
	if not width then return (sums[1] or 0) * self.line_height end
	return floor(lines_in(sums, max(1, floor(width / self.letter)))) * self.line_height
end

local function y_without_rows(self, at)
	--: is(self, Long); is(at, Number)
	--: returns(Number)
	if at <= 0 then return 0 end
	return estimate(self, pieces.get_measured_values_before(self.content, at, sizes))
end

local function rows_known(self)
	--: is(self, Long)
	--: returns(List(KnownRow))
	local known = self.known_rows
	if known then return known end
	local out, shift = {}, 0 --: is(out, List(KnownRow))
	for i, row in ipairs(self.rows) do
		local from = y_without_rows(self, row.start_byte)
		local y = from - shift
		shift = shift + (row.to > row.start_byte and y_without_rows(self, row.to) - from or 0) - row.height
		out[i] = { y = y, shift = shift }
	end
	self.known_rows = out
	return out
end

-- The last of the rows for which is_before(index) holds, 0 for none; it holds for all before that one.
local function last_row(self, is_before)
	--: is(self, Long); is(is_before, Function({ Number }, { Boolean }))
	--: returns(Number)
	local low, high = 0, #self.rows
	while low < high do
		local half = floor((low + high + 1) / 2)
		if is_before(half) then low = half else high = half - 1 end
	end
	return low
end

-- The estimated y of what is at a byte, or of the row that stands above it.
local function y_of(self, at)
	--: is(self, Long); is(at, Number)
	--: returns(Number)
	local rows = self.rows
	if #rows == 0 then return y_without_rows(self, at) end
	local index = last_row(self, function(i) local row = rows[i] return row ~= nil and row.start_byte < at end)
	local row, known = rows[index], rows_known(self)[index]
	if not row or not known then return y_without_rows(self, at) end
	if at < row.to then return known.y end
	return y_without_rows(self, at) - known.shift
end

-- How many paragraphs end before `at`.
local function ends_before(self, at)
	--: is(self, Long); is(at, Number)
	--: returns(Number)
	local ends = pieces.get_measured_values_before(self.content, at, sizes)[1] or 0
	if pieces.get_text_range(self.content, at - 1, at + 1) == "\r\n" then return ends - 1 end
	return ends
end

-- Where the paragraph with the byte at `at` begins; and where the one that begins at or before `at` ends, after its break.
local function paragraph_start(self, at)
	--: is(self, Long); is(at, Number)
	--: returns(Number)
	local ends = ends_before(self, at)
	if ends == 0 then return 0 end
	local piece, start, before = pieces.get_first_matching_piece(self.content, sizes, function(sum) return (sum[1] or 0) >= ends end)
	local from = 1
	for _ = 1, ends - (before[1] or 0) do from = (layout.paragraph_end(piece, from) or #piece) + 1 end
	return min(at, start + from - 1)
end

local function paragraph_finish(self, at)
	--: is(self, Long); is(at, Number)
	--: returns(Number)
	local content = self.content
	local near = pieces.get_text_range(content, at, at + CUT)
	local found = layout.paragraph_end(near, 1)
	-- What looks like CR at the end may be CR LF.
	if found and found < #near then return at + found end
	local ends = ends_before(self, at)
	if ends >= (pieces.get_measured_values(content, sizes)[1] or 0) then return content.byte_count end
	local piece, start, before = pieces.get_first_matching_piece(content, sizes, function(sum) return (sum[1] or 0) > ends end)
	local from = 1
	for _ = 1, ends + 1 - (before[1] or 0) do from = (layout.paragraph_end(piece, from) or #piece) + 1 end
	return start + from - 1
end

-- The last place in the CUT bytes before `at` where a line may break, or at least a grapheme ends.
local function cut_before(self, at)
	--: is(self, Long); is(at, Number)
	--: returns(Number)
	local text, from = pieces.get_text_range(self.content, at - CUT, at), at - CUT
	local skipped = #(text:match("^[\128-\191]*") or "")
	if skipped <= 3 then text, from = text:sub(skipped + 1), from + skipped end
	local points, starts = utf8.decode_lossy(text)
	local breaks, graphemes = linebreak.find_line_breaks(points), segment.find_grapheme_cluster_boundaries(points)
	-- The last code point may be cut in half.
	for k = #points - 2, 1, -1 do
		if breaks[k] == linebreak.BREAK_OPPORTUNITY then return from + (starts[k + 1] or 0) end
	end
	for k = #points - 2, 1, -1 do
		if graphemes[k] then return from + (starts[k + 1] or 0) end
	end
	return at
end

-- Where the block that begins at `from` ends. known: places where others begin already, in order.
local function block_end(self, from, known)
	--: is(self, Long); is(from, Number); is(known, List(Number))
	--: returns(Number)
	local finish = paragraph_finish(self, from)
	if finish - from <= LONG then return finish end
	for _, one in ipairs(known) do
		if one > from + SHORT and one <= from + LONG then return one end
	end
	return cut_before(self, from + CHUNK)
end

-- Where the block begins that ends at `to`.
local function block_start(self, to)
	--: is(self, Long); is(to, Number)
	--: returns(Number)
	local start = paragraph_start(self, to - 1)
	if to - start <= LONG then return start end
	return cut_before(self, to - CHUNK)
end

-- In the paragraph or chunk from `from` to `to`, from its start.
local function emphasis_in(self, from, to)
	--: is(self, Long); is(from, Number); is(to, Number)
	--: returns(List(layout.Emphasis))
	local emphasis, out = self.emphasis, {} --: is(out, List(layout.Emphasis))
	if not emphasis then return out end
	for _, one in ipairs(emphasis(from, to)) do
		local a, b = max(one.start_byte, from), min(one.end_byte, to)
		if a < b then out[#out + 1] = { start_byte = a - from, end_byte = b - from, font_style = one.font_style } end
	end
	return out
end

local function is_same_emphasis(some, others)
	--: is(some, List(layout.Emphasis)); is(others, List(layout.Emphasis))
	--: returns(Boolean)
	if #some ~= #others then return false end
	for i, one in ipairs(some) do
		local other = others[i]
		if not other or one.start_byte ~= other.start_byte or one.end_byte ~= other.end_byte or one.font_style ~= other.font_style then return false end
	end
	return true
end

-- The rows that end where the paragraph at `at` begins: how high they are, and how many bytes are hidden there.
local function rows_above(self, at)
	--: is(self, Long); is(at, Number)
	--: returns(Number, Number)
	local rows = self.rows
	if #rows == 0 then return 0, 0 end
	local index = last_row(self, function(i) local row = rows[i] return row ~= nil and row.to <= at end)
	local height, from, row = 0, at, rows[index]
	while row and row.to == from do
		height, from, index = height + row.height, row.start_byte, index - 1
		row = rows[index]
	end
	return height, at - from
end

-- Where the next paragraph that isn't hidden begins, if the one before it ends at `at`.
local function after_rows(self, at)
	--: is(self, Long); is(at, Number)
	--: returns(Number)
	local rows = self.rows
	if #rows == 0 then return at end
	local index = last_row(self, function(i) local row = rows[i] return row ~= nil and row.start_byte < at end)
	local row = rows[index]
	if row and row.to > at then at = row.to end
	row = rows[index + 1]
	while row and row.start_byte == at do
		at, index = row.to, index + 1
		row = rows[index + 1]
	end
	return at
end

local function make(self, from, to, reused)
	--: is(self, Long); is(from, Number); is(to, Number); is(reused, Optional(layout.Para))
	--: returns(layout.Para)
	local above, skipped = rows_above(self, from)
	local spare = self.spare[from]
	if spare and #spare.text == to - from then
		spare.above, spare.skipped = above, skipped
		return spare
	end
	local start, begun, style = paragraph_start(self, from), nil, self.viewport_layout.style
	--: is(begun, Optional(layout.Begun))
	if start < from then
		local beginning = pieces.get_text_range(self.content, start, min(from, start + BEGINNING))
		begun = { rtl = bidi.resolve_paragraph((utf8.decode_lossy(beginning)), style.direction).paragraph_level % 2 == 1, indent = style.hangs and layout.indent_of(beginning, style) or 0 }
	end
	local par = layout.paragraph(pieces.get_text_range(self.content, from, to), style, reused, begun, emphasis_in(self, from, to))
	par.above, par.skipped = above, skipped
	return par
end

local function ends_paragraph(self, at)
	--: is(self, Long); is(at, Number)
	--: returns(Boolean)
	return at > 0 and paragraph_start(self, at) == at
end

-- Whether something follows the last paragraph of a part: there is an empty one after a break at the end.
local function has_after(self, part)
	--: is(self, Long); is(part, layout.Layout)
	--: returns(Boolean)
	local last = part.pars[#part.pars]
	if part.finish < self.content.byte_count then return true end
	return last ~= nil and last.text ~= "" and ends_paragraph(self, part.finish)
end

-- Adds blocks to a part until `above` pixels are laid out before its first block and `below` after its last, or the text ends there.
local function grow(self, part, above, below)
	--: is(self, Long); is(part, layout.Layout); is(above, Number); is(below, Number)
	--: returns(Boolean)
	local width, is_other = self.width or huge, false
	local pars = part.pars
	while below > 0 and has_after(self, part) do
		local from = after_rows(self, part.finish)
		local to = block_end(self, from, {})
		local par = make(self, from, to, nil)
		par:layout(width)
		pars[#pars + 1], part.finish, below, is_other = par, to, below - par.height - par.above, true
	end
	local before = {} --: is(before, List(layout.Para))
	while above > 0 and part.from_byte > 0 do
		local from = block_start(self, part.from_byte)
		local par = make(self, from, part.from_byte, nil)
		par:layout(width)
		before[#before + 1], part.from_byte, above, is_other = par, from - par.skipped, above - par.height - par.above, true
	end
	if #before > 0 then
		local all = {} --: is(all, List(layout.Para))
		for i = #before, 1, -1 do all[#all + 1] = before[i] end
		for _, one in ipairs(pars) do all[#all + 1] = one end
		part.pars = all
	end
	return is_other
end

local function place(self, part)
	--: is(self, Long); is(part, layout.Layout)
	--: returns()
	part.from_y = y_of(self, part.from_byte)
	part:assemble()
end

-- Has a part begin with the block that has the byte at `at`.
local function begin(self, part, at)
	--: is(self, Long); is(part, layout.Layout); is(at, Number)
	--: returns()
	at = max(0, min(at, self.content.byte_count))
	local start = paragraph_start(self, at)
	start = after_rows(self, start)
	at = max(at, start)
	local finish = paragraph_finish(self, start)
	if finish - start > LONG then
		if at - start > SHORT then start = cut_before(self, at) end
		finish = block_end(self, start, {})
	end
	local par = make(self, start, finish, nil)
	par:layout(self.width or huge)
	part.pars, part.from_byte, part.finish = { par }, start - par.skipped, finish
end

local function holds(part, at)
	--: is(part, layout.Layout); is(at, Number)
	--: returns(Boolean)
	return #part.pars > 0 and at >= part.from_byte and at <= part.finish
end

-- The y of the anchor has changed with what is above it.
local function settle(self)
	--: is(self, Long)
	--: returns()
	local seen, anchor = self.viewport_layout, self.anchor
	if not holds(seen, anchor.at) then return end
	local y = seen:line_of(anchor.at, "down").top
	self.moved, anchor.y = self.moved + y - anchor.y, y
end

-- Drops blocks at the ends of a part that are further than this from y.
local function trim(self, part, y, far)
	--: is(self, Long); is(part, layout.Layout); is(y, Number); is(far, Number)
	--: returns()
	local pars = part.pars
	local kept = {} --: is(kept, List(layout.Para))
	for _, one in ipairs(pars) do
		if one.top + one.height >= y - far and one.top - one.above <= y + far then kept[#kept + 1] = one end
	end
	local first = kept[1]
	if not first or #kept == #pars then return end
	part.pars, part.from_byte = kept, first.start - first.skipped
	place(self, part)
	settle(self)
end

-- The byte at about this estimated y.
local function byte_at(self, y)
	--: is(self, Long); is(y, Number)
	--: returns(Number)
	if y <= 0 then return 0 end
	local rows, shifts, least, most = self.rows, rows_known(self), 0, self.content.byte_count
	local index = last_row(self, function(i) local one = shifts[i] return one ~= nil and one.y <= y end)
	local row, known, next_row = rows[index], shifts[index], rows[index + 1]
	if row and known then
		if y < known.y + row.height then return row.to end
		y, least = y + known.shift, row.to
	end
	if next_row then most = max(least, next_row.start_byte - 1) end
	local piece, start, before = pieces.get_first_matching_piece(self.content, sizes, function(sum) return estimate(self, sum) > y end)
	local above = estimate(self, before)
	local with = estimate(self, pieces.get_measured_values_before(self.content, start + #piece, sizes))
	local part = with > above and min(1, (y - above) / (with - above)) or 0
	return max(least, min(most, start + floor(#piece * part)))
end

local function near(self, at)
	--: is(self, Long); is(at, Number)
	--: returns(layout.Layout)
	for _, part in ipairs({ self.viewport_layout, self.other or self.viewport_layout }) do
		if holds(part, at) then
			local index = part:par_at(at).index
			if (index > 1 or part.from_byte == 0) and (index < #part.pars or not has_after(self, part)) then return part end
		end
	end
	local part = layout.create_partial_layout(self.style)
	part.max_width = self.width or huge
	begin(self, part, at)
	grow(self, part, 1, 1)
	place(self, part)
	self.other, self.asked = part, at
	return part
end

function Long:show(top, bottom)
	--: is(top, Number); is(bottom, Number)
	--: returns(Number)
	local wanted = self.wanted
	if wanted then
		self.wanted = nil
		local to = near(self, min(wanted.line_start_byte, self.content.byte_count)):line_of(min(wanted.line_start_byte, self.content.byte_count), "down").top - wanted.offset_from_viewport_top_px
		return to - top + self:show(to, to + bottom - top)
	end
	local seen, anchor, other = self.viewport_layout, self.anchor, self.other
	local high = max(bottom - top, 1)
	self.high = max(high, LEAST_HEIGHT)
	local far = self.high
	local function is_near(part, by)
		--: is(part, layout.Layout); is(by, Number)
		--: returns(Boolean)
		return #part.pars > 0 and part.from_y <= bottom + by + far and part.from_y + part.height >= top + by - far
	end
	if not is_near(seen, self.moved) then
		if other and is_near(other, 0) then
			-- It was scrolled to what somebody has looked at there, such as the caret.
			seen.pars, seen.from_byte, seen.finish = other.pars, other.from_byte, other.finish
			place(self, seen)
			local line = seen:line_of(self.asked, "down")
			anchor.at, anchor.y, self.other = line.start, line.top, nil
		else
			begin(self, seen, byte_at(self, top))
			place(self, seen)
			local line = seen:line_at_y(top)
			anchor.at, anchor.y = line.start, line.top
		end
		self.moved = 0
	end
	-- From here on all heights are real, so they are taken from the anchor.
	local before = anchor.y - self.moved
	if grow(self, seen, before - (top - far) - (anchor.y - seen.from_y), bottom + far - before - (seen.from_y + seen.height - anchor.y)) then
		place(self, seen)
		settle(self)
	end
	local by = self.moved
	if seen.height > (2 * KEPT + 1) * far then
		trim(self, seen, top + by + high / 2, KEPT * far)
		by = self.moved
	end
	local line = seen:line_at_y(top + by + 0.5)
	anchor.at, anchor.y, self.moved = line.start, line.top, 0
	self.over = line.top - top - by
	return by
end

function Long:top()
	--: returns(Top)
	return self.wanted or { line_start_byte = self.anchor.at, offset_from_viewport_top_px = self.over }
end

function Long:begin_at(top)
	--: is(top, Top)
	--: returns()
	self.wanted = top
end

function Long:height()
	local seen, content = self.viewport_layout, self.content
	if #seen.pars == 0 then self:show(0, self.high) end
	local finish = seen.from_y + seen.height
	if not has_after(self, seen) then return finish end
	return finish + y_of(self, content.byte_count + 1) - y_of(self, seen.finish) + self.line_height
end

function Long:set_width(width)
	--: is(width, Optional(Number))
	--: returns()
	if width == self.width then return end
	self.width, self.other, self.known_rows = width, nil, nil
	self.viewport_layout.max_width = width or huge
	if #self.viewport_layout.pars == 0 then return end
	place(self, self.viewport_layout)
	settle(self)
end

function Long:emphasize()
	local seen, is_other = self.viewport_layout, false
	for i, one in ipairs(seen.pars) do
		local finish = one.start + #one.text
		if not is_same_emphasis(one.emphasis, emphasis_in(self, one.start, finish)) then
			local par = make(self, one.start, finish, one)
			par:layout(self.width or huge)
			seen.pars[i], is_other = par, true
		end
	end
	if not is_other then return end
	self.other = nil
	place(self, seen)
	settle(self)
end

-- How many blocks a change lays out at once; what is beyond is laid out when it is shown.
local MOST = 200

function Long:replace(from, to, text)
	--: is(from, Number); is(to, Number); is(text, String)
	--: returns()
	local seen, anchor = self.viewport_layout, self.anchor
	local by = #text - (to - from)
	self.content, self.other = pieces.replace_text_range(self.content, from, to, text), nil
	-- The first line of all stays that, whatever is written before it.
	if anchor.at > 0 then
		if anchor.at >= to and (from < to or anchor.at > to) then anchor.at = anchor.at + by elseif anchor.at > from then anchor.at = from end
	end
	self:move_rows(from, to, by)
	if #seen.pars == 0 then return end
	if to < seen.from_byte then
		seen.from_byte, seen.finish = seen.from_byte + by, seen.finish + by
	elseif from <= seen.finish then
		local kept, old, after, known = {}, {}, {}, {}
		--: is(kept, List(layout.Para)); is(old, List(layout.Para)); is(after, List(layout.Para)); is(known, List(Number))
		for _, one in ipairs(seen.pars) do
			local finish = one.start + #one.text
			if finish < from or finish == from and one.text:sub(-1) == "\n" then kept[#kept + 1] = one
			elseif one.start > to then after[#after + 1], known[#known + 1] = one, one.start + by
			else old[#old + 1] = one end
		end
		local at = seen.from_byte
		local last_kept = kept[#kept]
		if last_kept then at = last_kept.start + #last_kept.text end
		if #kept == 0 and (from < at or pieces.get_text_range(self.content, at - 1, at + 1) == "\r\n") then
			local before = min(at, from)
			local start = paragraph_start(self, before)
			at = before - start > LONG and cut_before(self, before) or start
			local _, skipped = rows_above(self, at)
			seen.from_byte = at - skipped
		end
		local new, next_known, taken = {}, 1, {} --: is(new, List(layout.Para)); is(taken, Map(layout.Para, Boolean))
		local width = self.width or huge
		while true do
			at = after_rows(self, at)
			local finish = block_end(self, at, known)
			local content = pieces.get_text_range(self.content, at, finish)
			local is_last = finish >= from + #text
			local reused = nil --: is(reused, Optional(layout.Para))
			for _, one in ipairs(old) do
				if one.text == content and not taken[one] then
					reused = one
					break
				end
			end
			local near = reused or is_last and old[#old] or #new == 0 and old[1] or nil
			if near and taken[near] then near = nil end
			local is_same = reused and near == reused and not reused.is_continued and paragraph_start(self, at) == at and is_same_emphasis(reused.emphasis, emphasis_in(self, at, finish))
			local par = is_same and reused or make(self, at, finish, near)
			par.above, par.skipped = rows_above(self, at)
			if near then taken[near] = true end
			par:layout(width)
			new[#new + 1], at = par, finish
			while (known[next_known] or huge) < at do next_known = next_known + 1 end
			if known[next_known] == at then break end
			if is_last and next_known > #known and (at < self.content.byte_count or not ends_paragraph(self, at) or content == "") then break end
			if #new >= MOST then
				next_known = #known + 1
				break
			end
		end
		for _, one in ipairs(new) do kept[#kept + 1] = one end
		for i = next_known, #after do
			local one, start = after[i], known[i]
			if one and start then
				one.above, one.skipped = rows_above(self, start)
				kept[#kept + 1] = one
			end
		end
		seen.pars = kept
	end
	place(self, seen)
	settle(self)
	if not holds(seen, anchor.at) then
		-- What was visible is gone, and what is there now is laid out by show.
		seen.pars = {}
		begin(self, seen, anchor.at)
		place(self, seen)
		settle(self)
	end
end

-- Rows --------------------------------------------------------------------------

function Long:move_rows(from, to, by)
	--: is(from, Number); is(to, Number); is(by, Number)
	--: returns()
	self.known_rows = nil
	if #self.rows == 0 then return end
	local out = {} --: is(out, List(Row))
	local function is_start(at)
		--: is(at, Number)
		--: returns(Boolean)
		return at == 0 or ends_paragraph(self, at)
	end
	for _, one in ipairs(self.rows) do
		local moved = one.start_byte >= to and one.start_byte > from
		if moved or one.to <= from then
			local row = moved and { start_byte = one.start_byte + by, to = one.to + by, height = one.height, name = one.name } or one
			--: is(row, Row)
			-- Only near the edit a paragraph can have been joined with another.
			if (one.start_byte > to + 1 or one.to < from - 1) or is_start(row.start_byte) and is_start(row.to) then out[#out + 1] = row end
		end
	end
	self.rows = out
end

function Long:set_rows(rows)
	--: is(rows, List(Row))
	--: returns()
	local seen, anchor, valid, last, is_same = self.viewport_layout, self.anchor, {}, 0, true
	--: is(valid, List(Row))
	for _, one in ipairs(rows) do
		local is_start = (one.start_byte == 0 or ends_paragraph(self, one.start_byte)) and (one.to == one.start_byte or ends_paragraph(self, one.to))
		if is_start and one.start_byte >= last and one.to <= self.content.byte_count then
			valid[#valid + 1], last = one, one.to
			local old = self.rows[#valid]
			is_same = is_same and old ~= nil and old.start_byte == one.start_byte and old.to == one.to and old.height == one.height
		end
	end
	is_same = is_same and #valid == #self.rows
	self.rows = valid
	if is_same then return end
	self.known_rows, self.other = nil, nil
	if #seen.pars == 0 then return end
	local above, below = anchor.y - seen.from_y, seen.from_y + seen.height - anchor.y
	self.spare = {}
	for _, one in ipairs(seen.pars) do self.spare[one.start] = one end
	anchor.at = self:is_hidden(anchor.at) and after_rows(self, anchor.at) or anchor.at
	begin(self, seen, anchor.at)
	grow(self, seen, above, below)
	self.spare = {}
	place(self, seen)
	settle(self)
end

function Long:is_hidden(at)
	--: is(at, Number)
	--: returns(Boolean)
	local rows = self.rows
	local row = rows[last_row(self, function(i) local one = rows[i] return one ~= nil and one.start_byte <= at end)]
	return row ~= nil and at < row.to
end

function Long:above(at)
	--: is(at, Number)
	--: returns(Number)
	return (rows_above(self, at))
end

function Long:y_at(at)
	--: is(at, Number)
	--: returns(Number)
	local seen, above = self.viewport_layout, self:above(at)
	if #seen.pars == 0 then return y_of(self, at) + above end
	if at < seen.from_byte then return seen.from_y - (y_of(self, seen.from_byte) - y_of(self, at)) + above end
	if holds(seen, at) then
		local par = seen:par_at(at)
		if at == par.start then return par.top end
		if at == seen.finish and has_after(self, seen) then return par.top + par.height + above end
		return par.top + par.height
	end
	return seen.from_y + seen.height + y_of(self, at) - y_of(self, seen.finish) + above
end

function Long:rows_between(top, bottom)
	--: is(top, Number); is(bottom, Number)
	--: returns(List(PlacedRow))
	local out, rows = {}, self.rows --: is(out, List(PlacedRow))
	if #rows == 0 then return out end
	for _, par in ipairs(self.viewport_layout.pars) do
		if par.above > 0 and par.top > top and par.top - par.above < bottom then
			local start = par.start
			local index = last_row(self, function(i) local one = rows[i] return one ~= nil and one.to <= start end)
			local row, y, from = rows[index], par.top, start
			local found = {} --: is(found, List(PlacedRow))
			while row and row.to == from do
				y, from, index = y - row.height, row.start_byte, index - 1
				if y < bottom and y + row.height > top then found[#found + 1] = { row = row, y = y } end
				row = rows[index]
			end
			for i = #found, 1, -1 do out[#out + 1] = found[i] end
		end
	end
	return out
end

-- Positions ---------------------------------------------------------------------

-- A part in which the block with `at` and those beside it are laid out.

-- Until found(part) returns something, more is laid out in this direction, in a part of its own. nil at the end of the text.
local function further(self, at, dir, found)
	--: is(self, Long); is(at, Number); is(dir, Number); is(found, Function({ layout.Layout }, { Boolean }))
	--: returns()
	local part = near(self, at)
	while not found(part) do
		if dir > 0 and not has_after(self, part) or dir < 0 and part.from_byte == 0 then return end
		if part == self.viewport_layout then
			part = layout.create_partial_layout(self.style)
			part.max_width = self.width or huge
			begin(self, part, at)
			self.other, self.asked = part, at
		end
		grow(self, part, dir < 0 and self.high or 0, dir > 0 and self.high or 0)
		place(self, part)
	end
end

function Long:line_at_y(y)
	--: is(y, Number)
	--: returns(layout.Line)
	local seen = self.viewport_layout
	local is_above, is_below = y < seen.from_y, y >= seen.from_y + seen.height
	if #seen.pars == 0 or is_above and seen.from_byte > 0 or is_below and has_after(self, seen) then
		-- Its caller goes by the coordinates it knows; the correction is for whoever calls show next.
		local moved = self:show(y, y + self.high)
		self.moved = self.moved + moved
		y = y + moved
	end
	return seen:line_at_y(y)
end

function Long:line_of(at, affinity)
	--: is(at, Number); is(affinity, Optional(String))
	--: returns(layout.Line)
	return near(self, at):line_of(at, affinity)
end

function Long:line_from(at, affinity, n)
	--: is(n, Number)
	--: is(at, Number); is(affinity, String)
	--: returns(Optional(layout.Line))
	local line = nil --: is(line, Optional(layout.Line))
	further(self, at, n, function(part)
		line = part:line_from(at, affinity, n)
		return line ~= nil
	end)
	return line
end

function Long:line_direction(line) return self.viewport_layout:line_direction(line) end
function Long:caret_rect(at, affinity, width) return near(self, at):caret_rect(at, affinity, width) end
function Long:hit_line(line, x) return self.viewport_layout:hit_line(line, x) end
function Long:hit_test(x, y) return self.viewport_layout:hit_line(self:line_at_y(y), x) end
-- Runs this as if no paragraph were hidden.
local function unhidden(self, run)
	--: is(self, Long); is(run, Function({}, {}))
	--: returns()
	local seen, other, asked, rows, known, hides = self.viewport_layout, self.other, self.asked, self.rows, self.known_rows, false
	for _, row in ipairs(rows) do hides = hides or row.to > row.start_byte end
	if not hides then return run() end
	self.viewport_layout, self.other, self.rows, self.known_rows = layout.create_partial_layout(self.style), nil, {}, nil
	run()
	self.viewport_layout, self.other, self.asked, self.rows, self.known_rows = seen, other, asked, rows, known
end

function Long:move_logical(at, dir)
	--: is(at, Number); is(dir, Number)
	--: returns(Number)
	local found = at
	unhidden(self, function() found = near(self, at):move_logical(at, dir) end)
	return found
end

function Long:move_visual(at, affinity, dir)
	--: is(at, Number); is(affinity, String); is(dir, Number)
	--: returns(Number, String)
	local found, side = at, affinity
	unhidden(self, function() found, side = near(self, at):move_visual(at, affinity, dir) end)
	return found, side
end

function Long:line_bounds(at, affinity) return near(self, at):line_bounds(at, affinity) end
function Long:word_at(at) return near(self, at):word_at(at) end

-- Of what is seen.
function Long:selection_rects(from, to, first, last)
	--: is(from, Number); is(to, Number); is(first, Optional(Number)); is(last, Optional(Number))
	--: returns(List(layout.Rect))
	local seen = self.viewport_layout
	if min(from, to) >= seen.finish and seen.finish < self.content.byte_count or max(from, to) <= seen.from_byte then return {} end
	return seen:selection_rects(from, to, first, last)
end

function Long:move_word(at, dir, stop)
	--: is(dir, Number)
	--: is(at, Number); is(stop, String)
	--: returns(Number)
	local found = dir > 0 and self.content.byte_count or 0
	unhidden(self, function()
		further(self, at, dir, function(part)
			local word = part:word_from(at, dir, stop)
			found = word or found
			return word ~= nil
		end)
	end)
	return found
end

function Long:paragraph_at(at)
	--: is(at, Number)
	--: returns(Number, Number)
	local start = paragraph_start(self, at)
	local finish = paragraph_finish(self, start)
	local last = pieces.get_text_range(self.content, max(start, finish - 3), finish)
	for _, one in ipairs({ "\r\n$", "[\n\r\v\f\28-\30]$", "\194\133$", "\226\128[\168\169]$" }) do
		local found = last:find(one)
		if found then return start, finish - (#last - found + 1) end
	end
	return start, finish
end

-- Whether what is at `at` is laid out near the viewport, so that its coordinates aren't estimated.
function Long:is_laid_out(at)
	--: is(at, Number)
	--: returns(Boolean)
	return holds(self.viewport_layout, at)
end

function Long:line_number(at)
	--: is(at, Number)
	--: returns(Number)
	return (pieces.get_measured_values_before(self.content, at, pieces.line_and_utf16_measure)[1] or 0) + 1
end

M.Long = Long

return M
