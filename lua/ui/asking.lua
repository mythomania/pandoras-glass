-- What lists, selects and menus ask about their items when a key or a press depends on ones that may not be here: where End
-- goes, which are between two, which begins with what was typed. No answer comes at once, not even if it is known: it comes
-- when the event that asked has been dealt with. So whoever asks does the same where an answer takes time.
--
--   asking.new() -> asking; get the one of a UI from ui.kept
--   asking:of(source) -> asked: answers from the source, which has all of its items here
--   asking:asked(answers) -> asked: answers from functions that take what asked.step and the others do, and tell the answer now or later
--   asking:answer(): ui.input calls it after each event, before it hands on another. An answer that comes later calls it by itself
--   asking:let_go(): nothing that was asked or waits for its turn happens any more, as an answer won't come
--   asking:is_busy() -> whether something that was to be done waits for its turn or its end, so that what can be done next may be something else
--   asking.answers(source) -> the same questions, answered at once. step and next also give the index
--
--   asked.step(from, by, f): f(the key `by` items away from `from`), or from before the first if from is nil; no further than
--     the ends; nil if there are none
--   asked.between(a, b, f): f(the keys from a to b), whichever comes first
--   asked.all(f): f(all keys, or a set of them, as ui.choice has it)
--   asked.next(text, from, later, f): f(the key of the next one whose name begins with text, from `from` on, round the end),
--     or nil. text: with small letters, as texts.fold makes them. later: `from` itself comes last.
--   asked.among(keys, f): f(those of them that are there, in their order)
--   asked.turn(f): f(), once all that was asked before is answered; at once if nothing is waiting. Whoever acts on what is active or chosen does it
--     in there: otherwise the second of two quick keys would act on what was so before the first.
--   asked.act(f): the same, but what comes next also waits until the function that f is given is called: for a change of which it isn't
--     known yet how it ends
--   If one of the keys is gone, the item that took its place counts. Answers come in the order of the questions. What is asked
--   in an answer or a turn is answered before all that was waiting.
local changes = require("things.changes")
local choices = require("ui.choice")
local controls = require("ui.control")
local texts = require("unicode.texts")

local M = {}

local huge, max, min = math.huge, math.max, math.min

--: Step = Function({ Optional(String), Number, Function({ Optional(String) }, {}) }, {})
--: Between = Function({ String, String, Function({ List(String) }, {}) }, {})
--: All = Function({ Function({ choices.Some }, {}) }, {})
--: Next = Function({ String, Optional(String), Boolean, Function({ Optional(String) }, {}) }, {})
--: Among = Function({ List(String), Function({ List(String) }, {}) }, {})
--: Answers = { step = Step, between = Between, all = All, next = Next, among = Among }
--: Asked = { step = Step, between = Between, all = All, next = Next, among = Among, turn = Function({ Function({}, {}) }, {}), act = Function({ Function({ Function({}, {}) }, {}) }, {}) }

-- Has the function that it's given run what follows from the answer, once.
--: Question = Function({ Function({ Function({}, {}) }, {}) }, {})

