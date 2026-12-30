-- A text that is being edited, without what it looks like: the text, what is selected, and what can be undone. It needs no
-- fonts. Whoever shows it (text.editor) is told before it changes and what was replaced.
--
--   edit.new(opts) -> on; opts: { text (default "") or content (as on.content), multiline, password, can_change (default true), now_ms(), saved (what out() gave some
--     time, which counts instead of text) }
--     Without multiline, line breaks in what is put in become spaces. A password is never handed out as selected_text.
--   on.content: the text, as text.piece_tree has it: a value that later edits don't change. on:length(), on:between(from, to): of it
--   on:text() -> all of it as one string. Expensive for a text of more than KEPT bytes after an edit, each time, as this would be a second copy if it were kept
--   on.anchor, on.caret: byte offsets, at grapheme cluster boundaries; the selection is what lies between them.
--     on.affinity: "down" or "up", for a caret where a line is broken
--   on.selected: all selections; the last one is the main one, which anchor, caret and affinity are of. None overlaps another. on:in_order() -> the same, in the order of the text
--     on:select_several(all): the main one last; those that overlap become one
--   on:put(texts, kind): replaces each selection, in the order of the text, by the text at its index, or all by the only one
--   on.is_fixed: it was made with can_change = false, so nothing may change it. Where only can_change is false, no person is editing it now, but the program can still change it for them
--   on.can_change: whether a person can. Without it, type, paste and compose do nothing, and neither does what an editor has for
--     deleting; whatever else changes the text is the program's, and does. on:let_change(so)
--   on:out() -> text, selection and what can be undone, as plain data that nothing done to it changes. nil for a password.
--   on:state() -> the same with the text as on.content is, which costs nothing. Not for a password
--   on:selection() -> its start and its end; on:selected_text() -> string, or nil when nothing is selected or it's a password. Of several, one line for each
--   on:select(anchor, caret, affinity), on:select_all()
--   on:type(text): replaces each selection with typed text; consecutive typing is undone a word at a time.
--   on:paste(text): replaces each selection, undone on its own; if there are as many lines as selections, each gets one. on:compose(text): the same with what an input method gives
--   on:set_text(text): replaces it all, as one edit. on:start_over(text): another text, of which nothing can be undone
--   on:replace(a, b, s, kind, anchor, caret): bytes [a, b) by s. kind: "type", "delete_before" and "delete_after" are undone
--     together with neighbors of their kind; any other stands alone. Without anchor and caret, the caret goes after s.
--   on:change(parts, kind, after): several places as one edit, which is undone as one. parts: in the order of the text, which each speaks of as it is before the edit, and none overlaps another. after: the selections then
--   on:undo(), on:redo()
--   on:together(is_on, is_back): from now on, each edit that doesn't touch a place of the one before it becomes one edit with that, which is undone as one, whatever their kinds and whenever they're made;
--     or no longer, and is_back: that one edit is undone, if it's still the last. For several changes that one gesture makes (ui.persistent_state's stroke). Twins share it
--   on:know(content): a version of the text that is in memory anyway, as the file has it. What undoing brings back shares it, so that it isn't there twice and comparing the two is fast. nil: none
--   on.stuck(is_forth): a step couldn't be undone (or, is_forth, redone), as its long text can't be read any more; nothing has changed
--   on.heard(how, edit): what was done just now, for whoever writes that down; there can be one. "new": this edit; "more": the last one goes on, and is this by now; "undo", "redo": of this one; "anew": it started over, and the edit says nothing
--   on:follow(hear) -> stop: hear(a, b, s) runs after each change, also an undo: the bytes from a to before b have just become s. For who keeps something about the text, whether it's shown or not; there can
--     be several. An edit with several parts tells of the last one first, when on.content has all of them already
--   on:again(edit): does one that was told so some time ago
--   on:twin() -> the same text once more, for another place where it's shown and edited: with one content, and one list of what can be undone, but with its own selection, can_change, heard, followers and shown. on.heard is only
--     told by the one where something was done. on:leave(): this one isn't shown any more, and goes its own way from now on. on:hold(content): puts the same text there, sharing more with others in memory
--   on.shown: who is told; there can be one. before(): it may be selected or changed now; replaced(a, b, s)
--   edit.one_line(s): s with its line breaks as spaces. edit.taken_back(content, edit) -> the content as it was before this edit, which was the last one done to it
local pieces = require("text.piece_tree")

