-- What lists, selects and menus ask about their items when a key or a press depends on ones that may not be here: where End
-- goes, which are between two, which begins with what was typed. No answer comes at once, not even if it is known: it comes
-- when the event that asked has been dealt with. So whoever asks does the same where an answer takes time.
--
--   asking.new() -> asking; get the one of a UI from ui.kept
--   asking:of(source) -> asked: answers from the source, which has all of its items here
--   asking:answer(): ui.input calls it after each event, before it hands on another
--
--   asked.step(from, by, f): f(the key `by` items away from `from`), or from before the first if from is nil; no further than
--     the ends; nil if there are none
--   asked.between(a, b, f): f(the keys from a to b), whichever comes first
--   asked.all(f): f(all keys)
--   asked.next(text, from, later, f): f(the key of the next one whose name begins with text, from `from` on, round the end),
--     or nil. text: with small letters, as texts.fold makes them. later: `from` itself comes last.
--   If one of the keys is gone, the item that took its place counts. Answers come in the order of the questions, and those to
--   questions that were asked in an answer after all others.
local elements = require("ui.elements")
local texts = require("unicode.texts")

local M = {}

local max, min = math.max, math.min

--: Asked = { step = Function({ Optional(String), Number, Function({ Optional(String) }, {}) }, {}), between = Function({ String, String, Function({ List(String) }, {}) }, {}), all = Function({ Function({ List(String) }, {}) }, {}), next = Function({ String, Optional(String), Boolean, Function({ Optional(String) }, {}) }, {}) }

local Asking = {}
Asking.__index = Asking

function M.new()
	local due = {}
	--: is(due, List(Function({}, {})))
	return setmetatable({ due = due }, Asking)
end

function Asking:answer()
	while #self.due > 0 do
		local due = self.due
		self.due = {}
		for _, work in ipairs(due) do work() end
	end
end

function Asking:of(source)
	--: is(source, elements.Source)
	local function later(work)
		--: is(work, Function({}, {}))
		self.due[#self.due + 1] = work
	end
	-- 0 is before the first.
	local function place(key)
		--: is(key, Optional(String))
		if not key then return 0 end
		return (source.index_of(key))
	end
	local function from_to(a, b)
		--: is(a, Number)
		--: is(b, Number)
		local keys = {}
		--: is(keys, List(String))
		for i = a, b do
			local key = source.key_at(i)
			if key then keys[#keys + 1] = key end
		end
		return keys
	end
	local asked = {
		step = function(from, by, f)
			later(function() f(source.key_at(max(1, min(place(from) + by, source.count())))) end)
		end,
		between = function(a, b, f)
			later(function()
				local x, y = place(a), place(b)
				f(from_to(min(x, y), max(x, y)))
			end)
		end,
		all = function(f)
			later(function() f(from_to(1, source.count())) end)
		end,
		next = function(text, from, after, f)
			later(function()
				local count, at = source.count(), place(from)
				if not after then at = at - 1 end
				for i = 1, count do
					local key = source.key_at((at + i - 1) % count + 1)
					if key and texts.starts(texts.fold(source.name(key)), text) then return f(key) end
				end
				f(nil)
			end)
		end,
	}
	--: is(asked, Asked)
	return asked
end
--: is_function(Asking.of, { Asking, elements.Source }, { Asked })

M.Asking = Asking

return M
