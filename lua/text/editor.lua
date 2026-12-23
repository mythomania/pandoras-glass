-- Editing a text: its layout, caret and selection, undo, and an input
-- method's preedit. It draws nothing and binds no keys: whoever shows the
-- text says what a key or the pointer does, draws what visible() and
-- caret() give, and scrolls.
--
--   editor.new(opts) -> ed; opts: { text (default ""), style (text.layout's),
--     multiline, password, now_ms() }
--     Without multiline, line breaks in what is put in become spaces. A
--     password shows a bullet per character (see restyle), is never handed
--     out as selected_text, and input methods are told of its purpose and
--     not its text.
--   ed.text; ed.anchor, ed.caret: byte offsets, at grapheme cluster
--     boundaries; the selection is what lies between them. ed.layout: a
--     layout to draw the lines of: what shows, so with any preedit in it.
--
--   Positions on the screen are in the layout's coordinates: logical pixels
--   from the top left of the first line.
--
--   ed:set_width(width): wraps lines at width; nil: not at all.
--   ed:restyle(style, revealed): lays the text out in another style;
--     revealed shows a password's text.
--   ed:visible(top, bottom) -> { first, last (indices in ed.layout.lines),
--     selection, underline, highlight }: what shows between top and bottom;
--     the last three are lists of { x, y, w, h, line }: of the selection, the
--     preedit, and the part of it being converted.
--   ed:caret_rect() -> x, y, height, or nil while the input method hides the
--     caret.
--   ed:text_input(x, y, scale) -> the state a window's set_text_input takes,
--     where the layout's origin is at device pixel (x, y).
--
--   ed:selected_text() -> string, or nil when nothing is selected or the
--     text is a password.
--   ed:select(anchor, caret, affinity), ed:select_all()
--   ed:press(x, y, unit, extend), then ed:drag(x, y) as the pointer moves:
--     selects by unit "char", "word" or "paragraph"; extend keeps the anchor.
--   ed:position_at(x, y) -> position and affinity
--
--   Moving the caret, with extend the anchor staying where it is:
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
--   ed:type(text): replaces the selection with typed text; consecutive
--     typing is undone a word at a time.
--   ed:paste(text): replaces the selection, undone on its own.
--   ed:delete(direction, unit): deletes the selection, or else one "char" or
--     "word" before (-1) or after (1) the caret.
--   ed:set_text(text): replaces it all, as one edit.
--   ed:undo(), ed:redo()
--   ed:ime(event): a window's ime event.
--   ed:drop_preedit(): shows no preedit; for when the focus is lost.
local layout = require("text.layout")
local segment = require("unicode.segment")
local utf8 = require("unicode.utf8")

local M = {}

local floor, max, min = math.floor, math.max, math.min

-- Edits of one kind at adjacent places closer together than this (ms) are
-- undone together.
local COALESCE_MS = 1000
local UNDO_LIMIT = 500
-- About how many bytes of text around the caret the input method is given.
local SURROUNDING = 4000

local function one_line(s)
	return (s:gsub("\r\n", " "):gsub("[\r\n\v\f]", " "):gsub("\194\133", " "):gsub("\226\128[\168\169]", " "))
end

-- The largest code point boundary of s at or before byte offset i.
local function boundary_before(s, i)
	i = max(0, min(i, #s))
	while i > 0 and i < #s do
		local b = s:byte(i + 1)
		if b < 0x80 or b >= 0xc0 then break end
		i = i - 1
	end
	return i
end

local function boundary_after(s, i)
	i = max(0, min(i, #s))
	while boundary_before(s, i) ~= i do i = i + 1 end
	return i
end

-- Masked text ---------------------------------------------------------------

-- What a password shows for each grapheme cluster.
local MASK = "\226\128\162"

-- A layout of masked text with the methods of text.layout's that the editor
-- uses, taking and giving positions in the text itself. Words don't show, so
-- word movement goes to the text's ends and a word is the whole text.
-- shown is the layout of the bullets.
local Masked = {}
Masked.__index = Masked

local function masked(text, style)
	local self = setmetatable({ style = style }, Masked)
	self:take(text)
	return self
end

function Masked:take(text)
	local cps, starts = utf8.decode(text)
	local breaks = segment.grapheme_breaks(cps, #cps)
	local bounds = { 0 }
	for i = 1, #cps do
		if breaks[i] or i == #cps then bounds[#bounds + 1] = starts[i + 1] end
	end
	self.value, self.bounds = text, bounds
	self.shown = layout.new(MASK:rep(#bounds - 1), self.style)
	self.shown:set_width(self.wrap)
	self.lines = self.shown.lines
end

-- The shown position of text position v (a grapheme cluster boundary, else
-- the one before it), and back.
function Masked:to_shown(v)
	local b = self.bounds
	local lo, hi = 1, #b
	while lo < hi do
		local mid = floor((lo + hi + 1) / 2)
		if b[mid] <= v then lo = mid else hi = mid - 1 end
	end
	return (lo - 1) * #MASK
end

function Masked:to_text(m) return self.bounds[floor(m / #MASK) + 1] or #self.value end

function Masked:set_width(w)
	self.wrap = w
	self.shown:set_width(w)
	self.lines = self.shown.lines
end

function Masked:replace(a, b, s) self:take(self.value:sub(1, a) .. s .. self.value:sub(b + 1)) end

function Masked:line_at_y(y) return self.shown:line_at_y(y) end

function Masked:line_direction(line) return self.shown:line_direction(line) end

function Masked:line_of(pos, aff) return self.shown:line_of(self:to_shown(pos), aff) end

function Masked:caret_rect(pos, aff) return self.shown:caret_rect(self:to_shown(pos), aff) end

function Masked:hit_test(x, y)
	local pos, aff = self.shown:hit_test(x, y)
	return self:to_text(pos), aff
end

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

-- The editor ------------------------------------------------------------------

-- text and tl (the layout) are the same but for the preedit, which tl also
-- holds, at the caret. There is no selection beside a preedit, and whatever
-- moves the caret or changes the text drops the preedit first.
local Editor = {}
Editor.__index = Editor

function M.new(opts)
	local text = opts.text or ""
	if not opts.multiline then text = one_line(text) end
	local self = setmetatable({ text = text, anchor = #text, caret = #text, affinity = "down",
		multiline = opts.multiline or false, password = opts.password or false, now_ms = opts.now_ms, undone = {},
		done = {} }, Editor)
	self:restyle(opts.style)
	return self
end

local function changed(self)
	self.layout = self.tl.shown or self.tl
end

function Editor:restyle(style, revealed)
	self:drop_preedit()
	self.tl = self.password and not revealed and masked(self.text, style) or layout.new(self.text, style)
	self.tl:set_width(self.width)
	changed(self)
end

function Editor:set_width(width)
	self.width = width
	self.tl:set_width(width)
	changed(self)
end

local function selection(self)
	return min(self.anchor, self.caret), max(self.anchor, self.caret)
end

function Editor:selected_text()
	local a, b = selection(self)
	if a == b or self.password then return nil end
	return self.text:sub(a + 1, b)
end

function Editor:visible(top, bottom)
	local tl = self.tl
	local lines = tl.lines
	local first = tl:line_at_y(top)
	local last = first
	while last < #lines and lines[last + 1].top < bottom do last = last + 1 end
	local shown = { first = first, last = last, underline = {}, highlight = {} }
	local a, b = selection(self)
	shown.selection = tl:selection_rects(a, b, first, last)
	local pe = self.preedit
	if pe then
		shown.underline = tl:selection_rects(a, a + #pe.text, first, last)
		for _, seg in ipairs(pe.segments) do
			if seg.style == "highlight" then
				for _, r in ipairs(tl:selection_rects(a + seg.start, a + seg.finish, first, last)) do
					table.insert(shown.highlight, r)
				end
			end
		end
	end
	return shown
end

local function caret_place(self)
	local pe = self.preedit
	local x, y, _, h
	if pe then
		x, y, _, h = self.tl:caret_rect(self.caret + (pe.cursor or #pe.text), "down")
	else
		x, y, _, h = self.tl:caret_rect(self.caret, self.affinity)
	end
	return x, y, h
end

function Editor:caret_rect()
	if self.preedit and not self.preedit.cursor then return nil end
	return caret_place(self)
end

function Editor:text_input(ox, oy, scale)
	local x, y, h = caret_place(self)
	local rect = { x = ox + x * scale, y = oy + y * scale, w = scale, h = h * scale }
	if self.password then return { text = "", cursor = 0, anchor = 0, rect = rect, purpose = "password" } end
	local text = self.text
	local a = boundary_before(text, self.caret - SURROUNDING / 2)
	local b = boundary_before(text, a + SURROUNDING)
	return { text = text:sub(a + 1, b), cursor = self.caret - a, anchor = min(max(self.anchor, a), b) - a, rect = rect,
		multiline = self.multiline }
end

-- Moving and selecting ----------------------------------------------------------

function Editor:select(anchor, caret, affinity)
	self:drop_preedit()
	self.anchor, self.caret, self.affinity = anchor, caret, affinity or "down"
	self.goal_x = nil
	-- Edits before and after a move are undone apart.
	self.closed = true
end

function Editor:select_all() self:select(0, #self.text) end

local function move(self, pos, affinity, extend) self:select(extend and self.anchor or pos, pos, affinity) end

function Editor:position_at(x, y)
	local pos, affinity = self.tl:hit_test(x, y)
	local pe = self.preedit
	if pe and pos > self.caret then pos = max(self.caret, pos - #pe.text) end
	return pos, affinity
end

local function unit_at(self, pos, unit)
	if unit == "word" then return self.tl:word_at(pos) end
	return self.tl:paragraph_at(pos)
end

function Editor:press(x, y, unit, extend)
	local pos, affinity = self:position_at(x, y)
	self:drop_preedit()
	if unit == "char" then
		move(self, pos, affinity, extend)
		self.pressed = { unit = unit }
	else
		local s, f = unit_at(self, pos, unit)
		if extend then s, f = min(s, self.anchor), max(f, self.anchor) end
		self:select(s, f)
		self.pressed = { unit = unit, first = s, last = f }
	end
end

function Editor:drag(x, y)
	local p = self.pressed
	if not p then return end
	local pos, affinity = self:position_at(x, y)
	if p.unit == "char" then return move(self, pos, affinity, true) end
	local s, f = unit_at(self, pos, p.unit)
	if s < p.first then
		self:select(p.last, s)
	else
		self:select(p.first, max(f, p.last))
	end
end

local function right_to_left(self)
	local tl = self.tl
	return tl:line_direction(tl.lines[tl:line_of(self.caret, self.affinity)]) == "rtl"
end

local function move_char(self, dir, extend)
	self:drop_preedit()
	local a, b = selection(self)
	if a ~= b and not extend then return move(self, (dir > 0) ~= right_to_left(self) and b or a, "down") end
	local pos, affinity = self.tl:move_visual(self.caret, self.affinity, dir)
	move(self, pos, affinity, extend)
end

function Editor:move_left(extend) move_char(self, -1, extend) end

function Editor:move_right(extend) move_char(self, 1, extend) end

local function move_word(self, dir, extend)
	self:drop_preedit()
	if right_to_left(self) then dir = -dir end
	move(self, self.tl:move_word(self.caret, dir, "end"), "down", extend)
end

function Editor:move_word_left(extend) move_word(self, -1, extend) end

function Editor:move_word_right(extend) move_word(self, 1, extend) end

function Editor:move_lines(n, extend)
	self:drop_preedit()
	local tl = self.tl
	local x = self.goal_x or (caret_place(self))
	local target = tl:line_of(self.caret, self.affinity) + n
	if target < 1 then
		move(self, 0, "down", extend)
	elseif target > #tl.lines then
		move(self, #self.text, "down", extend)
	else
		local line = tl.lines[target]
		local pos, affinity = tl:hit_test(x, line.top + line.height / 2)
		move(self, pos, affinity, extend)
	end
	self.goal_x = x
end

function Editor:move_line_start(extend)
	self:drop_preedit()
	local pos, affinity = self.tl:line_bounds(self.caret, self.affinity)
	move(self, pos, affinity, extend)
end

function Editor:move_line_end(extend)
	self:drop_preedit()
	local _, _, pos, affinity = self.tl:line_bounds(self.caret, self.affinity)
	move(self, pos, affinity, extend)
end

function Editor:move_start(extend) move(self, 0, "down", extend) end

function Editor:move_end(extend) move(self, #self.text, "down", extend) end

-- Editing ---------------------------------------------------------------------

local function is_space(s) return s:find("^%s") ~= nil end

-- Whether edit e goes on from last, so that they are undone together.
local function continues(e, last)
	if e.kind ~= last.kind or e.at - last.at >= COALESCE_MS then return false end
	if e.kind == "type" then
		return e.pos == last.pos + #last.inserted and not (is_space(last.inserted:sub(-1)) and not is_space(e.inserted))
	elseif e.kind == "delete_before" then
		return e.pos + #e.removed == last.pos
	elseif e.kind == "delete_after" then
		return e.pos == last.pos
	end
	return false
end

local function record(self, e)
	self.undone = {}
	local done = self.done
	local last = done[#done]
	if last and not self.closed and continues(e, last) then
		if e.kind == "type" then
			last.inserted = last.inserted .. e.inserted
		elseif e.kind == "delete_before" then
			last.pos, last.removed = e.pos, e.removed .. last.removed
		else
			last.removed = last.removed .. e.removed
		end
		last.after, last.at = e.after, e.at
	else
		done[#done + 1] = e
		if #done > UNDO_LIMIT then table.remove(done, 1) end
	end
	self.closed = false
end

-- Replaces bytes [a, b) of the text with s and selects anchor to caret.
local function splice(self, a, b, s, anchor, caret)
	self.text = self.text:sub(1, a) .. s .. self.text:sub(b + 1)
	self.tl:replace(a, b, s)
	changed(self)
	self.anchor, self.caret, self.affinity, self.goal_x = anchor, caret, "down", nil
end

-- The same as an edit that can be undone. kind: "type", "delete_before" and
-- "delete_after" join with neighbors of their kind; any other stands alone.
-- Without anchor and caret, the caret goes after s.
local function edit(self, a, b, s, kind, anchor, caret)
	self:drop_preedit()
	local removed = self.text:sub(a + 1, b)
	if removed == s then
		if s ~= "" then self:select(anchor or a + #s, caret or a + #s) end
		return
	end
	local before = { self.anchor, self.caret }
	splice(self, a, b, s, anchor or a + #s, caret or a + #s)
	record(self, { pos = a, removed = removed, inserted = s, before = before, after = { self.anchor, self.caret },
		kind = kind, at = self.now_ms() })
end

local function insert(self, text, kind)
	if self.multiline then text = text:gsub("\r\n", "\n") else text = one_line(text) end
	local a, b = selection(self)
	edit(self, a, b, text, kind)
end

function Editor:type(text) insert(self, text, "type") end

function Editor:paste(text) insert(self, text, "paste") end

function Editor:set_text(text)
	if not self.multiline then text = one_line(text) end
	edit(self, 0, #self.text, text, "set")
end

function Editor:delete(direction, unit)
	self:drop_preedit()
	local a, b = selection(self)
	if a ~= b then return edit(self, a, b, "", "delete") end
	local to
	if unit == "word" then
		to = self.tl:move_word(self.caret, direction, "end")
	else
		to = self.tl:move_logical(self.caret, direction)
	end
	edit(self, min(to, a), max(to, a), "", direction < 0 and "delete_before" or "delete_after")
end

function Editor:undo()
	self:drop_preedit()
	local e = table.remove(self.done)
	if not e then return end
	splice(self, e.pos, e.pos + #e.inserted, e.removed, e.before[1], e.before[2])
	self.closed = true
	self.undone[#self.undone + 1] = e
end

function Editor:redo()
	self:drop_preedit()
	local e = table.remove(self.undone)
	if not e then return end
	splice(self, e.pos, e.pos + #e.removed, e.inserted, e.after[1], e.after[2])
	self.closed = true
	self.done[#self.done + 1] = e
end

-- Input methods -----------------------------------------------------------------

function Editor:drop_preedit()
	local pe = self.preedit
	if not pe then return end
	self.preedit = nil
	self.tl:replace(self.caret, self.caret + #pe.text, "")
	changed(self)
end

function Editor:ime(e)
	self:drop_preedit()
	if e.delete then
		local a, b = selection(self)
		local from = boundary_before(self.text, a - e.delete.before)
		local to = boundary_after(self.text, b + e.delete.after)
		if from < a or to > b then
			local shift = from - a
			edit(self, from, to, self.text:sub(a + 1, b), "ime", self.anchor + shift, self.caret + shift)
		end
	end
	if e.commit and e.commit ~= "" then insert(self, e.commit, "ime") end
	local pe = e.preedit
	if pe and pe.text ~= "" then
		local a, b = selection(self)
		if a ~= b then edit(self, a, b, "", "ime") end
		local text = pe.text
		-- Where position i of the input method's text is in the shown one.
		local function place(i)
			i = boundary_before(pe.text, i)
			return self.multiline and i or #one_line(pe.text:sub(1, i))
		end
		if not self.multiline then text = one_line(text) end
		local segments = {}
		for i, seg in ipairs(pe.segments or {}) do
			segments[i] = { start = place(seg.start), finish = place(seg.finish), style = seg.style }
		end
		self.preedit = { text = text, cursor = pe.cursor_begin and place(pe.cursor_begin), segments = segments }
		self.tl:replace(self.caret, self.caret, text)
		changed(self)
	end
end

return M
