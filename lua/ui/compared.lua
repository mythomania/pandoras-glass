-- Compares two texts that can both be edited. One of them is being edited, and the other one is its base (text.comparison). Swapping them keeps the changes, undo history and selection of both.
--
--   compared.new(one, other, how, colors, told) -> own. one: the ui.text_field that is edited first. how: text.difference's. colors(field) -> a new writing.syntax_highlighter for its text, or nil. told(): called after a swap
--   own.field: the one to show and edit; own.base: the other one
--   own:swap(). It's also the field's command "swap_sides" (ui.text_commands)
--   own:close(): ends the comparison; the fields stay open
local syntax_highlighter = require("writing.syntax_highlighter")
local difference = require("text.difference")
local text_fields = require("ui.text_field")

local M = {}

local FieldComparison = {}
FieldComparison.__index = FieldComparison

--: CreateHighlightingSessionFunction = Function({ text_fields.Field }, { Optional(syntax_highlighter.HighlightingSession) })

-- Compares self.field with self.base, in their current roles.
local function start_comparison(self)
	--: is(self, FieldComparison)
	--: returns()
	local field, base = self.edited_field, self.base_field
	field:compare_with(base.edited_text.content, self.difference_options, self.create_highlighting_session(base))
	local comparison = field.comparison
	if not comparison then return end
	local function swap()
		--: returns()
		self:swap_sides()
	end
	comparison.swap = swap
	-- The base can change without being visible, for example when its file changes.
	self.stop_following_base = base.edited_text:follow(function(from, to, text) comparison:base_replaced(from, to, text) end)
end

local function do_nothing()
	--: returns()
end

function M.new(edited_field, base_field, difference_options, create_highlighting_session, on_sides_swapped)
	--: is(edited_field, text_fields.Field); is(base_field, text_fields.Field); is(difference_options, difference.DifferenceOptions); is(create_highlighting_session, CreateHighlightingSessionFunction)
	--: is(on_sides_swapped, Function({}, {}))
	--: returns(FieldComparison)
	local self = setmetatable({ edited_field = edited_field, base_field = base_field, difference_options = difference_options, create_highlighting_session = create_highlighting_session, on_sides_swapped = on_sides_swapped, stop_following_base = do_nothing }, FieldComparison)
	start_comparison(self)
	return self
end

function FieldComparison:swap_sides()
	--: returns()
	local field, base = self.edited_field, self.base_field
	local comparison = field.comparison
	if comparison then
		self.difference_options = comparison.difference_options
		local at = comparison:in_base(field.edited_text.caret)
		base.edited_text:select(at, at)
	end
	self:close()
	self.edited_field, self.base_field = base, field
	start_comparison(self)
	self.edited_field:request_focus()
	self.on_sides_swapped()
end

function FieldComparison:close()
	--: returns()
	self.stop_following_base()
	self.edited_field:compare_with(nil, nil, nil)
end

M.FieldComparison = FieldComparison

return M
