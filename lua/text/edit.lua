-- A text that is being edited, without what it looks like: the text, what is selected, and what can be undone. It needs no
-- fonts. Whoever shows it (text.editor) is told before it changes and what was replaced.
--
--   edit.new(opts) -> on; opts: { text (default ""), multiline, password, can_change (default true), now_ms(), saved (what out() gave some
--     time, which counts instead of text) }
--     Without multiline, line breaks in what is put in become spaces. A password is never handed out as selected_text.
--   on.content: the text, as text.pieces has it: a value that later edits don't change. on:length(), on:between(from, to): of it
--   on:text() -> all of it as one string. Expensive for a long text the first time after each edit
--   on.anchor, on.caret: byte offsets, at grapheme cluster boundaries; the selection is what lies between them.
--     on.affinity: "down" or "up", for a caret where a line is broken
--   on.can_change: whether a person can. Without it, type, paste and compose do nothing, and neither does what an editor has for
--     deleting; whatever else changes the text is the program's, and does. on:let_change(so)
--   on:out() -> text, selection and what can be undone, as plain data that nothing done to it changes. nil for a password.
--   on:selection() -> its start and its end; on:selected_text() -> string, or nil when nothing is selected or it's a password
--   on:select(anchor, caret, affinity), on:select_all()
--   on:type(text): replaces the selection with typed text; consecutive typing is undone a word at a time.
--   on:paste(text): replaces the selection, undone on its own. on:compose(text): the same with what an input method gives
--   on:set_text(text): replaces it all, as one edit.
--   on:replace(a, b, s, kind, anchor, caret): bytes [a, b) by s. kind: "type", "delete_before" and "delete_after" are undone
--     together with neighbors of their kind; any other stands alone. Without anchor and caret, the caret goes after s.
--   on:change(parts, kind, after): several places as one edit, which is undone as one. parts: in the order of the text, which each speaks of as it is before the edit, and none touches another. after: the selections then
--   on:undo(), on:redo()
--   on.heard(how, edit): what was done just now, for whoever writes that down; there can be one. "new": this edit; "more": the last one goes on, and is this by now; "undo", "redo": of this one
--   on:follow(hear) -> stop: hear(a, b, s) runs after each change, also an undo: the bytes from a to before b have just become s. For who keeps something about the text, whether it's shown or not; there can
--     be several. An edit with several parts tells of the last one first, when on.content has all of them already
--   on:again(edit): does one that was told so some time ago
--   on.shown: who is told; there can be one. before(): it may be selected or changed now; replaced(a, b, s)
--   edit.one_line(s): s with its line breaks as spaces. edit.taken_back(text, edit) -> the text as it was before this edit, which was the last one done to it
local pieces = require("text.pieces")

local M = {}

local max, min = math.max, math.min

-- Edits of one kind at adjacent places closer together than this (ms) are
-- undone together.
local COALESCE_MS = 1000
local UNDO_LIMIT = 500

-- What an edit did in one place: at the byte pos of the text as it was before the edit.
--: Part = { pos = Number, removed = String, inserted = String }
-- parts: at least one, in the order of the text. before, after: the selections; the last one is the one that was made last, and the only one that
-- has a caret on the screen yet. at: when, in now_ms'.
--: Selection = { anchor = Number, caret = Number }
--: Saved = { text = String, anchor = Number, caret = Number, affinity = String, done = List(Edit), undone = List(Edit) }
--: Edit = { kind = String, parts = List(Part), before = List(Selection), after = List(Selection), at = Number }
--: Hearing = Function({ Number, Number, String }, {})
--: Showing = { before = Function({}, {}), replaced = Function({ Number, Number, String }, {}) }

local function one_line(s)
	--: is(s, String)
	return (s:gsub("\r\n", " "):gsub("[\r\n\v\f]", " "):gsub("\194\133", " "):gsub("\226\128[\168\169]", " "))
end

M.one_line = one_line

-- The text as one string, and what it was put together from.
--: Joined = { of = pieces.Pieces, text = String }

local Text = {}
Text.__index = Text

local function copied_selections(all)
	--: is(all, List(Selection))
	local copy = {}
	--: is(copy, List(Selection))
	for i, one in ipairs(all) do copy[i] = { anchor = one.anchor, caret = one.caret } end
	return copy
end
--: is_function(copied_selections, { List(Selection) }, { List(Selection) })

local function copied(edits)
	--: is(edits, List(Edit))
	local copy = {}
	--: is(copy, List(Edit))
	for i, e in ipairs(edits) do
		local parts = {}
		--: is(parts, List(Part))
		for j, one in ipairs(e.parts) do parts[j] = { pos = one.pos, removed = one.removed, inserted = one.inserted } end
		copy[i] = { kind = e.kind, parts = parts, at = e.at, before = copied_selections(e.before), after = copied_selections(e.after) }
	end
	return copy
