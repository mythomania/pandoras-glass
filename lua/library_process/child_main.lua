-- The inside of a process that has a library for a program: does what the program asks, and passes on what the library says by itself.
-- library_process.libraries is the other side. Only names are checked in this file, as it handles what the library gives; nothing but child_start.lua may load it.
--
--   inside({ ffi, read, fd, open }): returns when the program is gone. fd: the socket. open(settings, tools) -> a library, as library_process/gir.lua describes it
local values = require("library_process.protocol")

-- For how long the library waits for an answer that only the program can give (ms). Then it goes on with nothing, which most libraries take for "no".
local ANSWER_MS = 5000

return function(outside)
	local ffi, fd = outside.ffi, outside.fd
	ffi.cdef([[
	ssize_t apart_read(int, void *, size_t) __asm__("read"); ssize_t apart_send(int, const void *, size_t, int) __asm__("send");
	typedef struct { int fd; short events; short revents; } ApartWait; int apart_wait(ApartWait *, unsigned long, int) __asm__("poll");
	]])
	local C = ffi.C
	local EINTR, NO_SIGNAL = 4, 0x4000
	local room = ffi.new("char[65536]")
	local read, heard, is_gone = values.reader(), {}, false

	local function say(word, id, name, list)
		local text = values.write({ word = word, id = id, name = name or "", values = list or {} })
		local bytes, sent = ffi.cast("const char *", text), 0
		while sent < #text do
			local n = tonumber(C.apart_send(fd, bytes + sent, #text - sent, NO_SIGNAL))
			if n < 0 and ffi.errno() ~= EINTR then
				is_gone = true
				return
			end
			sent = sent + math.max(n, 0)
		end
	end

	-- Reads what is there, and waits for it up to ms.
	local function hear(ms)
		local poll = ffi.new("ApartWait[1]", { { fd = fd, events = 1 } })
		if C.apart_wait(poll, 1, ms) <= 0 then return false end
		local n = tonumber(C.apart_read(fd, room, 65536))
		if n < 0 and ffi.errno() == EINTR then return true end
		local messages = n > 0 and read(ffi.string(room, n))
		if not messages then
			is_gone = true
			return true
		end
		for _, message in ipairs(messages) do heard[#heard + 1] = message end
		return true
	end

	local function plain(list)
		local out = {}
		for index = 1, #list do out[index] = list[index] == nil and values.NONE or list[index] end
		return out
	end

	local asked = 0
	local function now_ms() return outside.time() * 1000 end
	local library
	-- Asks a function of the program. An answer comes between other messages, which wait until the library is back.
	-- wait_ms: instead of ANSWER_MS
	local function ask(hearer, list, wants_answer, wait_ms)
		if not wants_answer then return say("heard", 0, tostring(hearer), plain(list)) end
		asked = asked + 1
		local id = asked
		say("heard", id, tostring(hearer), plain(list))
		local give_up = now_ms() + (wait_ms or ANSWER_MS)
		while not is_gone and now_ms() < give_up do
			for index, message in ipairs(heard) do
				if message.word == "answer" and message.id == id then
					table.remove(heard, index)
					return message.values
				end
			end
			hear(#heard == 0 and wait_ms == math.huge and -1 or 200)
		end
		return nil
	end

	local function problem_of(why)
		if type(why) == "table" then return why.kind, { why.text or "", why.domain or "", why.code or 0 } end
		-- A mistake of ours, or one of the library's that Lua noticed.
		return "broken", { (tostring(why):gsub("^%S*%.lua:%d+: ", "")), "", 0 }
	end

	while not library do
		if is_gone then return end
		hear(-1)
		local settings = table.remove(heard, 1)
		if settings then
			local ok, why = pcall(function() library = outside.open(settings, { ask = ask, log = function(text) say("log", 0, text) end }) end)
			if not ok then
				local kind, list = problem_of(why)
				return say("cannot", 0, kind, list)
			end
			say("ready", 0)
		end
	end

	local stops = {}
	local WORDS = {
		call = function(message)
			local id = message.id
			local function done(results, why)
				stops[id] = nil
				if results then return say("did", id, "", plain(results)) end
				local kind, list = problem_of(why)
				say("failed", id, kind, list)
			end
			local ok, _, stop = pcall(library.call, id, message.name, message.values, done)
			if not ok then done(nil, _) elseif stop then stops[id] = stop end
		end,
		describe = function(message)
			local ok, result = pcall(library.describe, message.name)
			if ok then return say("did", message.id, "", { result }) end
			local kind, list = problem_of(result)
			say("failed", message.id, kind, list)
		end,
		drop = function(message) library.drop(message.id, message.values[1]) end,
		stop = function(message)
			local stop = stops[message.id]
			if stop then stop() end
		end,
	}
	while not is_gone do
		-- One at a time, and the library in between.
		local message = table.remove(heard, 1)
		if message then
			local work = WORDS[message.word]
			if work then work(message) end
		end
		if library.step(fd, #heard > 0 and 0 or -1) then hear(0) end
	end
end
