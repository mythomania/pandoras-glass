-- sound.output against a server of its own, which speaks as much of the protocol as sound.pulse needs and checks what it
-- gets, on a clock that only the tests move; and against PulseAudio and PipeWire, where these are, in a sandbox that has
-- no devices: tests/sound/servers. Nothing here reaches the user's server or makes a sound.
local output = require("sound.output")
local support = ...
local eq, memory = support.eq, support.memory

local log = {}
local sockets, _, pair = support.connections(function(message) log[#log + 1] = message end)
-- To wait with. Without its other end it would be closed.
local idle, other_end = pair()

local function pump()
	assert(other_end.fd)
	repeat until not idle:recv(16, 0).served
end

local function be(v) return string.char(math.floor(v / 2 ^ 24) % 256, math.floor(v / 65536) % 256, math.floor(v / 256) % 256, v % 256) end
local function number(v) return "L" .. be(v) end
local function long(tag, v) return tag .. be(math.floor(v / 2 ^ 32)) .. be(v % 2 ^ 32) end
local function word(s, i)
	local a, b, c, d = s:byte(i, i + 3)
	return ((a * 256 + b) * 256 + c) * 256 + d
end
local CONTROL = 0xffffffff
local function framed(message) return be(#message) .. be(CONTROL) .. ("\0"):rep(12) .. message end

local Server = {}
Server.__index = Server

function Server:say(command, arguments) self.socket:send(framed(number(command) .. number(CONTROL) .. arguments)) end
function Server:reply(tag, arguments) self.socket:send(framed(number(2) .. number(tag) .. (arguments or ""))) end
function Server:refuse(tag, code) self.socket:send(framed(number(0) .. number(tag) .. number(code))) end
function Server:wants(stream, bytes) self:say(61, number(stream.id) .. number(bytes)) end

-- What the answer to a new stream has after the size that is wanted.
function Server:rest(channels)
	return number(0):rep(4) .. "a\5" .. string.char(channels) .. be(1000) .. "m" .. string.char(channels) .. ("\1"):rep(channels)
		.. number(3) .. "t" .. self.speaker .. "\0" .. "0" .. long("U", 0)
end

function Server:handle(command, tag, rest)
	self.asked[#self.asked + 1] = command
	if self.mute[command] then
		self.unanswered[command] = tag
	elseif self.refuses[command] then
		self:refuse(tag, self.refuses[command])
	elseif command == 8 then
		eq(#rest, 5 + 5 + 256)
		self.key = rest:sub(11)
		self:reply(tag, number(self.version))
	elseif command == 20 then
		self:reply(tag)
	elseif command == 9 then
		assert(rest:find("tapplication.name\0L\0\0\0\5x\0\0\0\5Test\0", 1, true))
		self:reply(tag)
	elseif command == 3 then
		local channels = rest:byte(3)
		local stream = { id = self.next_id, format = rest:byte(2), channels = channels, rate = word(rest, 4), data = "" }
		-- After the places, any speaker (number, no name), and how much the server keeps at most.
		stream.length = word(rest, 8 + 2 + channels + 5 + 1 + 5 + 1 + 1)
		self.next_id = self.next_id + 1
		-- Streams of one group have to begin together, and PulseAudio refuses a second one that doesn't.
		local group = word(rest, 8 + 2 + channels + 5 + 1 + 5 + 1 + 3 * 5 + 1)
		assert(not self.groups[group], "a second stream of a group")
		self.groups[group] = true
		self.streams[stream.id], self.created[#self.created + 1] = stream, stream
		self:reply(tag, number(stream.id) .. number(1000 + stream.id) .. number(stream.length) .. self:rest(channels))
	elseif command == 4 or command == 12 or command == 14 then
		local id = word(rest, 2)
		local stream = self.streams[id]
		if not stream then return self:refuse(tag, 5) end
		if command == 4 then
			self.streams[id] = nil
			self:reply(tag)
		elseif command == 12 then
			stream.drain = tag
		else
			self:reply(tag, long("U", self.delay * 1000) .. long("U", 0) .. (self.is_playing and "1" or "0") .. "T" .. be(0) .. be(0)
				.. "T" .. be(0) .. be(0) .. long("r", #stream.data) .. long("r", (stream.taken or 0) * 4 * stream.channels) .. long("U", 0) .. long("U", 0))
		end
	else
		error("the server doesn't know command " .. command)
	end
end

function Server:read()
	local got, why = self.socket:recv(65536, 0)
	if not got then
		self.ended = why
		return sockets.watch(self.socket.fd, nil)
	end
	self.input = self.input .. got.data
	while #self.input >= 20 do
		local size, channel = word(self.input, 1), word(self.input, 5)
		if #self.input < 20 + size then break end
		local message = self.input:sub(21, 20 + size)
		self.input = self.input:sub(21 + size)
		if channel == CONTROL then
			self:handle(word(message, 2), word(message, 7), message:sub(11))
		elseif self.streams[channel] then
			local stream = self.streams[channel]
			eq(size % (4 * stream.channels), 0)
			stream.data = stream.data .. message
		end
	end
end

-- A server that takes one connection; given: what is different about it.
local function server(given)
	local self = setmetatable({ input = "", streams = {}, groups = {}, created = {}, asked = {}, mute = {}, unanswered = {}, refuses = {}, next_id = 7,
		version = 35 + 2 ^ 31, delay = 0, is_playing = true, speaker = "one" }, Server)
	for k, v in pairs(given or {}) do self[k] = v end
	function self.connect()
		if self.is_away then return nil, "nobody is there" end
		local theirs, ours = pair()
		self.socket, self.input = theirs, ""
		if not self.is_deaf then sockets.watch(theirs.fd, function() self:read() end) end
		return ours
	end
	return self
end

-- The program's side: { out (an output), log, later(ms): lets time go by }.
local function program(one, key)
	local self = { log = {}, now = 1000 }
	local wakes = {}
	self.out = output.output({ connect = function() return one.connect() end, key = function() return key end, watch = sockets.watch,
		wake = function(handler, time) wakes[handler] = time end, now_ms = function() return self.now end, memory = memory,
		log = function(message) self.log[#self.log + 1] = message end, name = "Test", id = "org.example.Test" })
	function self.later(ms)
		pump()
		local stop = self.now + ms
		while self.now < stop do
			self.now = math.min(self.now + 10, stop)
			for handler, time in pairs(wakes) do
				if time <= self.now then
					wakes[handler] = nil
					handler()
				end
			end
			pump()
		end
	end
	return self
end

local function samples(list)
	local out = memory.Floats(#list)
	for i, v in ipairs(list) do out:set(i - 1, v) end
	return out
end
-- What the server got of a stream.
local function got(stream)
	local floats = memory.Floats(#stream.data / 4)
	floats:bytes():put(0, stream.data)
	local list = {}
	for i = 0, floats:size() - 1 do list[i + 1] = floats:get(i) end
	return list
end
-- A sound without an end, or of count samples, of one channel, in which each sample says its number.
local function counting(count)
	return { rate = 1000, channels = 1, count = count, read = function(from, n)
		local out = memory.Floats(n)
		for i = 0, n - 1 do out:set(i, (from + i) / 65536) end
		return out
	end }
end
local function has(text, part)
	if not (text or ""):find(part, 1, true) then error(("%q isn't in %q"):format(part, tostring(text)), 2) end
end

local T = {}

function T.several_sounds_each_with_its_volume()
	local s = server()
	local p = program(s, ("k"):rep(256))
	local one = p.out:play(output.ready(samples({ 0.5, -0.5, 2, 0 / 0 }), 44100, 2))
	local two = p.out:play(output.ready(samples({ 0.5, -0.5, -2 }), 48000, 1), { volume = 0.5, from = 1 })
	p.later(0)
	eq(s.key, ("k"):rep(256))
	local a, b = s.created[1], s.created[2]
	-- Which is first isn't said.
	if a.channels == 1 then a, b = b, a end
	eq(a.format, 5) eq(a.rate, 44100) eq(a.channels, 2) eq(b.rate, 48000) eq(b.channels, 1)
	eq(table.concat(got(a), " "), "0.5 -0.5 1 0") eq(table.concat(got(b), " "), "-0.25 -0.5")
	eq(one.is_over, false)
	s:reply(a.drain)
	p.later(0)
	eq(one.is_over, true) eq(one:heard(), 2) eq(s.streams[a.id], nil) eq(two.is_over, false)
	two:stop()
	p.later(0)
	eq(two.is_over, true) eq(next(s.streams), nil) eq(#p.log, 0)
end

function T.no_more_than_the_server_asks_for()
	local s = server()
	local p = program(s)
	local one = p.out:play(counting(2000))
	p.later(0)
	local stream = s.created[1]
	eq(stream.length, 200 * 4) eq(#stream.data, 200 * 4)
	s:wants(stream, 100 * 4)
	p.later(500)
	eq(#stream.data, 300 * 4)
	one:set_volume(0)
	-- More than there can be.
	s:wants(stream, 2 ^ 32 - 1)
	p.later(0)
	eq(#stream.data, 1300 * 4) eq(got(stream)[300], 299 / 65536) eq(got(stream)[301], 0) eq(stream.drain, nil)
	s:wants(stream, 2 ^ 32 - 1)
	p.later(0)
	eq(#stream.data, 2000 * 4) assert(stream.drain)
	-- What nobody plays any more is asked for, and what never was.
	s:wants({ id = 99 }, 4)
	one:stop()
	s:wants(stream, 4)
	p.later(0)
	eq(#p.log, 0)
end

function T.stopped_before_the_server_answered()
	local s = server({ mute = { [3] = true } })
	local p = program(s)
	local one = p.out:play(counting(2000))
	p.later(0)
	one:stop()
	s.streams[5] = { id = 5, channels = 1, data = "" }
	s:reply(s.unanswered[3], number(5) .. number(1) .. number(800) .. s:rest(1))
	p.later(0)
	eq(s.streams[5], nil)
	-- And while no server has let it in.
	s = server({ mute = { [8] = true } })
	p = program(s)
	p.out:play(counting(2000)):stop()
	p.later(0)
	s.mute = {}
	s:reply(s.unanswered[8], number(35))
	p.later(0)
	eq(#s.created, 0)
end

-- As PipeWire does while nothing decides which speaker a stream goes to.
function T.a_stream_that_isnt_answered()
	local s = server({ mute = { [3] = true } })
	local p = program(s)
	local one = p.out:play(counting(5000))
	p.later(900)
	eq(one.problem, nil) eq(one:heard(), 0)
	p.later(300)
	has(one.problem, "hasn't begun") eq(p.out.problem, nil)
	assert(one:heard() > 0)
	-- The next one, as after a pause, doesn't wait again.
	local waiting = s.unanswered[3]
	local next_one = p.out:play(counting(5000))
	p.later(100)
	assert(next_one:heard() >= 90, next_one:heard())
	next_one:stop()
	s.streams[5] = { id = 5, channels = 1, data = "" }
	s:reply(waiting, number(5) .. number(1) .. number(800) .. s:rest(1))
	p.later(0)
	eq(one.problem, nil) eq(#s.streams[5].data, 800)
	-- Now it's waited for again.
	eq(p.out:play(counting(5000)):heard(), 0)
	p.later(100)
	eq(p.out:play(counting(5000)):heard(), 0)
end

-- PulseAudio refuses it, or invents a speaker, which has two seconds of silence first; PipeWire invents one too.
function T.a_server_without_a_speaker()
	local s = server({ refuses = { [3] = 5 } })
	local p = program(s)
	local one = p.out:play(counting(5000))
	p.later(0)
	has(one.problem, "there is no such thing")
	p.later(50)
	assert(one:heard() >= 45, one:heard())

	s = server({ speaker = "auto_null", delay = 2000 })
	p = program(s)
	one = p.out:play(counting(5000))
	p.later(0)
	local ends = p.out:play(counting(400))
	p.later(0)
	one:heard()
	p.later(500)
	eq(one:heard(), 500) eq(one.problem, "there's no speaker") eq(p.out.problem, nil)
	eq(ends.is_over, true)
	eq(s.created[1].data, "")
	-- A speaker is there: it's heard from here.
	s.speaker, s.delay = "one", 0
	s:say(78, number(s.created[1].id) .. number(3) .. "tone\0" .. "0")
	p.later(0)
	eq(#s.created, 3) eq(s.streams[s.created[1].id], nil)
	eq(math.floor(got(s.created[3])[1] * 65536 + 0.5), 500)
	eq(one.problem, nil)
	-- It's gone again, and time goes on.
	s.created[3].taken = 100
	p.later(100)
	one:heard()
	p.later(0)
	local at = one:heard()
	s:say(78, number(s.created[3].id) .. number(4) .. "tauto_null\0" .. "0")
	p.later(0)
	p.later(300)
	assert(math.abs(one:heard() - at - 300) < 1, one:heard() - at)
	eq(one.problem, "there's no speaker") eq(#s.created, 3)
end

function T.a_sound_that_isnt_ready_or_cant_be_read()
	local s = server()
	local p = program(s)
	local is_ready, asked = false, {}
	local sound = counting(3000)
	local read = sound.read
	function sound.read(from, count)
		asked[#asked + 1] = from
		if is_ready then return read(from, count) end
	end
	p.out:play(sound)
	p.later(100)
	assert(#asked > 5) eq(#s.created[1].data, 0)
	is_ready = true
	p.later(20)
	eq(#s.created[1].data, 800)
	function sound.read() error("the file is broken") end
	s:wants(s.created[1], 400)
	p.later(20)
	has(p.log[1], "the file is broken") eq(s.streams[s.created[1].id], nil)
	-- Too few samples.
	local short = p.out:play({ rate = 1000, channels = 2, count = 10, read = function() return memory.Floats(3) end })
	p.later(0)
	eq(short.is_over, true) assert(short.problem)
end

-- stream.taken: what the server has taken, in samples.
function T.the_place_that_is_heard()
	local s = server({ delay = 50 })
	local p = program(s)
	local one = p.out:play(counting())
	p.later(0)
	local stream = s.created[1]
	eq(one:heard(), 0)
	-- From now on the server has taken 40 samples more every 40 ms.
	stream.taken = 40
	s:say(86, number(stream.id))
	p.later(0)
	local last, start = 0, p.now
	for _ = 1, 300 do
		p.later(10)
		stream.taken = 40 + 40 * math.floor((p.now - start) / 40)
		if stream.taken + 200 > #stream.data / 4 then s:wants(stream, 160) end
		local at = one:heard()
		if at < last then error("it went back") end
		-- 50 ms are on their way, and the server counts 40 at once before they were heard.
		local real = math.max(0, p.now - start - 50)
		if p.now - start > 1000 then assert(math.abs(at - real) < 20, at .. " instead of " .. real) end
		last = at
	end
	-- It got stuck, and says so.
	s.is_playing = false
	p.later(200)
	one:heard()
	p.later(0)
	local stuck = one:heard()
	p.later(1000)
	eq(one:heard(), stuck)
	-- It goes on elsewhere.
	s.is_playing, stream.taken = true, stream.taken - 500

	p.later(110)
	one:heard()
	p.later(0)
	assert(math.abs(one:heard() - (stream.taken - 50)) <= 100)
	-- Impossible places are the first and the last that it can be.
	for _, taken in ipairs({ -2 ^ 40, 2 ^ 52, -2 ^ 63 }) do
		s.is_playing, stream.taken = false, taken / 4
		p.later(110)
		one:heard()
		p.later(0)
		local at = one:heard()
		assert(at >= 0 and at <= #stream.data / 4, at)
	end
end

function T.without_a_server_time_goes_on()
	local s = server({ is_away = true })
	local p = program(s)
	local one = p.out:play(counting(3000))
	eq(p.out.problem, "nobody is there") eq(one:heard(), 0)
	-- At once, as there's nobody to wait for; and so does another one, although the server was just looked for.
	p.later(20)
	eq(one:heard(), 20)
	local other = p.out:play(counting(500))
	p.later(480)
	eq(other:heard(), 480)
	p.later(500)
	eq(other.is_over, true)
	eq(one:heard(), 1000)
	eq(one.is_over, false) eq(#p.log, 1)
	-- There's one now, and it is heard from where it is by then.
	s.is_away = nil
	p.later(1000)
	local first = math.floor(got(s.created[1])[1] * 65536 + 0.5)
	assert(first > 1000 and first <= 2100, first) eq(p.out.problem, nil)
	-- It goes away.
	s.is_away = true
	s.socket:close()
	p.later(0)
	eq(p.out.problem, "the sound server went away") eq(one.is_over, false)
	p.later(4000)
	eq(one.is_over, true) eq(one:heard(), 3000)
	eq(p.log[2], "no sound: the sound server went away") eq(p.log[3], "no sound: nobody is there") eq(#p.log, 3)
end

function T.the_server_begins_anew()
	local s = server()
	local p = program(s)
	local one, stopped = p.out:play(counting()), p.out:play(counting())
	p.later(0)
	for at = 0, 1400, 100 do
		for _, stream in ipairs(s.created) do
			stream.taken = at
			s:wants(stream, 400)
			s:say(86, number(stream.id))
		end
		p.later(100)
	end
	stopped:stop()
	s.socket:close()
	s.created = {}
	p.later(200)
	eq(#s.created, 1)
	local first = math.floor(got(s.created[1])[1] * 65536 + 0.5)
	assert(first >= 1400 and first <= 1700, first)
	eq(one.is_over, false) eq(p.out.problem, nil)
	-- Closing ends all.
	p.out:close()
	pump()
	eq(one.is_over, true) eq(s.ended, "closed")
end

function T.refused()
	local s = server({ refuses = { [8] = 1 } })
	local p = program(s)
	p.out:play(counting(100))
	p.later(0)
	has(p.out.problem, "access denied")
	s = server({ version = 16 })
	p = program(s)
	p.out:play(counting(100))
	p.later(0)
	has(p.out.problem, "too old")
	s = server({ refuses = { [3] = 5 } })
	p = program(s)
	local one = p.out:play(counting(100))
	p.later(0)
	has(one.problem, "there is no such thing") eq(p.out.problem, nil)
	p.later(300)
	eq(one.is_over, true)
	-- The user ends one in the server's list.
	s = server()
	p = program(s)
	one = p.out:play(counting(5000))
	p.later(0)
	s:say(64, number(s.created[1].id))
	p.later(1000)
	has(one.problem, "ended it") eq(one.is_over, false)
	p.later(6000)
	eq(one.is_over, true) eq(#s.created, 1)
end

function T.a_server_that_doesnt_answer()
	local s = server({ is_deaf = true })
	local p = program(s)
	local all = {}
	for i = 1, 2000 do all[i] = p.out:play(counting(500)) end
	p.later(5200)
	has(p.log[1], "doesn't answer")
	for _, one in ipairs(all) do eq(one.is_over, true) end
	-- Also when something new begins all the time.
	s = server({ mute = { [3] = true, [20] = true } })
	p = program(s)
	for _ = 1, 700 do
		p.out:play(counting(100))
		p.later(10)
	end
	has(p.log[1], "doesn't answer")
	-- One that has said nothing for a second isn't waited for again.
	s = server({ is_deaf = true })
	p = program(s)
	local first = p.out:play(counting())
	p.later(500)
	eq(first:heard(), 0)
	p.later(1000)
	local second = p.out:play(counting())
	p.later(100)
	eq(second:heard(), 100)
	-- Only after a while, and with as much on its way as a socket doesn't hold.
	s = server()
	p = program(s)
	local one = p.out:play({ rate = 48000, channels = 8, read = function(_, count) return memory.Floats(count * 8) end })
	p.later(0)
	sockets.watch(s.socket.fd, nil)
	s:wants(s.created[1], 2 ^ 31)
	p.later(10)
	for _ = 1, 100 do
		p.later(10)
		one:heard()
	end
	eq(p.out.problem, nil)
	-- It wakes up, and what waited goes on.
	sockets.watch(s.socket.fd, function() s:read() end)
	p.later(10)
	eq(#s.created[1].data, 48000 * 32 + s.created[1].length)
	sockets.watch(s.socket.fd, nil)
	one:heard()
	p.later(7000)
	has(p.log[1], "doesn't answer")
end

-- What isn't a message ends the connection, and nothing else.
function T.nonsense()
	local function after(bytes, at_once)
		local s = server(at_once and { mute = { [8] = true } } or nil)
		local p = program(s)
		local one = p.out:play(counting())
		p.later(0)
		s.is_away = true
		s.socket:send(bytes)
		p.later(0)
		p.later(1200)
		assert(one:heard() > 0) eq(one.is_over, false)
		p.out:close()
		return p.log[1]
	end
	for _, bytes in ipairs({
		be(20) .. be(7) .. ("\0"):rep(32), -- samples, though nothing is recorded
		be(2 ^ 31) .. be(CONTROL) .. ("\0"):rep(12), -- too long
		framed(""), framed("L"), framed("L\0\0\0"), framed("x\0\0\0\2ab"), framed(number(61)),
		framed(number(61) .. number(1)), framed(number(61) .. number(1) .. "t7\0"), framed(number(61) .. number(1) .. number(7)),
		framed(number(2) .. number(999)), framed(number(0) .. number(999) .. number(1)), -- answers to nothing
	}) do
		has(after(bytes), "nonsense")
	end
	-- Commands that this side doesn't know mean nothing.
	eq(after(framed(number(77) .. number(1) .. "?")), nil)
	has(after(framed(number(2) .. number(1)), true), "nonsense")
	has(after("HTTP/1.1 400 Bad Request\r\n\r\n", true), "nonsense")
	-- Right messages with bytes changed.
	local seed = support.setting("SEED", 1)
	local function random(n)
		seed = (seed * 16807) % 2147483647
		return seed % n
	end
	for _ = 1, 300 do
		local s = server()
		local p = program(s)
		local one = p.out:play(counting())
		p.later(0)
		local id = number(s.created[1].id)
		local all = framed(number(61) .. number(1) .. id .. number(400)) .. framed(number(86) .. number(1) .. id)
			.. framed(number(2) .. number(4) .. long("U", 9000) .. long("U", 0) .. "1" .. "T" .. be(0) .. be(0) .. "T" .. be(0) .. be(0)
				.. long("r", 800) .. long("r", 400))
		for _ = 1, 1 + random(3) do
			local at = 1 + random(#all)
			all = all:sub(1, at - 1) .. string.char(random(256)) .. all:sub(at + 1)
		end
		s.is_away = true
		s.socket:send(all:sub(1, #all - random(2) * random(#all)))
		for _ = 1, 5 do
			p.later(50)
			local at = one:heard()
			assert(at >= 0 and at < 2 ^ 31, at)
		end
		eq(#s.created[1].data <= 1200 * 4, true)
		p.out:close()
		s.socket:close()
	end
	eq(#log, 0)
end

function T.what_a_program_cant_ask_for()
	local p = program(server())
	local function refused(part, sound, options)
		local ok, why = pcall(function() p.out:play(sound, options) end)
		eq(ok, false)
		has(why, part)
	end
	local sound = counting(10)
	refused("volume", sound, { volume = 1.1 })
	refused("volume", sound, { volume = 0 / 0 })
	refused("begin", sound, { from = -1 })
	refused("channels", { rate = 48000, channels = 3, read = sound.read })
	refused("samples a second", { rate = 0, channels = 1, read = sound.read })
	eq(next(p.out.playing), nil)
end

-- tests/sound/servers runs this, and sets SOUND_SERVER to the socket of a server that has only a pretended speaker.
function T.on_a_real_server()
	local path = support.program("SOUND_SERVER")
	if not path then support.skip("SOUND_SERVER isn't set. tests/sound/servers does it") end
	local now_ms, told = support.now_ms, {}
	local function wait(ms)
		local stop = now_ms() + ms
		while now_ms() < stop do idle:recv(16, math.max(0, math.ceil(stop - now_ms()))) end
	end
	local out = output.output({ connect = function() return sockets.connect(path, false, true) end,
		key = function() return support.read("/tmp/home/.config/pulse/cookie") end, watch = sockets.watch, wake = sockets.wake,
		now_ms = now_ms, memory = memory, log = function(message) told[#told + 1] = message end, name = "Test", id = "org.example.Test" })
	-- Until the server is there and its speaker runs, which a new PulseAudio needs two seconds for.
	local long = out:play({ rate = 44100, channels = 2, read = function(_, count) return memory.Floats(count * 2) end })
	local start = now_ms()
	repeat
		wait(20)
	until long.stream and long.since and long:heard() > 0 or now_ms() - start > 20000
	if not long.stream or not long.since or long:heard() == 0 then
		error(("nothing is heard after 20 s: %s; %s; it %s a stream"):format(long.problem or "the sound has no problem",
			out.problem or "the output has none", long.stream and "has" or "doesn't have"))
	end
	wait(1000)
	told = {}
	-- Pauses such as those of the garbage collector don't make it stop.
	local from, begun = long:heard(), now_ms()
	for i = 1, 100 do
		wait(16)
		if i % 10 == 0 then
			local stop = now_ms() + 35
			while now_ms() < stop do end
		end
		long:heard()
	end
	local ahead = (long:heard() - from) / 44.1 - (now_ms() - begun)
	assert(math.abs(ahead) < 60, "the clock is off by " .. ahead .. " ms")
	-- Others beside it, of several kinds. Each ends when it was heard.
	local all = {}
	for i, channels in ipairs({ 1, 2, 6, 8, 1, 2, 1, 1, 2, 1 }) do
		local rate = i % 2 == 0 and 44100 or 48000
		all[i] = out:play(output.ready(memory.Floats(rate / 10 * channels), rate, channels), { volume = i / 10 })
	end
	begun = now_ms()
	local over = 0
	while over < #all and now_ms() - begun < 5000 do
		wait(5)
		over = 0
		for _, one in ipairs(all) do
			-- On a very busy machine the server takes longer than the second that a sound waits for it.
			assert(not one.problem or one.problem:find("hasn't begun", 1, true) and now_ms() - begun >= 1000, one.problem)
			if one.is_over then over = over + 1 end
		end
		assert(over == 0 or now_ms() - begun >= 90, "over too early")
	end
	eq(over, #all)
	eq(long.is_over, false)
	long:stop()
	wait(100)
	eq(#told, 0)
	eq(out.problem, nil)
	out:close()
end

local function in_a_sandbox(...)
	for _, program in ipairs({ "bwrap", ... }) do
		if not support.program(program:upper(), program) then support.skip("there's no " .. program .. " (" .. program:upper() .. ")") end
	end
	local programs = {}
	for i, program in ipairs({ ... }) do programs[i] = support.program(program:upper(), program) end
	local ok, printed = support.run(60, support.root .. "/tests/sound/servers", (...), unpack(programs))
	if not ok or not printed:find("2 passed", 1, true) then error(printed) end
end

function T.on_pulseaudio() in_a_sandbox("pulseaudio") end
function T.on_pipewire() in_a_sandbox("pipewire", "wireplumber") end

return T
