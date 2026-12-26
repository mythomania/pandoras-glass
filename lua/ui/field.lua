-- A text that is being edited, and who has to know that it changed. Get one from ui.kept. How it's drawn is said in ui.typing.
--
--   field.on: the text, as text.edit has it; whoever does something to it calls field:touched() afterwards
--   field:adopt(options): takes over changed, and can_change if that says something
--   field:can_change(), field:let_change(so): whether a person can type in it. If not, it can still be read, selected and copied, the caret goes
--     through it, and keys that would change it are left to whoever is around it
--   field:color(colored): from a writing.colorer, which was opened with the text that is in it now; it ends the one before. nil: none any more. field.coloring: what is known by now (writing.coloring), or nil
--   field:colored() -> a number that is another after each change of its colors alone
--   field:compare(base, how, colored): shows what differs from another Version of its text, and goes on doing so while it is edited. how: text.difference's, exact if nothing is said. colored: the colors of the base, from a writing.colorer. nil: ends that.
--     field.comparison: the text.comparison, or nil
--   field:write_as(code): it is code, with what that brings: Tab indents, a new line is indented like the one before, brackets that belong together are shown, and lines can be made comments. nil: it isn't.
--     field.code: what was said last
--   field:shown() -> a number that is another after each change; a part that asks for it is made again then
--   field:ask(): it wants the focus; field.asks: until it has it
--   field:select(anchor, caret) -> whether there are such places in the text; nothing is selected otherwise. field:selection() -> anchor, caret. In bytes, also in a page
--   field:replace_with(text): another text, by replacing only what differs, so that the caret stays where it is in the rest
--   field:can_step(is_forth), field:step(is_forth): takes back what was done last, or does it again
--   field:version() -> its text as it is now, to compare with (Version); fields.version(text) -> that of another text. field:is_at(version): whether its text is the same. field:go_to_change(): the caret goes to the first difference of its comparison
--   field:text(); field:has_lines(): whether it can have several
local changes = require("things.changes")
local colorers = require("writing.colorer")
local colorings = require("writing.coloring")
local comparisons = require("text.comparison")
local difference = require("text.difference")
local edits = require("text.edit")
local pieces = require("text.pieces")

local M = {}

-- From how many bytes on that are replaced it's compared which lines differ, how many lines at a time, and into how many places it's divided at most.
local LONG, MANY, MOST_PARTS = 4096, 100000, 10000
local EXACT = { ignores_space = false } --: is(EXACT, difference.How)

-- What a text was at some time, in pieces that it shares with the text itself as far as possible, so that comparing the two is cheap. To whoever uses fields it is nothing else.
--: local Version = pieces.Pieces

-- What is kept of it for the next start. As text.edit has it.
--: Saved = { text = String, anchor = Number, caret = Number, affinity = String, done = List(edits.Edit), undone = List(edits.Edit) }
-- changed(text): told of another text, but not of the one that the field begins with. text() -> it, which is expensive for a long one.
--: Options = { text = Optional(String), password = Optional(Boolean), multiline = Optional(Boolean), can_change = Optional(Boolean), now_ms = Function({}, { Number }), changed = Optional(Function({ Function({}, { String }) }, {})) }

-- line: what makes the rest of a line a comment; around: what a comment is between (as writing.languages has them). indent: one step of indentation if the text itself has none yet, a tab if nothing is said.
--: Code = { line = Optional(String), around = Optional(List(String)), indent = Optional(String) }

local Field = {}
Field.__index = Field

function M.new(o, saved)
	--: is(o, Options)
	--: is(saved, Optional(Saved))
	local before = nil
	--: is(before, Optional(edits.Saved))
	if saved then
		before = { text = saved.text, anchor = saved.anchor, caret = saved.caret, affinity = saved.affinity, done = saved.done, undone = saved.undone }
	end
	local on = edits.new({ text = o.text, password = o.password, multiline = o.multiline, can_change = o.can_change, now_ms = o.now_ms, saved = before })
	local coloring = nil
	--: is(coloring, Optional(colorings.Coloring))
	local code = nil
	--: is(code, Optional(Code))
	local comparison = nil
	--: is(comparison, Optional(comparisons.Comparison))
	local unfollow = nil
	--: is(unfollow, Optional(Function({}, {})))
	return setmetatable({ on = on, comparison = comparison, code = code, stamp = 0, coloring = coloring, unfollow = unfollow, color_stamp = 0, changes = changes.new(), changed = o.changed, before = on.content,
		asks = false }, Field)
end

-- nil for a password: that is never given out.
function Field:out()
	local saved = self.on:out()
	return saved and { text = saved.text, anchor = saved.anchor, caret = saved.caret, affinity = saved.affinity, done = saved.done, undone = saved.undone } or nil
end
--: is_function(Field.out, { Field }, { Optional(Saved) })

function Field:text() return self.on:text() end
function Field:has_lines() return self.on.multiline end

local function is_middle(text, at)
	--: is(text, String)
	--: is(at, Number)
	local byte = text:byte(at + 1)
	return byte ~= nil and byte >= 128 and byte < 192
end

function Field:select(anchor, caret)
	--: is(anchor, Number); is(caret, Number)
	local text = self.on:text()
	for _, at in ipairs({ anchor, caret }) do if at < 0 or at > #text or at % 1 ~= 0 or is_middle(text, at) then return false end end
	self.on:select(anchor, caret)
	return true
