-- A text that is being edited: a text.editor, and who has to know that it changed. Get one from ui.kept.
--
--   field.editor: whoever does something to it calls field:touched() afterwards
--   field:adopt(options): takes over style and changed
--   field:wear(style): the look says which style it has; from then on, those in options don't count
--   field:shown() -> a number that is another after each change; a part that asks for it is made again then
--   field:ask(): it wants the focus
local changes = require("things.changes")
local editor = require("text.editor")
local layouts = require("text.layout")

local M = {}

-- changed(text): told of another text, but not of the one that the field begins with.
--: Options = { style = layouts.Wanted, text = Optional(String), password = Optional(Boolean), multiline = Optional(Boolean), now_ms = Function({}, { Number }), changed = Optional(Function({ String }, {})) }

local Field = {}
Field.__index = Field

function M.new(o, saved)
	--: is(o, Options)
	--: is(saved, Optional(editor.Saved))
	local on = editor.new({ text = o.text, style = o.style, password = o.password, multiline = o.multiline, now_ms = o.now_ms, saved = saved })
	return setmetatable({ editor = on, style = o.style, worn = false, stamp = 0, changes = changes.new(), changed = o.changed, before = on.text,
		asks = false }, Field)
end

-- nil for a password: that is never given out.
function Field:out() return self.editor:out() end

function Field:adopt(o)
	--: is(o, Options)
	self.changed = o.changed
	if not self.worn then self:restyle(o.style) end
end

function Field:restyle(style)
	--: is(style, layouts.Wanted)
	if style == self.style then return end
	self.style = style
	self.editor:restyle(style)
	self:touched()
end

function Field:wear(style)
	--: is(style, layouts.Wanted)
	self.worn = true
	self:restyle(style)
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

M.Field = Field

return M
