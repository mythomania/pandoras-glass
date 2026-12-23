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
-- level, one script (unicode.script) and one face from the font
-- list. Lines break at UAX #14 opportunities. A line's piece of an item
-- reuses the item's glyphs when HarfBuzz reports the cut safe to break
-- (no UNSAFE_TO_BREAK on the cluster after it) and the piece keeps the
-- item's direction; otherwise the piece is shaped on its own, and line
-- breaking measures that shaping. Each line is reordered by rules L1-L2
-- into runs drawn left to right.
local bidi = require("unicode.bidi")
local linebreak = require("unicode.linebreak")
local script = require("unicode.script")
local segment = require("unicode.segment")
local utf8 = require("unicode.utf8")

local M = {}

local Layout = {}
Layout.__index = Layout

local Para = {}
Para.__index = Para

local floor, huge, max, min = math.floor, math.huge, math.max, math.min
local LB = linebreak.classes
local ALLOWED = linebreak.ALLOWED
local EPS = 1e-6

local function hard(c) return c == LB.BK or c == LB.CR or c == LB.LF or c == LB.NL end
local function space(c) return c == LB.SP or hard(c) end

-- Paragraphs ----------------------------------------------------------------

-- The index of the last byte of the first paragraph end at or after byte
-- i (1-based) of s, or nil: LF, VT, FF, CR, CR LF, FS, GS, RS, NEL, LS, PS.
local function break_end(s, i)
	while true do
		local j = s:find("[\n\r\v\f\28-\30\194\226]", i)
		if not j then return nil end
		local c = s:byte(j)
		if c == 13 then
			return s:byte(j + 1) == 10 and j + 1 or j
		elseif c <= 30 then
			return j
		elseif c == 194 then
			if s:byte(j + 1) == 0x85 then return j + 1 end
		elseif s:byte(j + 1) == 0x80 and (s:byte(j + 2) == 0xa8 or s:byte(j + 2) == 0xa9) then
			return j + 2
		end
		i = j + 1
	end
end

