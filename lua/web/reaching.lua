-- What a device reaches of what it was given, at addresses that are the way there: "home/list/Pictures/list/sea.jpg/file" is what `list` of `home` gives, in it the
-- one that has the key "Pictures", and so on. docs/interfaces.md, "From elsewhere", has the reasons. Only what reads can be asked for yet.
--
--   reaching.new({ begins, log(message) }) -> Reached, for one device; begins: by name, what writes it: function(side) folder_carried.Folder(side).write(home, "home") end
--   reached:get(at, name, query, hear) -> a Running. at: an address; name: of the function that is called, or "": the thing itself. query: "with=", what it takes as
--     JSON, if it takes something. All else in it only makes the address another one for a browser
--   Answer: status, type and body as HTTP has them; holds: what is in it, by what results.Content and Password mark; again_in_seconds: only for a 503
--
-- A thing that was given out is kept for a while. If it's no longer there, the way is gone again from where something is, by calling what reads. An address ends in "#" and a
-- hash of what the thing was told with, so that what was done for one doesn't reach another that is at its place now.
local carried = require("web.carried")
local hash = require("web.hash")
local http = require("web.http")
local json = require("web.json")
local results = require("results")

local M = {}

-- After so many things, those that weren't used since the last time this many came are forgotten.
local MOST = 20000
-- Of the hash (hex digits).
local DIGITS = 12

--: local Json = json.Json
--: Beginnings = Map(String, Function({ carried.Side }, { String }))
--: Answer = { status = Number, type = String, body = String, holds = carried.Holds, again_in_seconds = Optional(Number) }
--: Options = { begins = Beginnings, log = Function({ String }, {}) }
--: Given = { entry = carried.Entry, hash = String }

local Reached = {}
Reached.__index = Reached