end

function M.new(opts)
	--: Options = { text = Optional(String), multiline = Optional(Boolean), password = Optional(Boolean), can_change = Optional(Boolean), now_ms = Function({}, { Number }), saved = Optional(Saved) }
	--: is(opts, Options)
	local saved = opts.saved
	local text, multiline, password = saved and saved.text or opts.text or "", opts.multiline or false, opts.password or false
	if not multiline then text = one_line(text) end
	local shown = nil
	--: is(shown, Optional(Showing))
	local heard = nil
	--: is(heard, Optional(Function({ String, Edit }, {})))
	local following = {}
	--: is(following, List(Hearing))
	-- Closed, as the times of saved edits are of another clock.
	local joined = nil --: is(joined, Optional(Joined))
	return setmetatable({ content = pieces.of(text), joined = joined, anchor = saved and saved.anchor or #text, caret = saved and saved.caret or #text,
		affinity = saved and saved.affinity or "down", multiline = multiline, password = password, can_change = opts.can_change ~= false, now_ms = opts.now_ms,
		done = copied(saved and saved.done or {}), undone = copied(saved and saved.undone or {}), closed = true, shown = shown, heard = heard, following = following }, Text)
end

function Text:length() return self.content.bytes end

function Text:between(from, to) return pieces.between(self.content, from, to) end

function Text:text()
	local known, content = self.joined, self.content
	if known and known.of == content then return known.text end
	local text = pieces.whole(content)
	self.joined = { of = content, text = text }
	return text
end

