-- Compares two texts that can both be edited. One of them is being edited, and the other one is its base (text.comparison). Swapping them keeps the changes, undo history and selection of both.
--
--   compared.new(one, other, how, colors, told) -> own. one: the ui.text_field that is edited first. how: text.difference's. colors(field) -> a new writing.syntax_highlighter for its text, or nil. told(): called after a swap
--   own.field: the one to show and edit; own.base: the other one
--   own:swap(). It's also the field's command "swap_sides" (ui.text_commands)
--   own:close(): ends the comparison; the fields stay open
local colorers = require("writing.syntax_highlighter")
local difference = require("text.difference")
local fields = require("ui.text_field")

local M = {}

local Compared = {}
Compared.__index = Compared

--: Colors = Function({ fields.Field }, { Optional(colorers.HighlightingSession) })

-- Compares self.field with self.base, in their current roles.
local function begin(self)
	--: is(self, Compared)
	--: returns()
	local field, base = self.field, self.base
	field:compare(base.edited_text.content, self.how, self.colors(base))
	local comparison = field.comparison
	if not comparison then return end
	comparison.swap = function() self:swap() end
	-- The base can change without being visible, for example when its file changes.
	self.unfollow = base.edited_text:follow(function(from, to, text) comparison:base_replaced(from, to, text) end)
end

function M.new(field, other_field, how, colors, callback)
	--: is(field, fields.Field); is(other_field, fields.Field); is(how, difference.DifferenceOptions); is(colors, Colors)
	--: is(callback, Function({}, {}))
	--: returns(Compared)
	local self = setmetatable({ field = field, base = other_field, how = how, colors = colors, told = callback, unfollow = function() end }, Compared)
	begin(self)
	return self
end

function Compared:swap()
	local field, base = self.field, self.base
	local comparison = field.comparison
	if comparison then
		self.how = comparison.difference_options
		local at = comparison:in_base(field.edited_text.caret)
		base.edited_text:select(at, at)
	end
	self:close()
	self.field, self.base = base, field
	begin(self)
	self.field:ask()
	self.told()
end

function Compared:close()
	self.unfollow()
	self.field:compare(nil, nil, nil)
end

M.Compared = Compared

return M
