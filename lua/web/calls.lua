-- What one device asks for over HTTP, and what became of it: a change that breaks isn't done a second time, and the device can find out how it ended. An answer that
-- takes long doesn't keep its connection. docs/interfaces.md, "When the connection breaks", has the reasons.
--
--   calls.new({ reached, now_ms(), random(count), began_ms, soon() }) -> Calls; reached: web.reaching's, of the device. began_ms: since when it's certain that a key that
--     isn't known never came: the start of the program. soon(): turn has to be called in the next turn of the program
--   All `hear` get an Answer once, now or later, and what they return ends that: nobody hears of it any more. is_patient: they wait as long as it takes. Otherwise, after 5 s, they
--     hear of a 202 with { "is": "later", "call": key }, and wait(key) says when it's there
--   calls:read(at, name, query, is_patient, hear): what only reads. It's stopped if nobody wants it any more. After a 202, the same question gets the answer that has come
--   calls:change(key, at, name, given, is_patient, hear): anything. key: 32 hex digits, of who asks; one that came before isn't done again, but has the same answer
--   calls:find(key, is_patient, hear): what became of it. A 404 with { "is": "unknown", "knows_ms" }: it never came, if it was sent less than so many ms ago, and it isn't done if
--     it comes now
--   calls:stop(key)
--   calls:wait(key, { ready(), progress(Progress) }) -> a function that ends it. ready: it's there, or nobody knows it
--   calls:follow(at, name, hear) -> a Running, as reached:follow
--   calls:content(at, told) -> a Running, as reached:content
--   calls:used(): the device is there. calls:turn() -> after how many ms it has to be called again, or nil. calls:is_gone(): nobody was there for an hour, and nothing is under way
--   calls:close(): what a page began to write and didn't finish is given up
local hash = require("web.hash")
local json = require("web.json")
local reaching = require("web.reaching")
local results = require("results")

local M = {}

local LATER_MS = 5000
-- For how long what became of a change is known, and what it gave is there, when nobody comes any more; and how long an answer that was late waits for who asked.
local KNOWN_MS, FETCHED_MS = 60 * 60 * 1000, 60 * 1000
-- Under way at once.
local MOST = 256

--: local Json = json.Json
--: local Answer = reaching.Answer
--: local Running = results.Running
--: local Progress = results.Progress
--: Hear = Function({ Answer }, {})
--: Waiting = { ready = Function({}, {}), progress = Function({ Progress }, {}) }
--: Hearer = { hear = Hear, later_at = Optional(Number) }
-- question: of one that only reads; nil: of a change. forgets_at: when nobody can want it any more; nil: as long as it's under way or somebody waits
--: Call = { key = String, question = Optional(String), is_late = Boolean, running = Optional(Running), answer = Optional(Answer), hearers = List(Hearer), waiting = List(Waiting), forgets_at = Optional(Number) }
--: Options = { reached = reaching.Reached, now_ms = Function({}, { Number }), random = Function({ Number }, { String }), began_ms = Number, soon = Function({}, {}) }

local Calls = {}
Calls.__index = Calls

function M.new(o)
	--: is(o, Options)
	local all = {}
	--: is(all, Map(String, Call))
	return setmetatable({ all = all, reached = o.reached, now_ms = o.now_ms, random = o.random, began_ms = o.began_ms, soon = o.soon, used_at = o.now_ms() }, Calls)
end

local function said(status, body)
	--: is(status, Number)
	--: is(body, String)
	return { status = status, type = "application/json", body = body, holds = "nothing private", lasts = false }
end
--: is_function(said, { Number, String }, { Answer })

local function not_now(why) return said(503, '{"is":"not now","why":' .. json.text(why) .. "}") end
--: is_function(not_now, { String }, { Answer })

local function take_out(list, one)
	--: is(list, List(T))
	--: is(one, T)
	for i = #list, 1, -1 do if list[i] == one then table.remove(list, i) end end