-- Another list each time, so that one can stop while it is told.
function Text:follow(hear)
	--: is(hear, Hearing)
	local function without()
		local out = {} --: is(out, List(Hearing))
		for _, one in ipairs(self.following) do if one ~= hear then out[#out + 1] = one end end
		return out
	end
	local all = without()
	all[#all + 1] = hear
	self.following = all
	return function() self.following = without() end
end
--: is_function(Text.follow, { Text, Hearing }, { Function({}, {}) })

function Text:out()
	if self.password then return nil end
	local saved = { text = self:text(), anchor = self.anchor, caret = self.caret, affinity = self.affinity,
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

function Text:let_change(so)
	--: is(so, Boolean)
	before(self)
	self.can_change = so
end

function Text:selection() return min(self.anchor, self.caret), max(self.anchor, self.caret) end

function Text:selected_text()
	local a, b = self:selection()
	if a == b or self.password then return nil end
	return self:between(a, b)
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

function Text:select_all() self:select(0, self:length()) end

local function is_space(s)
	--: is(s, String)
	return s:find("^%s") ~= nil
end

-- Whether edit e goes on from last, so that they are undone together: in each of its places.
local function continues(e, last)
	--: is(e, Edit)
	--: is(last, Edit)
	if e.kind ~= last.kind or e.at - last.at >= COALESCE_MS or #e.parts ~= #last.parts then return false end
	-- How much further the text is by what last did before a place.
	local shift = 0
	for i, one in ipairs(e.parts) do
		local own = last.parts[i]
		if not own then return false end
		local at = own.pos + shift
		if e.kind == "type" then
			if one.pos ~= at + #own.inserted or is_space(own.inserted:sub(-1)) and not is_space(one.inserted) then return false end
		elseif e.kind == "delete_before" then
			if one.pos + #one.removed ~= at then return false end
		elseif e.kind ~= "delete_after" or one.pos ~= at then return false end
		shift = shift + #own.inserted - #own.removed
	end
	return true
end
--: is_function(continues, { Edit, Edit }, { Boolean })

local function record(self, e)
	--: is(self, Text)
	--: is(e, Edit)
	self.undone = {}
	local done = self.done
	local last = done[#done]
	if last and not self.closed and continues(e, last) then
		for i, own in ipairs(last.parts) do
			local one = e.parts[i]
			if one and e.kind == "type" then
				own.inserted = own.inserted .. one.inserted
			elseif one and e.kind == "delete_before" then
				own.pos, own.removed = own.pos - #one.removed, one.removed .. own.removed
			elseif one then
				own.removed = own.removed .. one.removed
			end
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

-- Does what parts say, or takes it back, and selects the last of selected.
local function apply(self, parts, is_back, selected)
	--: is(self, Text)
	--: is(parts, List(Part))
	--: is(is_back, Boolean)
	--: is(selected, List(Selection))
	-- All as places in the text as it is now, from the last to the first, so that none moves another.
	local places, shift = {}, 0
	--: is(places, List(Number))
	for i, one in ipairs(parts) do
		places[i] = one.pos + shift
		if is_back then shift = shift + #one.inserted - #one.removed end
	end
	local content = self.content
	for i = #parts, 1, -1 do
		local one, pos = parts[i], places[i]
		if one and pos then
			content = pieces.replaced(content, pos, pos + #(is_back and one.inserted or one.removed), is_back and one.removed or one.inserted)
		end
	end
	self.content = content
	local last = selected[#selected]
	if last then self.anchor, self.caret, self.affinity = last.anchor, last.caret, "down" end
	local shown, following = self.shown, self.following
	for i = #parts, 1, -1 do
		local one, pos = parts[i], places[i]
		if one and pos then
			local from, to = is_back and one.inserted or one.removed, is_back and one.removed or one.inserted
			-- The layout comes last, as it asks for what some of them keep, such as what is bold.
			for _, hear in ipairs(following) do hear(pos, pos + #from, to) end
			if shown then shown.replaced(pos, pos + #from, to) end
		end
	end
end
--: is_function(apply, { Text, List(Part), Boolean, List(Selection) }, {})

-- Whether all parts are in the text, in its order, and remove what is there.
local function fits(text, parts)
	--: is(text, pieces.Pieces)
	--: is(parts, List(Part))
	local at = 0
	for i, one in ipairs(parts) do
		if one.pos < at or i > 1 and one.pos == at or one.pos + #one.removed > text.bytes or pieces.between(text, one.pos, one.pos + #one.removed) ~= one.removed then return false end
		at = one.pos + #one.removed
	end
	return #parts > 0
end
--: is_function(fits, { pieces.Pieces, List(Part) }, { Boolean })

function M.taken_back(text, e)
	--: is(text, String)
	--: is(e, Edit)
	local out, at, shift = {}, 0, 0
	--: is(out, List(String))
	for _, one in ipairs(e.parts) do
		out[#out + 1] = text:sub(at + 1, one.pos + shift)
		out[#out + 1] = one.removed
		at = one.pos + shift + #one.inserted
		shift = shift + #one.inserted - #one.removed
	end
	out[#out + 1] = text:sub(at + 1)
	return table.concat(out)
end
--: is_function(M.taken_back, { String, Edit }, { String })

function Text:replace(a, b, s, kind, anchor, caret)
	--: is(a, Number)
	--: is(b, Number)
	--: is(kind, String)
	--: is(s, String)
	--: is(anchor, Optional(Number))
	--: is(caret, Optional(Number))
	before(self)
	local removed = self:between(a, b)
	local after = { anchor = anchor or a + #s, caret = caret or a + #s }
	--: is(after, Selection)
	if removed == s then
		if s ~= "" then self:select(after.anchor, after.caret) end
		return
	end
	self:change({ { pos = a, removed = removed, inserted = s } }, kind, { after })
end

function Text:change(parts, kind, after)
	--: is(parts, List(Part))
	--: is(kind, String)
	--: is(after, List(Selection))
	if not fits(self.content, parts) then error("an edit of another text", 2) end
	before(self)
	local was = { { anchor = self.anchor, caret = self.caret } }
	--: is(was, List(Selection))
	apply(self, parts, false, after)
	record(self, { parts = parts, before = was, after = after, kind = kind, at = self.now_ms() })
end
--: is_function(Text.change, { Text, List(Part), String, List(Selection) }, {})

function Text:again(e)
	--: is(e, Edit)
	if not fits(self.content, e.parts) then error("an edit of another text", 0) end
	before(self)
	apply(self, e.parts, false, e.after)
	self.closed = true
	record(self, e)
	self.closed = true
end

local function insert(self, text, kind)
	--: is(self, Text)
	--: is(text, String)
	if not self.can_change then return end
	if self.multiline then text = text:gsub("\r\n", "\n") else text = one_line(text) end
	local a, b = self:selection()
	self:replace(a, b, text, kind)
end

function Text:type(text) insert(self, text, "type") end

function Text:paste(text) insert(self, text, "paste") end

function Text:compose(text) insert(self, text, "ime") end

function Text:set_text(text)
	if not self.multiline then text = one_line(text) end
	self:replace(0, self:length(), text, "set")
end

function Text:undo()
	before(self)
	local e = table.remove(self.done)
	if not e then return end
	apply(self, e.parts, true, e.before)
	self.closed = true
	self.undone[#self.undone + 1] = e
	tell(self, "undo", e)
end

function Text:redo()
	before(self)
	local e = table.remove(self.undone)
	if not e then return end
	apply(self, e.parts, false, e.after)
	self.closed = true
	self.done[#self.done + 1] = e
	tell(self, "redo", e)
end

M.Text = Text

return M