-- The paragraph texts of s, each with its break; the text after the last
-- break is a paragraph of its own (possibly empty) when last is true.
local function split(s, last)
	local out, i = {}, 1
	while true do
		local j = break_end(s, i)
		if not j then break end
		out[#out + 1] = s:sub(i, j)
		i = j + 1
	end
	if last then out[#out + 1] = s:sub(i) end
	return out
end

local function new_para(text)
	return setmetatable({ text = text }, Para)
end

-- Vertical metrics of a face at size pixels per em: ascent, descent
-- (positive) and line gap.
local function metrics(face, size)
	local s = size / face.units
	return face.ascender * s, -face.descender * s, face.line_gap * s
end

local scratch = { gid = {}, cluster = {}, adv = {}, dx = {}, dy = {}, unsafe = {} }

-- Shapes code points a..b of the paragraph with face in one direction
-- into a glyph list { n, gid, cp (index of the code point the cluster
-- starts at), adv, dx, dy (logical pixels, dy down), unsafe, width }, in
-- visual order.
function Para:shape_span(style, a, b, face, rtl, scr)
	local offs = self.offs
	local from = offs[a]
	local to = b < self.n and offs[b + 1] or #self.text
	face.font:shape(self.text, from, to - from, rtl, scr, style.language, scratch)
	local s = style.size / face.units
	local g = { n = scratch.n, gid = {}, cp = {}, adv = {}, dx = {}, dy = {}, unsafe = {}, width = 0 }
	local width = 0
	-- Clusters run up through a..b left to right and down right to left.
	local q = rtl and b or a
	for k = 1, scratch.n do
		local c = scratch.cluster[k]
		if rtl then
			while q > a and offs[q] > c do q = q - 1 end
		else
			while q < b and offs[q + 1] <= c do q = q + 1 end
		end
		g.gid[k] = scratch.gid[k]
		g.cp[k] = q
		local adv = scratch.adv[k] * s
		g.adv[k], g.dx[k], g.dy[k] = adv, scratch.dx[k] * s, -scratch.dy[k] * s
		g.unsafe[k] = scratch.unsafe[k]
		width = width + adv
	end
	g.width = width
	return g
end

-- Script tags HarfBuzz should guess rather than be given.
local UNRESOLVED = { Zyyy = true, Zinh = true, Zzzz = true }

-- HarfBuzz looks at up to 5 code points on each side of what it shapes;
-- bytes that many code points span at most.
local CONTEXT = 20

-- Lengths of the longest common prefix and suffix of strings a and b (not
-- overlapping in the shorter).
local function common(a, b)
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
-- them, are the same text in the paragraph it was edited from (self.from):
-- the offset to add to get there, or nil.
function Para:unchanged(bs, be)
	local f = self.from
	if not f then return nil end
	if be + CONTEXT <= f.head then return 0 end
	if bs - CONTEXT >= #self.text - f.tail then return #f.para.text - #self.text end
	return nil
end

-- The code point index of byte offset rel (n + 1 at the end).
function Para:cp_index(rel)
	local offs = self.offs
	if rel >= #self.text then return self.n + 1 end
	local lo, hi = 1, self.n
	while lo < hi do
		local mid = floor((lo + hi + 1) / 2)
		if offs[mid] <= rel then lo = mid else hi = mid - 1 end
	end
	return lo
end

-- Analyzes and shapes the paragraph: code points, line break
-- opportunities, grapheme boundaries, bidi levels, items, and per code
-- point the advance of the cluster it starts (adv) and whether breaking
-- before it is unsafe (unsafe). from: the paragraph this one was edited
-- from, whose shaping and lines are taken over where the text and its
-- context didn't change.
function Para:analyze(style, from)
	local text = self.text
	local cps, offs = utf8.decode(text)
	local n = #cps
	local cls = {}
	for k = 1, n do cls[k] = linebreak.class(cps[k]) end
	self.cps, self.offs, self.n, self.cls = cps, offs, n, cls
	self.from = nil
	if from and from.items then
		local head, tail = common(from.text, text)
		self.from = { para = from, head = head, tail = tail }
	end
	self.brk = linebreak.breaks(cps, n)
	self.gb = segment.grapheme_breaks(cps, n)
	self.wb = nil
	local para = bidi.paragraph(cps, n, style.direction)
	self.bidi, self.rtl = para, para.level % 2 == 1
	local levels = para.levels
	-- Scripts are resolved within each run of one level, so a Common
	-- character takes the script of text in its own direction.
	local scripts = {}
	local k0 = 1
	while k0 <= n do
		local k1 = k0
		while k1 < n and levels[k1 + 1] == levels[k0] do k1 = k1 + 1 end
		for _, r in ipairs(script.runs(cps, k0, k1)) do
			for k = r.first, r.last do scripts[k] = r.script end
		end
		k0 = k1 + 1
	end
	local item_scripts = {}
	for k = 1, n do item_scripts[k] = not UNRESOLVED[scripts[k]] and scripts[k] or nil end
	local faces = style.fonts:itemize(cps, n, item_scripts, self.gb, style.language)
	local items, item_at = {}, {}
	local k = 1
	while k <= n do
		local j = k
		local lv, sc, face = levels[k], scripts[k], faces[k]
		while j < n and levels[j + 1] == lv and scripts[j + 1] == sc and faces[j + 1] == face do j = j + 1 end
		local it = { first = k, last = j, face = face, level = lv, rtl = lv % 2 == 1,
			script = not UNRESOLVED[sc] and sc or nil }
		items[#items + 1] = it
		for q = k, j do item_at[q] = #items end
		k = j + 1
	end
	local adv, unsafe = {}, {}
	for q = 1, n do adv[q], unsafe[q] = 0, false end
	for _, it in ipairs(items) do
		local g = self:reused_glyphs(it)
		if g then
			it.reused = true
		else
			g = self:shape_span(style, it.first, it.last, it.face, it.rtl, it.script)
		end
		it.g = g
		for q = 1, g.n do
			local cp = g.cp[q]
			adv[cp] = adv[cp] + g.adv[q]
			if g.unsafe[q] then unsafe[cp] = true end
		end
	end
	self.items, self.item_at, self.adv, self.unsafe = items, item_at, adv, unsafe
	self.pieces = {}
	self.style = style
	self.lines, self.laid_width = nil, nil
	self.intrinsic, self.minimum = nil, nil
end

-- The glyphs of the item of the paragraph this was edited from that has
-- the same text, context and properties as it, or nil.
function Para:reused_glyphs(it)
	local bs = self.offs[it.first]
	local be = it.last < self.n and self.offs[it.last + 1] or #self.text
	local d = self:unchanged(bs, be)
	if not d then return nil end
	local from = self.from.para
	local k = from:cp_index(bs + d)
	local old = from.items[from.item_at[k]]
	if not old or from.offs[old.first] ~= bs + d or old.last - old.first ~= it.last - it.first
		or old.face ~= it.face or old.level ~= it.level or old.script ~= it.script then
		return nil
	end
	local shift = it.first - old.first
	local g = old.g
	if shift == 0 then return g end
	local cp = {}
	for q = 1, g.n do cp[q] = g.cp[q] + shift end
	return { n = g.n, gid = g.gid, cp = cp, adv = g.adv, dx = g.dx, dy = g.dy, unsafe = g.unsafe, width = g.width }
end

-- Whether the piece a..b of item it can use the item's glyphs: its cuts
-- are safe to break and it keeps the item's direction.
local function reuses(self, it, a, b, rtl)
	return rtl == it.rtl and (a == it.first or not self.unsafe[a]) and (b == it.last or not self.unsafe[b + 1])
end

-- The glyphs of the piece a..b of item it in direction rtl: a glyph list
-- and the range of its glyphs that are the piece's.
function Para:piece(it, a, b, rtl)
	local g = it.g
	if reuses(self, it, a, b, rtl) then
		if a == it.first and b == it.last then return g, 1, g.n end
		local i0, i1 = nil, 0
		for q = 1, g.n do
			local cp = g.cp[q]
			if cp >= a and cp <= b then
				i0 = i0 or q
				i1 = q
			end
		end
		return g, i0 or 1, i1
	end
	local key = a * 4 + (rtl and 2 or 0) + 1
	local cache = self.pieces[key]
	if not cache or cache.b ~= b or cache.it ~= it then
		cache = { b = b, it = it, g = self:shape_span(self.style, a, b, it.face, rtl, it.script) }
		self.pieces[key] = cache
	end
	return cache.g, 1, cache.g.n
end

function Para:piece_width(it, a, b)
	if reuses(self, it, a, b, it.rtl) then
		local w, adv = 0, self.adv
		for q = a, b do w = w + adv[q] end
		return w
	end
	return self:piece(it, a, b, it.rtl).width
end

-- Width of code points s..e as a line: without the spaces and breaks at
-- its end, which hang past the width.
function Para:line_width(s, e)
	local cls = self.cls
	while e >= s and space(cls[e]) do e = e - 1 end
	local w = 0
	local q = s
	while q <= e do
		local it = self.items[self.item_at[q]]
		local b = min(e, it.last)
		w = w + self:piece_width(it, q, b)
		q = b + 1
	end
	return w
end

-- Spans { first, last } of code points for lines no wider than width
-- (nil: unlimited). A line breaks at the last opportunity whose line
-- fits; spaces at its end hang; a cluster wider than the width gets a
-- line of its own, and a word wider than it breaks between graphemes.
function Para:break_lines(width)
	local n, adv, brk, cls, gb = self.n, self.adv, self.brk, self.cls, self.gb
	if n == 0 then return { { 1, 0 } } end
	local limit = width or huge
	local spans = {}
	local s = 1
	while s <= n do
		local w, last_ok, e = 0, nil, nil
		local i = s
		while i <= n do
			if hard(cls[i]) then
				e = n
				break
			end
			w = w + adv[i]
			if not space(cls[i]) and w > limit + EPS and i > s then
				if last_ok then
					e = last_ok
				else
					e = i - 1
					while e >= s and not gb[e] do e = e - 1 end
					if e < s then
						e = i
						while e < n and not gb[e] do e = e + 1 end
					end
				end
				break
			end
			if brk[i] == ALLOWED then last_ok = i end
			i = i + 1
		end
		e = e or n
		if width then
			-- Pieces shaped on their own may be wider than the estimate.
			while self:line_width(s, e) > limit + EPS do
				local prev
				for q = e - 1, s, -1 do
					if brk[q] == ALLOWED then
						prev = q
						break
					end
				end
				if not prev then break end
				e = prev
			end
		end
		spans[#spans + 1] = { s, e }
		s = e + 1
	end
	return spans
end

-- A line from code points s..e: glyphs (n, face, gid, gx from the line's
-- left, gy from its baseline, y down), graphemes in visual order (gs, gf:
-- their byte range from the line's start; gx0, gx1; grtl), lead and trail
-- (the visual index of the grapheme starting or ending at a byte offset
-- from the line's start), metrics, and byte offsets in the paragraph:
-- rstart, rfinish (after the line, including its break) and rend (where
-- its content ends, before a break).
function Para:make_line(s, e)
	local style, offs, n, cls = self.style, self.offs, self.n, self.cls
	local size = style.size
	local text_len = #self.text
	local drawn = e
	while drawn >= s and hard(cls[drawn]) do drawn = drawn - 1 end
	local line = {
		par = self, first = s, last = e,
		rstart = s <= n and offs[s] or text_len,
		rfinish = e < n and offs[e + 1] or text_len,
		rend = drawn < n and offs[drawn + 1] or text_len,
		width = self:line_width(s, e),
		n = 0, face = {}, gid = {}, gx = {}, gy = {},
		gs = {}, gf = {}, gx0 = {}, gx1 = {}, grtl = {}, lead = {}, trail = {},
	}
	local asc, desc, gap = 0, 0, 0
	local seen = {}
	for q = s, drawn do
		local f = self.items[self.item_at[q]].face
		if not seen[f] then
			seen[f] = true
			local a, d, l = metrics(f, size)
			asc, desc, gap = max(asc, a), max(desc, d), max(gap, l)
		end
	end
	if not next(seen) then asc, desc, gap = metrics(style.fonts.faces[1], size) end
	line.ascent, line.descent, line.height = asc, desc, asc + desc + gap
	if drawn < s then return line end
	local gb = self.gb
	local pen, count, gcount = 0, 0, 0
	local origin = line.rstart
	local function grapheme(a, b, x0, x1, rtl)
		gcount = gcount + 1
		local bs, bf = offs[a] - origin, (b < n and offs[b + 1] or text_len) - origin
		line.gs[gcount], line.gf[gcount], line.gx0[gcount], line.gx1[gcount], line.grtl[gcount] = bs, bf, x0, x1, rtl
		line.lead[bs], line.trail[bf] = gcount, gcount
	end
	for _, run in ipairs(bidi.runs(self.bidi, s, drawn)) do
		local rtl = run.level % 2 == 1
		local pieces = {}
		local q = run.first
		while q <= run.last do
			local it = self.items[self.item_at[q]]
			local b = min(run.last, it.last)
			pieces[#pieces + 1] = { it, q, b }
			q = b + 1
		end
		local from, to, step = 1, #pieces, 1
		if rtl then from, to, step = #pieces, 1, -1 end
		for p = from, to, step do
			local it, a, b = pieces[p][1], pieces[p][2], pieces[p][3]
			local g, i0, i1 = self:piece(it, a, b, rtl)
			local k = i0
			while k <= i1 do
				local c = g.cp[k]
				local x0 = pen
				local j = k
				while j <= i1 and g.cp[j] == c do
					count = count + 1
					line.face[count], line.gid[count] = it.face, g.gid[j]
					line.gx[count], line.gy[count] = pen + g.dx[j], g.dy[j]
					pen = pen + g.adv[j]
					j = j + 1
				end
				-- The cluster's code points run to the next cluster in
				-- logical order: after it visually when left to right,
				-- before it when right to left.
				local last
				if rtl then
					last = k > i0 and g.cp[k - 1] - 1 or b
				else
					last = j <= i1 and g.cp[j] - 1 or b
				end
				-- Graphemes share the cluster's width (ligatures).
				local starts = { c }
				for q2 = c, last - 1 do
					if gb[q2] then starts[#starts + 1] = q2 + 1 end
				end
				local parts = #starts
				local w = (pen - x0) / parts
				if rtl then
					for t = parts, 1, -1 do
						local gl = t < parts and starts[t + 1] - 1 or last
						grapheme(starts[t], gl, pen - t * w, pen - (t - 1) * w, true)
					end
				else
					for t = 1, parts do
						local gl = t < parts and starts[t + 1] - 1 or last
						grapheme(starts[t], gl, x0 + (t - 1) * w, x0 + t * w, false)
					end
				end
				k = j
			end
		end
	end
	line.n, line.gcount = count, gcount
	return line
end

-- The line of the paragraph this was edited from that shows the same as
-- code points s..e of this one, moved here; or nil.
function Para:reused_line(s, e, width)
	local from = self.from
	local old = from.para
	if not old.lines or old.laid_width ~= width or old.rtl ~= self.rtl then return nil end
	local n, offs = self.n, self.offs
	local bs = s <= n and offs[s] or #self.text
	local be = e < n and offs[e + 1] or #self.text
	local d = self:unchanged(bs, be)
	if not d then return nil end
	for q = s, e do
		if not self.items[self.item_at[q]].reused then return nil end
	end
	local line = old.line_at[bs + d]
	if not line or line.rfinish ~= be + d or line.last - line.first ~= e - s then return nil end
	old.line_at[bs + d] = nil
	line.par, line.first, line.last = self, s, e
	line.rstart, line.rfinish, line.rend = bs, be, line.rend - d
	return line
end

-- Lines for width (cached until the width changes).
function Para:layout(width)
	if self.lines and self.laid_width == width then return self.lines end
	local lines = {}
	local top = 0
	local line_at = {}
	for i, span in ipairs(self:break_lines(width)) do
		local line = self.from and self:reused_line(span[1], span[2], width) or self:make_line(span[1], span[2])
		line_at[line.rstart] = line
		line.rtop, line.index = top, i
		top = top + line.height
		lines[i] = line
	end
	self.lines, self.laid_width, self.height, self.line_at = lines, width, top, line_at
	self.from = nil
	return lines
end

-- Width of the paragraph on one line, without hanging spaces.
function Para:intrinsic_width()
	if not self.intrinsic then self.intrinsic = self.n > 0 and self:line_width(1, self.n) or 0 end
	return self.intrinsic
end

-- Width of the widest piece between break opportunities.
function Para:min_width()
	if not self.minimum then
		local w, best = 0, 0
		for i = 1, self.n do
			if not space(self.cls[i]) then
				w = w + self.adv[i]
				best = max(best, w)
			end
			if self.brk[i] ~= linebreak.NONE then w = 0 end
		end
		self.minimum = best
	end
	return self.minimum
end

-- Word boundaries (UAX #29), computed when first asked for.
function Para:words()
	if not self.wb then self.wb = segment.word_breaks(self.cps, self.n) end
	return self.wb
end

-- Layout ----------------------------------------------------------------------

-- A layout of text. style: { fonts (text.fonts list), size
-- (pixels per em), align ("start", "center" or "end" of each line within
-- the width given to set_width, start being the left for a left-to-right
-- paragraph and the right for a right-to-left one), direction ("ltr",
-- "rtl", or nil to take each paragraph's from its text), language (BCP 47
-- tag for shaping, or nil) }. It is laid out without a width limit until
-- set_width.
function M.new(text, style)
	local self = setmetatable({
		text = text, fonts = style.fonts, size = style.size, align = style.align or "start",
		style = { fonts = style.fonts, size = style.size, direction = style.direction, language = style.language },
	}, Layout)
	self.pars = {}
	for i, t in ipairs(split(text, true)) do
		local p = new_para(t)
		p:analyze(self.style)
		self.pars[i] = p
	end
	self:set_width(nil)
	return self
end

-- Lays the text out in lines no wider than width (nil: breaking only
-- where the text must break).
function Layout:set_width(width)
	if self.lines and width == self.max_width then return self end
	self.max_width = width
	for _, p in ipairs(self.pars) do p:layout(width) end
	self:assemble()
	return self
end

-- Places the paragraphs one after another: their byte offsets (start) and
-- tops, and the flat list of lines with offsets in the text (start,
-- finish, finish_content), tops (top, baseline) and their index in
-- self.lines (li) of their own.
function Layout:assemble()
	local lines = {}
	local offset, top, widest = 0, 0, 0
	for _, p in ipairs(self.pars) do
		p.start, p.top = offset, top
		for _, line in ipairs(p.lines) do
			line.start, line.finish, line.content_end = offset + line.rstart, offset + line.rfinish, offset + line.rend
			line.top = top + line.rtop
			line.baseline = line.top + line.ascent
			widest = max(widest, line.width)
			lines[#lines + 1] = line
			line.li = #lines
		end
		offset, top = offset + #p.text, top + p.height
	end
	self.lines, self.width, self.height = lines, widest, top
	self.ink_box, self.intrinsic, self.minimum = nil, nil, nil
	self:align_lines()
end

function Layout:align_lines()
	local box = self.max_width or self.width
	local f = self.align == "center" and 0.5 or self.align == "end" and 1 or 0
	for _, line in ipairs(self.lines) do
		local g = line.par.rtl and 1 - f or f
		line.x = g > 0 and (box - line.width) * g or 0
	end
end

-- The index of the paragraph holding byte offset pos (the last one for
-- the end of the text).
function Layout:par_index(pos)
	local pars = self.pars
	local lo, hi = 1, #pars
	while lo < hi do
		local mid = floor((lo + hi + 1) / 2)
		if pars[mid].start <= pos then lo = mid else hi = mid - 1 end
	end
	return lo
end

-- Replaces bytes [a, b) of the text with s, analyzing and laying out
-- again only the paragraphs the change touches.
function Layout:replace(a, b, s)
	local pars = self.pars
	local i, j = self:par_index(a), self:par_index(b)
	-- A break inserted at a paragraph's start may join the one before (CR
	-- then LF).
	if i > 1 and a == pars[i].start then i = i - 1 end
	local first, last = pars[i].start, pars[j].start + #pars[j].text
	local old = self.text
	local region = old:sub(first + 1, a) .. s .. old:sub(b + 1, last)
	self.text = old:sub(1, a) .. s .. old:sub(b + 1)
	local texts = split(region, j == #pars)
	if #texts == 0 then texts = { "" } end
	local reuse, taken = {}, {}
	for k = i, j do reuse[pars[k].text] = reuse[pars[k].text] or pars[k] end
	local fresh = {}
	for k, t in ipairs(texts) do
		local p = reuse[t]
		if p then
			reuse[t] = nil
			taken[p] = true
			fresh[k] = p
		end
	end
	-- New paragraphs take over what they can from the old paragraph at the
	-- same end of the changed region, unless it is kept as it is.
	for k, t in ipairs(texts) do
		if not fresh[k] then
			local from = k == #texts and pars[j] or pars[i]
			if taken[from] then from = nil end
			taken[from or false] = true
			local p = new_para(t)
			p:analyze(self.style, from)
			fresh[k] = p
		end
		fresh[k]:layout(self.max_width)
	end
	local out = {}
	for k = 1, i - 1 do out[#out + 1] = pars[k] end
	for _, p in ipairs(fresh) do out[#out + 1] = p end
	for k = j + 1, #pars do out[#out + 1] = pars[k] end
	self.pars = out
	self:assemble()
	return self
end

-- Width of the widest line when breaking only where the text must break.
function Layout:intrinsic_width()
	if not self.intrinsic then
		local w = 0
		for _, p in ipairs(self.pars) do w = max(w, p:intrinsic_width()) end
		self.intrinsic = w
	end
	return self.intrinsic
end

-- Width of the widest piece between break opportunities: the narrowest
-- width the text can be laid out in without breaking inside a word.
function Layout:min_width()
	if not self.minimum then
		local w = 0
		for _, p in ipairs(self.pars) do w = max(w, p:min_width()) end
		self.minimum = w
	end
	return self.minimum
end

-- "rtl" or "ltr": the direction of the paragraph a line is in.
function Layout:line_direction(line) return line.par.rtl and "rtl" or "ltr" end

-- The ascent, descent (positive) and line height of an empty line in fonts
-- (a text.fonts list) at size pixels per em.
function M.metrics(fonts, size)
	local asc, desc, gap = metrics(fonts.faces[1], size)
	return asc, desc, asc + desc + gap
end

-- Lines and positions ---------------------------------------------------------

-- The line at y (clamped to the lines).
function Layout:line_at_y(y)
	local lines = self.lines
	local lo, hi = 1, #lines
	while lo < hi do
		local mid = floor((lo + hi + 1) / 2)
		if lines[mid].top <= y then lo = mid else hi = mid - 1 end
	end
	return lo
end

-- The index of the line showing caret position pos with affinity aff.
function Layout:line_of(pos, aff)
	local lines = self.lines
	local lo, hi = 1, #lines
	while lo < hi do
		local mid = floor((lo + hi + 1) / 2)
		if lines[mid].start <= pos then lo = mid else hi = mid - 1 end
	end
	if aff == "up" and lo > 1 and pos == lines[lo].start and lines[lo - 1].par == lines[lo].par then
		return lo - 1
	end
	return lo
end

local function leading_x(line, g) return line.grtl[g] and line.gx1[g] or line.gx0[g] end
local function trailing_x(line, g) return line.grtl[g] and line.gx0[g] or line.gx1[g] end

-- x of the caret at byte offset rel from the line's start (from line.x).
local function caret_x(line, rel, aff)
	local lead, trail = line.lead[rel], line.trail[rel]
	if aff == "up" then
		if trail then return trailing_x(line, trail) end
		if lead then return leading_x(line, lead) end
	else
		if lead then return leading_x(line, lead) end
		if trail then return trailing_x(line, trail) end
	end
	return line.par.rtl and line.width or 0
end

-- The affinity that shows pos on line li: the one asked for when the line
-- has the grapheme it refers to, else the other.
function Layout:fix_affinity(li, pos, aff)
	local line = self.lines[li]
	local rel = pos - line.start
	if aff == "up" and not line.trail[rel] and line.lead[rel] then return "down" end
	if aff ~= "up" and not line.lead[rel] and line.trail[rel] and pos ~= line.start then return "up" end
	return aff or "down"
end

-- The caret at position pos: x, y, width (default 1), height (its line's).
function Layout:caret_rect(pos, aff, width)
	local line = self.lines[self:line_of(pos, aff)]
	return line.x + caret_x(line, pos - line.start, aff), line.top, width or 1, line.height
end

-- The caret position nearest to (x, y): position, affinity and line.
function Layout:hit_test(x, y)
	local li = self:line_at_y(y)
	local line = self.lines[li]
	local G = line.gcount or 0
	if G == 0 then return line.start, "down", li end
	local lx = x - line.x
	local g, right
	if lx < line.gx0[1] then
		g, right = 1, false
	elseif lx >= line.gx1[G] then
		g, right = G, true
	else
		local lo, hi = 1, G
		while lo < hi do
			local mid = floor((lo + hi + 1) / 2)
			if line.gx0[mid] <= lx then lo = mid else hi = mid - 1 end
		end
		g = lo
		right = lx >= (line.gx0[g] + line.gx1[g]) / 2
	end
	local base = line.start
	local pos, aff
	if right ~= line.grtl[g] then
		pos, aff = base + line.gf[g], "up"
	else
		pos, aff = base + line.gs[g], "down"
	end
	return pos, self:fix_affinity(li, pos, aff), li
end

-- Rectangles { x, y, w, h, line } covering the text from position a to b,
-- one per stretch of adjacent graphemes on each line; a selected break
-- shows as a space's width after its line's content. With first and last,
-- only the rectangles on those lines (indices).
function Layout:selection_rects(a, b, first, last)
	if a > b then a, b = b, a end
	local out = {}
	if a == b then return out end
	for li = max(first or 1, self:line_of(a, "down")), min(last or huge, #self.lines) do
		local line = self.lines[li]
		if line.start >= b then break end
		local base = line.start
		local x0, x1
		for g = 1, line.gcount or 0 do
			local gs, gf = base + line.gs[g], base + line.gf[g]
			if gs >= a and gf <= b then
				local gx0, gx1 = line.gx0[g], line.gx1[g]
				if x1 and math.abs(gx0 - x1) < EPS then
					x1 = gx1
				else
					if x0 then out[#out + 1] = { x = line.x + x0, y = line.top, w = x1 - x0, h = line.height, line = li } end
					x0, x1 = gx0, gx1
				end
			end
		end
		if x0 then out[#out + 1] = { x = line.x + x0, y = line.top, w = x1 - x0, h = line.height, line = li } end
		if line.content_end < line.finish and a <= line.content_end and b > line.content_end then
			local w = self.size / 3
			local ex = line.par.rtl and line.x - w or line.x + line.width
			if line.par.rtl and line.gcount and line.gcount > 0 then ex = line.x + line.gx0[1] - w end
			out[#out + 1] = { x = ex, y = line.top, w = w, h = line.height, line = li }
		end
	end
	return out
end

-- Movement --------------------------------------------------------------------

-- The position one grapheme from pos in logical order (dir 1 or -1).
function Layout:move_logical(pos, dir)
	if dir > 0 and pos >= #self.text then return #self.text end
	if dir < 0 and pos <= 0 then return 0 end
	local pi = self:par_index(pos)
	local p = self.pars[pi]
	local rel = pos - p.start
	if dir < 0 and rel == 0 then
		p = self.pars[pi - 1]
		rel = #p.text
	end
	local k = p:cp_index(rel)
	local gb, n = p.gb, p.n
	if dir > 0 then
		local j = k
		repeat j = j + 1 until j > n or gb[j - 1]
		return p.start + (j <= n and p.offs[j] or #p.text)
	end
	local j = k - 1
	while j > 1 and not gb[j - 1] do j = j - 1 end
	return p.start + p.offs[j]
end

-- Line l's position at its logical end: where the caret goes for End.
local function line_end(line)
	return line.content_end, line.content_end == line.finish and "up" or "down"
end

-- The caret one grapheme to the left (dir -1) or right (dir 1) of pos on
-- the screen, crossing to the line before or after at a line's end in the
-- direction of its paragraph. Returns position and affinity.
function Layout:move_visual(pos, aff, dir)
	local li = self:line_of(pos, aff)
	local line = self.lines[li]
	local rel = pos - line.start
	local G = line.gcount or 0
	local e
	local lead, trail = line.lead[rel], line.trail[rel]
	if (aff == "up" and trail) or not lead then
		if trail then e = line.grtl[trail] and trail - 1 or trail end
	else
		e = line.grtl[lead] and lead or lead - 1
	end
	if not e then e = line.par.rtl and G or 0 end
	local base = line.start
	if dir > 0 and e < G then
		local g = e + 1
		if line.grtl[g] then return base + line.gs[g], self:fix_affinity(li, base + line.gs[g], "down") end
		return base + line.gf[g], self:fix_affinity(li, base + line.gf[g], "up")
	elseif dir < 0 and e > 0 then
		local g = e
		if line.grtl[g] then return base + line.gf[g], self:fix_affinity(li, base + line.gf[g], "up") end
		return base + line.gs[g], self:fix_affinity(li, base + line.gs[g], "down")
	end
	local forward = (dir > 0) ~= line.par.rtl
	if forward then
		local nxt = self.lines[li + 1]
		if not nxt then return pos, aff end
		return nxt.start, "down"
	end
	local prev = self.lines[li - 1]
	if not prev then return pos, aff end
	return line_end(prev)
end

-- The start and end (position and affinity) of the line showing pos.
function Layout:line_bounds(pos, aff)
	local line = self.lines[self:line_of(pos, aff)]
	local e, ea = line_end(line)
	return line.start, "down", e, ea
end

-- Word segments of a paragraph as code point ranges, with whether each is
-- a word (holds a code point segment.wordlike says is one).
local function segments(p)
	if p.segs then return p.segs end
	local wb, cps = p:words(), p.cps
	local out = {}
	local s = 1
	for k = 1, p.n do
		if wb[k] then
			local word = false
			for q = s, k do
				if segment.wordlike(cps[q]) then
					word = true
					break
				end
			end
			out[#out + 1] = { s, k, word }
			s = k + 1
		end
	end
	p.segs = out
	return out
end

local function seg_start(p, seg) return p.start + p.offs[seg[1]] end
local function seg_end(p, seg) return p.start + (seg[2] < p.n and p.offs[seg[2] + 1] or #p.text) end

-- The next word boundary from pos in logical order. dir 1 with stop
-- "end": the end of the next word ending after pos; dir 1 with "start":
-- the start of the next word starting after pos; dir -1: the start of the
-- word starting before pos. The text's end or start when there is none.
function Layout:move_word(pos, dir, stop)
	local pi = self:par_index(pos)
	if dir > 0 then
		for k = pi, #self.pars do
			local p = self.pars[k]
			for _, seg in ipairs(segments(p)) do
				if seg[3] then
					if stop == "start" then
						if seg_start(p, seg) > pos then return seg_start(p, seg) end
					elseif seg_end(p, seg) > pos then
						return seg_end(p, seg)
					end
				end
			end
		end
		return #self.text
	end
	for k = pi, 1, -1 do
		local p = self.pars[k]
		local segs = segments(p)
		for s = #segs, 1, -1 do
			local seg = segs[s]
			if seg[3] and seg_start(p, seg) < pos then return seg_start(p, seg) end
		end
	end
	return 0
end

-- The word segment (UAX #29) at pos: start and end positions. At the
-- boundary between two segments, the one after pos, unless pos ends its
-- paragraph's content.
function Layout:word_at(pos)
	local p = self.pars[self:par_index(pos)]
	local rel = pos - p.start
	local k = p:cp_index(rel)
	local segs = segments(p)
	if not k or k > p.n or hard(p.cls[k]) then
		k = (k or p.n + 1) - 1
		while k >= 1 and hard(p.cls[k]) do k = k - 1 end
		if k < 1 then return pos, pos end
	end
	for _, seg in ipairs(segs) do
		if k >= seg[1] and k <= seg[2] then return seg_start(p, seg), seg_end(p, seg) end
	end
	return pos, pos
end

-- The paragraph holding pos: its start and the end of its content (before
-- its break).
function Layout:paragraph_at(pos)
	local p = self.pars[self:par_index(pos)]
	local lines = p.lines
	return p.start, p.start + lines[#lines].rend
end

-- Ink ---------------------------------------------------------------------------

-- The ink box of a face's glyph in font units (y up), { x_min, y_min,
-- x_max, y_max }, or false for a glyph without ink.
function M.glyph_ink(face, gid)
	local b = face.ink[gid]
	if b == nil then
		local e = face.font:glyph_extents(gid)
		b = e and e.width ~= 0 and e.height ~= 0
			and { e.x_bearing, e.y_bearing + e.height, e.x_bearing + e.width, e.y_bearing } or false
		face.ink[gid] = b
	end
	return b
end

-- The ink box of a line's glyphs from its origin (line.x, line.top), or
-- false: their outline boxes grown by a pixel, which vertical hinting
-- (half a pixel at most) and antialiasing stay within.
function M.line_ink(line, size)
	if line.ink ~= nil then return line.ink end
	local x0, y0, x1, y1 = huge, huge, -huge, -huge
	for i = 1, line.n do
		local face = line.face[i]
		local b = M.glyph_ink(face, line.gid[i])
		if b then
			local s = size / face.units
			local gx, gy = line.gx[i], line.ascent + line.gy[i]
			x0, x1 = min(x0, gx + b[1] * s), max(x1, gx + b[3] * s)
			y0, y1 = min(y0, gy - b[4] * s), max(y1, gy - b[2] * s)
		end
	end
	line.ink = x0 <= x1 and { floor(x0) - 1, floor(y0) - 1, floor(x1) + 2, floor(y1) + 2 } or false
	return line.ink
end

-- The ink box of all the glyphs, { x0, y0, x1, y1 }, or nil when nothing is
-- drawn.
function Layout:ink()
	if self.ink_box ~= nil then return self.ink_box or nil end
	local x0, y0, x1, y1 = huge, huge, -huge, -huge
	for _, line in ipairs(self.lines) do
		local b = M.line_ink(line, self.size)
		if b then
			x0, x1 = min(x0, line.x + b[1]), max(x1, line.x + b[3])
			y0, y1 = min(y0, line.top + b[2]), max(y1, line.top + b[4])
		end
	end
	self.ink_box = x0 <= x1 and { x0, y0, x1, y1 } or false
	return self.ink_box or nil
end

return M
