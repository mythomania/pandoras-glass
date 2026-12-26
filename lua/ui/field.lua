-- A text that is being edited, and who has to know that it changed. Get one from ui.kept. How it's drawn is said in ui.typing.
--
--   field.on: the text, as text.edit has it; whoever does something to it calls field:touched() afterwards
--   field:adopt(options): takes over changed, and can_change if that says something
--   field:can_change(), field:let_change(so): whether a person can type in it. If not, it can still be read, selected and copied, the caret goes
--     through it, and keys that would change it are left to whoever is around it
--   field:color(colored): from a writing.colorer, which was opened with the text that is in it now; it ends the one before. nil: none any more. field.coloring: what is known by now (writing.coloring), or nil
--   field:colored() -> a number that is another after each change of its colors alone
--   field:compare(base, how, colored): shows what differs from another version of its text (text.pieces), and goes on doing so while it is edited. how: text.difference's, exact if nothing is said. colored: the colors of the base, from a writing.colorer. nil: ends that.
--     field.comparison: the text.comparison, or nil
--   field:write_as(code): it is code, with what that brings: Tab indents, a new line is indented like the one before, brackets that belong together are shown, and lines can be made comments. nil: it isn't.
--     field.code: what was said last
--   field:shown() -> a number that is another after each change; a part that asks for it is made again then
--   field:ask(): it wants the focus; field.asks: until it has it
--   field:text(); field:has_lines(): whether it can have several
local changes = require("things.changes")
local colorers = require("writing.colorer")
local colorings = require("writing.coloring")
local comparisons = require("text.comparison")
local difference = require("text.difference")
local edits = require("text.edit")
local pieces = require("text.pieces")

local M = {}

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
	--: is(base, Optional(pieces.Pieces)); is(how, Optional(difference.How)); is(colored, Optional(colorers.Colored))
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
