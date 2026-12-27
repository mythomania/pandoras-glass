-- What a device reaches of what it was given, at addresses that are the way there: "home/list/Pictures/list/sea.jpg/file" is what `list` of `home` gives, in it the
-- one that has the key "Pictures", and so on. docs/interfaces.md, "From elsewhere", has the reasons.
--
--   reaching.new({ begins, log(message), change_key }) -> Reached, for one device; begins: by name, what writes it: function(side) folder_carried.Folder(side).write(home, "home") end
--     change_key() -> another one each time, also after a new start; nil: nothing can be changed from there, and what is there only says what reads
--   reached:get(at, name, query, hear) -> a Running. at: an address; name: of the function that is called, or "": the thing itself, whose answer has its type, too. query: "with=", what it takes as
--     JSON, if it takes something. All else in it only makes the address another one for a browser
--   Answer: status, type and body as HTTP has them; lasts: the same address gives the same for good, as the function is results.Lasting, and each thing that it's
--     about has a hash in its address with the time of its last change in it; holds: what is in it, by what results.Content and Password mark; again_in_seconds: only for a 503
--   reached:content(at, told) -> a Running: told(a Result of a Stream), of a thing that has read_part, such as a file. It's asked for each time, so that it's only found while the device may see it.
--     size_bytes: nil if unknown. tag: names this content for good, or nil. read(from_byte, count_bytes, told): fewer bytes only at its end
--   For whoever shows things in this very program:
--   reached:find(at, told): the Entry of what is there by now, for which the last function on the way is called again. reached:call(at, name, given, hear) -> a Running: any function; given: what it takes, or nil. What comes of one that changes something is at
--     "calls/…", which is there as long as it's kept, and the way to it is never gone again, as that would change something again
--   reached:follow(at, name, hear) -> a Running
--   reached:change(key, at, name, given, hear): as call, but hear gets an Answer, and what comes of it is at "calls/{key}/…"
--   reached:put(at, write) -> the JSON of a thing that is given out without having been asked for there. write(side, at): as its kind's Carried
--   reached:close(): every results.Writing that such a call gave, and that is neither finished nor given up, is given up. Until then it's there, however much else was given out
--   reached:way_of(at, name, given) -> the address of what a function that reads gives. reached:way_beside(at, key) -> that of another one in the same list
--
-- A thing that was given out is kept for a while. If it's no longer there, the way is gone again from where something is, by calling what reads. An address ends in "#" and a
-- hash of what the thing was told with, so that what was done for one doesn't reach another that is at its place now.
local ways = require("web.addresses")
local carried = require("web.carried")
local hash = require("web.hash")
local percent = require("web.percent")
local json = require("web.json")
local results = require("results")

local M = {}

-- After so many things, those that weren't used since the last time this many came are forgotten. Those that a list gave are found again when they're needed; what a change gave isn't, nor what nothing tells from others beside it,
-- so more of it is kept, and long lists don't push it out. With a file goes about 5 KB.
local MOST, MOST_OF_CALLS = 1500, 20000
-- What results.Writing has: it holds something until one of the last two.
local WRITING = { "write", "finish", "give_up" }
-- Of the hash (hex digits).
local DIGITS = 12

--: local Json = json.Json
--: Beginnings = Map(String, Function({ carried.Side }, { String }))
--: Answer = { status = Number, type = String, body = String, holds = carried.Holds, lasts = Boolean, again_in_seconds = Optional(Number) }
--: Stream = { size_bytes = Optional(Number), tag = Optional(String), read = Function({ Number, Number, results.Told(String) }, { results.Running }) }
--: Options = { begins = Beginnings, log = Function({ String }, {}), change_key = Optional(Function({}, { String })) }
-- is_dated: when it was changed is in the hash.
--: Given = { entry = carried.Entry, hash = String, is_dated = Boolean }
--: Kept = { now = Map(String, Given), before = Map(String, Given), kept = Number, most = Number }

local Reached = {}
Reached.__index = Reached

local function kept_for(self, way)
	--: is(self, Reached); is(way, String)
	return (way:sub(1, 6) == "calls/" or way:find("/~", 1, true)) and self.of_calls or self.of_lists
end
--: is_function(kept_for, { Reached, String }, { Kept })

