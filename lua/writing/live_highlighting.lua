-- The colors of a text that is being edited: what is known of them by now, moved along with what is typed, and asked for where the text is seen.
--
--   coloring.new(colored, told) -> own. colored: from a writing.syntax_highlighter, opened with the text as it is now. told(): something is colored otherwise now
--   own:replaced(from, to, text): the bytes from `from` to before `to` have just become this text (as text.edit's subscribe_to_changes says it)
--   own:seen(from, to): this part is drawn now. It's asked for with some more on both sides, once for each state of the text
--   own:between(from, to) -> the marks that have something there, as far as they are known
--   own:close()
local colorers = require("writing.syntax_highlighter")

local M = {}

-- So much is asked for beyond what is seen (bytes), so that who scrolls comes to where it's known already.
local BEYOND = 8192

local Coloring = {}
Coloring.__index = Coloring

function M.new(colored, told)
	--: is(colored, colorers.HighlightingSession); is(told, Function({}, {}))
	--: returns(Coloring)
	local marks = {} --: is(marks, List(colorers.HighlightedRange))
	return setmetatable({ colored = colored, told = told, marks = marks, from = 0, to = 0, is_asked = false }, Coloring)
end

local function is_same(marks, others)
	--: is(marks, List(colorers.HighlightedRange)); is(others, List(colorers.HighlightedRange))
	--: returns(Boolean)
	if #marks ~= #others then return false end
	for i, one in ipairs(marks) do
		local other = others[i]
		if not other or one.from_byte ~= other.from_byte or one.to_byte ~= other.to_byte or one.name ~= other.name then return false end
	end
	return true
end

function Coloring:replaced(from, to, text)
	--: is(from, Number); is(to, Number); is(text, String)
	--: returns()
	local edit = { start_byte = from, removed = to - from, added = text }
	--: is(edit, colorers.Edit)
	self.marks = colorers.apply_edits(self.marks, { edit })
	local by = #text - (to - from)
	-- What was asked for is that part from now on, too: the colorer moves it along in the same way.
	if self.from > from then self.from = math.max(from, self.from + by) end
	if self.to >= from then self.to = math.max(from, self.to + by) end
	self.colored.change({ edit })
end

function Coloring:request_range(from, to)
	--: is(from, Number); is(to, Number)
	--: returns()
	if self.is_asked and from >= self.from and to <= self.to then return end
	from, to = math.max(0, from - BEYOND), to + BEYOND
	self.from, self.to, self.is_asked = from, to, true
	self.colored.ask(from, to, function(marks)
		--: is(marks, List(colorers.HighlightedRange))
		local before = self.marks
		self.marks = marks
		if not is_same(before, marks) then self.told() end
	end)
end

function Coloring:get_ranges_between(from, to)
	--: is(from, Number); is(to, Number)
	--: returns(List(colorers.HighlightedRange))
	local out, marks = {}, self.marks
	--: is(out, List(colorers.HighlightedRange))
	local i = colorers.find_first_index_after(marks, from)
	local one = marks[i]
	while one and one.from_byte < to do
		out[#out + 1] = one
		i = i + 1
		one = marks[i]
	end
	return out
end

function Coloring:close() self.colored.close() end

M.Coloring = Coloring

return M
