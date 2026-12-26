-- This computer's side of the line between a page and the things it was handed: who reads what, what was asked and what
-- was changed, for any number of devices and pages. The messages are those of docs/javascript.md, "Messages". It knows of
-- no sockets; web.server has those.
--
--   line.new({ things, stamp, now_ms(), log(message), soon(), records }) -> line
--     things(device) -> by name, their functions by name: { kind, prepare }, see Crossing. A device is handed its own, which can do
--       only what this device may, as no message says who asks. Called once for each, until it's forgotten. stamp: which program the pages
--       have to be made for. soon(): turn has to be called in the next turn of the program. records: what remembers for the next start how far
--       each page has come, so that no change is done twice, a Records; or nil, then a page finds nothing of itself after that. is_going():
--       whether changes are under way of which it's certain that their end will be told, however long it takes; or nil, then none is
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
--   line.done(n) -> what a page is told of its change n if it was done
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

-- After so long without a word of how a change ended, its page goes on without that (ms).
local LONGEST = 60000
local NOBODY_KNOWS = "The connection timed out. The change may or may not have been made."

local WRONG, NOT_LET_IN, AGAIN, OTHER_STAMP, ENDS = 4000, 4001, 4002, 4003, 1001

--: local Json = json.Json
-- prepare reads the arguments, with web.values, and gives what then does the call. So an error of prepare is the page's
-- fault, and one of the call is the thing's.
-- What a reading's gives is JSON, or nil while it's waiting. It's called again whenever something it read has changed.
--: Reading = { kind = "read", prepare = Function({ List(Json) }, { Function({}, { Optional(String) }) }) }
-- What a question's gets is told the answer, as a function that writes it as JSON.
--: Answer = Function({ Function({}, { String }) }, {})
--: Asking = { kind = "ask", prepare = Function({ List(Json) }, { Function({ Answer }, {}) }) }
-- What a change's gets is told once how it ended, now or later: why it's refused, for the person to read, "" if nothing is known of that, or
-- nil. Until then no other change of that page is begun. What it reads and asks is answered meanwhile, as it's then, so that a page can go on
-- showing things; a question about a change that hasn't ended has to wait by itself.
--: End = Function({ Optional(String) }, {})
--: Changing = { kind = "change", prepare = Function({ List(Json) }, { Function({ End }, {}) }) }
--: Crossing = OneOf(Reading, Asking, Changing)
--: Things = Map(String, Map(String, Crossing))

-- since: when it was begun
--: Open = { page = Page, since = Number, ended = End }
-- last: how many of its changes were begun, of which only that one can be open: not ended yet. known: up to where it has heard how they ended.
-- answers: to each change after that, as it's sent. seen: larger for those that said hello later
-- noted: up to where the records have how they ended. What isn't there yet isn't told either: if the program were killed then, the page would
-- know of a change that the next program doesn't.
--: Page = { noted = Number, last = Number, known = Number, seen = Number, is_open = Boolean, answers = Map(Number, String) }
-- begins: change n of that page is begun. If the program ends before put, pages has to say whether it was done. ended(why): why that
-- couldn't be written, then it isn't done. put: writes how that page is, but for a change that is open, and
-- calls ended once that is written, or can't be
--: Records = { pages = Function({ String }, { Map(String, Page) }), begins = Function({ String, String, Number, End }, {}),
--:     put = Function({ String, String, Page, Function({}, {}) }, {}), forget = Function({ String, Optional(String) }, {}) }
--: Wire = { next = Function({}, { Optional(String) }), send = Function({ String }, {}), unsent = Function({}, { Number }), close = Function({ Number }, {}) }
-- told: what was sent last, as it was sent. run: gives the entry to send, or "" if there's nothing to say yet.
--: Read = { reader = changes.Reader, told = String, run = Function({}, { String }) }
--: Options = { is_going = Optional(Function({}, { Boolean })), things = Function({ String }, { Things }), stamp = String, now_ms = Function({}, { Number }), log = Function({ String }, {}), soon = Function({}, {}), records = Optional(Records) }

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

local function done(n)
	--: is(n, Number)
	return '["done",' .. json.number(n) .. "]"
end
--: is_function(done, { Number }, { String })
M.done = done

function M.new(o)
	--: is(o, Options)
	local devices, all = {}, {}
	--: is(devices, Map(String, Map(String, Page)))
	--: is(all, List(Connection))
	local handed, open = {}, {}
	--: is(handed, Map(String, Things))
	--: is(open, List(Open))
	return setmetatable({ is_going = o.is_going or function() return false end, things = o.things, handed = handed, stamp = o.stamp, now_ms = o.now_ms, log = o.log, soon = o.soon, records = o.records, devices = devices, open = open, all = all, count = 0, changes = changes.new() }, Line)
end

-- The pages of a device, also from before the start.
local function pages_of(self, device)
	--: is(self, Line)
	--: is(device, String)
	local known, none = self.devices[device], {}
	--: is(none, Map(String, Page))
	if known then return known end
	local pages = self.records and self.records.pages(device) or none
	for _, page in pairs(pages) do self.count = max(self.count, page.seen) end
	self.devices[device] = pages
	return pages