local M = {}

local max, min = math.max, math.min

-- Edits of one kind at adjacent places closer together than this (ms) are
-- undone together.
local COALESCE_MS = 1000
local UNDO_LIMIT = 500
local KEPT = 2 ^ 20
-- LuaJIT gives the memory of strings from 128 KB on back to the system.
local HELD = 262144

-- A long text that only undoing or redoing needs. between(from, to): its bytes, or nil if they can't be read. At first it has the text itself; whoever writes the edits down (pdog.journal)
-- puts one there that reads the file, so that memory doesn't have the text. All copies of an edit have the same one.
--: TextSource = { bytes = Number, read_text_range = Function({ Number, Number }, { Optional(String) }) }
-- What is replaced in the text as it is: the bytes from `from` to before `to`.
--: Going = { from = Number, to = Number, text = String }
-- What an edit did in one place: at the byte pos of the text as it was before the edit. In what can be undone and redone, a text of HELD bytes or more is in removed_held or inserted_held, and "" here.
--: TextReplacement = { pos = Number, removed = String, inserted = String, removed_held = Optional(TextSource), inserted_held = Optional(TextSource) }
-- parts: at least one, in the order of the text. before, after: the selections, the main one last. at: when, in now_ms'.
-- affinity: "down" if nothing is said. goal: the x that the caret keeps while it is moved up and down.
--: Selection = { anchor = Number, caret = Number, affinity = Optional(String), goal = Optional(Number) }
--: SavedTextState = { content = pieces.PieceTree, anchor = Number, caret = Number, affinity = String, undo_stack = List(Edit), redo_stack = List(Edit) }
--: State = { content = pieces.PieceTree, anchor = Number, caret = Number, affinity = String, undo_stack = List(Edit), redo_stack = List(Edit) }
--: Edit = { edit_category = String, replacements = List(TextReplacement), selections_before = List(Selection), selections_after = List(Selection), edited_at_ms = Number }
--: Hearing = Function({ Number, Number, String }, {})
-- shares(content): the text it has by now, but sharing more with others in memory.
--: Showing = { before = Function({}, {}), replaced = Function({ Number, Number, String }, {}), shares = Optional(Function({ pieces.PieceTree }, {})) }

local function one_line(s)
	--: is(s, String)
	--: returns(String)
	return (s:gsub("\r\n", " "):gsub("[\r\n\v\f]", " "):gsub("\194\133", " "):gsub("\226\128[\168\169]", " "))
end

M.one_line = one_line

-- The text as one string, and what it was put together from.
--: Joined = { of = pieces.PieceTree, text = String }
-- Edits are becoming one (together). edit: the one they have become so far, which is in `done`.
--: Joining = { edit = Optional(Edit) }

local Text = {}
Text.__index = Text

local function copied_selections(all)
	--: is(all, List(Selection))
	--: returns(List(Selection))
	local copy = {}
	--: is(copy, List(Selection))
	for i, one in ipairs(all) do copy[i] = { anchor = one.anchor, caret = one.caret } end
	return copy
end

