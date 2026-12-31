-- Compares two texts that can both be edited. The field `edited_field` is displayed, and `base_field` is what it's compared with
-- (text.comparison). Swapping them keeps the changes, undo steps and selection of both.
local syntax_highlighter = require("writing.syntax_highlighter")
local difference = require("text.difference")
local text_fields = require("ui.text_field")

local M = {}

local FieldComparison = {}
FieldComparison.__index = FieldComparison

--: CreateHighlightingSessionFunction = Function({ text_fields.Field }, { Optional(syntax_highlighter.HighlightingSession) })

-- Compares the two fields in their current roles.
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
	-- The base can change although it isn't displayed, for example when its file changes.
	self.stop_following_base = base.edited_text:follow(function(start_byte, end_byte, text) comparison:base_replaced(start_byte, end_byte, text) end)
end

local function do_nothing()
	--: returns()
end

-- edited_field: the field that is displayed first. create_highlighting_session(field): returns the syntax highlighting for the text of a
-- field, or nil. on_sides_swapped: called after the fields were swapped.
function M.new(edited_field, base_field, difference_options, create_highlighting_session, on_sides_swapped)
	--: is(edited_field, text_fields.Field); is(base_field, text_fields.Field); is(difference_options, difference.DifferenceOptions); is(create_highlighting_session, CreateHighlightingSessionFunction)
	--: is(on_sides_swapped, Function({}, {}))
	--: returns(FieldComparison)
	local self = setmetatable({ edited_field = edited_field, base_field = base_field, difference_options = difference_options, create_highlighting_session = create_highlighting_session, on_sides_swapped = on_sides_swapped, stop_following_base = do_nothing }, FieldComparison)
	start_comparison(self)
	return self
end

-- Users run this with the command "swap_sides" (ui.text_commands).
function FieldComparison:swap_sides()
	--: returns()
	local field, base = self.edited_field, self.base_field
	local comparison = field.comparison
	if comparison then
		self.difference_options = comparison.difference_options
		local base_position = comparison:in_base(field.edited_text.caret)
		base.edited_text:select(base_position, base_position)
	end
	self:close()
	self.edited_field, self.base_field = base, field
	start_comparison(self)
	self.edited_field:request_focus()
	self.on_sides_swapped()
end

-- Ends the comparison. The fields stay open.
function FieldComparison:close()
	--: returns()
	self.stop_following_base()
	self.edited_field:compare_with(nil, nil, nil)
end

M.FieldComparison = FieldComparison

return M