end
--: is_function(Field.select, { Field, Number, Number }, { Boolean })

function Field:selection() return self.on.anchor, self.on.caret end
--: is_function(Field.selection, { Field }, { Number, Number })

-- What differs within a long part: whoever has changed two lines far from each other hasn't changed all between them, which would be kept for undoing and written down. nil: it's no less.
local function by_lines(from, old, new)
	--: is(from, Number); is(old, String); is(new, String)
	local work = difference.new(pieces.of(old), pieces.of(new), EXACT)
	while not work:step(MANY) do end
	if #work.regions > MOST_PARTS then return nil end
	local out = {} --: is(out, List(edits.Part))
	for i, one in ipairs(work.regions) do out[i] = { pos = from + one.from_before, removed = old:sub(one.from_before + 1, one.to_before), inserted = new:sub(one.from_after + 1, one.to_after) } end
	return out
end
--: is_function(by_lines, { Number, String, String }, { Optional(List(edits.Part)) })

function Field:replace_with(text)
	--: is(text, String)
	local on = self.on
	local old = on:text()
	if old == text then return end
	local from, most = 0, math.min(#old, #text)
	while from < most and old:byte(from + 1) == text:byte(from + 1) do from = from + 1 end
	while from > 0 and (is_middle(old, from) or is_middle(text, from)) do from = from - 1 end
	local after = 0
	while after < most - from and old:byte(#old - after) == text:byte(#text - after) do after = after + 1 end
	while after > 0 and is_middle(old, #old - after) do after = after - 1 end
	local removed, inserted = old:sub(from + 1, #old - after), text:sub(from + 1, #text - after)
	local parts = #removed > LONG and #inserted > LONG and by_lines(from, removed, inserted) or { { pos = from, removed = removed, inserted = inserted } }
	--: is(parts, List(edits.Part))
	local function moved(at)
		--: is(at, Number)
		local by = 0
		for _, one in ipairs(parts) do
			if at <= one.pos then break end
			if at < one.pos + #one.removed then return one.pos + by end
			by = by + #one.inserted - #one.removed
		end
		return at + by
	end
	on:change(parts, "set", { { anchor = moved(on.anchor), caret = moved(on.caret) } })
	self:touched()
end

function Field:can_step(is_forth)
	--: is(is_forth, Boolean)
	self.changes:read("")
	return #(is_forth and self.on.undone or self.on.done) > 0
end

function Field:step(is_forth)
	--: is(is_forth, Boolean)
	if is_forth then self.on:redo() else self.on:undo() end
	self:touched()
end

function Field:adopt(o)
	--: is(o, Options)
	self.changed = o.changed
	if o.can_change ~= nil then self:let_change(o.can_change) end
end

function Field:can_change()
	self.changes:read("")
	return self.on.can_change
end

function Field:let_change(so)
	--: is(so, Boolean)
	if self.on.can_change == so then return end
	self.on:let_change(so)
	self:touched()
end

function Field:compare(base, how, colored)
	--: is(base, Optional(Version)); is(how, Optional(difference.How)); is(colored, Optional(colorers.Colored))
	local before = self.comparison
	if before then before:close() end
	local new = base and comparisons.new(self.on, base, how or { ignores_space = false }, function() self:touched() end) or nil
	self.comparison = new
	if new and colored then
		new.coloring = colorings.new(colored, function()
			self.color_stamp = self.color_stamp + 1
			self.changes:wrote("")
		end)
	end
	self:touched()
end

function M.version(text)
	--: is(text, String)
	return pieces.of(text)
end
--: is_function(M.version, { String }, { Version })
function Field:version() return self.on.content end
--: is_function(Field.version, { Field }, { Version })
function Field:is_at(version)
	--: is(version, Version)
	return pieces.is_equal(self.on.content, version)
end
--: is_function(Field.is_at, { Field, Version }, { Boolean })

function Field:go_to_change()
	local comparison = self.comparison
	local first = comparison and comparison.regions[1]
	if not first then return end
	self.on:select(first.from_after, first.from_after)
	self:touched()
end

function Field:write_as(code)
	--: is(code, Optional(Code))
	self.code = code
	self:touched()
end

function Field:touched()
	self.stamp = self.stamp + 1
	self.changes:wrote("")
	local content, changed = self.on.content, self.changed
	if content ~= self.before then
		local is_other = not pieces.is_equal(content, self.before)
		self.before = content
		if is_other and changed then changed(function() return self.on:text() end) end
	end
end

function Field:color(colored)
	--: is(colored, Optional(colorers.Colored))
	local before = self.coloring
	if before then before:close() end
	local unfollow = self.unfollow
	if unfollow then unfollow() end
	self.coloring, self.unfollow = nil, nil
	local function told()
		self.color_stamp = self.color_stamp + 1
		self.changes:wrote("")
	end
	if colored then
		local own = colorings.new(colored, told)
		self.coloring = own
		self.unfollow = self.on:follow(function(from, to, text) own:replaced(from, to, text) end)
	end
	told()
end

function Field:colored()
	self.changes:read("")
	return self.color_stamp
end

function Field:shown()
	self.changes:read("")
	return self.stamp
end

function Field:ask()
	self.asks = true
	self:touched()
end

M.Field = Field

return M