local function held(text, before)
	--: is(text, String); is(before, Optional(TextSource))
	--: returns(String, Optional(TextSource))
	if before or #text < HELD then return text, before end
	local own = { bytes = #text, read_text_range = function(from, to) return text:sub(from + 1, to) end } --: is(own, TextSource)
	return "", own
end
-- nil if it can't be read any more.
local function whole(text, own)
	--: is(text, String); is(own, Optional(TextSource))
	--: returns(Optional(String))
	if own then return own.read_text_range(0, own.bytes) end
	return text
end

local function copied(edits)
	--: is(edits, List(Edit))
	--: returns(List(Edit))
	local copy = {}
	--: is(copy, List(Edit))
	for i, e in ipairs(edits) do
		local parts = {}
		--: is(parts, List(TextReplacement))
		for j, one in ipairs(e.replacements) do parts[j] = { pos = one.pos, removed = one.removed, inserted = one.inserted, removed_held = one.removed_held, inserted_held = one.inserted_held } end
		copy[i] = { edit_category = e.edit_category, replacements = parts, edited_at_ms = e.edited_at_ms, selections_before = copied_selections(e.selections_before), selections_after = copied_selections(e.selections_after) }
	end
	return copy
end

local function new_text(opts)
	--: Options = { text = Optional(String), content = Optional(pieces.PieceTree), multiline = Optional(Boolean), password = Optional(Boolean), can_change = Optional(Boolean), now_ms = Function({}, { Number }), saved_state = Optional(SavedTextState) }
	--: is(opts, Options)
	--: returns(Text)
	local saved = opts.saved_state
	local multiline, password = opts.multiline or false, opts.password or false
	local content = saved and saved.content or opts.content or pieces.from_text(opts.text or "")
	if not multiline then content = pieces.from_text(one_line(pieces.get_text(content))) end
	local shown = nil
	--: is(shown, Optional(Showing))
	local heard = nil
	--: is(heard, Optional(Function({ String, Edit }, {})))
	local stuck = nil --: is(stuck, Optional(Function({ Boolean }, {})))
	local following = {}
	--: is(following, List(Hearing))
	-- Closed, as the times of saved edits are of another clock.
	local joined = nil --: is(joined, Optional(Joined))
	local joining = nil --: is(joining, Optional(Joining))
	local twins = {} --: is(twins, List(Text))
	local finish = content.bytes
	local anchor, caret, affinity = saved and saved.anchor or finish, saved and saved.caret or finish, saved and saved.affinity or "down"
	local selected = { { anchor = anchor, caret = caret, affinity = affinity } }
	--: is(selected, List(Selection))
	return setmetatable({ joining = joining, content = content, joined = joined, anchor = anchor, caret = caret, affinity = affinity, selected = selected, multiline = multiline, password = password, can_change = opts.can_change ~= false, is_fixed = opts.can_change == false, now_ms = opts.now_ms,
		undo_stack = copied(saved and saved.undo_stack or {}), redo_stack = copied(saved and saved.redo_stack or {}), closed = true, shown = shown, on_edit_history_changed = heard, stuck = stuck, following = following, twins = twins }, Text)
end

-- `done` and `undone` are the same lists in all twins, so they're only ever changed in place.
function Text:twin()
	local new = new_text({ content = self.content, multiline = self.multiline, password = self.password, can_change = self.can_change, now_ms = self.now_ms, saved_state = nil })
	new.is_fixed = self.is_fixed
	new.undo_stack, new.redo_stack, new.known, new.joined = self.undo_stack, self.redo_stack, self.known, self.joined
	local all = self.twins
	if #all == 0 then all[1] = self end
	all[#all + 1] = new
	new.twins = all
	new:select(0, 0)
	return new
end

function Text:detach()
	for i, one in ipairs(self.twins) do if one == self then table.remove(self.twins, i) break end end
	local alone = {} --: is(alone, List(Text))
	self.twins, self.undo_stack, self.redo_stack = alone, copied(self.undo_stack), copied(self.redo_stack)
end

function Text:set_content(content)
	--: is(content, pieces.PieceTree)
	--: returns()
	self.content = content
	for _, one in ipairs(self.twins) do one.content = content end
end

local function clear(edits)
	--: is(edits, List(Edit))
	--: returns()
	while #edits > 0 do table.remove(edits) end
end

M.new = new_text

function Text:length() return self.content.bytes end

function Text:get_text_range(from, to) return pieces.get_text_range(self.content, from, to) end

function Text:text()
	local known, content = self.joined, self.content
	if known and known.of == content then return known.text end
	local text = pieces.get_text(content)
	if #text <= KEPT then self.joined = { of = content, text = text } else self.joined = nil end
	return text
end

-- Another list each time, so that one can stop while it is told.
function Text:follow(hear)
	--: is(hear, Hearing)
	--: returns(Function({}, {}))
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

function Text:state()
	local state = { content = self.content, anchor = self.anchor, caret = self.caret, affinity = self.affinity, undo_stack = copied(self.undo_stack), redo_stack = copied(self.redo_stack) }
	--: is(state, State)
	return state
end

function Text:create_saved_state()
	if self.password then return nil end
	local saved = { content = self.content, anchor = self.anchor, caret = self.caret, affinity = self.affinity,
		undo_stack = copied(self.undo_stack), redo_stack = copied(self.redo_stack) }
	--: is(saved, SavedTextState)
	return saved
end

local function tell(self, how, e)
	--: is(self, Text)
	--: is(how, String)
	--: is(e, Edit)
	--: returns()
	local heard = self.on_edit_history_changed
	if heard then heard(how, e) end
end

local function before(self)
	--: is(self, Text)
	--: returns()
	local shown = self.shown
	if shown then shown.before() end
end
-- Before the text itself changes, which all twins show.
local function before_all(self)
	--: is(self, Text)
	--: returns()
	before(self)
	for _, one in ipairs(self.twins) do if one ~= self then before(one) end end
end

function Text:let_change(so)
	--: is(so, Boolean)
	--: returns()
	before(self)
	self.can_change = so
end

function Text:selection() return min(self.anchor, self.caret), max(self.anchor, self.caret) end

-- Selections as they are kept: the overlapping ones as one, in the order of the text but for the main one, which is last.
local function without_overlaps(all)
	--: is(all, List(Selection))
	--: returns(List(Selection))
	if #all == 1 then return all end
	local main, sorted, out = all[#all], {}, {}
	--: is(sorted, List(Selection))
	--: is(out, List(Selection))
	for i, one in ipairs(all) do sorted[i] = one end
	table.sort(sorted, function(a, b)
		--: is(a, Selection)
		--: is(b, Selection)
		local x, y = min(a.anchor, a.caret), min(b.anchor, b.caret)
		if x ~= y then return x < y end
		return max(a.anchor, a.caret) < max(b.anchor, b.caret)
	end)
	local last = nil
	--: is(last, Optional(Selection))
	for _, one in ipairs(sorted) do
		local from, to = min(one.anchor, one.caret), max(one.anchor, one.caret)
		local start, finish = last and min(last.anchor, last.caret) or 0, last and max(last.anchor, last.caret) or 0
		if last and (from < finish or from == finish and (from == to or start == finish)) then
			local a, b, is_back = start, max(finish, to), one.caret < one.anchor
			if start == finish then is_back = one.caret < one.anchor elseif from == to then is_back = last.caret < last.anchor end
			local both = { anchor = is_back and b or a, caret = is_back and a or b, affinity = one.affinity }
			--: is(both, Selection)
			if last == main or one == main then main = both end
			out[#out], last = both, both
		else
			out[#out + 1], last = one, one
		end
	end
	local ordered = {}
	--: is(ordered, List(Selection))
	for _, one in ipairs(out) do if one ~= main then ordered[#ordered + 1] = one end end
	if main then ordered[#ordered + 1] = main end
	return ordered
end

local function choose(self, all)
	--: is(self, Text)
	--: is(all, List(Selection))
	--: returns()
	local selected = without_overlaps(all)
	local main = selected[#selected]
	if main then self.selected, self.anchor, self.caret, self.affinity = selected, main.anchor, main.caret, main.affinity or "down" end
end

function Text:in_order()
	--: returns(List(Selection))
	local out = {}
	--: is(out, List(Selection))
	for i, one in ipairs(self.selected) do out[i] = one end
	table.sort(out, function(a, b)
		--: is(a, Selection)
		--: is(b, Selection)
		return min(a.anchor, a.caret) < min(b.anchor, b.caret)
	end)
	return out
end

function Text:selected_text()
	if self.password then return nil end
	local out = {}
	--: is(out, List(String))
	for _, one in ipairs(self:in_order()) do
		if one.anchor ~= one.caret then out[#out + 1] = self:get_text_range(min(one.anchor, one.caret), max(one.anchor, one.caret)) end
	end
	if #out == 0 then return nil end
	return table.concat(out, "\n")
end

function Text:select(anchor, caret, affinity)
	--: is(anchor, Number)
	--: is(caret, Number)
	--: is(affinity, Optional(String))
	--: returns()
	self:select_several({ { anchor = anchor, caret = caret, affinity = affinity } })
end

function Text:select_several(all)
	--: is(all, List(Selection))
	--: returns()
	before(self)
	choose(self, all)
	-- Edits before and after a move are undone apart.
	self.closed = true
end

function Text:select_all() self:select(0, self:length()) end

local function is_space(s)
	--: is(s, String)
	--: returns(Boolean)
	return s:find("^%s") ~= nil
end

-- Whether edit e goes on from last, so that they are undone together: in each of its places.
local function continues(e, last)
	--: is(e, Edit)
	--: is(last, Edit)
	--: returns(Boolean)
	if e.edit_category ~= last.edit_category or e.edited_at_ms - last.edited_at_ms >= COALESCE_MS or #e.replacements ~= #last.replacements then return false end
	for _, one in ipairs(last.replacements) do if one.removed_held or one.inserted_held then return false end end
	-- How much further the text is by what last did before a place.
	local shift = 0
	for i, one in ipairs(e.replacements) do
		local own = last.replacements[i]
		if not own then return false end
		local at = own.pos + shift
		if e.edit_category == "type" then
			if one.pos ~= at + #own.inserted or is_space(own.inserted:sub(-1)) and not is_space(one.inserted) then return false end
		elseif e.edit_category == "delete_before" then
			if one.pos + #one.removed ~= at then return false end
		elseif e.edit_category ~= "delete_after" or one.pos ~= at then return false end
		shift = shift + #own.inserted - #own.removed
	end
	return true
end

-- The parts of an edit that does what `last` did and then what e did, or nil if a place of e touches one of last, or one of them has a long text.
local function parts_with(last, e)
	--: is(last, Edit)
	--: is(e, Edit)
	--: returns(Optional(List(TextReplacement)))
	local own, out, i = last.replacements, {}, 1 --: is(out, List(TextReplacement))
	for _, one in ipairs(own) do if one.removed_held or one.inserted_held then return nil end end
	-- How much further the text is by what last did before a place.
	local shift = 0
	for _, one in ipairs(e.replacements) do
		if one.removed_held or one.inserted_held or #one.removed >= HELD or #one.inserted >= HELD then return nil end
		local before = own[i]
		while before and before.pos + shift + #before.inserted < one.pos do
			out[#out + 1], shift, i = before, shift + #before.inserted - #before.removed, i + 1
			before = own[i]
		end
		if before and before.pos + shift <= one.pos + #one.removed then return nil end
		out[#out + 1] = { pos = one.pos - shift, removed = one.removed, inserted = one.inserted }
	end
	for j = i, #own do out[#out + 1] = own[j] end
	return out
end

local function record(self, e)
	--: is(self, Text)
	--: is(e, Edit)
	--: returns()
	clear(self.redo_stack)
	local done = self.undo_stack
	local last = done[#done]
	local joining = self.joining
	local both = joining and last and joining.edit == last and parts_with(last, e)
	if joining and last and both then
		last.replacements, last.selections_after, last.edited_at_ms = both, e.selections_after, e.edited_at_ms
		tell(self, "more", last)
	elseif last and not joining and not self.closed and continues(e, last) then
		for i, own in ipairs(last.replacements) do
			local one = e.replacements[i]
			if one and e.edit_category == "type" then
				own.inserted = own.inserted .. one.inserted
			elseif one and e.edit_category == "delete_before" then
				own.pos, own.removed = own.pos - #one.removed, one.removed .. own.removed
			elseif one then
				own.removed = own.removed .. one.removed
			end
		end
		last.selections_after, last.edited_at_ms = e.selections_after, e.edited_at_ms
		tell(self, "more", last)
	else
		-- Another list, as this one is that of whoever has made the edit.
		local parts = {} --: is(parts, List(TextReplacement))
		for i, one in ipairs(e.replacements) do
			local removed, removed_held = held(one.removed, one.removed_held)
			local inserted, inserted_held = held(one.inserted, one.inserted_held)
			parts[i] = { pos = one.pos, removed = removed, inserted = inserted, removed_held = removed_held, inserted_held = inserted_held }
		end
		e.replacements = parts
		done[#done + 1] = e
		if #done > UNDO_LIMIT then table.remove(done, 1) end
		if joining then joining.edit = e end
		tell(self, "new", e)
	end
	self.closed = false
end

-- Where a place in the text is after each of these was replaced, the last one first. Text that comes in exactly there is behind it.
local function moved_by(places, at)
	--: is(places, List(Going)); is(at, Number)
	--: returns(Number)
	for i = #places, 1, -1 do
		local one = places[i]
		if one and at >= one.to and at > one.from then at = at + #one.text - (one.to - one.from)
		elseif one and at > one.from then at = one.from end
	end
	return at
end

-- Does what parts say, or takes it back, and selects the last of selected. Whether it could be done: not if a long text can't be read, and then nothing has changed.
local function apply(self, parts, is_back, selected)
	--: is(self, Text)
	--: is(parts, List(TextReplacement))
	--: is(is_back, Boolean)
	--: is(selected, List(Selection))
	--: returns(Boolean)
	-- All as places in the text as it is now, from the last to the first, so that none moves another.
	local places, shift = {}, 0
	--: is(places, List(Going))
	local is_long = false
	for i, one in ipairs(parts) do
		local gone, gone_held, text, text_held = one.removed, one.removed_held, one.inserted, one.inserted_held
		if is_back then gone, gone_held, text, text_held = text, text_held, gone, gone_held end
		local count, new = gone_held and gone_held.bytes or #gone, whole(text, text_held)
		if not new then return false end
		is_long = is_long or #new >= HELD
		places[i] = { from = one.pos + shift, to = one.pos + shift + count, text = new }
		if is_back then shift = shift + count - #new end
	end
	local content = self.content
	for i = #places, 1, -1 do
		local one = places[i]
		if one then content = pieces.replaced(content, one.from, one.to, one.text) end
	end
	-- What comes back is another string than the one that `known` may still have of the same text.
	local known = self.known
	if known and is_long then content = pieces.sharing(content, known) end
	self:set_content(content)
	choose(self, selected)
	for _, one in ipairs(self.twins) do
		if one ~= self then
			local own = {} --: is(own, List(Selection))
			for i, each in ipairs(one.selected) do own[i] = { anchor = moved_by(places, each.anchor), caret = moved_by(places, each.caret), affinity = each.affinity } end
			choose(one, own)
			-- What is typed next there is a step of its own.
			one.closed = true
		end
	end
	local function tell_shown(on)
		--: is(on, Text)
		--: returns()
		local shown, following = on.shown, on.following
		for i = #places, 1, -1 do
			local one = places[i]
			if one then
				-- The layout comes last, as it asks for what some of them keep, such as what is bold.
				for _, hear in ipairs(following) do hear(one.from, one.to, one.text) end
				if shown then shown.replaced(one.from, one.to, one.text) end
			end
		end
		local shares = shown and shown.shares
		if shares and is_long then shares(content) end
	end
	tell_shown(self)
	-- Another list, as one can leave because of what it's told.
	local others = {} --: is(others, List(Text))
	for _, one in ipairs(self.twins) do if one ~= self then others[#others + 1] = one end end
	for _, one in ipairs(others) do tell_shown(one) end
	return true
end

-- Whether the text has at `at` what is held.
local function has(text, at, own)
	--: is(text, pieces.PieceTree); is(at, Number); is(own, TextSource)
	--: returns(Boolean)
	if at + own.bytes > text.bytes then return false end
	for from = 0, own.bytes - 1, KEPT do
		local to = min(from + KEPT, own.bytes)
		if own.read_text_range(from, to) ~= pieces.get_text_range(text, at + from, at + to) then return false end
	end
	return true
end
-- Whether all parts are in the text, in its order, and remove what is there.
local function fits(text, parts)
	--: is(text, pieces.PieceTree)
	--: is(parts, List(TextReplacement))
	--: returns(Boolean)
	local at = 0
	for _, one in ipairs(parts) do
		local removed, own = one.removed, one.removed_held
		if one.pos < at then return false end
		if own then
			if not has(text, one.pos, own) then return false end
		elseif one.pos + #removed > text.bytes or pieces.get_text_range(text, one.pos, one.pos + #removed) ~= removed then return false end
		at = one.pos + (own and own.bytes or #removed)
	end
	return #parts > 0
end

function M.taken_back(content, e)
	--: is(content, pieces.PieceTree)
	--: is(e, Edit)
	--: returns(pieces.PieceTree)
	-- From the first on, so that all before each is as it was already.
	for _, one in ipairs(e.replacements) do
		local inserted = one.inserted_held
		content = pieces.replaced(content, one.pos, one.pos + (inserted and inserted.bytes or #one.inserted), whole(one.removed, one.removed_held) or "")
	end
	return content
end

function Text:replace(a, b, s, kind, anchor, caret)
	--: is(a, Number)
	--: is(b, Number)
	--: is(kind, String)
	--: is(s, String)
	--: is(anchor, Optional(Number))
	--: is(caret, Optional(Number))
	--: returns()
	before(self)
	local removed = self:get_text_range(a, b)
	local after = { anchor = anchor or a + #s, caret = caret or a + #s }
	--: is(after, Selection)
	if removed == s then
		if s ~= "" then self:select(after.anchor, after.caret) end
		return
	end
	self:change({ { pos = a, removed = removed, inserted = s } }, kind, { after })
end

function Text:change(parts, kind, after)
	--: is(parts, List(TextReplacement))
	--: is(kind, String)
	--: is(after, List(Selection))
	--: returns()
	if not fits(self.content, parts) then error("an edit of another text", 2) end
	before_all(self)
	local was = copied_selections(self.selected)
	apply(self, parts, false, after)
	record(self, { replacements = parts, selections_before = was, selections_after = copied_selections(self.selected), edit_category = kind, edited_at_ms = self.now_ms() })
end

function Text:replay_edit(e)
	--: is(e, Edit)
	--: returns()
	if not fits(self.content, e.replacements) then error("an edit of another text", 0) end
	before_all(self)
	if not apply(self, e.replacements, false, e.selections_after) then error("a text that can't be read", 0) end
	self.closed = true
	record(self, e)
	self.closed = true
end

local function insert(self, text, kind)
	--: is(self, Text)
	--: is(text, String)
	--: returns()
	if not self.can_change then return end
	if self.multiline then text = text:gsub("\r\n", "\n") else text = one_line(text) end
	local texts = { text }
	--: is(texts, List(String))
	if kind == "paste" and #self.selected > 1 then
		local lines = {}
		--: is(lines, List(String))
		for line in (text:gsub("\n$", "") .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
		if #lines == #self.selected then texts = lines end
	end
	self:replace_selections(texts, kind)
end

function Text:replace_selections(texts, kind)
	--: is(texts, List(String))
	--: is(kind, String)
	--: returns()
	local parts, after, shift = {}, {}, 0
	--: is(parts, List(TextReplacement))
	--: is(after, List(Selection))
	local main, main_at = self.selected[#self.selected], 1
	for i, one in ipairs(self:in_order()) do
		local from, to = min(one.anchor, one.caret), max(one.anchor, one.caret)
		local text = texts[i] or texts[1] or ""
		if from < to or text ~= "" then parts[#parts + 1] = { pos = from, removed = self:get_text_range(from, to), inserted = text } end
		local at = from + shift + #text
		after[i], shift = { anchor = at, caret = at }, shift + #text - (to - from)
		if one == main then main_at = i end
	end
	local last = after[main_at]
	if #parts == 0 or not last then return end
	table.remove(after, main_at)
	after[#after + 1] = last
	self:change(parts, kind, after)
end

-- Moves what is selected to `at`, as one step to undo, and selects it there. Several selections stay where they are.
function Text:move(at)
	--: is(at, Number)
	--: returns()
	local from, to = self:selection()
	if not self.can_change or #self.selected > 1 or at >= from and at <= to then return end
	local moved = self:get_text_range(from, to)
	local out, into = { pos = from, removed = moved, inserted = "" }, { pos = at, removed = "", inserted = moved } --: is(out, TextReplacement); is(into, TextReplacement)
	local first = at < from and at or at - #moved
	self:change(at < from and { into, out } or { out, into }, "paste", { { anchor = first, caret = first + #moved } })
end

function Text:type_text(text) insert(self, text, "type") end

function Text:paste(text) insert(self, text, "paste") end

function Text:compose(text) insert(self, text, "ime") end

function Text:set_text(text)
	if not self.multiline then text = one_line(text) end
	self:replace(0, self:length(), text, "set")
end

function Text:start_over(text)
	--: is(text, String)
	--: returns()
	self:set_text(text)
	self:select(0, 0)
	local last = self.undo_stack[#self.undo_stack]
	clear(self.undo_stack)
	clear(self.redo_stack)
	self.closed = true
	if last then tell(self, "anew", last) end
end

function Text:know(content)
	--: is(content, Optional(pieces.PieceTree))
	--: returns()
	self.known = content
	for _, one in ipairs(self.twins) do one.known = content end
end

local function is_stuck(self, is_forth)
	--: is(self, Text); is(is_forth, Boolean)
	--: returns()
	local tell_ = self.stuck
	if tell_ then tell_(is_forth) end
end

function Text:undo()
	before_all(self)
	local e = table.remove(self.undo_stack)
	if not e then return end
	if not apply(self, e.replacements, true, e.selections_before) then
		self.undo_stack[#self.undo_stack + 1] = e
		return is_stuck(self, false)
	end
	self.closed = true
	self.redo_stack[#self.redo_stack + 1] = e
	tell(self, "undo", e)
end

function Text:together(is_on, is_back)
	--: is(is_on, Boolean)
	--: is(is_back, Boolean)
	--: returns()
	local was, now = self.joining, is_on and { edit = nil } or nil --: is(now, Optional(Joining))
	self.joining = now
	for _, one in ipairs(self.twins) do one.joining = now end
	local e = was and was.edit
	if is_back and e and self.undo_stack[#self.undo_stack] == e then self:undo() end
end

function Text:redo()
	before_all(self)
	local e = table.remove(self.redo_stack)
	if not e then return end
	if not apply(self, e.replacements, false, e.selections_after) then
		self.redo_stack[#self.redo_stack + 1] = e
		return is_stuck(self, true)
	end
	self.closed = true
	self.undo_stack[#self.undo_stack + 1] = e
	tell(self, "redo", e)
end

M.Text = Text

return M
