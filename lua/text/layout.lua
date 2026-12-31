-- Text layout: a string shaped in an ordered font list at one size and
-- broken into lines no wider than a given width, with what editing and
-- input methods need from it (hit testing, carets, selection rectangles,
-- caret movement, line metrics) and what painting needs (positioned
-- glyphs per line).
--
-- Units are logical pixels, y down from the top of the first line.
-- Positions in the text are byte offsets into the UTF-8 string, from 0.
-- Caret positions are grapheme cluster boundaries (UAX #29). Where a
-- position shows in two places (the end of a wrapped line and the start
-- of the next, or a boundary between left-to-right and right-to-left
-- text), an affinity says which: "down" (the default) puts the caret at
-- the leading edge of the grapheme that starts there, "up" at the trailing
-- edge of the grapheme that ends there.
--
-- The text is laid out in paragraphs, each ending after a mandatory line
-- break (UAX #14 classes BK, CR, LF, NL; CR LF counts as one) or a bidi
-- paragraph separator (UAX #9 class B). Each is a bidi paragraph (base
-- direction from style.direction or rules P2/P3), analyzed, shaped and
-- broken into lines on its own, and kept while edits elsewhere (replace)
-- change the text around it.
--
-- Within a paragraph, text is shaped in items: maximal runs of one bidi
-- level, one script (unicode.scripts) and one face from the font
-- list. Lines break at UAX #14 opportunities. A line's piece of an item
-- reuses the item's glyphs when HarfBuzz reports the cut safe to break
-- (no UNSAFE_TO_BREAK on the cluster after it) and the piece keeps the
-- item's direction; otherwise the piece is shaped on its own, and line
-- breaking measures that shaping. Each line is reordered by rules L1-L2
-- into runs drawn left to right.
local fonts = require("text.fonts")
local bidi = require("unicode.bidi")
local linebreak = require("unicode.line_breaking")
local script = require("unicode.scripts")
local segment = require("unicode.segmentation")
local utf8 = require("unicode.utf8")

local M = {}

local floor, huge, max, min = math.floor, math.huge, math.max, math.min
local LB = linebreak.line_break_class_numbers
local ALLOWED = linebreak.BREAK_OPPORTUNITY
local EPS = 1e-6
local TAB, TAB_SPACES = 9, 8

-- x0 > x1 when there is nothing in it.
--: local Box = fonts.InkBox
--: local Face = fonts.Face
--: Fonts = { primary = Face, itemize = Method({ List(Number), Map(Number, String), List(Boolean), Optional(String) }, { List(fonts.FaceRun) }), get_emphasized_list = Method({ String }, { Fonts }), explain_face_choice = Method({ Number, Face, Optional(String) }, { fonts.FontSelectionReason }) }
-- Bytes from `from` to before `to` of a paragraph that are "bold", "italic" or "bold italic". In order, and none overlaps another.
--: Emphasis = { start_byte = Number, end_byte = Number, font_style = String }
-- stops: how far apart those of tabs are, and what is too near to one; once something was measured
--: Stops = { step = Number, near = Number, space = Number }
--: local BaseDirection = bidi.BaseDirection
--: Style = { fonts = Fonts, size = Number, direction = Optional(BaseDirection), language = Optional(String), tab = Optional(Number), hangs = Boolean, stops = Optional(Stops) }
-- Of the paragraph whose text goes on in another Para: its base direction, and the width of its indentation.
--: Begun = { rtl = Boolean, indent = Number }

-- A glyph in logical pixels, y down. cp: the code point its cluster starts
-- at, from 0 at the first one shaped. shift: how far from the pen it is
-- drawn, when it isn't there; few are, and with four fields a glyph takes 160
-- bytes rather than 256.
--: Shift = { x = Number, y = Number }
--: Glyph = { gid = Number, cp = Number, adv = Number, shift = Optional(Shift) }
-- glyphs: in visual order. unsafe: the cp of clusters before which the text
-- can't be cut without shaping both sides again.
--: Shaped = { glyphs = List(Glyph), unsafe = List(Number), width = Number }
-- Code points first to last, of one bidi level, script and face. reused:
-- whether shaped is from before an edit. is_tab: one that is as wide as where it stands says.
--: Item = { first = Number, last = Number, face = Face, level = Number, rtl = Boolean, script = Optional(String), shaped = Shaped, reused = Boolean, is_tab = Boolean }
-- Glyphs of a line from x on. first, last: the code points they show; base:
-- the one their cp counts from. All three count from the line's first.
--: GlyphRun = { face = Face, glyphs = List(Glyph), rtl = Boolean, x = Number, first_code_point_offset = Number, last_code_point_offset = Number, base = Number }
-- start, finish: byte offsets from the line's start. index: in the line, from
-- left to right.
--: Grapheme = { index = Number, start = Number, finish = Number, left = Number, right = Number, rtl = Boolean }
-- leading, trailing: those that start or finish at a byte offset.
--: Graphemes = { list = List(Grapheme), leading = Map(Number, Grapheme), trailing = Map(Number, Grapheme) }

-- The index of the first of a list from which on is_after is true, or the one
-- after the last.
local function first_where(list, is_after)
	local before, step = 0, 1
	while step <= #list do step = step * 2 end
	while step >= 1 do
		local one = list[before + step]
		if one and not is_after(one) then before = before + step end
		step = step / 2
	end
	return before + 1
end

-- The last of a list before is_after is true, or the first. There has to be
-- one.
local function last_before(list, is_after)
	local one = list[max(1, first_where(list, is_after) - 1)]
	if not one then error("nothing to find in an empty list") end
	return one
end

local function hard(c) return c == LB.BK or c == LB.CR or c == LB.LF or c == LB.NL end
local function space(c) return c == LB.SP or hard(c) end

-- Paragraphs ----------------------------------------------------------------

-- The index of the last byte of the first paragraph end at or after byte
-- i (1-based) of s, or nil: LF, VT, FF, CR, CR LF, FS, GS, RS, NEL, LS, PS.
local function break_end(s, i)
	--: is(s, String)
	--: returns(Optional(Number))
	while true do
		local j = s:find("[\n\r\v\f\28-\30\194\226]", i)
		if not j then return nil end
		local c, after = s:sub(j, j), s:sub(j + 1, j + 2)
		if c == "\r" then
			return after:sub(1, 1) == "\n" and j + 1 or j
		elseif c == "\194" then
			if after:sub(1, 1) == "\133" then return j + 1 end
		elseif c == "\226" then
			if after == "\128\168" or after == "\128\169" then return j + 2 end
		else
			return j
		end
		i = j + 1
	end
end

-- The paragraph texts of s, each with its break; the text after the last
-- break is a paragraph of its own (possibly empty) when last is true.
local function split(s, last)
	--: is(s, String)
	--: returns(List(String))
	local out, i = {}, 1
	local j = break_end(s, 1)
	while j do
		out[#out + 1] = s:sub(i, j)
		i = j + 1
		j = break_end(s, i)
	end
	if last then out[#out + 1] = s:sub(i) end
	return out
end

-- Vertical metrics of a face at size pixels per em: ascent, descent
-- (positive) and line gap.
local function metrics(face, size)
	--: is(face, Face)
	--: returns(Number, Number, Number)
	local s = size / face.units_per_em
	return face.ascender * s, -face.descender * s, face.line_gap * s
end

-- A paragraph: its text; per code point its value (cps), byte offset (offs),
-- line break class (cls), whether a line may break (brk) or a grapheme ends
-- (gb) after it, the item it is in (item_at), the advance of the cluster it
-- starts, if it does (adv), and whether cutting the text before it is unsafe
-- (unsafe); the lines for the width laid_width.
local Para = {}
Para.__index = Para

-- What drawing it takes of a line, which can also be one that something else has laid out. ascent: how far its baseline is below its top.
-- cps, first: the code points of a text that has it, and which of them is its first. fonts, language: what the fonts were chosen from.
--: DrawableLine = { glyph_runs = List(GlyphRun), ascent = Number, ink = Optional(Box), cps = List(Number), line_start_index = Number, fonts = Fonts, language = Optional(String) }
--: Line = { par = Para, cps = List(Number), fonts = Fonts, language = Optional(String), line_start_index = Number, last = Number, rstart = Number, rfinish = Number, rend = Number, width = Number, ascent = Number, descent = Number, height = Number, glyph_runs = List(GlyphRun), graphemes = Optional(Graphemes), ink = Optional(Box), hang = Number, index = Number, start = Number, finish = Number, content_end = Number, rtop = Number, top = Number, baseline = Number, x = Number }
--: extends(Line, DrawableLine)
-- A range of the code points of a line. Both offsets are inclusive, and count from the first code point of the line.
--: LineRange = { first_code_point_offset = Number, last_code_point_offset = Number }
-- A range to draw in another color.
--: ColoredRange = { first_code_point_offset = Number, last_code_point_offset = Number, color = Number }
--: extends(ColoredRange, LineRange); extends(GlyphRun, LineRange)
-- The paragraph another was edited from, and how many bytes at the start and
-- the end they share.
--: Origin = { para = Para, head = Number, tail = Number }
-- A piece shaped on its own.
--: Piece = { last = Number, item = Item, shaped = Shaped }
--: Segment = { first = Number, last = Number, is_word = Boolean }

-- The byte offset of code point k, or the text's end after the last one.
function Para:offset(k) return self.offs[k] or #self.text end

-- Shapes code points a..b with face in one direction.
function Para:shape(a, b, face, rtl, scr)
	--: is(face, Face)
	--: is(rtl, Boolean)
	--: is(scr, Optional(String))
	--: is(a, Number); is(b, Number)
	--: returns(Shaped)
	local style = self.style
	local from = self:offset(a)
	local s = style.size / face.units_per_em
	local glyphs, unsafe, width = {}, {}, 0
	--: is(glyphs, List(Glyph))
	--: is(unsafe, List(Number))
	-- Clusters run up through a..b left to right and down right to left.
	local q = rtl and b or a
	face.harfbuzz_font:shape(self.text, from, self:offset(b + 1) - from, rtl, scr, style.language,
		function(gid, cluster, advance, dx, dy, is_unsafe)
			if rtl then
				while q > a and self:offset(q) > cluster do q = q - 1 end
			else
				while q < b and self:offset(q + 1) <= cluster do q = q + 1 end
			end
			local adv = advance * s
			glyphs[#glyphs + 1] = { gid = gid, cp = q - a, adv = adv,
				shift = (dx ~= 0 or dy ~= 0) and { x = dx * s, y = -dy * s } or nil }
			if is_unsafe then unsafe[#unsafe + 1] = q - a end
			width = width + adv
		end)
	return { glyphs = glyphs, unsafe = unsafe, width = width }
end


-- HarfBuzz looks at up to 5 code points on each side of what it shapes;
-- bytes that many code points span at most.
local CONTEXT = 20

-- Lengths of the longest common prefix and suffix of strings a and b (not
-- overlapping in the shorter).
local function common(a, b)
	--: is(a, String)
	--: is(b, String)
	--: returns(Number, Number)
	local n = min(#a, #b)
	local lo, hi = 0, n
	while lo < hi do
		local mid = floor((lo + hi + 1) / 2)
		if a:sub(1, mid) == b:sub(1, mid) then lo = mid else hi = mid - 1 end
	end
	local head = lo
	lo, hi = 0, n - head
	while lo < hi do
		local mid = floor((lo + hi + 1) / 2)
		if a:sub(-mid) == b:sub(-mid) then lo = mid else hi = mid - 1 end
	end
	return head, lo
end

-- Where bytes [bs, be) of this paragraph, with the shaping context around
-- them, are the same text in the paragraph it was edited from: the offset to
-- add to get there, or nil.
function Para:unchanged(origin, bs, be)
	--: is(origin, Origin)
	--: returns(Optional(Number))
	if be + CONTEXT <= origin.head then return 0 end
	if bs - CONTEXT >= #self.text - origin.tail then return #origin.para.text - #self.text end
	return nil
end

-- The code point index of byte offset rel (one after the last at the end).
function Para:cp_index(rel)
	return first_where(self.offs, function(offset) return offset > rel end) - 1
end

-- What the item of the paragraph this was edited from that has the same text,
-- context and properties was shaped to, or nil.
function Para:reused_glyphs(first, last, face, level, scr)
	local origin = self.origin
	if not origin then return nil end
	local bs, from = self:offset(first), origin.para
	local d = self:unchanged(origin, bs, self:offset(last + 1))
	if not d then return nil end
	local old = from.item_at[from:cp_index(bs + d)]
	if old and from:offset(old.first) == bs + d and old.last - old.first == last - first
		and old.face == face and old.level == level and old.script == scr then
		return old.shaped
	end
	return nil
end

function Para:add_item(first, last, face, level, scr)
	--: is(face, Face)
	--: is(level, Number)
	--: is(scr, Optional(String))
	--: returns()
	local rtl = level % 2 == 1
	if self.cps[first] == TAB then
		local shaped = { glyphs = {}, unsafe = {}, width = 0 }
		--: is(shaped, Shaped)
		local item = { first = first, last = last, face = face, level = level, rtl = rtl, script = scr, shaped = shaped, reused = true, is_tab = true }
		--: is(item, Item)
		self.item_at[first] = item
		return
	end
	local reused = self:reused_glyphs(first, last, face, level, scr)
	local shaped = reused or self:shape(first, last, face, rtl, scr)
	local item = { first = first, last = last, face = face, level = level, rtl = rtl, script = scr, shaped = shaped,
		reused = reused ~= nil, is_tab = false }
	--: is(item, Item)
	for q = first, last do self.item_at[q] = item end
	for _, g in ipairs(shaped.glyphs) do
		local cp = first + g.cp
		self.adv[cp] = (self.adv[cp] or 0) + g.adv
	end
	for _, cp in ipairs(shaped.unsafe) do self.unsafe[first + cp] = true end
end

-- The same, with an item for each tab in between.
function Para:add_items(first, last, face, level, scr)
	--: is(face, Face)
	--: is(level, Number)
	--: is(scr, Optional(String))
	--: returns()
	local cps, from = self.cps, first
	for k = first, self.has_tabs and last or first - 1 do
		if cps[k] == TAB then
			if from < k then self:add_item(from, k - 1, face, level, scr) end
			self:add_item(k, k, self.style.fonts.primary, level, scr)
			from = k + 1
		end
	end
	if from <= last then self:add_item(from, last, face, level, scr) end
end

-- How far from the beginning of its line the text after a tab begins, if the tab begins at x: at the next stop, as in browsers (CSS Text 3,
-- 4.2) not at one that is nearer than half a digit. How far apart they are is measured in the font.
local function tab_stops(style)
	--: is(style, Style)
	--: returns(Stops)
	local stops = style.stops
	if not stops then
		local face = style.fonts.primary
		local function width(text)
			--: is(text, String)
			--: returns(Number)
			local sum = 0
			face.harfbuzz_font:shape(text, 0, #text, false, nil, style.language, function(_, _, advance) sum = sum + advance end)
			return sum * style.size / face.units_per_em
		end
		stops = { step = max(width(" ") * (style.tab or TAB_SPACES), 1), near = width("0") / 2, space = width(" ") }
		--: is(stops, Stops)
		style.stops = stops
	end
	return stops
end

local function after_tab(style, x)
	--: is(style, Style)
	--: is(x, Number)
	--: returns(Number)
	local stops = tab_stops(style)
	local stop = (floor(x / stops.step + EPS) + 1) * stops.step
	return stop - x < stops.near and stop + stops.step or stop
end

function Para:after_tab(x) return after_tab(self.style, x) end

-- The width of the spaces and tabs that text begins with.
local function indent_of(text, style)
	--: is(text, String)
	--: is(style, Style)
	--: returns(Number)
	local x = 0
	for i = 1, #text do
		local byte = text:byte(i)
		if byte == TAB then x = after_tab(style, x) elseif byte == 32 then x = x + tab_stops(style).space else break end
	end
	return x
end
M.indent_of = indent_of

-- faces, with those of the emphasized fonts where there is emphasis.
function Para:emphasized(faces, scripts)
	--: is(faces, List(fonts.FaceRun))
	--: is(scripts, Map(Number, String))
	--: returns(List(fonts.FaceRun))
	local style, chosen, by_kind = self.style, {}, {}
	--: is(chosen, Map(Number, Face))
	--: is(by_kind, Map(String, Map(Number, Face)))
	local function spread(all)
		--: is(all, List(fonts.FaceRun))
		--: returns(Map(Number, Face))
		local out = {}
		--: is(out, Map(Number, Face))
		for _, one in ipairs(all) do for k = one.first_code_point_index, one.last_code_point_index do out[k] = one.face end end
		return out
	end
	chosen = spread(faces)
	for _, one in ipairs(self.emphasis) do
		local own = by_kind[one.font_style] or spread(style.fonts:get_emphasized_list(one.font_style):itemize(self.cps, scripts, self.gb, style.language))
		by_kind[one.font_style] = own
		for k = self:cp_index(one.start_byte), min(self.n, self:cp_index(one.end_byte - 1)) do chosen[k] = own[k] or chosen[k] end
	end
	local out = {}
	--: is(out, List(fonts.FaceRun))
	for k = 1, self.n do
		local last, face = out[#out], chosen[k]
		if last and last.face == face then last.last_code_point_index = k elseif face then out[#out + 1] = { first_code_point_index = k, last_code_point_index = k, face = face } end
	end
	return out
end

-- A paragraph of text, analyzed and shaped. from: the paragraph that it was
-- edited from, whose shaping and lines it takes over where the text and its
-- context didn't change. begun: if it is the rest of a paragraph.
local function new_para(text, style, from, begun, emphasis)
	--: is(emphasis, Optional(List(Emphasis)))
	--: is(text, String)
	--: is(style, Style)
	--: is(from, Optional(Para))
	--: is(begun, Optional(Begun))
	--: returns(Para)
	local cps, offs = utf8.decode_lossy(text)
	local cls, gb = {}, segment.find_grapheme_cluster_boundaries(cps)
	for k, cp in ipairs(cps) do cls[k] = linebreak.get_line_break_class(cp) end
	local levels = bidi.resolve_paragraph(cps, begun and (begun.rtl and "rtl" or "ltr") or style.direction)
	local origin = nil
	if from then
		local head, tail = common(from.text, text)
		origin = { para = from, head = head, tail = tail }
		--: is(origin, Origin)
	end
	local item_at, adv, unsafe, pieces, emphasized = {}, {}, {}, {}, emphasis or {}
	--: is(emphasized, List(Emphasis))
	--: is(item_at, List(Item))
	--: is(adv, Map(Number, Number))
	--: is(unsafe, Map(Number, Boolean))
	--: is(pieces, Map(Number, Piece))
	local self = setmetatable({
		text = text, style = style, cps = cps, offs = offs, n = #cps, cls = cls, brk = linebreak.find_line_breaks(cps), gb = gb,
		wb = nil, segs = nil, bidi = levels, rtl = levels.paragraph_level % 2 == 1, item_at = item_at, adv = adv, unsafe = unsafe,
		pieces = pieces, origin = origin, lines = nil, laid_width = nil, line_at = nil, height = 0, intrinsic = nil,
		minimum = nil, index = 0, start = 0, top = 0, above = 0, skipped = 0, emphasis = emphasized, is_continued = begun ~= nil,
		indent = style.hangs and (begun and begun.indent or not begun and indent_of(text, style)) or 0, has_tabs = text:find("\t", 1, true) ~= nil,
	}, Para)
	-- Scripts are resolved within each run of one level, so a Common
	-- character takes the script of text in its own direction.
	local resolved, scripts = {}, {}
	--: Scripted = { first = Number, last = Number, level = Number, script = Optional(String) }
	--: is(scripts, List(Scripted))
	--: is(resolved, Map(Number, String))
	for _, run in ipairs(bidi.list_level_runs(levels, #cps)) do
		for _, r in ipairs(script.split_into_script_runs(cps, run.first_code_point_index, run.last_code_point_index)) do
			scripts[#scripts + 1] = { first = r.first_code_point_index, last = r.last_code_point_index, level = run.embedding_level, script = r.script_tag }
			for k = r.first_code_point_index, r.last_code_point_index do resolved[k] = r.script_tag end
		end
	end
	local faces = style.fonts:itemize(cps, resolved, gb, style.language)
	if #self.emphasis > 0 then faces = self:emphasized(faces, resolved) end
	local i = 1
	for _, r in ipairs(scripts) do
		local run = faces[i]
		while run and run.first_code_point_index <= r.last do
			self:add_items(max(r.first, run.first_code_point_index), min(r.last, run.last_code_point_index), run.face, r.level, r.script)
			if run.last_code_point_index > r.last then break end
			i = i + 1
			run = faces[i]
		end
	end
	return self
end

-- Whether the piece a..b of an item can use the item's glyphs: its cuts are
-- safe to break and it keeps the item's direction.
function Para:reuses(item, a, b, rtl)
	--: is(item, Item)
	--: returns(Boolean)
	return rtl == item.rtl and (a == item.first or not self.unsafe[a]) and (b == item.last or not self.unsafe[b + 1])
end

-- The piece a..b of an item shaped on its own.
function Para:shape_piece(item, a, b, rtl)
	--: is(item, Item)
	--: returns(Shaped)
	local key = a * 2 + (rtl and 1 or 0)
	local piece = self.pieces[key]
	if piece and piece.last == b and piece.item == item then return piece.shaped end
	piece = { last = b, item = item, shaped = self:shape(a, b, item.face, rtl, item.script) }
	--: is(piece, Piece)
	self.pieces[key] = piece
	return piece.shaped
end

-- The glyphs of the piece a..b of an item in direction rtl, and the code
-- point that their cp counts from.
function Para:piece(item, a, b, rtl)
	--: is(item, Item)
	--: returns(List(Glyph), Number)
	if not self:reuses(item, a, b, rtl) then return self:shape_piece(item, a, b, rtl).glyphs, a end
	local all = item.shaped.glyphs
	if a == item.first and b == item.last then return all, a end
	local first, last = a - item.first, b - item.first
	local glyphs = {}
	--: is(glyphs, List(Glyph))
	local i = first_where(all, function(g)
		if rtl then return g.cp <= last end
		return g.cp >= first
	end)
	local g = all[i]
	while g and g.cp >= first and g.cp <= last do
		glyphs[#glyphs + 1] = g
		i = i + 1
		g = all[i]
	end
	return glyphs, item.first
end

function Para:piece_width(item, a, b)
	--: is(item, Item)
	--: returns(Number)
	if not self:reuses(item, a, b, item.rtl) then return self:shape_piece(item, a, b, item.rtl).width end
	local w, adv = 0, self.adv
	for q = a, b do w = w + (adv[q] or 0) end
	return w
end

-- Width of code points s..e as a line: without the spaces and breaks at
-- its end, which hang past the width.
function Para:line_width(s, e)
	local cls = self.cls
	while e >= s and space(cls[e]) do e = e - 1 end
	local w = 0
	local item = self.item_at[s]
	while item and s <= e do
		w = item.is_tab and self:after_tab(w) or w + self:piece_width(item, s, min(e, item.last))
		s = item.last + 1
		item = self.item_at[s]
	end
	return w
end

-- The last code point of a line from s on that breaks at i, where nothing
-- before allows it: between graphemes, and after one at least.
function Para:break_word(s, i)
	local gb, e = self.gb, i - 1
	while e >= s and not gb[e] do e = e - 1 end
	if e >= s then return e end
	e = i
	while e < self.n and not gb[e] do e = e + 1 end
	return e
end

-- The last code point of the line from s on that is no wider than limit. It
-- breaks at the last opportunity that fits; spaces at its end hang; a cluster
-- wider than the limit gets a line of its own, and a word wider than it
-- breaks between graphemes.
function Para:line_end(s, limit)
	local n, adv, brk, cls, cps = self.n, self.adv, self.brk, self.cls, self.cps
	local w, e = 0, n
	-- The last opportunity, or 0.
	local allowed = 0
	for i = s, n do
		if hard(cls[i]) then break end
		if cps[i] == TAB then w = self:after_tab(w) else w = w + (adv[i] or 0) end
		if i > s and w > limit + EPS and not space(cls[i]) then
			e = allowed > 0 and allowed or self:break_word(s, i)
			break
		end
		if brk[i] == ALLOWED then allowed = i end
	end
	-- Pieces shaped on their own may be wider than the estimate.
	while limit < huge and self:line_width(s, e) > limit + EPS do
		local q = e - 1
		while q >= s and brk[q] ~= ALLOWED do q = q - 1 end
		if q < s then
			-- Without what follows, a letter can be wider: "V" before "A" stands closer.
			local last = e
			while space(cls[last]) do last = last - 1 end
			q = self:break_word(s, last)
			if q >= last then break end
		end
		e = q
	end
	return e
end

-- A line of code points s..e: runs in visual order; metrics; and byte offsets
-- in the paragraph: rstart, rfinish (after the line, including its break) and
-- rend (where its content ends, before a break). Where it is in the text is
-- set by Layout:assemble.
function Para:make_line(s, e)
	--: is(s, Number); is(e, Number)
	--: returns(Line)
	local style, cls = self.style, self.cls
	local size = style.size
	local drawn = e
	while drawn >= s and hard(cls[drawn]) do drawn = drawn - 1 end
	local ascent, descent, gap = 0, 0, 0
	local item, from = self.item_at[s], s
	if drawn < s then ascent, descent, gap = metrics(style.fonts.primary, size) end
	while item and from <= drawn do
		local a, d, g = metrics(item.face, size)
		ascent, descent, gap = max(ascent, a), max(descent, d), max(gap, g)
		from = item.last + 1
		item = self.item_at[from]
	end
	-- How wide each tab is here, which depends on what is before it in the order of the text.
	local tabs, before = {}, 0
	--: is(tabs, Map(Item, Number))
	item, from = self.item_at[s], s
	while self.has_tabs and item and from <= drawn do
		local after = item.is_tab and self:after_tab(before) or before + self:piece_width(item, from, min(drawn, item.last))
		if item.is_tab then tabs[item] = after - before end
		before, from = after, item.last + 1
		item = self.item_at[from]
	end
	local runs, pen = {}, 0
	--: is(runs, List(GlyphRun))
	for _, level in ipairs(drawn >= s and bidi.list_visual_runs_of_line(self.bidi, s, drawn) or {}) do
		local rtl = level.embedding_level % 2 == 1
		local pieces = {}
		local q = level.first_code_point_index
		item = self.item_at[q]
		while item and q <= level.last_code_point_index do
			local last = min(level.last_code_point_index, item.last)
			table.insert(pieces, rtl and 1 or #pieces + 1, { item = item, first = q, last = last })
			q = last + 1
			item = self.item_at[q]
		end
		for _, p in ipairs(pieces) do
			local tab, glyphs, base = tabs[p.item], nil, p.first
			--: is(glyphs, Optional(List(Glyph)))
			if tab then glyphs = { { gid = p.item.face.harfbuzz_font:find_glyph(32) or 0, cp = 0, adv = tab, shift = nil } }
			else glyphs, base = self:piece(p.item, p.first, p.last, rtl) end
			runs[#runs + 1] = { face = p.item.face, glyphs = glyphs, rtl = rtl, x = pen, first_code_point_offset = p.first - s,
				last_code_point_offset = p.last - s, base = base - s }
			for _, g in ipairs(glyphs) do pen = pen + g.adv end
		end
	end
	return { par = self, cps = self.cps, fonts = style.fonts, language = style.language, line_start_index = s, last = e, rstart = self:offset(s), rfinish = self:offset(e + 1),
		rend = self:offset(drawn + 1), width = self:line_width(s, e), ascent = ascent, descent = descent,
		height = ascent + descent + gap, glyph_runs = runs, graphemes = nil, ink = nil, hang = 0, index = 0, start = 0, finish = 0,
		content_end = 0, rtop = 0, top = 0, baseline = 0, x = 0 }
end

-- The clusters of a run: code points first to last from left to right.
local function clusters(run)
	--: is(run, GlyphRun)
	--: returns(List(Cluster))
	local out, current, pen = {}, nil, run.x
	--: Cluster = { cp = Number, last = Number, left = Number, right = Number }
	--: is(out, List(Cluster))
	for _, g in ipairs(run.glyphs) do
		local cp = run.base + g.cp
		if not current or current.cp ~= cp then
			-- Up to the next cluster in logical order: after it visually when
			-- left to right, before it when right to left.
			local last = current and run.rtl and current.cp - 1 or run.last_code_point_offset
			if current and not run.rtl then current.last = cp - 1 end
			local place = #out + 1
			out[place] = { cp = cp, last = last, left = pen, right = pen }
			current = out[place]
		end
		pen = pen + g.adv
		current.right = pen
	end
	return out
end

-- The graphemes of a line, made when first asked for: most lines are only
-- drawn.
local function graphemes_of(line)
	--: is(line, Line)
	--: returns(Graphemes)
	local known = line.graphemes
	if known then return known end
	local par, s = line.par, line.line_start_index
	local list, leading, trailing = {}, {}, {}
	--: is(list, List(Grapheme))
	--: is(leading, Map(Number, Grapheme))
	--: is(trailing, Map(Number, Grapheme))
	for _, run in ipairs(line.glyph_runs) do
		for _, c in ipairs(clusters(run)) do
			-- Graphemes share the cluster's width (ligatures).
			local parts, first = {}, c.cp
			for q = c.cp, c.last do
				if q == c.last or par.gb[s + q] then
					table.insert(parts, run.rtl and 1 or #parts + 1, { first = first, last = q })
					first = q + 1
				end
			end
			local w = (c.right - c.left) / #parts
			for t, part in ipairs(parts) do
				local left, right = c.left + (t - 1) * w, c.left + t * w
				if run.rtl then left, right = c.right - (#parts - t + 1) * w, c.right - (#parts - t) * w end
				local g = { index = #list + 1, start = par:offset(s + part.first) - line.rstart,
					finish = par:offset(s + part.last + 1) - line.rstart, left = left, right = right, rtl = run.rtl }
				--: is(g, Grapheme)
				list[#list + 1], leading[g.start], trailing[g.finish] = g, g, g
			end
		end
	end
	local graphemes = { list = list, leading = leading, trailing = trailing }
	--: is(graphemes, Graphemes)
	line.graphemes = graphemes
	return graphemes
end

-- The line of the paragraph this was edited from that shows the same as
-- code points s..e of this one, moved here; or nil.
function Para:reused_line(s, e, width)
	local origin = self.origin
	local old_lines = origin and origin.para.line_at
	if not origin or not old_lines or origin.para.laid_width ~= width or origin.para.rtl ~= self.rtl or origin.para.indent ~= self.indent then return nil end
	local bs, be = self:offset(s), self:offset(e + 1)
	local d = self:unchanged(origin, bs, be)
	if not d then return nil end
	local item = self.item_at[s]
	while item and item.first <= e do
		if not item.reused then return nil end
		item = self.item_at[item.last + 1]
	end
	local line = old_lines[bs + d]
	if not line or line.rfinish ~= be + d or line.last - line.line_start_index ~= e - s then return nil end
	old_lines[bs + d] = nil
	line.par, line.cps, line.fonts, line.language, line.line_start_index, line.last = self, self.cps, self.style.fonts, self.style.language, s, e
	line.rstart, line.rfinish, line.rend = bs, be, line.rend - d
	return line
end

-- How far the line from s on is from the edge: a wrapped one is indented like its paragraph, by half the width at most.
function Para:hang(s, width)
	--: is(s, Number)
	--: is(width, Number)
	--: returns(Number)
	if s == 1 and not self.is_continued then return 0 end
	return min(self.indent, width / 2)
end

-- Whether the text breaks into these lines at a width, too. Most texts are short, and were laid out without a width before
-- they got one.
function Para:breaks_alike(lines, width)
	--: is(lines, List(Line))
	--: is(width, Number)
	--: returns(Boolean)
	for _, line in ipairs(lines) do
		if self:line_end(line.line_start_index, width - self:hang(line.line_start_index, width)) ~= line.last then return false end
	end
	-- An unlimited line hangs nowhere.
	for _, line in ipairs(lines) do line.hang = self:hang(line.line_start_index, width) end
	return true
end

-- Lines for width (kept until the text breaks elsewhere).
function Para:layout(width)
	--: is(width, Number)
	--: returns(List(Line))
	local known = self.lines
	if known and (self.laid_width == width or self:breaks_alike(known, width)) then
		self.laid_width = width
		return known
	end
	local lines, line_at, top, s = {}, {}, 0, 1
	--: is(lines, List(Line))
	--: is(line_at, Map(Number, Line))
	repeat
		local hang = self:hang(s, width)
		local e = self:line_end(s, width - hang)
		local line = self:reused_line(s, e, width) or self:make_line(s, e)
		line.rtop, line.hang = top, hang
		top = top + line.height
		lines[#lines + 1], line_at[line.rstart] = line, line
		s = e + 1
	until s > self.n
	self.lines, self.laid_width, self.height, self.line_at = lines, width, top, line_at
	self.origin = nil
	return lines
end

-- Width of the paragraph on one line, without hanging spaces.
function Para:intrinsic_width()
	local w = self.intrinsic or self:line_width(1, self.n)
	self.intrinsic = w
	return w
end

-- Width of the widest piece between break opportunities.
function Para:min_width()
	local best = self.minimum
	if not best then
		best = 0
		local w = 0
		for i = 1, self.n do
			if not space(self.cls[i]) then
				if self.cps[i] == TAB then w = self:after_tab(w) else w = w + (self.adv[i] or 0) end
				best = max(best, w)
			end
			if self.brk[i] ~= linebreak.PROHIBITED_BREAK then w = 0 end
		end
		self.minimum = best
	end
	return best
end

-- Word segments (UAX #29), computed when first asked for. is_word: whether it
-- holds a code point that is a letter or number (segmentation.is_letter_or_number).
function Para:segments()
	if self.segs then return self.segs end
	local wb = segment.find_word_boundaries(self.cps)
	local out, first, is_word = {}, 1, false
	--: is(out, List(Segment))
	for k, cp in ipairs(self.cps) do
		is_word = is_word or segment.is_letter_or_number(cp)
		if wb[k] then
			out[#out + 1] = { first = first, last = k, is_word = is_word }
			first, is_word = k + 1, false
		end
	end
	self.segs = out
	return out
end

local Layout = {}
Layout.__index = Layout

local ALIGNS = { left = true, right = true, center = true, start = true, ["end"] = true }

-- Layout ----------------------------------------------------------------------

-- A layout of text. style: { fonts (text.fonts list), size
-- (pixels per em), align (where lines are in the box that set_width says:
-- "left", "right" or "center"; or "start" or "end" of their own paragraph,
-- start being the left of a left-to-right one and the right of a
-- right-to-left one, and what nil means), tab (how many spaces a tab goes at
-- most: 8 if nothing is said), hangs (wrapped lines are indented like the
-- line they belong to, where lines begin at the edge they are aligned at), direction ("ltr",
-- "rtl", or nil to take each paragraph's from its text), language (BCP 47
-- tag for shaping, or nil) }. It is laid out without a width limit until
-- set_width.
--
-- So for lines that begin at the edge where everything around the text
-- begins, whatever the text is written in: "right" where that goes from
-- right to left, else "left". The order within a line is the same with all
-- of them. As in CSS (Text 3, 6.1), a line wider than the box begins at the
-- start of its paragraph with each.
--
-- emphasis: which bytes of the text are bold or italic, in order. replace takes it away from the paragraphs that it changes.
function M.new(text, style, emphasis)
	--: is(emphasis, Optional(List(Emphasis)))
	--: is(text, String)
	--: TextStyle = { fonts = Fonts, size = Number, align = Optional(String), direction = Optional(BaseDirection), language = Optional(String), tab = Optional(Number), should_indent_wrapped_lines = Optional(Boolean) }
	--: is(style, TextStyle)
	--: returns(Layout)
	local self = M.create_partial_layout(style)
	local at, next_ = 0, 1
	for i, t in ipairs(split(text, true)) do
		local own = nil --: is(own, Optional(List(Emphasis)))
		while emphasis do
			local one = emphasis[next_]
			if not one or one.start_byte >= at + #t then break end
			local all = own or {} --: is(all, List(Emphasis))
			own = all
			all[#all + 1] = { start_byte = max(0, one.start_byte - at), end_byte = min(#t, one.end_byte - at), font_style = one.font_style }
			-- One that goes on in the next paragraph is wanted there again.
			if one.end_byte > at + #t then break end
			next_ = next_ + 1
		end
		self.pars[i] = new_para(t, self.style, nil, nil, own)
		at = at + #t
	end
	self.text = text
	self:assemble()
	return self
end

-- A layout of a part of a longer text, still empty. Whoever makes it (text.virtualized_layout) fills pars with M.paragraph, says at which byte of the text
-- and at which y the first one is (from_byte, from_y), and then calls assemble. All positions it takes and gives are those in the longer
-- text. It has no text itself, so replace can't be used.
function M.create_partial_layout(style)
	--: is(style, TextStyle)
	--: returns(Layout)
	local align = style.align or "start"
	if not ALIGNS[align] then error("text can't be aligned at " .. align, 2) end
	local own = { fonts = style.fonts, size = style.size, direction = style.direction, language = style.language, tab = style.tab,
		hangs = style.should_indent_wrapped_lines == true and align ~= "center", stops = nil }
	--: is(own, Style)
	local pars, lines = {}, {}
	--: is(pars, List(Para))
	--: is(lines, List(Line))
	return setmetatable({
		text = "", fonts = style.fonts, size = style.size, align = align, style = own, from_byte = 0, from_y = 0, finish = 0,
		pars = pars, lines = lines, max_width = huge, box = nil, width = 0, height = 0, ink_box = nil, intrinsic = nil, minimum = nil,
	}, Layout)
end

M.paragraph = new_para
M.paragraph_end = break_end

-- Lays the text out in lines no wider than width (nil: breaking only
-- where the text must break). box: how wide the box is in which they are
-- aligned, if that is another width; without either, it's the widest line.
-- Whoever makes the box as narrow as the lines came out calls this again
-- with layout.width as the box, which breaks nothing anew.
function Layout:set_width(width, box)
	--: is(width, Optional(Number))
	--: is(box, Optional(Number))
	--: returns(Layout)
	local wanted = width or huge
	if wanted ~= self.max_width then
		self.max_width, self.box = wanted, box
		self:assemble()
	elseif box ~= self.box then
		self.box, self.ink_box = box, nil
		self:align_lines()
	end
	return self
end

-- Lays the paragraphs out and places them one after another: their index in
-- self.pars, byte offsets (start) and tops, and the flat list of lines with
-- offsets in the text (start, finish, content_end), tops (top, baseline) and
-- their index in self.lines.
function Layout:assemble()
	local lines = {}
	--: is(lines, List(Line))
	local offset, top, widest = self.from_byte, self.from_y, 0
	for i, p in ipairs(self.pars) do
		offset, top = offset + p.skipped, top + p.above
		p.index, p.start, p.top = i, offset, top
		for _, line in ipairs(p:layout(self.max_width)) do
			line.start, line.finish, line.content_end = offset + line.rstart, offset + line.rfinish, offset + line.rend
			line.top = top + line.rtop
			line.baseline = line.top + line.ascent
			widest = max(widest, line.width)
			lines[#lines + 1] = line
			line.index = #lines
		end
		offset, top = offset + #p.text, top + p.height
	end
	self.lines, self.width, self.height, self.finish = lines, widest, top - self.from_y, offset
	self.ink_box, self.intrinsic, self.minimum = nil, nil, nil
	self:align_lines()
end

function Layout:align_lines()
	local box, align = self.box or self.max_width < huge and self.max_width or self.width, self.align
	for _, line in ipairs(self.lines) do
		local rtl, room = line.par.rtl, box - line.width
		if align == "center" and room > 0 then
			line.x = room / 2
		elseif align == "right" and room > 0 or align == "end" and not rtl and room > 0
			or rtl and (align == "start" or room < 0) then
			line.x = rtl and room - line.hang or room
		else
			line.x = rtl and 0 or line.hang
		end
	end
end

-- The paragraph holding byte offset pos (the last one for the end of the
-- text).
function Layout:par_at(pos)
	--: is(pos, Number)
	--: returns(Para)
	return last_before(self.pars, function(p)
		--: is(p, Para)
		return p.start > pos
	end)
end

-- Replaces bytes [a, b) of the text with s, analyzing and laying out
-- again only the paragraphs the change touches.
function Layout:replace(a, b, s)
	--: is(s, String)
	--: returns(Layout)
	local pars, old = self.pars, self.text
	local head, tail = self:par_at(a), self:par_at(b)
	-- A break inserted at a paragraph's start may join the one before (CR
	-- then LF).
	if a == head.start then head = pars[head.index - 1] or head end
	local region = old:sub(head.start + 1, a) .. s .. old:sub(b + 1, tail.start + #tail.text)
	local texts = split(region, tail.index == #pars)
	if #texts == 0 then texts = { "" } end
	local out, kept, after = {}, {}, {}
	--: is(out, List(Para))
	--: is(kept, Map(String, Para))
	--: is(after, List(Para))
	for i, p in ipairs(pars) do
		if i < head.index then
			out[#out + 1] = p
		elseif i > tail.index then
			after[#after + 1] = p
		else
			kept[p.text] = kept[p.text] or p
		end
	end
	-- What becomes of each text; those left out are new.
	local same, taken = {}, {}
	--: is(same, Map(Number, Para))
	--: is(taken, Map(Para, Boolean))
	for k, t in ipairs(texts) do
		local p = kept[t]
		if p then same[k], taken[p], kept[t] = p, true, nil end
	end
	for k, t in ipairs(texts) do
		local p = same[k]
		if not p then
			-- It takes over what it can from the old paragraph at the same end
			-- of the changed region, unless another did.
			local from = k == #texts and tail or head
			p = new_para(t, self.style, not taken[from] and from or nil, nil, nil)
			taken[from] = true
		end
		out[#out + 1] = p
	end
	for _, p in ipairs(after) do out[#out + 1] = p end
	self.text, self.pars = old:sub(1, a) .. s .. old:sub(b + 1), out
	self:assemble()
	return self
end

-- Width of the widest line when breaking only where the text must break.
function Layout:intrinsic_width()
	local w = self.intrinsic
	if not w then
		w = 0
		for _, p in ipairs(self.pars) do w = max(w, p:intrinsic_width()) end
		self.intrinsic = w
	end
	return w
end

-- Width of the widest piece between break opportunities: the narrowest
-- width the text can be laid out in without breaking inside a word.
function Layout:min_width()
	local w = self.minimum
	if not w then
		w = 0
		for _, p in ipairs(self.pars) do w = max(w, p:min_width()) end
		self.minimum = w
	end
	return w
end

-- "rtl" or "ltr": the direction of the paragraph a line is in.
function Layout:line_direction(line)
	--: is(line, Line)
	return line.par.rtl and "rtl" or "ltr"
end

-- The ascent, descent (positive) and line height of an empty line in fonts
-- (a text.fonts list) at size pixels per em.
function M.metrics(fonts, size)
	--: is(fonts, Fonts)
	--: returns(Number, Number, Number)
	local asc, desc, gap = metrics(fonts.primary, size)
	return asc, desc, asc + desc + gap
end

-- Lines and positions ---------------------------------------------------------

-- The line at y (clamped to the lines).
function Layout:line_at_y(y)
	--: is(y, Number)
	--: returns(Line)
	return last_before(self.lines, function(line)
		--: is(line, Line)
		return line.top > y
	end)
end

-- The line showing caret position pos with affinity aff.
function Layout:line_of(pos, aff)
	--: is(pos, Number); is(aff, Optional(String))
	--: returns(Line)
	local line = last_before(self.lines, function(l)
		--: is(l, Line)
		return l.start > pos
	end)
	local previous = self.lines[line.index - 1]
	if aff == "up" and pos == line.start and previous and (previous.par == line.par or line.par.is_continued) then return previous end
	return line
end

local function leading_x(g)
	--: is(g, Grapheme)
	--: returns(Number)
	return g.rtl and g.right or g.left
end
local function trailing_x(g)
	--: is(g, Grapheme)
	--: returns(Number)
	return g.rtl and g.left or g.right
end

-- x of the caret at byte offset rel from the line's start (from line.x).
local function caret_x(line, rel, aff)
	--: is(line, Line)
	--: returns(Number)
	local graphemes = graphemes_of(line)
	local lead, trail = graphemes.leading[rel], graphemes.trailing[rel]
	if trail and (aff == "up" or not lead) then return trailing_x(trail) end
	if lead then return leading_x(lead) end
	return line.par.rtl and line.width or 0
end

-- pos on line and the affinity that shows it there: the one asked for when
-- the line has the grapheme it refers to, else the other.
local function position_on(line, pos, aff)
	--: is(line, Line)
	--: is(pos, Number)
	--: is(aff, String)
	--: returns(Number, String)
	local graphemes, rel = graphemes_of(line), pos - line.start
	local lead, trail = graphemes.leading[rel], graphemes.trailing[rel]
	if aff == "up" and not trail and lead then return pos, "down" end
	if aff ~= "up" and not lead and trail and rel ~= 0 then return pos, "up" end
	return pos, aff
end

-- The caret at position pos: x, y, width (default 1), height (its line's).
function Layout:caret_rect(pos, aff, width)
	--: is(aff, Optional(String))
	--: is(width, Optional(Number))
	--: returns(Number, Number, Number, Number)
	local line = self:line_of(pos, aff)
	return line.x + caret_x(line, pos - line.start, aff), line.top, width or 1, line.height
end

-- The line n lines below the one showing pos (negative: above), or nil.
function Layout:line_from(pos, aff, n)
	--: is(pos, Number)
	--: is(aff, String)
	--: is(n, Number)
	--: returns(Optional(Line))
	return self.lines[self:line_of(pos, aff).index + n]
end

-- The caret position nearest to (x, y), and its affinity.
function Layout:hit_test(x, y)
	--: is(x, Number); is(y, Number)
	--: returns(Number, String)
	return self:hit_line(self:line_at_y(y), x)
end

-- The one on a line nearest to x.
function Layout:hit_line(line, x)
	--: is(line, Line)
	--: is(x, Number)
	--: returns(Number, String)
	local list = graphemes_of(line).list
	if #list == 0 then return line.start, "down" end
	local lx = x - line.x
	local g = last_before(list, function(one) return one.left > lx end)
	if (lx >= (g.left + g.right) / 2) ~= g.rtl then return position_on(line, line.start + g.finish, "up") end
	return position_on(line, line.start + g.start, "down")
end

--: Rect = { x = Number, y = Number, w = Number, h = Number, line = Number }

-- Adds the rectangle of a line from x on.
local function add_rect(out, line, x, w)
	--: is(out, List(Rect))
	--: is(line, Line)
	--: returns()
	out[#out + 1] = { x = x, y = line.top, w = w, h = line.height, line = line.index }
end

-- Rectangles { x, y, w, h, line } covering the text from position a to b,
-- one per stretch of adjacent graphemes on each line; a selected break
-- shows as a space's width after its line's content. With first and last,
-- only the rectangles on those lines (indices).
function Layout:selection_rects(a, b, first, last)
	--: is(first, Optional(Number))
	--: is(last, Optional(Number))
	--: returns(List(Rect))
	if a > b then a, b = b, a end
	local out = {}
	--: is(out, List(Rect))
	if a == b then return out end
	local final = last or huge
	local line = self.lines[max(first or 1, self:line_of(a, "down").index)]
	while line and line.index <= final and line.start < b do
		local list = graphemes_of(line).list
		local from, to = a - line.start, b - line.start
		local left, right = huge, -huge
		for _, g in ipairs(list) do
			if g.start >= from and g.finish <= to then
				if math.abs(g.left - right) >= EPS then
					if left <= right then add_rect(out, line, line.x + left, right - left) end
					left = g.left
				end
				right = g.right
			end
		end
		if left <= right then add_rect(out, line, line.x + left, right - left) end
		if line.content_end < line.finish and a <= line.content_end and b > line.content_end then
			local w, leftmost = self.size / 3, list[1]
			add_rect(out, line, line.par.rtl and line.x + (leftmost and leftmost.left or 0) - w or line.x + line.width, w)
		end
		line = self.lines[line.index + 1]
	end
	return out
end

-- Movement --------------------------------------------------------------------

-- The position one grapheme from pos in logical order (dir 1 or -1).
function Layout:move_logical(pos, dir)
	--: is(pos, Number)
	--: returns(Number)
	if dir > 0 and pos >= self.finish then return self.finish end
	if dir < 0 and pos <= 0 then return 0 end
	local p = self:par_at(dir < 0 and pos - 1 or pos)
	local gb, k = p.gb, p:cp_index(pos - p.start)
	if dir > 0 then
		repeat k = k + 1 until k > p.n or gb[k - 1]
	else
		k = max(k - 1, 1)
		while k > 1 and not gb[k - 1] do k = k - 1 end
	end
	return p.start + p:offset(k)
end

-- Line l's position at its logical end: where the caret goes for End.
local function line_end(line)
	--: is(line, Line)
	return line.content_end, line.content_end == line.finish and "up" or "down"
end

-- The caret one grapheme to the left (dir -1) or right (dir 1) of pos on
-- the screen, crossing to the line before or after at a line's end in the
-- direction of its paragraph. Returns position and affinity.
function Layout:move_visual(pos, aff, dir)
	--: is(pos, Number)
	--: is(aff, String)
	--: returns(Number, String)
	local line = self:line_of(pos, aff)
	local graphemes, rel = graphemes_of(line), pos - line.start
	local lead, trail = graphemes.leading[rel], graphemes.trailing[rel]
	-- How many graphemes are to the left of the caret.
	local left = line.par.rtl and #graphemes.list or 0
	if trail and (aff == "up" or not lead) then
		left = trail.rtl and trail.index - 1 or trail.index
	elseif lead then
		left = lead.rtl and lead.index or lead.index - 1
	end
	local g = graphemes.list[dir > 0 and left + 1 or left]
	if g then
		if (dir > 0) ~= g.rtl then return position_on(line, line.start + g.finish, "up") end
		return position_on(line, line.start + g.start, "down")
	end
	if (dir > 0) ~= line.par.rtl then
		local after = self.lines[line.index + 1]
		if after then return after.start, "down" end
	else
		local before = self.lines[line.index - 1]
		if before then return line_end(before) end
	end
	return pos, aff
end

-- The start and end (position and affinity) of the line showing pos.
function Layout:line_bounds(pos, aff)
	local line = self:line_of(pos, aff)
	local e, ea = line_end(line)
	return line.start, "down", e, ea
end

local function segment_start(p, seg)
	--: is(p, Para)
	--: is(seg, Segment)
	--: returns(Number)
	return p.start + p:offset(seg.first)
end
local function segment_end(p, seg)
	--: is(p, Para)
	--: is(seg, Segment)
	--: returns(Number)
	return p.start + p:offset(seg.last + 1)
end

-- The next word boundary from pos in logical order. dir 1 with stop
-- "end": the end of the next word ending after pos; dir 1 with "start":
-- the start of the next word starting after pos; dir -1: the start of the
-- word starting before pos. The text's end or start when there is none.
function Layout:move_word(pos, dir, stop)
	--: is(pos, Number); is(dir, Number); is(stop, String)
	--: returns(Number)
	return self:word_from(pos, dir, stop) or dir > 0 and self.finish or self.from_byte
end

-- The same, or nil when there is none.
function Layout:word_from(pos, dir, stop)
	--: is(pos, Number)
	--: is(dir, Number); is(stop, String)
	--: returns(Optional(Number))
	local edge = dir > 0 and stop == "end" and segment_end or segment_start
	local p = self:par_at(pos)
	--: is(p, Optional(Para))
	while p do
		local before = nil
		for _, seg in ipairs(p:segments()) do
			if seg.is_word then
				local at = edge(p, seg)
				if dir > 0 and at > pos then return at end
				if at < pos then before = at end
			end
		end
		if dir < 0 and before then return before end
		p = self.pars[p.index + (dir > 0 and 1 or -1)]
	end
	return nil
end

-- The word segment (UAX #29) at pos: start and end positions. At the
-- boundary between two segments, the one after pos, unless pos ends its
-- paragraph's content.
function Layout:word_at(pos)
	--: is(pos, Number)
	--: returns(Number, Number)
	local p = self:par_at(pos)
	local k = p:cp_index(pos - p.start)
	while k > p.n or hard(p.cls[k]) do k = k - 1 end
	for _, seg in ipairs(p:segments()) do
		if k >= seg.first and k <= seg.last then return segment_start(p, seg), segment_end(p, seg) end
	end
	return pos, pos
end

-- The paragraph holding pos: its start and the end of its content (before
-- its break).
function Layout:paragraph_at(pos)
	--: is(pos, Number)
	--: returns(Number, Number)
	local p = self:par_at(pos)
	local last = p.n
	while hard(p.cls[last]) do last = last - 1 end
	return p.start, p.start + p:offset(last + 1)
end

-- Ink ---------------------------------------------------------------------------

-- The box around nothing: what others are joined with changes nothing.
local function no_box()
	--: returns(Box)
	return { x0 = huge, y0 = huge, x1 = -huge, y1 = -huge }
end

-- The ink box of a face's glyph in font units, y up.
function M.glyph_ink(face, gid)
	--: is(face, Face)
	--: is(gid, Number)
	--: returns(Box)
	local box = face.ink_box_by_glyph[gid]
	if box then return box end
	local e = face.harfbuzz_font:get_glyph_extents(gid)
	box = no_box()
	if e and e.width ~= 0 and e.height ~= 0 then
		box.x0, box.y0 = e.x_bearing, e.y_bearing + e.height
		box.x1, box.y1 = e.x_bearing + e.width, e.y_bearing
	end
	face.ink_box_by_glyph[gid] = box
	return box
end

-- The ink box of a line's glyphs from its origin (line.x, line.top): their
-- outline boxes grown by a pixel, which vertical hinting (half a pixel at
-- most) and antialiasing stay within.
function M.line_ink(line, size)
	--: is(line, DrawableLine)
	--: is(size, Number)
	--: returns(Box)
	local known = line.ink
	if known then return known end
	local x0, y0, x1, y1 = huge, huge, -huge, -huge
	for _, run in ipairs(line.glyph_runs) do
		local s, pen = size / run.face.units_per_em, run.x
		for _, g in ipairs(run.glyphs) do
			local b, shift = M.glyph_ink(run.face, g.gid), g.shift
			local x, y = pen, line.ascent
			if shift then x, y = x + shift.x, y + shift.y end
			x0, x1 = min(x0, x + b.x0 * s), max(x1, x + b.x1 * s)
			y0, y1 = min(y0, y - b.y1 * s), max(y1, y - b.y0 * s)
			pen = pen + g.adv
		end
	end
	local box = { x0 = floor(x0) - 1, y0 = floor(y0) - 1, x1 = floor(x1) + 2, y1 = floor(y1) + 2 }
	--: is(box, Box)
	line.ink = box
	return box
end

-- The ink box of all the glyphs.
function Layout:ink()
	--: returns(Box)
	local known = self.ink_box
	if known then return known end
	local box = no_box()
	for _, line in ipairs(self.lines) do
		local b = M.line_ink(line, self.size)
		box.x0, box.x1 = min(box.x0, line.x + b.x0), max(box.x1, line.x + b.x1)
		box.y0, box.y1 = min(box.y0, line.top + b.y0), max(box.y1, line.top + b.y1)
	end
	self.ink_box = box
	return box
end

return M