local function look(self, way)
	--: is(self, Reached)
	--: is(way, String)
	local own = kept_for(self, way)
	local given = own.now[way]
	if given then return given end
	given = own.before[way] or self.writing[way]
	if given then own.now[way] = given end
	return given
end
--: is_function(look, { Reached, String }, { Optional(Given) })

-- So that the next one who goes there asks for it anew. Returns whether that can lead to it again: not to a result that is only kept here, nor to what is being written.
local function forget(self, way)
	--: is(self, Reached)
	--: is(way, String)
	if way:find("/~", 1, true) or self.begins[way] or self.writing[way] then return false end
	local own = kept_for(self, way)
	own.now[way], own.before[way] = nil, nil
	return true
end
--: is_function(forget, { Reached, String }, { Boolean })

function M.new(o)
	--: is(o, Options)
	local function kept(most)
		--: is(most, Number)
		return { now = {}, before = {}, kept = 0, most = most }
	end
	--: is_function(kept, { Number }, { Kept })
	local self = setmetatable({ begins = o.begins, log = o.log, of_lists = kept(MOST), of_calls = kept(MOST_OF_CALLS), count = 0, side = nil, writing = {}, change_key = o.change_key }, Reached)
	--: is(self.side, Optional(carried.Side))
	self.writing = {}
	--: is(self.writing, Map(String, Given))
	self.side = {
		add = function(way, type_, values, calls)
			local mark, can = "", {}
			--: is(can, List(String))
			if values ~= "" then mark = hash.hex(hash.sha256(values)):sub(1, DIGITS)
			elseif way:find("/~%d+$") then
				-- Nothing tells it from another one at the same place.
				self.count = self.count + 1
				mark = ("n%d"):format(self.count)
			end
			for name, one in pairs(calls) do if one.does == "reads" or self.change_key then can[#can + 1] = json.any_text(name) end end
			table.sort(can)
			local at = mark == "" and way or way .. "#" .. mark
			local text = "{" .. carried.join({ carried.field("at", json.any_text(at)), '"can":[' .. table.concat(can, ",") .. "]", values }) .. "}"
			local entry = { at = at, type = type_, text = text, calls = calls, holds = carried.holds() } --: is(entry, carried.Entry)
			local given = { entry = entry, hash = mark, is_dated = values:find('"changed_at_unix_seconds":', 1, true) ~= nil } --: is(given, Given)
			local own = kept_for(self, way)
			own.now[way] = given
			local is_writing = way:find("^calls/") ~= nil
			for _, name in ipairs(WRITING) do is_writing = is_writing and calls[name] ~= nil end
			if is_writing then self.writing[way] = given end
			own.kept = own.kept + 1
			if own.kept >= own.most then own.before, own.now, own.kept = own.now, {}, 0 end
			return entry
		end,
		find = function(at)
			local way, mark = at:match("^([^#]*)#?(.*)$")
			local given = way and look(self, way)
			return given and given.hash == mark and given.entry or nil
		end,
		step = function(way, key, number)
			if key then return (way:gsub("%++$", "")) .. "/" .. percent.key(key) end
			return way .. ("/~%d"):format(number)
		end,
		ask = function() error("only a page asks", 0) end,
	}
	return self
end

local GONE = "It no longer exists."

-- Makes sure that what is at an address is there, and tells its entry.
local function go(self, at, steps, told)
	--: is(self, Reached)
	--: is(at, String)
	--: is(steps, results.Steps)
	--: is(told, results.Told(carried.Entry))
	local way, mark = at:match("^([^#]*)#?(.*)$")
	if not way then return told(results.failed(GONE)) end
	-- How many parts of what a function gives were asked for on this way.
	local parts, asked = {}, {}
	--: is(parts, Map(String, Number)); is(asked, Set(String))
	local function on()
		if steps.is_stopped() then return told({ is = "stopped" }) end
		local given = look(self, way)
		if given then
			if mark ~= "" and given.hash ~= mark then return told(results.failed("It was changed in the meantime.")) end
			return told(results.done(given.entry))
		end
		if way:find("/~", 1, true) then return told(results.failed("The computer no longer has this result. Reload to get it again.")) end
		-- The last thing on the way that is there, and the part after it.
		local before, near = way, nil
		--: is(near, Optional(Given))
		while not near do
			local shorter = before:match("^(.*)/[^/]*$")
			if not shorter then break end
			before = shorter
			near = look(self, before)
		end
		if not near then
			local begin = self.begins[before]
			local side = self.side
			if not begin or not side then return told(results.failed(GONE)) end
			carried.begin()
			begin(side)
			if not look(self, before) then return told(results.failed(GONE)) end
			return on()
		end
		local part = way:sub(#before + 2):match("^[^/+]*") or ""
		local step = before .. "/" .. part
		local count = parts[step] or 0
		local call, with = near.entry.calls[part:match("^[%w_]*") or ""], percent.decoded(part:match("=(.*)$") or "")
		if count > 0 then
			local more = look(self, step .. ("+"):rep(count))
			call, with = more and more.entry.calls.list_more or nil, ""
		end
		if not call or call.does ~= "reads" then return told(results.failed(GONE)) end
		-- One of a list by its key.
		local key = call.one and way:sub(#step + 2):match("^[^/]+")
		local one = key and near.entry.calls[call.one or ""]
		if key and one then
			local its = step .. "/" .. key
			if asked[its] then return told(results.failed(GONE)) end
			asked[its] = true
			return steps.now(one.call(percent.decoded(key), its, function(result)
				if result.is == "done" or result.is == "bytes" then return on() end
				told(result)
			end))
		end
		parts[step] = count + 1
		local value = nil
		--: is(value, Optional(Json))
		if with ~= "" then value = json.read_any(with) end
		steps.now(call.call(value, step .. ("+"):rep(count), function(result)
			if result.is == "done" or result.is == "bytes" then return on() end
			told(result)
		end))
	end
	on()
end

-- The addresses of all things in what a function is given.
local function addresses(value, found)
	--: is(value, Json)
	--: is(found, List(String))
	if type(value) ~= "table" then return end
	if value.is == "list" then for _, one in ipairs(value.items) do addresses(one, found) end
	elseif value.is == "object" then
		local at = value.fields.at
		if type(at) == "string" then found[#found + 1] = at end
		for _, one in pairs(value.fields) do addresses(one, found) end
	else return end
end

local STATUS = { failed = 422, ["not now"] = 503, unclear = 502, stopped = 409 }
--: is(STATUS, Map(String, Number))

local function answer(told, lasts)
	--: is(told, carried.Told)
	--: is(lasts, Boolean)
	if told.is == "bytes" then return { status = 200, type = "application/octet-stream", body = told.bytes, holds = told.holds, lasts = lasts } end
	if told.is == "done" then return { status = 200, type = "application/json", body = '{"is":"done","value":' .. told.value .. "}", holds = told.holds, lasts = lasts } end
	local why, again = "", ""
	local seconds, ms = nil, nil
	--: is(seconds, Optional(Number))
	--: is(ms, Optional(Number))
	if told.is == "stopped" then why = ""
	elseif told.is == "not now" then why, ms = ',"why":' .. json.any_text(told.why), told.again_in_ms
	else why = ',"why":' .. json.any_text(told.why) end
	if ms then
		again = ',"again_in_ms":' .. json.number(ms)
		seconds = math.ceil(ms / 1000)
	end
	return { status = STATUS[told.is] or 500, type = "application/json", body = '{"is":' .. json.text(told.is) .. why .. again .. "}", holds = "content", lasts = false, again_in_seconds = seconds }
end
--: is_function(answer, { carried.Told, Boolean }, { Answer })

-- Goes to an address and to those of all things in what is given there, and then: act(entry, is_dated). is_dated: each of them has a hash that says which one it is. What a
-- device begins at has none, as it's no other one later.
local function go_to_all(self, at, given, steps, fail, act)
	--: is(self, Reached)
	--: is(at, String)
	--: is(given, Optional(Json))
	--: is(steps, results.Steps)
	--: is(fail, Function({ results.Trouble }, {}))
	--: is(act, Function({ carried.Entry, Boolean }, {}))
	local needed, is_dated = {}, true
	--: is(needed, List(String))
	if given ~= nil then addresses(given, needed) end
	local function next_one(i)
		--: is(i, Number)
		go(self, needed[i] or at, steps, function(found)
			if found.is ~= "done" then return fail(found) end
			local way, mark = (needed[i] or at):match("^([^#]*)#?(.*)$")
			local given = way and look(self, way)
			is_dated = is_dated and (given ~= nil and given.is_dated and mark ~= "" or not needed[i] and way ~= nil and self.begins[way] ~= nil and #needed > 0)
			if needed[i] then return next_one(i + 1) end
			act(found.value, is_dated)
		end)
	end
	next_one(1)
end

-- change_way: where what comes of a change is; nil: it can't change anything.
local function ask(self, at, name, given, change_way, hear)
	--: is(self, Reached)
	--: is(at, String)
	--: is(name, String)
	--: is(given, Optional(Json))
	--: is(change_way, Optional(String))
	--: is(hear, Function({ carried.Told, Boolean }, {}))
	local steps = results.steps_with_progress()
	local function fail(trouble) hear(trouble, false) end
	--: is_function(fail, { results.Trouble }, {})
	local is_again = false
	local go_there = function() end --: is(go_there, Function({}, {}))
	local function act(entry, is_dated)
		--: is(entry, carried.Entry)
		--: is(is_dated, Boolean)
		if name == "" then return hear({ is = "done", value = entry.text, holds = entry.holds }, false) end
		local call = entry.calls[name]
		if not call then
			-- An address without a hash is of whatever is there now, and what is kept of it can be from before: a program that has been paused since can go on.
			if is_again or at:find("#", 1, true) or not forget(self, at) then return fail(results.failed("This isn't supported.")) end
			is_again = true
			return go_there()
		end
		local way = change_way
		-- What a change is given can be a whole file, and isn't in its address.
		if call.does == "reads" then way = ways.way_of(entry.at, name, given) end
		local own_way = way
		if not own_way then return fail(results.failed("This device can only read.")) end
		local ok, why = attempt(function()
			local thing = entry.at:match("^[^#]*") or ""
			local running = call.call(given, own_way, function(told)
				local is_over = told.is == "done" and (name == "finish" or name == "give_up")
				if is_over then self.writing[thing] = nil end
				hear(told, call.lasts == true and is_dated)
			end)
			local follow = running.follow_progress
			if follow then follow(steps.tell_progress) end
			steps.now(running)
			return true
		end)
		if not ok then
			self.log("something that was asked for failed: " .. (why or "unknown error"))
			fail(results.failed("Invalid request."))
		end
	end
	--: is_function(act, { carried.Entry, Boolean }, {})
	go_there = function() go_to_all(self, at, given, steps, fail, act) end
	go_there()
	return steps.running
end
--: is_function(ask, { Reached, String, String, Optional(Json), Optional(String), Function({ carried.Told, Boolean }, {}) }, { results.Running })

function Reached:get(at, name, query, hear)
	--: is(at, String)
	--: is(name, String)
	--: is(query, String)
	--: is(hear, Function({ Answer }, {}))
	local function tell(told, lasts)
		--: is(told, carried.Told)
		--: is(lasts, Boolean)
		hear(answer(told, lasts))
	end
	local text = ("&" .. query):match("&with=([^&]*)")
	local with, wrong = nil, nil
	--: is(with, Optional(Json))
	if text then with, wrong = json.read_any(percent.decoded(text)) end
	if wrong then
		tell(results.failed("Invalid request."), false)
		return { stop = function() end }
	end
	if name == "" then
		-- What is there by now, and of which type, as nothing else says that to a page.
		return self:find(at, function(found)
			if found.is ~= "done" then return tell(found, false) end
			local entry = found.value
			hear({ status = 200, type = "application/json", body = '{"is":"done","type":' .. json.text(entry.type) .. ',"value":' .. entry.text .. "}", holds = entry.holds, lasts = false })
		end)
	end
	return ask(self, at, name, with, nil, tell)
end
--: is_function(Reached.get, { Reached, String, String, String, Function({ Answer }, {}) }, { results.Running })

function Reached:content(at, told)
	--: is(self, Reached); is(at, String); is(told, results.Told(Stream))
	local steps = results.steps()
	go(self, at, steps, function(found)
		if found.is ~= "done" then return told(found) end
		local entry = found.value
		local call = entry.calls.read_part
		if not call or call.does ~= "reads" then return told(results.failed("This isn't supported.")) end
		local value, given = json.read_any(entry.text), look(self, at:match("^[^#]*") or "")
		local size = type(value) == "table" and value.is == "object" and value.fields.size_bytes or nil
		local stream = { size_bytes = type(size) == "number" and size or nil, tag = given and given.is_dated and given.hash ~= "" and given.hash or nil, read = function(from, count, hear)
			-- Bytes have no things in them, which would need an address.
			return call.call({ is = "object", fields = { from_byte = from, count_bytes = count } }, "", function(part)
				if part.is == "bytes" then return hear(results.done(part.bytes)) end
				if part.is == "done" then return hear(results.failed("The response has no content.")) end
				hear(part)
			end)
		end } --: is(stream, Stream)
		told(results.done(stream))
	end)
	return steps.running
end
--: is_function(Reached.content, { Reached, String, results.Told(Stream) }, { results.Running })

-- What is at an address is given out without being asked for there, and its JSON returned: as if the list that it's in had been read. write: of the kind's Carried.
function Reached:put(way, write)
	--: is(self, Reached); is(way, String); is(write, Function({ carried.Side, String }, { String }))
	local side = self.side
	if not side then return nil end
	carried.begin()
	return write(side, way)
end
--: is_function(Reached.put, { Reached, String, Function({ carried.Side, String }, { String }) }, { Optional(String) })

-- Forgets a thing and what it's a part of, up to what a function gave, so that this function is called again.
local function forget(self, way)
	--: is(self, Reached)
	--: is(way, String)
	-- What came of a change can't be had again, nor what nothing tells from others beside it.
	if way:sub(1, 6) == "calls/" or way:find("/~", 1, true) then return end
	while true do
		local own = kept_for(self, way)
		own.now[way], own.before[way] = nil, nil
		local around, part = way:match("^(.*)/([^/]*)$")
		if not around or not part then return end
		local given = look(self, around)
		if given and given.entry.calls[part:match("^[%w_]*") or ""] then return end
		way = around
	end
end
--: is_function(forget, { Reached, String }, {})

function Reached:find(at, told)
	--: is(at, String)
	--: is(told, results.Told(carried.Entry))
	local steps = results.steps()
	forget(self, at:match("^[^#]*") or "")
	go(self, at, steps, told)
	return steps.running
end
--: is_function(Reached.find, { Reached, String, results.Told(carried.Entry) }, { results.Running })

function Reached:call(at, name, given, hear)
	local change_key = self.change_key
	return ask(self, at, name, given, change_key and "calls/" .. change_key(), hear)
end
--: is_function(Reached.call, { Reached, String, String, Optional(Json), Function({ carried.Told }, {}) }, { results.Running })

function Reached:change(key, at, name, given, hear)
	--: is(key, String)
	--: is(hear, Function({ Answer }, {}))
	return ask(self, at, name, given, self.change_key and "calls/" .. key or nil, function(told) hear(answer(told, false)) end)
end
--: is_function(Reached.change, { Reached, String, String, String, Optional(Json), Function({ Answer }, {}) }, { results.Running })

function Reached:close()
	local all = self.writing
	self.writing = {}
	for _, given in pairs(all) do
		local call = given.entry.calls.give_up
		if call then call.call(nil, "", function() end) end
	end
end

function Reached:follow(at, name, hear)
	--: is(at, String)
	--: is(name, String)
	--: is(hear, Function({ carried.Followed }, {}))
	local steps = results.steps()
	go(self, at, steps, function(found)
		if found.is == "stopped" then return end
		if found.is ~= "done" then return hear({ is = "interrupted", why = found.why }) end
		local call = found.value.calls[name]
		local follow = call and call.follow
		if not follow then return hear({ is = "interrupted", why = "Live updates aren't supported for this." }) end
		steps.now(follow(ways.way_of(found.value.at, name, nil), hear))
	end)
	return steps.running
end
--: is_function(Reached.follow, { Reached, String, String, Function({ carried.Followed }, {}) }, { results.Running })

function Reached:way_of(at, name, given) return ways.way_of(at, name, given) end
--: is_function(Reached.way_of, { Reached, String, String, Optional(Json) }, { String })

function Reached:way_beside(at, key)
	--: is(at, String)
	--: is(key, String)
	return ways.beside(at, key)
end
--: is_function(Reached.way_beside, { Reached, String, String }, { String })

M.Reached = Reached

return M
