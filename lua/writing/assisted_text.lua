-- What Helpers (writing.language_assistant) say about a text while it's being edited. They hear of edits after a pause, one at a time, and nothing waits for them: a Helper can take long, or never answer.
--
--   helped.new({ tools, content, told }) -> own. content() -> the text now. told(): other problems are known now
--   own:add(helper, name, folder, waits) -> remove(). name: what the file is called for that Helper, as in its NewText. The Helper stays open
--     folder: the path of the folder that the Helper names files in; nil: it only knows this text. waits: it's not handed the text before that is needed: once need() is called, the text is changed or somebody asks
--   own:need(): the text is going to be changed
--   own:replaced(from, to, text): the bytes from `from` to before `to` have just become this text (as text.edit's subscribe_to_changes says it)
--   own:ask_again(helper): the Helpers may find something else in the same text now, such as after a schema was downloaded. helper: only this one; nil: all
--   own.problems: in the order of the text, moved along with the edits since they were found. None are there twice
--   own:problems_at(at) -> those that a byte is in or that end there. own:problems_between(from, to)
--   own:ask(call, told, is_passing) -> stop(). call(text, told_one) asks the OpenText of one Helper, which has the text as it is now; it returns nil if that Helper can't answer such a question.
--     told(answers, troubles): the answers in the order of the Helpers, each with who gave it (HelperAnswer), and why others couldn't answer. Not called after an edit or stop()
--     is_passing: nobody asked for it, such as when the pointer rests: a Helper that waits isn't started for that, and one that was given up isn't tried again
--   own:can(can_it) -> whether a Helper can do something: can_it(text) says it of its OpenText. One that waits, or couldn't open the text, may be able to: it says why once it's asked
--   own:troubles() -> why Helpers couldn't look at the text
--   own:ask_problems(told) -> stop(). told(true) once `problems` is about the text as it is now, so that the fixes of the problems fit; told(false) if a Helper hasn't said so after LONGEST_MS: its problems may be older
--     then, and have no fixes. Not called after an edit
--   own:has_any(): whether there is a Helper
--   own:close(): closes the texts, but not the Helpers
local helpers = require("writing.language_assistant")
local pieces = require("text.piece_tree")
local results = require("results")

local M = {}

local max, min = math.max, math.min

-- PAUSE_MS: this long after the last edit, the Helpers hear of it, unless something is asked before. MOST_REGIONS: more edited places than this are handed on as one. MOST_TRIES: how often in a row a text is opened that failed.
local PAUSE_MS, MOST_REGIONS, MOST_TRIES = 250, 100, 3
local LONGEST_MS = 3000
-- The most bytes of a problem that are marked. It's marked in its first line only.
local MOST_MARKED = 400

--: Options = { event_loop = results.EventLoop, content = Function({}, { pieces.PieceTree }), on_problems_changed = Function({}, {}) }
-- An edited place: from, to in the text that the Helper has; new_from, new_to: the same place in the text as it is now.
--: Region = { from = Number, to = Number, new_from = Number, new_to = Number }
-- mark_to: where its mark ends.
--: LocatedProblem = { from_byte = Number, to_byte = Number, marked_end_byte = Number, problem = helpers.Problem, line = Line }
-- One Helper. text: nil until it's open. regions: what the text doesn't have yet. waiting: called once the text is up to date, or can't be opened. listing: the request for problems. is_listed: `problems` has what it says of the text as it is now.
-- is_unneeded: nothing has been asked of it yet. can_wait: it was added so. cannot_look: why it can't look at the text
--: Line = { helper = helpers.LanguageAssistant, name = String, helper_folder = Optional(String), text = Optional(helpers.OpenText), is_busy = Boolean, reading = Optional(results.Operation), is_closed = Boolean, tries = Number, regions = List(Region), waiting = List(Function({}, {})), listing = Optional(results.Operation), is_listed = Boolean, asked = Number, is_unneeded = Boolean, can_wait = Boolean, cannot_look = Optional(String) }
--: function HelperAnswer(T) return { answer_value = T, by_line = Line } end
--: Waiting = { hear = Function({}, {}) }

local Helped = {}
Helped.__index = Helped

local function closed() end
--: is(closed, results.ResultCallback(results.NoValue))

function M.new(o)
	--: is(o, Options)
	--: returns(Helped)
	local lines, problems, waiting = {}, {}, {}
	--: is(lines, List(Line)); is(problems, List(LocatedProblem)); is(waiting, List(Waiting))
	-- stamp: another number after each edit. longest: of the problems, in bytes.
	return setmetatable({ o = o, lines = lines, problems = problems, waiting = waiting, stamp = 0, longest = 0, is_closed = false }, Helped)
end

-- Adds an edit to those that a Helper doesn't know yet. a, b: in the text as it was before it.
local function add_region(regions, a, b, size)
	--: is(regions, List(Region)); is(a, Number); is(b, Number); is(size, Number)
	--: returns(List(Region))
	local by, before, out = size - (b - a), 0, {} --: is(out, List(Region))
	local i = 1
	local one = regions[i]
	while one and one.new_to < a do
		out[i], before = one, one.new_to - one.to
		i = i + 1
		one = regions[i]
	end
	-- Those that it touches become one with it.
	local new = { from = a - before, to = b - before, new_from = a, new_to = b } --: is(new, Region)
	while one and one.new_from <= b do
		if one.new_from < new.new_from then new.from, new.new_from = one.from, one.new_from end
		local shift = one.new_to - one.to
		if one.new_to >= b then new.to, new.new_to = one.to, one.new_to else new.to = b - shift end
		i = i + 1
		one = regions[i]
	end
	new.new_to = new.new_to + by
	out[#out + 1] = new
	while one do
		out[#out + 1] = { from = one.from, to = one.to, new_from = one.new_from + by, new_to = one.new_to + by }
		i = i + 1
		one = regions[i]
	end
	local first, last = out[1], out[#out]
	if #out > MOST_REGIONS and first and last then return { { from = first.from, to = last.to, new_from = first.new_from, new_to = last.new_to } } end
	return out
end

local go

-- Whoever waits for all problems hears once each Helper has said something about this text, or can't.
local function tell_waiting(self)
	--: is(self, Helped)
	--: returns()
	for _, line in ipairs(self.lines) do if not line.is_listed then return end end
	local all = self.waiting
	self.waiting = {}
	for _, one in ipairs(all) do one.hear() end
end

local function take_problems(self, line, found)
	--: is(self, Helped); is(line, Line); is(found, List(helpers.Problem))
	--: returns()
	local content, all, known = self.o.content(), {}, {} --: is(all, List(LocatedProblem)); is(known, Set(String))
	for _, one in ipairs(self.problems) do if one.line ~= line then all[#all + 1] = one end end
	for _, one in ipairs(found) do
		local from = max(0, min(one.from_byte, content.byte_count))
		local to = max(from, min(one.to_byte, content.byte_count))
		local seen = pieces.get_text_range(content, from, min(to, from + MOST_MARKED))
		local ends = seen:find("[\r\n]")
		local mark_to = from + (ends and ends > 1 and ends - 1 or #seen)
		-- Not within a character.
		while mark_to < to and mark_to > from and pieces.get_text_range(content, mark_to, mark_to + 1):find("^[\128-\191]") do mark_to = mark_to - 1 end
		all[#all + 1] = { from_byte = from, to_byte = to, marked_end_byte = mark_to, problem = one, line = line }
	end
	table.sort(all, function(a, b)
		if a.from_byte ~= b.from_byte then return a.from_byte < b.from_byte end
		if a.to_byte ~= b.to_byte then return a.to_byte < b.to_byte end
		return a.problem.message < b.problem.message
	end)
	local out, longest = {}, 0 --: is(out, List(LocatedProblem))
	for _, one in ipairs(all) do
		local id = one.from_byte .. " " .. one.to_byte .. " " .. one.problem.message
		if not known[id] then
			known[id], out[#out + 1] = true, one
			longest = max(longest, one.to_byte - one.from_byte)
		end
	end
	local is_other = #out ~= #self.problems
	for i, one in ipairs(self.problems) do
		local new = out[i]
		is_other = is_other or not new or new.from_byte ~= one.from_byte or new.marked_end_byte ~= one.marked_end_byte or new.problem.message ~= one.problem.message or new.problem.diagnostic_severity ~= one.problem.diagnostic_severity
	end
	self.problems, self.longest = out, longest
	if is_other then self.o.on_problems_changed() end
end

-- Whatever told_value is gone.
local function open_again(self, line, text)
	--: is(self, Helped); is(line, Line); is(text, helpers.OpenText)
	--: returns()
	-- An edit on its way fails, too, and then it's opened again.
	if line.text ~= text or line.is_busy then return end
	line.text, line.regions, line.is_listed = nil, {}, false
	go(self, line)
end

local function list_problems(self, line, text)
	--: is(self, Helped); is(line, Line); is(text, helpers.OpenText)
	--: returns()
	local stamp = self.stamp
	line.asked = line.asked + 1
	local asked = line.asked
	line.listing = text.list_problems(function(listed)
		if line.is_closed or self.stamp ~= stamp or line.asked ~= asked then return end
		line.listing = nil
		if listed.discriminator == "not now" then
			local again_in_ms = listed.retry_after_ms
			if not again_in_ms then return open_again(self, line, text) end
			self.o.event_loop.schedule(function() if self.stamp == stamp and line.asked == asked and line.text == text then list_problems(self, line, text) end end, self.o.event_loop.now_ms() + again_in_ms)
			return
		end
		line.is_listed, line.cannot_look = true, listed.discriminator ~= "done" and results.error_message_from_result(listed) or nil
		take_problems(self, line, listed.discriminator == "done" and listed.value or {})
		tell_waiting(self)
	end)
end

-- Hands on the next thing that this Helper has to know, one after the other.
function go(self, line)
	--: is(self, Helped); is(line, Line)
	--: returns()
	if line.is_busy or line.is_closed or line.is_unneeded then return end
	local content, text = self.o.content(), line.text
	local function opened(result)
		--: is(result, results.Result(helpers.OpenText))
		line.is_busy, line.reading = false, nil
		if result.discriminator == "done" then
			if line.is_closed then
				result.value.close(closed)
				return
			end
			line.text, line.tries, line.cannot_look = result.value, 0, nil
		elseif line.is_closed then
			if text then text.close(closed) end
			return
		else
			-- It's opened again with the whole text, as nobody knows what it has.
			line.text, line.regions, line.tries = nil, {}, line.tries + 1
			if line.tries >= MOST_TRIES then
				local all = line.waiting
				line.waiting, line.is_listed, line.cannot_look = {}, true, results.error_message_from_result(result)
				for _, hear in ipairs(all) do hear() end
				take_problems(self, line, {})
				return tell_waiting(self)
			end
		end
		go(self, line)
	end
	--: is(opened, results.ResultCallback(helpers.OpenText))
	if not text then
		if line.tries >= MOST_TRIES then return end
		line.is_busy, line.regions = true, {}
		line.reading = line.helper.open({ name = line.name, content = pieces.get_text(content) }, opened)
		return
	end
	local regions = line.regions
	if #regions > 0 then
		line.regions, line.is_busy = {}, true
		local edit = text.edit
		if edit then
			local all = {} --: is(all, List(helpers.TextEdit))
			for i, one in ipairs(regions) do all[i] = { from_byte = one.from, to_byte = one.to, text = pieces.get_text_range(content, one.new_from, one.new_to) } end
			line.reading = edit(all, opened)
		else line.reading = text.change(pieces.get_text(content), opened) end
		return
	end
	local all = line.waiting
	line.waiting = {}
	for _, hear in ipairs(all) do hear() end
	if not line.is_listed and not line.listing then list_problems(self, line, text) end
end

-- What it's reading isn't needed any more, and would keep the text.
local function close_line(line)
	--: is(line, Line)
	--: returns()
	line.is_closed = true
	local text, reading, listing = line.text, line.reading, line.listing
	if listing then listing.cancel() end
	if not line.is_busy then
		if text then text.close(closed) end
	elseif reading then reading.cancel() end
end

function Helped:add_assistant(helper, name, folder, waits)
	--: is(helper, helpers.LanguageAssistant); is(name, String); is(folder, Optional(String)); is(waits, Optional(Boolean))
	--: returns(Function({}, {}))
	local can_wait = waits == true
	local line = { helper = helper, name = name, helper_folder = folder, text = nil, is_busy = false, reading = nil, is_closed = false, tries = 0, regions = {}, waiting = {}, listing = nil, is_listed = can_wait, asked = 0, is_unneeded = can_wait, can_wait = can_wait, cannot_look = nil } --: is(line, Line)
	self.lines[#self.lines + 1] = line
	go(self, line)
	return function()
		if line.is_closed then return end
		local others = {} --: is(others, List(Line))
		for _, one in ipairs(self.lines) do if one ~= line then others[#others + 1] = one end end
		self.lines = others
		close_line(line)
		take_problems(self, line, {})
		tell_waiting(self)
	end
end

-- is_again: also one that was given up.
local function need(line, is_again)
	--: is(line, Line); is(is_again, Boolean)
	--: returns()
	if line.is_unneeded then line.is_unneeded, line.is_listed = false, false end
	if is_again and line.tries >= MOST_TRIES then line.tries, line.is_listed = MOST_TRIES - 1, false end
end

function Helped:need()
	for _, line in ipairs(self.lines) do
		if line.is_unneeded then
			need(line, false)
			go(self, line)
		end
	end
end

function Helped:replaced(from, to, text)
	--: is(from, Number); is(to, Number); is(text, String)
	--: returns()
	self.stamp, self.waiting = self.stamp + 1, {}
	local stamp, by, size = self.stamp, #text - (to - from), #text
	for _, line in ipairs(self.lines) do
		need(line, false)
		line.regions, line.waiting, line.is_listed = add_region(line.regions, from, to, size), {}, line.tries >= MOST_TRIES
		local listing = line.listing
		line.listing = nil
		if listing then listing.cancel() end
	end
	-- What is typed in or right behind a word belongs to it; a new word doesn't.
	local grows, out = text ~= "" and not text:find("^[%s%p]"), {} --: is(out, List(LocatedProblem))
	local function moved(at, is_end)
		--: is(at, Number); is(is_end, Boolean)
		--: returns(Number)
		if at < from then return at end
		if is_end and at == from then return (from < to or not grows) and at or at + size end
		if at >= to then return at + by end
		return is_end and from or from + size
	end
	for _, one in ipairs(self.problems) do
		local new_from, new_to, mark_to = moved(one.from_byte, false), moved(one.to_byte, true), moved(one.marked_end_byte, true)
		if new_from < new_to or one.from_byte == one.to_byte then
			one.from_byte, one.to_byte, one.marked_end_byte = new_from, max(new_from, new_to), max(new_from, mark_to)
			out[#out + 1] = one
		end
	end
	self.problems, self.longest = out, self.longest + max(0, by)
	self.o.event_loop.schedule(function()
		if self.is_closed or self.stamp ~= stamp then return end
		for _, line in ipairs(self.lines) do go(self, line) end
	end, self.o.event_loop.now_ms() + PAUSE_MS)
end

function Helped:ask_again(helper)
	--: is(helper, Optional(helpers.LanguageAssistant))
	--: returns()
	for _, line in ipairs(self.lines) do
		if helper and line.helper ~= helper or line.is_unneeded or line.tries >= MOST_TRIES then continue end
		local listing = line.listing
		line.is_listed, line.listing = false, nil
		if listing then listing.cancel() end
		-- With edits on the way, it's asked after these.
		if #line.regions == 0 then go(self, line) end
	end
end

function Helped:problems_between(from, to)
	--: is(from, Number); is(to, Number)
	--: returns(List(LocatedProblem))
	local all, out, low, high = self.problems, {}, 1, #self.problems + 1 --: is(out, List(LocatedProblem))
	local least = from - self.longest
	while low < high do
		local middle = math.floor((low + high) / 2)
		local one = all[middle]
		if one and one.from_byte < least then low = middle + 1 else high = middle end
	end
	local one = all[low]
	while one and one.from_byte <= to do
		if one.to_byte >= from then out[#out + 1] = one end
		low = low + 1
		one = all[low]
	end
	return out
end

function Helped:problems_at(at)
	--: is(at, Number)
	--: returns(List(LocatedProblem))
	return self:problems_between(at, at)
end

function Helped:ask(call, told, is_passing)
	--: is(call, Function({ helpers.OpenText, results.ResultCallback(T) }, { Optional(results.Operation) })); is(told, Function({ List(HelperAnswer(T)), List(String) }, {})); is(is_passing, Optional(Boolean))
	--: returns(Function({}, {}))
	local stamp, is_over, left, running = self.stamp, false, #self.lines, {} --: is(running, List(results.Operation))
	local answers, failed = {}, {} --: is(answers, Map(Number, HelperAnswer(T))); is(failed, Map(Number, String))
	local count = left
	local function is_past() return is_over or self.stamp ~= stamp end
	local function one_less()
		left = left - 1
		if left > 0 or is_past() then return end
		is_over = true
		local out, troubles = {}, {} --: is(out, List(HelperAnswer(T))); is(troubles, List(String))
		for i = 1, count do
			out[#out + 1], troubles[#troubles + 1] = answers[i], failed[i]
		end
		told(out, troubles)
	end
	for i, line in ipairs(self.lines) do
		if not is_passing then need(line, true) end
		if line.is_unneeded or line.tries >= MOST_TRIES then
			one_less()
			continue
		end
		line.waiting[#line.waiting + 1] = function()
			local text = line.text
			if is_past() then return end
			if not text then
				failed[i] = line.cannot_look
				return one_less()
			end
			local one = call(text, function(result)
				if result.discriminator == "done" then answers[i] = { answer_value = result.value, by_line = line } else
					failed[i] = results.error_message_from_result(result)
					if result.discriminator == "not now" and not result.retry_after_ms then open_again(self, line, text) else end
				end
				one_less()
			end)
			if one then running[#running + 1] = one else one_less() end
		end
		go(self, line)
	end
	return function()
		if is_over then return end
		is_over = true
		for _, one in ipairs(running) do one.cancel() end
	end
end

function Helped:ask_problems(told)
	--: is(told, Function({ Boolean }, {}))
	--: returns(Function({}, {}))
	local is_over, stamp = false, self.stamp
	local function tell(is_whole)
		--: is(is_whole, Boolean)
		--: returns()
		if is_over then return end
		is_over = true
		told(is_whole)
	end
	local one = { hear = function() tell(true) end } --: is(one, Waiting)
	self.waiting[#self.waiting + 1] = one
	self.o.event_loop.schedule(function() if self.stamp == stamp then tell(false) end end, self.o.event_loop.now_ms() + LONGEST_MS)
	for _, line in ipairs(self.lines) do
		need(line, true)
		go(self, line)
	end
	tell_waiting(self)
	return function() is_over = true end
end

function Helped:has_assistants() return #self.lines > 0 end

function Helped:can(can_it)
	--: is(can_it, Function({ helpers.OpenText }, { Boolean }))
	--: returns(Boolean)
	for _, line in ipairs(self.lines) do
		local text = line.text
		if text and can_it(text) or not text and line.can_wait then return true end
	end
	return false
end

function Helped:troubles()
	--: returns(List(String))
	local out = {} --: is(out, List(String))
	for _, line in ipairs(self.lines) do out[#out + 1] = line.cannot_look end
	return out
end

function Helped:close()
	self.is_closed, self.stamp, self.waiting = true, self.stamp + 1, {}
	for _, line in ipairs(self.lines) do
		close_line(line)
	end
	self.lines, self.problems = {}, {}
end

M.Helped = Helped

return M
