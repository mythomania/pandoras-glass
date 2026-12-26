-- A text that is being edited, without what it looks like: the text, what is selected, and what can be undone. It needs no
-- fonts. Whoever shows it (text.editor) is told before it changes and what was replaced.
--
--   edit.new(opts) -> on; opts: { text (default ""), multiline, password, now_ms(), saved (what out() gave some time, which
--     counts instead of text) }
--     Without multiline, line breaks in what is put in become spaces. A password is never handed out as selected_text.
--   on.text; on.anchor, on.caret: byte offsets, at grapheme cluster boundaries; the selection is what lies between them.
--     on.affinity: "down" or "up", for a caret where a line is broken
--   on:out() -> text, selection and what can be undone, as plain data that nothing done to it changes. nil for a password.
--   on:selection() -> its start and its end; on:selected_text() -> string, or nil when nothing is selected or it's a password
--   on:select(anchor, caret, affinity), on:select_all()
--   on:type(text): replaces the selection with typed text; consecutive typing is undone a word at a time.
--   on:paste(text): replaces the selection, undone on its own. on:compose(text): the same with what an input method gives
--   on:set_text(text): replaces it all, as one edit.
--   on:replace(a, b, s, kind, anchor, caret): bytes [a, b) by s. kind: "type", "delete_before" and "delete_after" are undone
--     together with neighbors of their kind; any other stands alone. Without anchor and caret, the caret goes after s.
--   on:undo(), on:redo()
--   on.heard(how, edit): what was done just now, for whoever writes that down; there can be one. "new": this edit; "more": the last one goes on, and is this by now; "undo", "redo": of this one
--   on:again(edit): does one that was told so some time ago
--   on.shown: who is told; there can be one. before(): it may be selected or changed now; replaced(a, b, s)
--   edit.one_line(s): s with its line breaks as spaces
local M = {}

local max, min = math.max, math.min

-- Edits of one kind at adjacent places closer together than this (ms) are
-- undone together.
local COALESCE_MS = 1000
local UNDO_LIMIT = 500

-- An edit of the text at pos. before, after: the selection. at: when, in
-- now_ms'.
--: Selection = { anchor = Number, caret = Number }
--: Saved = { text = String, anchor = Number, caret = Number, affinity = String, done = List(Edit), undone = List(Edit) }
--: Edit = { kind = String, pos = Number, removed = String, inserted = String, before = Selection, after = Selection, at = Number }
--: Showing = { before = Function({}, {}), replaced = Function({ Number, Number, String }, {}) }

local function one_line(s)
	--: is(s, String)
	return (s:gsub("\r\n", " "):gsub("[\r\n\v\f]", " "):gsub("\194\133", " "):gsub("\226\128[\168\169]", " "))
end

M.one_line = one_line

local Text = {}
Text.__index = Text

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

function M.new(opts)
	--: Options = { text = Optional(String), multiline = Optional(Boolean), password = Optional(Boolean), now_ms = Function({}, { Number }), saved = Optional(Saved) }
	--: is(opts, Options)
	local saved = opts.saved
	local text, multiline, password = saved and saved.text or opts.text or "", opts.multiline or false, opts.password or false
	if not multiline then text = one_line(text) end
	local shown = nil
	--: is(shown, Optional(Showing))
	local heard = nil
	--: is(heard, Optional(Function({ String, Edit }, {})))
	-- Closed, as the times of saved edits are of another clock.
	return setmetatable({ text = text, anchor = saved and saved.anchor or #text, caret = saved and saved.caret or #text,
		affinity = saved and saved.affinity or "down", multiline = multiline, password = password, now_ms = opts.now_ms,
		done = copied(saved and saved.done or {}), undone = copied(saved and saved.undone or {}), closed = true, shown = shown, heard = heard }, Text)
end

function Text:out()
	if self.password then return nil end
	local saved = { text = self.text, anchor = self.anchor, caret = self.caret, affinity = self.affinity,
		done = copied(self.done), undone = copied(self.undone) }
	--: is(saved, Saved)
	return saved