end
--: is_function(pages_of, { Line, String }, { Map(String, Page) })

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
	local readings, due, later, now = {}, {}, {}, self.now_ms()
	--: is(readings, Map(Number, Read))
	--: is(due, List(String))
	--: is(later, List(List(Json)))
	-- later: the changes that wait for the end of one before them.
	local one = setmetatable({ line = self, device = device, things = handed_to(self, device), wire = wire, over = false, id = nil, page = nil, said_hello = false, readings = readings,
		next_reading = 1, reading_count = 0, next_question = 1, question_count = 0, due = due, later = later, dirty = false, heard = now, sent = now }, Connection)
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
	self.readings, self.due, self.later = {}, {}, {}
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
	if self.records then self.records.forget(device, nil) end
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
	local pages, records = pages_of(line, self.device), line.records
	local page = pages[id]
	-- One that knows of later changes than this program was told of them by a program that lost them.
	if not page and sent > 0 or page and known > page.last then
		pages[id] = nil
		if records then records.forget(self.device, id) end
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
			if records then records.forget(self.device, oldest) end
			for _, other in ipairs(those_of(line, self.device)) do
				if other.id == oldest then finish(other, WRONG) end
			end
		end
		local answers = {}
		--: is(answers, Map(Number, String))
		local fresh = { noted = 0, last = 0, known = 0, seen = line.count, is_open = false, answers = answers }
		--: is(fresh, Page)
		pages[id], self.page = fresh, fresh
		-- As a page that has sent something is told that nothing is known of it if this isn't there.
		if records then records.put(self.device, id, fresh, function() end) end
		self.due[#self.due + 1] = '["hello",0]'
		return
	end
	page.seen, self.page = line.count, page
	self.due[#self.due + 1] = '["hello",' .. json.number(page.last) .. "]"
	for n = page.known + 1, page.last do
		if n <= known then page.answers[n] = nil end
		local answer = page.answers[n]
		if answer and n <= page.noted then self.due[#self.due + 1] = answer end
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
	page.last, page.is_open = n, true
	local device, id, records, is_late, trouble = self.device, self.id or "", line.records, false, nil
	--: is(trouble, Optional(String))
	local function tell()
		local answer = page.answers[n]
		if not answer or n <= page.noted then return end
		page.noted = n
		-- Its device may have been ended by just this, or it can have connected again.
		for _, one in ipairs(those_of(line, device)) do
			if one.page == page then one.due[#one.due + 1] = answer end
		end
		if is_late then line.soon() end
	end
	local function note()
		local pages = line.devices[device]
		if records and pages and pages[id] == page then records.put(device, id, page, tell) else tell() end
	end
	local function ended(refused)
		--: is(refused, Optional(String))
		if not page.is_open or page.last ~= n then return end
		page.is_open = false
		page.answers[n] = refused and '["refused",' .. json.number(n) .. "," .. json.text(refused) .. "]" or done(n)
		if is_late then note() end
	end
	--: is(ended, End)
	if records then records.begins(device, id, n, function(why) trouble = why end) end
	if trouble then
		ended(trouble)
	else
		local result, why = attempt(function()
			call(ended)
			return true
		end)
		if not result then
			line.log("a change failed: " .. (why or "no reason given"))
			ended("")
		end
	end
	if page.is_open then
		local one = { page = page, since = line.now_ms(), ended = ended }
		--: is(one, Open)
		line.open[#line.open + 1] = one
	end
	-- Also if it hasn't ended: then this waits behind it.
	note()
	is_late = true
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

-- f: raises an error if what the page sent is wrong, which ends its connection.
local function strictly(self, f)
	--: is(self, Connection)
	--: is(f, Function({}, {}))
	local ok, why = attempt(function()
		f()
		return true
	end)
	if ok or self.over then return end
	self.line.log("a page was refused: " .. (why or "no reason given"))
	finish(self, WRONG)
end

local function is_open(self)
	--: is(self, Connection)
	return self.page ~= nil and self.page.is_open
end
--: is_function(is_open, { Connection }, { Boolean })

-- The changes that waited, up to one that hasn't ended yet. -> whether there was any
local function go_on(self)
	--: is(self, Connection)
	local is_something = false
	strictly(self, function()
		-- A change can end the connection of any page, also this one.
		while not self.over and not is_open(self) do
			local entry = table.remove(self.later, 1)
			if not entry then break end
			is_something = true
			change(self, entry)
		end
	end)
	return is_something
end
--: is_function(go_on, { Connection }, { Boolean })

local function deal(self, message)
	--: is(self, Connection)
	--: is(message, String)
	strictly(self, function()
		local value, reason = json.read(message)
		if value == nil then error(reason or "not JSON", 0) end
		for _, item in ipairs(items_of(value)) do
			if self.over then return end
			local entry = items_of(item)
			local name = text_of(entry[1])
			local kind = KINDS[name]
			if not kind then error("an unknown kind of entry", 0) end
			if #entry ~= kind.parts then error("an entry with too many or too few parts", 0) end
			if (name == "hello") == self.said_hello then error("hello has to be first, and once", 0) end
			if name == "change" and (is_open(self) or self.later[1]) then
				if #self.later >= MOST_CHANGES then wrong("too many changes without an answer") end
				self.later[#self.later + 1] = entry
			else kind.deal(self, entry) end
		end
	end)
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
	local now, more, open = self.now_ms(), false, {}
	--: is(open, List(Open))
	for _, one in ipairs(self.open) do
		if one.page.is_open and self.is_going() then one.since = now end
		if one.page.is_open and now - one.since >= LONGEST then
			self.log("a change hasn't said for a minute how it ended")
			one.ended(NOBODY_KNOWS)
		end
		if one.page.is_open then open[#open + 1] = one end
	end
	self.open = open
	local all = those_of(self, nil)
	for _, one in ipairs(all) do
		-- One before it may have ended it.
		if not one.over and one.later[1] and go_on(one) then more = true end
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
