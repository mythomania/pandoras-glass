-- Two texts that can both be edited, compared with each other: one of them is edited, and the other one is its base (text.comparison). Swapping them keeps the changes, the history and the selection of both.
--
--   compared.new(one, other, how, colors, told) -> own. one: the ui.field that is edited first. how: text.difference's. colors(field) -> its text in a writing.colorer, opened anew, or nil. told(): own.field is the other one now
--   own.field: the one to show and to edit; own.base: the other one
--   own:swap(). It is also the command "swap_sides" (ui.text_commands) of the field
--   own:close(): the fields stay
local colorers = require("writing.colorer")
local difference = require("text.difference")
local fields = require("ui.field")

local M = {}

local Compared = {}
Compared.__index = Compared

--: Colors = Function({ fields.Field }, { Optional(colorers.Colored) })

-- Compares self.field with self.base, whichever they are now.
local function begin(self)
	--: is(self, Compared)
	local field, base = self.field, self.base
	field:compare(base.on.content, self.how, self.colors(base))
	local comparison = field.comparison
	if not comparison then return end
	comparison.swap = function() self:swap() end
	-- It can change without being shown, such as when its file does.
	self.unfollow = base.on:follow(function(from, to, text) comparison:base_replaced(from, to, text) end)
end

function M.new(one, other, how, colors, told)
	--: is(one, fields.Field); is(other, fields.Field); is(how, difference.How); is(colors, Colors); is(told, Function({}, {}))
	local self = setmetatable({ field = one, base = other, how = how, colors = colors, told = told, unfollow = function() end }, Compared)
	begin(self)
	return self
end

function Compared:swap()
	local field, base = self.field, self.base
	local comparison = field.comparison
	if comparison then
		self.how = comparison.how
		local at = comparison:in_base(field.on.caret)
		base.on:select(at, at)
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