-- A part of a way: a key, or what a function was given. Without what separates parts, and without bytes that JSON can't have.
local function escaped(text)
	--: is(text, String)
	local pattern = json.is_utf8(text) and "[%z\1-\31/#%%+~]" or "[%z\1-\31/#%%+~\128-\255]"
	local parts, from = {}, 1
	--: is(parts, List(String))
	while true do
		local at = text:find(pattern, from)
		if not at then break end
		parts[#parts + 1] = text:sub(from, at - 1) .. ("%%%02X"):format(text:byte(at) or 0)
		from = at + 1
	end
	return table.concat(parts) .. text:sub(from)
end
--: is_function(escaped, { String }, { String })

local function look(self, way)
	--: is(self, Reached)
	--: is(way, String)
	local given = self.now[way]
	if given then return given end
	given = self.before[way]
	if given then self.now[way] = given end
	return given
end
--: is_function(look, { Reached, String }, { Optional(Given) })

function M.new(o)
	--: is(o, Options)
	local now, before = {}, {}
	--: is(now, Map(String, Given))
	--: is(before, Map(String, Given))
	local self = setmetatable({ begins = o.begins, log = o.log, now = now, before = before, count = 0, kept = 0, side = nil }, Reached)
	--: is(self.side, Optional(carried.Side))
	self.side = {
		add = function(way, values, calls)
			local mark, can = "", {}
			--: is(can, List(String))
			if values ~= "" then mark = hash.hex(hash.sha256(values)):sub(1, DIGITS)
			elseif way:find("/~%d+$") then
				-- Nothing tells it from another one at the same place.
				self.count = self.count + 1
				mark = ("n%d"):format(self.count)
			end
			for name, one in pairs(calls) do if one.does == "reads" then can[#can + 1] = json.any_text(name) end end
			table.sort(can)
			local at = mark == "" and way or way .. "#" .. mark
			local text = "{" .. carried.join({ carried.field("at", json.any_text(at)), '"can":[' .. table.concat(can, ",") .. "]", values }) .. "}"
			local entry = { at = at, text = text, calls = calls, holds = carried.holds() } --: is(entry, carried.Entry)
			self.now[way] = { entry = entry, hash = mark }
			self.kept = self.kept + 1
			if self.kept >= MOST then self.before, self.now, self.kept = self.now, {}, 0 end
			return entry
		end,
		find = function(at)
			local way, mark = at:match("^([^#]*)#?(.*)$")
			local given = way and look(self, way)
			return given and given.hash == mark and given.entry or nil
		end,
		step = function(way, key, number)
			if key then return (way:gsub("%++$", "")) .. "/" .. escaped(key) end
			return way .. ("/~%d"):format(number)
		end,
		ask = function() error("only a page asks", 0) end,
	}
	return self
end

local GONE = "It isn't there any more."

-- Makes sure that what is at an address is there, and tells its entry.
local function go(self, at, steps, told)
	--: is(self, Reached)
	--: is(at, String)
	--: is(steps, results.Steps)
	--: is(told, results.Told(carried.Entry))
	local way, mark = at:match("^([^#]*)#?(.*)$")
	if not way then return told(results.failed(GONE)) end
	-- How many parts of what a function gives were asked for on this way.
	local parts = {}
	--: is(parts, Map(String, Number))
	local function on()
		if steps.is_stopped() then return told({ is = "stopped" }) end
		local given = look(self, way)
		if given then
			if mark ~= "" and given.hash ~= mark then return told(results.failed("It was changed since.")) end
			return told(results.done(given.entry))
		end
		if way:find("/~", 1, true) then return told(results.failed("The computer doesn't have this any more. Look again.")) end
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
		local call, with = near.entry.calls[part:match("^[%w_]*") or ""], http.decoded(part:match("=(.*)$") or "")
		if count > 0 then
			local more = look(self, step .. ("+"):rep(count))
			call, with = more and more.entry.calls.list_more or nil, ""
		end
		if not call or call.does ~= "reads" then return told(results.failed(GONE)) end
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

local function answer(told)
	--: is(told, carried.Told)
	if told.is == "bytes" then return { status = 200, type = "application/octet-stream", body = told.bytes, holds = told.holds } end
	if told.is == "done" then return { status = 200, type = "application/json", body = '{"is":"done","value":' .. told.value .. "}", holds = told.holds } end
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
	return { status = STATUS[told.is] or 500, type = "application/json", body = '{"is":' .. json.text(told.is) .. why .. again .. "}", holds = "content", again_in_seconds = seconds }
end
--: is_function(answer, { carried.Told }, { Answer })

function Reached:get(at, name, query, hear)
	--: is(at, String)
	--: is(name, String)
	--: is(query, String)
	--: is(hear, Function({ Answer }, {}))
	local steps = results.steps()
	local function tell(told)
		--: is(told, carried.Told)
		hear(answer(told))
	end
	local text = ("&" .. query):match("&with=([^&]*)")
	local with, wrong = nil, nil
	--: is(with, Optional(Json))
	if text then with, wrong = json.read_any(http.decoded(text)) end
	if wrong then
		tell(results.failed("This isn't something that can be asked for."))
		return steps.running
	end
	local needed = {}
	--: is(needed, List(String))
	if with ~= nil then addresses(with, needed) end
	local function next_one(i)
		--: is(i, Number)
		go(self, needed[i] or at, steps, function(found)
			if found.is ~= "done" then return tell(found) end
			if needed[i] then return next_one(i + 1) end
			local entry = found.value
			if name == "" then return tell({ is = "done", value = entry.text, holds = entry.holds }) end
			local call = entry.calls[name]
			if not call then return tell(results.failed("It can't do this.")) end
			if call.does ~= "reads" then return tell(results.failed("This can't be done from another device yet.")) end
			local way = (entry.at:match("^[^#]*") or "") .. (name == "list_more" and "" or "/" .. name .. (text and "=" .. escaped(http.decoded(text)) or ""))
			local ok, why = attempt(function()
				steps.now(call.call(with, way, tell))
				return true
			end)
			if not ok then
				self.log("something asked for by a page failed: " .. (why or "no reason given"))
				tell(results.failed("This isn't something that can be asked for."))
			end
		end)
	end
	next_one(1)
	return steps.running
end
--: is_function(Reached.get, { Reached, String, String, String, Function({ Answer }, {}) }, { results.Running })

M.Reached = Reached

return M