end
--: is_function(take_out, { List(T), T }, {})

-- Nobody listens to one that only reads: it needn't go on.
local function look_after(self, call)
	--: is(self, Calls)
	--: is(call, Call)
	if #call.hearers > 0 or #call.waiting > 0 then
		call.forgets_at = nil
		return
	end
	if call.question and not call.is_late and not call.answer then
		self.all[call.key] = nil
		local running = call.running
		if running then running.stop() end
		return
	end
	if call.question or call.answer then
		call.forgets_at = call.forgets_at or self.now_ms() + (call.question and FETCHED_MS or KNOWN_MS)
		self.soon()
	end
end

local function listen(self, call, is_patient, hear)
	--: is(self, Calls)
	--: is(call, Call)
	--: is(is_patient, Boolean)
	--: is(hear, Hear)
	local answer = call.answer
	if answer then
		if call.question then self.all[call.key] = nil end
		hear(answer)
		return function() end
	end
	local later_at = nil
	--: is(later_at, Optional(Number))
	if not is_patient then later_at = self.now_ms() + LATER_MS end
	local one = { hear = hear, later_at = later_at } --: is(one, Hearer)
	call.hearers[#call.hearers + 1] = one
	call.forgets_at = nil
	self.soon()
	return function()
		take_out(call.hearers, one)
		if self.all[call.key] == call then look_after(self, call) end
	end
end
--: is_function(listen, { Calls, Call, Boolean, Hear }, { Function({}, {}) })

-- begin(hear) -> its Running
local function begin(self, key, question, is_patient, hear, start)
	--: is(self, Calls)
	--: is(key, String)
	--: is(question, Optional(String))
	--: is(is_patient, Boolean)
	--: is(hear, Hear)
	--: is(start, Function({ Hear }, { Running }))
	local count = 0
	for _, one in pairs(self.all) do if not one.answer then count = count + 1 end end
	if count >= MOST then
		hear(not_now("Too many requests at once."))
		return function() end
	end
	local new = { key = key, question = question, is_late = false, running = nil, answer = nil, hearers = {}, waiting = {}, forgets_at = nil }
	--: is(new, Call)
	local all = self.all
	all[key] = new
	local call = all[key]
	local leave = listen(self, call, is_patient, hear)
	local running = start(function(answer)
		if call.answer then return end
		call.answer, call.running = answer, nil
		local hearers, waiting = call.hearers, call.waiting
		call.hearers, call.waiting = {}, {}
		if question and #hearers > 0 then self.all[key] = nil end
		for _, one in ipairs(hearers) do one.hear(answer) end
		for _, one in ipairs(waiting) do one.ready() end
		if self.all[key] == call then look_after(self, call) end
	end)
	if call.answer then return leave end
	call.running = running
	local follow = running.follow_progress
	if follow then follow(function(progress) for _, one in ipairs(call.waiting) do one.progress(progress) end end) end
	return leave
end
--: is_function(begin, { Calls, String, Optional(String), Boolean, Hear, Function({ Hear }, { Running }) }, { Function({}, {}) })

function Calls:read(at, name, query, is_patient, hear)
	--: is(at, String)
	--: is(name, String)
	--: is(query, String)
	--: is(is_patient, Boolean)
	--: is(hear, Hear)
	local question = at .. "\n" .. name .. "\n" .. query
	for _, one in pairs(self.all) do
		if one.question == question and one.is_late then return listen(self, one, is_patient, hear) end
	end
	return begin(self, hash.hex(self.random(16)), question, is_patient, hear, function(told) return self.reached:get(at, name, query, told) end)
end
--: is_function(Calls.read, { Calls, String, String, String, Boolean, Hear }, { Function({}, {}) })

function Calls:change(key, at, name, given, is_patient, hear)
	--: is(key, String)
	--: is(at, String)
	--: is(name, String)
	--: is(given, Optional(Json))
	--: is(is_patient, Boolean)
	--: is(hear, Hear)
	local before = self.all[key]
	if before then return listen(self, before, is_patient, hear) end
	return begin(self, key, nil, is_patient, hear, function(told) return self.reached:change(key, at, name, given, told) end)
end
--: is_function(Calls.change, { Calls, String, String, String, Optional(Json), Boolean, Hear }, { Function({}, {}) })

function Calls:find(key, is_patient, hear)
	--: is(key, String)
	--: is(is_patient, Boolean)
	--: is(hear, Hear)
	local before = self.all[key]
	if before then return listen(self, before, is_patient, hear) end
	local now = self.now_ms()
	-- It may still be on its way, and whoever hears of this takes it as not done.
	self.all[key] = { key = key, question = nil, is_late = false, running = nil, answer = not_now("The request arrived too late."), hearers = {}, waiting = {}, forgets_at = now + KNOWN_MS }
	self.soon()
	hear(said(404, '{"is":"unknown","knows_ms":' .. ("%d"):format(math.min(now - self.began_ms, KNOWN_MS)) .. "}"))
	return function() end
end
--: is_function(Calls.find, { Calls, String, Boolean, Hear }, { Function({}, {}) })

function Calls:stop(key)
	--: is(key, String)
	local call = self.all[key]
	local running = call and call.running
	if running then running.stop() end
end

function Calls:wait(key, waiting)
	--: is(key, String)
	--: is(waiting, Waiting)
	local call = self.all[key]
	if not call or call.answer then
		waiting.ready()
		return function() end
	end
	call.waiting[#call.waiting + 1] = waiting
	call.forgets_at = nil
	return function()
		take_out(call.waiting, waiting)
		if self.all[key] == call then look_after(self, call) end
	end
end
--: is_function(Calls.wait, { Calls, String, Waiting }, { Function({}, {}) })

function Calls:follow(at, name, hear) return self.reached:follow(at, name, hear) end

function Calls:content(at, told) return self.reached:content(at, told) end

function Calls:used() self.used_at = self.now_ms() end

function Calls:turn()
	local now, next_time = self.now_ms(), nil
	--: is(next_time, Optional(Number))
	local all = {}
	--: is(all, List(Call))
	for _, one in pairs(self.all) do all[#all + 1] = one end
	for _, call in ipairs(all) do
		local hearers = {}
		--: is(hearers, List(Hearer))
		for i, one in ipairs(call.hearers) do hearers[i] = one end
		for _, one in ipairs(hearers) do
			local at = one.later_at
			if at and at <= now then
				take_out(call.hearers, one)
				call.is_late = true
				one.hear(said(202, '{"is":"later","call":' .. json.text(call.key) .. "}"))
				if self.all[call.key] == call then look_after(self, call) end
			elseif at then next_time = next_time and math.min(next_time, at) or at end
		end
		local forgets_at = call.forgets_at
		if forgets_at and forgets_at <= now then
			self.all[call.key] = nil
			local running = call.running
			if running then running.stop() end
		elseif forgets_at then next_time = next_time and math.min(next_time, forgets_at) or forgets_at end
	end
	local gone_at = self.used_at + KNOWN_MS
	if gone_at > now then next_time = next_time and math.min(next_time, gone_at) or gone_at end
	return next_time and math.max(0, next_time - now)
end
--: is_function(Calls.turn, { Calls }, { Optional(Number) })

function Calls:is_gone()
	if self.now_ms() - self.used_at < KNOWN_MS then return false end
	for _, one in pairs(self.all) do if not one.answer then return false end end
	return true
end
--: is_function(Calls.is_gone, { Calls }, { Boolean })

function Calls:close()
	for _, one in pairs(self.all) do
		local running = one.running
		if one.question and running then running.stop() end
	end
	self.all = {}
	self.reached:close()
end

M.Calls = Calls

return M