--: Now = { step = Function({ Optional(String), Number }, { Optional(String), Number }), between = Function({ String, String }, { List(String) }), all = Function({}, { List(String) }), next = Function({ String, Optional(String), Boolean }, { Optional(String), Number }), among = Function({ List(String) }, { List(String) }) }
local function answers_of(source)
	--: is(source, controls.Source)
	-- 0 is before the first.
	local function place(key)
		--: is(key, Optional(String))
		if not key then return 0 end
		return (source.index_of(key)) or 0
	end
	--: is_function(place, { Optional(String) }, { Number })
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
	local now = {
		step = function(from, by)
			local index = max(1, min(place(from) + by, source.count()))
			return source.key_at(index), index
		end,
		between = function(a, b)
			local x, y = place(a), place(b)
			return from_to(min(x, y), max(x, y))
		end,
		all = function() return from_to(1, source.count()) end,
		next = function(text, from, later)
			local count, at = source.count(), place(from)
			if not later then at = at - 1 end
			for i = 1, count do
				local index = (at + i - 1) % count + 1
				local key = source.key_at(index)
				if key and texts.starts(texts.fold(source.name(key)), text) then return key, index end
			end
			return nil, 0
		end,
		among = function(keys)
			local there, at = {}, {}
			--: is(there, List(String))
			--: is(at, Map(String, Number))
			for _, key in ipairs(keys) do
				local index, is_there = source.index_of(key)
				if is_there then there[#there + 1], at[key] = key, index or huge end
			end
			table.sort(there, function(a, b)
				--: is(a, String)
				--: is(b, String)
				return (at[a] or 0) < (at[b] or 0)
			end)
			return there
		end,
	}
	--: is(now, Now)
	return now
end
--: is_function(answers_of, { controls.Source }, { Now })
M.answers = answers_of

local Asking = {}
Asking.__index = Asking

function M.new()
	local due = {}
	--: is(due, List(Question))
	-- waits: for the answer to the one that was due first. round: another one after let_go, so that late answers are known.
	-- changes: "busy" is written when that is another.
	local self = setmetatable({ due = due, waits = false, is_answering = false, round = 0, inside = nil, busy = false, changes = changes.new() }, Asking)
	--: is(self.inside, Optional(List(Question)))
	return self
end

function Asking:is_busy()
	self.changes:read("busy")
	return self.busy
end

local function become(self, busy)
	--: is(self, Asking)
	--: is(busy, Boolean)
	if self.busy == busy then return end
	self.busy = busy
	self.changes:wrote("busy")
end

local function ask(self, question)
	--: is(self, Asking)
	--: is(question, Question)
	local list = self.inside or self.due
	list[#list + 1] = question
end

-- Runs what follows from an answer. What that asks comes next.
local function go_on(self, work)
	--: is(self, Asking)
	--: is(work, Function({}, {}))
	local inside, round = {}, self.round
	--: is(inside, List(Question))
	self.inside = inside
	local ok, why = attempt(function()
		work()
		return true
	end)
	self.inside = nil
	if round == self.round then
		for _, question in ipairs(self.due) do inside[#inside + 1] = question end
		self.due, self.waits = inside, false
	end
	if not ok then error(why or "an answer failed", 0) end
end

function Asking:answer()
	if self.is_answering then return end
	self.is_answering = true
	local ok, why = attempt(function()
		while not self.waits do
			local question = table.remove(self.due, 1)
			if not question then break end
			self.waits = true
			local round, is_open = self.round, true
			question(function(work)
				--: is(work, Function({}, {}))
				if not is_open or round ~= self.round then return end
				is_open = false
				go_on(self, work)
				if not self.is_answering then self:answer() end
			end)
		end
		return true
	end)
	self.is_answering = false
	if not self.waits then become(self, false) end
	if not ok then
		self:let_go()
		error(why or "a question failed", 0)
	end
end
--: is_function(Asking.answer, { Asking }, {})

local function is_idle(self)
	--: is(self, Asking)
	return not self.inside and not self.waits and #self.due == 0
end

function Asking:let_go()
	local due = {}
	--: is(due, List(Question))
	self.due, self.waits, self.round = due, false, self.round + 1
	become(self, false)
end

function Asking:asked(answers)
	--: is(answers, Answers)
	local asked = {
		step = function(from, by, f)
			ask(self, function(answer)
				answers.step(from, by, function(key) answer(function() f(key) end) end)
			end)
		end,
		between = function(a, b, f)
			ask(self, function(answer)
				answers.between(a, b, function(keys) answer(function() f(keys) end) end)
			end)
		end,
		all = function(f)
			ask(self, function(answer)
				answers.all(function(some) answer(function() f(some) end) end)
			end)
		end,
		next = function(text, from, later, f)
			ask(self, function(answer)
				answers.next(text, from, later, function(key) answer(function() f(key) end) end)
			end)
		end,
		among = function(keys, f)
			ask(self, function(answer)
				answers.among(keys, function(there) answer(function() f(there) end) end)
			end)
		end,
		turn = function(f)
			if is_idle(self) then return f() end
			become(self, true)
			ask(self, function(answer) answer(f) end)
		end,
		act = function(f)
			local is_now = is_idle(self)
			ask(self, function(answer)
				f(function() answer(function() end) end)
			end)
			if is_now then self:answer() end
			if not is_idle(self) then become(self, true) end
		end,
	}
	--: is(asked, Asked)
	return asked
end
--: is_function(Asking.asked, { Asking, Answers }, { Asked })

function Asking:of(source)
	--: is(source, controls.Source)
	local now = answers_of(source)
	local answers = {
		step = function(from, by, f)
			local key = now.step(from, by)
			f(key)
		end,
		between = function(a, b, f) f(now.between(a, b)) end,
		all = function(f) f({ keys = now.all(), many = nil, but = nil }) end,
		next = function(text, from, later, f)
			local key = now.next(text, from, later)
			f(key)
		end,
		among = function(keys, f) f(now.among(keys)) end,
	}
	--: is(answers, Answers)
	return self:asked(answers)
end
--: is_function(Asking.of, { Asking, controls.Source }, { Asked })

M.Asking = Asking

return M
