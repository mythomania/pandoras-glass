-- This computer's side of the line between a page and the things it was handed: who reads what, what was asked and what
-- was changed, for any number of devices and pages. The messages are those of docs/javascript.md, section 4. It knows of
-- no sockets; web.server has those.
--
--   line.new({ things, stamp, now_ms(), log(message), soon(), saved }) -> line
--     things(device) -> by name, their functions by name: { kind, prepare }, see Crossing. A device is handed its own, which can do
--       only what this device may, as no message says who asks. Called once for each, until it's forgotten. stamp: which program the pages
--       have to be made for. soon(): turn has to be called in the next turn of the program. saved: what out() gave, or nil
--   line:connect(device, wire) -> connection; device: a text, of somebody who has been let in. wire: { next() -> the next
--     whole message or nil, send(text), unsent() -> how many bytes haven't left yet, close(code) }; once closed, the line
--     calls none of them again.
--   connection:alive(): something came; connection:gone(): it has ended by itself
--   line:turn() -> after how many ms it has to be called again, or nil: deals with one message of each page, then tells
--     each what is different. Also to be called when something came, or left.
--   line:first(device, asked) -> for a page that this device gets, as JSON: what these readings give now, for page/live.js. asked: each
--     as JSON, '["songs","get",["s12"]]'. One that is waiting is left out.
--   line:forget(device): ends it, at once and for all of its pages. Nothing of it is done or told from then on.
--   line:pages(device) -> how many are connected; line.changes: a device is written when that is another number
--   line:stop(): says that the program ends
--   line:out() -> what has to be kept together with the things, as plain data, so that no change is done twice
local changes = require("things.changes")
local json = require("web.json")
local values = require("web.values")

local M = {}

local floor, max, min = math.floor, math.max, math.min

local MOST_READINGS, MOST_CHANGES, MOST_QUESTIONS, MOST_PAGES = 4096, 64, 32, 16
-- With more bytes waiting to leave, nothing is added.
local FULL = 65536
-- Whoever has sent nothing for so long says that it's still there; who is silent for much longer is gone (ms).
local STILL_THERE, SILENT = 15000, 45000

local WRONG, NOT_LET_IN, AGAIN, OTHER_STAMP, ENDS = 4000, 4001, 4002, 4003, 1001

--: local Json = json.Json
-- prepare reads the arguments, with web.values, and gives what then does the call. So an error of prepare is the page's
-- fault, and one of the call is the thing's.
-- What a reading's gives is JSON, or nil while it's waiting. It's called again whenever something it read has changed.
--: Reading = { kind = "read", prepare = Function({ List(Json) }, { Function({}, { Optional(String) }) }) }
-- What a question's gets is told the answer, as a function that writes it as JSON.
--: Answer = Function({ Function({}, { String }) }, {})
--: Asking = { kind = "ask", prepare = Function({ List(Json) }, { Function({ Answer }, {}) }) }
-- What a change's gives is why it's refused, for the person to read, or nil.
--: Changing = { kind = "change", prepare = Function({ List(Json) }, { Function({}, { Optional(String) }) }) }
--: Crossing = OneOf(Reading, Asking, Changing)
--: Things = Map(String, Map(String, Crossing))

-- answers: to each change after known, as it's sent. seen: larger for those that said hello later.
--: Page = { last = Number, known = Number, seen = Number, answers = Map(Number, String) }
--: Saved = Map(String, Map(String, Page))
--: Wire = { next = Function({}, { Optional(String) }), send = Function({ String }, {}), unsent = Function({}, { Number }), close = Function({ Number }, {}) }
-- told: what was sent last, as it was sent. run: gives the entry to send, or "" if there's nothing to say yet.
--: Read = { reader = changes.Reader, told = String, run = Function({}, { String }) }
--: Options = { things = Function({ String }, { Things }), stamp = String, now_ms = Function({}, { Number }), log = Function({ String }, {}), soon = Function({}, {}), saved = Optional(Saved) }

local Line = {}
Line.__index = Line

local Connection = {}
Connection.__index = Connection

local function wrong(why)
	--: is(why, String)
	error(why, 0)
end

local function whole(value, from)
	--: is(value, Optional(Json))
	--: is(from, Number)
	if type(value) ~= "number" or value < from or value ~= floor(value) or value >= 2 ^ 53 then error("not a number of this kind", 0) end
	return value
end
--: is_function(whole, { Optional(Json), Number }, { Number })

local text_of, items_of = values.text, values.items

function M.new(o)
	--: is(o, Options)
	local devices, all = {}, {}
	--: is(devices, Saved)
	--: is(all, List(Connection))
	local count = 0
	for device, pages in pairs(o.saved or {}) do
		local kept = {}
		--: is(kept, Map(String, Page))
		for id, page in pairs(pages) do
			local answers = {}
			--: is(answers, Map(Number, String))
			for n, answer in pairs(page.answers) do answers[n] = answer end
			kept[id] = { last = page.last, known = page.known, seen = page.seen, answers = answers }
			count = max(count, page.seen)
		end
		devices[device] = kept
	end
	local handed = {}
	--: is(handed, Map(String, Things))
	return setmetatable({ things = o.things, handed = handed, stamp = o.stamp, now_ms = o.now_ms, log = o.log, soon = o.soon, devices = devices, all = all, count = count, changes = changes.new() }, Line)
end

function Line:out()
	local all = {}
	--: is(all, Saved)
	for device, pages in pairs(self.devices) do
		local kept = {}
		--: is(kept, Map(String, Page))
		for id, page in pairs(pages) do
			local answers = {}
			--: is(answers, Map(Number, String))
			for n, answer in pairs(page.answers) do answers[n] = answer end
			kept[id] = { last = page.last, known = page.known, seen = page.seen, answers = answers }
		end
		all[device] = kept
	end
	return all
end
--: is_function(Line.out, { Line }, { Saved })

local function find(things, thing, name)
	--: is(things, Things)
	--: is(thing, Optional(Json))
	--: is(name, Optional(Json))
	local functions = things[text_of(thing)]
	return functions and functions[text_of(name)] or error("nothing of this name is handed out", 0)
end
--: is_function(find, { Things, Optional(Json), Optional(Json) }, { Crossing })

local function handed_to(self, device)
	--: is(self, Line)
	--: is(device, String)
	local things = self.handed[device] or self.things(device)
	self.handed[device] = things
	return things
end
--: is_function(handed_to, { Line, String }, { Things })

function Line:first(device, asked)
	--: is(device, String)
	--: is(asked, List(String))
	local things, out = handed_to(self, device), {}
	--: is(out, List(String))
	for _, text in ipairs(asked) do
		local entry = items_of(json.read(text))
		local crossing = find(things, entry[1], entry[2])
		if crossing.kind ~= "read" then error("not a reading: " .. text, 0) end
		local value = crossing.prepare(items_of(entry[3]))()
		if value then out[#out + 1] = text:sub(1, -2) .. "," .. value .. "]" end
	end
	return "[" .. table.concat(out, ",") .. "]"
end
--: is_function(Line.first, { Line, String, List(String) }, { String })

function Line:connect(device, wire)
	--: is(device, String)
	--: is(wire, Wire)
	local readings, due, now = {}, {}, self.now_ms()
	--: is(readings, Map(Number, Read))
	--: is(due, List(String))
	local one = setmetatable({ line = self, device = device, things = handed_to(self, device), wire = wire, over = false, id = nil, page = nil, said_hello = false, readings = readings,
		next_reading = 1, reading_count = 0, next_question = 1, question_count = 0, due = due, dirty = false, heard = now, sent = now }, Connection)
	--: is(one.id, Optional(String))
	--: is(one.page, Optional(Page))
	self.all[#self.all + 1] = one
	self.changes:wrote(device)
	return one
end

function Connection:alive() self.heard = self.line.now_ms() end

function Connection:gone()
	if self.over then return end
	self.over = true
	for _, reading in pairs(self.readings) do changes.forget(reading.reader) end
	self.readings, self.due = {}, {}
	local all = self.line.all
	for i, one in ipairs(all) do
		if one == self then
			table.remove(all, i)
			break
		end
	end
	self.line.changes:wrote(self.device)
end

local function finish(self, code)
	--: is(self, Connection)
	--: is(code, Number)
	if self.over then return end
	self:gone()
	self.wire.close(code)
end

local function those_of(self, device)
	--: is(self, Line)
	--: is(device, Optional(String))
	local some = {}
	--: is(some, List(Connection))
	for _, one in ipairs(self.all) do
		if not device or one.device == device then some[#some + 1] = one end
	end
	return some
end

function Line:pages(device)
	--: is(device, String)
	self.changes:read(device)
	return #those_of(self, device)
end

function Line:forget(device)
	--: is(device, String)
	self.devices[device], self.handed[device] = nil, nil
	for _, one in ipairs(those_of(self, device)) do finish(one, NOT_LET_IN) end
end

function Line:stop()
	for _, one in ipairs(those_of(self, nil)) do finish(one, ENDS) end
end

local function hello(self, entry)
	--: is(self, Connection)
	--: is(entry, List(Json))
	local line = self.line
	local stamp, id, known, sent = text_of(entry[2]), text_of(entry[3]), whole(entry[4], 0), whole(entry[5], 0)
	if #id ~= 32 or not id:find("^[0-9a-f]+$") then wrong("not the name of a page") end
	if sent < known then wrong("more known than sent") end
	self.said_hello = true
	if stamp ~= line.stamp then return finish(self, OTHER_STAMP) end
	for _, other in ipairs(those_of(line, self.device)) do
		if other.id == id then finish(other, AGAIN) end
	end
	self.id = id
	local pages = line.devices[self.device] or {}
	--: is(pages, Map(String, Page))
	line.devices[self.device] = pages
	local page = pages[id]
	-- One that knows of later changes than this program was told of them by a program that lost them.
	if not page and sent > 0 or page and known > page.last then
		pages[id] = nil
		self.due[#self.due + 1] = '["hello",null]'
		return
	end
	if page and sent < page.last then wrong("fewer sent than have come") end
	line.count = line.count + 1
	if not page then
		local count, oldest, seen = 0, nil, line.count
		--: is(oldest, Optional(String))
		for name, one in pairs(pages) do
			count = count + 1
			if one.seen < seen then oldest, seen = name, one.seen end
		end
		if count >= MOST_PAGES and oldest then
			pages[oldest] = nil
			for _, other in ipairs(those_of(line, self.device)) do
				if other.id == oldest then finish(other, WRONG) end
			end
		end
		local answers = {}
		--: is(answers, Map(Number, String))
		local fresh = { last = 0, known = 0, seen = line.count, answers = answers }
		--: is(fresh, Page)
		pages[id], self.page = fresh, fresh
		self.due[#self.due + 1] = '["hello",0]'
		return
	end
	page.seen, self.page = line.count, page
	self.due[#self.due + 1] = '["hello",' .. json.number(page.last) .. "]"
	for n = page.known + 1, page.last do
		if n <= known then page.answers[n] = nil end
		local answer = page.answers[n]
		if answer then self.due[#self.due + 1] = answer end
	end
	page.known = known
end
--: is_function(hello, { Connection, List(Json) }, {})

local function read(self, entry)
	--: is(self, Connection)
	--: is(entry, List(Json))
	local r, crossing = whole(entry[2], 1), find(self.things, entry[3], entry[4])
	if r ~= self.next_reading then wrong("a reading out of order") end
	if crossing.kind ~= "read" then error("not a reading", 0) end
	local call, line = crossing.prepare(items_of(entry[5])), self.line
	self.next_reading, self.reading_count = r + 1, self.reading_count + 1
	if self.reading_count > MOST_READINGS then wrong("too many readings") end
	local reader = changes.reader(function()
		self.dirty = true
		line.soon()
	end)
	reader.changed, self.dirty = true, true
	local number = json.number(r)
	local reading = { reader = reader, told = "", run = function()
		local said, why = changes.reading(reader, function()
			local value = call()
			-- Here it isn't there yet either: the page goes on waiting.
			return value and '["value",' .. number .. "," .. value .. "]" or ""
		end)
		if said then return said end
		line.log("a reading failed: " .. (why or "no reason given"))
		return '["failed","read",' .. number .. "]"
	end }
	--: is(reading, Read)
	self.readings[r] = reading
end

local function drop(self, entry)
	--: is(self, Connection)
	--: is(entry, List(Json))
	for _, item in ipairs(items_of(entry[2])) do
		local r = whole(item, 1)
		local reading = self.readings[r]
		if not reading then error("no such reading", 0) end
		changes.forget(reading.reader)
		self.readings[r], self.reading_count = nil, self.reading_count - 1
	end
end

local function ask(self, entry)
	--: is(self, Connection)
	--: is(entry, List(Json))
	local q, crossing = whole(entry[2], 1), find(self.things, entry[3], entry[4])
	if q ~= self.next_question then wrong("a question out of order") end
	if crossing.kind ~= "ask" then error("not a question", 0) end
	local call, line, is_open = crossing.prepare(items_of(entry[5])), self.line, true
	self.next_question, self.question_count = q + 1, self.question_count + 1
	if self.question_count > MOST_QUESTIONS then wrong("too many questions") end
	local function finished(said)
		--: is(said, String)
		is_open = false
		self.question_count = self.question_count - 1
		self.due[#self.due + 1] = said
		line.soon()
	end
	local function failed(why)
		--: is(why, Optional(String))
		if not is_open or self.over then return end
		line.log("a question failed: " .. (why or "no reason given"))
		finished('["failed","ask",' .. json.number(q) .. "]")
	end
	local ok, why = attempt(function()
		call(function(write)
			--: is(write, Function({}, { String }))
			if not is_open or self.over then return end
			local text, reason = attempt(write)
			if text then finished('["answer",' .. json.number(q) .. "," .. text .. "]") else failed(reason) end
		end)
		return true
	end)
	if not ok then failed(why) end
end

local function change(self, entry)
	--: is(self, Connection)
	--: is(entry, List(Json))
	local page, line = self.page, self.line
	if not page then error("a change of a page that isn't known", 0) end
	local n, crossing = whole(entry[2], 1), find(self.things, entry[3], entry[4])
	if crossing.kind ~= "change" then error("not a change", 0) end
	local call = crossing.prepare(items_of(entry[5]))
	if n <= page.last then
		-- It came before, and the line broke before its answer was there.
		local answer = page.answers[n]
		if not answer then error("a change whose answer is known", 0) end
		self.due[#self.due + 1] = answer
		return
	end
	if n ~= page.last + 1 then wrong("a change out of order") end
	if n - page.known > MOST_CHANGES then wrong("too many changes without an answer") end
	-- Counted before it is done, so that nothing that happens meanwhile can do it a second time.
	local number = json.number(n)
	page.last, page.answers[n] = n, '["done",' .. number .. "]"
	local result, why = attempt(function()
		local refused = call()
		return { reason = refused and json.text(refused) or nil }
	end)
	if not result then line.log("a change failed: " .. (why or "no reason given")) end
	local reason = not result and '""' or result and result.reason
	if reason then page.answers[n] = '["refused",' .. number .. "," .. reason .. "]" end
	-- Its device may have been ended by just this.
	local answer = page.answers[n]
	if answer and not self.over then self.due[#self.due + 1] = answer end
end

local function know(self, entry)
	--: is(self, Connection)
	--: is(entry, List(Json))
	local page, n = self.page, whole(entry[2], 1)
	if not page then error("answers to a page that isn't known", 0) end
	if n < page.known or n > page.last then wrong("an answer that nobody gave") end
	for i = page.known + 1, n do page.answers[i] = nil end
	page.known = n
end

--: Kind = { parts = Number, deal = Function({ Connection, List(Json) }, {}) }
local KINDS = { hello = { parts = 5, deal = hello }, read = { parts = 5, deal = read }, drop = { parts = 2, deal = drop },
	ask = { parts = 5, deal = ask }, change = { parts = 5, deal = change }, known = { parts = 2, deal = know } }
--: is(KINDS, Map(String, Kind))

local function deal(self, message)
	--: is(self, Connection)
	--: is(message, String)
	local ok, why = attempt(function()
		local value, reason = json.read(message)
		if value == nil then error(reason or "not JSON", 0) end
		for _, item in ipairs(items_of(value)) do
			-- An entry can end the connection of any page, also this one.
			if self.over then return true end
			local entry = items_of(item)
			local name = text_of(entry[1])
			local kind = KINDS[name]
			if not kind then error("an unknown kind of entry", 0) end
			if #entry ~= kind.parts then error("an entry with too many or too few parts", 0) end
			if (name == "hello") == self.said_hello then error("hello has to be first, and once", 0) end
			kind.deal(self, entry)
		end
		return true
	end)
	if ok or self.over then return end
	self.line.log("a page was refused: " .. (why or "no reason given"))
	finish(self, WRONG)
end

-- One message with all that is different by now.
local function tell(self, now)
	--: is(self, Connection)
	--: is(now, Number)
	if self.over or not self.dirty and #self.due == 0 and now - self.sent < STILL_THERE or self.wire.unsent() > FULL then return end
	local entries, due, start = {}, self.due, 1
	--: is(entries, List(String))
	self.due = {}
	local first = due[1]
	if first and first:sub(1, 8) == '["hello"' then entries[1], start = first, 2 end
	if self.dirty then
		self.dirty = false
		local numbers = {}
		--: is(numbers, List(Number))
		for r in pairs(self.readings) do numbers[#numbers + 1] = r end
		table.sort(numbers)
		for _, r in ipairs(numbers) do
			local reading = self.readings[r]
			if reading and reading.reader.changed then
				local said = reading.run()
				if self.over then return end
				if said ~= "" and said ~= reading.told then
					reading.told = said
					entries[#entries + 1] = said
				end
			end
		end
	end
	for i = start, #due do entries[#entries + 1] = due[i] end
	if #entries == 0 and now - self.sent < STILL_THERE then return end
	self.sent = now
	self.wire.send("[" .. table.concat(entries, ",") .. "]")
end

function Line:turn()
	local now, more = self.now_ms(), false
	local all = those_of(self, nil)
	for _, one in ipairs(all) do
		-- One before it may have ended it.
		local message = not one.over and one.wire.next() or nil
		if message and not one.over then
			more, one.heard = true, now
			deal(one, message)
		end
	end
	local next_time = nil
	--: is(next_time, Optional(Number))
	for _, one in ipairs(all) do
		if not one.over and now - one.heard >= SILENT then finish(one, ENDS) end
		tell(one, now)
		if not one.over then
			local wait = min(one.heard + SILENT, max(one.sent + STILL_THERE, now + 1000)) - now
			next_time = next_time and min(next_time, wait) or wait
		end
	end
	return more and 0 or next_time
end
--: is_function(Line.turn, { Line }, { Optional(Number) })

M.Line = Line
M.Connection = Connection

return M
