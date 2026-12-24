-- Editing a text: its layout, caret and selection, undo, and an input
-- method's preedit. It draws nothing and binds no keys: whoever shows the
-- text says what a key or the pointer does, draws what visible() and
-- caret() give, and scrolls.
--
--   editor.new(opts) -> ed; opts: { text (default ""), style (text.layout's),
--     multiline, password, now_ms(), saved (what out() gave some time, which
--     counts instead of text) }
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
--   ed:out() -> text, selection and what can be undone, as plain data that
--     nothing done to ed changes; without a preedit. nil for a password.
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

-- Where the text shows, in positions in the text itself: a layout, or what
-- hides a password behind one.
--: Shown = { line_at_y = Method({ Number }, { layout.Line }), line_of = Method({ Number, Optional(String) }, { layout.Line }), line_direction = Method({ layout.Line }, { String }), caret_rect = Method({ Number, Optional(String), Optional(Number) }, { Number, Number, Number, Number }), hit_test = Method({ Number, Number }, { Number, String }), selection_rects = Method({ Number, Number, Optional(Number), Optional(Number) }, { List(layout.Rect) }), move_logical = Method({ Number, Number }, { Number }), move_visual = Method({ Number, String, Number }, { Number, String }), move_word = Method({ Number, Number, String }, { Number }), line_bounds = Method({ Number, String }, { Number, String, Number, String }), word_at = Method({ Number }, { Number, Number }), paragraph_at = Method({ Number }, { Number, Number }), replace = Method({ Number, Number, String }, {}), set_width = Method({ Optional(Number), Optional(Number) }, {}) }

-- What an input method composes. cursor: nil hides the caret. Byte offsets in
-- text.
--: Clause = { start = Number, finish = Number, style = String }
--: Preedit = { text = String, cursor = Optional(Number), segments = List(Clause) }
--: Composed = { text = String, cursor_begin = Optional(Number), segments = Optional(List(Clause)) }
--: Deletion = { before = Number, after = Number }
--: Update = { preedit = Optional(Composed), commit = Optional(String), delete = Optional(Deletion) }

-- An edit of the text at pos. before, after: the selection. at: when, in
-- now_ms'.
--: Selection = { anchor = Number, caret = Number }
--: Saved = { text = String, anchor = Number, caret = Number, affinity = String, done = List(Edit), undone = List(Edit) }
--: Edit = { kind = String, pos = Number, removed = String, inserted = String, before = Selection, after = Selection, at = Number }
-- first, last: what was selected by the unit where the pointer went down.
--: Pressed = { unit = String, first = Number, last = Number }

local function one_line(s)
	--: is(s, String)
	return (s:gsub("\r\n", " "):gsub("[\r\n\v\f]", " "):gsub("\194\133", " "):gsub("\226\128[\168\169]", " "))
end

-- The largest code point boundary of s at or before byte offset i.
local function boundary_before(s, i)
	--: is(s, String)
	i = max(0, min(i, #s))
	while i > 0 and s:find("^[\128-\191]", i + 1) do i = i - 1 end
	return i
end

local function boundary_after(s, i)
	--: is(s, String)
	i = max(0, min(i, #s))
	while s:find("^[\128-\191]", i + 1) do i = i + 1 end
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
	local cps, starts = utf8.decode(text)
	local breaks = segment.grapheme_breaks(cps)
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

-- The editor ------------------------------------------------------------------

-- text and tl (what shows) are the same but for the preedit, which tl also
-- holds, at the caret. There is no selection beside a preedit, and whatever
-- moves the caret or changes the text drops the preedit first.
local Editor = {}
Editor.__index = Editor

local function copied(edits)
	--: is(edits, List(Edit))
	local copy = {}
	--: is(copy, List(Edit))
	for i, e in ipairs(edits) do
		copy[i] = { kind = e.kind, pos = e.pos, removed = e.removed, inserted = e.inserted, at = e.at,
			before = { anchor = e.before.anchor, caret = e.before.caret },
			after = { anchor = e.after.anchor, caret = e.after.caret } }
	end
	return copy
end

-- What shows text, and the layout that is drawn.
local function lay_out(text, style, hidden)
	--: is(text, String)
	--: is(style, layout.Wanted)
	--: is(hidden, Boolean)
	if hidden then
		local mask = masked(text, style)
		return mask, mask.shown
	end
	local plain = layout.new(text, style)
	return plain, plain
end
--: is_function(lay_out, { String, layout.Wanted, Boolean }, { Shown, layout.Layout })

function M.new(opts)
	--: Options = { text = Optional(String), style = layout.Wanted, multiline = Optional(Boolean), password = Optional(Boolean), now_ms = Function({}, { Number }), saved = Optional(Saved) }
	--: is(opts, Options)
	local saved = opts.saved
	local text, multiline, password = saved and saved.text or opts.text or "", opts.multiline or false, opts.password or false
	if not multiline then text = one_line(text) end
	local tl, drawn = lay_out(text, opts.style, password)
	local done, undone = copied(saved and saved.done or {}), copied(saved and saved.undone or {})
	-- Closed, as the times of saved edits are of another clock.
	return setmetatable({ text = text, anchor = saved and saved.anchor or #text, caret = saved and saved.caret or #text,
		affinity = saved and saved.affinity or "down", multiline = multiline,
		password = password, now_ms = opts.now_ms, tl = tl, layout = drawn, width = nil, done = done, undone = undone,
		closed = true, preedit = nil, goal_x = nil, pressed = nil }, Editor)
end

function Editor:out()
	if self.password then return nil end
	local saved = { text = self.text, anchor = self.anchor, caret = self.caret, affinity = self.affinity,
		done = copied(self.done), undone = copied(self.undone) }
	--: is(saved, Saved)
	return saved
end

function Editor:restyle(style, revealed)
	--: is(style, layout.Wanted)
	--: is(revealed, Optional(Boolean))
	self:drop_preedit()
	self.tl, self.layout = lay_out(self.text, style, self.password and not revealed)
	self.tl:set_width(self.width)
end

function Editor:set_width(width)
	--: is(width, Optional(Number))
	self.width = width
	self.tl:set_width(width)
end

local function selection(self)
	--: is(self, Editor)
	return min(self.anchor, self.caret), max(self.anchor, self.caret)
end

function Editor:selected_text()
	local a, b = selection(self)
	if a == b or self.password then return nil end
	return self.text:sub(a + 1, b)
end

function Editor:visible(top, bottom)
	local tl, lines = self.tl, self.layout.lines
	local first = tl:line_at_y(top).index
	local last = first
	local below = lines[last + 1]
	while below and below.top < bottom do
		last = last + 1
		below = lines[last + 1]
	end
	local a, b = selection(self)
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
	return { first = first, last = last, selection = tl:selection_rects(a, b, first, last), underline = underline,
		highlight = highlight }
end

local function caret_place(self)
	--: is(self, Editor)
	local pe = self.preedit
	local pos = pe and self.caret + (pe.cursor or #pe.text) or self.caret
	local x, y, _, h = self.tl:caret_rect(pos, pe and "down" or self.affinity)
	return x, y, h
end

function Editor:caret_rect()
	if self.preedit and not self.preedit.cursor then return nil end
	return caret_place(self)
end

-- cursor, anchor: byte offsets in text. rect: the caret, device pixels.
--: Rect = { x = Number, y = Number, w = Number, h = Number }
--: Input = { text = String, cursor = Number, anchor = Number, rect = Rect, multiline = Optional(Boolean), purpose = Optional(String) }
function Editor:text_input(ox, oy, scale)
	local x, y, h = caret_place(self)
	local rect = { x = ox + x * scale, y = oy + y * scale, w = scale, h = h * scale }
	--: is(rect, Rect)
	if self.password then return { text = "", cursor = 0, anchor = 0, rect = rect, purpose = "password" } end
	local text = self.text
	local a = boundary_before(text, self.caret - SURROUNDING / 2)
	local b = boundary_before(text, a + SURROUNDING)
	return { text = text:sub(a + 1, b), cursor = self.caret - a, anchor = min(max(self.anchor, a), b) - a, rect = rect,
		multiline = self.multiline }
end
--: is_function(Editor.text_input, { Editor, Number, Number, Number }, { Input })

-- Moving and selecting ----------------------------------------------------------

function Editor:select(anchor, caret, affinity)
	--: is(affinity, Optional(String))
	self:drop_preedit()
	self.anchor, self.caret, self.affinity = anchor, caret, affinity or "down"
	self.goal_x = nil
	-- Edits before and after a move are undone apart.
	self.closed = true
end

function Editor:select_all() self:select(0, #self.text) end

local function move(self, pos, affinity, extend)
	--: is(self, Editor)
	--: is(extend, Optional(Boolean))
	self:select(extend and self.anchor or pos, pos, affinity)
end

function Editor:position_at(x, y)
	local pos, affinity = self.tl:hit_test(x, y)
	local pe = self.preedit
	if pe and pos > self.caret then pos = max(self.caret, pos - #pe.text) end
	return pos, affinity
end

local function unit_at(self, pos, unit)
	--: is(self, Editor)
	if unit == "word" then return self.tl:word_at(pos) end
	return self.tl:paragraph_at(pos)
end

function Editor:press(x, y, unit, extend)
	--: is(unit, String)
	--: is(extend, Optional(Boolean))
	local pos, affinity = self:position_at(x, y)
	self:drop_preedit()
	local s, f = pos, pos
	if unit == "char" then
		move(self, pos, affinity, extend)
	else
		s, f = unit_at(self, pos, unit)
		if extend then s, f = min(s, self.anchor), max(f, self.anchor) end
		self:select(s, f)
	end
	self.pressed = { unit = unit, first = s, last = f }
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
	--: is(self, Editor)
	return self.tl:line_direction(self.tl:line_of(self.caret, self.affinity)) == "rtl"
end

local function move_char(self, dir, extend)
	--: is(self, Editor)
	--: is(dir, Number)
	--: is(extend, Optional(Boolean))
	self:drop_preedit()
	local a, b = selection(self)
	if a ~= b and not extend then return move(self, (dir > 0) ~= right_to_left(self) and b or a, "down") end
	local pos, affinity = self.tl:move_visual(self.caret, self.affinity, dir)
	move(self, pos, affinity, extend)
end

function Editor:move_left(extend) move_char(self, -1, extend) end

function Editor:move_right(extend) move_char(self, 1, extend) end

local function move_word(self, dir, extend)
	--: is(self, Editor)
	--: is(extend, Optional(Boolean))
	self:drop_preedit()
	if right_to_left(self) then dir = -dir end
	move(self, self.tl:move_word(self.caret, dir, "end"), "down", extend)
end

function Editor:move_word_left(extend) move_word(self, -1, extend) end

function Editor:move_word_right(extend) move_word(self, 1, extend) end

function Editor:move_lines(n, extend)
	--: is(extend, Optional(Boolean))
	self:drop_preedit()
	local tl = self.tl
	local x = self.goal_x or (caret_place(self))
	local target = tl:line_of(self.caret, self.affinity).index + n
	local line = self.layout.lines[target]
	if line then
		local pos, affinity = tl:hit_test(x, line.top + line.height / 2)
		move(self, pos, affinity, extend)
	else
		move(self, target < 1 and 0 or #self.text, "down", extend)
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

local function is_space(s)
	--: is(s, String)
	return s:find("^%s") ~= nil
end

-- Whether edit e goes on from last, so that they are undone together.
local function continues(e, last)
	--: is(e, Edit)
	--: is(last, Edit)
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
	--: is(self, Editor)
	--: is(e, Edit)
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
	--: is(self, Editor)
	--: is(s, String)
	self.text = self.text:sub(1, a) .. s .. self.text:sub(b + 1)
	self.tl:replace(a, b, s)
	self.anchor, self.caret, self.affinity, self.goal_x = anchor, caret, "down", nil
end

-- The same as an edit that can be undone. kind: "type", "delete_before" and
-- "delete_after" join with neighbors of their kind; any other stands alone.
-- Without anchor and caret, the caret goes after s.
local function edit(self, a, b, s, kind, anchor, caret)
	--: is(self, Editor)
	--: is(s, String)
	--: is(anchor, Optional(Number))
	--: is(caret, Optional(Number))
	self:drop_preedit()
	local removed = self.text:sub(a + 1, b)
	local after = { anchor = anchor or a + #s, caret = caret or a + #s }
	--: is(after, Selection)
	if removed == s then
		if s ~= "" then self:select(after.anchor, after.caret) end
		return
	end
	local before = { anchor = self.anchor, caret = self.caret }
	--: is(before, Selection)
	splice(self, a, b, s, after.anchor, after.caret)
	record(self, { pos = a, removed = removed, inserted = s, before = before, after = after, kind = kind,
		at = self.now_ms() })
end

local function insert(self, text, kind)
	--: is(self, Editor)
	--: is(text, String)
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
	--: is(direction, Number)
	self:drop_preedit()
	local a, b = selection(self)
	if a ~= b then return edit(self, a, b, "", "delete") end
	local to = unit == "word" and self.tl:move_word(self.caret, direction, "end")
		or self.tl:move_logical(self.caret, direction)
	edit(self, min(to, a), max(to, a), "", direction < 0 and "delete_before" or "delete_after")
end

function Editor:undo()
	self:drop_preedit()
	local e = table.remove(self.done)
	if not e then return end
	splice(self, e.pos, e.pos + #e.inserted, e.removed, e.before.anchor, e.before.caret)
	self.closed = true
	self.undone[#self.undone + 1] = e
end

function Editor:redo()
	self:drop_preedit()
	local e = table.remove(self.undone)
	if not e then return end
	splice(self, e.pos, e.pos + #e.removed, e.inserted, e.after.anchor, e.after.caret)
	self.closed = true
	self.done[#self.done + 1] = e
end

-- Input methods -----------------------------------------------------------------

function Editor:drop_preedit()
	local pe = self.preedit
	if not pe then return end
	self.preedit = nil
	self.tl:replace(self.caret, self.caret + #pe.text, "")
end

function Editor:ime(e)
	--: is(e, Update)
	self:drop_preedit()
	local deletion, composed = e.delete, e.preedit
	if deletion then
		local a, b = selection(self)
		local from = boundary_before(self.text, a - deletion.before)
		local to = boundary_after(self.text, b + deletion.after)
		if from < a or to > b then
			local shift = from - a
			edit(self, from, to, self.text:sub(a + 1, b), "ime", self.anchor + shift, self.caret + shift)
		end
	end
	if e.commit and e.commit ~= "" then insert(self, e.commit, "ime") end
	if composed and composed.text ~= "" then
		local a, b = selection(self)
		if a ~= b then edit(self, a, b, "", "ime") end
		-- The input method's text as it is shown, up to position i of it.
		local function upto(i)
			local text = composed.text:sub(1, boundary_before(composed.text, i))
			return self.multiline and text or one_line(text)
		end
		local segments = {}
		--: is(segments, List(Clause))
		for i, clause in ipairs(composed.segments or {}) do
			segments[i] = { start = #upto(clause.start), finish = #upto(clause.finish), style = clause.style }
		end
		local text, cursor = upto(#composed.text), composed.cursor_begin
		self.preedit = { text = text, cursor = cursor and #upto(cursor), segments = segments }
		self.tl:replace(self.caret, self.caret, text)
	end
end

return M
