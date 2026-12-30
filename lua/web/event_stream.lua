-- What the computer says to pages by itself, over one WebSocket for each: what is followed, how far something is, and that a late answer is there. The answer itself comes
-- over HTTP. It knows of no sockets; web.server has those. browser_client.event_stream_client is the other side.
--
--   telling.new({ calls(device), now_ms(), log(message), soon() }) -> Telling; calls(device): its web.calls'. soon(): turn has to be called in the next turn of the program
--   telling:connect(device, wire) -> { alive(), gone() }, or nil: the device reaches nothing. wire: { next() -> the next whole message or nil, send(text), unsent() -> how
--     many bytes haven't left yet, close(code) }; once closed, none of them is called again
--   telling:turn() -> after how many ms it has to be called again, or nil. telling:forget(device), telling:stop()
--
-- A page says, each as JSON:
--   { discriminator = "follow", id, at, name }: from then on it hears { discriminator = "started", id, can_have_missed_events }, { discriminator = "heard", id, value }, { discriminator = "interrupted", id, why }
--   { discriminator = "leave", id }
--   { discriminator = "wait", call }: how far a call is, { discriminator = "progress", call, done, total, unit }, and once { discriminator = "ready", call }: it can be asked for
--   { discriminator = "here" }: what each side answers the other's with, so that both know that the connection isn't broken
local calls_module = require("web.calls")
local carried = require("web.codec")
local json = require("web.json")
local results = require("results")
local values = require("web.argument_validation")

local M = {}

-- After so long without a message a page is asked whether it's there, and after so long without one from it, it isn't (ms).
local HERE_MS, SILENT_MS = 25000, 60000
-- How often it's said how far something is (ms).
local PROGRESS_MS = 250
-- With more waiting to leave (bytes), a page that follows has missed too much, and begins again.
local FULL = 1024 * 1024
local MOST_FOLLOWED = 512
local WRONG, ENDS, BEHIND = 4000, 1001, 4005

--: Wire = { next = Function({}, { Optional(String) }), send = Function({ String }, {}), unsent = Function({}, { Number }), close = Function({ Number }, {}) }
--: Listening = { alive = Method({}, {}), gone = Method({}, {}) }
--: Options = { calls = Function({ String }, { Optional(calls_module.Calls) }), now_ms = Function({}, { Number }), log = Function({ String }, {}), soon = Function({}, {}) }

local Connection = {}
Connection.__index = Connection
local Telling = {}
Telling.__index = Telling

function M.new(o)
	--: is(o, Options)
	--: returns(Telling)
	local all = {}
	--: is(all, List(Connection))
	return setmetatable({ all = all, calls = o.calls, now_ms = o.now_ms, log = o.log, soon = o.soon }, Telling)
end

-- Ends all that was begun for it.
function Connection:gone()
	if self.is_over then return end
	self.is_over = true
	local all = self.telling.all
	for i = #all, 1, -1 do if all[i] == self then table.remove(all, i) end end
	local followed, waited = self.followed, self.waited
	self.followed, self.waited = {}, {}
	for _, running in pairs(followed) do running.cancel() end
	for _, leave in pairs(waited) do leave() end
end

function Connection:alive() self.heard_at = self.telling.now_ms() end
--: extends(Connection, Listening)

local function finish(self, code)
	--: is(self, Connection)
	--: is(code, Number)
	--: returns()
	if self.is_over then return end
	self:gone()
	self.wire.close(code)
end

local function say(self, text)
	--: is(self, Connection)
	--: is(text, String)
	--: returns()
	if self.is_over then return end
	if self.wire.unsent() > FULL then return finish(self, BEHIND) end
	self.said_at = self.telling.now_ms()
	self.wire.send(text)
end

local function follow(self, id, at, name)
	--: is(self, Connection)
	--: is(id, Number)
	--: is(at, String)
	--: is(name, String)
	--: returns()
	local count = 0
	for _ in pairs(self.followed) do count = count + 1 end
	if self.followed[id] or count >= MOST_FOLLOWED then return values.wrong("another one to follow") end
	local begins = ',"id":' .. json.number(id)
	-- Something may be told before there is a Running.
	local running = { cancel = function() end } --: is(running, results.Operation)
	self.followed[id] = running
	local begun = self.calls:follow(at, name, function(heard)
		--: is(heard, carried.EncodedSubscriptionEvent)
		if self.is_over or not self.followed[id] then return end
		if heard.discriminator == "started" then say(self, '{"discriminator":"started"' .. begins .. ',"can_have_missed_events":' .. (heard.can_have_missed_events and "true" or "false") .. "}")
		elseif heard.discriminator == "interrupted" then say(self, '{"discriminator":"interrupted"' .. begins .. ',"why":' .. json.any_text(heard.error_message) .. "}")
		else say(self, '{"discriminator":"heard"' .. begins .. ',"value":' .. heard.value .. "}") end
	end)
	if self.followed[id] == running then self.followed[id] = begun else begun.cancel() end
end

local function wait(self, key)
	--: is(self, Connection)
	--: is(key, String)
	--: returns()
	if self.waited[key] then return end
	local begins, said_at, is_ready = ',"call":' .. json.text(key), -PROGRESS_MS, false
	local waiting = { ready = function()
		is_ready = true
		self.waited[key] = nil
		say(self, '{"discriminator":"ready"' .. begins .. "}")
	end, progress = function(progress)
		--: is(progress, results.Progress)
		local now, total = self.telling.now_ms(), progress.total
		if now - said_at < PROGRESS_MS and progress.completed_count ~= total then return end
		said_at = now
		say(self, '{"discriminator":"progress"' .. begins .. ',"done":' .. json.number(progress.completed_count) .. (total and ',"total":' .. json.number(total) or "") .. ',"unit":' .. json.text(progress.unit) .. "}")
	end } --: is(waiting, calls_module.Waiting)
	local leave = self.calls:wait(key, waiting)
	if not is_ready then self.waited[key] = leave end
end

local function deal(self, message)
	--: is(self, Connection)
	--: is(message, String)
	--: returns()
	local said, why = json.read(message)
	if why then error(why, 0) end
	local f = values.fields(said)
	local is = values.text(f.discriminator)
	if is == "follow" then return follow(self, values.number(f.id), values.text(f.at), values.text(f.name)) end
	if is == "wait" then return wait(self, values.text(f.call)) end
	if is == "leave" then
		local id = values.number(f.id)
		local running = self.followed[id]
		self.followed[id] = nil
		if running then running.cancel() end
	elseif is ~= "here" then values.wrong("something that a page says") end
end

function Telling:connect(device, wire)
	--: is(device, String)
	--: is(wire, Wire)
	--: returns(Optional(Listening))
	local calls = self.calls(device)
	if not calls then return nil end
	local now, followed, waited = self.now_ms(), {}, {}
	--: is(followed, Map(Number, results.Operation))
	--: is(waited, Map(String, Function({}, {})))
	local one = setmetatable({ telling = self, device = device, wire = wire, calls = calls, followed = followed, waited = waited, heard_at = now, said_at = now, is_over = false }, Connection)
	self.all[#self.all + 1] = one
	return one
end

local function all_of(self)
	--: is(self, Telling)
	--: returns(List(Connection))
	local all = {}
	--: is(all, List(Connection))
	for i, one in ipairs(self.all) do all[i] = one end
	return all
end

function Telling:turn()
	--: returns(Optional(Number))
	local now, next_time, more = self.now_ms(), nil, false
	--: is(next_time, Optional(Number))
	for _, one in ipairs(all_of(self)) do
		one.calls:used()
		local message = not one.is_over and one.wire.next() or nil
		if message then
			more, one.heard_at = true, now
			local ok, why = pcall(function()
				deal(one, message)
			end)
			if not ok then
				self.log("a page sent an unknown message: " .. why)
				finish(one, WRONG)
			end
		end
		if now - one.heard_at >= SILENT_MS then finish(one, ENDS) end
		if now - one.said_at >= HERE_MS then say(one, '{"discriminator":"here"}') end
		if not one.is_over then
			local at = math.min(one.heard_at + SILENT_MS, one.said_at + HERE_MS)
			next_time = next_time and math.min(next_time, at) or at
		end
	end
	return more and 0 or next_time and math.max(0, next_time - now)
end

function Telling:forget(device)
	--: is(device, String)
	--: returns()
	for _, one in ipairs(all_of(self)) do if one.device == device then finish(one, ENDS) end end
end

function Telling:stop() for _, one in ipairs(all_of(self)) do finish(one, ENDS) end end

M.Telling = Telling

return M
