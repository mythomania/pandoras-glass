-- What a locked process has inside, on Windows (sandboxed_process.child): what data/c/shut/source/shut.c does, and nothing else.
--
--   inside(sys, files) -> a sandboxed_process.child Inside; sys: { c: c.shut, memory }. files: what it may read besides the film: { size, read(at, most) -> bytes or nil }
local child = require("sandboxed_process.child")
local memories = require("bind.memory")
local message = require("sandboxed_process.message")
local shut = require("c.shut")

--: Read = { size = Number, read = Function({ Number, Number }, { Optional(String) }) }
--: System = { c = shut.Library, memory = memories.Memory }

-- What is read at once becomes a string on its way (bytes).
local MOST_READ = 2 ^ 20

local function inside(sys, files)
	--: is(sys, System)
	--: is(files, List(Read))
	--: returns(child.ChildProcessPlatform)
	local c, memory = sys.c, sys.memory
	local MISSING = { [c.SHUT_NO_CONTAINER] = "it isn't in a container", [c.SHUT_HAS_NETWORK] = "its container has a right that it shouldn't have", [c.SHUT_NO_JOB] = "nothing limits its memory",
		[c.SHUT_HAS_CODE] = "it could make code", [c.SHUT_HAS_WINDOWS] = "it could use what belongs to windows", [c.SHUT_HAS_CHILDREN] = "it could start programs" }

	local function say(written)
		--: is(written, String)
		--: returns(Boolean)
		local bytes, sent = memory.view(written), 0
		while sent < #written do
			local n = c.shut_say(bytes:view(sent, #written - sent))
			if not n then return false end
			sent = sent + n
		end
		return true
	end
	local readable = {} --: is(readable, List(child.ReadableFile))
	for i, file in ipairs(files) do
		readable[i] = { size = file.size, read = function(at, room)
			local bytes = file.read(at, math.min(room:size(), MOST_READ))
			if bytes then room:write_string(0, bytes) end
			return bytes and #bytes
		end }
	end
	local own = { memory = memory, input_file = { read = function(at, room) return (c.shut_film_read(at, room)) end, rewind = function() c.shut_film_rewind() end },
		readable_files = readable, shared_memory = { write = function(at, bytes) return c.shut_place(at, bytes) ~= nil end }, now_ms = c.shut_now_ms, create_shared_memory = function() assert(say(message.serialize("p", {}, ""))) end,
		enter_sandbox = function()
			local missing = c.shut_lock()
			if not missing then return nil, "it can't be shut in" end
			if missing == c.SHUT_ALL then return true, nil end
			return nil, "it can't be shut in: " .. (MISSING[missing] or "Windows doesn't say why")
		end, write_bytes = say, receive_bytes = function(count)
			local parts, got = {}, 0
			--: is(parts, List(String))
			while got < count do
				local room = memory.Bytes(count - got)
				local n = c.shut_hear(room)
				if not n or n == 0 then return nil end
				parts[#parts + 1] = room:text(0, n)
				got = got + n
			end
			return table.concat(parts)
		end } --: is(own, child.ChildProcessPlatform)
	return own
end

return inside