end

local function tell(self, how, e)
	--: is(self, Text)
	--: is(how, String)
	--: is(e, Edit)
	local heard = self.heard
	if heard then heard(how, e) end
end

local function before(self)
	--: is(self, Text)
	local shown = self.shown
	if shown then shown.before() end
end

function Text:selection() return min(self.anchor, self.caret), max(self.anchor, self.caret) end

function Text:selected_text()
	local a, b = self:selection()
	if a == b or self.password then return nil end
	return self.text:sub(a + 1, b)
end

function Text:select(anchor, caret, affinity)
	--: is(anchor, Number)
	--: is(caret, Number)
	--: is(affinity, Optional(String))
	before(self)
	self.anchor, self.caret, self.affinity = anchor, caret, affinity or "down"
	-- Edits before and after a move are undone apart.
	self.closed = true
end

function Text:select_all() self:select(0, #self.text) end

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
	--: is(self, Text)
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
		tell(self, "more", last)
	else
		done[#done + 1] = e
		if #done > UNDO_LIMIT then table.remove(done, 1) end
		tell(self, "new", e)
	end
	self.closed = false
end

-- Replaces bytes [a, b) of the text with s and selects anchor to caret.
local function splice(self, a, b, s, anchor, caret)
	--: is(self, Text)
	--: is(s, String)
	self.text = self.text:sub(1, a) .. s .. self.text:sub(b + 1)
	self.anchor, self.caret, self.affinity = anchor, caret, "down"
	local shown = self.shown
	if shown then shown.replaced(a, b, s) end
end

function Text:replace(a, b, s, kind, anchor, caret)
	--: is(a, Number)
	--: is(b, Number)
	--: is(kind, String)
	--: is(s, String)
	--: is(anchor, Optional(Number))
	--: is(caret, Optional(Number))
	before(self)
	local removed = self.text:sub(a + 1, b)
	local after = { anchor = anchor or a + #s, caret = caret or a + #s }
	--: is(after, Selection)
	if removed == s then
		if s ~= "" then self:select(after.anchor, after.caret) end
		return
	end
	local was = { anchor = self.anchor, caret = self.caret }
	--: is(was, Selection)
	splice(self, a, b, s, after.anchor, after.caret)
	record(self, { pos = a, removed = removed, inserted = s, before = was, after = after, kind = kind,
		at = self.now_ms() })
end

function Text:again(e)
	--: is(e, Edit)
	if self.text:sub(e.pos + 1, e.pos + #e.removed) ~= e.removed then error("an edit of another text", 0) end
	before(self)
	splice(self, e.pos, e.pos + #e.removed, e.inserted, e.after.anchor, e.after.caret)
	self.closed = true
	record(self, e)
	self.closed = true
end

local function insert(self, text, kind)
	--: is(self, Text)
	--: is(text, String)
	if self.multiline then text = text:gsub("\r\n", "\n") else text = one_line(text) end
	local a, b = self:selection()
	self:replace(a, b, text, kind)
end

function Text:type(text) insert(self, text, "type") end

function Text:paste(text) insert(self, text, "paste") end

function Text:compose(text) insert(self, text, "ime") end

function Text:set_text(text)
	if not self.multiline then text = one_line(text) end
	self:replace(0, #self.text, text, "set")
end

function Text:undo()
	before(self)
	local e = table.remove(self.done)
	if not e then return end
	splice(self, e.pos, e.pos + #e.inserted, e.removed, e.before.anchor, e.before.caret)
	self.closed = true
	self.undone[#self.undone + 1] = e
	tell(self, "undo", e)
end

function Text:redo()
	before(self)
	local e = table.remove(self.undone)
	if not e then return end
	splice(self, e.pos, e.pos + #e.removed, e.inserted, e.after.anchor, e.after.caret)
	self.closed = true
	self.done[#self.done + 1] = e
	tell(self, "redo", e)
end

M.Text = Text

return M
