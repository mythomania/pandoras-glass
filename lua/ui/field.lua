-- A text that is being edited: a text.editor, and who has to know that it changed. Get one from ui.kept.
--
--   field.editor: whoever does something to it calls field:touched() afterwards
--   field:shown() -> a number that is another after each change; a part that asks for it is made again then
--   field:ask(): it wants the focus
--   field:undo(redo); field:says() -> what undo would take back and what redo would do again, in words, or nil
local changes = require("things.changes")
local editor = require("text.editor")
local layouts = require("text.layout")
local utf8 = require("unicode.utf8")

local M = {}

-- changed(text): told of another text, but not of the one that the field begins with.
--: Options = { style = layouts.Wanted, text = Optional(String), password = Optional(Boolean), now_ms = Function({}, { Number }), changed = Optional(Function({ String }, {})) }
--: Saved = { text = String, anchor = Number, caret = Number, affinity = String, done = List(editor.Edit), undone = List(editor.Edit) }

local Field = {}
Field.__index = Field

local function copied(edits)
	--: is(edits, List(editor.Edit))
	local copy = {}
	--: is(copy, List(editor.Edit))
	for i, e in ipairs(edits) do
		copy[i] = { kind = e.kind, pos = e.pos, removed = e.removed, inserted = e.inserted, at = e.at,
			before = { anchor = e.before.anchor, caret = e.before.caret },
			after = { anchor = e.after.anchor, caret = e.after.caret } }
	end
	return copy
end

function M.new(o, saved)
	--: is(o, Options)
	--: is(saved, Optional(Saved))
	local on = editor.new({ text = saved and saved.text or o.text, style = o.style, password = o.password, now_ms = o.now_ms })
	if saved then
		on:select(saved.anchor, saved.caret, saved.affinity)
		-- select() has closed the last edit, so typing now isn't joined to typing before, whose times are of another clock.
		on.done, on.undone = copied(saved.done), copied(saved.undone)
	end
	return setmetatable({ editor = on, stamp = 0, changes = changes.new(), changed = o.changed, before = on.text,
		asks = false }, Field)
end

-- nil for a password: that is never given out.
function Field:out()
	local on = self.editor
	if on.password then return nil end
	local saved = { text = on.text, anchor = on.anchor, caret = on.caret, affinity = on.affinity, done = copied(on.done),
		undone = copied(on.undone) }
	--: is(saved, Saved)
	return saved
end

function Field:touched()
	self.stamp = self.stamp + 1
	self.changes:wrote("")
	local text, changed = self.editor.text, self.changed
	if text ~= self.before then
		self.before = text
		if changed then changed(text) end
	end
end

function Field:shown()
	self.changes:read("")
	return self.stamp
end

function Field:ask()
	self.asks = true
	self:touched()
end

function Field:undo(redo)
	--: is(redo, Boolean)
	if redo then self.editor:redo() else self.editor:undo() end
	self:touched()
end

-- At most this many characters of a text are quoted.
local QUOTED = 24

local function quote(text)
	--: is(text, String)
	local _, starts = utf8.decode(text)
	local past = starts[QUOTED + 1]
	return "“" .. (past and past < #text and text:sub(1, past) .. "…" or text) .. "”"
end

local VERBS = { type = "typing ", ime = "typing ", paste = "pasting ", set = "changing it to " }
--: is(VERBS, Map(String, String))

local function in_words(e, password)
	--: is(e, Optional(editor.Edit))
	--: is(password, Boolean)
	if not e then return nil end
	local text = e.inserted ~= "" and e.inserted or e.removed
	return (e.inserted ~= "" and VERBS[e.kind] or "deleting ") .. (password and "in the password" or quote(text))
end
--: is_function(in_words, { Optional(editor.Edit), Boolean }, { Optional(String) })

function Field:says()
	local on = self.editor
	return in_words(on.done[#on.done], on.password), in_words(on.undone[#on.undone], on.password)
end

M.Field = Field
M.quote = quote

return M
